ulimit -v 4000000; mkdir p; cd p; git init -q; for i in $(seq 400); do head -c 1000000 /dev/zero | tr '\0' '\n'; done > big.txt
git add -A; git -c user.name=t -c user.email=t@t commit -qm 1; rm big.txt; echo 'def f(): pass' > a.py; cd ..; up p python
python3 - <<'P'
import json, os, subprocess
p = subprocess.Popen(["bsl-indexer", "serve", "--config", os.environ["CODE_INDEX_HOME"] + "/daemon.toml"], stdin=-1, stdout=-1, stderr=open("err", "w"), text=True)
def send(o): p.stdin.write(json.dumps(o) + "\n"); p.stdin.flush()
send({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}}}); p.stdout.readline()
send({"jsonrpc": "2.0", "method": "notifications/initialized"})
send({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "git_show_file", "arguments": {"repo": "r", "path": "big.txt", "line_end": 1}}})
r = p.stdout.readline(); print("ответ:", json.loads(r)["result"]["content"][0]["text"] if r else "нет")
try: print("сервер завершился, код", p.wait(5))
except subprocess.TimeoutExpired: print("сервер работает"); p.kill()
P
grep "memory allocation" err; down
