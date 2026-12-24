py r; up r python
mcp get_function '{"repo":"r","name":"load_order","language":"java"}' | grep -o '"path":"[^"]*"'
mcp get_class '{"repo":"r","name":"A","language":"python"}' | grep -o '"path":"[^"]*"'
down
