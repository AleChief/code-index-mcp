mkdir v home p; mount -t tmpfs -o size=16k tmpfs v; echo 'def f(): pass' > p/a.py
{ printf '[daemon]\nhttp_port = 0\n[[paths]]\npath = "%s/p"\nalias = "r"\n# ' $PWD; } > v/daemon.toml
python3 -c 'import os; n=os.path.getsize("v/daemon.toml"); open("v/daemon.toml","a").write("x"*(4090-n)+"\n#END")'
cat /dev/zero > v/fill 2>/dev/null; ln -s $PWD/v/daemon.toml home/daemon.toml
echo "до:    $(wc -c < v/daemon.toml) байт, конец «$(tail -c 4 v/daemon.toml)»"
CODE_INDEX_HOME=$PWD/home timeout 5 bsl-indexer daemon run >/dev/null 2>&1
echo "после: $(wc -c < v/daemon.toml) байт, конец «$(tail -c 4 v/daemon.toml)»"; umount v
