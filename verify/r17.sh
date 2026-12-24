mini c; { echo '<?xml version="1.0" encoding="UTF-8"?>'; echo '<ConfigDumpInfo xmlns="http://v8.1c.ru/8.3/xcf/dumpinfo" format="Hierarchical" version="2.17">'; echo '<ConfigVersions>'
for i in 1 2 3 4 5; do echo "<Metadata name=\"Catalog.C$i\" id=\"0000000$i-0000-0000-0000-000000000000\" configVersion=\"aa$i\"/>"; done; echo '</ConfigVersions>'; echo '</ConfigDumpInfo>'; } > full.xml
q() { bsl-indexer index c 2>&1 | grep -c "ошибка разбора"; sql c "select count(*) from config_manifest"; }
cp full.xml c/ConfigDumpInfo.xml;             echo "полный файл, ошибок и строк:   " $(q)
head -6 full.xml > c/ConfigDumpInfo.xml;      echo "обрыв между тегами:            " $(q)
head -c 420 full.xml > c/ConfigDumpInfo.xml;  echo "обрыв внутри тега:             " $(q)
