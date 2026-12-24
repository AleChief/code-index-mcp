mkdir p; echo 'def f(): pass' > p/a.py; up p python; rm -r p/.code-index; sleep 3
echo 'def f2(): pass' > p/a.py; sleep 5; bsl-indexer daemon status --json | grep '"status"' | tail -1 | tr -d ' ,'
ls p/.code-index 2>/dev/null || echo "индекса нет"
mcp get_function '{"repo":"r","name":"f2"}' | grep -o 'В индексе этого репозитория 0 файлов'; down
up p python; echo "после перезапуска демона: $(sql p "select name from functions")"; down
