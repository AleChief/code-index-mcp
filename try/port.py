"""Каждому стенду первым достаётся занятый порт. argv: version"""
import contextlib, io, socket, sys, threading
from pathlib import Path
root = Path(__file__).resolve().parent.parent / "tests/release_scan"
sys.path.insert(0, str(root))
import scan
from cimap import release, server
real, busy, seen, lock = server.free_port, socket.create_server(("127.0.0.1", 0)), {}, threading.Lock()
def port():
    with lock:
        t = threading.get_ident(); seen[t] = seen.get(t, 0) + 1
        return busy.getsockname()[1] if seen[t] % 2 else real()
server.free_port = port
binary, _ = release.get(sys.argv[1], root / "cache")
with contextlib.redirect_stdout(io.StringIO()):
    rep = scan.scan(binary, None, sys.argv[1], False)
fail = [c for c in rep["checks"] if c["status"] == "fail"]
srv = [c for c in fail if c["id"] in ("server.start", "server.alive")]
print(f"=== проверок {len(rep['checks'])}, сбоев {len(fail)}, порт выдан {sum(seen.values())} раз, сбоев сервера {len(srv)}")
for c in srv: print(c["id"], c["actual"][:900])
