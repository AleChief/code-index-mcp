mini r; up r bsl
mcp get_call_tree '{"repo":"r","root":"OnOpen","direction":"callers"}' | grep -o '"line":[0-9]*,"path":"[^"]*"'
down
