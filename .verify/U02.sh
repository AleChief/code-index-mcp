py r; up r python
mcp search_function '{"repo":"r","query":"load_order","language":"Python"}' | grep -o '"hint":"[^.]*'
mcp find_symbol '{"repo":"r","name":"load_order","language":"pyton"}' | grep -o '"hint":"Символ не найден'
down
