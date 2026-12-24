mkdir -p r/src/Configuration r/src/CommonModules/Orders r/src/Documents/Order r/src/EventSubscriptions/OnOrder
cat > r/src/Configuration/Configuration.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:Configuration xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000001">
  <name>Demo</name>
  <commonModules>CommonModule.Orders</commonModules>
  <eventSubscriptions>EventSubscription.OnOrder</eventSubscriptions>
  <documents>Document.Order</documents>
</mdclass:Configuration>
X
cat > r/src/CommonModules/Orders/Orders.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:CommonModule xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000002">
  <name>Orders</name>
  <server>true</server>
</mdclass:CommonModule>
X
printf 'Процедура OnOrder(Источник, Отказ) Экспорт\nКонецПроцедуры\n' > r/src/CommonModules/Orders/Module.bsl
cat > r/src/Documents/Order/Order.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:Document xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000003">
  <name>Order</name>
</mdclass:Document>
X
cat > r/src/EventSubscriptions/OnOrder/OnOrder.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:EventSubscription xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000004">
  <name>OnOrder</name>
  <source>
    <types>DocumentObject.Order</types>
  </source>
  <event>BeforeWrite</event>
  <handler>CommonModule.Orders.OnOrder</handler>
</mdclass:EventSubscription>
X
up r bsl
mcp get_event_subscriptions '{"repo":"r"}' | grep -o '"source_path":"[^"]*","sources":\[[^]]*\]'
down
