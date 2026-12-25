"""Daemon and serve start together on new folders, many times. argv: binary, seconds, parallel"""
import collections, os, re, shutil, signal, socket, subprocess, sys, tempfile, time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path
binary, limit, workers = str(Path(sys.argv[1]).resolve()), float(sys.argv[2]), int(sys.argv[3])
began, seen, texts = time.monotonic(), collections.Counter(), []
def once(_):
    if time.monotonic() - began > limit: return
    ws = Path(tempfile.mkdtemp(prefix="tg-")); home = ws / "home"; home.mkdir()
    cfg = ['[daemon]', 'http_port = 0']
    for i in range(6):
        (ws / f"r{i}").mkdir(); (ws / f"r{i}/a.py").write_text("def needle(): pass\n" * 3)
        cfg += ["[[paths]]", f'path = "{(ws / f"r{i}").as_posix()}"', f'alias = "r{i}"', 'language = "python"']
    (home / "daemon.toml").write_text("\n".join(cfg))
    env = {k: v for k, v in os.environ.items() if not k.startswith("CODE_INDEX_")} | {"CODE_INDEX_HOME": str(home), "RUST_LOG": "info", "CODE_INDEX_DAEMON_DETACHED": "1"}
    with socket.socket() as s: s.bind(("127.0.0.1", 0)); port = s.getsockname()[1]
    with open(ws / "d.log", "wb") as dl, open(ws / "s.log", "wb") as sl:
        d = subprocess.Popen([binary, "daemon", "run"], env=env, stdout=dl, stderr=dl)
        s = subprocess.Popen([binary, "serve", "--transport", "http", "--host", "127.0.0.1", "--port", str(port), "--config", str(home / "daemon.toml")], env=env, stdout=sl, stderr=sl)
        time.sleep(1.5)
        code = s.poll(); seen["starts"] += 1
        for p in (s, d):
            if p.poll() is None: p.kill()
            p.wait()
    log = (ws / "s.log").read_text(errors="replace"); dlog = (ws / "d.log").read_text(errors="replace")
    if code is not None:
        seen["serve exited"] += 1; seen["serve: locked"] += "database is locked" in log
        if len(texts) < 3: texts.append(log[-500:])
    seen["daemon log: locked"] += "database is locked" in dlog
    shutil.rmtree(ws, ignore_errors=True)
with ThreadPoolExecutor(workers) as pool: list(pool.map(once, range(100000)))
print("===", dict(seen)); print("\n---\n".join(texts))
