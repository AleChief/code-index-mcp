"""The gate against a server that crashes, hangs or a scanner that checks nothing. argv: scenario, code directory."""
import signal, subprocess, sys, threading, time
from pathlib import Path
name, code = sys.argv[1], Path(sys.argv[2]).resolve()
sys.path.insert(0, str(code / "tests/release_scan"))
import scan
from cimap import dbdump, server
runs = {"n": 0}
real = scan.scan
def counted(*a):
    runs["n"] += 1
    return real(*a)
scan.scan = counted
Stand = server.Stand
start = Stand.start
def started(self, *a, **k):
    s = start(self, *a, **k)
    ws = Path(self.ws).name
    if name == "daemon_killed_in_edits" and runs["n"] == 1 and ws == "incr_poly": threading.Timer(2, self.procs[0][0].kill).start()
    if name == "serve_hung" and ws == "stand": threading.Timer(4, lambda: self.procs[1][0].send_signal(signal.SIGSTOP)).start()
    if name == "daemon_hung" and ws == "stand": threading.Timer(4, lambda: self.procs[0][0].send_signal(signal.SIGSTOP)).start()
    if name == "daemon_hung_in_edits" and ws == "incr_poly": threading.Timer(2, lambda: self.procs[0][0].send_signal(signal.SIGSTOP)).start()
    return s
Stand.start = started
if name == "blind": dbdump.diff = lambda *a, **k: {}
sys.argv = ["scan.py", "--release", "1.27.0", "--baseline", "first/1.27.0/report.json", "--out", "out"]
for s in (sys.stdout, sys.stderr): s.reconfigure(encoding="utf-8", errors="replace")
t = time.monotonic()
try: sys.exit(scan.main())
finally: print(f"времени {time.monotonic() - t:.0f} с, прогонов {runs['n']}", flush=True)
