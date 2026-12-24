mkdir p; echo 'def f(): pass' > p/a.py; up p python
mcp grep_body '{"repo":"r","regex":"\"["}' | python3 -c 'import json,sys; t=sys.stdin.read(); print(t); print(json.loads(t) and "верный JSON")' 2>&1 | grep -v "^ *File\|Traceback\|^ *\(return\|obj\|~\|import\|raise\)"; down
