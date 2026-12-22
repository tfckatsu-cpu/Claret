"""Replay event, evidence and image checks without starting a game or reading a desktop."""
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "KnowledgeBase"))
import faf_run as runner
import faf_scenario as qa

SOURCE = b"-- checks: opened\n-- frames: open\nfunction Run(qa) end\n"


class ScenarioTest(unittest.TestCase):
    def setUp(self):
        directory = tempfile.TemporaryDirectory()
        self.addCleanup(directory.cleanup)
        self.job = Path(directory.name)
        self.log = self.job / "game.log"
        self.scene = qa.Scenario(SOURCE, True)
        self.event = "info: " + self.scene.prefix
        self.smoke = f"info: FAF-SMOKE/1 {self.scene.run} {qa.UID} "
        self.start = (self.smoke + "probe\n" + self.smoke + "hook\n"
                      + self.event + "ready 1280 800 1.25 replay -1\n")
        self.finish = "".join(self.smoke + "pass " + name + "\n" for name in self.scene.checks)
        self.finish += self.smoke + "end\n"
        self.frame = self.event + "capture open 1 4 5 84 65 12.60\n"

    def test_partial_tail_and_single_capture(self):
        self.log.write_bytes((self.start + self.frame[:-1]).encode())
        with patch.object(qa, "bounded_capture", return_value="saved") as capture:
            self.assertFalse(self.scene.poll(self.job, 42, 100))
            capture.assert_not_called()
            with self.log.open("ab") as stream:
                stream.write(("\n" + self.event + "rect panel 4 5 84 65 0.75 0\n" + self.finish).encode())
            self.assertTrue(self.scene.poll(self.job, 42, 100))
            self.assertTrue(self.scene.poll(self.job, None, 100))
            capture.assert_called_once()
        result = {}
        self.assertTrue(self.scene.report(self.job, result))
        self.assertEqual(result["frames"][0]["crop"], "01-open.crop.png")
        self.assertEqual(result["geometry"]["panel"]["alpha"], 0.75)
        self.assertEqual(result["visual"], "frames_saved_unreviewed")

    def test_missing_stale_late_and_unexpected_frames_fail(self):
        for frame in ("", self.frame, self.frame.replace("open 1", "other 1"), self.frame * 2):
            with self.subTest(frame=frame), patch.object(qa, "bounded_capture", return_value="stale_or_wrong_frame"):
                scene = qa.Scenario(SOURCE, True)
                data = (self.start + frame + self.finish).replace(self.scene.run, scene.run)
                self.log.write_bytes(data.encode())
                scene.poll(self.job, 42, 100)
                self.assertFalse(scene.report(self.job, {}))
        self.log.write_bytes((self.start + self.frame + self.finish).encode())
        self.scene.poll(self.job, None, 100)
        self.assertEqual(self.scene.images[0]["status"], "process_already_exited")
        self.assertFalse(self.scene.report(self.job, {}))

    def test_state_only_uses_the_same_closed_log_verifier(self):
        for action in ("pass opened", "fail opened", "pass unexpected"):
            scene = qa.Scenario(SOURCE, False)
            data = (self.start + self.finish).replace(self.scene.run, scene.run).replace("pass opened", action)
            self.log.write_bytes(data.encode())
            self.assertTrue(scene.poll(self.job, 42, 100))
            self.assertEqual(scene.report(self.job, {}), action == "pass opened")

    def test_wrong_mode_or_observer_cannot_pass_as_a_local_player(self):
        for mode, focus in (("skirmish", -1), ("replay", 1), ("skirmish", 1)):
            scene = qa.Scenario(SOURCE, False, skirmish=True)
            data = (self.start + self.finish).replace(self.scene.run, scene.run)
            self.log.write_bytes(data.replace("replay -1", f"{mode} {focus}").encode())
            scene.poll(self.job, 42, 100)
            self.assertEqual(scene.report(self.job, {}), mode == "skirmish" and focus > 0)

    def test_reject_unsafe_names_and_collisions(self):
        for source in (b"", SOURCE.replace(b"open\n", b"../crop\n"), SOURCE.replace(b"opened", b"profile"),
                       SOURCE.replace(b"opened", b"a a"), SOURCE + b"-- checks: more\n"):
            with self.assertRaises(qa.Invalid):
                qa.Scenario(source, True)

    def test_marker_tolerates_color_rounding_but_rejects_other_states_and_runs(self):
        pixels = bytearray(16 * 8 * 4)
        tag = qa.frame_tag(123, 32)
        for i, color in enumerate(tag):
            row, col = divmod(i, 4)
            start = ((row * 4 + 2) * 16 + col * 4 + 2) * 4
            pixels[start:start + 3] = bytes(245 if c else 10 for c in bytes.fromhex(color)[::-1])
        self.assertTrue(qa.marked(pixels, 16, tag))
        self.assertFalse(qa.marked(pixels, 16, qa.frame_tag(123, 31)))
        self.assertFalse(qa.marked(pixels, 16, qa.frame_tag(321, 32)))

    def test_staged_probe_is_disposable(self):
        qa.stage(self.job, self.scene, "FAFQA-test", 1.25, (1280, 800))
        folder = self.job / "vault/mods" / qa.FOLDER
        runner.mod_manifest(folder, qa.UID)
        self.assertEqual((folder / "scenario.lua").read_bytes(), SOURCE)
        self.assertIn(self.scene.run, (folder / "config.lua").read_text())
        self.log.touch()
        self.assertTrue(runner.cleanup_stage(self.job))
        self.assertFalse(folder.exists())
        self.assertTrue(self.log.is_file())

    def test_stock_build_without_version_getter_and_target_hook(self):
        path = "/mods/example/hook/lua/ui/game/gamemain.lua"
        plan = dict(hooks=[path], uids=[], map_names=["folder", "map"])
        stamp = "debug: Lua user environment initialized with game version 3841, game type FAF and at commit hash "
        text = stamp + "1" * 40 + "\ninfo: Hooked /lua/ui/game/gamemain.lua with " + path
        self.log.write_bytes(text.encode())
        self.assertFalse(runner.log_summary(self.job, plan, 3841)["required_hooks"][path])
        self.log.write_bytes((text + "\nwarning: attempt to index a nil value\n").encode())
        result = runner.log_summary(self.job, plan, 3841)
        self.assertTrue(result["lua_build_stamp_seen"])
        self.assertTrue(result["required_hooks"][path])
        self.assertEqual(result["lua_fault_lines"], [3])

    def test_stock_icon_warning_does_not_mask_subsequent_ui_faults(self):
        self.log.write_bytes(b"warning: Blueprints.lua - Unable to load icons from mod 'example'\n"
                             b"warning: Unable to find file /mods/example/mod_icons.lua\n"
                             b"warning: stack traceback:\ninfo: Active mods in session:\n"
                             b"warning: stack traceback:\n")
        result = runner.log_summary(self.job, dict(uids=[], map_names=["folder", "map"]), 3841)
        self.assertEqual(result["stock_icon_warning_lines"], [2])
        self.assertEqual(result["lua_fault_lines"], [5])


if __name__ == "__main__":
    unittest.main()
