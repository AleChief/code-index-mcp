"""Prints one compact block per scan report, so that the results can be read from the log."""
import base64, gzip, json, pathlib, sys

project, version, folder = sys.argv[1:4]
found = sorted(pathlib.Path(folder).rglob("report.json"))
if len(found) != 1:
    print(f"NOREPORT {project} {version}: {len(found)} reports")
    sys.exit(0)
rep = json.loads(found[0].read_text(encoding="utf-8"))
checks, bad = {}, {}
for c in rep["checks"]:
    checks[c["id"]] = [c["status"], c.get("area"), c.get("tool")]
    if c["status"] == "fail":
        bad[c["id"]] = [c.get("sev"), c.get("cause"), str(c.get("title"))[:160], str(c.get("expected"))[:260], str(c.get("actual"))[:320]]
data = {"project": project, "version": version, "line": rep.get("version_line"), "date": rep.get("date"), "seconds": rep.get("seconds"),
        "tools": len(rep.get("schema") or {}), "checks": checks, "bad": bad}
packed = base64.b64encode(gzip.compress(json.dumps(data, ensure_ascii=False).encode("utf-8"), 9)).decode()
parts = [packed[i:i + 6000] for i in range(0, len(packed), 6000)]
print(f"SUM {project} {version}: checks {len(checks)}, fail {len(bad)}, {data['seconds']} s, {data['line']}")
for n, p in enumerate(parts):
    print(f"PACK {project} {version} {n} {len(parts)} {p}")
