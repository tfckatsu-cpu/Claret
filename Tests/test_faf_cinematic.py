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

    def test_manual_handoff_is_explicit_and_excludes_capture(self):
        opts = cine.arguments(['preflight', *self.paths, '--manual', '--borderless'])
        self.assertTrue(opts.manual)
        for flag in ('--record', '--capture'):
            with self.assertRaisesRegex(Invalid, 'manual_session_requires_no_capture'):
                cine.arguments(['preflight', *self.paths, '--manual', flag])

    def test_native_cheats_are_explicit_and_limited_to_manual_profiles(self):
        with self.assertRaisesRegex(Invalid, 'cheats_require_manual_session'):
            cine.arguments(['preflight', *self.paths, '--cheats'])
        self.assertFalse(cine.arguments(['preflight', *self.paths, '--manual']).cheats)
        opts = cine.arguments(['preflight', *self.paths, '--manual', '--cheats'])
        plan = dict(profile='test', uids=[cine.UID], executable=cine.runtime.EXE,
                    summary=dict(manual=True, shadow_resolution=4096))
        self.assertNotIn(b'enable_debug_facilities', cine.preferences(plan, 'windowed', False))
        plan['summary']['cheats'] = opts.cheats
        self.assertIn(b'debug = { enable_debug_facilities = true }', cine.preferences(plan, 'windowed', False))
        self.assertNotIn(b'enable_debug_facilities', faf_run.prefs_bytes('test', [], 1))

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
        self.assertIn(b'overhead = false', camera)
        self.assertIn(b'local whiteArmy = false', script)
        self.assertIn(b'local holdFire = {}', script)
        self.assertIn(b'ui_only = true', (KB / 'cinematic/Camera/mod_info.lua').read_bytes())

    def test_overhead_inherits_the_walk_start_and_keeps_the_shot_data_only(self):
        size = (256, 256)
        spec = scene.parse((KB / 'cinematic/overhead.json').read_bytes(), size)
        self.assertEqual(scene.duration(spec), 36)
        self.assertEqual(scene.check_cinema(spec, False, 2048), {})
        del spec['overhead']['speed']
        self.assertEqual(scene.overhead_camera(spec)['speed'], -2)
        spec['overhead'].update(ticks=101, speed=-6)
        move = next(e for e in spec['events'] if e['name'] == 'lead' and e['op'] == 'move')
        move['tick'] = 65
        spec['events'].sort(key=lambda e: e['tick'])
        parsed = scene.parse(json.dumps(spec).encode(), size)
        _, _, script, camera = scene.generate(parsed, size, 'FAFQA-' + '0' * 24)
        self.assertIn(b'local whiteArmy = true', script)
        self.assertIn(b'local holdFire = {["lead"]=true,["west"]=true}', script)
        self.assertIn(b'route = false', camera)
        self.assertIn(b'cinema = false', camera)
        self.assertIn(b'x=145,y=19,z=118,zoom=80,moveTick=65,ticks=101,speed=-6', camera)

    def test_hold_fire_is_per_group_for_opening_and_late_spawns(self):
        size = (256, 256)
        spec = json.loads((KB / 'cinematic/overhead.json').read_bytes())
        spec['events'][0]['holdFire'] = False
        spec['events'].append(dict(tick=6, op='spawn', unit='url0107', army='red',
                                   name='late', x=128, z=110, count=3, dx=2, holdFire=True))
        spec['events'].append(dict(tick=7, op='attack', name='east', target='late'))
        for mode in ('overhead', 'camera'):
            if mode == 'camera':
                del spec['overhead']
                spec['camera'] = [[0, 145, 19, 118, 0, 90, 80], [36, 145, 19, 123, 0, 90, 80]]
            parsed = scene.parse(json.dumps(spec).encode(), size)
            self.assertEqual(scene.hold_fire_groups(parsed), ['west', 'late'])
            script = scene.generate(parsed, size, 'FAFQA-' + '0' * 24)[2]
            self.assertIn(b'local holdFire = {["west"]=true,["late"]=true}', script)
            self.assertNotIn(b'holdFire=', script)
        for order in (dict(op='attack', target='east'), dict(op='advance', x=128, z=100)):
            spec['events'][-1] = dict(tick=7, name='late', **order)
            with self.assertRaisesRegex(Invalid, 'conflicting_hold_fire_order'):
                scene.parse(json.dumps(spec).encode(), size)
        for value in (0, 1, None, 'true', [], {}):
            spec['events'][0]['holdFire'] = value
            with self.subTest(value=value), self.assertRaisesRegex(Invalid, 'invalid_spawn'):
                scene.parse(json.dumps(spec).encode(), size)

    def test_overhead_rejects_mixed_modes_unsafe_fields_and_incompatible_walks(self):
        raw = (KB / 'cinematic/overhead.json').read_bytes()
        for field, edits in (
                ('scene', [dict(overhead=None), dict(camera=[]), dict(cinema=dict(nearFov=75))]),
                ('overhead', [dict(speed=True), dict(speed=-7), dict(speed=1), dict(speed='-2'),
                              dict(ticks=19), dict(ticks=1201), dict(focusY=1.5), dict(focusY=-1),
                              dict(zoom=45), dict(commander='unknown'), dict(command='foo')]),
                ('spawn', [dict(unit='uel0202'), dict(army='red'), dict(count=2, dx=3),
                           dict(heading=180), dict(altitude=3)]),
                ('move', [dict(x=146), dict(z=120), dict(z=83), dict(op='patrol')])):
            for edit in edits:
                spec = json.loads(raw)
                target = dict(scene=spec, overhead=spec['overhead'], spawn=spec['events'][0], move=spec['events'][4])
                target[field].update(edit)
                with self.subTest(field=field, edit=edit), self.assertRaises(Invalid):
                    scene.parse(json.dumps(spec).encode(), (256, 256))
        spec = json.loads(raw)
        spec['events'].append(dict(tick=12, op='move', name='lead', x=145, z=172))
        with self.assertRaisesRegex(Invalid, 'invalid_overhead_orders'):
            scene.parse(json.dumps(spec).encode(), (256, 256))

    def test_slow_take_uses_wall_time_and_disposable_draiget_settings(self):
        summary = dict(ticks=101, shadow_resolution=4096)
        plan = dict(profile='test', uids=[cine.UID], executable=cine.runtime.EXE, summary=summary)
        self.assertEqual(cine.playback_seconds(summary), 10.1)
        self.assertIn(b'shadow_cascades = 3', cine.preferences(plan, 'windowed', False))
        summary['overhead'] = dict(speed=-6, zoom=80)
        self.assertAlmostEqual(cine.playback_seconds(summary), 40.209, places=2)
        prefs = cine.preferences(plan, 'windowed', False)
        self.assertIn(b'shadow_cascades = 0', prefs)
        self.assertIn(b'shadow_resolution = 4096', prefs)
        plan['executable'] = Path('bin') / faf_run.EXE
        self.assertNotIn(b'shadow_cascades', cine.preferences(plan, 'windowed', False))

    def test_overhead_requires_rendered_zoom_and_game_speed_evidence(self):
        shot = dict(speed=-6, zoom=80)
        marker = b'info: FAF-CINE overhead speed=-6 zoom=80 ticksPerSecond=2.5119\r\n'
        start, end = b'FAF-CINE camera 2560x1440\n', b'FAF-CINE complete events=8\n'
        data = start + marker + end
        self.assertEqual(cine.verify_overhead(data, shot)['measured_ticks_per_second'], 2.5119)
        for bad in (start + end, marker + start + end, start + end + marker,
                    data.replace(b'-6', b'-2'), data.replace(b'80', b'81'), data.replace(b'2.5119', b'0')):
            with self.assertRaisesRegex(Invalid, 'unexpected_overhead_settings'):
                cine.verify_overhead(bad, shot)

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
            options.manual = True
            with self.assertRaisesRegex(Invalid, 'manual_session_incomplete'):
                observe(lines)
            self.assertEqual(observe(lines.split('info: FAF-CINE complete')[0]
                                     + 'info: FAF-CINE manual ready\n')['status'], 'manual_exit')
            options.manual = False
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
