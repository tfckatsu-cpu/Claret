"""Offline FAF discovery fixtures. No client, game, or installed files required."""
import argparse
import json
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import Mock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "KnowledgeBase"))
import faf_discover as discovery
import faf_run as runner

BUILD = dict(resolvedVersion=3841, signature="a1b2c3d", featuredMod="faf")
NATIVE = (b"Supreme Commander v1.50.3841\0\r\n\0Replay v1.9\r\n/maps/SCMP_007/SCMP_007.scmap\0"
          b"\r\n\x1a\0\x02\0\0\0\x04\x05\x02\0\0\0\x04\x05")
WRAPPER = dict(complete=True, version=2, build_signature=BUILD["signature"],
               sim_mods={}, featured_mod="faf", mapname="scmp_007")


class Discover(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        base = Path(tmp.name).resolve()
        local = base / "Local"
        self.host = Mock()
        self.host.fixed.side_effect = lambda path: path.is_absolute()
        self.host.program_data.return_value = base
        self.host.prefs_dir.return_value = local / runner.FA_USER
        self.root, self.retail, self.vault = base / "FAForever", base / "Game", base / "User Data"
        self.cache = local / "FAForever" / "FAForever Client" / "cache"
        self.map = self.retail / "maps/SCMP_007"
        for path in (self.root / "replays", self.cache, self.vault / "replays", self.map):
            path.mkdir(parents=True)
        for suffix in (".scmap", "_scenario.lua", "_save.lua", "_script.lua"):
            (self.map / ("SCMP_007" + suffix)).touch()
        self.build = self.root / ".faf_build.json"
        self.build.write_text(json.dumps(BUILD))
        self.config = self.root / "fa_path.lua"
        self.config.write_text(f'fa_path = "{self.retail.as_posix()}"\n'
                               f'custom_vault_path = "{self.vault.as_posix()}"\nGameType = "faf"\n',
                               encoding="utf-8")
        self.native = self.cache / "z.SCFAreplay"
        self.native.write_bytes(NATIVE)
        self.wrapper = self.root / "replays/companion.fafreplay"

    def resolve(self, **args):
        defaults = dict(faf_root=None, retail_root=None, prefs_dir=None, replay=None, expect_build=None,
                        expect_init_sha256=None, map_dir=None, replay_metadata=None)
        a = argparse.Namespace(**(defaults | args))
        return a, discovery.resolve(a, self.host, runner)

    def test_skirmish_skips_replay_search(self):
        self.native.unlink()
        with patch.object(discovery, "_select") as scan:
            a, info = self.resolve(skirmish="SCMP_036")
            scan.assert_not_called()
        self.assertIsNone(a.replay)
        self.assertNotIn("replay", info)

    def test_selects_compatible_native_and_reports_limits_of_evidence(self):
        for name, data in [("a", NATIVE.replace(b"3841", b"3840")),
                           ("b", NATIVE.replace(b"SCMP_007", b"Missing")),
                           ("c", NATIVE.replace(b"\x04\x05", b"\x04\x04")),
                           ("d", NATIVE.replace(b"SCMP_007/", b"../"))]:
            (self.cache / (name + ".scfareplay")).write_bytes(data)
        (self.root / "replays/other.scfareplay").write_bytes(NATIVE)
        a, info = self.resolve()
        self.assertEqual((a.expect_build, a.expect_init_sha256), (3841, runner.AUDITED_INIT_SHA256))
        self.assertIsNone(a.map_dir)
        self.assertEqual(Path(a.replay), self.native)
        self.assertEqual(Path(info["retail_root"]), self.retail)
        self.assertEqual(Path(info["prefs_dir"]), self.host.prefs_dir())
        self.assertEqual(info["build_signature"], BUILD["signature"])
        self.assertEqual(info["replay_signature_status"], "unverified_native")
        json.dumps(info)

    def test_vault_fallback_requires_every_retail_map_file(self):
        self.native.unlink()
        candidate = self.vault / "replays/test.scfareplay"
        candidate.write_bytes(NATIVE)
        self.assertEqual(Path(self.resolve()[0].replay), candidate)
        for path in list(self.map.iterdir()):
            with self.subTest(path=path.name):
                path.unlink()
                with self.assertRaisesRegex(runner.Invalid, "no_compatible_retail_replay"):
                    self.resolve()
                path.touch()

    def test_scan_is_bounded(self):
        (self.cache / "a.scfareplay").write_bytes(b"bad")
        with patch.object(discovery, "MAX_REPLAYS", 1):
            with self.assertRaisesRegex(runner.Invalid, "no_compatible_retail_replay"):
                self.resolve()
        with patch.object(discovery, "MAX_ENTRIES", 0):
            with self.assertRaisesRegex(runner.Invalid, "no_compatible_retail_replay"):
                self.resolve()

    def test_explicit_native_and_custom_map_are_never_replaced(self):
        self.config.unlink()
        custom = self.vault / "maps/Custom"
        custom.mkdir(parents=True)
        self.native.write_bytes(NATIVE.replace(b"SCMP_007", b"Custom"))
        explicit = dict(replay=self.native, map_dir=custom, faf_root=self.root, retail_root=self.retail,
                        prefs_dir=self.host.prefs_dir(), expect_build=3841, expect_init_sha256="wrong")
        a, _ = self.resolve(**explicit)
        for name, value in explicit.items():
            self.assertEqual(getattr(a, name), value)  # preflight will check the supplied pin and map
        with self.assertRaisesRegex(runner.Invalid, "explicit_replay_required"):
            self.resolve(map_dir=custom)

    def test_client_config_is_data_only(self):
        for expr in ['fa_path = run()', 'fa_path = "a" .. "b"', 'fa_path = "a"\nfa_path = "b"',
                     '--[[\nfa_path = "a"\n]]']:
            self.config.write_text(expr)
            with self.assertRaisesRegex(runner.Invalid, "unsupported_fa_path_lua"):
                self.resolve()
        self.assertEqual(discovery._paths(rb"fa_path = 'D:\\Steam\\Game'")["fa_path"], r"D:\Steam\Game")

    def test_installed_identity_must_be_unambiguous_and_audited(self):
        with self.assertRaisesRegex(runner.Invalid, "installed_build_mismatch"):
            self.resolve(expect_build=3840)
        for change in (dict(featuredMod="other"), dict(resolvedVersion=3840), dict(signature=None)):
            self.build.write_text(json.dumps(BUILD | change))
            with self.assertRaises(runner.Invalid):
                self.resolve()
        self.build.write_text('{"signature":"bad",' + json.dumps(BUILD)[1:])
        with self.assertRaisesRegex(runner.Invalid, "invalid_discovery_json"):
            self.resolve()

    def test_companion_only_checks_declarations(self):
        with self.assertRaisesRegex(runner.Invalid, "explicit_replay_required"):
            self.resolve(replay_metadata=self.wrapper)
        for name in ("", "scmp_007"):
            self.wrapper.write_bytes(json.dumps(WRAPPER | dict(mapname=name)).encode() + b"\nopaque")
            _, info = self.resolve(replay=self.native, replay_metadata=self.wrapper)
            self.assertEqual(info["replay_signature_status"], "metadata_match_payload_unverified")

    def test_rejects_mismatched_incomplete_or_unbounded_companion(self):
        headers = [json.dumps(WRAPPER | change).encode() + b"\nopaque"
                   for change in (dict(complete=False), dict(sim_mods={"uid": "sim"}),
                                  dict(build_signature="deadbee"), dict(featured_mod="other"),
                                  dict(mapname="other"))]
        headers += [b" " * discovery.HEADER_LIMIT + b"\nopaque", json.dumps(WRAPPER).encode() + b"\n"]
        for data in headers:
            self.wrapper.write_bytes(data)
            with self.assertRaises(runner.Invalid):
                self.resolve(replay=self.native, replay_metadata=self.wrapper)


if __name__ == "__main__":
    unittest.main()
