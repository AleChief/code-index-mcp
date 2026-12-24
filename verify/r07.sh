mkdir p; echo 'def ok(): pass' > p/a.py; up p python
python3 -c "print('struct A{' * 3000 + '};' * 3000)" > p/deep.cpp; sleep 4
kill -0 $DP 2>/dev/null && { echo "демон жив"; down; } || { echo "демон упал"; tail -2 $CODE_INDEX_HOME/out.log; }
