mkdir p; echo 'секретное слово альфа' > p/n.txt; idx p; printf '\0\1\2' > p/n.txt; idx p
code-index search-text альфа --path p 2>/dev/null
