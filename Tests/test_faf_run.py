"""Synthetic runner checks. They do not execute the game, including on Windows."""
import argparse
from contextlib import nullcontext, redirect_stderr, redirect_stdout
import hashlib
import io
import json
import os
import signal
from pathlib import Path
import subprocess
import sys
import tempfile
import unittest
from unittest.mock import Mock, call, patch
import zipfile

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "KnowledgeBase"))
import faf_run as r

BUILD = 3841
UID = "fixture-target"
PRIVATE = b"synthetic unfaked profile witness"
MAP = "SCMP_007"
REPLAY = b"Supreme Commander v1.50.3841\x00\r\n\x00Replay v1.9\r\n/maps/SCMP_007/SCMP_007.scmap\x00\r\n\x00\x02\x00\x00\x00\x04\x05"
LOG = b"""info: Supreme Commander: Forged Alliance Lua version 3841 at faf (fixture)
info: Active mods in session:
info:     "Test candidate"                    v1 (fixture-target)                       by Fixture
info:     Background task "Map loader /maps/SCMP_007/SCMP_007.scmap" finished.
warning: only a fixture warning
"""


class FakeHost:
    def __init__(self, path):
        self.prefs = path
        self.idle_checks = 0

    def prefs_dir(self):
        return self.prefs

    def fixed(self, path):
        return path.is_absolute()

    def ensure_idle(self):
        self.idle_checks += 1

    def lock(self):
        return nullcontext()

    def foreground_guard(self):
        return nullcontext(argparse.Namespace(acquired=False, released=None, samples=0, seen=False))


class Runner(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.root = Path(tmp.name).resolve()
        faf = self.root / "installed-faf"
        retail = self.root / "retail-fa"
        prefs = self.root / "real-settings"
        out = self.root / "private-results"
        mod = self.root / "KnownUI"
        for d in (faf / "bin", faf / "gamedata", prefs, out, mod, retail / "maps" / MAP,
                  retail / "gamedata", retail / "fonts", retail / "movies", retail / "sounds"):
            d.mkdir(parents=True, exist_ok=True)
        for suffix in (".scmap", "_scenario.lua", "_save.lua", "_script.lua"):
            (retail / "maps" / MAP / (MAP + suffix)).write_bytes(b"fixture")
        (retail / "gamedata" / "lua.scd").write_bytes(b"fixture")
        self.exe = faf / "bin" / r.EXE
        with self.exe.open("wb") as f:
            f.write(b"MZ" + bytes(58) + (64).to_bytes(4, "little") + b"PE\0\0\x4c\x01")
            for offset in r.ENGINE_STAMPS:
                f.seek(offset)
                f.write(BUILD.to_bytes(4, "little"))
        init = faf / "bin" / r.INIT
        init.write_bytes(b"-- test fixture, never execute\n")
        (faf / "bin" / "BugSplat.dll").write_bytes(b"never loaded")
        self.pack = faf / "gamedata" / "lua.nx2"
        self.pack_version(BUILD)
        replay = self.root / "Fixture.SCFAreplay"
        replay.write_bytes(REPLAY)
        self.primary = prefs / r.PREFS
        self.primary.write_bytes(PRIVATE)
        self.guard = self.root / "protected-directory"
        self.guard.mkdir()
        (self.guard / "witness").write_bytes(b"original")
        (mod / "mod_info.lua").write_text(f'uid = "{UID}"\nui_only = true\n', encoding="ascii")
        (mod / "Main.lua").write_bytes(b"-- trusted fixture")
        self.host = FakeHost(prefs)
        self.a = argparse.Namespace(expect_build=BUILD, expect_init_sha256=hashlib.sha256(init.read_bytes()).hexdigest(),
                                    seconds=7, window=(1280, 800), ui_scale=1.5, ui_mod=[(UID, str(mod))],
                                    protect=[str(self.guard)], faf_root=str(faf), retail_root=str(retail),
                                    output_root=str(out), prefs_dir=str(prefs), replay=str(replay),
                                    map_dir=None, qualified_test_session=True, allow_shared_cache=False, backup_prefs=False)
        audited = patch.object(r, "AUDITED_INIT_SHA256", self.a.expect_init_sha256)
        audited.start()
        self.addCleanup(audited.stop)
        self.out, self.mod = out, mod

    def pack_version(self, version, name="lua/version.lua"):
        with zipfile.ZipFile(self.pack, "w") as z:
            z.writestr(name, f"local Version = '{version}'\nlocal GameType = 'FAF' -- fixture\n")

    def preflight(self):
        return r.preflight(self.a, self.host)

    def test_preflight_has_no_side_effects(self):
        p = self.preflight()
        self.assertEqual(p["map_names"], (MAP, MAP + ".scmap"))
        self.assertEqual(p["uids"], [UID])
        self.assertFalse(any(self.out.iterdir()))
        self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_quick_preflight_plans_example_without_replay_or_launch(self):
        faf = Path(self.a.faf_root)
        retail = Path(self.a.retail_root)
        (faf / ".faf_build.json").write_text(json.dumps(
            dict(resolvedVersion=BUILD, signature="a1b2c3d", featuredMod="faf")))
        (faf / "fa_path.lua").write_text(f'fa_path = "{retail.as_posix()}"', encoding="utf-8")
        folder = retail / "maps/SCMP_036"
        folder.mkdir()
        for suffix in (".scmap", "_save.lua", "_script.lua"):
            (folder / ("SCMP_036" + suffix)).touch()
        (folder / "SCMP_036_scenario.lua").write_text("type = 'skirmish',\nmap = '/maps/SCMP_036/SCMP_036.scmap',\n")
        kb = Path(r.__file__).parent
        argv = ["faf_run.py", "preflight", "--quick", "--faf-root", str(faf), "--output-root", str(self.out),
                "--ui-mod", "example-ui-1", str(kb / "examples/ExampleUI"),
                "--scenario", str(kb / "scenarios/panel.lua")]
        output = io.StringIO()
        with patch.object(sys, "argv", argv), patch.object(r, "Windows", return_value=self.host), \
                patch.object(r.faf_discover, "_select", side_effect=AssertionError("replay search")), \
                patch.object(r, "run", side_effect=AssertionError("game launch")), redirect_stdout(output):
            self.assertEqual(r.main(), 0, output.getvalue())
        plan = json.loads(output.getvalue())
        self.assertEqual(plan["status"], "candidate")
        self.assertFalse(plan["replay_search"])
        self.assertEqual(plan["expected_uids"], ["example-ui-1", "faf-qa-probe"])
        self.assertIn("/mods/exampleui/hook/lua/ui/game/gamemain.lua", plan["required_hooks"])
        self.assertIn("content", plan["expected_checks"])
        self.assertEqual(plan["expected_frames"], ["open", "closed"])
        self.assertFalse(any(self.out.iterdir()))

    def test_isolated_python_rejects_mixed_modes_before_discovery(self):
        for options in (["--quick", "--replay", "unused"], ["--discover", "--skirmish", ""]):
            result = subprocess.run([sys.executable, "-I", "-B", r.__file__, "preflight", *options,
                                     "--output-root", "unused"], cwd=self.out, capture_output=True)
            self.assertEqual(result.returncode, 2, result.stderr)
            self.assertIn(json.loads(result.stdout)["reason"], ("skirmish_replay_conflict", "invalid_retail_skirmish"))

    def cli(self, *args):
        output = io.StringIO()
        with patch.object(sys, "argv", ["faf_run.py", *args]), redirect_stdout(output):
            return r.main(), json.loads(output.getvalue())

    def test_preview_does_not_touch_install_or_known_folders(self):
        with patch.object(r, "Windows", side_effect=AssertionError("host touched")):
            code, quick = self.cli("access", "--quick")
            self.assertEqual(code, 0)
            self.assertEqual(quick["client_metadata"], [".faf_build.json", "fa_path.lua"])
            self.assertFalse(quick["replay_search"])
            self.assertEqual(self.cli("access", "--quick", "--retail-root", "unused")[1]["client_metadata"],
                             [".faf_build.json"])
            manual = self.cli("access", "--skirmish", MAP)[1]
            self.assertFalse(manual["client_metadata"] or manual["replay_dirs"])
            self.assertCountEqual(manual["retail_mounts_checked_recursively"], ["fonts", "maps", "movies", "sounds"])
            self.assertTrue(self.cli("access", "--discover")[1]["replay_search"])
            self.assertFalse(self.cli("access", "--discover", "--replay", "one")[1]["replay_search"])

    def test_config_cannot_authorize_or_enable_discovery(self):
        path = self.root / "параметры запуска.json"
        with patch.object(r, "Windows", return_value=self.host), patch.object(r, "execute") as launch:
            for flag in ("--qualified-test-session", "--allow-shared-cache", "--backup-prefs", "--quick",
                         "--discover", "--config=more.json"):
                path.write_text(json.dumps([flag]), encoding="utf-8-sig")
                code, result = self.cli("run", "--config", str(path))
                self.assertEqual((code, result["reason"]), (2, "config_requires_explicit_cli_option"))
            path.write_text('{"options":[]}', encoding="utf-8")
            self.assertEqual(self.cli("run", "--config", str(path))[1]["reason"], "invalid_config")
            launch.assert_not_called()

    def test_cases_are_validated_first_and_stop_on_failure(self):
        path = self.root / "case.json"
        args = ["run", "--quick", "--config", str(path), "--case", "1280x800@1:US", "--case", "1600x900@1.25:RU"]
        path.write_text(json.dumps(["--ui-mod", UID, str(self.mod), "--scenario", "one.lua"]), encoding="utf-8-sig")
        with patch.object(r, "Windows", return_value=self.host), patch.object(r, "execute") as launch:
            for spec in ("wrong", "1600x900@3", "640x300@1", "640x480@1:xxx"):
                self.assertEqual(self.cli(*args, "--case", spec)[1]["reason"], "invalid_case")
            launch.assert_not_called()
            launch.side_effect = [(0, dict(status="PASS")), (1, dict(status="FAIL"))]
            code, result = self.cli(*args, "--case", "1024x768@1")
            self.assertEqual((code, result["status"], result["skipped"]), (1, "stopped", 1))
            first, second = [call.args[0] for call in launch.call_args_list]
            self.assertIsNot(first, second)
            self.assertEqual((first.locale, second.locale, second.ui_scale, second.window), ("US", "RU", 1.25, [1600, 900]))
            self.assertEqual(first.ui_mod, [[UID, str(self.mod)]])

    def cancel_matrix(self, phase, failure=None, single=False):
        """Exercise the actual staging, protected checks, cleanup and CLI with a fake game.

        Deliver SIGINT through Python's real installed handler, not just a local boolean.
        The fake produces complete synthetic log evidence for a completed case; Popen is
        forbidden so every counted start is a modelled start, never a FAF process.
        """
        folder = Path(self.a.retail_root) / "maps" / MAP
        (folder / (MAP + "_scenario.lua")).write_text(f"type = 'skirmish',\nmap = '/maps/{MAP}/{MAP}.scmap',\n")
        out = self.out / (phase + ("-" + failure if failure else ""))
        out.mkdir()
        guard_file = self.guard / "witness"
        guard_file.write_bytes(b"original")
        starts, events, jobs = [], [], []
        original_write, original_stage, original_cleanup = r.write_new, r.stage, r.cleanup_stage
        original_prefs, original_snapshot, original_unlink = r.prefs_bytes, r.snapshot, Path.unlink
        original_cases, original_execute = r.cases, r.execute
        previous_handler = signal.getsignal(signal.SIGINT)

        def interrupt():
            if not events:
                events.append(phase)
                signal.raise_signal(signal.SIGINT)
                # Repeated Ctrl+C must not interrupt protected cleanup either.
                if phase == "saved_profile":
                    signal.raise_signal(signal.SIGINT)

        def play(a, host, job, argv, cancelled, scenario):
            r.require(not cancelled[0], "cancelled")  # actual play checks this before launch
            starts.append(a.window)
            jobs.append(job)
            probe = b'info:     "Probe" v1 (faf-qa-probe) by QA\n'
            log = LOG.replace(b"info:     Background", probe + b"info:     Background")
            log += b"info: Hooked /lua/ui/game/gamemain.lua with /mods/fafqaprobe/hook/lua/ui/game/gamemain.lua\n"
            smoke = "info: " + scenario.smoke
            lines = [f'info: Saving replay to "{job / "local.scfareplay"}"', smoke + "probe", smoke + "hook",
                     f"info: {scenario.prefix}ready {a.window[0]} {a.window[1]} {a.ui_scale:g} skirmish 1"]
            lines.extend(smoke + "pass " + name for name in scenario.checks)
            (job / "game.log").write_bytes(log + ("\n".join(lines + [smoke + "end", ""])).encode())
            if failure == "guard_changed":
                guard_file.write_bytes(b"changed, do not restore")
            if failure == "owned_exit_unknown":
                if phase == "play":
                    interrupt()
                raise r.Invalid("owned_process_exit_unconfirmed")
            if phase == "play":
                interrupt()
            return dict(stop="exited", shutdown="exited", process_exit_code=0, game_foreground_seen=False)

        def write(path, data):
            if phase == "backup" and path.name == "private-original-prefs.backup":
                interrupt()
            if path.name == "test-profile.prefs":
                if phase == "saved_profile":
                    interrupt()
                if failure == "prefs_cleanup":
                    raise OSError("synthetic disposable profile save failed")
            result = original_write(path, data)
            if phase == "case_report" and path.name == "result.json":
                interrupt()
            return result

        def stage(*args):
            if phase == "stage":
                interrupt()
                if failure == "stage_invalid":
                    raise r.Invalid("staged_mod_changed")
            return original_stage(*args)

        def prefs(*args):
            if phase == "write_prefs":
                interrupt()
                if failure == "guard_changed":
                    guard_file.write_bytes(b"changed, do not restore")
            return original_prefs(*args)

        def snapshot(*args):
            if phase == "post_exit_guard" and starts:
                interrupt()
            if phase == "write_prefs" and events and failure == "guard_unverified":
                raise r.Invalid("synthetic guard snapshot failed")
            return original_snapshot(*args)

        def unlink(path, *args, **kwargs):
            if phase == "unlink_profile" and path.parent == self.primary.parent and path != self.primary:
                interrupt()
            return original_unlink(path, *args, **kwargs)

        def cleanup(*args):
            if phase == "cleanup":
                interrupt()
            if failure == "stage_cleanup":
                return False
            return original_cleanup(*args)

        def cases(a):
            result = original_cases(a)
            if phase == "before_first":
                interrupt()
            return result

        def execute(*args, **kwargs):
            result = original_execute(*args, **kwargs)
            if phase == "between_cases":
                interrupt()
            return result

        args = ["run", "--faf-root", self.a.faf_root, "--retail-root", self.a.retail_root,
                "--skirmish", MAP, "--expect-build", str(BUILD), "--expect-init-sha256", self.a.expect_init_sha256,
                "--prefs-dir", self.a.prefs_dir, "--ui-mod", UID, str(self.mod), "--output-root", str(out),
                "--protect", str(self.guard), "--qualified-test-session"]
        if not single:
            args += ["--case", "1280x800@1.5", "--case", "1600x900@1.25", "--case", "1024x768@1"]
        with patch.object(r, "Windows", return_value=self.host), patch.object(r, "play", play), \
                patch.object(r, "stage", stage), patch.object(r, "write_new", write), \
                patch.object(r, "prefs_bytes", prefs), patch.object(r, "snapshot", snapshot), \
                patch.object(Path, "unlink", unlink), patch.object(r, "cleanup_stage", cleanup), \
                patch.object(r, "cases", cases), patch.object(r, "execute", execute), \
                patch.object(r.subprocess, "Popen", side_effect=AssertionError("no real process permitted")):
            try:
                code, result = self.cli(*args)
            except KeyboardInterrupt:
                self.fail("SIGINT escaped the runner's cancellation scope")
        self.assertEqual(signal.getsignal(signal.SIGINT), previous_handler, "restore caller's SIGINT handler")
        self.assertEqual(self.primary.read_bytes(), PRIVATE)
        self.assertEqual(guard_file.read_bytes(), b"changed, do not restore" if failure == "guard_changed" else b"original")
        self.assertEqual(events, [] if phase == "normal" else [phase])
        return code, result, starts, out

    def test_cancel_matrix_before_first_or_before_process_start(self):
        for phase in ("before_first", "backup", "stage", "write_prefs"):
            with self.subTest(phase=phase):
                code, result, starts, out = self.cancel_matrix(phase)
                self.assertEqual((code, result["status"], result.get("cancelled"), starts), (2, "stopped", True, []))
                self.assertEqual(result["skipped"], 3 if phase == "before_first" else 2)
                if phase == "before_first":
                    self.assertEqual(result["cases"], [])
                    self.assertFalse(any(out.iterdir()))
                else:
                    self.assertEqual(result["cases"][0]["reason"], "cancelled")
                    self.assertIs(result["cases"][0].get("stage_removed"), True)
                self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_cancel_matrix_after_completed_case_preserves_evidence_and_stops_tail(self):
        for phase in ("play", "post_exit_guard", "saved_profile", "unlink_profile", "cleanup", "case_report", "between_cases"):
            with self.subTest(phase=phase):
                code, result, starts, out = self.cancel_matrix(phase)
                self.assertEqual((code, result["status"], result["skipped"], len(starts)), (2, "stopped", 2, 1))
                self.assertTrue(result.get("cancelled"))
                [completed] = result["cases"]
                self.assertEqual((completed["status"], completed["protected_inputs"]), ("load_verified", "unchanged"))
                self.assertIs(completed.get("stage_removed"), True)
                self.assertIs(completed.get("disposable_prefs_removed"), True)
                [job] = out.iterdir()
                self.assertEqual(json.loads((job / "result.json").read_text())["status"], "load_verified")
                self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_cancel_matrix_keeps_original_protection_cleanup_and_ownership_errors(self):
        for phase, failure, expected, code_expected in (
                ("saved_profile", "guard_changed", "protected_input_changed_no_restore", 2),
                ("saved_profile", "prefs_cleanup", "disposable_cleanup_unverified", 2),
                ("cleanup", "stage_cleanup", None, 1),
                ("play", "owned_exit_unknown", "owned_process_exit_unconfirmed", 2)):
            with self.subTest(failure=failure):
                code, result, starts, _ = self.cancel_matrix(phase, failure)
                self.assertEqual((code, result["status"], result["skipped"], len(starts)), (code_expected, "stopped", 2, 1))
                self.assertTrue(result.get("cancelled"))
                [failed] = result["cases"]
                if expected:
                    self.assertEqual(failed["reason"], expected)
                else:
                    self.assertEqual(failed["status"], "FAIL")
                    self.assertIs(failed.get("stage_removed"), False)
                if failure == "owned_exit_unknown":
                    self.assertIs(failed.get("disposable_prefs_removed"), False)
                    self.assertNotIn("stage_removed", failed)
                elif failure != "prefs_cleanup":
                    self.assertIs(failed.get("disposable_prefs_removed"), True)
                # Only test-generated disposable profiles are removed here so
                # the next synthetic case starts with the same fixture inputs.
                for path in self.primary.parent.iterdir():
                    if path != self.primary:
                        self.assertTrue(path.name.startswith("FAFQA-"))
                        path.unlink()

    def test_cancel_before_launch_preserves_failed_protection_and_cleanup(self):
        for phase, failure, expected, protected, profile_removed, stage_removed in (
                ("write_prefs", "guard_changed", "protected_input_changed_no_restore", "changed", True, True),
                ("write_prefs", "guard_unverified", "protected_input_unverified_no_restore", "unverified", True, True),
                ("write_prefs", "prefs_cleanup", "disposable_cleanup_unverified", "unchanged", False, True),
                ("stage", "stage_cleanup", "stage_cleanup_unverified", "unchanged", None, False),
                ("stage", "stage_invalid", "staged_mod_changed", "unchanged", None, True)):
            with self.subTest(failure=failure):
                code, result, starts, out = self.cancel_matrix(phase, failure)
                self.assertEqual((code, result["status"], result["skipped"], starts), (2, "stopped", 2, []))
                self.assertIs(result.get("cancelled"), True)
                [failed] = result["cases"]
                self.assertEqual((failed.get("reason"), failed.get("protected_inputs")), (expected, protected))
                self.assertIs(failed.get("stage_removed"), stage_removed)
                if profile_removed is None:
                    self.assertNotIn("disposable_prefs_removed", failed)
                else:
                    self.assertIs(failed.get("disposable_prefs_removed"), profile_removed)
                [job] = out.iterdir()
                self.assertEqual(json.loads((job / "result.json").read_text()), failed)
                leftovers = [path for path in self.primary.parent.iterdir() if path != self.primary]
                self.assertEqual(len(leftovers), 1 if profile_removed is False else 0)
                for path in leftovers:
                    self.assertTrue(path.name.startswith("FAFQA-"))
                    path.unlink()

    def test_normal_matrix_and_single_case_late_cancel(self):
        code, result, starts, _ = self.cancel_matrix("normal")
        self.assertEqual((code, result["status"], result["skipped"], len(starts)), (0, "complete", 0, 3))
        self.assertNotIn("cancelled", result)
        code, result, starts, _ = self.cancel_matrix("cleanup", single=True)
        self.assertEqual((code, result["status"], result.get("cancelled"), len(starts)), (2, "load_verified", True, 1))

    def test_cancel_between_foreground_guard_and_spawn_does_not_start(self):
        guard = argparse.Namespace(acquired=False, released=None, samples=0, seen=False)

        @r.contextmanager
        def cancelled_guard():
            signal.raise_signal(signal.SIGINT)
            yield guard

        with r.cancel_flag() as flag, patch.object(self.host, "foreground_guard", side_effect=cancelled_guard), \
                patch.object(r.subprocess, "Popen") as launch, self.assertRaisesRegex(r.Invalid, "cancelled"):
            # This calls the actual play guard + pre-spawn logic.
            launch.side_effect = AssertionError("must not create a child after cancellation")
            r.play(self.a, self.host, self.out, ["never execute"], flag)
        launch.assert_not_called()

    def test_cancel_at_spawn_closes_only_owned_child(self):
        child = Mock(pid=1234, returncode=0)
        child.poll.return_value = None
        def spawn(*args, **kwargs):
            signal.raise_signal(signal.SIGINT)
            return child
        host = Mock()
        guard = argparse.Namespace(acquired=False, released=None, samples=1, seen=False)
        host.foreground_guard.return_value = nullcontext(guard)
        with r.cancel_flag() as flag, patch.object(r.subprocess, "Popen", side_effect=spawn), redirect_stderr(io.StringIO()):
            result = r.play(self.a, host, self.out, ["never execute"], flag)
        self.assertEqual(result["stop"], "cancelled")
        self.assertEqual(result["shutdown"], "closed")
        host.request_close.assert_called_once_with(child)
        child.wait.assert_called_once_with(r.CLOSE_SECONDS)
        child.terminate.assert_not_called()

    def test_prior_unexpected_active_mod_error_is_not_relabelled_cancelled(self):
        child = Mock(pid=1234, returncode=0)
        child.poll.return_value = None
        host = Mock()
        host.foreground_guard.return_value = nullcontext(argparse.Namespace(acquired=False, released=None, samples=1, seen=False))
        (self.out / "game.log").write_bytes(LOG)
        def unexpected(*args):
            signal.raise_signal(signal.SIGINT)
            return True
        with r.cancel_flag() as flag, patch.object(r.subprocess, "Popen", return_value=child), \
                patch.object(r.ActiveMods, "unexpected", side_effect=unexpected), redirect_stderr(io.StringIO()):
            result = r.play(self.a, host, self.out, ["never execute"], flag)
        self.assertEqual(result["stop"], "unexpected_active_mod")
        host.request_close.assert_called_once_with(child)

    def test_doctor_isolated_from_cwd_reports_broken_bundle(self):
        runner = self.out / "faf_run.py"
        runner.write_bytes(Path(r.__file__).read_bytes())
        result = subprocess.run([sys.executable, "-I", "-B", runner, "doctor"], cwd=self.out, capture_output=True)
        self.assertEqual(result.returncode, 2)
        self.assertEqual(json.loads(result.stdout)["reason"], "runner_import_failed")

    @unittest.skipUnless(os.name == "nt", "Windows PowerShell entry point")
    def test_direct_command_under_restricted_policy_and_inherited_path(self):
        shell = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
        env = dict(os.environ, FAF_PYTHON=sys.executable, QA_RUNNER=r.__file__)
        result = subprocess.run([shell, "-NoProfile", "-ExecutionPolicy", "Restricted", "-Command",
                                 "& $env:FAF_PYTHON -I -B $env:QA_RUNNER doctor"], env=env,
                                cwd=self.out, capture_output=True)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertTrue(Path(json.loads(result.stdout)["python"]).samefile(sys.executable))

    @unittest.skipUnless(os.name == "nt", "Windows PowerShell entry point")
    def test_powershell_interpreter_selection_and_exit_code(self):
        script = Path(r.__file__).with_name("faf.ps1")
        def invoke(python, *args):
            env = dict(os.environ, FAF_PYTHON=python, PATH=str(Path(sys.executable).parent))
            shell = Path(os.environ["SystemRoot"]) / "System32/WindowsPowerShell/v1.0/powershell.exe"
            return subprocess.run([shell, "-NoProfile", "-ExecutionPolicy", "RemoteSigned", "-File", script, *args],
                                  cwd=self.out, env=env, capture_output=True)

        auto = invoke("", "doctor")
        self.assertEqual(auto.returncode, 0, auto.stderr)
        self.assertTrue(Path(json.loads(auto.stdout)["python"]).samefile(sys.executable))
        missing = invoke(str(self.out / "no python.exe"), "doctor")
        self.assertEqual(missing.returncode, 2)
        self.assertIn(b"FAF_PYTHON", missing.stderr)
        conflict = invoke(sys.executable, "preflight", "--quick", "--replay", "a file", "--output-root", "unused")
        self.assertEqual(conflict.returncode, 2)
        self.assertEqual(json.loads(conflict.stdout)["reason"], "skirmish_replay_conflict")

    def test_skirmish_has_no_input_replay_or_network_and_redirects_recording(self):
        Path(self.a.replay).unlink()
        self.a.skirmish, self.a.replay, self.a.replay_metadata = MAP, None, None
        self.a.scenario, self.a.capture = None, True
        scenario = Path(self.a.retail_root) / "maps" / MAP / (MAP + "_scenario.lua")
        scenario.write_text(f"type = 'skirmish',\nmap = '/maps/{MAP}/{MAP}.scmap',\n")
        plan = self.preflight()
        self.assertTrue(plan["scenario"].skirmish)
        self.assertNotIn(Path("fixture.scfareplay"), plan["sizes"])
        job = self.out / "local"
        job.mkdir()
        r.stage(self.a, plan, job)
        argv = r.command(job, self.primary.parent / "temporary.prefs", "profile", (1280, 800), MAP)
        self.assertEqual(argv[argv.index("/map") + 1], MAP)
        self.assertEqual(argv[argv.index("/prefs") + 1], "temporary.prefs")
        self.assertEqual(argv[argv.index("/savereplay") + 1], str(job / "local.scfareplay"))
        self.assertIn("/noAi", argv)
        self.assertNotIn("/predeployed", argv)
        base = r.command(job, self.primary.parent / "temporary.prefs", "profile", (1280, 800), MAP, True)
        self.assertEqual(base.count("/predeployed"), 1)
        self.assertEqual([arg for arg in base if arg != "/predeployed"], argv)
        self.assertFalse(set(argv).intersection({"/replay", "/join", "/host", "/gpgnet", "/players"}))
        scenario.write_text("type = 'campaign',\n")
        with self.assertRaisesRegex(r.Invalid, "unsupported_skirmish_map"):
            self.preflight()

    def test_predeployed_rejects_replay(self):
        self.a.predeployed = True
        with self.assertRaisesRegex(r.Invalid, "predeployed_requires_skirmish"):
            self.preflight()

    def test_default_skirmish_success_is_only_load_evidence(self):
        self.a.skirmish, self.a.replay, self.a.replay_metadata = MAP, None, None
        self.a.scenario, self.a.capture = None, False
        folder = Path(self.a.retail_root) / "maps" / MAP
        (folder / (MAP + "_scenario.lua")).write_text(f"type = 'skirmish',\nmap = '/maps/{MAP}/{MAP}.scmap',\n")
        def fake(a, host, job, argv, cancelled, scenario):
            probe = b'info:     "Probe" v1 (faf-qa-probe) by QA\n'
            log = LOG.replace(b"info:     Background", probe + b"info:     Background")
            log += b"info: Hooked /lua/ui/game/gamemain.lua with /mods/fafqaprobe/hook/lua/ui/game/gamemain.lua\n"
            smoke = "info: " + scenario.smoke
            lines = [f'info: Saving replay to "{job / "local.scfareplay"}"', smoke + "probe", smoke + "hook",
                     "info: " + scenario.prefix + "ready 1280 800 1.5 skirmish 1"]
            lines.extend(smoke + "pass " + name for name in scenario.checks)
            (job / "game.log").write_bytes(log + ("\n".join(lines + [smoke + "end", ""])).encode())
            return dict(stop="exited", shutdown="exited", process_exit_code=0, game_foreground_seen=False)
        result = {}
        with patch.object(r, "play", fake):
            self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 0)
        self.assertEqual(result["status"], "load_verified")
        self.assertEqual(result["scenario_checks"], {})
        self.assertTrue(result["probe_hooks_seen"])
        self.assertFalse(result["mod_hooks_seen"])
        self.assertEqual(result["native_input"], "not_checked")

    def fixture_setup(self):
        base = r.faf_fixture.BASE
        self.a.skirmish, self.a.replay, self.a.replay_metadata = base, None, None
        self.a.fixture = "damaged-engineer"
        self.a.scenario = [r.faf_fixture.HERE / "scenarios/engineer.lua"]
        self.a.capture = False
        folder = Path(self.a.retail_root) / "maps" / base
        folder.mkdir()
        for suffix in (".scmap", "_save.lua", "_script.lua"):
            (folder / (base + suffix)).write_bytes(b"synthetic retail")
        (folder / (base + "_scenario.lua")).write_text(f"type = 'skirmish',\nmap = '/maps/{base}/{base}.scmap',\n")
        with zipfile.ZipFile(self.pack, "w") as z:
            z.writestr("lua/version.lua", f"local Version = '3841'\nlocal GameType = 'FAF'\n"
                                         f"local Commit = '{r.faf_fixture.REVISION}'\n")
        with zipfile.ZipFile(self.pack.parent / "units.nx2", "w") as z:
            z.writestr("units/UEL0105/UEL0105_unit.bp", b"fixture")
        return folder

    def test_fixture_refuses_unreviewed_base_and_conflicting_modes(self):
        self.fixture_setup()
        with self.assertRaisesRegex(r.Invalid, "fixture_base_mismatch"):
            self.preflight()
        for changes in (dict(skirmish=MAP), dict(skirmish=None), dict(predeployed=True), dict(scenario=[]),
                        dict(replay="test"), dict(map_dir="test"), dict(replay_metadata="test")):
            with self.subTest(changes=changes), patch.dict(vars(self.a), changes), self.assertRaises(r.Invalid):
                self.preflight()

    def test_fixture_requires_matching_revision_and_stock_blueprints(self):
        self.fixture_setup()
        with zipfile.ZipFile(self.pack.parent / "units.nx2", "w"):
            pass
        with self.assertRaisesRegex(r.Invalid, "unknown_fixture_unit"):
            self.preflight()
        self.pack_version(BUILD)
        with self.assertRaisesRegex(r.Invalid, "fixture_revision_mismatch"):
            self.preflight()

    def test_changed_json_or_corrupt_map_copy_never_launches(self):
        self.fixture_setup()
        path = self.root / "recipe.json"
        path.write_bytes(r.faf_fixture.source(self.a.fixture).read_bytes())
        self.a.fixture = str(path)
        pins = dict.fromkeys(r.faf_fixture.RETAIL, hashlib.sha256(b"synthetic retail").hexdigest())
        copy = r.copy_new

        def corrupt(src, dst, key):
            copy(src, dst, key)
            if dst.name.endswith("_save.lua"):
                dst.write_bytes(b"not the approved save")

        with patch.object(r.faf_fixture, "RETAIL", pins), patch.object(r, "play") as play:
            p = self.preflight()
            path.write_bytes(path.read_bytes() + b"\n")
            with self.assertRaisesRegex(r.Invalid, "fixture_changed_before_stage"):
                r.run(self.a, self.host, p, {})
            result = {}
            with patch.object(r, "copy_new", corrupt), self.assertRaisesRegex(r.Invalid, "staged_fixture_base_mismatch"):
                r.run(self.a, self.host, self.preflight(), result)
            self.assertTrue(result["stage_removed"])
            self.assertEqual(result["protected_inputs"], "unchanged")
            play.assert_not_called()
            self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_fixture_stages_only_pinned_pair_and_generated_files(self):
        source = self.fixture_setup()
        pins = dict.fromkeys(r.faf_fixture.RETAIL, hashlib.sha256(b"synthetic retail").hexdigest())
        with patch.object(r.faf_fixture, "RETAIL", pins):
            p = self.preflight()
            f = p["fixture"]
            self.assertFalse(any(self.out.iterdir()))
            self.assertIn(f.path, p["guards"])
            self.assertIn(source, p["guards"])
            self.assertEqual(p["map_names"], (f.name, f.name + ".scmap"))
            profile = p["profile"]
            job = self.out / "fresh"
            job.mkdir()
            r.stage(self.a, p, job)
            self.assertEqual({x.name for x in (job / f.folder).iterdir()},
                             {f.name + s for s in (".scmap", "_save.lua", "_scenario.lua", "_script.lua")})
            script = (job / f.folder / (f.name + "_script.lua")).read_text()
            self.assertIn(profile, script)
            self.assertIn(p["scenario"].run, script)
            self.assertNotIn("synthetic retail", script)
            self.assertIn(b"gui_enhanced_unitview = 1", r.prefs_bytes(profile, [], 1, f.selected_info))
            self.assertNotIn(b"gui_enhanced_unitview", r.prefs_bytes(profile, [], 1))
            argv = r.command(job, self.primary, profile, (1280, 800), self.a.skirmish, fixture=f)
            self.assertEqual(argv[argv.index("/map") + 1], f.name)
            self.assertFalse(set(argv).intersection({"/replay", "/join", "/host", "/gpgnet", "/predeployed"}))
            self.assertTrue(r.cleanup_stage(job))
            self.assertFalse((job / f.folder).exists())
            self.assertTrue(source.is_dir())

    def test_skirmish_rejects_replay_inputs_and_untrusted_map_names(self):
        self.a.skirmish = MAP
        with self.assertRaisesRegex(r.Invalid, "skirmish_replay_conflict"):
            self.preflight()
        self.a.replay, self.a.replay_metadata = None, None
        for name in ("", "SCMP_007/../x", "/gpgnet", "campaign"):
            self.a.skirmish = name
            with self.assertRaisesRegex(r.Invalid, "invalid_retail_skirmish"):
                self.preflight()

    def test_no_decoding_wrapped_replay_or_fake_compatible_build(self):
        path = Path(self.a.replay)
        content = path.read_bytes()
        path.write_bytes(content.replace(b"3841", b"3840"))
        with self.assertRaisesRegex(r.Invalid, "replay_build_mismatch"):
            self.preflight()
        self.a.replay = str(path.with_suffix(".fafreplay"))
        Path(self.a.replay).write_bytes(b'{"version":2}\n' + content)
        with self.assertRaisesRegex(r.Invalid, "native_replay_required"):
            self.preflight()

    def test_engine_lua_and_vetted_init_have_independent_checks(self):
        with self.exe.open("r+b") as f:
            f.seek(r.ENGINE_STAMPS[1])
            f.write((3840).to_bytes(4, "little"))
        with self.assertRaisesRegex(r.Invalid, "engine_build_mismatch"):
            self.preflight()
        with self.exe.open("r+b") as f:
            f.seek(r.ENGINE_STAMPS[1])
            f.write(BUILD.to_bytes(4, "little"))
        self.pack_version(3840)
        with self.assertRaisesRegex(r.Invalid, "lua_build_or_game_type_mismatch"):
            self.preflight()
        self.pack_version(BUILD)
        init = Path(self.a.faf_root) / "bin" / r.INIT
        init.write_bytes(b"changed")
        with self.assertRaisesRegex(r.Invalid, "stock_init_hash_mismatch"):
            self.preflight()

    def test_only_audited_build_and_init_pair_is_supported(self):
        self.a.expect_build = 3840
        with self.assertRaisesRegex(r.Invalid, "unsupported_build"):
            self.preflight()
        self.a.expect_build = BUILD
        self.a.expect_init_sha256 = "0" * 64
        with self.assertRaisesRegex(r.Invalid, "unsupported_init_digest"):
            self.preflight()

    def test_two_stock_archives_cannot_claim_lua_version(self):
        with zipfile.ZipFile(self.pack.with_name("env.nx2"), "w") as z:
            z.writestr("LUA\\version.lua", "local Version = '3841'")
        with self.assertRaisesRegex(r.Invalid, "ambiguous_lua_version"):
            self.preflight()

    def test_actual_known_prefs_and_shader_cache_are_guarded(self):
        self.host.prefs = self.out
        with self.assertRaisesRegex(r.Invalid, "preferences_do_not_match_known_folder"):
            self.preflight()
        self.host.prefs = self.primary.parent
        cache = self.primary.parent / "cache"
        cache.mkdir()
        (cache / "sentinel").write_bytes(b"must remain")
        with self.assertRaisesRegex(r.Invalid, "stock_shader_cache_not_empty"):
            self.preflight()
        self.assertEqual((cache / "sentinel").read_bytes(), b"must remain")

    def test_cache_opt_in_requires_exact_stock_init_and_names(self):
        cache = self.primary.parent / "cache"
        cache.mkdir()
        (cache / "cartographic.1.5.3841").write_bytes(b"fixture")
        self.a.allow_shared_cache = True
        self.a.expect_init_sha256 = "0" * 64
        with self.assertRaisesRegex(r.Invalid, "stock_shader_cache_not_empty"):
            r.check_cache(self.primary.parent, self.a)
        self.a.expect_init_sha256 = r.AUDITED_INIT_SHA256
        self.assertEqual(r.check_cache(self.primary.parent, self.a), "accepted_stock_churn")
        (cache / "unrelated.dat").write_bytes(b"also must remain")
        with self.assertRaisesRegex(r.Invalid, "unsupported_shader_cache"):
            r.check_cache(self.primary.parent, self.a)
        self.assertEqual((cache / "unrelated.dat").read_bytes(), b"also must remain")

    def test_output_must_be_disjoint_and_guard_must_not_own_temp_prefs(self):
        original = self.a.output_root
        self.a.output_root = self.a.faf_root
        with self.assertRaisesRegex(r.Invalid, "output_or_guard_overlaps_inputs"):
            self.preflight()
        self.a.output_root = original
        self.a.protect = [self.a.prefs_dir]
        with self.assertRaisesRegex(r.Invalid, "output_or_guard_overlaps_inputs"):
            self.preflight()

    def test_invalid_UI_manifest_or_out_of_scope_settings_aborts(self):
        first = self.preflight()
        (self.mod / "Game.prefs").write_bytes(b"never copy")
        with self.assertRaisesRegex(r.Invalid, "non_fixture_file_in_overlay"):
            self.preflight()
        (self.mod / "Game.prefs").unlink()
        (self.mod / "mod_info.lua").write_bytes(b"ui_only = true\nuid = 'wrong'\n")
        with self.assertRaisesRegex(r.Invalid, "ui_mod_manifest_mismatch"):
            self.preflight()
        self.assertEqual(first["uids"], [UID])

    def test_protected_snapshot_ignores_only_git_metadata_never_staged(self):
        git = self.guard / "nested" / ".GiT" / "refs"
        git.mkdir(parents=True)
        (git / "changes").write_bytes(b"one")
        other = self.guard / "nested" / ".github"
        other.mkdir()
        (other / "content").write_bytes(b"must track")
        before = r.snapshot([self.guard])
        (git / "changes").write_bytes(b"two")
        self.assertEqual(r.snapshot([self.guard]), before)
        (other / "content").write_bytes(b"changed")
        self.assertNotEqual(r.snapshot([self.guard]), before)
        (self.mod / ".GiT").mkdir()
        with self.assertRaisesRegex(r.Invalid, "non_fixture_file_in_overlay"):
            self.preflight()

    def test_linked_inputs_are_not_followed(self):
        target = self.mod / "linked.lua"
        try:
            target.symlink_to(self.primary)
        except (OSError, NotImplementedError):
            self.skipTest("symlinks unavailable")
        with self.assertRaisesRegex(r.Invalid, "linked_or_offline_path|non_plain_path"):
            self.preflight()

    def test_retail_only_enumerates_mounted_trees(self):
        root = Path(self.a.retail_root)
        unused = root / "gamedata" / "unmounted"
        unused.mkdir()
        scan = os.scandir
        visited = []
        def watch(path):
            visited.append(Path(path))
            return scan(path)
        with patch.object(os, "scandir", watch):
            self.preflight()
        self.assertNotIn(unused, visited)
        self.assertIn(root / "maps" / MAP, visited)
        (root / "gamedata/units.scd").mkdir()
        with self.assertRaisesRegex(r.Invalid, "unexpected_path_type"):
            self.preflight()

    def test_mounted_reparse_and_offline_entries_are_rejected_without_descending(self):
        movies = Path(self.a.retail_root) / "movies"
        scan = os.scandir
        for flag in (0x400, 0x1000):
            item = Mock(path=str(movies / "forbidden"))
            item.stat.return_value = argparse.Namespace(st_mode=r.stat.S_IFDIR, st_file_attributes=flag)
            def watched(path):
                if path == movies:
                    return nullcontext([item])
                self.assertNotEqual(path, Path(item.path))
                return scan(path)
            with patch.object(os, "scandir", watched), self.assertRaisesRegex(r.Invalid, "linked_or_offline_path"):
                self.preflight()
            item.stat.assert_called_once_with(follow_symlinks=False)

    def test_non_gamemain_hook_is_reported_but_optional_until_requested(self):
        hook = self.mod / "hook/lua/ui/dialogs/settings.lua"
        hook.parent.mkdir(parents=True)
        hook.touch()
        name = "/mods/knownui/hook/lua/ui/dialogs/settings.lua"
        self.assertEqual(self.preflight()["mod_hooks"], [name])
        self.assertFalse(self.preflight()["hooks"])
        self.a.require_hook = [name]
        plan = self.preflight()
        self.assertEqual(plan["hooks"], [name])
        log = self.out / "game.log"
        log.write_bytes(LOG)
        summary = r.log_summary(self.out, plan, BUILD)
        self.assertTrue(summary["game_loaded"] and summary["mod_activation"][UID])
        self.assertEqual(summary["mod_hooks_unverified"], [name])
        self.assertFalse(summary["required_hooks"][name])
        log.write_bytes(LOG + f"info: Hooked /lua/ui/dialogs/settings.lua with {name}\n".encode())
        self.assertEqual(r.log_summary(self.out, plan, BUILD)["mod_hooks_seen"], [name])
        self.a.require_hook = [name + "x"]
        with self.assertRaisesRegex(r.Invalid, "expected_hook_not_staged"):
            self.preflight()

    def test_unicode_project_and_separate_runtime_keep_two_distinct_versions(self):
        project = self.root / "Проект QA"
        project.mkdir()
        self.mod = self.mod.rename(project / self.mod.name)
        self.a.ui_mod = [(UID, str(self.mod))]
        self.a.output_root = str(project / "Кадры 1")
        Path(self.a.output_root).mkdir()
        with self.assertRaisesRegex(r.Invalid, "ascii_scratch_root_required"):
            self.preflight()
        self.a.scratch_root = str(self.out)
        reports = []
        for data in (b"version one", b"version two"):
            (self.mod / "Main.lua").write_bytes(data)
            result, fake = self.simulate()
            with patch.object(r, "play", fake):
                self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 0)
            reports.append(result)
            self.assertFalse(any(self.out.iterdir()))
        for key in ("run_id", "private_artifact_dir", "mod_sha256"):
            self.assertNotEqual(reports[0][key], reports[1][key])
        self.assertEqual(Path(reports[0]["log"]).read_bytes(), LOG)
        self.a.scratch_root = str(self.guard)
        with self.assertRaisesRegex(r.Invalid, "output_or_guard_overlaps_inputs"):
            self.preflight()

    def test_source_edit_after_plan_prevents_older_scenario_from_running(self):
        path = self.root / "check.lua"
        path.write_bytes(b"-- checks: first\n")
        self.a.scenario, self.a.capture = [path], False
        plan = self.preflight()
        path.write_bytes(b"-- checks: next\n")
        with patch.object(r, "play") as play, self.assertRaisesRegex(r.Invalid, "scenario_changed_before_stage"):
            r.run(self.a, self.host, plan, {})
        play.assert_not_called()
        self.assertIn("next", self.preflight()["scenario"].checks)

    def test_split_foreign_uid_stops_owned_process_before_next_scenario_poll(self):
        path = self.out / "game.log"
        foreign = b'info:     "Foreign" v1 (unexpected-uid) by Someone'
        prefix = LOG.split(b"info:     Background")[0]
        path.write_bytes(foreign + b"\n" + prefix + foreign[:25])
        child, host, scene = Mock(pid=482), Mock(), Mock(images=[], offset=0)
        host.foreground_guard.return_value = self.host.foreground_guard()
        child.poll.return_value = None
        scene.poll.return_value = False
        def append(_):
            with path.open("ab") as stream:
                stream.write(foreign[25:] + b"\r\n")
        with patch.object(r.subprocess, "Popen", return_value=child), patch.object(r.time, "sleep", append), \
                redirect_stderr(io.StringIO()):
            result = r.play(self.a, host, self.out, ["owned"], [False], scene)
        self.assertEqual(result["stop"], "unexpected_active_mod")
        scene.poll.assert_called_once()
        host.request_close.assert_called_once_with(child)

    def test_custom_map_must_name_and_contain_the_exact_fixture(self):
        wrong = self.root / "not-the-map"
        wrong.mkdir()
        self.a.map_dir = str(wrong)
        with self.assertRaisesRegex(r.Invalid, "wrong_custom_map_folder"):
            self.preflight()
        custom = self.root / MAP
        custom.mkdir()
        self.a.map_dir = str(custom)
        with self.assertRaises(FileNotFoundError):
            self.preflight()
        stock = Path(self.a.retail_root) / "maps" / MAP
        for file in stock.iterdir():
            (custom / file.name).write_bytes(file.read_bytes())
        with self.assertRaisesRegex(r.Invalid, "custom_map_collides_with_retail"):
            self.preflight()
        stock.rename(self.root / "no-longer-mounted")
        alias = stock.parent / MAP.lower()
        alias.mkdir()
        with self.assertRaisesRegex(r.Invalid, "custom_map_collides_with_retail"):
            self.preflight()
        alias.rmdir()
        self.assertIn(Path("vault/maps") / MAP / (MAP + ".scmap"), self.preflight()["sizes"])

    def test_new_retail_mount_collision_blocks_spawn(self):
        stock = Path(self.a.retail_root) / "maps" / MAP
        custom = self.root / MAP
        stock.rename(custom)
        self.a.map_dir = str(custom)
        p = self.preflight()

        def vessel(a, plan, job):
            stock.mkdir()

        with patch.object(r, "stage", vessel), patch.object(r, "play") as play:
            with self.assertRaisesRegex(r.Invalid, "custom_map_collides_with_retail"):
                r.run(self.a, self.host, p, {})
        play.assert_not_called()

    def test_stage_has_only_copies_and_new_config(self):
        # Original client fa_path and an unrelated copy of Game.prefs never propagate.
        (Path(self.a.faf_root) / "fa_path.lua").write_bytes(b"would be unsafe to re-use")
        (Path(self.a.faf_root) / "bin" / "old.prefs").write_bytes(b"would be unsafe to re-use")
        plan = self.preflight()
        job = self.out / "fresh"
        job.mkdir()
        r.stage(self.a, plan, job)
        self.assertNotEqual((job / "fa_path.lua").read_bytes(), b"would be unsafe to re-use")
        self.assertFalse((job / "bin" / "old.prefs").exists())
        self.assertEqual((job / "fixture.scfareplay").read_bytes(), REPLAY)
        cloned = job / "vault" / "mods" / self.mod.name / "Main.lua"
        cloned.write_bytes(b"updated copy")
        self.assertEqual((self.mod / "Main.lua").read_bytes(), b"-- trusted fixture")

    def simulate(self, effect=None, log=LOG, foreground=False):
        result = {}
        def fake(a, host, job, argv, cancelled, scenario=None):
            qa = self.primary.parent / argv[argv.index("/prefs") + 1]
            text = qa.read_bytes()
            self.assertNotIn(PRIVATE, text)
            self.assertIn(b'["fixture-target"] = true', text)
            self.assertIn(b'Name = "FAFQA-', text)
            self.assertIn(b"ui_scale = 1.5", text)
            self.assertEqual(Path(argv[0]), job / "bin" / r.EXE)
            self.assertEqual(argv[argv.index("/replay") + 1], str(job / "fixture.scfareplay"))
            if effect:
                effect()
            (job / "game.log").write_bytes(log)
            return dict(stop="window_elapsed", shutdown="closed", process_exit_code=0, game_foreground_seen=foreground,
                        exit_before_requested_close=False)
        return result, fake

    def test_run_preserves_real_prefs_and_keeps_only_private_artifacts(self):
        result, fake = self.simulate()
        with patch.object(r, "play", fake):
            self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 0)
        self.assertEqual(result["protected_inputs"], "unchanged")
        self.assertEqual(result["status"], "replay_log_observed")
        self.assertEqual((result["native_input"], result["visual"]), ("not_checked", "not_checked"))
        self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])
        job = Path(result["private_artifact_dir"])
        self.assertFalse((job / "private-original-prefs.backup").exists())
        self.assertEqual(self.primary.read_bytes(), PRIVATE)
        self.assertNotIn(PRIVATE, (job / "test-profile.prefs").read_bytes())

    def test_private_primary_backup_is_opt_in(self):
        result, fake = self.simulate()
        self.a.backup_prefs = True
        with patch.object(r, "play", fake):
            self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 0)
        job = Path(result["private_artifact_dir"])
        self.assertTrue(result["original_prefs_backup_written"])
        self.assertEqual((job / "private-original-prefs.backup").read_bytes(), PRIVATE)
        self.assertNotIn(PRIVATE, (job / "test-profile.prefs").read_bytes())

    def test_game_and_confirmation_block_before_launch(self):
        self.a.qualified_test_session = False
        with patch.object(r, "play") as play:
            with self.assertRaisesRegex(r.Invalid, "qualified_test_session_confirmation_required"):
                r.run(self.a, self.host, self.preflight(), {})
        play.assert_not_called()
        self.assertFalse(any(self.out.iterdir()))
        self.a.qualified_test_session = True
        with patch.object(self.host, "ensure_idle", side_effect=r.Invalid("game_already_running")), \
                patch.object(r, "play") as play:
            with self.assertRaisesRegex(r.Invalid, "game_already_running"):
                r.run(self.a, self.host, self.preflight(), {})
        play.assert_not_called()
        self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_changed_protected_file_not_restored(self):
        result, fake = self.simulate(lambda: (self.guard / "witness").write_bytes(b"changed"))
        with patch.object(r, "play", fake):
            with self.assertRaisesRegex(r.Invalid, "protected_input_changed_no_restore"):
                r.run(self.a, self.host, self.preflight(), result)
        self.assertEqual(result["protected_inputs"], "changed")
        self.assertEqual((self.guard / "witness").read_bytes(), b"changed")
        self.assertEqual(list(self.primary.parent.iterdir()), [self.primary])

    def test_log_cannot_greenlight_missing_map_wrong_uid_or_error(self):
        for log in (LOG.replace(b"SCMP_007", b"SCMP_000"), LOG.replace(UID.encode(), b"wrong-uid"),
                    LOG + b"error: fixture error\n", LOG.replace(b"at faf", b"at nomads")):
            result, fake = self.simulate(log=log)
            with self.subTest(log=log), patch.object(r, "play", fake):
                self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 1)
        self.assertEqual(result["whole_log_severity_lines"]["warning"], 1)

    def test_partial_tail_cannot_hide_error_or_supply_positive_evidence(self):
        for tail, errors in ((b"error: partial", 1), (b"partial anything", 0)):
            result, fake = self.simulate(log=LOG+tail)
            with self.subTest(tail=tail), patch.object(r, "play", fake):
                self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 1)
            self.assertTrue(result["incomplete_log_tail"])
            self.assertEqual(result["whole_log_severity_lines"]["error"], errors)

    def test_active_mod_list_must_match_exactly_and_be_well_formed(self):
        line = next(part for part in LOG.splitlines(keepends=True) if UID.encode() in part)
        variants = (line + line.replace(UID.encode(), b"other-uid"),
                    line + b'info:     "ill-formed UID row" v1 missing-uid\n',
                    line + line,
                    line + b"info: unrelated line\n" + line.replace(UID.encode(), b"other-uid"))
        job = self.out / "fresh"
        job.mkdir()
        for replacement in variants:
            with self.subTest(replacement=replacement):
                (job / "game.log").write_bytes(LOG.replace(line, replacement))
                a = r.log_summary(job, self.preflight(), BUILD)
                self.assertFalse(a["active_mod_set_matches"])
                self.assertTrue(a["session_mod_list_malformed"] or a["unexpected_active_mods"])

    def test_owned_launch_notice_is_separate_json_on_stderr(self):
        child = Mock(pid=1234, returncode=0)
        child.poll.return_value = 0
        err = io.StringIO()
        with patch.object(r.subprocess, "Popen", return_value=child) as popen, redirect_stderr(err):
            out = r.play(self.a, self.host, self.out, ["explicit-engine.exe"], [False])
        msg = json.loads(err.getvalue())
        self.assertEqual(msg["process_id"], 1234)
        self.assertEqual(msg["event"], "owned_process_started")
        self.assertFalse(popen.call_args.kwargs["shell"])
        self.assertEqual(out["shutdown"], "exited")
        self.assertIsNone(out["game_foreground_seen"])
        self.assertEqual(out["reason"], "game_foreground_unverified")
        if os.name == "nt":
            self.assertEqual(popen.call_args.kwargs["startupinfo"].wShowWindow, 4)

    def test_foreground_guard_releases_only_its_own_lock_on_spawn_error(self):
        for allowed in (False, True):
            user = Mock()
            user.LockSetForegroundWindow.return_value = allowed
            guard = r.ForegroundGuard(user)
            with patch.object(self.host, "foreground_guard", return_value=guard), \
                    patch.object(r.subprocess, "Popen", side_effect=OSError("cannot start")), \
                    self.assertRaisesRegex(OSError, "cannot start"):
                r.play(self.a, self.host, self.out, ["unavailable"], [False])
            self.assertEqual(user.LockSetForegroundWindow.call_args_list, [call(1), call(2)] if allowed else [call(1)])
            self.assertFalse(guard.thread.is_alive())
            self.assertEqual(guard.released, True if allowed else None)

    def test_monitor_remembers_transient_game_activation_after_startup_unlock(self):
        for owners, seen in (([44, 71, 44], True), ([44, 45, 44], False)):
            user = Mock()
            user.GetForegroundWindow.side_effect = [None, 101, 102, 103]
            sequence = iter(owners)

            def identify(hwnd, pid):
                pid._obj.value = next(sequence)
                return 1

            user.GetWindowThreadProcessId.side_effect = identify
            guard = r.ForegroundGuard(user)
            guard.pid = 71
            guard.held = True
            guard.until = 2
            guard.done = Mock()
            guard.done.is_set.side_effect = [False] * 4 + [True]
            with patch.object(r.time, "monotonic", side_effect=[1, 2]):
                guard.watch()
            user.LockSetForegroundWindow.assert_called_once_with(2)
            self.assertEqual((guard.samples, guard.seen), (3, seen))
            user.SetForegroundWindow.assert_not_called()

    def test_foreground_theft_or_no_measurement_cannot_pass_a_good_game_log(self):
        for seen in (True, None):
            result, fake = self.simulate(foreground=seen)
            with patch.object(r, "play", fake):
                self.assertEqual(r.run(self.a, self.host, self.preflight(), result), 1)
            self.assertTrue(result["stage_removed"] and result["disposable_prefs_removed"])
            self.assertTrue(result["game_loaded"] and result["active_mod_set_matches"])

    def test_timeout_shutdown_uses_same_owned_object(self):
        child, windows = Mock(), Mock()
        child.poll.return_value = None
        child.wait.side_effect = [subprocess.TimeoutExpired("owned", 7), 1]
        self.assertEqual(r.stop_owned(child, windows), "terminated")
        windows.request_close.assert_called_once_with(child)
        child.terminate.assert_called_once_with()
        self.assertEqual(child.wait.call_count, 2)

    @unittest.skipIf(os.name == "nt", "Windows CLI gate tested without launching in the Linux suite")
    def test_actual_cli_rejects_non_windows_without_writes(self):
        p = subprocess.run([sys.executable, "-B", str(Path(r.__file__)), "preflight",
                            "--faf-root", self.a.faf_root, "--retail-root", self.a.retail_root,
                            "--expect-build", str(BUILD), "--expect-init-sha256", self.a.expect_init_sha256,
                            "--replay", self.a.replay, "--prefs-dir", self.a.prefs_dir,
                            "--output-root", self.a.output_root], capture_output=True, timeout=10)
        self.assertEqual(p.returncode, 2, p.stderr)
        self.assertEqual(json.loads(p.stdout)["reason"], "windows_required")
        self.assertNotIn(str(self.root).encode(), p.stdout + p.stderr)
        self.assertFalse(any(self.out.iterdir()))


if __name__ == "__main__":
    unittest.main()
