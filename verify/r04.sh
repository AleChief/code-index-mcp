mkdir p; echo 'void m() { ns::inNs(); inTpl<int>(1); p->inMember<int>(2); plain(); }' > p/a.cpp
idx p; for n in inNs inTpl inMember plain; do echo "$n: $(callers p $n)"; done
