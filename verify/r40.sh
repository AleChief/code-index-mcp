mkdir p; python3 - <<'P'
import random
r = random.Random(1)
for i in range(60): open(f"p/m{i:02}.py", "w").write(f"def f{i}(): pass\n# " + "".join(r.choice("0123456789abcdef") for _ in range(20000)) + "\n")
P
up p python; mcp list_files '{"repo":"r"}' | grep -o '"derived_reason":"[^"]*"' | sort | uniq -c; down
