"""Data-only QA recipes and Sync evidence. No game, profile or display."""
import json
from pathlib import Path
import sys
import tempfile
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "KnowledgeBase"))
import faf_fixture as fixtures
import faf_scenario as qa


class FixtureTests(unittest.TestCase):
    def setUp(self):
        self.spawn = dict(op="spawn", tick=0, name="engineer", unit="uel0105", x=214, z=80)

    def invalid(self, events):
        with self.assertRaises(fixtures.Invalid):
            fixtures.parse(json.dumps(dict(version=1, events=events)).encode())

    def test_examples_are_regular_json_and_fit_one_session(self):
        scene = qa.Scenario([(qa.HERE / "scenarios" / name).read_bytes()
                             for name in ("engineer.lua", "worksite.lua")], True, True)
        path = fixtures.source("worksite")
        f = fixtures.Fixture(path, path.read_bytes(), scene.run)
        self.assertEqual(f.initial, 3)
        self.assertEqual(len(f.events), 7)
        self.assertEqual(f.names_at(5), {"engineer", "crew_1", "crew_2"})
        self.assertTrue(f.enemy_at(3))
        self.assertEqual(f.names_at(7) - f.names_at(5), {"generator"})
        self.assertEqual(fixtures.source(str(path)), path)
        script = f.generated("FAFQA-" + "0" * 24)[f.folder / (f.name + "_script.lua")]
        self.assertIn(b'unit="ueb1101"', script)
        self.assertEqual(scene.frames, ["engineer", "worksite", "building", "complete"])
        self.assertEqual(len(scene.checks), 15)

    def test_closed_schema_and_scalar_types(self):
        for item in (b'{}', b'[]', b'{"events":[]}', b'{"version":1,"version":1}', b'\xff', b'not-json'):
            with self.assertRaises(fixtures.Invalid):
                fixtures.parse(item)
        for fields in (dict(op="script"), dict(name='a";LOG(1)'), dict(unit="../file"), dict(unit={}),
                       dict(tick=-1), dict(tick=1), dict(x=True), dict(z=float("nan")), dict(y=0),
                       dict(x=1.5), dict(health_pct=0), dict(health_pct=101), dict(army="ARMY_1"),
                       dict(count=2), dict(count=32, dx=3), dict(count=0), dict(dx="3"), dict(extra="")):
            with self.subTest(fields=fields):
                self.invalid([dict(self.spawn, **fields)])
        with self.assertRaises(fixtures.Invalid):
            fixtures.source("map_script.lua")

    def test_order_references_and_budgets(self):
        health = dict(tick=20, op="health", target="engineer", health_pct=20)
        build = dict(tick=40, op="build", builder="engineer", name="power", unit="ueb1101", x=214, z=85)
        self.invalid([self.spawn, self.spawn])
        self.invalid([self.spawn, dict(health, target="missing")])
        self.invalid([self.spawn, health, dict(health, tick=10)])
        self.invalid([self.spawn, dict(health, tick=2801)])
        self.invalid([self.spawn, dict(tick=1, op="resources", mass=0, energy=-1)])
        self.invalid([self.spawn, dict(tick=1, op="damage", source="engineer", target="engineer", amount=0)])
        self.invalid([self.spawn, *([health] * 32)])
        self.invalid([dict(self.spawn, army="enemy"), build])
        self.invalid([dict(self.spawn, count=32, dz=1), dict(self.spawn, name="other")])
        self.invalid([dict(self.spawn, count=2, dz=1), dict(self.spawn, name="engineer_2")])

    def test_fixture_sync_missing_malformed_or_rebound_fails_closed(self):
        with tempfile.TemporaryDirectory() as root:
            job = Path(root)
            for packets, ok in [
                ([], False), (["3"], False), (["2", "7"], False), (["3", "7"], True),
                (["3", "3", "7"], False), (["3", "5", "7"], True), (["3", "8"], False),
                (["3", "timeout", "7"], False), (["3", "wrong_map"], False),
                (["3", "new_id"], False), (["3", "duplicate"], False), (["3", "missing"], False),
                (["3", "enemy_id"], False), (["3", "changed_army"], False), (["3", "player"], False),
            ]:
                scene = qa.Scenario(b"-- checks: sample\n", False, True)
                path = fixtures.source("worksite")
                f = scene.fixture = fixtures.Fixture(path, path.read_bytes(), scene.run)
                p, s = "info: " + scene.prefix, "info: " + scene.smoke
                rows = [s + "probe", s + "hook", p + "ready 1280 800 1 skirmish 1"]
                for code in packets:
                    if code == "timeout":
                        rows.append(p + "fixture_timeout 7")
                        continue
                    ids = "engineer:1 crew_1:2 crew_2:3"
                    if code == "new_id":
                        ids = ids.replace(":1", ":9")
                    name = f.name if code != "wrong_map" else "other"
                    count = int(code) if code.isdigit() else 7
                    if count >= 7 and code != "missing":
                        ids += " generator:" + ("1" if code == "duplicate" else "5")
                    if code == "enemy_id":
                        ids += " opponent:4"
                    army = {"player": 1, "changed_army": 3}.get(code, 2)
                    rows.append(p + f"fixture {name} {count} {army} {ids}")
                rows += [s + "pass " + key for key in scene.checks] + [s + "end"]
                (job / "game.log").write_text("\n".join(rows) + "\n")
                scene.poll(job, None, 100)
                self.assertEqual(scene.report(job, {}), ok, packets)

    def test_timeout_before_first_step_is_reported_for_a_sequence(self):
        scene = qa.Scenario([b"-- checks: sample\n", b"-- checks: next\n"], False, True)
        path = fixtures.source("worksite")
        scene.fixture = fixtures.Fixture(path, path.read_bytes(), scene.run)
        with tempfile.TemporaryDirectory() as root:
            job = Path(root)
            (job / "game.log").write_text(f"info: {scene.prefix}ready 1280 800 1 skirmish 1\n"
                                          f"info: {scene.prefix}fixture_timeout 3\ninfo: {scene.end}\n")
            scene.poll(job, None, 100)
            result = {}
            self.assertFalse(scene.report(job, result))
            self.assertFalse(result["fixture_ready"])
            self.assertEqual(result["fixture_timeout"], 3)
            self.assertEqual(result["fixture_completed"], 0)
            self.assertFalse(any(s["returned"] for s in result["steps"]))
