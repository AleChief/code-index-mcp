mini c; mkdir -p c/CommonForms/ФормаА/Ext/Form; printf '\xEF\xBB\xBFПроцедура ПриОткрытииА(Отказ)\nКонецПроцедуры\n' > c/CommonForms/ФормаА/Ext/Form/Module.bsl
printf '<?xml version="1.0" encoding="UTF-8"?>\n<Form xmlns="http://v8.1c.ru/8.3/xcf/logform" version="2.17"><Events><Event name="OnOpen">ПриОткрытииА</Event></Events></Form>\n' > c/CommonForms/ФормаА/Ext/Form.xml
mkdir -p c2/src; cp -r c c2/src/cf
for r in c c2; do up $r bsl; echo "$r: привязок $(mcp get_callers '{"repo":"r","function_name":"ПриОткрытииА"}' | grep -o form_binding | wc -l)"; down; done
