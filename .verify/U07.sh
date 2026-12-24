mini r; up r bsl
mcp query_call_sites '{"repo":"r","callee":"ProcessOrder"}' | grep -o '"callee":"[^"]*"\|"count":[0-9]*'
mcp get_callers '{"repo":"r","function_name":"ProcessOrder"}' | grep -o '"callee":"[^"]*"' | sort | uniq -c
down
