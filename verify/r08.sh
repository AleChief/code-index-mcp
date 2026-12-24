mkdir p; echo 'def old(): pass' > p/a.py; echo 'def b(): pass' > p/b.py; up p python
st() { bsl-indexer daemon status --json | grep '"status"' | tail -1; }
echo 'def edited(): pass' > p/a.py; chmod 000 p/a.py; sleep 3; echo "a.py закрыт:   $(st)"
echo 'def b2(): pass' > p/b.py; sleep 3;                       echo "правка b.py:   $(st)"
chmod 644 p/a.py; echo "на диске: $(cat p/a.py); в индексе: $(code-index query old --path p 2>/dev/null | grep строки)"; down
