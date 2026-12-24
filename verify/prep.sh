export SRC=${SRC:?}                 # папка с исходниками проекта, для мини-конфигурации 1С
export CODE_INDEX_HOME=$(mktemp -d); cd $(mktemp -d)

callers() { code-index get-callers "$2" --path "$1" 2>/dev/null | tr -d '\n '; echo; }       # callers ПАПКА ИМЯ
idx() { code-index index "$1" >/dev/null 2>&1; }                                              # idx ПАПКА
up() { printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "r"\nlanguage = "%s"\ngit = true\n' \
         "$(realpath $1)" $2 > $CODE_INDEX_HOME/daemon.toml                                   # up ПАПКА ЯЗЫК: демон
  bsl-indexer daemon run > $CODE_INDEX_HOME/out.log 2>&1 & DP=$!
  until bsl-indexer daemon status --json 2>/dev/null | grep -q '"ready"'; do sleep 0.2; done; }
down() { kill $DP; wait $DP 2>/dev/null; }
port() { for i in $(seq 100); do (: > /dev/tcp/${2:-127.0.0.1}/$1) 2>/dev/null && break; sleep 0.1; done; }          # port ПОРТ: ждать сервер
mcp() { { echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}'
          echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'                       # mcp ИНСТРУМЕНТ JSON
          echo "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"$1\",\"arguments\":$2}}"; sleep 2
        } | bsl-indexer serve --config $CODE_INDEX_HOME/daemon.toml 2>/dev/null | grep '"id":2' |
        python3 -c 'import json,sys; print(json.loads(sys.stdin.read())["result"]["content"][0]["text"])'; }
mini() { PYTHONDONTWRITEBYTECODE=1 python3 -c 'import sys; sys.path.insert(0,sys.argv[1]+"/tests"); import mcp_full_acceptance as m; from pathlib import Path
for n,t in m.FIXTURE_FILES.items(): m.write_text(Path(sys.argv[2])/n,t)' $SRC $1; }           # mini ПАПКА: 1С из тестов
short() { python3 -c 'import sys; print(sys.stdin.read().strip()[:int(sys.argv[1])])' $1; }      # первые N знаков
sql() { python3 -c 'import sqlite3,sys; d=sqlite3.connect(sys.argv[1]+"/.code-index/index.db"); print(d.execute(sys.argv[2]).fetchall()); d.commit()' "$1" "$2"; }
