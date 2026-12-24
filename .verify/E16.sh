mkdir -p r/CommonModules/M/Ext
cat > r/Configuration.xml <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<MetaDataObject><Configuration><ChildObjects><CommonModule>M</CommonModule></ChildObjects></Configuration></MetaDataObject>
X
cat > r/CommonModules/M/Ext/Module.bsl <<'X'
Процедура Обход() Экспорт
	Для А = 1 По 3 Цикл
		Б = А;
	КонецЦикла;
	Если Б = 3 Тогда
		Б = 0;
	КонецЕсли;
КонецПроцедуры
X
up r bsl
mcp get_node_structure '{"repo":"r","name":"Обход","limit":1}' | grep -o '"blocks_count":[0-9]*\|"[a-z_]*truncated":[a-z]*'
mcp get_node_structure '{"repo":"r","name":"Обход"}' | grep -o '"blocks_count":[0-9]*\|"[a-z_]*truncated":[a-z]*'
down
