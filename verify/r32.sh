mkdir bin h; : > h/daemon.toml; cat > bin/bsl-indexer <<'B'
#!/bin/bash
if [ "$1" = daemon ]; then echo {} > $CODE_INDEX_HOME/daemon.json; echo $$ > $CODE_INDEX_HOME/pid; exec sleep 30; else sleep 1; exit 3; fi
B
chmod +x bin/bsl-indexer; PATH=$PWD/bin:$PATH CODE_INDEX_HOME=$PWD/h bash $SRC/deploy/docker/entrypoint.sh > out 2>&1; tail -1 out
sleep 0.5; grep -q "^State:.[SR]" /proc/$(cat h/pid)/status 2>/dev/null && { echo "демон остался"; kill $(cat h/pid); } || echo "демон остановлен"
