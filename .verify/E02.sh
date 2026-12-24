py r; up r python
mcp search_function '{"repo":"r","query":"load_order","language":"java"}' | grep -o '"hint":"[^.]*'
mcp search_function '{"repo":"r","query":"load_order","path_glob":"src/**"}' | grep -o '"hint":"[^.]*'
mcp search_function '{"repo":"r","query":"load_order"}' | grep -o '"file_path":"[^"]*"' | head -1     # без фильтра
down
