mini r; up r bsl
mcp get_data_links '{"repo":"r","object":"Catalog.Product","limit":"1"}' | grep -o '"in_shown":[0-9]*\|"limit":[0-9]*'
mcp get_event_subscriptions '{"repo":"r","event":["OnWrite"]}' | grep -o '"event":"[^"]*"'     # просили OnWrite
mcp get_callers '{"repo":"r","function_name":"ProcessOrder","limit":"1"}' | short 200          # ядро
down
