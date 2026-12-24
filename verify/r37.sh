mkdir p; cat > p/a.swift <<'W'
func m(x: Int) -> @Sendable (Int) -> Void { let a = !f(x); let b = 1 + g(x); Foo<Int>.bar(1); let c = Foo<Int>(1); let d = table[1] }
let s = "/*"
func hidden() { }
let e = "*/"
W
idx p; echo "вызовы: $(sql p "select callee from calls")"; echo "функции: $(sql p "select name, return_type from functions")"
