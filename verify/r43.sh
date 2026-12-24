n() { idx $1; echo "$2: вызовов $(sql $1 'select count(*) from calls')"; }
npm pack undici@6.19.8 --silent >/dev/null 2>&1; mkdir u; tar xzf undici-6.19.8.tgz -C u; n u "undici 6.19.8"
git clone -q --depth 1 -b v1.10.0 https://github.com/gin-gonic/gin g; n g "gin 1.10.0"
git clone -q --depth 1 -b 11.0.2 https://github.com/fmtlib/fmt f; n f "fmt 11.0.2"
cp -r $SRC/crates cr; n cr "crates проекта"
