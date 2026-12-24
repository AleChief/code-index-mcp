export CODE_INDEX_HOME=$(mktemp -d); cd $(mktemp -d)

up() { printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "r"\nlanguage = "%s"\n%s\n' \
         "$(realpath $1)" $2 "$3" > $CODE_INDEX_HOME/daemon.toml                              # up ПАПКА ЯЗЫК [СТРОКА]: демон
  bsl-indexer daemon run > $CODE_INDEX_HOME/out.log 2>&1 & DP=$!
  until bsl-indexer daemon status --json 2>/dev/null | grep -q '"ready"'; do sleep 0.2; done; }
down() { kill $DP; wait $DP 2>/dev/null; }
mcp() { { echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}'
          echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'                       # mcp ИНСТРУМЕНТ JSON
          echo "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"$1\",\"arguments\":$2}}"; sleep 2
        } | bsl-indexer serve --config $CODE_INDEX_HOME/daemon.toml 2>/dev/null | grep '"id":2' |
        python3 -c 'import json,sys; print(json.loads(sys.stdin.read())["result"]["content"][0]["text"])'; }
sql() { python3 -c 'import sqlite3,sys; d=sqlite3.connect(sys.argv[1]+"/.code-index/index.db"); print(d.execute(sys.argv[2]).fetchall())' "$1" "$2"; }
g() { git -c user.name=t -c user.email=t@t "$@"; }
