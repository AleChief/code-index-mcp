//! Повторный `index` после удаления `Configuration.xml` убирает метаданные 1С.
//!
//! Команда не знает языка папки и узнаёт его по этому же файлу, поэтому без него
//! прежние объекты конфигурации оставались в базе.

use std::path::Path;
use std::process::Command;
use std::time::{SystemTime, UNIX_EPOCH};

use code_index_core::storage::Storage;

fn index(repo: &Path, home: &Path) {
    let out = Command::new(env!("CARGO_BIN_EXE_bsl-indexer"))
        .arg("index")
        .arg(repo)
        .env("CODE_INDEX_HOME", home)
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "{}",
        String::from_utf8_lossy(&out.stderr)
    );
}

fn count(repo: &Path, table: &str) -> i64 {
    Storage::open_file(&repo.join(".code-index/index.db"))
        .unwrap()
        .conn()
        .query_row(&format!("SELECT COUNT(*) FROM {table}"), [], |r| r.get(0))
        .unwrap()
}

#[test]
fn metadata_is_removed_with_the_configuration_file() {
    let nanos = SystemTime::now()
        .duration_since(UNIX_EPOCH)
        .unwrap()
        .as_nanos();
    let dir = std::env::temp_dir().join(format!(
        "removed-configuration-{}-{nanos}",
        std::process::id()
    ));
    let (repo, home) = (dir.join("repo"), dir.join("home"));
    let module = repo.join("CommonModules/Alpha/Ext/Module.bsl");
    std::fs::create_dir_all(module.parent().unwrap()).unwrap();
    std::fs::create_dir_all(&home).unwrap();
    std::fs::write(&module, "Процедура Run() Экспорт\nКонецПроцедуры\n").unwrap();
    let configuration = repo.join("Configuration.xml");
    std::fs::write(
        &configuration,
        "<MetaDataObject><Configuration><ChildObjects>\
         <CommonModule>Alpha</CommonModule><Catalog>Goods</Catalog>\
         </ChildObjects></Configuration></MetaDataObject>",
    )
    .unwrap();

    index(&repo, &home);
    assert_eq!(count(&repo, "metadata_objects"), 2);
    index(&repo, &home);
    assert_eq!(count(&repo, "metadata_objects"), 2, "без правок");

    std::fs::remove_file(&configuration).unwrap();
    index(&repo, &home);
    assert_eq!(count(&repo, "metadata_objects"), 0, "описания больше нет");
    assert_eq!(count(&repo, "functions"), 1, "код остаётся в индексе");

    let _ = std::fs::remove_dir_all(&dir);
}
