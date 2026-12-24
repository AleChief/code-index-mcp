py r; up r python
mcp list_files '{"repo":"r","pattern":"src/["}' | grep -o '"hint":"[^.]*'
mcp grep_code '{"repo":"r","pattern":"load_order","path_glob":"src/["}' | grep -o '"hint":"[^.]*'
mcp grep_body '{"repo":"r","pattern":"load_order","path_glob":"src/["}' | grep -o '"hint":"[^.]*'
mcp search_function '{"repo":"r","query":"load_order","path_glob":"src/["}' | short 330     # тот же аргумент
down
