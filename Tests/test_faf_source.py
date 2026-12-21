"""Portable end-to-end checks for the optional local stock-source lookup."""
import os
import subprocess
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

CLI = Path(__file__).resolve().parents[1] / "KnowledgeBase" / "faf_source.py"
SYMBOL = "PeekCurrentFactoryForQueueDisplay"
DEF = "_G." + SYMBOL + " = function(userUnit)"
CALL = "local rows = " + SYMBOL + "(factory)"


class Lookup(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.base = Path(tmp.name)
        self.tree = self.base / "source"
        self.tree.mkdir()

    def run_cli(self, *args, roots=None, status=0, encoding=None):
        roots = [self.tree] if roots is None else roots
        sources = [word for root in roots for word in ("-s", str(root))]
        result = subprocess.run([sys.executable, "-B", str(CLI), *sources, *args],
                                capture_output=True, text=True, encoding=encoding, timeout=15,
                                env=dict(os.environ, PYTHONIOENCODING=encoding) if encoding else None)
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        return result.stdout + result.stderr

    def write(self, name, data):
        file = self.tree / name
        file.parent.mkdir(parents=True, exist_ok=True)
        file.write_bytes(data.encode() if isinstance(data, str) else data)
        return file

    def archive(self, files, filename="lua.nx2"):
        path = self.base / filename
        with zipfile.ZipFile(path, "w", zipfile.ZIP_DEFLATED) as z:
            for name, body in files:
                z.writestr(name, body)
        return path

    def test_stock_shapes_rank_across_paths(self):
        self.write("lua/a.lua", "-- see " + SYMBOL + "\n" + CALL)
        self.write("lua/userInit.lua", DEF)
        out = self.run_cli("find", SYMBOL, "--limit", "2")
        self.assertLess(out.index("userInit.lua:1 def?"), out.index("a.lua:2 call?"))
        self.assertNotIn("a.lua:1 ref?", out)
        self.assertIn("3 matching line(s); showing 2", out)

    def test_examples_do_not_outrank_def_or_caller(self):
        self.write("a.lua", "-- comment: function ProbeQueues(unit)\n"
                   "local example = 'function ProbeQueues(unit)'\n"
                   "local lore = \"call ProbeQueues(factory)\" -- ProbeQueues()")
        self.write("z.lua", "_G.ProbeQueues = function(unit)\n"
                   "function Mock:ProbeQueues() end\nlocal queue = ProbeQueues(factory)")
        single = self.run_cli("find", "ProbeQueues", "--limit", "1")
        self.assertIn("z.lua:1 def?", single)
        both = self.run_cli("find", "ProbeQueues", "--limit", "2")
        self.assertIn("z.lua:1 def?", both)
        self.assertIn("z.lua:3 call?", both)

    def test_fragment_and_exact_boundary(self):
        self.write("sample.lua", "function panel:GetSelectedUnitsNow() end")
        self.run_cli("find", "SelectedUnits", status=1)
        self.assertIn("sample.lua:1 def?", self.run_cli("find", "selectedunits", "--contains"))

    def test_zip_source_ids_read_and_preserve_layers(self):
        self.write("lua/x.lua", "one\ntwo\nthree")
        packed = self.archive([("lua\\x.lua", b"\xef\xbb\xbfA\r\nB\r\nC")], "loose.nx5")
        out = self.run_cli("read", "LUA/X.lua", "--line", "2", "--count", "1", roots=[packed, self.tree])
        self.assertIn("S1 lua/x.lua:2 B", out)
        self.assertIn("S2 lua/x.lua:2 two", out)
        self.assertNotIn("lua/x.lua:3", out)
        self.assertFalse((self.base / "lua").exists())

    def test_path_filter_and_binary_names(self):
        self.write("lua/s.lua", "local Any = 1")
        self.write("other.lua", "Any = true")
        self.write("file.txt", "Any")
        out = self.run_cli("find", "Any", "--path", "lua/s.lua")
        self.assertIn("1 matching line", out)
        self.assertNotIn("other.lua", out)

    def test_absence_window(self):
        self.write("a.lua", "a")
        self.run_cli("read", "a.lua", "--line", "3", status=1)
        self.run_cli("read", "missing.lua", status=1)

    def test_traversal_and_unsafe_ignored(self):
        archive = self.archive([("../escape.lua", "Danger"), ("/escape.lua", "Danger"),
                                ("C:/escape.lua", "Danger"), ("lua/good.lua", "Safe")])
        self.run_cli("find", "Danger", roots=[archive], status=1)
        for name in ("../escape.lua", "/abs.lua", "C:\\abs.lua", "lua//x.lua"):
            with self.subTest(name=name):
                self.run_cli("read", name, status=2)
        self.run_cli("find", "Any.*", status=2)

    def test_duplicate_is_incomplete_not_stable_winner(self):
        path = self.archive([("lua/X.lua", "First"), ("lua/x.lua", "Second")])
        self.assertIn("ambiguous duplicate", self.run_cli("read", "lua/x.lua", roots=[path], status=2))

    def test_bad_and_missing_source_are_incomplete(self):
        broken = self.base / "broken.nx2"
        broken.write_bytes(b"not an archive")
        for path in (broken, self.base / "missing"):
            with self.subTest(path=path):
                self.assertIn("incomplete", self.run_cli("find", "Any", roots=[path], status=2))

    def test_cap_allows_restricted_query(self):
        path = self.archive([("lua/huge.lua", b"x" * (2 * 1024 * 1024 + 1)), ("lua/small.lua", "Tiny")])
        self.assertIn("read limit exceeded", self.run_cli("find", "Tiny", roots=[path], status=2))
        self.assertIn("Tiny", self.run_cli("find", "Tiny", "--path", "lua/small.lua", roots=[path]))

    def test_no_follow_and_controls(self):
        outside = self.base / "outside.lua"
        outside.write_text("Secret")
        try:
            os.symlink(outside, self.tree / "linked.lua")
        except OSError:
            self.skipTest("local symlinks unavailable")
        self.run_cli("find", "Secret", status=1)
        self.write("safe.lua", "Safe\x1b[31m" + "z" * 300)
        out = self.run_cli("find", "Safe")
        self.assertNotIn("\x1b", out)
        self.assertNotIn("z" * 221, out)

    def test_redirected_legacy_console(self):
        self.write("legacy.lua", b"-- hint: \xff\nlocal Demo = 1")
        out = self.run_cli("read", "legacy.lua", encoding="cp1251")
        self.assertIn("legacy.lua:2 local Demo", out)
        self.assertIn(r"\ufffd", out)

    def test_limits(self):
        for args in (("read", "a.lua", "--count", "41"), ("read", "a.lua", "--line", "0"),
                     ("find", "A", "--limit", "0")):
            with self.subTest(args=args):
                self.run_cli(*args, status=2)


if __name__ == "__main__":
    unittest.main()
