mkdir p; echo 'def f(): pass' > p/a.py; up p python
bsl-indexer serve --transport http --port 18099 --config $CODE_INDEX_HOME/daemon.toml >/dev/null 2>&1 & SP=$!; port 18099
python3 - <<'P'
import http.client, json, statistics, time
c = http.client.HTTPConnection("127.0.0.1", 18099); H = {"Content-Type": "application/json", "Accept": "application/json, text/event-stream"}
def post(b, s=None):
    t = time.time(); c.request("POST", "/mcp", json.dumps(b), dict(H, **({"Mcp-Session-Id": s} if s else {})))
    r = c.getresponse(); r.read(); return r.getheader("mcp-session-id"), (time.time() - t) * 1000
s, _ = post({"jsonrpc": "2.0", "id": 1, "method": "initialize", "params": {"protocolVersion": "2025-03-26", "capabilities": {}, "clientInfo": {"name": "t", "version": "1"}}})
post({"jsonrpc": "2.0", "method": "notifications/initialized"}, s)
t = [post({"jsonrpc": "2.0", "id": 2, "method": "tools/call", "params": {"name": "get_function", "arguments": {"repo": "r", "name": "f"}}}, s)[1] for _ in range(50)]
print(f"медиана {statistics.median(t):.0f} мс")
P
kill $SP; down
