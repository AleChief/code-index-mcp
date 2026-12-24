mini c; mkdir -p c/CommonModules/Новый/Ext; printf '\xEF\xBB\xBFПроцедура Черновик() Экспорт\nКонецПроцедуры\n' > c/CommonModules/Новый/Ext/Module.bsl
bsl-indexer index c >/dev/null 2>&1
sql c "update procedure_enrichment set terms='слова от модели', signature='gpt-x' where proc_key like '%Новый%'" >/dev/null   # как после enrich
up c bsl; rm -r c/CommonModules/Новый; sleep 3; mcp search_terms '{"repo":"r","query":"модели"}' | short 170; down
