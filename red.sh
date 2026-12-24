#!/bin/bash
# red.sh <branch> <part> <parts>: the rows of red.tsv for this branch
bad=0; n=0; exec 3< <(grep -P "^$1\t" /tmp/red.tsv)
while IFS=$'\t' read -r br crate test where cmd <&3; do
  n=$((n+1)); [ $((n % $3)) = "$2" ] || continue
  echo "::group::$n $test"; case "$where" in lib) t="--lib";; bin) t="--bins";; *) t="--test $where";; esac
  if [ "$crate" = - ]; then run() { bash -c "$test"; }; else run() { cargo test -p $crate $t -- --exact "$test"; }; fi
  run > /tmp/g.txt 2>&1; a=$?; [ "$crate" = - ] || grep -qE "test result: ok\. 1 passed" /tmp/g.txt || a=9
  bash -c "$cmd"; c=$?; d=$(git diff HEAD --numstat | wc -l); git diff HEAD | head -40
  run > /tmp/r.txt 2>&1; b=$?; grep -qE "could not compile|error\[E" /tmp/r.txt && b=compile; tail -25 /tmp/r.txt
  git checkout -q HEAD -- . ; git clean -fdq crates; echo "::endgroup::"
  if [ $a = 0 ] && [ $c = 0 ] && [ $d != 0 ] && [ "$b" != 0 ] && [ "$b" != compile ]; then echo "OK   $n $test: with the fix passes, without it fails"; else echo "BAD  $n $test: with=$a cmd=$c files=$d without=$b"; tail -15 /tmp/g.txt; bad=1; fi
done
exit $bad
