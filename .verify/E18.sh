py r; git -C r init -q; git -C r add -A; git -C r -c user.name=t -c user.email=t@example.invalid commit -qm 1
sed -i 's/return order_id/return order_id + 1/' r/a.py; git -C r -c user.name=t -c user.email=t@example.invalid commit -qam 2
up r python 'git = true'
mcp git_changed_functions '{"repo":"r","from":"HEAD~1","include_entry_points":true}' | grep -o '"reason":"[^"]*"'
down
