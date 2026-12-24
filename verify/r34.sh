mkdir repo; printf '[[paths]]\npath = "%s/repo"\nalias = "r"\n' $PWD > d.toml
printf 'daemon_toml = "%s/d.toml"\n' $PWD > g.toml; export CODE_INDEX_GUARD_CONFIG=$PWD/g.toml
for n in 24 26 28; do python3 -c '
import json,sys; n=int(sys.argv[1]); c="v0=xx; "+"".join(f"v{i}=$v{i-1}$v{i-1}; " for i in range(1,n))+f"cat $v{n-1}"
print(json.dumps({"tool_name":"Bash","tool_input":{"command":c},"cwd":sys.argv[2]}))' $n $PWD/repo > in.json
s=$(date +%s%N); code-index-guard < in.json >/dev/null; echo "шагов $n: $(( ($(date +%s%N) - s) / 1000000 )) мс"; done
