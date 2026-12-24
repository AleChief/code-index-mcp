mkdir r
echo "const { readFile } = require('fs');" > r/a.js
up r python
mcp get_imports '{"repo":"r","module":"fs"}' | grep -o '"hint":"[^.]*\|"module":[^,]*'
down
