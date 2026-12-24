mini r; up r bsl
mcp posting_map '{"repo":"r","object":"Document.SalesOrder","include_manager_module":"true"}' | grep -o '"object":"[^"]*"'
mcp get_object_profile '{"repo":"r","full_name":"Document.SalesOrder","expand":"forms.handlers"}' | grep -o '"found":[a-z]*,"full_name":"[^"]*"'
mcp get_register_writers '{"repo":"r","object":"Document.SalesOrder","comment":"движения заказа"}' | grep -o '"hint":"[^,]*'
mcp get_register_writers '{"repo":"r","object":"Document.SalesOrder"}' | grep -o '"writes_to":\[[^]]*\]'     # без лишнего параметра
down
