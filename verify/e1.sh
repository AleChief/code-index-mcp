mkdir -p src/.code-index
(cd src; g init -q; echo 'def f(): pass' > a.py; g add a.py; g commit -qm 1)
echo "не база" > src/.code-index/index.db                       # чтобы копия не удалась
g -C src worktree add -q -b feature $PWD/disk
echo 'staged' > disk/a.py; g -C disk add a.py
mv disk away                                                    # папка временно недоступна
code-index-copy src $PWD/dst --worktree --branch b1 >/dev/null 2>&1; echo "копия: код $?"
mv away disk; echo "правки: $(g -C disk status --short 2>&1)"
