"""The gate against a server that crashes, hangs or a scanner that checks nothing. argv: scenario, code directory."""
import http.server, json, signal, subprocess, sys, threading, time
from pathlib import Path
name, code = sys.argv[1], Path(sys.argv[2]).resolve()
sys.path.insert(0, str(code / "tests/release_scan"))
import scan
from cimap import dbdump, server
runs = {"n": 0}
seen, main, real_url = {"n": 0}, {}, {"u": None}
real = scan.scan
def counted(*a):
    runs["n"] += 1; seen["n"] = 0
    return real(*a)
scan.scan = counted
Stand = server.Stand
if name == "deep_once":                          # the daemon of a check that passes in the previous version dies in the first run only
    base = json.loads(Path("first/1.28.0/report.json").read_text(encoding="utf-8"))
    deep = {c["id"]: c for c in base["checks"] if c["id"].startswith("crash.deep.")}
    print({i: c["status"] for i, c in deep.items()}, flush=True)
    good = next(c for c in deep.values() if c["status"] == "pass")
    victim_stand = "stand_deep_" + good["id"].split(".")[2] + "_" + good["call"]["code"].split(".")[0]
if name == "slow_answers": scan.LIMIT = 25       # every answer comes in half a second, but the whole run is far too long
start = Stand.start
def started(self, *a, **k):
    ws = Path(self.ws).name
    if name == "previous_once" and runs["n"] == 2 and ws == "stand": raise RuntimeError("проба: прошлая версия не запустилась")
    s = start(self, *a, **k)
    if name == "daemon_killed_in_edits" and runs["n"] == 1 and ws == "incr_poly": threading.Timer(2, self.procs[0][0].kill).start()
    if ws == "stand": main["stand"] = self
    if name == "deep_once" and runs["n"] == 1 and ws == victim_stand: self.procs[0][0].kill(); self.procs[0][0].wait(); print("убит демон", ws, flush=True)
    if name == "daemon_hung_in_edits" and ws == "incr_poly": threading.Timer(2, lambda: self.procs[0][0].send_signal(signal.SIGSTOP)).start()
    return s
Stand.start = started
class Stuck(http.server.BaseHTTPRequestHandler):
    """The tool never finishes, the server keeps sending empty lines and answers new connections."""
    def do_POST(self):
        m = json.loads(self.rfile.read(int(self.headers["Content-Length"])))
        self.send_response(200); self.end_headers()
        try:
            if m["method"] != "tools/call": self.wfile.write(json.dumps({"jsonrpc": "2.0", "id": m.get("id"), "result": {}}).encode()); return
            while True: self.wfile.write(b":\n\n"); time.sleep(5)
        except OSError: pass
    def log_message(self, *a): pass
stuck = http.server.ThreadingHTTPServer(("127.0.0.1", 0), Stuck); stuck.daemon_threads = True
threading.Thread(target=stuck.serve_forever, daemon=True).start()
if name == "tool_hung": scan.LIMIT = 150          # the real limit is 600 s, here only the behaviour matters
if name == "slow_index":                          # every rebuild takes 8 s longer: 14 steps do not fit into the limit
    from cimap import index_checks
    scan.LIMIT, cli = 60, index_checks.run_cli
    def slow(*a, **k): time.sleep(8); return cli(*a, **k)
    index_checks.run_cli = slow
call = server.McpClient.call
def counted_call(self, *a, **k):
    stand = main.get("stand")
    if name == "slow_answers": time.sleep(0.5)
    if name == "tool_hung" and stand and seen["n"] >= 40:
        if self.url == real_url["u"]: self.url = f"http://127.0.0.1:{stuck.server_port}/"
        return call(self, *a, **k)
    if stand and self.url == stand.client.url:
        real_url["u"] = self.url
        seen["n"] += 1
        victim = {"serve_hung": 1, "serve_hung_once": 1, "daemon_hung": 0}.get(name)
        if victim is not None and seen["n"] >= 40 and not seen.get(runs["n"] + 1000) and stand.procs and (runs["n"] == 1 or name != "serve_hung_once"):
            seen[runs["n"] + 1000] = True; stand.procs[victim][0].send_signal(signal.SIGSTOP); print("остановлен процесс", victim, "на вызове 40", flush=True)
    return call(self, *a, **k)
server.McpClient.call = counted_call
if name in ("blind", "blind_once"):  # the scanner does not see a damaged index, in every run or in the first one only
    diff = dbdump.diff
    dbdump.diff = lambda *a, **k: {} if name == "blind" or runs["n"] == 1 else diff(*a, **k)
if name == "bad_sum":  # the archive of the previous release was replaced after the upload
    from cimap import release
    fetch = release.fetch
    release.fetch = lambda url, *a, **k: fetch(url, *a, **k).replace(b'"digest":"sha256:', b'"digest":"sha256:0') if url.startswith(release.API) else fetch(url, *a, **k)
sys.argv = ["scan.py", "--release", "1.28.0", "--baseline", "1.27.0" if name in ("previous_once", "bad_sum") else "first/1.28.0/report.json", "--out", "out"]
if name in ("previous_blind", "previous_effects"):  # the self-check of the previous version has failed
    old = json.loads(Path("first/1.28.0/report.json").read_text(encoding="utf-8")); start_id = {"previous_blind": "scanner.damage", "previous_effects": "scanner.effects"}[name]
    hit = [c for c in old["checks"] if c["id"].startswith(start_id)]; assert hit and hit[0]["status"] == "pass", hit
    hit[0]["status"] = "fail"; Path("blind.json").write_text(json.dumps(old), encoding="utf-8"); sys.argv[4] = "blind.json"
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
t = time.monotonic()
try: sys.exit(scan.main())
finally: print(f"времени {time.monotonic() - t:.0f} с, прогонов {runs['n']}", flush=True)
