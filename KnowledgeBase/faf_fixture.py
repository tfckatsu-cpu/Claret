"""Closed, data-only world recipes for one private 3841 skirmish map."""
import hashlib
import json
from pathlib import Path
import re
import zipfile

from faf_smoke import Invalid, input_file

HERE = Path(__file__).parent
BASE = "SCMP_036"
REVISION = "f643861f1a37c4f7d72d66582d7cd495c442a515"
# The save is executable Lua. Accept only the reviewed retail pair, never a
# user-supplied map/script or files found by scanning a vault.
RETAIL = {
    ".scmap": "ba9a3a84270b58a37dde6f6484b208dc6275de7884f5d0f33f8b71821fa97393",
    "_save.lua": "c74f4680e12de07eb82530016d9e4e013d174150c0f946bd15b08d4e7d90a3ed",
}


def source(value):
    if re.fullmatch(r"[a-z][a-z0-9-]{0,47}", value):
        return HERE / "fixtures" / (value + ".json")
    if not value.lower().endswith(".json"):
        raise Invalid("fixture_name_or_json_required")
    return Path(value).absolute()


def unique(pairs):
    obj = dict(pairs)
    if len(obj) != len(pairs):
        raise Invalid("duplicate_fixture_key")
    return obj


def number(value, low, high):
    return type(value) is int and low <= value <= high


FIELDS = {
    "spawn": {"unit", "name", "x", "z", "health_pct", "army", "count", "dx", "dz"},
    "health": {"target", "health_pct"},
    "damage": {"target", "source", "amount"},
    "resources": {"mass", "energy"},
    "build": {"builder", "unit", "name", "x", "z"},
}


def names_for(event):
    if "name" not in event:
        return []
    count = event.get("count", 1)
    if count == 1:
        return [event["name"]]
    return [event["name"] + "_" + str(i + 1) for i in range(count)]


def validate_event(event, armies):
    op = event.get("op")
    if not isinstance(op, str) or op not in FIELDS or set(event) - FIELDS[op] - {"op", "tick"}:
        raise Invalid("invalid_fixture_operation")
    for key in FIELDS[op] & {"target", "source", "builder"}:
        ref = event.get(key)
        if not isinstance(ref, str) or ref not in armies or (key == "builder" and armies[ref] != "player"):
            raise Invalid("invalid_fixture_reference")
    if op in ("spawn", "health") and not number(event.get("health_pct", 100 if op == "spawn" else None), 1, 100):
        raise Invalid("invalid_fixture_health")
    if op == "damage" and not number(event.get("amount"), 1, 1_000_000):
        raise Invalid("invalid_fixture_damage")
    if op == "resources" and not all(number(event.get(k), 0, 1_000_000) for k in ("mass", "energy")):
        raise Invalid("invalid_fixture_resources")
    if op not in ("spawn", "build"):
        return
    army = event.get("army", "player")
    count = event.get("count", 1)
    dx, dz = event.get("dx", 0), event.get("dz", 0)
    if (not isinstance(event.get("name"), str) or not re.fullmatch(r"[a-z][a-z0-9_]{0,23}", event["name"])
            or not isinstance(event.get("unit"), str) or not re.fullmatch(r"[a-z]{3}[0-9]{4}", event["unit"])
            or army not in ("player", "enemy") or not number(count, 1, 32) or len(armies) + count > 32
            or not number(dx, -248, 248) or not number(dz, -248, 248)
            or (count > 1 and not (dx or dz))
            or not all(number(event.get(k), 4, 252) for k in ("x", "z"))
            or not number(event["x"] + dx * (count - 1), 4, 252)
            or not number(event["z"] + dz * (count - 1), 4, 252)):
        raise Invalid("invalid_fixture_placement")
    for name in names_for(event):
        if name in armies:
            raise Invalid("duplicate_fixture_unit")
        armies[name] = army


def parse(data):
    try:
        spec = json.loads(data.decode("utf-8-sig"), object_pairs_hook=unique)
    except Invalid:
        raise
    except (ValueError, RecursionError):
        raise Invalid("invalid_fixture_json") from None
    if (not isinstance(spec, dict) or set(spec) - {"version", "events", "selected_info"}
            or type(spec.get("selected_info", False)) is not bool
            or not number(spec.get("version"), 1, 1) or not isinstance(spec.get("events"), list)
            or not 1 <= len(spec["events"]) <= 32):
        raise Invalid("invalid_fixture_schema")
    armies = {}
    tick = 0
    for event in spec["events"]:
        if not isinstance(event, dict) or not number(event.get("tick"), tick, 2800):
            raise Invalid("invalid_fixture_tick")
        tick = event["tick"]
        validate_event(event, armies)
    if spec["events"][0]["tick"] != 0:
        raise Invalid("fixture_needs_initial_event")
    return spec


def literal(value):
    # Only validated, flat records with fixed field names reach LuaPlus.
    if type(value) is int:
        return str(value)
    if isinstance(value, str) and re.fullmatch(r"[a-z0-9_]+", value):
        return '"' + value + '"'
    raise Invalid("unsafe_fixture_literal")


class Fixture:
    def __init__(self, path, data, run):
        self.path = path
        self.sha256 = hashlib.sha256(data).hexdigest()
        spec = parse(data)
        self.events = spec["events"]
        self.initial = sum(e["tick"] == 0 for e in self.events)
        self.selected_info = spec.get("selected_info", False)
        self.run = run
        self.name = "fafqa_" + run[:16]
        self.folder = Path("vault/maps") / self.name

    def names_at(self, count):
        return {key for e in self.events[:count] if e.get("army") != "enemy" for key in names_for(e)}

    def enemy_at(self, count):
        return any(e.get("army") == "enemy" for e in self.events[:count])

    def check_units(self, archive):
        with input_file(archive) as stream, zipfile.ZipFile(stream) as z:
            if len(z.infolist()) > 500_000:
                raise Invalid("archive_entry_limit")
            files = {item.filename.lower() for item in z.infolist()}
        for event in self.events:
            if "unit" not in event:
                continue
            unit = event["unit"]
            if f"units/{unit}/{unit}_unit.bp" not in files:
                raise Invalid("unknown_fixture_unit")

    def generated(self, profile):
        if not re.fullmatch(r"[a-f0-9]{32}", self.run) or not re.fullmatch(r"FAFQA-[a-f0-9]{24}", profile):
            raise Invalid("invalid_fixture_identity")
        prefix = f"/maps/{self.name}/{self.name}"
        scenario = f"""version = 3
ScenarioInfo = {{
    name = '{self.name}', description = 'Private offline QA', type = 'skirmish',
    starts = true, preview = '', size = {{256, 256}}, norushradius = 55,
    map = '{prefix}.scmap', save = '{prefix}_save.lua', script = '{prefix}_script.lua',
    Configurations = {{ standard = {{
        teams = {{ {{ name = 'FFA', armies = {{'ARMY_1'}} }} }}, customprops = {{}}
    }} }}
}}
"""
        rows = ["{" + ",".join(k + "=" + literal(v) for k, v in e.items()) + "}" for e in self.events]
        script = (f"local run = '{self.run}'\nlocal profile = '{profile}'\n"
                  f"local map = '{prefix}.scmap'\nlocal events = {{\n" + ",\n".join(rows) + "\n}\n")
        return {self.folder / (self.name + "_scenario.lua"): scenario.encode("ascii"),
                self.folder / (self.name + "_script.lua"): script.encode("ascii") + (HERE / "faf_fixture.lua").read_bytes()}
