"""Compares builds of the server on open data: storage level, cold start and calls through serve.

python run.py <folder with builds> <folder with data>
builds: <variant>/speed, <variant>/bsl-indexer, base/code-index; data: bsp, rust.
"""
import collections, importlib.util, json, os, pathlib, shutil, sqlite3, statistics, subprocess, sys, time, unicodedata

sys.stdout.reconfigure(encoding="utf-8")
BINS, DATA = pathlib.Path(sys.argv[1]).resolve(), pathlib.Path(sys.argv[2]).resolve()
EXE = ".exe" if os.name == "nt" else ""
VARIANTS = ["base", "simd", "join", "both"]
WORK = DATA / "work"
WORK.mkdir(exist_ok=True)


def tool(variant, name):
    path = BINS / variant / (name + EXE)
    if os.name != "nt":
        path.chmod(0o755)
    return str(path)


def index(program, repo, name):
    home = WORK / ("home-" + name)
    home.mkdir(exist_ok=True)
    env = dict(os.environ, CODE_INDEX_HOME=str(home))
    start = time.monotonic()
    done = subprocess.run([program, "index", str(repo), "--force"], env=env, capture_output=True, text=True, encoding="utf-8", errors="replace")
    print(f"index {name}: code {done.returncode}, {time.monotonic() - start:.0f} s")
    if done.returncode:
        print(done.stdout[-3000:], done.stderr[-3000:])
        sys.exit(1)
    target = WORK / (name + ".db")
    source = sqlite3.connect(repo / ".code-index" / "index.db")
    copy = sqlite3.connect(target)
    source.backup(copy)
    source.close()
    copy.create_function("unicode_nfc", 1, lambda s: unicodedata.normalize("NFC", s) if isinstance(s, str) else s, deterministic=True)
    stats = bool(copy.execute("SELECT 1 FROM sqlite_master WHERE name='sqlite_stat1'").fetchone())
    counts = [copy.execute("SELECT count(*) FROM " + t).fetchone()[0] for t in ("files", "functions", "classes")]
    print(f"  {name}: files {counts[0]}, functions {counts[1]}, classes {counts[2]}, statistics {stats}, {target.stat().st_size / 1e6:.0f} MB")
    copy.close()
    return target


def with_statistics(db):
    target = db.with_name(db.stem + "-analyzed.db")
    shutil.copyfile(db, target)
    c = sqlite3.connect(target)
    c.create_function("unicode_nfc", 1, lambda s: unicodedata.normalize("NFC", s) if isinstance(s, str) else s, deterministic=True)
    start = time.monotonic()
    c.execute("ANALYZE")
    c.commit()
    c.close()
    print(f"  ANALYZE {db.stem}: {time.monotonic() - start:.1f} s")
    return target


def cases(kind):
    if kind == "rust":
        return ["none=NoSuchNameAtAll\\d+", "none_glob=NoSuchNameAtAll\\d+|library/core/**", "none_lang=NoSuchNameAtAll\\d+||rust",
                "rare=unsafe impl Send for", "frequent=return", "frequent_glob=return|library/core/**"]
    return ["none=НесуществующееИмя\\d+", "none_case=(?i)несуществующееимя", "none_glob=НесуществующееИмя\\d+|**/CommonModules/**",
            "none_lang=НесуществующееИмя\\d+||bsl", "rare=ПодключаемыеКоманды\\.ВыполнитьКоманду\\(", "frequent=Возврат"]


def measure(title, runs, kind, tools, iterations=7, rounds=2):
    """runs: list of (label, variant, db). Rounds go forward and backward."""
    best, middle, digest = collections.defaultdict(list), collections.defaultdict(list), collections.defaultdict(set)
    for number in range(rounds):
        for label, variant, db in (runs if number % 2 == 0 else runs[::-1]):
            out = subprocess.run([tool(variant, "speed"), str(db), label, str(iterations), tools, *cases(kind)],
                                 capture_output=True, text=True, encoding="utf-8", errors="replace")
            if out.returncode:
                print("FAILED", label, out.stderr[-2000:])
                sys.exit(1)
            for line in out.stdout.splitlines():
                _, name, case, letter, low, mid, sha, size = line.split("\t")
                best[case, letter, name].append(float(low))
                middle[case, letter, name].append(float(mid))
                digest[case, letter].add((sha, size))
    labels = [r[0] for r in runs]
    print(f"\n== {title}: median of a series, ms (each round apart)")
    print(f"{'case':14} {'tool':5} " + " ".join(f"{l:>17}" for l in labels) + "  same answer")
    for case, letter in dict.fromkeys((c, t) for c, t, _ in middle):
        row = " ".join(f"{'/'.join(f'{x:.1f}' for x in middle[case, letter, l]):>17}" for l in labels)
        print(f"{case:14} {dict(c='code', t='text', b='body')[letter]:5} {row}  {len(digest[case, letter]) == 1}")


def cold(title, runs, kind):
    if os.name == "nt":
        return
    print(f"\n== {title}: first call after dropping the disk cache, ms")
    for case in (cases(kind)[0], cases(kind)[-1]):
        got = collections.defaultdict(list)
        for _ in range(3):
            for label, variant, db in runs:
                subprocess.run("sync; echo 3 | sudo tee /proc/sys/vm/drop_caches >/dev/null", shell=True, check=True)
                out = subprocess.run([tool(variant, "speed"), str(db), label, "1", "b", case], capture_output=True, text=True, check=True)
                got[label].append(float(out.stdout.split("\t")[4]))
        print(f"{case.split('=')[0]:14} " + "; ".join(f"{l} {'/'.join(f'{x:.0f}' for x in v)}" for l, v in got.items()))


def through_serve(repo, language, patterns):
    """The same questions over HTTP. Every pattern is unique: serve keeps answers to repeated questions."""
    spec = importlib.util.spec_from_file_location("acc", pathlib.Path(__file__).parent.parent / "tests" / "mcp_full_acceptance.py")
    acc = importlib.util.module_from_spec(spec)
    sys.modules["acc"] = acc
    spec.loader.exec_module(acc)
    got, answers, counter = collections.defaultdict(list), collections.defaultdict(set), 0
    for number, variant in enumerate(["base", "both", "both", "base"]):
        home = WORK / f"serve-{language}-{number}"
        home.mkdir()
        (home / "daemon.toml").write_text(
            f'[daemon]\nhttp_host = "127.0.0.1"\nhttp_port = 0\n\n[[paths]]\npath = {json.dumps(str(repo))}\nalias = "{acc.REPO_ALIAS}"\n'
            + (f'language = "{language}"\n' if language else ""), encoding="utf-8")
        env = dict(os.environ, CODE_INDEX_HOME=str(home))
        daemon = serve = None
        try:
            daemon, _ = acc.start_process([tool(variant, "bsl-indexer"), "daemon", "run"], env, home / "daemon.log")
            acc.wait_for_file(home / "daemon.json", daemon, 120, home / "daemon.log")
            port = acc.free_port()
            serve, _ = acc.start_process([tool(variant, "bsl-indexer"), "serve", "--transport", "http", "--host", "127.0.0.1", "--port", str(port),
                                          "--config", str(home / "daemon.toml")], env, home / "serve.log")
            acc.wait_for_port(port, serve, 120, home / "serve.log")
            url = f"http://127.0.0.1:{port}/mcp"
            session = acc.connect_when_ready(url, 420)
            for case, (name, arguments) in patterns.items():
                times = []
                for _ in range(8):
                    counter += 1
                    call = {k: (v.replace("#", str(100000 + counter)) if isinstance(v, str) else v) for k, v in arguments.items()}
                    start = time.perf_counter()
                    payload, _, error = acc.mcp_call(url, session, name, {"repo": acc.REPO_ALIAS, **call}, counter + 10)
                    times.append((time.perf_counter() - start) * 1e3)
                    if error:
                        print("  error", variant, case, str(error)[:300])
                        break
                text = json.dumps(payload, ensure_ascii=False, sort_keys=True)
                answers[case].add(len(text))
                got[case, variant].append(statistics.median(times[1:] or times))
        finally:
            acc.stop_process(serve)
            acc.stop_process(daemon)
    print(f"\n== through serve, {repo.name}: median of 7 calls, ms (two starts)")
    for case in patterns:
        b, n = got[case, "base"], got[case, "both"]
        print(f"{case:20} base {'/'.join(f'{x:.0f}' for x in b):>12}  both {'/'.join(f'{x:.0f}' for x in n):>12}  answer sizes {sorted(answers[case])[:4]}")


print("cpu", os.cpu_count())
modules = list((DATA / "bsp").rglob("*.bsl"))
raw = b"".join(p.read_bytes() for p in modules[:2000])
print(f"bsp: modules {len(modules)}, first 2000: {len(raw) / 1e6:.0f} MB, CRLF {raw.count(b'\r\n')}, LF {raw.count(b'\n')}")
rust = index(tool("base", "bsl-indexer"), DATA / "rust", "rust")
plain = index(tool("base", "code-index"), DATA / "bsp", "bsp-plain")
shutil.rmtree(DATA / "bsp" / ".code-index")
bsp = index(tool("base", "bsl-indexer"), DATA / "bsp", "bsp")
measure("BSP, 1C index", [(v, v, bsp) for v in VARIANTS], "bsp", "ctb")
measure("BSP without the 1C part", [(v, v, plain) for v in VARIANTS] + [("base+stat", "base", with_statistics(plain))], "bsp", "b")
measure("Rust sources", [(v, v, rust) for v in VARIANTS] + [("base+stat", "base", with_statistics(rust))], "rust", "cb")
cold("BSP without the 1C part", [("base", "base", plain), ("join", "join", plain)], "bsp")
cold("Rust sources", [("base", "base", rust), ("join", "join", rust)], "rust")
through_serve(DATA / "bsp", "bsl", {
    "code none": ("grep_code", {"regex": "НесуществующееИмя#"}),
    "text none": ("grep_text", {"regex": "НесуществующееИмя#"}),
    "body none": ("grep_body", {"regex": "НесуществующееИмя#"}),
    "body frequent": ("grep_body", {"regex": "Возврат|Имя#"})})
through_serve(DATA / "rust", "", {
    "code none": ("grep_code", {"regex": "NoSuchName#"}),
    "body none": ("grep_body", {"regex": "NoSuchName#"}),
    "body none, glob": ("grep_body", {"regex": "NoSuchName#", "path_glob": "library/core/**"}),
    "body frequent": ("grep_body", {"regex": "return|NoSuchName#"})})
