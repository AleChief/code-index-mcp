export SRC=${SRC:?}                 # папка с исходниками проекта, для мини-конфигурации 1С
export CODE_INDEX_HOME=$(mktemp -d); cd $(mktemp -d)

up() { printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "r"\nlanguage = "%s"\n%s\n' \
         "$(realpath $1)" $2 "$3" > $CODE_INDEX_HOME/daemon.toml                              # up ПАПКА ЯЗЫК: демон
  bsl-indexer daemon run > $CODE_INDEX_HOME/out.log 2>&1 & DP=$!
  until bsl-indexer daemon status --json 2>/dev/null | grep -q '"ready"'; do sleep 0.2; done; }
down() { kill $DP; wait $DP 2>/dev/null; }
mcp() { { echo '{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2025-03-26","capabilities":{},"clientInfo":{"name":"t","version":"1"}}}'
          echo '{"jsonrpc":"2.0","method":"notifications/initialized"}'                       # mcp ИНСТРУМЕНТ JSON
          echo "{\"jsonrpc\":\"2.0\",\"id\":2,\"method\":\"tools/call\",\"params\":{\"name\":\"$1\",\"arguments\":$2}}"; sleep 1
        } | bsl-indexer serve --config $CODE_INDEX_HOME/daemon.toml 2>/dev/null | grep '"id":2' |
        python3 -c 'import json,sys; r=json.loads(sys.stdin.read()); print(r["result"]["content"][0]["text"] if "result" in r else json.dumps(r["error"],ensure_ascii=False))'; }
mini() { PYTHONDONTWRITEBYTECODE=1 python3 -c 'import sys; sys.path.insert(0,sys.argv[1]+"/tests"); import mcp_full_acceptance as m; from pathlib import Path
for n,t in m.FIXTURE_FILES.items(): m.write_text(Path(sys.argv[2])/n,t)' $SRC $1; }           # mini ПАПКА: 1С из тестов
py() { mkdir -p $1; printf 'class A { int load(int x) { return x; } }\n' > $1/A.java                 # py ПАПКА: Python и Java
printf 'def load_order(order_id):\n    """Load one order."""\n    return order_id\n\n\ndef run():\n    return load_order(1)\n' > $1/a.py; }
short() { python3 -c 'import sys; print(sys.stdin.read().strip()[:int(sys.argv[1])])' $1; }      # первые N знаков
