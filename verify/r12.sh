mini c; bsl-indexer index c >/dev/null 2>&1
echo "процедур: $(sql c "select count(*) from functions")"
echo "без слов: $(sql c "select count(*) from functions f join files p on p.id=f.file_id where not exists (select 1 from procedure_enrichment e where e.proc_key = p.path||'::'||f.name and e.terms is not null)")"
