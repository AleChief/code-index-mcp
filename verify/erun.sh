#!/bin/bash
cd "$(dirname "$0")"; V=$PWD
for n in $ONLY; do
  timeout -k 5 200 bash -c "source '$V/eprep.sh'; source '$V/$n.sh'" > $n.out 2> $n.err < /dev/null; echo "код $?"
  pkill -f bsl-indexer; echo "== $n"; cut -c1-600 $n.out; echo '-- в тексте'; cat $n.now; echo '-- stderr'; tail -5 $n.err | cut -c1-300
done; exit 0
