//! Шесть случаев из черновика issue: индекс после правки файлов отвечает не так,
//! как построенный с нуля. Тесты «наоборот»: проходят, пока расхождение ЕСТЬ, и
//! падают, если его нет. Файл только для проверки в CI форка, в PR не идёт.

use bsl_extension::{schema::SCHEMA_EXTENSIONS, BslLanguageProcessor};
use code_index_core::extension::{LanguageProcessor, ProcessorRegistry};
use code_index_core::indexer::Indexer;
use code_index_core::storage::Storage;
use rusqlite::types::Value;
use std::collections::{BTreeMap, HashMap};
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::sync::atomic::{AtomicU64, Ordering};
use std::sync::Arc;
use std::time::{Duration, Instant, SystemTime};
use tempfile::TempDir;

// ── Приёмы из incremental_equals_full.rs ────────────────────────────────────

/// Правка файла: новое содержимое или удаление.
type Edit<'a> = (&'a str, Option<&'a str>);
type Dump = BTreeMap<String, usize>;

static CLOCK: AtomicU64 = AtomicU64::new(0);

struct Project {
    dir: TempDir,
    storage: Storage,
}

fn apply(root: &Path, edits: &[Edit]) -> (Vec<PathBuf>, Vec<PathBuf>) {
    let (mut changed, mut deleted) = (Vec::new(), Vec::new());
    for (rel, body) in edits {
        let path = root.join(rel);
        match body {
            Some(body) => {
                std::fs::create_dir_all(path.parent().unwrap()).unwrap();
                std::fs::write(&path, body).unwrap();
                // Правки идут чаще раза в секунду: без сдвига проход счёл бы файл
                // того же размера неизменным.
                let shift = 2 * CLOCK.fetch_add(1, Ordering::Relaxed);
                let file = std::fs::File::options().write(true).open(&path).unwrap();
                file.set_modified(SystemTime::now() + Duration::from_secs(shift))
                    .unwrap();
                changed.push(path);
            }
            None => {
                std::fs::remove_file(&path).unwrap();
                deleted.push(path);
            }
        }
    }
    (changed, deleted)
}

fn build(root: &Path) -> Storage {
    let mut storage = Storage::open_in_memory().unwrap();
    storage.apply_schema_extensions(SCHEMA_EXTENSIONS).unwrap();
    Indexer::new(&mut storage)
        .full_reindex(root, false)
        .unwrap();
    BslLanguageProcessor::new()
        .index_extras(root, &mut storage)
        .unwrap();
    storage
}

fn count(storage: &Storage, sql: &str) -> i64 {
    storage.conn().query_row(sql, [], |r| r.get(0)).unwrap()
}

impl Project {
    fn new(files: &[Edit]) -> Self {
        let dir = TempDir::new().unwrap();
        apply(dir.path(), files);
        let storage = build(dir.path());
        Self { dir, storage }
    }

    /// Внести правки одной пачкой и вернуть разницу с построением с нуля.
    fn edit(&mut self, edits: &[Edit]) -> Diff {
        let root = self.dir.path();
        let (changed, deleted) = apply(root, edits);
        Indexer::new(&mut self.storage)
            .full_reindex(root, false)
            .unwrap();
        BslLanguageProcessor::new()
            .index_extras_for_files(root, &mut self.storage, &changed, &deleted)
            .unwrap();
        Diff::new(&dump(&self.storage), &dump(&build(root)))
    }

    fn count(&self, sql: &str) -> i64 {
        count(&self.storage, sql)
    }
}

/// Все строки всех таблиц, кроме служебных, без номеров и времени записи.
fn dump(storage: &Storage) -> Dump {
    let conn = storage.conn();
    let files: HashMap<i64, String> = conn
        .prepare("SELECT id, path FROM files")
        .unwrap()
        .query_map([], |r| Ok((r.get(0)?, r.get(1)?)))
        .unwrap()
        .map(Result::unwrap)
        .collect();
    let tables: Vec<String> = conn
        .prepare(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name NOT LIKE '%fts%' \
             AND name NOT LIKE 'sqlite_%' AND name NOT IN ('index_state', 'embedding_meta')",
        )
        .unwrap()
        .query_map([], |r| r.get(0))
        .unwrap()
        .map(Result::unwrap)
        .collect();
    let mut out = BTreeMap::new();
    for table in tables {
        dump_table(storage, &table, &files, &mut out);
    }
    out
}

fn dump_table(storage: &Storage, table: &str, files: &HashMap<i64, String>, out: &mut Dump) {
    let skip = [
        "id",
        "repo",
        "indexed_at",
        "updated_at",
        "mtime",
        "parent_id",
    ];
    let mut stmt = storage
        .conn()
        .prepare(&format!("SELECT * FROM \"{table}\""))
        .unwrap();
    let columns: Vec<String> = stmt.column_names().map(str::to_string).collect();
    let mut rows = stmt.query([]).unwrap();
    while let Some(row) = rows.next().unwrap() {
        let mut line = table.to_string();
        for (i, column) in columns.iter().enumerate() {
            if skip.contains(&column.as_str()) {
                continue;
            }
            let value: Value = row.get(i).unwrap();
            let value = match value {
                Value::Integer(id) if column == "file_id" => files[&id].clone(),
                Value::Blob(blob) => format!("{} байт", blob.len()),
                other => format!("{other:?}"),
            };
            line += &format!(" | {column}={value}");
        }
        *out.entry(line).or_insert(0) += 1;
    }
}

// ── Проверка ожидаемого расхождения ─────────────────────────────────────────

/// Строка таблицы: имя таблицы и куски, которые в ней обязаны быть.
type Row<'a> = (&'a str, &'a [&'a str]);

/// Разница обновлённого индекса с построенным с нуля.
struct Diff {
    /// Есть после обновления, с нуля нет.
    extra: Vec<String>,
    /// Есть с нуля, после обновления нет.
    missing: Vec<String>,
}

impl Diff {
    fn new(updated: &Dump, full: &Dump) -> Self {
        let only = |a: &Dump, b: &Dump| {
            a.iter()
                .filter(|(row, n)| b.get(*row).copied().unwrap_or(0) < **n)
                .map(|(row, _)| row.clone())
                .collect()
        };
        Self {
            extra: only(updated, full),
            missing: only(full, updated),
        }
    }

    fn report(&self) -> String {
        let mut out = String::new();
        for row in &self.extra {
            out += &format!("  лишнее: {row}\n");
        }
        for row in &self.missing {
            out += &format!("  нет: {row}\n");
        }
        if out.is_empty() {
            out += "  индексы одинаковы\n";
        }
        out
    }

    /// Обещанные черновиком строки обязаны быть в разнице.
    fn has(&self, step: &str, extra: &[Row], missing: &[Row]) {
        let sides = [
            ("лишнее", &self.extra, extra),
            ("нет", &self.missing, missing),
        ];
        for (side, rows, expected) in sides {
            for want in expected {
                assert!(
                    rows.iter().any(|row| matches(row, want)),
                    "{step}: РАСХОЖДЕНИЯ НЕТ, черновик не подтвердился.\n\
                     Ожидалось «{side}: {want:?}», а разница с построением с нуля такая:\n{}",
                    self.report()
                );
            }
        }
    }

    /// То же, и кроме обещанных строк в разнице ничего быть не должно.
    fn is_exactly(&self, step: &str, extra: &[Row], missing: &[Row]) {
        self.has(step, extra, missing);
        let known = |row: &String, expected: &[Row]| expected.iter().any(|want| matches(row, want));
        let other = Diff {
            extra: self
                .extra
                .iter()
                .filter(|r| !known(r, extra))
                .cloned()
                .collect(),
            missing: self
                .missing
                .iter()
                .filter(|r| !known(r, missing))
                .cloned()
                .collect(),
        };
        assert!(
            other.extra.is_empty() && other.missing.is_empty(),
            "{step}: расхождение из черновика ЕСТЬ, но кроме него разошлось ещё:\n{}",
            other.report()
        );
    }

    /// Разницы нет: черновик говорит, что здесь индексы совпадают.
    fn is_empty(&self, step: &str) {
        assert!(
            self.extra.is_empty() && self.missing.is_empty(),
            "{step}: по черновику индексы должны совпасть, а разница есть:\n{}",
            self.report()
        );
    }
}

fn matches(row: &str, (table, parts): &Row) -> bool {
    row.split(" | ").next() == Some(*table) && parts.iter().all(|part| row.contains(part))
}

// ── Файлы черновика ─────────────────────────────────────────────────────────

fn configuration(children: &str) -> String {
    format!(
        "<MetaDataObject><Configuration><Properties><Name>Пример</Name></Properties>\
         <ChildObjects>{children}</ChildObjects></Configuration></MetaDataObject>"
    )
}

const GOODS: &str = r#"<MetaDataObject><Catalog uuid="u1"><Properties><Name>Товары</Name></Properties></Catalog></MetaDataObject>"#;
const PRICES: &str = r#"<MetaDataObject xmlns:v8="http://v8.1c.ru/8.1/data/core"><Catalog uuid="u2"><Properties><Name>Цены</Name></Properties><ChildObjects><Attribute uuid="a"><Properties><Name>Товар</Name><Type><v8:Type>cfg:CatalogRef.Товары</v8:Type></Type></Properties></Attribute></ChildObjects></Catalog></MetaDataObject>"#;
const DUMP_INFO: &str = r#"<ConfigDumpInfo><ConfigVersions><Metadata name="Catalog.Товары" id="u1" configVersion="v1"/></ConfigVersions></ConfigDumpInfo>"#;
const EMPTY_PROC: &str = "Процедура Пустая()\nКонецПроцедуры\n";

const BASE_CONF: &str = "base/Configuration.xml";
const EXT_CONF: &str = "extensions/Доработка/Configuration.xml";
const EXT_MODULE: &str = "extensions/Доработка/Catalogs/Цены/Ext/ObjectModule.bsl";

const EDT_CONF: &str = "src/Configuration/Configuration.mdo";
const EDT_ROLE: &str = "src/Roles/Кладовщик/Кладовщик.mdo";
const EDT_RIGHTS: &str = "src/Roles/Кладовщик/Rights.rights";
const EDT_MODULE: &str = "src/CommonModules/Склад/Склад.mdo";
const EDT_CONF_XML: &str = r#"<mdclass:Configuration xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="c"><name>Пример</name></mdclass:Configuration>"#;
const EDT_ROLE_XML: &str = r#"<mdclass:Role xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="r"><name>Кладовщик</name></mdclass:Role>"#;
const EDT_RIGHTS_XML: &str = r#"<Rights xmlns="http://v8.1c.ru/8.2/roles"><object><name>Catalog.Товары</name><right><name>Read</name><value>true</value></right></object></Rights>"#;
const EDT_MODULE_XML: &str = r#"<mdclass:CommonModule xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="m"><name>Склад</name></mdclass:CommonModule>"#;

const TEMPLATE: &str = "Reports/Отчет/Templates/Схема.xml";
const TEMPLATE_XML: &str = "Reports/Отчет/Templates/Схема/Ext/Template.xml";
const TEMPLATE_DIR: &str = "Reports/Отчет/Templates/Схема/Ext";
const REPORT_XML: &str = r#"<MetaDataObject><Report uuid="u3"><Properties><Name>Отчет</Name></Properties></Report></MetaDataObject>"#;
const TEMPLATE_BODY: &str = r#"<MetaDataObject><Template uuid="t"><Properties><Name>Схема</Name><TemplateType>DataCompositionSchema</TemplateType></Properties></Template></MetaDataObject>"#;
const SCHEMA: &str = r#"<DataCompositionSchema xmlns="http://v8.1c.ru/8.1/data-composition-system/schema" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"><dataSet xsi:type="DataSetQuery"><name>Набор</name><query>ВЫБРАТЬ Т.Ссылка ИЗ Справочник.Товары КАК Т</query></dataSet></DataCompositionSchema>"#;

const SCHEMAS_SQL: &str =
    "SELECT COUNT(*) FROM dcs_schemas WHERE template_full_name = 'Report.Отчет.Template.Схема'";
const RIGHTS_SQL: &str = "SELECT COUNT(DISTINCT object_name) FROM role_rights \
     WHERE role_name = 'Кладовщик'";

// ── 1. Удалили ConfigDumpInfo.xml ───────────────────────────────────────────

const DAEMON_GUARD: &str = "CIX_CASES_DAEMON";
const WAIT: Duration = Duration::from_secs(90);

/// Не тест, а тело дочернего процесса для случая 1: настоящий демон. Без
/// переменной-пропуска (обычный запуск с `--ignored`) сразу выходит.
#[test]
#[ignore = "запускается из case_1 дочерним процессом"]
fn daemon_process() {
    if std::env::var_os(DAEMON_GUARD).is_none() {
        return;
    }
    let mut registry = ProcessorRegistry::new();
    registry.register(Arc::new(BslLanguageProcessor::new()));
    tokio::runtime::Builder::new_multi_thread()
        .enable_all()
        .build()
        .unwrap()
        .block_on(code_index_core::daemon_core::runner::run(Some(Arc::new(
            registry,
        ))))
        .unwrap();
}

/// Демон в дочернем процессе: `CODE_INDEX_HOME` у него свой, окружение самого
/// теста не меняется. При выходе из области видимости процесс снимается.
struct Daemon {
    child: Child,
    home: PathBuf,
    repo: PathBuf,
}

impl Daemon {
    fn start(home: &Path, repo: &Path) -> Self {
        std::fs::create_dir_all(home).unwrap();
        std::fs::write(
            home.join("daemon.toml"),
            format!(
                "[[paths]]\npath = '{}'\nlanguage = \"bsl\"\ndebounce_ms = 200\nbatch_ms = 1000\n",
                repo.display()
            ),
        )
        .unwrap();
        let log = std::fs::File::create(home.join("child.log")).unwrap();
        let child = Command::new(std::env::current_exe().unwrap())
            .args(["--ignored", "--exact", "daemon_process", "--nocapture"])
            .env("CODE_INDEX_HOME", home)
            .env(DAEMON_GUARD, "1")
            .stdin(Stdio::null())
            .stdout(log.try_clone().unwrap())
            .stderr(log)
            .spawn()
            .unwrap();
        Self {
            child,
            home: home.to_path_buf(),
            repo: repo.to_path_buf(),
        }
    }

    /// База демона, если она уже открывается: до первого сброса на диск её нет.
    fn storage(&self) -> Option<Storage> {
        Storage::open_file_readonly(&self.repo.join(".code-index/index.db")).ok()
    }

    fn wait(&mut self, what: &str, ready: impl Fn(&Storage) -> bool) {
        let started = Instant::now();
        loop {
            if self.storage().is_some_and(|s| ready(&s)) {
                return;
            }
            let exited = self.child.try_wait().unwrap();
            if exited.is_some() || started.elapsed() > WAIT {
                let log = std::fs::read(self.home.join("child.log")).unwrap_or_default();
                panic!(
                    "случай 1 НЕ ПРОВЕРЕН: не дождались «{what}» за {:?} (демон завершился: \
                     {exited:?}, версия модуля: {:?}). Вывод демона:\n{}",
                    started.elapsed(),
                    self.storage().and_then(|s| module_version(&s)),
                    String::from_utf8_lossy(&log)
                );
            }
            std::thread::sleep(Duration::from_millis(100));
        }
    }

    /// Дождаться, пока демон разберёт всё, что случилось раньше: события идут по
    /// порядку, поэтому файл-метка в индексе значит, что прежние уже применены.
    fn settle(&mut self, marker: &str) {
        std::fs::write(self.repo.join(marker), "метка").unwrap();
        let sql = format!("SELECT COUNT(*) FROM files WHERE path = '{marker}'");
        self.wait(&format!("метка {marker}"), |s| {
            s.conn().query_row(&sql, [], |r| r.get::<_, i64>(0)) == Ok(1)
                && matches!(s.extras_stale(), Ok(false))
        });
    }
}

impl Drop for Daemon {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

/// `None` - строки модуля нет, `Some(None)` - версия пуста.
fn module_version(storage: &Storage) -> Option<Option<String>> {
    storage
        .conn()
        .query_row(
            "SELECT config_version FROM metadata_modules \
             WHERE full_name = 'Catalogs.Товары.ObjectModule'",
            [],
            |r| r.get(0),
        )
        .ok()
}

/// Только таблицы, которые ведёт опись: в базе демона есть и свои служебные.
fn version_tables(storage: &Storage) -> Dump {
    let mut out = BTreeMap::new();
    for table in ["metadata_modules", "config_manifest"] {
        dump_table(storage, table, &HashMap::new(), &mut out);
    }
    out
}

/// Событие проходит весь путь демона: наблюдатель, `is_noop_deletion`,
/// `process_batch`. `get_object_profile` берёт версию из `metadata_modules`.
#[test]
fn case_1_deleted_dump_info_keeps_module_versions() {
    let dir = TempDir::new().unwrap();
    let (home, repo) = (dir.path().join("home"), dir.path().join("repo"));
    let info = repo.join("ConfigDumpInfo.xml");
    let conf = configuration("<Catalog>Товары</Catalog>");
    for (rel, body) in [
        ("Configuration.xml", conf.as_str()),
        ("Catalogs/Товары.xml", GOODS),
        ("Catalogs/Товары/Ext/ObjectModule.bsl", EMPTY_PROC),
        ("ConfigDumpInfo.xml", DUMP_INFO),
    ] {
        let path = repo.join(rel);
        std::fs::create_dir_all(path.parent().unwrap()).unwrap();
        std::fs::write(path, body).unwrap();
    }
    let v = |text: &str| Some(Some(text.to_string()));

    let mut daemon = Daemon::start(&home, &repo);
    daemon.wait("первичный индекс, версия v1", |s| {
        module_version(s) == v("v1")
    });
    // Метка до шага: стартовая сверка закончена, дальше только наблюдатель.
    daemon.settle("before.txt");
    let diff = Diff::new(
        &version_tables(&daemon.storage().unwrap()),
        &version_tables(&build(&repo)),
    );
    diff.is_empty("случай 1, до удаления описи");

    std::fs::remove_file(&info).unwrap();
    daemon.settle("after.txt");
    let full = build(&repo);
    assert_eq!(module_version(&full), Some(None), "с нуля версия пуста");
    let diff = Diff::new(
        &version_tables(&daemon.storage().unwrap()),
        &version_tables(&full),
    );
    let module = "full_name=Text(\"Catalogs.Товары.ObjectModule\")";
    diff.is_exactly(
        "случай 1, опись удалена",
        &[
            (
                "metadata_modules",
                &[module, "config_version=Text(\"v1\")"][..],
            ),
            (
                "config_manifest",
                &["full_name=Text(\"Catalog.Товары\")"][..],
            ),
        ],
        &[("metadata_modules", &[module, "config_version=Null"][..])],
    );

    // «Помогает перезапуск демона».
    drop(daemon);
    let mut daemon = Daemon::start(&home, &repo);
    daemon.wait(
        "пустая версия после перезапуска",
        |s| module_version(s) == Some(None),
    );
    daemon.settle("restarted.txt");

    // Контроль: появление той же описи до надстройки доходит. Значит, выше дело в
    // удалении, а не в том, что события по этому файлу не приходят вовсе.
    std::fs::write(&info, DUMP_INFO.replace("v1", "v2")).unwrap();
    daemon.wait("версия v2 из новой описи", |s| {
        module_version(s) == v("v2")
    });
}

// ── 2. Исчез Configuration.xml расширения ───────────────────────────────────

fn with_extension(more: &[Edit]) -> Project {
    let base = configuration("<Catalog>Товары</Catalog>");
    let ext = configuration("<Catalog>Цены</Catalog>");
    let mut files: Vec<Edit> = vec![
        (BASE_CONF, Some(base.as_str())),
        ("base/Catalogs/Товары.xml", Some(GOODS)),
        (EXT_CONF, Some(ext.as_str())),
        ("extensions/Доработка/Catalogs/Цены.xml", Some(PRICES)),
    ];
    files.extend_from_slice(more);
    Project::new(&files)
}

const PRICE_LINK: Row = (
    "data_links",
    &[
        "from_object=Text(\"Catalog.Цены\")",
        "to_object=Text(\"Catalog.Товары\")",
    ],
);

/// `get_data_links` отвечает из `data_links`, перечень - `metadata_objects`.
#[test]
fn case_2_removed_extension_configuration_keeps_links() {
    let incoming = "SELECT COUNT(*) FROM data_links WHERE to_object = 'Catalog.Товары'";
    let mut p = with_extension(&[]);
    assert_eq!(p.count(incoming), 1, "исходная связь");
    p.edit(&[(EXT_CONF, None)])
        .is_exactly("случай 2", &[PRICE_LINK], &[]);
    assert_eq!(p.count(incoming), 1, "in_total после обновления");
    assert_eq!(count(&build(p.dir.path()), incoming), 0, "in_total с нуля");
    let listed = "SELECT COUNT(*) FROM metadata_objects WHERE full_name = 'Catalog.Цены'";
    assert_eq!(p.count(listed), 0, "справочника в перечне уже нет");
}

/// «Так же остаются модули расширения». Модуля в файлах черновика нет, добавлен.
#[test]
fn case_2_removed_extension_configuration_keeps_modules() {
    let mut p = with_extension(&[(EXT_MODULE, Some(EMPTY_PROC))]);
    p.edit(&[(EXT_CONF, None)]).has(
        "случай 2, модули расширения",
        &[
            PRICE_LINK,
            (
                "metadata_modules",
                &["full_name=Text(\"Catalogs.Цены.ObjectModule\")"],
            ),
        ],
        &[],
    );
}

/// «Похожее»: пока `Configuration.xml` не было, изменили модуль, файл вернули.
#[test]
fn case_2_returned_configuration_leaves_empty_module_version() {
    let info = r#"<ConfigDumpInfo><ConfigVersions><Metadata name="Catalog.Цены" id="u2" configVersion="v1"/></ConfigVersions></ConfigDumpInfo>"#;
    let mut p = with_extension(&[
        (EXT_MODULE, Some(EMPTY_PROC)),
        ("extensions/Доработка/ConfigDumpInfo.xml", Some(info)),
    ]);
    p.edit(&[(EXT_CONF, None)]);
    p.edit(&[(EXT_MODULE, Some("Процедура Другая()\nКонецПроцедуры\n"))]);
    let ext = configuration("<Catalog>Цены</Catalog>");
    let module = "full_name=Text(\"Catalogs.Цены.ObjectModule\")";
    p.edit(&[(EXT_CONF, Some(&ext))]).has(
        "случай 2, файл вернули",
        &[("metadata_modules", &[module, "config_version=Null"])],
        &[("metadata_modules", &[module, "config_version=Text(\"v1\")"])],
    );
}

/// «Похожее»: в EDT удалён единственный `Configuration.mdo`.
#[test]
fn case_2_edt_removed_only_configuration_keeps_objects() {
    let mut p = edt_project(&[(EDT_MODULE, Some(EDT_MODULE_XML))]);
    p.edit(&[(EDT_CONF, None)]).has(
        "случай 2, EDT",
        &[
            (
                "metadata_objects",
                &["full_name=Text(\"CommonModule.Склад\")"],
            ),
            ("metadata_objects", &["full_name=Text(\"Role.Кладовщик\")"]),
        ],
        &[],
    );
}

// ── 3. Подсистема не в составе ──────────────────────────────────────────────

/// `get_object_structure` отвечает из `metadata_objects`.
#[test]
fn case_3_unlisted_subsystem_differs() {
    let listed = configuration("<Subsystem>Продажи</Subsystem>");
    let subsystem = r#"<MetaDataObject><Subsystem uuid="s1"><Properties><Name>Продажи</Name></Properties></Subsystem></MetaDataObject>"#;
    let mut p = Project::new(&[
        ("Configuration.xml", Some(&listed)),
        ("Subsystems/Продажи.xml", Some(subsystem)),
    ]);
    let sql = "SELECT COUNT(*) FROM metadata_objects WHERE full_name = 'Subsystem.Продажи'";
    assert_eq!(p.count(sql), 1, "исходная подсистема");
    p.edit(&[("Configuration.xml", Some(&configuration("")))])
        .is_exactly(
            "случай 3",
            &[],
            &[(
                "metadata_objects",
                &["full_name=Text(\"Subsystem.Продажи\")"],
            )],
        );
}

// ── 4. EDT: описание роли удалили и вернули ─────────────────────────────────

fn edt_project(more: &[Edit]) -> Project {
    let mut files: Vec<Edit> = vec![
        (EDT_CONF, Some(EDT_CONF_XML)),
        (EDT_ROLE, Some(EDT_ROLE_XML)),
        (EDT_RIGHTS, Some(EDT_RIGHTS_XML)),
    ];
    files.extend_from_slice(more);
    Project::new(&files)
}

/// `get_role_rights` с `role` считает `objects_count` по `role_rights`.
#[test]
fn case_4_edt_role_rights_lost() {
    let mut p = edt_project(&[]);
    assert_eq!(p.count(RIGHTS_SQL), 1, "исходные права");
    let role = "role_name=Text(\"Кладовщик\")";
    let lost: [Row; 2] = [
        (
            "role_rights",
            &[
                role,
                "object_name=Text(\"Catalog.Товары\")",
                "right_name=Text(\"Read\")",
            ],
        ),
        ("role_rights_flags", &[role]),
    ];
    for (step, body) in [
        ("случай 4, шаг 1: описание удалено", None),
        ("случай 4, шаг 2: описание возвращено", Some(EDT_ROLE_XML)),
    ] {
        p.edit(&[(EDT_ROLE, body)]).is_exactly(step, &[], &lost);
        assert_eq!(p.count(RIGHTS_SQL), 0, "{step}: objects_count");
        assert_eq!(
            count(&build(p.dir.path()), RIGHTS_SQL),
            1,
            "{step}: objects_count с нуля"
        );
    }
    p.edit(&[(EDT_RIGHTS, Some(EDT_RIGHTS_XML))])
        .is_empty("случай 4, права записаны заново");
}

// ── 5. Описание оборвано ────────────────────────────────────────────────────

/// `get_object_structure` отвечает из `metadata_objects`.
#[test]
fn case_5_edt_truncated_descriptor_keeps_object() {
    let mut p = edt_project(&[(EDT_MODULE, Some(EDT_MODULE_XML))]);
    p.edit(&[(EDT_MODULE, Some("<mdclass:CommonModule"))])
        .is_exactly(
            "случай 5, EDT",
            &[(
                "metadata_objects",
                &["full_name=Text(\"CommonModule.Склад\")"],
            )],
            &[],
        );
    p.edit(&[(EDT_MODULE, Some(EDT_MODULE_XML))])
        .is_empty("случай 5, EDT, файл дописан");
}

/// `get_dcs_schema` отвечает из `dcs_schemas` и `dcs_datasets`.
#[test]
fn case_5_configurator_truncated_descriptor_keeps_schema() {
    let conf = configuration("<Report>Отчет</Report>");
    let mut p = Project::new(&[
        ("Configuration.xml", Some(&conf)),
        ("Reports/Отчет.xml", Some(REPORT_XML)),
        (TEMPLATE, Some(TEMPLATE_BODY)),
        (TEMPLATE_XML, Some(SCHEMA)),
    ]);
    assert_eq!(p.count(SCHEMAS_SQL), 1, "исходная схема");
    let name = "template_full_name=Text(\"Report.Отчет.Template.Схема\")";
    p.edit(&[
        (TEMPLATE, Some("<MetaDataObject><Template")),
        (TEMPLATE_XML, Some(&SCHEMA.replace("Товары", "Цены"))),
    ])
    .is_exactly(
        "случай 5, Конфигуратор",
        &[
            ("dcs_schemas", &[name]),
            ("dcs_datasets", &[name, "Справочник.Цены"]),
            (
                "data_links",
                &[
                    "from_object=Text(\"Report.Отчет\")",
                    "to_object=Text(\"Catalog.Цены\")",
                ],
            ),
        ],
        &[],
    );
    p.edit(&[(TEMPLATE, Some(TEMPLATE_BODY))])
        .is_empty("случай 5, Конфигуратор, файл дописан");
}

// ── 6. Два файла Template.* у макета ────────────────────────────────────────

/// Одно построение с нуля: какой файл папка отдала первым и что вышло.
struct Order {
    xml_first: bool,
    schemas: i64,
    dump: Dump,
}

/// Файлы черновика; `extra` - имя лишнего файла рядом с `Template.xml`.
fn build_with_extra(place: &Path, extra: &str, extra_last: bool) -> Order {
    let dir = TempDir::new_in(place).unwrap();
    let root = dir.path();
    let conf = configuration("<Report>Отчет</Report>");
    apply(
        root,
        &[
            ("Configuration.xml", Some(&conf)),
            ("Reports/Отчет.xml", Some(REPORT_XML)),
            (TEMPLATE, Some(TEMPLATE_BODY)),
        ],
    );
    let extra = format!("{TEMPLATE_DIR}/{extra}");
    let mut pair: [Edit; 2] = [(&extra, Some("Текст")), (TEMPLATE_XML, Some(SCHEMA))];
    if extra_last {
        pair.reverse();
    }
    apply(root, &pair);
    // Тот же порядок, что увидит `template_content_in_dir`.
    let first = std::fs::read_dir(root.join(TEMPLATE_DIR))
        .unwrap()
        .next()
        .unwrap()
        .unwrap();
    let storage = build(root);
    let order = Order {
        xml_first: first.file_name() == "Template.xml",
        schemas: count(&storage, SCHEMAS_SQL),
        dump: dump(&storage),
    };
    assert_eq!(
        order.schemas,
        i64::from(order.xml_first),
        "случай 6: РАСХОЖДЕНИЯ НЕТ, схема не зависит от порядка чтения папки \
         ({}, первым прочитан {:?})",
        place.display(),
        first.file_name()
    );
    order
}

/// Порядок чтения папки задаёт файловая система: где-то по имени, где-то по хешу
/// имени, где-то по порядку создания (tmpfs). Пробуем всё, что есть на машине.
/// `get_dcs_schema` отвечает из `dcs_schemas` и `dcs_datasets`.
#[test]
fn case_6_first_template_file_wins() {
    let mut places = vec![std::env::temp_dir()];
    let shm = PathBuf::from("/dev/shm");
    if TempDir::new_in(&shm).is_ok() {
        places.push(shm);
    }
    let mut seen: Vec<Order> = Vec::new();
    for place in &places {
        for extra_last in [false, true] {
            seen.push(build_with_extra(place, "Template.txt", extra_last));
        }
    }
    let xml_first = seen.iter().find(|o| o.xml_first);
    let text_first = seen.iter().find(|o| !o.xml_first);
    if let (Some(xml), Some(text)) = (xml_first, text_first) {
        let name = "template_full_name=Text(\"Report.Отчет.Template.Схема\")";
        let passport = "full_name=Text(\"Report.Отчет.Template.Схема\")";
        Diff::new(&xml.dump, &text.dump).is_exactly(
            "случай 6, два построения с нуля на одинаковых файлах",
            &[
                ("dcs_schemas", &[name]),
                ("dcs_datasets", &[name]),
                ("data_links", &["to_object=Text(\"Catalog.Товары\")"]),
                ("metadata_objects", &[passport, "Template.xml"]),
            ],
            &[("metadata_objects", &[passport, "Template.txt"])],
        );
        println!("случай 6: два построения с нуля на одинаковых файлах разошлись");
        return;
    }
    if text_first.is_some() {
        println!("случай 6: Template.txt всегда первый, проверено только «схемы нет»");
        return;
    }
    // Template.txt здесь никогда не первый. Меняем расширение лишнего файла, пока
    // папка не отдаст его раньше Template.xml: причина та же.
    let other = (0..64)
        .map(|n| format!("Template.x{n}"))
        .find(|name| !build_with_extra(&places[0], name, false).xml_first);
    let Some(other) = other else {
        panic!("случай 6 НЕ ПРОВЕРЕН: лишний файл ни разу не прочитан первым ({places:?})");
    };
    println!("случай 6: Template.txt не бывает первым, проверено на {other}");
}
