mkdir p; cat > p/a.cpp <<'C'
struct T { operator bool() { return true; } void withSemicolon() {}; };
T operator+(T a, T b) { return a; }
void m(int a, int b) {
  if (a) { g(); }
#ifdef Q
  else if (a) { g(); }
#else
  else if (b) { h(); }
#endif
  int c = short() + unsigned();
}
C
echo 'void f(T* a, void (*b)());' > p/b.cpp; idx p
echo "функции: $(sql p "select name, return_type from functions order by id")"; echo "вызовы: $(sql p "select caller, callee from calls order by id")"
