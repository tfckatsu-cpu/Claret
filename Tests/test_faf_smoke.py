"""Public smoke-evidence CLI against synthetic files only; never launches FAF."""
import json
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest

CLI = Path(__file__).resolve().parents[1] / "KnowledgeBase" / "faf_smoke.py"
RUN = "f1" * 16
UID = "fixture-target-1"
PRIVATE = "not-for-output-PlayerName"
MAP = b"/maps/SCMP_007/SCMP_007.scmap"


def native(path=MAP, gap=b"\r\n"):
    return b"Supreme Commander v1.50.3841\0" + gap + b"\0Replay v1.9\r\n" + path + b"\0\r\n\0"


def marker(event, run=RUN, uid=UID, prefix="info: "):
    return f"{prefix}FAF-SMOKE/1 {run} {uid} {event}\r\n".encode()


class SmokeCLI(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name)

    def call(self, *args, exit=0):
        proc = subprocess.run([sys.executable, "-B", str(CLI), *map(str, args)], cwd=self.root,
                              capture_output=True, timeout=8)
        out = proc.stdout.decode("utf-8")
        self.assertEqual(proc.returncode, exit, out + proc.stderr.decode(errors="replace"))
        self.assertEqual(proc.stderr, b"")
        self.assertNotIn(str(self.root), out)
        self.assertNotIn(PRIVATE, out)
        result = json.loads(out)
        self.assertEqual(result["schema"], 1)
        return result

    def write(self, name, data):
        p = self.root / name
        p.write_bytes(data)
        return p

    def replay(self, data, *flags, exit=0, suffix=".SCFAreplay"):
        p = self.write(PRIVATE + suffix, data)
        return self.call("replay", p, *flags, exit=exit)

    def log(self, data, *names, exit=0, run=RUN, uid=UID):
        p = self.write(PRIVATE + ".log", data)
        expect = [word for n in (names or ("ready",)) for word in ("--expect", n)]
        return self.call("log", p, "--run", run, "--uid", uid, *expect, exit=exit)

    def test_native_build_and_unpacked_map_are_candidates_only(self):
        maps = self.root / "maps"
        folder = maps / "SCMP_007"
        folder.mkdir(parents=True)
        file = folder / "SCMP_007.scmap"
        file.write_bytes(b"fixture, not a loaded map")
        for gap in (b"\r\n", b""):
            data = native(gap=gap)
            answer = self.replay(data, "--expect-build", "3841", "--maps-root", maps)
            self.assertEqual((answer["build"], answer["build_check"], answer["map_check"]),
                             (3841, "match", "regular_file_found"))
            self.assertEqual(answer["status"], "candidate")
            self.assertEqual((self.root / (PRIVATE + ".SCFAreplay")).read_bytes(), data)
        self.assertEqual(file.read_bytes(), b"fixture, not a loaded map")
        self.assertEqual({p.name for p in self.root.iterdir()}, {PRIVATE + ".SCFAreplay", "maps"})

    def test_optional_checks_and_negatives(self):
        a = self.replay(native())
        self.assertEqual((a["build_check"], a["map_check"]), ("not_requested", "not_requested"))
        a = self.replay(native(), "--expect-build", "3840", "--maps-root", self.root, exit=1)
        self.assertEqual((a["status"], a["build_check"], a["map_check"]),
                         ("preflight_not_met", "mismatch", "not_found_in_supplied_root"))

    def test_reject_unsupported_native_paths_and_truncation(self):
        for path in (b"/maps/../a.scmap", b"/maps/pack/CON.scmap", b"/maps/Foo./a.scmap",
                     b"/maps/pack/file:stream.scmap", b"/maps/pack/a/b.scmap",
                     b"//remote/maps/p/a.scmap", b"C:\\maps\\pack\\a.scmap", b"/maps/p/\xff.scmap"):
            with self.subTest(path=path):
                self.assertEqual(self.replay(native(path), exit=2)["status"], "invalid")
        for data in (b"", native()[:-4], b"x" * 65536 + native(), native().replace(b"v1.50", b"v2.50")):
            self.assertEqual(self.replay(data, exit=2)["status"], "invalid")

    def test_reject_links_in_derived_map_path(self):
        folder = self.root / "maps"
        real = self.root / "other"
        real.mkdir()
        (real / "SCMP_007.scmap").write_bytes(b"fixture")
        folder.mkdir()
        try:
            (folder / "SCMP_007").symlink_to(real, target_is_directory=True)
        except (OSError, NotImplementedError):
            self.skipTest("directory symlinks unavailable")
        self.assertEqual(self.replay(native(), "--maps-root", folder, exit=1)["map_check"], "not_plain_directory")

    def test_container_metadata_is_not_a_build(self):
        for complete, method, status, compression in ((True, "zstd", "needs_native", "zstd"),
                (False, None, "declared_incomplete", "unspecified"), (None, "future", "needs_native", "other")):
            header = {"version": 2, "complete": complete, "compression": method, "mapname": "",
                      "host": PRIVATE, "featured_mod_versions": {"1": 3841}, "build_signature": PRIVATE}
            data = json.dumps(header).encode() + b"\n" + b"opaque bytes; payload not inspected"
            a = self.replay(data, "--expect-build", "3841", "--maps-root", self.root, exit=1, suffix=".fafreplay")
            self.assertEqual((a["status"], a["build"], a["map_check"]), (status, None, "not_checked"))
            self.assertEqual((a["declared_container_version"], a["declared_compression"],
                              a["declared_complete"]), (2, compression, complete))

    def test_malformed_container_or_other_file(self):
        for data in (b"{}\nx", b"[]\nx", b'{"version":2}\n', b"not-json\nX", b"x" * 65536 + b"\n"):
            self.assertEqual(self.replay(data, exit=2, suffix=".fafreplay")["status"], "invalid")
        self.assertEqual(self.replay(b"fixture", exit=2, suffix=".bin")["reason"], "unsupported_extension")

    def test_counts_are_whole_log_lines_not_assertions(self):
        data = (b"warning: from " + PRIVATE.encode() + b"\nERROR: runtime\n  WARNING: stack\ninfo: error: text\n"
                + marker("probe") + marker("hook") + marker("pass ready") + marker("pass restored")
                + marker("end") + marker("fail ready", run="cc" * 16))
        a = self.log(data, "ready", "restored", exit=1)
        self.assertEqual(a["status"], "logged_errors")
        self.assertTrue(a["probe_seen"] and a["target_hook_seen"] and a["end_seen"])
        self.assertEqual(a["assertions"], {"ready": "passed", "restored": "passed"})
        self.assertEqual(a["whole_log_severity_lines"], {"error": 1, "warning": 2})
        self.assertEqual((a["native_input"], a["visual"]), ("not_checked", "not_checked"))
        clean = self.log(data.replace(b"ERROR: runtime", b"info: error: quoted"), "ready", "restored")
        self.assertEqual((clean["status"], clean["whole_log_severity_lines"]["warning"]), ("assertions_passed", 2))

    def test_probe_registration_and_other_runs_are_not_target_entry(self):
        data = (marker("probe") + marker("hook", uid="another-mod")
                + marker("hook", run="bb" * 16) + marker("hook", prefix="warning: ")
                + marker("hook", prefix="info: chat: ") + marker("hook", prefix=""))
        a = self.log(data, exit=1)
        self.assertTrue(a["probe_seen"])
        self.assertFalse(a["target_hook_seen"])
        self.assertEqual(a["status"], "incomplete")

    def test_fail_incomplete_duplicate_and_out_of_order_never_pass(self):
        examples = [(["hook", "fail ready", "end"], "assertion_failed"),
                    (["hook", "pass ready"], "incomplete"), (["hook", "end"], "incomplete"),
                    (["pass ready", "hook", "end"], "invalid_sequence"),
                    (["hook", "pass ready", "pass ready", "end"], "invalid_sequence"),
                    (["hook", "pass ready", "end", "fail ready"], "invalid_sequence"),
                    (["hook", "pass ready", "end", "hook", "end"], "invalid_sequence"),
                    (["hook", "pass ready", "fail other", "end"], "invalid_sequence")]
        for sequence, state in examples:
            with self.subTest(sequence=sequence):
                self.assertEqual(self.log(b"".join(marker(s) for s in sequence), exit=1)["status"], state)
        complete = marker("hook") + marker("pass ready") + marker("end")
        self.assertFalse(self.log(complete.rstrip(b"\r\n"), exit=1)["end_seen"])
        self.assertEqual(self.log(complete.replace(b"\r\n", b"\n"))["status"], "assertions_passed")

    def test_missing_data_long_lines_and_explicit_limits(self):
        self.assertEqual(self.log(marker("hook") + marker("pass " + "x" * 8500) + marker("end"),
                                  exit=1)["status"], "invalid_sequence")
        self.assertEqual(self.log(b"", "ready", "ready", exit=2)["reason"], "invalid_run_uid_or_expectation")
        self.assertEqual(self.log(b"", run="reused", exit=2)["reason"], "invalid_run_uid_or_expectation")
        log = self.root / "big.log"
        with log.open("wb") as stream:
            stream.truncate(16 * 1024 * 1024 + 1)
        self.assertEqual(self.call("log", log, "--run", RUN, "--uid", UID, "--expect", "ready",
                                   exit=2)["reason"], "log_too_large")
        self.assertEqual(self.call("replay", self.root / "missing.scfareplay", exit=2)["reason"], "input_unavailable")

    @unittest.skipUnless(hasattr(os, "mkfifo"), "POSIX special file")
    def test_non_regular_input_does_not_block(self):
        fifo = self.root / "fixture.scfareplay"
        os.mkfifo(fifo)
        self.assertEqual(self.call("replay", fifo, exit=2)["reason"], "regular_file_required")


if __name__ == "__main__":
    unittest.main()
