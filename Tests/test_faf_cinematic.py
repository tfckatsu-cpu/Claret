"""Cinematic is a separate, opt-in player. These tests never launch the engine."""
import contextlib
import io
import json
from pathlib import Path
import struct
import sys
import tempfile
import threading
import unittest
from unittest.mock import Mock, patch
import zipfile

KB = Path(__file__).resolve().parents[1] / 'KnowledgeBase'
sys.path.insert(0, str(KB))
import faf_cinematic as cine
import faf_fixture
import faf_movie
import faf_run
import faf_scene as scene
from faf_smoke import Invalid


class CinematicTests(unittest.TestCase):
    def setUp(self):
        self.raw = (KB / 'cinematic/dualgap.json').read_bytes()
        self.spec = json.loads(self.raw)
        self.paths = ['--terrain', 'map.scmap', '--scene', 'shot.json', '--output-root', 'out']

    def test_strict_runner_does_not_accept_cinematic_flags_or_events(self):
        for flag in ('--fullscreen', '--record', '--scene', '--terrain', '--cinematic',
                     '--borderless', '--engine', '--claret-cinema'):
            with self.subTest(flag=flag), patch.object(sys, 'argv', ['faf_run', 'run', '--quick', flag]):
                with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
                    faf_run.arguments()
        with self.assertRaises(Invalid):
            faf_fixture.parse(self.raw)
        with self.assertRaises(Invalid):
            faf_fixture.parse(b'{"version":1,"events":[{"tick":0,"op":"attack","target":"a"}]}')
        with self.assertRaises(Invalid):
            faf_run.command(Path('job'), Path('temp.prefs'), 'profile', (1600, 900), scene.MAP)

    def test_cinematic_command_requires_explicit_session_and_capture(self):
        a = cine.arguments(['preflight', *self.paths])
        self.assertFalse(a.record or a.capture or a.fullscreen or a.borderless or a.allow_shared_cache or a.claret_cinema)
        self.assertEqual(a.engine, 'stock')
        with self.assertRaises(Invalid):
            cine.arguments(['run', *self.paths])
        with self.assertRaises(Invalid):
            cine.arguments(['preflight', *self.paths, '--record', '--fullscreen'])

    def test_borderless_keeps_windowed_adapter_and_uses_physical_size(self):
        opts = cine.arguments(['preflight', *self.paths, '--borderless', '--record'])
        with self.assertRaises(SystemExit), contextlib.redirect_stderr(io.StringIO()):
            cine.arguments(['preflight', *self.paths, '--borderless', '--fullscreen'])
        with patch.object(cine, 'display_mode', return_value='2560,1440,120'):
            self.assertEqual(cine.desktop_window(None, opts), (2560, 1440))
        with patch.object(cine, 'display_mode', return_value='7680,4320,60'), self.assertRaises(Invalid):
            cine.desktop_window(None, opts)
        capture = faf_movie.Capture.__new__(faf_movie.Capture)
        capture.window = (2560, 1440)
        capture.started, capture.stop, capture.pipe = False, threading.Event(), Mock()
        with self.assertRaisesRegex(Invalid, 'unexpected_capture_size'):
            capture.poll(b'FAF-CINE camera 1600x900 adapter=windowed\n')
        capture.poll(b'FAF-CINE camera 2560x1440 adapter=windowed\n')
        capture.pipe.send.assert_called_once_with(capture.window)

    def test_draiget_package_and_cache_opt_in(self):
        with self.assertRaisesRegex(Invalid, 'shared_cache_consent'):
            cine.arguments(['preflight', *self.paths, '--engine', 'draiget'])
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp)
            (root / 'fafengine').mkdir()
            for name in ('main_x64.exe', 'dxcompiler.dll', 'dxil.dll', 'faf-re-lua.nx2', 'fafengine/test.lua'):
                (root / name).write_bytes(b'never executable')
            with self.assertRaisesRegex(Invalid, 'unsupported_draiget_package'):
                cine.runtime.package(root)

    def test_claret_uses_only_requested_ui_mods_and_checks_core_dependency(self):
        with tempfile.TemporaryDirectory() as tmp:
            root = Path(tmp).resolve()
            ids = ['reui-1.4.1', 'claret-core-070', 'claret-cinema-041']
            for name, uid in zip(cine.runtime.CLARET, ids):
                mod = root / name
                mod.mkdir()
                path = mod / 'mod_info.lua'
                path.write_bytes(f"uid = '{uid}'\nui_only = true\n".encode())
            host = Mock()
            with self.assertRaisesRegex(Invalid, 'cinema_core_mismatch'):
                cine.runtime.claret_mods(root, host)
            path.write_bytes(path.read_bytes() + b"requires = {'claret-core-070'}\n")
            self.assertEqual([uid for uid, _ in cine.runtime.claret_mods(root, host)], ids)
            plan = dict(profile='test', uids=[cine.UID, *ids], executable=cine.runtime.EXE,
                        summary=dict(shadow_resolution=4096))
            prefs = cine.preferences(plan, 'windowed', False)
            for value in (b'primary_adapter = "windowed"', b'shadow_resolution = 4096', b'shadow_quality = 3',
                          b'fidelity = 2', b'claret-cinema-041', b"graphics_api = 'vulkan'"):
                self.assertIn(value, prefs)
            self.assertNotIn(b'claret-cinema', faf_run.prefs_bytes('test', [], 1))

    def test_terrain_header_and_scene_limits(self):
        self.assertEqual(scene.terrain_size(b'Map\x1a' + bytes(12) + struct.pack('<ff', 512, 1024)), (512, 1024))
        for bad in (b'', bytes(24), b'Map\x1a' + bytes(12) + struct.pack('<ff', 0, 512)):
            with self.assertRaises(Invalid):
                scene.terrain_size(bad)
        for data in (b'null', b'{"a":1,"a":2}', b'{"events":[]}', b'\xff', b'not-json'):
            with self.assertRaises(Invalid):
                scene.parse(data, (1024, 1024))
        with self.assertRaises(Invalid):
            scene.parse(self.raw, (256, 256))

    def test_closed_events_and_camera(self):
        for values in (dict(name='foo"'), dict(unit='uel0001;'), dict(op='script'),
                       dict(x=-1), dict(dx=400, count=3), dict(count=True), dict(count=129),
                       dict(army='other'), dict(heading=361), dict(altitude=-1), dict(lua=''),
                       dict(tick=40), dict(op='attack', name='nobody', target='unknown')):
            spec = json.loads(self.raw)
            spec['events'][0].update(values)
            with self.subTest(values=values), self.assertRaises(Invalid):
                scene.parse(json.dumps(spec).encode(), (1024, 1024))
        for col, val in enumerate([0, 1024, -1, 2000, float('nan'), 91, False]):
            spec = json.loads(self.raw)
            spec['camera'][1][col] = val
            with self.assertRaises(Invalid):
                scene.parse(json.dumps(spec).encode(), (1024, 1024))

    def test_dualgap_timeline_and_private_sources(self):
        spec = scene.parse(self.raw, (1024, 1024))
        self.assertEqual(sum(e.get('count', 1) for e in spec['events'] if e['op'] == 'spawn'), 168)
        self.assertEqual(spec['camera'][-1][0], 210)
        scenario, save, script, camera = scene.generate(spec, (1024, 1024), 'FAFQA-' + '0' * 24)
        self.assertIn(b'/maps/fafcinema/', scenario)
        self.assertIn(b'ARMY_17', save)
        self.assertIn(b'local settleTicks = 15', script)
        self.assertIn(b'unit="uaa0310"', script)
        self.assertIn(b'{210,', camera)
        self.assertIn(b'ui_only = true', (KB / 'cinematic/Camera/mod_info.lua').read_bytes())

    def test_delayed_action_is_required_and_ordered(self):
        data = (b'FAF-CINE placed 2\nFAF-CINE action 17\nFAF-CINE camera 1600x900 adapter=windowed\n'
                b'FAF-CINE complete events=64 game=22.7\n')
        self.assertEqual(cine.verify(data, 64, 'windowed')['action'], 17)
        for bad in (data.replace(b'17', b'16'), data.replace(b'64', b'63'),
                    data.replace(b'windowed', b'fullscreen'), data.replace(b'placed', b''),
                    data.replace(b'1600', b'1280')):
            with self.assertRaises(Invalid):
                cine.verify(bad, 64, 'windowed')

    def test_group_orders_and_formation_bounds(self):
        events = self.spec['events']
        for update in (dict(target='fatboy'), dict(target='unknown'), dict(x=1)):
            with self.subTest(update=update), self.assertRaisesRegex(Invalid, 'invalid_target'):
                self.spec['events'] = events[:12] + [dict(tick=0, op='attack', name='czar',
                                                         **{'target': 'hunter', **update})]
                scene.parse(json.dumps(self.spec).encode(), (1024, 1024))
        for update in (dict(x=12, dx=-10), dict(z=1010, dz=12), dict(columns=0)):
            spawn = dict(events[0], columns=2, count=3, dx=8, dz=8)
            spawn.update(update)
            self.spec['events'] = [spawn]
            with self.subTest(update=update), self.assertRaisesRegex(Invalid, 'invalid_formation'):
                scene.parse(json.dumps(self.spec).encode(), (1024, 1024))

    def test_blueprints_must_exist_in_the_units_pack(self):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / 'units.nx2'
            with zipfile.ZipFile(path, 'w') as archive:
                archive.writestr('units/UEL0401/UEL0401_unit.bp', '')
            scene.check_units(dict(events=self.spec['events'][:1]), path)
            with self.assertRaisesRegex(Invalid, 'unknown_scene_unit'):
                scene.check_units(self.spec, path)

    def test_optional_visual_tracks_and_engine_limits(self):
        profile = 'FAFQA-' + '0' * 24
        self.assertIn(b'cinema = false', scene.generate(self.spec, (1024, 1024), profile)[3])
        self.assertEqual(scene.check_cinema(self.spec, False, 2048), {})
        self.spec['cinema'] = dict(nearFov=90, shadowSize=2048, nearPitch=25, timeline=[
            dict(tick=40, nearFov=60), dict(tick=80, shadowSize=4096), dict(tick=210, nearFov=85)])
        spec = scene.parse(json.dumps(self.spec).encode(), (1024, 1024))
        with self.assertRaisesRegex(Invalid, 'cinema_requires_claret_cinema'):
            scene.check_cinema(spec, False, 4096)
        with self.assertRaisesRegex(Invalid, 'unsupported_shadow_size'):
            scene.check_cinema(spec, True, 2048)
        tracks = scene.check_cinema(spec, True, 4096)
        self.assertEqual(tracks['nearFov'], [(0, 90), (40, 60), (210, 85)])
        self.assertEqual(tracks['nearPitch'], [(0, 25)])
        camera = scene.generate(spec, (1024, 1024), profile)[3]
        self.assertIn(b'nearFov = {{0,90},{40,60},{210,85}}', camera)
        self.assertIn(b'shadowSize = {{0,2048},{80,4096}}', camera)

    def test_closed_visual_fields_and_timeline(self):
        for value in (None, {}, [], dict(nearFov=True), dict(nearFov=9), dict(farFov=181),
                      dict(nearPitch=0), dict(farPitch=190), dict(shadowLod=99), dict(shadowSize=4097),
                      dict(command='cam_NearFOV'), dict(nearFov=90, timeline='no'),
                      dict(nearFov=90, timeline=[dict(tick=1, nearFov=85)] * 65)):
            self.spec['cinema'] = value
            with self.subTest(value=value), self.assertRaises(Invalid):
                scene.parse(json.dumps(self.spec).encode(), (1024, 1024))
        for key in (False, {}, dict(tick=3), dict(tick=0, nearFov=80), dict(tick=1, nearFov=90),
                    dict(tick=211, nearFov=90), dict(tick=5, farFov=60), dict(tick=10, nearFov=90.5),
                    dict(tick=5, nearFov='90'), dict(tick=5, lua='command')):
            self.spec['cinema'] = dict(nearFov=90, timeline=[dict(tick=1, nearFov=85), key])
            with self.subTest(key=key), self.assertRaises(Invalid):
                scene.parse(json.dumps(self.spec).encode(), (1024, 1024))

    def test_visual_markers_must_cover_the_shot(self):
        tracks = dict(nearFov=[(0, 90), (40, 60)])
        start = b'info: FAF-CINE visual nearFov 0 90\r\n'
        opening = b'info: FAF-CINE camera 1600x900 adapter=windowed\n'
        end = b'info: FAF-CINE visual nearFov 40 60\n'
        done = b'info: FAF-CINE complete events=64\n'
        cine.verify_visuals(start + opening + end + done, tracks)
        for bad in (opening + start + end + done, start + opening + done, start + opening + done + end,
                    start + opening + end.replace(b'60', b'61') + done):
            with self.assertRaisesRegex(Invalid, 'cinema_timeline_incomplete'):
                cine.verify_visuals(bad, tracks)

    def test_exit_checks_final_session_even_after_last_poll(self):
        with tempfile.TemporaryDirectory() as tmp:
            job = Path(tmp)
            plan = dict(map_names=cine.MAP_NAMES, uids=[cine.UID], hooks=[cine.HOOK],
                        summary=dict(ticks=210, events=64, shadow_resolution=2048))
            log = job / 'game.log'
            lines = (f'debug: Lua user environment initialized with game version 3841, game type FAF '
                     f'and at commit hash {faf_fixture.REVISION}\n'
                     'info: Active mods in session:\n'
                     f'info:    "Camera" v01 ({cine.UID}) by Local\n'
                     'info: Background task "Map loader /maps/fafcinema/fafcinema.scmap" finished.\n'
                     f'info: Saving replay to "{job / "local.scfareplay"}"\n'
                     f'info: Hooked /lua/ui/game/gamemain.lua with {cine.HOOK}\n'
                     'info: FAF-CINE placed 2\ninfo: FAF-CINE action 17\n'
                     'info: FAF-CINE camera 2560x1440 adapter=2560,1440,120 shadows=2048 quality=3 fidelity=2\n'
                     'info: FAF-CINE complete events=64 game=22.7\n')
            child = Mock(returncode=0)
            child.poll.return_value = 0
            options = cine.arguments(['preflight', *self.paths, '--fullscreen'])

            def observe(data):
                log.write_bytes(data.encode('ascii'))
                return cine.monitor(child, job, options, plan, '2560,1440,120', [False])

            self.assertEqual(observe(lines)['status'], 'played')
            with self.assertRaisesRegex(Invalid, 'unexpected_graphics_settings'):
                observe(lines.replace('quality=3', 'quality=1'))
            with self.assertRaisesRegex(Invalid, 'unexpected_mod_set'):
                observe(lines + 'info: Active mods in session:\ninfo:    "Other" v1 (other) by Test\n')
            with self.assertRaisesRegex(Invalid, 'unexpected_cinematic_session'):
                observe(lines.replace('fafcinema.scmap', 'another.scmap'))

    def test_capture_waits_for_camera_and_stops_at_completion(self):
        capture = faf_movie.Capture.__new__(faf_movie.Capture)
        capture.window = (1600, 900)
        capture.started, capture.stop, capture.pipe = False, threading.Event(), Mock()
        capture.poll(b'info: FAF-CINE placed 2\ninfo: FAF-CINE action 17\n')
        capture.pipe.send.assert_not_called()
        capture.poll(b'info: FAF-CINE camera 1600x900 adapter=windowed\n')
        capture.pipe.send.assert_called_once_with((1600, 900))
        self.assertFalse(capture.stop.is_set())
        capture.poll(b'info: FAF-CINE complete events=64 game=22.7\n')
        self.assertTrue(capture.stop.is_set())

    def test_riff_lengths_and_index_offsets_include_padding(self):
        stream = io.BytesIO()
        movie = faf_movie.Movie(stream, 1600, 900)
        for frame in (b'123', b'1234'):
            movie.append(frame)
        movie.finish()
        data = stream.getvalue()
        self.assertEqual(len(data), struct.unpack_from('<I', data, 4)[0] + 8)
        movi = data.index(b'movi')
        idx = data.index(b'idx1')
        self.assertEqual(struct.unpack_from('<I', data, movi - 4)[0], idx - movi)
        for i in range(2):
            tag, flags, offset, length = struct.unpack_from('<4sIII', data, idx + 8 + i * 16)
            self.assertEqual((tag, flags, length), (b'00dc', 16, 3 + i))
            self.assertEqual(data[movi + offset:movi + offset + 4], tag)


if __name__ == '__main__':
    unittest.main()
