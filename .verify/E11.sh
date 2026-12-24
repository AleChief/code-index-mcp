mkdir r
cat > r/a.ts <<'X'
export enum Color { Red, Green }
class Box { area = (x: number) => x * 2; }
X
echo 'record Point(int x, int y) { }' > r/A.java
up r python
for n in Color area Point; do echo "$n: $(mcp find_symbol "{\"repo\":\"r\",\"name\":\"$n\"}" | grep -o 'Символ не найден\|"path":"[^"]*"')"; done
down
