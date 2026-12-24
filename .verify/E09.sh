mkdir r
cat > r/a.go <<'X'
package main

import "fmt"
import "net/http"

func main() { fmt.Println(http.StatusOK) }
X
printf 'import java.util.List;\nclass A { }\n' > r/A.java
printf 'use std::collections::HashMap;\n\nfn f() {}\n' > r/a.rs
printf '#include <stdio.h>\nint f(int x) { return x; }\n' > r/a.c
up r python
for m in fmt net/http java.util.List std::collections::HashMap stdio.h java.util; do
  echo "$m: $(mcp get_imports "{\"repo\":\"r\",\"module\":\"$m\"}" | grep -o '0 импортов\|"module":.*"name":[^}]*')"
done
down
