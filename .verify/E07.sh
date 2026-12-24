mini r; up r bsl
mcp search_function '{"repo":"r","query":"ProcessOrder","limit":0}' | grep -o '"hint":"[^.]*'
mcp search_terms '{"repo":"r","query":"order","limit":0}' | grep -o '"proc_key":"[^"]*"'
mcp get_data_links '{"repo":"r","object":"Catalog.Product","limit":-5}' | grep -o '"in_shown":[0-9]*\|"limit":-*[0-9]*,"object"'
down
