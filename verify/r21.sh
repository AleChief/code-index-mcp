mkdir -p p/sub; echo 'def f(): pass' > p/sub/a.py; (cd p; git init -q; git add -A; git -c user.name=t -c user.email=t@t commit -qm 1)
up p python; mcp git_show_file '{"repo":"r","path":"sub","rev":"HEAD"}' | short 90; down
