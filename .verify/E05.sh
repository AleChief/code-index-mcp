mini r; up r bsl
mcp get_data_links '{"repo":"r","object":"Document.SalesOrder","direction":"incoming"}' | short 330
mcp get_object_structure '{"repo":"r","full_name":"Document.SalesOrder","sections":["tabular"]}' | grep -o '"attributes":{},"counts":{}'
mcp get_call_tree '{"repo":"r","root":"ProcessOrder","direction":"sideways"}' | grep -o '"direction":"[^"]*","edge_count":[0-9]*'
mcp find_references '{"repo":"r","object":"Document.SalesOrder","section":"links"}' | short 330     # здесь ошибка есть
down
