"""End-to-end checks for the public local stock-source lookup."""
import hashlib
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

    def run_cli(self, *args, roots=None, status=0, encoding=None, separate=False):
        roots = [self.tree] if roots is None else roots
        sources = [word for root in roots for word in ("-s", str(root))]
        result = subprocess.run([sys.executable, "-B", str(CLI), *sources, *args],
                                capture_output=True, text=True, encoding=encoding, timeout=15,
                                env=dict(os.environ, PYTHONIOENCODING=encoding) if encoding else None)
        self.assertEqual(result.returncode, status, result.stdout + result.stderr)
        self.assertNotIn("Traceback", result.stderr)
        return (result.stdout, result.stderr) if separate else result.stdout + result.stderr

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

    def test_rank_and_limit_do_not_depend_on_container_order(self):
        files = [("lua/Z.lua", "function Probe() end\nProbe()\n-- Probe"),
                 ("lua/aa/n.lua", "function Probe() end\nProbe()"),
                 ("lua/aA.lua", "function Probe() end\n" + "\n" * 7 +
                  "Probe()\n" + "\n" * 2 + "Probe()"),
                 ("lua/M.lua", "-- Probe")]
        for path, data in reversed(files):
            self.write(path, data)
        roots = [self.tree, self.archive(files, "forward.nx2"),
                 self.archive(reversed(files), "reverse.nx2")]
        order = ["lua/aA.lua:1 def?", "lua/aa/n.lua:1 def?", "lua/Z.lua:1 def?",
                 "lua/aA.lua:9 call?", "lua/aA.lua:12 call?", "lua/aa/n.lua:2 call?",
                 "lua/Z.lua:2 call?", "lua/M.lua:1 ref?", "lua/Z.lua:3 ref?"]
        for limit, expected in [(1, order[:1]), (2, [order[0], order[3]]),
                                (4, order[:4]), (12, order)]:
            for root in roots:
                with self.subTest(root=root.name, limit=limit):
                    out = self.run_cli("find", "prob", "--contains", "--limit", str(limit), roots=[root])
                    rows = [" ".join(s.split(" ")[1:3]) for s in out.splitlines()
                            if any(tag in s for tag in (" def? ", " call? ", " ref? "))]
                    self.assertEqual(rows, expected)
                    self.assertIn("9 matching line(s); showing %d" % len(expected), out)

    def test_clipped_find_excerpt_contains_the_ranked_hit(self):
        # The quoted occurrence is not the reason for the call? rank.
        self.write("calls.lua", 'local note = "Probe(old) ' + 'x' * 310 +
                   '"; Probe(actual) -- ' + 'z' * 300)
        self.write("decl.lua", '-- ' + 't' * 320 + ' MyProbeName\n' +
                   'function ' + 'L' * 310 + 'prObE' + 'R' * 310 + '() end')
        out = self.run_cli("find", "probe", "--contains", "--limit", "3")
        rows = [s.split(" ", 3)[-1] for s in out.splitlines() if
                any(tag in s for tag in (" def? ", " call? ", " ref? "))]
        self.assertEqual(len(rows), 3)
        for row, hit in zip(rows, ["prObE", "Probe(actual)", "MyProbeName"]):
            self.assertIn(hit, row)
            self.assertIn("...", row)
            self.assertLessEqual(len(row), 220)
        self.assertNotIn("Probe(old)", rows[1])

    def test_incomplete_layer_has_no_partial_rows_or_count(self):
        good = self.archive([("lua/a.lua", "Demo(healthy)")], "good.nx2")
        bad = self.archive([("lua/A.lua", "Demo(first)"), ("lua/a.lua", "Demo(second)")], "bad.nx2")
        for command in [("find", "Demo"), ("read", "lua/a.lua")]:
            for roots in ([bad, good], [good, bad]):
                bad_id = "S%d" % (roots.index(bad) + 1)
                good_id = "S%d" % (roots.index(good) + 1)
                with self.subTest(command=command, bad_id=bad_id):
                    out, err = self.run_cli(*command, roots=roots, status=2, separate=True)
                    self.assertIn(bad_id + " incomplete: ambiguous duplicate", err)
                    self.assertNotIn(bad_id + " ", out)
                    self.assertIn(good_id + " lua/a.lua:1", out)
                    self.assertIn("Demo(healthy)", out)
                    self.assertNotIn("Demo(first)", out)
                    self.assertNotIn("Demo(second)", out)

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

    def test_info_reports_only_each_layers_declared_identity(self):
        sha = "0123456789abcdef" * 2 + "01234567"
        packed = self.archive([("LUA\\version.lua",
                                ("\ufeff-- header\r\nlocal GameType = 'FAF' -- deploy\r\n"
                                 "local Commit = '%s'\r\nlocal Version = \"3841\"\r\n" % sha).encode())])
        self.write("lua/version.lua", "local Commit = 'unknown'\nlocal Version = '3840'\n")
        empty = self.base / "overlay"
        empty.mkdir()
        out = self.run_cli("info", roots=[packed, self.tree, empty])
        self.assertIn('S1 LUA/version.lua:4 Version="3841"', out)
        self.assertIn('S1 LUA/version.lua:2 GameType="FAF"', out)
        self.assertIn('S1 LUA/version.lua:3 Commit="%s"' % sha, out)
        self.assertIn('S2 lua/version.lua:2 Version="3840"', out)
        self.assertIn('S2 lua/version.lua:1 Commit="unknown"', out)
        self.assertIn('S3 lua/version.lua not found', out)
        self.assertNotIn(str(self.base), out)

    def test_info_leaves_unknown_dynamic_and_ambiguous_stamps_unverified(self):
        self.run_cli("info", status=1)
        for header in ("local Version = FormatBuild()\n",
                       "-- local Version = '1111'\nlocal Version = 'unknown'\n",
                       "local Version = '1111'\nlocal Version = '2222'\n",
                       "local Version = '1111'\nVersion = FormatBuild()\n",
                       "--[==[\nlocal Version = '1111'\n]==]\n",
                       "local Example = [[\nlocal Version = '1111'\n]]\n",
                       "local Commit = 'unknown' --[[\nlocal Version = '1111'\n]]\n"):
            with self.subTest(header=header):
                self.write("lua/version.lua", header)
                out = self.run_cli("info", status=1)
                self.assertIn("No numeric Version header literal", out)
                self.assertNotIn('Version="1111"', out)

    def test_empty_source_is_not_the_current_working_directory(self):
        self.assertIn("empty source", self.run_cli("find", "Any", roots=[""], status=2))

    def test_locate_compare_then_read_one_minimap_callback(self):
        virtual = "lua/ui/game/minimap.lua"
        stock = b"function SetMinimapZoom(level)\r\nend\r\nSetMinimapZoom(1)\r\n"
        packed = self.archive([(virtual.replace("/", "\\"), stock)])
        self.write(virtual, "function SetMinimapZoom(scale)\nend")
        out = self.run_cli("locate", virtual.upper(), roots=[packed, self.tree])
        self.assertIn("S1 candidate %s bytes=%d sha256=%s" %
                      (virtual, len(stock), hashlib.sha256(stock).hexdigest()), out)
        self.assertIn("S2 candidate " + virtual, out)
        self.assertNotIn("SetMinimapZoom", out)  # No file dump and no implied winner
        out = self.run_cli("find", "SetMinimapZoom", "--path", virtual, "--limit", "2", roots=[packed])
        self.assertIn("minimap.lua:1 def?", out)
        self.assertIn("minimap.lua:3 call?", out)
        out = self.run_cli("read", virtual, "--line", "3", "--count", "1", roots=[packed])
        self.assertIn("minimap.lua:3 SetMinimapZoom(1)", out)
        self.assertFalse((self.base / "lua").exists())
        self.run_cli("locate", "lua/absent.lua", status=1)
        self.run_cli("locate", "../escaped.lua", status=2)

    def test_introspection_never_reports_a_winner_for_duplicate_matches(self):
        packed = self.archive([("LUA/version.lua", "local Version = '1111'"),
                               ("lua/version.lua", "local Version = '2222'")])
        for command in (("locate", "Lua/version.lua"), ("info",)):
            with self.subTest(command=command):
                out = self.run_cli(*command, roots=[packed], status=2)
                self.assertIn("ambiguous duplicate", out)
                self.assertNotIn("S1 candidate", out)
                self.assertNotIn('Version="', out)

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
