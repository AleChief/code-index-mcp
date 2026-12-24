mkdir p; echo 'def f(): pass' > p/a.py; up p python; sleep 2
mcp get_object_structure '{"repo":"r","full_name":"Catalog.A"}' | short 90; sql p "select * from index_state where key='extras_build_complete'"; down
