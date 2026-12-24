mkdir src; (cd src; git init -q; echo 'def f(): pass' > a.py; git add -A; git -c user.name=t -c user.email=t@t commit -qm 1); idx src
code-index-copy src dst --worktree --branch b1 2>&1 | grep "^git"; echo "код ${PIPESTATUS[0]}"
