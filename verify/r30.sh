g() { git -c user.name=t -c user.email=t@t "$@"; }
mkdir src; (cd src; g init -q; for d in $(seq 80); do mkdir d$d; for i in $(seq 100); do echo "def f(): pass" > d$d/$i.py; done; done; g add -A; g commit -qm 1)
stop() { until [ -e $1/d1/1.py ]; do :; done; kill -TERM $!; wait $! 2>/dev/null; echo "остановлена, код $?"; }          # stop ПАПКА: сигнал посреди копии
again() { "$@" 2>&1 >/dev/null | tail -1; }
code-index-copy src dst >/dev/null 2>&1 & stop dst; n=$(find dst -type f | wc -l); [ $n -gt 0 ] && [ $n -lt 8000 ] && echo "осталась часть файлов"
again code-index-copy src dst
code-index-copy src $PWD/wt --worktree --branch b1 >/dev/null 2>&1 & stop wt; sleep 3; again code-index-copy src $PWD/wt --worktree --branch b1
