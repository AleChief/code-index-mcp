mkdir build; echo 'def f(): pass' > build/a.py; code-index index build >/dev/null 2>&1; echo "код $?"; code-index stats --path build --json 2>/dev/null | head -2 | tail -1
