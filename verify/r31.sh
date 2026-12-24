mkdir p; echo 'def f(): pass' > p/a.py; up p python; F=$CODE_INDEX_HOME/serve.log; T=$CODE_INDEX_HOME/daemon.toml
serve() { sleep $1 | bsl-indexer serve --config $T >/dev/null 2>&1; }
serve 2 & sleep 1; N=$(wc -c < $F); sleep 2                       # столько байт пишет serve при запуске
head -c $((10485760 - N - 20)) /dev/zero | tr '\0' 'o' > $F; for n in 1 2 3; do echo "старый журнал $n" > $F.$n; done
serve 6 & sleep 2; serve 4 & sleep 2; echo "# правка" >> $T; sleep 3
for f in $F $F.1 $F.2 $F.3; do echo "$(basename $f): $(wc -c < $f) байт $(head -c 40 $f | grep -a старый)"; done; down
