mkdir r
cat > r/a.cpp <<'X'
class Base {};
class Child : public Base { public: int one() { return 1; } };
X
up r python
mcp get_class '{"repo":"r","name":"Child"}' | grep -o '"bases":[^,]*'
down
