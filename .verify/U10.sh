mkdir -p r/src/Configuration r/src/Documents/Order
cat > r/src/Configuration/Configuration.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:Configuration xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000001">
  <name>Demo</name>
  <documents>Document.Order</documents>
</mdclass:Configuration>
X
cat > r/src/Documents/Order/Order.mdo <<'X'
<?xml version="1.0" encoding="UTF-8"?>
<mdclass:Document xmlns:mdclass="http://g5.1c.ru/v8/dt/metadata/mdclass" uuid="a0000000-0000-0000-0000-000000000003">
  <name>Order</name>
  <tabularSections uuid="a0000000-0000-0000-0000-000000000005">
    <name>Goods</name>
    <synonym>
      <key>ru</key>
      <value>Товары</value>
    </synonym>
  </tabularSections>
</mdclass:Document>
X
up r bsl
mcp get_object_structure '{"repo":"r","full_name":"Document.Order"}' | grep -o '"tabular_sections":\[{.*"name":"Goods"[^]]*\]'
down
