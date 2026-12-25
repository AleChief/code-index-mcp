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
start = Stand.start
def started(self, *a, **k):
    ws = Path(self.ws).name
    if name == "previous_once" and runs["n"] == 2 and ws == "stand": raise RuntimeError("проба: прошлая версия не запустилась")
    s = start(self, *a, **k)
    if name == "daemon_killed_in_edits" and runs["n"] == 1 and ws == "incr_poly": threading.Timer(2, self.procs[0][0].kill).start()
    if ws == "stand": main["stand"] = self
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
if name == "blind": dbdump.diff = lambda *a, **k: {}
sys.argv = ["scan.py", "--release", "1.27.0", "--baseline", "1.26.0" if name == "previous_once" else "first/1.27.0/report.json", "--out", "out"]
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
t = time.monotonic()
try: sys.exit(scan.main())
finally: print(f"времени {time.monotonic() - t:.0f} с, прогонов {runs['n']}", flush=True)
