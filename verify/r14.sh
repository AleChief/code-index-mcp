mini c; bsl-indexer index c >/dev/null 2>&1; q() { sql c "select count(*) from metadata_objects"; }; echo "было:                $(q)"
rm c/Configuration.xml; up c bsl; sleep 3; down;                                                     echo "под демоном:         $(q)"
bsl-indexer index c >/dev/null 2>&1;                                                                 echo "после index:         $(q)"
rm -r c/.code-index; up c bsl; down;                                                                 echo "индекс с нуля:       $(q)"
