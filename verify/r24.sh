mkdir p; echo 'def f(): pass' > p/a.py; up p python
check() { python3 -c 'import json,sys; t=sys.stdin.read()
try: json.loads(t); print("верный JSON:", t.strip())
except ValueError as e: print("не JSON:", t.strip())'; }
mcp grep_body '{"repo":"r","regex":"\"["}' | check
mcp search_function '{"repo":"r","query":"f","path_glob":"\"["}' | check; down
