mkdir -p repo other; printf '[[paths]]\npath = "%s/repo"\nalias = "r"\n' $PWD > d.toml
printf 'daemon_toml = "%s/d.toml"\n' $PWD > g.toml; export CODE_INDEX_GUARD_CONFIG=$PWD/g.toml
hook() { python3 -c 'import json,sys; print(json.dumps({"tool_name":"Bash","tool_input":{"command":sys.argv[1]},"cwd":sys.argv[2]}))' "$1" $PWD/repo |
  code-index-guard | grep -o '"permissionDecision":"[a-z]*"' || echo "(пропуск)"; }
echo "без кавычек: $(hook "ls -la $PWD/other")"; echo "в кавычках:  $(hook "ls -la \"$PWD/other\"")"
