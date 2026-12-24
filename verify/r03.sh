mkdir p; cat > p/a.go <<'G'
package main
var top = inVar()
func main() {
	x := inShort()
	if err := inIf(); err != nil { _ = x }
	f := func() { inClosure() }
	f()
}
G
idx p; for n in inVar inShort inIf inClosure; do echo "$n: $(callers p $n)"; done
