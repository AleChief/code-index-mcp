mkdir p; cd p; echo 'class B extends Base implements One { }' > B.java; printf 'using System /* c */;\nclass A { }\n' > A.cs
printf '#define X \n#include <stdio.h>\n#include <stdlib.h>\n' > a.c; printf '<?php\nfunction a($x) { exit(1); }\nfunction b($x) { $x or exit(1); }\n' > a.php
printf '# doc\nclass R\nend if x\ndef m\n  x = a&B\nend\n' > a.rb; cd ..; idx p
sql p "select f.path, c.name, c.bases, c.docstring from classes c join files f on f.id=c.file_id"; sql p "select f.path, i.module from imports i join files f on f.id=i.file_id"
sql p "select f.path, c.caller, c.callee from calls c join files f on f.id=c.file_id"
