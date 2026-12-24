mkdir -p a/.code-index b; echo 'def f(): pass' > a/x.py; echo 'def g(): pass' > b/y.py; mkfifo a/.code-index/config.json
timeout 5 code-index index a >/dev/null 2>&1; echo "index: код $? (124 - не уложился в 5 с)"
printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s"\nalias = "a"\n[[paths]]\npath = "%s"\nalias = "b"\n' $PWD/a $PWD/b > $CODE_INDEX_HOME/daemon.toml
bsl-indexer daemon run >/dev/null 2>&1 & DP=$!; sleep 5; bsl-indexer daemon status --json | grep -o '"status": "[^"]*"'; down
