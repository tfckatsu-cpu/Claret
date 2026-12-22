"""Opt-in local discovery for faf_run. Never evaluate client Lua or unpack replays."""
from itertools import islice
import json
import os
from pathlib import Path
import re
import stat

from faf_smoke import HEADER_LIMIT, Invalid, input_file

MAX_ENTRIES = 4096
MAX_REPLAYS = 256


def _object(data):
    def unique(pairs):
        obj = dict(pairs)
        if len(obj) != len(pairs):
            raise ValueError
        return obj

    try:
        obj = json.loads(data.decode("utf-8-sig"), object_pairs_hook=unique)
        if isinstance(obj, dict):
            return obj
    except (ValueError, RecursionError):
        pass
    raise Invalid("invalid_discovery_json")


def _paths(data):
    # Only the client's simple quoted assignments. Refuse functions, concatenation,
    # duplicate assignments and multiline comments that might hide a second path.
    result = {}
    for raw in data.decode("utf-8-sig").split("\n"):
        line = raw.strip()
        if not line or (line.startswith("--") and not line.startswith("--[")):
            continue
        match = re.fullmatch(r'''([A-Za-z_]\w*)\s*=\s*(?:"((?:[^"\\]|\\\\)*)"|'((?:[^'\\]|\\\\)*)')\s*;?''', line)
        if not match or match[1] in result:
            raise Invalid("unsupported_fa_path_lua")
        result[match[1]] = (match[2] if match[2] is not None else match[3]).replace("\\\\", "\\")
    return result


def _metadata(value, host, runner, signature, folder):
    path = runner.checked_path(value, host, stat.S_ISREG)
    runner.require(path.suffix.lower() == ".fafreplay", "fafreplay_metadata_required")
    with input_file(path) as stream:
        line = stream.readline(HEADER_LIMIT + 1)
        runner.require(len(line) <= HEADER_LIMIT and line.endswith(b"\n")
                       and os.fstat(stream.fileno()).st_size > len(line), "invalid_container_header")
    h = _object(line)
    runner.require(h.get("complete") is True, "incomplete_replay_metadata")
    runner.require(h.get("featured_mod") == "faf" and h.get("sim_mods") == {}, "non_stock_replay_metadata")
    runner.require(h.get("build_signature") == signature, "replay_build_signature_mismatch")
    name = h.get("mapname", "")
    runner.require(isinstance(name, str) and (not name or name.casefold() == folder.casefold()),
                   "replay_metadata_map_mismatch")


def _select(dirs, retail, host, runner, build):
    for directory in dirs:
        try:
            base = runner.checked_path(directory, host, stat.S_ISDIR)
            with os.scandir(base) as entries:
                candidates = sorted(entry.name for entry in islice(entries, MAX_ENTRIES)
                                    if entry.name.lower().endswith(".scfareplay"))
        except (Invalid, OSError):
            continue
        for filename in candidates[:MAX_REPLAYS]:
            try:
                replay = runner.checked_path(base / filename, host, stat.S_ISREG)
                folder, name = runner.native_header(replay, build)
                location = runner.checked_path(retail / "maps" / folder, host, stat.S_ISDIR)
                for suffix in (".scmap", "_scenario.lua", "_save.lua", "_script.lua"):
                    runner.plain(location / (Path(name).stem + suffix), stat.S_ISREG)
                return replay
            except (Invalid, OSError):
                continue
    raise Invalid("no_compatible_retail_replay")


def resolve(a, host, runner):
    """Fill omitted CLI inputs. The runner still performs the full preflight."""
    skirmish = getattr(a, "skirmish", None)
    runner.require(a.replay is not None or (a.map_dir is None and a.replay_metadata is None),
                   "explicit_replay_required")
    if a.faf_root is None:
        a.faf_root = str(host.program_data() / "FAForever")
    root = runner.checked_path(a.faf_root, host, stat.S_ISDIR)
    info = _object(runner.bounded_bytes(root / ".faf_build.json", HEADER_LIMIT))
    build, signature = info.get("resolvedVersion"), info.get("signature")
    runner.require(type(build) is int and build == runner.AUDITED_BUILD and info.get("featuredMod") == "faf",
                   "unsupported_installed_build")
    runner.require(isinstance(signature, str) and re.fullmatch(r"[a-fA-F0-9]{7,64}", signature),
                   "invalid_installed_signature")
    if a.expect_build is None:
        a.expect_build = build
    runner.require(a.expect_build == build, "installed_build_mismatch")
    if a.expect_init_sha256 is None:
        a.expect_init_sha256 = runner.AUDITED_INIT_SHA256
    if a.prefs_dir is None:
        a.prefs_dir = str(host.prefs_dir())

    paths = {}
    if a.retail_root is None or (not skirmish and a.replay is None):
        try:
            paths = _paths(runner.bounded_bytes(root / "fa_path.lua", HEADER_LIMIT))
        except (ValueError, OSError):
            if a.retail_root is None:
                raise
    if a.retail_root is None:
        runner.require(paths.get("fa_path"), "missing_retail_path")
        a.retail_root = paths["fa_path"]
    retail = runner.checked_path(a.retail_root, host, stat.S_ISDIR)
    if skirmish:
        return dict(faf_root=str(a.faf_root), retail_root=str(a.retail_root), prefs_dir=str(a.prefs_dir),
                    build_signature=signature)
    status = "unverified_native"
    if a.replay is None:
        local = host.prefs_dir().parents[1]
        dirs = [local / "FAForever" / "FAForever Client" / "cache", root / "replays"]
        if paths.get("custom_vault_path"):
            dirs.append(Path(paths["custom_vault_path"]) / "replays")
        a.replay = str(_select(dirs, retail, host, runner, build))
    else:
        replay = runner.checked_path(a.replay, host, stat.S_ISREG)
        folder, _ = runner.native_header(replay, build)
        if a.replay_metadata is not None:
            _metadata(a.replay_metadata, host, runner, signature, folder)
            status = "metadata_match_payload_unverified"
    return dict(faf_root=str(a.faf_root), retail_root=str(a.retail_root), prefs_dir=str(a.prefs_dir),
                replay=str(a.replay), build_signature=signature, replay_signature_status=status)
