"""Data-only scene format for faf_cinematic. Never load a map's Lua files."""
import json
import re
import struct
import zipfile

from faf_fixture import unique, number, literal
from faf_smoke import Invalid, input_file

MAP = 'fafcinema'
PREFIX = f'/maps/{MAP}/{MAP}'
SETTLE = 15
VISUAL = {
    'nearFov': (10, 180), 'farFov': (10, 180),
    'nearPitch': (10, 180), 'farPitch': (10, 180),
    'shadowLod': (100, 1000), 'shadowSize': (100, 4096),
}


def check(ok, reason):
    if not ok:
        raise Invalid(reason)


def terrain_size(header):
    check(len(header) == 24 and header[:4] == b'Map\x1a', 'invalid_scmap')
    size = struct.unpack_from('<ff', header, 16)
    check(all(n in (64, 128, 256, 512, 1024, 2048, 4096) for n in size), 'invalid_map_size')
    return tuple(map(int, size))


def point(x, z, size):
    return number(x, 4, size[0] - 4) and number(z, 4, size[1] - 4)


def visual_tracks(settings, duration):
    """Each animated field has an explicit initial value and its own key times."""
    check(type(settings) is dict, 'invalid_cinema')
    fields = set(settings) - {'timeline'}
    check(fields and fields <= VISUAL.keys(), 'invalid_cinema_fields')
    tracks = {}
    for name, bounds in VISUAL.items():
        if name in fields:
            check(number(settings[name], *bounds), 'invalid_cinema_value')
            tracks[name] = [(0, settings[name])]
    timeline = settings.get('timeline', [])
    check(type(timeline) is list and len(timeline) <= 64, 'invalid_cinema_timeline')
    last = 0
    for key in timeline:
        check(type(key) is dict and number(key.get('tick'), last + 1, duration), 'invalid_cinema_tick')
        last = key['tick']
        changes = set(key) - {'tick'}
        check(changes and changes <= fields, 'invalid_cinema_target')
        for name in changes:
            check(number(key[name], *VISUAL[name]), 'invalid_cinema_value')
            tracks[name].append((last, key[name]))
    return tracks


def check_cinema(spec, enabled, max_shadow):
    if 'cinema' not in spec:
        return {}
    check(enabled, 'cinema_requires_claret_cinema')
    tracks = visual_tracks(spec['cinema'], spec['camera'][-1][0])
    check(all(value <= max_shadow for _, value in tracks.get('shadowSize', [])), 'unsupported_shadow_size')
    return tracks


def parse(data, size):
    try:
        scene = json.loads(data.decode('utf-8-sig'), object_pairs_hook=unique)
    except (ValueError, RecursionError):
        raise Invalid('invalid_scene_json') from None
    check(isinstance(scene, dict) and set(scene) - {'cinema'} == {'version', 'camera', 'events', 'start'}
          and number(scene['version'], 1, 1), 'invalid_scene_schema')
    start = scene['start']
    check(type(start) is list and len(start) == 2 and point(*start, size), 'invalid_start')
    camera = scene['camera']
    check(type(camera) is list and 2 <= len(camera) <= 64, 'invalid_camera')
    last = -1
    for key in camera:
        check(type(key) is list and len(key) == 7, 'invalid_keyframe')
        tick, x, y, z, angle, pitch, zoom = key
        check(number(tick, last + 1, 1200) and point(x, z, size) and number(y, 0, 512)
              and number(angle, -3600, 3600) and number(pitch, 5, 90)
              and number(zoom, 10, 4096), 'invalid_keyframe')
        last = tick
    check(camera[0][0] == 0 and last >= 20, 'invalid_duration')
    if 'cinema' in scene:
        visual_tracks(scene['cinema'], last)
    events = scene['events']
    check(type(events) is list and 1 <= len(events) <= 512, 'invalid_event_count')
    groups = {}
    previous = total = 0
    for event in events:
        check(type(event) is dict and number(event.get('tick'), previous, last - 1), 'invalid_event_tick')
        previous = event['tick']
        op, name = event.get('op'), event.get('name')
        check(isinstance(name, str) and re.fullmatch('[a-z][a-z0-9_]{0,23}', name), 'invalid_group')
        fields = set(event) - {'op', 'name', 'tick'}
        if op == 'spawn':
            check(fields <= {'unit', 'army', 'x', 'z', 'heading', 'altitude', 'count', 'columns', 'dx', 'dz'}
                  and name not in groups and event.get('army') in ('blue', 'red')
                  and isinstance(event.get('unit'), str) and re.fullmatch('[a-z]{3}[0-9]{4}', event['unit'])
                  and number(event.get('heading', 0), -360, 360)
                  and number(event.get('altitude', 0), 0, 100), 'invalid_spawn')
            count = event.get('count', 1)
            cols = event.get('columns', count)
            dx, dz = event.get('dx', 0), event.get('dz', 0)
            x, z = event.get('x'), event.get('z')
            check(number(count, 1, 128) and number(cols, 1, count) and total + count <= 512
                  and number(dx, -512, 512) and number(dz, -512, 512)
                  and (cols == 1 or dx) and (count == cols or dz) and point(x, z, size)
                  and point(x + (cols - 1) * dx, z + ((count - 1) // cols) * dz, size),
                  'invalid_formation')
            groups[name] = event['army']
            total += count
        else:
            check(name in groups, 'unknown_group')
            if op == 'attack':
                target = event.get('target')
                check(fields == {'target'} and isinstance(target, str) and target in groups
                      and groups[target] != groups[name], 'invalid_target')
            else:
                check(op in ('move', 'advance', 'patrol') and fields == {'x', 'z'}
                      and point(event['x'], event['z'], size), 'invalid_order')
    check(events[0]['tick'] == 0, 'missing_opening')
    return scene


def check_units(scene, archive):
    with input_file(archive) as stream, zipfile.ZipFile(stream) as z:
        files = {item.filename.lower() for item in z.infolist()}
    for event in scene['events']:
        if event['op'] == 'spawn':
            unit = event['unit']
            check(f'units/{unit}/{unit}_unit.bp' in files, 'unknown_scene_unit')


def generate(scene, size, profile):
    check(re.fullmatch('FAFQA-[a-f0-9]{24}', profile), 'invalid_scene_identity')
    scenario = f"""version = 3
ScenarioInfo = {{
    name = 'FAF Cinematic', description = 'Private offline shot', type = 'skirmish',
    starts = true, preview = '', size = {{{size[0]}, {size[1]}}}, norushradius = 10,
    map = '{PREFIX}.scmap', save = '{PREFIX}_save.lua', script = '{PREFIX}_script.lua',
    Configurations = {{standard = {{
        teams = {{{{name = 'FFA', armies = {{'ARMY_1'}}}}}}, customprops = {{}}
    }}}}
}}
"""
    x, z = scene['start']
    save = f"""local function Army()
    return {{
        personality = '', plans = '', color = 0, faction = 0,
        Economy = {{mass = 0, energy = 0}}, Alliances = {{}},
        Units = GROUP {{ orders = '', platoon = '', Units = {{
            INITIAL = GROUP {{ orders = '', platoon = '', Units = {{}} }}
        }} }}
    }}
end
Scenario = {{
    Props = {{}}, Areas = {{}}, Chains = {{}}, Orders = {{}}, Platoons = {{}},
    MasterChain = {{_MASTERCHAIN_ = {{Markers = {{
        ARMY_1 = {{ type = STRING('Blank Marker'), position = VECTOR3({x}, 0, {z}),
            orientation = VECTOR3(0, 0, 0), color = STRING('ff800080'),
            prop = STRING('/env/common/props/markers/M_Blank_prop.bp') }}
    }}}}}},
    Armies = {{ARMY_1 = Army(), ARMY_17 = Army(), NEUTRAL_CIVILIAN = Army()}}
}}
"""
    events = ['{' + ','.join(k + '=' + literal(v) for k, v in e.items()) + '}' for e in scene['events']]
    script = (f"local expectedProfile = '{profile}'\nlocal settleTicks = {SETTLE}\n"
              + 'local events = {\n' + ',\n'.join(events) + '\n}\n')
    keys = ['{' + ','.join(map(str, key)) + '}' for key in scene['camera']]
    camera = 'route = {\n' + ',\n'.join(keys) + '\n}\n'
    if 'cinema' in scene:
        tracks = visual_tracks(scene['cinema'], scene['camera'][-1][0])
        camera += 'cinema = {\n'
        for name, points in tracks.items():
            camera += name + ' = {' + ','.join(f'{{{t},{v}}}' for t, v in points) + '},\n'
        camera += '}\n'
    else:
        camera += 'cinema = false\n'
    return tuple(s.encode('ascii') for s in (scenario, save, script, camera))
