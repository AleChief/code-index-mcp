mkdir p; echo 'def ok(): pass' > p/a.py; up p python
python3 -c "print('struct A{' * 3000 + '};' * 3000)" > p/deep.cpp
for i in $(seq 100); do kill -0 $DP 2>/dev/null || break; sleep 0.1; done   # ждать падения до 10 с
kill -0 $DP 2>/dev/null && { echo "демон жив"; down; } || { echo "демон упал"; tail -2 $CODE_INDEX_HOME/out.log; }
