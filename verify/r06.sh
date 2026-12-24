mkdir p; cat > p/a.ts <<'T'
class B extends Base implements One { }
interface I extends J { }
const g = (x) => inShort(x);
async function m() { return await inAwait<string>(1); }
T
idx p; code-index get-class B --path p 2>/dev/null | grep bases; code-index get-class I --path p 2>/dev/null | grep bases
for n in inShort inAwait; do echo "$n: $(callers p $n)"; done
