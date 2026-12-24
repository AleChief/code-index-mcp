#!/usr/bin/env python3
"""Карта code-index-mcp: что отвалилось в инструментах, параметрах, ответах и индексах.

  python scan.py                                   последний выпуск против предыдущего
  python scan.py --release 1.27.0 --baseline 1.26.0
  python scan.py --binary target/release/bsl-indexer --source . --baseline 1.27.0

Код возврата: 0 - ничего не отвалилось, 1 - отвалилось, 2 - сервер упал,
3 - сканер не смог проверить всё (не скачался выпуск, сломалась сама проверка).
"""

from __future__ import annotations

import argparse
import json
import re
import signal
import sys
import tempfile
import time
import traceback
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

if sys.version_info < (3, 9):
    sys.exit("Нужен Python 3.9 или новее.")

from cimap import checks, index_checks, release, report, selftest, stands, static_checks, static_scan
from cimap.lab import Lab
from cimap.server import remove, tail

HERE = Path(__file__).resolve().parent


def known() -> list[dict]:
    return json.loads((HERE / "known_issues.json").read_text(encoding="utf-8"))


def scan(binary: Path, source: Path | None, version: str, keep: bool) -> dict:
    started = time.monotonic()
    tempfile.tempdir = None
    ws = Path(tempfile.mkdtemp(prefix="cimap-")).resolve()
    tempfile.tempdir = str(ws)  # копии баз лежат там же и удаляются вместе со стендом
    line = release.binary_version(binary)
    print(f"Проверяю {line} ({binary})")
    try:
        stand = stands.build(binary, ws / "stand")
        lab = Lab("", [], known())
        with ThreadPoolExecutor(6) as pool:
            jobs = [pool.submit(index_checks.incremental, lab, binary, ws / f"incr_{k}", k) for k in ("poly", "cfg", "edt")]
            jobs.append(pool.submit(index_checks.crashes, lab, binary, ws / "crash"))
            parsed = pool.submit(static_scan.Project, source) if source else None
            try:
                with stand:
                    stands.settle(stand)
                    lab.url = f"http://127.0.0.1:{stand.port}/mcp"
                    lab.schema = {t["name"]: t for t in stand.client.list_tools()}
                    checks.run(lab, ws / "stand")
                    dead = stand.alive()
                    lab.add("server.alive", "Сервер и демон пережили все вызовы", not dead, area="tool", sev="crit", cause="server-down", expected="оба процесса работают",
                            actual=f"упали: {dead}\n" + "\n".join(tail(ws / "stand" / f"{d}.log", 12) for d in dead))
                    index_checks.run_static(lab, ws / "stand")
                    checks.guard(lab, lambda: selftest.run(lab, ws / "stand"))
            except (RuntimeError, OSError, KeyError) as exc:
                lab.add("server.start", "Сервер запускается и индексирует эталонные репозитории", False, area="tool", sev="crit", cause="server-down", expected="все репозитории готовы", actual=f"{type(exc).__name__}: {exc}")
            static = {"tools": {}, "tables": {}, "raw_errors": [], "acceptance_missing": []}

            def sources() -> None:
                static.update(static_scan.scan(source, {n: list(lab.params(n)) for n in lab.schema}, parsed.result()))
                static_checks.run(lab, static)
            if parsed:
                checks.guard(lab, sources)
            for j in jobs:
                checks.guard(lab, j.result)
        return report.build(lab, static, ws / "stand", version, line, time.monotonic() - started)
    finally:
        if keep:
            print(f"Стенд сохранён: {ws}")
        else:
            remove(ws)


def by_version(version: str, args: argparse.Namespace) -> dict:
    """Отчёт версии: готовый из results или новый прогон."""
    path = args.out / version / "report.json"
    if path.is_file() and not args.fresh:
        return json.loads(path.read_text(encoding="utf-8"))
    binary, source = release.get(version, args.cache)
    rep = scan(binary, source, version, args.keep)
    save(rep, None, args.out / version)
    return rep


def save(rep: dict, diff: dict | None, folder: Path) -> list[Path]:
    folder.mkdir(parents=True, exist_ok=True)
    (folder / "report.json").write_text(json.dumps(rep, ensure_ascii=False, separators=(",", ":")), encoding="utf-8")
    (folder / "summary.txt").write_text(report.summary(rep, diff) + "\n", encoding="utf-8")
    report.html(rep, diff, folder / "map.html")
    return report.drafts(rep, diff, folder / "new_issues")


def stops(rep: dict, base: dict | None, diff: dict | None) -> tuple[list[str], list[str]]:
    """Из-за чего выпуск нельзя публиковать: (сервер упал, проверки отвалились).

    Проверки исходного кода не в счёт: они зависят от того, как написан код, а не от ответов."""
    was = {c["id"] for c in base["checks"] if c["status"] == "fail"} if base else set()
    by = {c["id"]: c for c in rep["checks"]}
    down = [i for i in ("server.start", "server.alive") if by.get(i, {}).get("status") == "fail" and i not in was]
    return down, [i for i in diff["regressed"] if by[i]["area"] != "source"] if diff else []


def main() -> int:
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(143))  # чтобы убрать за собой и при отмене прогона
    for s in (sys.stdout, sys.stderr):
        s.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--release", metavar="X.Y.Z", help="версия выпуска; по умолчанию последняя")
    ap.add_argument("--binary", type=Path, help="своя сборка bsl-indexer вместо выпуска")
    ap.add_argument("--source", type=Path, help="исходники этой сборки: корень репозитория с папкой crates")
    ap.add_argument("--baseline", metavar="X.Y.Z|report.json|no", help="с чем сравнить; по умолчанию предыдущий выпуск, no — не сравнивать")
    ap.add_argument("--out", type=Path, default=HERE / "results", help="папка отчётов")
    ap.add_argument("--cache", type=Path, default=HERE / "cache", help="папка скачанных выпусков")
    ap.add_argument("--fresh", action="store_true", help="прогнать прошлую версию заново, даже если её отчёт уже есть")
    ap.add_argument("--keep", action="store_true", help="не удалять временный стенд")
    args = ap.parse_args()
    args.out, args.cache = args.out.resolve(), args.cache.resolve()

    if args.binary:
        if not args.binary.is_file():
            ap.error(f"нет файла {args.binary}")
        if args.source and not (args.source / "crates").is_dir():
            ap.error(f"в {args.source} нет папки crates")
        binary, source = args.binary.resolve(), args.source.resolve() if args.source else None
        found = re.search(r"\d+\.\d+\.\d+", release.binary_version(binary))
        number = found.group() if found else "0.0.0"
        version = number + "-local"
    else:
        number = version = (args.release or release.latest()).lstrip("v")
        binary, source = release.get(version, args.cache)

    base = None
    if args.baseline != "no":
        if args.baseline and args.baseline.endswith(".json"):
            base = json.loads(Path(args.baseline).read_text(encoding="utf-8"))
        else:
            prev = (args.baseline or "").lstrip("v") or release.latest(before=number)
            base = by_version(prev, args) if prev else None

    rep = scan(binary, source, version, args.keep)
    diff = report.compare(rep, base) if base else None
    down, regressed = stops(rep, base, diff)
    if down or regressed:
        print(f"Не прошло то, что проходило раньше: {len(down) + len(regressed)}. Проверяю ещё раз, чтобы отсеять случайность.")
        again = scan(binary, source, version, args.keep)
        if down and not stops(again, base, None)[0]:
            rep, again = again, rep
        report.confirm(rep, again)
        diff = report.compare(rep, base) if base else None
        down, regressed = stops(rep, base, diff)
    new = save(rep, diff, args.out / version)
    print()
    print(report.summary(rep, diff))
    print(f"\nКарта: {args.out / version / 'map.html'}")
    if new:
        print(f"Черновики issue по новым причинам ({len(new)}): {args.out / version / 'new_issues'}")
    broken = [c for c in rep["checks"] if c["cause"] == "scanner-crash"]
    if base and any(c["id"] == "server.start" and c["status"] == "fail" for c in base["checks"]):
        broken.append({"title": f"Прошлая версия {base['version']} не запустилась, сравнивать не с чем", "actual": ""})
    for c in broken:
        print(f"Проверено не всё: {c['title']}. {c['actual']}")
    return 2 if down else 1 if regressed else 3 if broken else 0


if __name__ == "__main__":
    try:
        code = main()
    except SystemExit as exc:
        if not isinstance(exc.code, str):
            raise
        print(exc.code, file=sys.stderr)
        code = 3
    except Exception:  # noqa: BLE001 - код 1 значит «отвалилось», сбой сканера с ним путать нельзя
        traceback.print_exc()
        code = 3
    sys.exit(code)
