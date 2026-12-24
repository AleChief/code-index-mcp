mkdir p; python3 -c 'print("void deep() { std::cerr << f()" + " << 1" * 520 + "; }\nvoid flat() { std::cerr << f() << 1; }")' > p/a.cpp; idx p; callers p f
