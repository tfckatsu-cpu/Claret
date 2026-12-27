"""Opt-in Windows FAF cinematic playback. No diagnostic PASS or replay input."""
import argparse
import ctypes
import json
from pathlib import Path
import re
import shutil
import stat
import subprocess
import sys
import tempfile
import time
import zipfile
from contextlib import nullcontext

HERE = Path(__file__).resolve().parent
if __name__ == '__main__':
    sys.path.append(str(HERE))
import faf_run as fa
import faf_scene as scene

ASSETS = HERE / 'cinematic'
UID = 'faf-cinematic-camera-1'
HOOK = '/mods/camera/hook/lua/ui/game/gamemain.lua'
MAP_NAMES = (scene.MAP, scene.MAP + '.scmap')


def arguments(argv):
    parser = argparse.ArgumentParser(description=__doc__, allow_abbrev=False)
    parser.add_argument('command', choices=['preflight', 'run'])
    parser.add_argument('--scene', required=True, help='Cinematic JSON file')
    parser.add_argument('--terrain', required=True, help='Trusted unpacked .scmap, without map Lua')
    parser.add_argument('--output-root', required=True, help='Existing private local folder')
    parser.add_argument('--fullscreen', action='store_true', help='Use the primary desktop mode')
    parser.add_argument('--record', action='store_true', help='Record the game client as silent MJPEG AVI')
    parser.add_argument('--capture', action='store_true', help='Capture PNG samples')
    parser.add_argument('--qualified-test-session', action='store_true')
    parser.add_argument('--allow-shared-cache', action='store_true')
    a = parser.parse_args(argv)
    fa.require(a.command != 'run' or a.qualified_test_session, 'qualified_test_session_required')
    fa.require(not (a.fullscreen and (a.record or a.capture)), 'capture_requires_windowed_client')
    return a


def prepare(host, options):
    terrain = fa.checked_path(Path(options.terrain).absolute(), host, stat.S_ISREG)
    recipe = fa.checked_path(Path(options.scene).absolute(), host, stat.S_ISREG)
    fa.require(terrain.suffix.lower() == '.scmap' and recipe.suffix.lower() == '.json', 'invalid_scene_input')
    fa.require(terrain.stat().st_size <= 256 * fa.MIB, 'terrain_size_limit')
    # Reuse the stock runtime audit and staging plan. The diagnostic runner
    # never receives the cinematic terrain as its skirmish or a Lua scenario.
    args = argparse.Namespace(skirmish='SCMP_036', replay=None, replay_metadata=None,
        map_dir=None, prefs_dir=None, faf_root=None, retail_root=None, expect_build=None,
        expect_init_sha256=None, output_root=options.output_root, seconds=300, window=(1600, 900),
        capture=False, allow_shared_cache=options.allow_shared_cache,
        ui_mod=[(UID, str(ASSETS / 'Camera'))], ui_scale=1,
        protect=[str(terrain), str(recipe), str(ASSETS / 'battle.lua')])
    fa.faf_discover.resolve(args, host, fa)
    plan = fa.preflight(args, host)
    fa.no_retail_collision(plan['retail'], MAP_NAMES)
    fa.check_archives([Path(args.faf_root) / 'gamedata/lua.nx2'], fa.AUDITED_BUILD, fa.faf_fixture.REVISION)
    fa.require(plan['mod_hooks'] == [HOOK], 'unexpected_camera_hooks')
    baseline = fa.snapshot(plan['guards'])
    fa.require(all(baseline[p] is not None for p in plan['guards'][1:]), 'protected_input_missing')
    with fa.input_file(terrain) as f:
        size = scene.terrain_size(f.read(24))
    spec = scene.parse(fa.bounded_bytes(recipe, fa.HEADER_LIMIT), size)
    scene.check_units(spec, Path(args.faf_root) / 'gamedata/units.nx2')
    if options.record:
        from faf_movie import check_encoder
        check_encoder()
    reserve = (2048 if options.record else 128) * fa.MIB
    fa.require(shutil.disk_usage(plan['out']).free >= sum(plan['sizes'].values())
               + terrain.stat().st_size + reserve, 'insufficient_movie_space')
    # Only the camera is staged and enabled. Discard the default QA probe expectations.
    plan.update(map_names=MAP_NAMES, uids=[UID], hooks=[HOOK], scenario=None,
                terrain=terrain, baseline=baseline, spec=spec, size=size, args=args,
                summary=dict(map_size=size, terrain_sha256=baseline[terrain], scene_sha256=baseline[recipe],
                             events=len(spec['events']), ticks=spec['camera'][-1][0], settle=scene.SETTLE,
                             fullscreen=options.fullscreen, record=options.record, capture=options.capture))
    return plan


def stage(job, plan):
    fa.stage(plan['args'], plan, job)
    fa.check_archives((job / 'gamedata').iterdir(), fa.AUDITED_BUILD, fa.faf_fixture.REVISION)
    scene.check_units(plan['spec'], job / 'gamedata/units.nx2')
    folder = job / 'vault/maps' / scene.MAP
    src = plan['terrain']
    key = fa.stable_key(fa.plain(src, stat.S_ISREG))
    copied = fa.copy_new(src, folder / (scene.MAP + '.scmap'), key, fingerprint=True)
    fa.require(copied == plan['baseline'][src], 'terrain_changed')
    scenario, save, script, camera = scene.generate(plan['spec'], plan['size'], plan['profile'])
    fa.write_new(folder / (scene.MAP + '_scenario.lua'), scenario)
    fa.write_new(folder / (scene.MAP + '_save.lua'), save)
    fa.write_new(folder / (scene.MAP + '_script.lua'), script + fa.bounded_bytes(ASSETS / 'battle.lua', fa.HEADER_LIMIT))
    fa.write_new(job / 'vault/mods/Camera/route.lua', camera)
    fa.require(fa.snapshot(plan['guards']) == plan['baseline'], 'inputs_changed_during_stage')


def display_mode(host):
    host.user.SetProcessDPIAware()
    width, height = (host.user.GetSystemMetrics(k) for k in (0, 1))
    dc = fa.api(host.user, 'GetDC', fa.W.HDC, fa.W.HWND)(None)
    try:
        hz = fa.api(ctypes.windll.gdi32, 'GetDeviceCaps', ctypes.c_int, fa.W.HDC, ctypes.c_int)(dc, 116)
    finally:
        fa.api(host.user, 'ReleaseDC', ctypes.c_int, fa.W.HWND, fa.W.HDC)(None, dc)
    return f'{width},{height},{hz if hz > 1 else 60}'


def verify(data, count, mode):
    placed = re.search(rb'FAF-CINE placed (\d+)', data)
    action = re.search(rb'FAF-CINE action (\d+)', data)
    camera = re.search(rb'FAF-CINE camera (\d+)x(\d+) adapter=([^\s]+)', data)
    end = re.search(rb'FAF-CINE complete events=(\d+)', data)
    fa.require(placed and action and camera and end and placed.start() < action.start() < camera.start() < end.start()
               and int(action[1]) - int(placed[1]) == scene.SETTLE
               and int(end[1]) == count, 'scene_incomplete')
    fa.require(camera[3].decode('ascii') == mode, 'unexpected_display_mode')
    expected = (1600, 900) if mode == 'windowed' else tuple(map(int, mode.split(',')[:2]))
    fa.require((int(camera[1]), int(camera[2])) == expected, 'unexpected_size')
    return dict(placed=int(placed[1]), action=int(action[1]), width=int(camera[1]), height=int(camera[2]))


def monitor(child, job, options, plan, mode, cancelled):
    log = job / 'game.log'
    active = fa.ActiveMods()
    deadline = time.monotonic() + 60 + plan['summary']['ticks'] / 5
    recording = None
    try:
        if options.capture or options.record:
            from faf_movie import Capture
            recording = Capture(job, child.pid, options, plan['summary']['ticks'])
        while child.poll() is None:
            fa.require(not cancelled[0], 'cancelled')
            fa.require(time.monotonic() < deadline, 'cinematic_timeout')
            if log.exists():
                size = fa.plain(log, stat.S_ISREG).st_size
                fa.require(size <= fa.LOG_LIMIT, 'log_size_limit')
                offset = active.offset
                fa.require(not active.unexpected(log, size, {UID}), 'unexpected_active_mod')
                if recording and active.offset > offset:
                    # Send only new complete lines to the capture controller.
                    with fa.input_file(log) as stream:
                        stream.seek(offset)
                        recording.poll(stream.read(active.offset - offset))
            time.sleep(.025 if recording else .1)
        fa.require(child.returncode == 0, 'game_failed')
        # Include lines flushed between the last poll and process exit.
        observed = fa.log_summary(job, plan, fa.AUDITED_BUILD)
        fa.require(observed['active_mod_set_matches'], 'unexpected_mod_set')
        fa.require(observed['game_loaded'] and observed['lua_revision'] == fa.faf_fixture.REVISION
                   and observed['replay_redirected'] and observed['required_hooks'][HOOK],
                   'unexpected_cinematic_session')
        data = fa.bounded_bytes(log, fa.LOG_LIMIT)
        if b'FAF-CINE skipped' in data:
            return dict(status='skipped')
        result = verify(data, plan['summary']['events'], mode)
        if recording:
            result.update(recording.finish())
        return dict(status='played', **result)
    finally:
        if recording:
            recording.close()


def play(host, job, plan, options, cancelled):
    profile = plan['profile']
    prefs = plan['prefs'] / (profile + '.prefs')
    mode = display_mode(host) if options.fullscreen else 'windowed'
    data = fa.prefs_bytes(profile, [UID], 1).replace(b'windowed', mode.encode())
    data = data.replace(b'master_volume = 0,', (
        'fidelity = 2, shadow_quality = 3, texture_level = 0, level_of_detail = 2, '
        'render_skydome = 1, loading_tips = false, music_volume = 0, '
        f'master_volume = {35 if options.fullscreen else 0},').encode())
    argv = [str(job / 'bin' / fa.EXE), '/init', fa.INIT, '/prefs', prefs.name, '/profile', profile,
            '/map', scene.MAP, '/noAi', '/faction', '1', '/seed', '42', '/nomusic', '/nobugreport',
            '/log', str(job / 'game.log'), '/savereplay', str(job / 'local.scfareplay')]
    startup = None
    if not options.fullscreen:
        argv.extend(['/windowed', '1600', '900'])
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 4
    host.ensure_idle()
    fa.check_cache(plan['prefs'], plan['args'])
    fa.no_retail_collision(plan['retail'], MAP_NAMES)
    fa.require(not cancelled[0], 'cancelled')
    fa.write_new(prefs, data)
    try:
        with (nullcontext() if options.fullscreen else host.foreground_guard()) as guard:
            child = subprocess.Popen(argv, cwd=job / 'bin', startupinfo=startup,
                                     creationflags=subprocess.CREATE_NEW_PROCESS_GROUP)
            plan['child'] = child
            if guard:
                guard.pid = child.pid
            return monitor(child, job, options, plan, mode, cancelled)
    finally:
        if 'child' in plan:
            fa.stop_owned(plan['child'], host)
        fa.plain(prefs, stat.S_ISREG)
        prefs.unlink()


def execute(options):
    host = fa.Windows()
    with host.lock(), fa.cancel_flag() as cancelled:
        host.ensure_idle()
        plan = prepare(host, options)
        if options.command == 'preflight':
            return dict(status='candidate', **plan['summary'])
        job = Path(tempfile.mkdtemp(prefix='faf-cine-', dir=plan['out']))
        print(json.dumps(dict(private_artifact_dir=str(job))), file=sys.stderr, flush=True)
        try:
            stage(job, plan)
            result = play(host, job, plan, options, cancelled)
        finally:
            fa.require('child' not in plan or plan['child'].poll() is not None, 'owned_process_exit_unconfirmed')
            fa.require(fa.cleanup_stage(job), 'stage_cleanup_failed')
            fa.require(fa.snapshot(plan['guards']) == plan['baseline'], 'protected_input_changed')
        result.update(plan['summary'], private_artifact_dir=str(job), protected_inputs='unchanged')
        fa.write_new(job / 'cinematic.json', json.dumps(result, indent=2).encode())
        return result


def main(argv=None):
    try:
        print(json.dumps(execute(arguments(argv))))
        return 0
    except (ValueError, OSError, RuntimeError, subprocess.SubprocessError, zipfile.BadZipFile) as exc:
        reason = str(exc) if isinstance(exc, fa.Invalid) else type(exc).__name__
        print(json.dumps(dict(status='blocked', reason=reason)))
        return 2


if __name__ == '__main__':
    sys.exit(main())
