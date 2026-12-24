#!/bin/bash
# run.sh ALL|N...: each repeat in its own shell and folder, output next to the expected one
cd "$(dirname "$0")"; V=$PWD; mkdir -p "$V/out"
for f in ${ONLY:-r*.sh}; do n=${f%.sh}
  ( if [ $n = r11 ]; then S="sudo env PATH=$PATH SRC=$SRC"; else S=; fi
    timeout -k 5 230 $S bash -c "source '$V/prep.sh'; source '$V/$f'" > "$V/out/$n.txt" 2> "$V/out/$n.err" < /dev/null; echo "code $?" >> "$V/out/$n.err" )
  pkill -f 'bsl-indexer' 2>/dev/null; sleep 0.3
  echo "::group::$n"; echo '--- output'; cut -c1-700 "$V/out/$n.txt"; echo '--- stderr'; tail -4 "$V/out/$n.err" | cut -c1-300; [ -f $n.now ] && { echo '--- 1.26.0 in the report'; cut -c1-700 $n.now; }; [ -f $n.patched ] && { echo '--- with the fix in the report'; cut -c1-700 $n.patched; }; echo '::endgroup::'
done; exit 0
