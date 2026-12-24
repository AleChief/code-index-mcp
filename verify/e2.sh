mkdir -p c/CommonTemplates/Схема/Ext; T=c/CommonTemplates/Схема/Ext/Template.xml
echo '<?xml version="1.0"?><MetaDataObject><Configuration><ChildObjects><CommonTemplate>Схема</CommonTemplate></ChildObjects></Configuration></MetaDataObject>' > c/Configuration.xml
echo '<?xml version="1.0"?><MetaDataObject><CommonTemplate><Properties><Name>Схема</Name></Properties></CommonTemplate></MetaDataObject>' > c/CommonTemplates/Схема.xml
echo '<DataCompositionSchema/>' > $T; up c bsl
python3 -c 'n=100000; print("<DataCompositionSchema>"+"<a>"*n+"</a>"*n+"</DataCompositionSchema>")' > $T
for i in $(seq 100); do kill -0 $DP 2>/dev/null || break; sleep 0.1; done   # ждать падения до 10 с
kill -0 $DP 2>/dev/null && { echo "демон жив"; down; } || { echo "демон упал"; tail -2 $CODE_INDEX_HOME/out.log; }
