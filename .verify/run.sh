#!/bin/bash
# run.sh [НОМЕР...]: каждый повтор в своей оболочке и папке, вывод сравнивается с ожидаемым. Нужны SRC и bsl-indexer в PATH.
cd "$(dirname "$0")"; V=$PWD; mkdir -p "$V/out"; bad=0
for n in ${@:-$(ls [EU]*.sh | sed 's/\.sh$//')}; do
  timeout -k 5 120 bash -c "trap 'kill \$DP 2>/dev/null' EXIT; source '$V/prep.sh'; source '$V/$n.sh'" > "$V/out/$n.txt" 2> "$V/out/$n.err" < /dev/null
  if diff "$V/$n.now" "$V/out/$n.txt" > "$V/out/$n.diff"; then echo "ok $n"; else bad=1; echo "DIFF $n"; cut -c1-700 "$V/out/$n.diff"; tail -4 "$V/out/$n.err" | cut -c1-300; fi
done; exit $bad
