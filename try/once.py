"""Exact previous_once scenario several times: which checks of the previous release differ from a plain run. argv: aborted | plain."""
import json, subprocess, sys
from pathlib import Path
kind = sys.argv[1]
def rep(p): return {c["id"]: c for c in json.loads(Path(p).read_text(encoding="utf-8"))["checks"]}
subprocess.run([sys.executable, "tests/release_scan/scan.py", "--release", "1.26.0", "--baseline", "no", "--out", "ref"], stdout=subprocess.DEVNULL)
ref = rep("ref/1.26.0/report.json")
runner = """
import sys; sys.path.insert(0, "tests/release_scan")
from pathlib import Path
import scan
from cimap import server
runs, real, start = {"n": 0}, scan.scan, server.Stand.start
def counted(*a):
    runs["n"] += 1; return real(*a)
def started(self, *a, **k):
    if %r == "aborted" and runs["n"] == 2 and Path(self.ws).name == "stand": raise RuntimeError("проба")
    return start(self, *a, **k)
scan.scan, server.Stand.start = counted, started
sys.argv = ["scan.py", "--release", "1.27.0", "--baseline", "1.26.0", "--out", "out", "--fresh"]
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
sys.exit(scan.main())
""" % kind
for n in range(5):
    r = subprocess.run([sys.executable, "-c", runner], capture_output=True, text=True, encoding="utf-8")
    now = rep("out/1.26.0/report.json")
    ids = sorted(i for i in {**ref, **now} if ref.get(i, {}).get("status") != now.get(i, {}).get("status"))
    line = next((l for l in r.stdout.splitlines() if l.startswith("По сравнению")), r.stderr[-300:])
    print(f"=== {kind} {n}: код {r.returncode}, отличий у 1.26.0 {len(ids)} | {line[:150]}", flush=True)
    for i in ids[:45]: print("   ", i, ref.get(i, {}).get("status"), "->", now.get(i, {}).get("status"), "|", ((now.get(i) or ref.get(i))["actual"] or "")[:200].replace("\n", " "), flush=True)
