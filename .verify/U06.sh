mkdir r; printf 'def hi():\n    return "Привет, мир"\n' | iconv -f utf-8 -t cp1251 > r/old.py
up r python
mcp read_file '{"repo":"r","path":"old.py"}' | grep -o '"content":.*","file_size":[0-9]*'
mcp grep_code '{"repo":"r","pattern":"Привет"}' | grep -o '"hint":"[^.]*'
down
