mkdir p; cat > p/a.js <<'J'
class A { run(x) { return inMethod(x); } }
function f(list) { return list.map(x => inArrow(x)); }
const g = x => inShort(x);
const h = function () { return inExpr(1); };
J
idx p; for n in inMethod inArrow inShort inExpr; do echo "$n: $(callers p $n)"; done
