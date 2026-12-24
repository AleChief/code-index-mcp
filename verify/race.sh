export CODE_INDEX_HOME=$(mktemp -d); cd $(mktemp -d)
mkdir donor; bsl-indexer index donor >/dev/null 2>&1          # база с полной схемой

try() {                                                      # try ПАПКА ПОСЛЕДНЯЯ_ТАБЛИЦА
  mkdir -p $1/.code-index; echo 'def needle(): pass' > $1/a.py
  python3 - $1/.code-index/index.db $2 <<'P'
import sqlite3, sys
new = sqlite3.connect(sys.argv[1]); new.execute("pragma journal_mode=wal")
for name, sql in sqlite3.connect("donor/.code-index/index.db").execute("select name, sql from sqlite_master where sql is not null order by rowid").fetchall():
    if name == "sqlite_sequence" or name.startswith("fts_") and sql.startswith("CREATE TABLE"): continue  # создаются сами
    new.execute(sql)
    if name == sys.argv[2]: break
P
  printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "r"\nlanguage = "python"\n' $PWD/$1 > $CODE_INDEX_HOME/daemon.toml
  bsl-indexer daemon run > log 2>&1 & DP=$!; sleep 6
  bsl-indexer daemon status --json | grep '"status"' | tail -1 | tr -d ' ,' | tee status
  grep -o 'Storage::open_auto.*' log | head -1
  grep -q ready status && { echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}'
    echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'
    echo '{"jsonrpc":"2.0","id":2,"method":"tools/call","params":{"name":"search_function","arguments":{"repo":"r","query":"needle"}}}'; sleep 2
  } | bsl-indexer serve --config $CODE_INDEX_HOME/daemon.toml 2>/dev/null | grep '"id":2' |
    python3 -c 'import json,sys; print(json.loads(sys.stdin.read())["result"]["content"][0]["text"][:75])'
  kill $DP; wait $DP 2>/dev/null; }

echo "== нет только триггеров"; try p1 file_parse_issues
echo "== есть только files"; try p2 files
