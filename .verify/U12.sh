py r; up r python
mcp read_file '{"repo":"r","path":"a.py","line_start":900}' | grep -o '"content":"[^"]*"\|"lines_[a-z]*":[0-9]*\|"hint".*'
mcp read_file '{"repo":"r","path":"a.py","line_start":5,"line_end":2}' | grep -o '"content":"[^"]*"\|"lines_[a-z]*":[0-9]*\|"hint".*'
down
