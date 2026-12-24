mkdir p; echo 'def old(): pass' > p/a.py; echo 'def b(): pass' > p/b.py; up p python
st() { bsl-indexer daemon status --json | grep '"status"' | tail -1 | tr -d ' ,'; }
wait_st() { for i in $(seq 50); do case "$(st)" in *$1*) break;; esac; sleep 0.1; done; st; }                 # ждать статус до 5 с
echo 'def edited(): pass' > p/a.py; chmod 000 p/a.py; echo "a.py закрыт:   $(wait_st error)"
echo 'def b2(): pass' > p/b.py;                       echo "правка b.py:   $(wait_st ready)"
echo "в индексе:     $(sql p "select name from functions order by name")"; chmod 644 p/a.py; down
