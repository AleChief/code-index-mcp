mkdir p; cd p; git init -q; echo secret/ > .gitignore; mkdir secret; echo 'def hidden(): pass' > secret/a.py; cd ..; idx p; code-index query hidden --path p 2>/dev/null | grep hidden
