mini c; bsl-indexer index c >/dev/null 2>&1; bsl-indexer enrich --help >/dev/null 2>&1 || { echo "сборка без enrichment"; exit; }
printf '[enrichment]\nenabled = true\nprovider = "openai_compatible"\nurl = "http://127.0.0.1:9/v1/chat/completions"\nmodel = "m"\nbatch_size = 2\n' > $CODE_INDEX_HOME/daemon.toml
for a in "" --reenrich; do echo "enrich $a: $(bsl-indexer enrich --path c $a 2>&1 | grep -aE "attempted|нечего" | tail -2 | cut -c1-220)"; done
