"""Что останавливает выпуск, а что нет. Без сервера и сети: python -m unittest discover tests/release_scan"""

from __future__ import annotations

import copy
import http.client
import socket
import subprocess
import sys
import tempfile
import unittest
from pathlib import Path
from unittest import mock

import scan
from cimap import release, report
from cimap.lab import Lab, fields
from cimap.server import Stand, free_port


def check(cid: str, status: str = "pass", **kw) -> dict:
    return {"id": cid, "title": cid, "status": status, "tool": None, "param": None, "area": "answer", "sev": "major", "cause": cid, "actual": "", **kw}


def rep(version: str, *checks: dict) -> dict:
    schema = {"t": {"description": "", "required": ["q"], "params": {p: {"type": "string", "description": "", "enum": []} for p in ("q", "tz")}}}
    answer = {"tool": "t", "args": {}, "answer": "{}", "fields": ["rows", "rows[].line", "rows[].path"]}
    return {"version": version, "calls": 1, "seconds": 1, "checks": [check("server.alive"), *checks], "schema": schema, "answers": {"t {}": answer}, "index": {}}


CRASH = dict(status="fail", cause="scanner-crash", actual="AttributeError")


class Stops(unittest.TestCase):
    def setUp(self) -> None:
        self.old = rep("1.0.0", check("a"), check("b"), check("t.tz.type", tool="t", param="tz"))
        self.new = copy.deepcopy(self.old)
        self.new["version"] = "1.1.0-local"

    def why(self, accept: tuple = ()) -> dict:
        return scan.stops(self.new, self.old, report.compare(self.new, self.old), list(accept))[1]

    def drop(self, cid: str) -> None:
        self.new["checks"] = [c for c in self.new["checks"] if c["id"] != cid]

    def test_same(self) -> None:
        self.assertEqual(self.why(), {})

    def test_regressed(self) -> None:
        self.new["checks"][1]["status"] = "fail"
        self.assertEqual(set(self.why()), {"a"})

    def test_old_failure_does_not_stop(self) -> None:
        for r in (self.old, self.new):
            r["checks"][1]["status"] = "fail"
        self.assertEqual(self.why(), {})

    def test_vanished(self) -> None:
        self.drop("b")
        self.assertEqual(set(self.why()), {"b"})

    def test_param_gone_is_named_once(self) -> None:
        del self.new["schema"]["t"]["params"]["tz"]
        self.drop("t.tz.type")
        self.assertEqual(set(self.why()), {"schema.t.tz"})

    def test_type_and_required(self) -> None:
        self.new["schema"]["t"]["params"]["tz"]["type"] = "integer"
        self.new["schema"]["t"]["required"].append("tz")
        self.assertEqual(self.why(), {"schema.t.tz": "изменилось: тип; стал обязательным"})

    def test_requirement_lifted_does_not_stop(self) -> None:
        self.old["checks"].append(check("t.q.required", tool="t", param="q"))
        self.new["schema"]["t"]["required"] = []
        self.assertEqual(self.why(), {})

    def test_enum(self) -> None:
        was, now = (r["schema"]["t"]["params"]["tz"] for r in (self.old, self.new))
        was["enum"], now["enum"] = ["a", "b"], ["a", "b", "c"]
        self.assertEqual(self.why(), {}, "новое значение никому не мешает")
        now["enum"] = ["a"]
        self.assertEqual(self.why(), {"schema.t.tz": "больше не принимает: b"})

    def test_new_requirement_explains_lost_checks(self) -> None:
        self.new["schema"]["t"]["required"].append("tz")
        self.old["checks"].append(check("t.q.type", tool="t", param="q"))
        self.assertEqual(set(self.why()), {"schema.t.tz"})

    def test_tool_gone(self) -> None:
        self.new["schema"] = {}
        self.drop("t.tz.type")
        self.assertEqual(set(self.why()), {"schema.t"})

    def test_new_optional_param_does_not_stop(self) -> None:
        self.new["schema"]["t"]["params"]["extra"] = {"type": "string", "description": "", "enum": []}
        self.assertEqual(self.why(), {})

    def test_field_gone(self) -> None:
        self.new["answers"]["t {}"]["fields"] = ["rows", "rows[].path"]
        self.assertEqual(set(self.why()), {"field.t.rows[].line"})
        self.new["answers"]["t {}"]["fields"] = ["items"]
        self.assertEqual(set(self.why()), {"field.t.rows"})

    def test_all_fields_gone(self) -> None:
        self.new["answers"]["t {}"]["fields"] = []
        self.assertEqual(set(self.why()), {"field.t.rows"})

    def test_failed_answer_has_no_fields(self) -> None:
        self.new["answers"]["t {}"]["fields"] = None
        self.assertEqual(self.why(), {})

    def test_check_broken_by_answer(self) -> None:
        self.new["checks"].append(check("scanner.crash.f.1", **CRASH))
        self.assertEqual(set(self.why()), {"scanner.crash.f.1"})
        self.old["checks"].append(check("scanner.crash.f.1", **CRASH))
        self.assertEqual(self.why(), {}, "сломана и на прошлой версии: дело в сканере")

    def test_source_parser_does_not_stop(self) -> None:
        self.new["checks"].append(check("scanner.crash.f.1", **CRASH, area="source"))
        self.assertEqual(self.why(), {})

    def test_accepted(self) -> None:
        del self.new["schema"]["t"]["params"]["tz"]
        self.drop("t.tz.type")
        entry = {"id": "schema.t.tz", "baseline": "1.0.0", "reason": "не нужен"}
        self.assertEqual(self.why((entry,)), {})
        self.assertEqual(self.new["verdict"]["accepted"], {"schema.t.tz": "не нужен"})
        self.assertEqual(set(self.why(({**entry, "baseline": "0.9.0"},))), {"schema.t.tz"}, "запись для другой версии")


class TwoRuns(unittest.TestCase):
    def test_flaky_is_marked_and_not_fixed(self) -> None:
        old = rep("1.0.0", check("a"), check("b", "fail"))
        one, two = rep("1.1.0", check("a", "fail"), check("b", "fail")), rep("1.1.0", check("a"), check("b"))
        report.confirm(one, two)
        self.assertEqual({c["id"] for c in one["checks"] if c.get("flaky")}, {"a", "b"})
        diff = report.compare(one, old)
        self.assertEqual((diff["regressed"], diff["fixed"]), ([], []))

    def test_skip_does_not_excuse(self) -> None:
        one, two = rep("1.1.0", check("a", "fail")), rep("1.1.0", check("a", "skip"))
        report.confirm(one, two)
        self.assertEqual(one["checks"][0]["status"], "fail")

    def test_answer_failed_once_takes_fields_from_second_run(self) -> None:
        for first, second, want in ((None, ["a"], ["a"]), (["a"], ["b"], ["a", "b"]), (None, None, None)):
            one, two = rep("1.1.0"), rep("1.1.0")
            one["answers"]["t {}"]["fields"], two["answers"]["t {}"]["fields"] = first, second
            report.confirm(one, two)
            self.assertEqual(one["answers"]["t {}"]["fields"], want)

    def test_broken_once_takes_checks_from_second_run(self) -> None:
        old = rep("1.0.0", check("a"), check("b"))
        one, two = rep("1.1.0", check("scanner.crash.f.1", **CRASH)), rep("1.1.0", check("a"), check("b"))
        report.confirm(one, two)
        self.assertEqual(scan.stops(one, old, report.compare(one, old), [])[1], {})

    def test_server_crash_stays(self) -> None:
        old, full, cut = rep("1.0.0", check("a")), rep("1.1.0", check("a")), rep("1.1.0")
        cut["checks"][0]["status"] = "fail"
        report.crashed(full, cut)
        down, why = scan.stops(full, old, report.compare(full, old), [])
        self.assertEqual((down, why), (["server.alive"], {}))

    def test_crash_while_editing_stays(self) -> None:
        old, full, cut = (rep(v, check("server.edits")) for v in ("1.0.0", "1.1.0", "1.1.0"))
        cut["checks"][1]["status"] = "fail"
        report.crashed(full, cut)
        self.assertEqual(scan.stops(full, old, report.compare(full, old), [])[0], ["server.edits"])


class Hung(unittest.TestCase):
    def test_two_timeouts_in_a_row(self) -> None:
        good = {"ok": True, "kind": "json", "data": {}, "text": "{}"}
        for replies, want in (([TimeoutError("timed out"), good, TimeoutError("timed out")], 0), ([TimeoutError("timed out")] * 3, 1), ([ConnectionRefusedError()] * 3, 0)):
            lab = Lab("", [], [])
            lab.hung = mock.Mock()
            with self.subTest(replies), mock.patch("cimap.lab.McpClient") as client:
                client.return_value.call.side_effect = replies
                for n in range(3):
                    lab.call("t", {"n": n})
                self.assertEqual(lab.hung.call_count, want)


class Summary(unittest.TestCase):
    def test_names_every_reason(self) -> None:
        old, new = rep("1.0.0", check("a", tool="t"), check("b"), check("c")), rep("1.1.0", check("a", "fail", tool="t"), check("c", flaky=True))
        diff = report.compare(new, old)
        scan.stops(new, old, diff, [{"id": "b", "baseline": "1.0.0", "reason": "убрана"}])
        text = report.summary(new, diff)
        for part in ("отвалилось  t: 1", "Принято намеренно  b: убрана", "Нестабильно, прошли только в одном прогоне из двух: 1. c"):
            self.assertIn(part, text)
        scan.stops(new, old, diff, [])
        self.assertIn("  b: проверка раньше проходила", report.summary(new, diff))


class Helpers(unittest.TestCase):
    def test_fields(self) -> None:
        self.assertEqual(fields({"files": {"src/a.py": ["1: x"]}, "rows": [{"a": 1}, {"b": {"c": None}}]}),
                         {"files", "files.*", "rows", "rows[].a", "rows[].b", "rows[].b.c"})

    def test_network_failure_is_unavailable(self) -> None:
        for exc in (OSError("нет сети"), http.client.IncompleteRead(b"")):
            with self.subTest(exc), mock.patch("urllib.request.urlopen", side_effect=exc), mock.patch("time.sleep"):
                self.assertRaises(release.Unavailable, release.fetch, "https://example.invalid/")

    def test_taken_port_is_replaced(self) -> None:
        """Порт заняли между выбором и запуском serve: это не сбой сервера, нужен другой порт."""
        serve = ("import socket, sys, time\ntry:\n    s = socket.create_server(('127.0.0.1', int(sys.argv[1])))\n"
                 "except OSError as e:\n    sys.exit(f'os error {getattr(e, \"winerror\", None) or e.errno}')\ntime.sleep(60)")

        def spawn(stand: Stand, args: list, log: str) -> subprocess.Popen:
            if args[0] == "daemon":
                (stand.home / "daemon.json").write_text("{}", encoding="utf-8")
            port = args[args.index("--port") + 1] if "--port" in args else "0"
            handle = (stand.ws / log).open("ab")
            stand.procs.append((subprocess.Popen([sys.executable, "-c", serve, port], stdout=handle, stderr=handle), handle))
            return stand.procs[-1][0]

        with tempfile.TemporaryDirectory() as tmp, socket.create_server(("127.0.0.1", 0)) as other:
            taken, free = other.getsockname()[1], free_port()
            stand = Stand(Path(sys.executable), Path(tmp), [{"alias": "a", "path": Path(tmp), "language": "python"}])
            with mock.patch.object(Stand, "_spawn", spawn), mock.patch("cimap.server.McpClient"), \
                    mock.patch("cimap.server.free_port", side_effect=[taken, free]), \
                    mock.patch.object(Stand, "states", lambda s: {"a": "ready"} if s.port == free else {}):
                try:
                    self.assertEqual(stand.start(20).port, free)
                finally:
                    stand.stop()


if __name__ == "__main__":
    unittest.main()
