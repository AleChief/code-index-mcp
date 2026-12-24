py r; up r python
mcp grep_code '{"repo":"r","pattern":"load_order","path_glob":"./*.py"}' | grep -o '"hint":"[^.]*'
mcp read_file '{"repo":"r","path":"./a.py"}' | short 200
down
