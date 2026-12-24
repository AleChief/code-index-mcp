mkdir p; echo 'def old(): pass' > p/a.py; echo 'def b(): pass' > p/b.py; up p python
st() { bsl-indexer daemon status --json | grep -E '"(status|error)"' | tr -d '\n '; }
echo 'def edited(): pass' > p/a.py; chmod 000 p/a.py; sleep 3; echo "закрыт: $(st)"
sleep 125; chmod 644 p/a.py; sleep 20; echo "открыт через 128 с, ещё +20 с: $(st)"
echo "старое имя: $(code-index query old --path p 2>/dev/null | grep -c строки); новое: $(code-index query edited --path p 2>/dev/null | grep -c строки)"
grep -aE "a.py" $CODE_INDEX_HOME/daemon.log | tail -3 | cut -c1-260
echo 'def b2(): pass' > p/b.py; sleep 3; echo "правка соседа: $(st)"; down
