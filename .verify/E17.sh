mini r; git -C r init -q; git -C r add -A; git -C r -c user.name=t -c user.email=t@example.invalid commit -qm 1
up r bsl 'git = true'
mcp git_log '{"repo":"r","path":"CommonModules/Нет.bsl"}' | grep -o '"commits":\[\],"limit":[0-9]*\|"hint".*'
mcp get_event_subscriptions '{"repo":"r","event":"BeforeWrit"}' | short 330
down
