"""a release daemon meets deeply nested files of every language and must stay alive"""
import json, os, subprocess as sp, sys, tempfile, time
from pathlib import Path
B = sys.argv[1]; T = Path(tempfile.mkdtemp()); H = T/"home"; P = T/"p"; H.mkdir(); P.mkdir(); (P/"a.py").write_text("def f(): pass\n")
(H/"daemon.toml").write_text(f'[daemon]\nhttp_port = 0\n[[paths]]\npath = "{P.as_posix()}"\nalias = "r"\nlanguage = "python"\n'); E = dict(os.environ, CODE_INDEX_HOME=str(H))
st = lambda: sp.run([B, "daemon", "status", "--json"], env=E, capture_output=True, text=True, encoding="utf-8").stdout
log = open(T/"out.log", "w"); d = sp.Popen([B, "daemon", "run"], env=E, stdout=log, stderr=log, stdin=sp.DEVNULL)
for _ in range(100):
    time.sleep(.2)
    if '"ready"' in st(): break
N = 3000; F = {"d.cpp": "struct A{"*N + "};"*N, "d.c": "void f(){"*N + "}"*N, "d.cs": "class A{"*N + "}"*N, "d.swift": "class A{"*N + "}"*N, "d.php": "<?php " + "function f(){"*N + "}"*N, "d.rb": "class A\n"*N + "end\n"*N,
     "d.java": "class A{void f(){"*N + "}}"*N, "d.js": "function f(){"*N + "}"*N, "d2.js": "const a = () => { "*N + "}"*N, "d.ts": "function f(){"*N + "}"*N, "d.rs": "fn f(){"*N + "}"*N}
bad = 0
for n, t in F.items():
    (P/n).write_text(t); time.sleep(3); s = st(); ok = '"ready"' in s or '"status"' in s and "running" in s
    print(n, "alive" if ok else "DEAD", flush=True)
    if not ok: bad = 1; break
print((T/"out.log").read_text(encoding="utf-8", errors="replace")[-300:]); sp.run([B, "daemon", "stop"], env=E); d.terminate(); sys.exit(bad)
