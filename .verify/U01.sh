mini r; up r bsl
mcp get_data_links '{"repo":"r","object":"Catalog.Product","max_dept":3}' | grep -c unknown_params     # опечатка в max_depth
mcp get_callers '{"repo":"r","function_name":"ProcessOrder","langage":"bsl"}' | grep -o '"unknown_params":[^]]*\]'
down
