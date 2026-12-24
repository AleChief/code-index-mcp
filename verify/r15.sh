mkdir a b; echo 'def f(): pass' > a/x.py; for i in $(seq 400); do echo "def g(): pass" > b/a_rather_long_file_name_to_fill_the_answer_$i.py; done; pids=
for n in 1 2; do r=$([ $n = 1 ] && echo a || echo b); mkdir h$n; printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "%s"\nlanguage = "python"\n' $PWD/$r $r > h$n/daemon.toml
printf '[me]\nip = "127.0.0.%s"\n[[paths]]\nalias = "a"\nip = "127.0.0.1"\nport = 18111\n[[paths]]\nalias = "b"\nip = "127.0.0.2"\nport = 18112\n' $n > h$n/serve.toml
CODE_INDEX_HOME=$PWD/h$n bsl-indexer daemon run >/dev/null 2>&1 & pids="$pids $!"; until CODE_INDEX_HOME=$PWD/h$n bsl-indexer daemon status --json 2>/dev/null | grep -q '"ready"'; do sleep 0.2; done
CODE_INDEX_HOME=$PWD/h$n bsl-indexer serve --transport http --port 1811$n --config h$n/daemon.toml >/dev/null 2>&1 & pids="$pids $!"; done; port 18111; port 18112 127.0.0.2
python3 - <<'P'
import http.client, json, re
c = http.client.HTTPConnection("127.0.0.1", 18111); H = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
def post(b, s=None):
    c.request("POST", "/mcp", json.dumps(b), dict(H, **({"Mcp-Session-Id": s} if s else {}))); r = c.getresponse(); return r.getheader("mcp-session-id"), r.read().decode()
s, _ = post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}}})
post({"jsonrpc": "2.0", "method": "notifications/initialized"}, s)
for n in (20, 300):
    t = post({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "list_files", "arguments": {"repos": ["a", "b"], "limit": n}}}, s)[1]
    print("limit", n, "→", re.findall(r'bounded_search[^"\\]*|remote_error', t)[:2] or "список получен")
P
kill $pids
