"""The gate against a server whose answers are spoilt on purpose. argv: scenario, code directory."""
import json, os, sys
from pathlib import Path
name, code = sys.argv[1], Path(sys.argv[2]).resolve()
sys.path.insert(0, str(code / "tests/release_scan"))
import scan
from cimap import checks, release, report, server
C = server.McpClient
tools, call = C.list_tools, C.call
runs = {"n": 0}
real = scan.scan
def counted(*a):
    runs["n"] += 1; runs["calls"] = 0
    return real(*a)
scan.scan = counted
def walk(o, f):
    if isinstance(o, dict): return f({k: walk(v, f) for k, v in o.items()})
    return [walk(v, f) for v in o] if isinstance(o, list) else o
def listed(self):
    t = tools(self)
    for x in t:
        if x["name"] == "grep_code" and name in ("param", "accepted"): x["inputSchema"]["properties"].pop("context_lines", None)
        if x["name"] == "grep_code" and name == "type": x["inputSchema"]["properties"]["context_lines"]["type"] = "string"
        if x["name"] == "find_references" and name == "enum":
            s = x["inputSchema"]["properties"]["section"]; e = s.get("enum") or s["items"]["enum"]; e.remove("role_rights")
    return t
def answer(self, tool, args, timeout=None):
    runs["calls"] = runs.get("calls", 0) + 1
    r = call(self, tool, args, timeout)
    if name == "field" and tool == "stat_file" and r["ok"]: r["data"] = walk(r["data"], lambda d: {k: v for k, v in d.items() if k != "oversize"})
    if name == "shape" and tool == "list_files" and r["ok"]: r["data"] = [r["data"]]
    return r
C.list_tools, C.call = listed, answer
if name == "killed_once":
    enter = server.Stand.__enter__
    def start(self):
        s = enter(self)
        if runs["n"] == 1:
            import threading
            threading.Timer(3, lambda: s.procs[1][0].kill()).start()
        return s
    server.Stand.__enter__ = start
args = ["--release", "1.27.0", "--baseline", "first/1.27.0/report.json", "--out", "out"]
if name in ("no_network", "no_network_broken"):
    args[3] = "1.26.0"
    fetch = release.urllib.request.urlopen
    def urlopen(req, *a, **k):
        if "1.26.0" in (req.full_url if hasattr(req, "full_url") else req): raise OSError("нет сети")
        return fetch(req, *a, **k)
    release.urllib.request.urlopen = urlopen; release.time.sleep = lambda s: None
if name == "no_network_broken":
    real_call = C.call
    server.Stand.start = lambda self, ready_timeout=120.0: (_ for _ in ()).throw(RuntimeError("процесс завершился с кодом 1"))
if name == "scanner_bug":
    build = report.build
    report.build = lambda *a: {}["нет такого ключа"]
if name == "accepted":
    f = code / "tests/release_scan/accepted_changes.json"
    if f.exists(): f.write_text(json.dumps([{"id": "schema.grep_code.context_lines", "baseline": "1.27.0", "reason": "проба"}]), encoding="utf-8")
sys.argv = ["scan.py", *args]
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
try: sys.exit(scan.main())
except SystemExit as e:
    if isinstance(e.code, str): print(e.code); sys.exit(3 if not hasattr(release, "Unavailable") else 4)
    raise
except Exception as e:
    print(type(e).__name__, e); sys.exit(3 if not hasattr(release, "Unavailable") else 4)
