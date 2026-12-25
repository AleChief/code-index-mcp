"""Is the report of the previous release the same after an aborted scan? argv: plain | aborted."""
import json, sys
from pathlib import Path
sys.path.insert(0, "tests/release_scan")
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
import scan
from cimap import release, server
binary, source = release.get("1.26.0", Path("cache").resolve())
start, broken = server.Stand.start, {"on": sys.argv[1] == "aborted"}
def started(self, *a, **k):
    if broken["on"] and Path(self.ws).name == "stand": raise RuntimeError("проба")
    return start(self, *a, **k)
server.Stand.start = started
if broken["on"]: scan.scan(binary, source, "1.26.0", False); broken["on"] = False
first = None
for n in range(4):
    r = scan.scan(binary, source, "1.26.0", False)
    now = {c["id"]: c for c in r["checks"]}
    print(f"=== {sys.argv[1]} {n}: проверок {len(now)}, сбоев {sum(c['status'] == 'fail' for c in now.values())}, {r['seconds']:.0f} с", flush=True)
    if first is None: first = now; continue
    diff = [i for i in {**first, **now} if first.get(i, {}).get("status") != now.get(i, {}).get("status")]
    for i in sorted(diff)[:14]: print("   ", i, first.get(i, {}).get("status"), "->", now.get(i, {}).get("status"), "|", (now.get(i) or first.get(i))["actual"][:160].replace("\n", " "))
