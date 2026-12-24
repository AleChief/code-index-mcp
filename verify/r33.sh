cd $SRC; PYTHONDONTWRITEBYTECODE=1 python3 tests/mcp_full_acceptance.py --binary $(which bsl-indexer) --report /dev/null 2>&1 | tail -1
cd - >/dev/null; mkdir p; echo 'def f(): pass' > p/a.py; up p python
bsl-indexer serve --transport http --port 18098 --config $CODE_INDEX_HOME/daemon.toml >/dev/null 2>&1 & SP=$!; port 18098
python3 $SRC/scripts/test_phase1_e2e.py --url http://127.0.0.1:18098/mcp 2>&1 | grep "ИТОГО"; kill $SP; down
