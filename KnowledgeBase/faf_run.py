"""Bounded stock FAF 3841 x86 offline QA for a qualified Windows session. Not a sandbox."""
import argparse
from contextlib import contextmanager
import ctypes
from ctypes import wintypes as W
import hashlib
import json
import os
from pathlib import Path
import re
import secrets
import shutil
import signal
import stat
import subprocess
import sys
import tempfile
import time
from uuid import UUID
import zipfile

# Isolated (-I) and embeddable Windows Python omit the script directory.
# Add only this trusted bundle, never the caller's working directory.
if __name__ == "__main__":
    sys.path.append(str(Path(__file__).resolve().parent))

import faf_discover
import faf_fixture
import faf_scenario
from faf_smoke import HEADER_LIMIT, LOG_LIMIT, MAP, NAME, VERSION, Invalid, input_file, local_path, safe_segment

EXE = "ForgedAlliance.exe"
INIT = "init_faf.lua"
PREFS = "Game.prefs"
# Original x86 engine only. Same three stamps read/written by the FAF Rust client;
# this tool only reads them. Rebuilt engines and other layouts fail closed.
ENGINE_STAMPS = (0xD3D40, 0x47612D, 0x476666)
PACKS = {p + ".nx2" for p in ("effects", "env", "etc", "loc", "lua", "meshes",
                             "mods", "projectiles", "textures", "units")}
GAMES = {"forgedalliance.exe", "supremecommander.exe", "supreme commander.exe", "main_x64.exe"}
FA_USER = Path("Gas Powered Games") / "Supreme Commander Forged Alliance"
MIB = 1024 ** 2
MAX_ENTRIES = 25_000
MAX_BYTES = 16 * 1024 * MIB
REPARSE_OR_OFFLINE = 0x400 | 0x1000 | 0x40000 | 0x400000
CLOSE_SECONDS = 7
AUDITED_BUILD = 3841
AUDITED_INIT_SHA256 = "ee450165b1870ca596c5f0997a299e1362d9915f9de17d0bd0275bb664eb236a"
AUDITED_CACHE_FILES = {p + ".1.5.3841" for p in ("cartographic", "frame", "mesh", "particle",
                        "primbatcher", "range", "sky", "terrain", "ui", "vision", "water2")}


def require(test, reason):
    if not test:
        raise Invalid(reason)


def api(dll, name, result, *args):
    f = getattr(dll, name)
    f.restype, f.argtypes = result, list(args)
    return f


class Windows:
    def __init__(self):
        require(os.name == "nt", "windows_required")
        self.kernel = ctypes.WinDLL("kernel32", use_last_error=True)
        self.shell = ctypes.WinDLL("shell32", use_last_error=True)
        self.user = ctypes.WinDLL("user32", use_last_error=True)
        self.ole = ctypes.WinDLL("ole32", use_last_error=True)
        self.close_handle = api(self.kernel, "CloseHandle", W.BOOL, W.HANDLE)

    def prefs_dir(self):
        return self.known_folder("f1b32785-6fba-4fcf-9d55-7b8e7f157091") / FA_USER

    def program_data(self):
        return self.known_folder("62ab5d82-fdc1-4dc3-a9dd-070d1d495d97")

    def known_folder(self, folder):
        class Guid(ctypes.Structure):
            _fields_ = [("a", W.DWORD), ("b", W.WORD), ("c", W.WORD), ("d", W.BYTE * 8)]
        local = Guid.from_buffer_copy(UUID(folder).bytes_le)
        init_com = api(self.ole, "CoInitializeEx", ctypes.c_long, ctypes.c_void_p, W.DWORD)
        uninit_com = api(self.ole, "CoUninitialize", None)
        free = api(self.ole, "CoTaskMemFree", None, ctypes.c_void_p)
        locate = api(self.shell, "SHGetKnownFolderPath", ctypes.c_long, ctypes.POINTER(Guid),
                     W.DWORD, W.HANDLE, ctypes.POINTER(ctypes.c_void_p))
        ptr = ctypes.c_void_p()
        require(init_com(None, 2) in (0, 1), "known_folder_com_unavailable")
        try:
            # Identify the same current user's unpackaged game's directory,
            # even if this Python is packaged. This grants no file permissions.
            require(locate(ctypes.byref(local), 0x10000, None, ctypes.byref(ptr)) == 0 and ptr.value,
                    "known_folder_unavailable")
            return Path(ctypes.wstring_at(ptr.value))
        finally:
            if ptr.value:
                free(ptr)
            uninit_com()

    def fixed(self, path):
        drive_type = api(self.kernel, "GetDriveTypeW", W.UINT, W.LPCWSTR)
        return bool(path.drive) and drive_type(path.anchor) == 3

    @contextmanager
    def lock(self):
        create = api(self.kernel, "CreateMutexW", W.HANDLE, ctypes.c_void_p, W.BOOL, W.LPCWSTR)
        ctypes.set_last_error(0)
        mutex = create(None, True, "Global\\FAFNativeReplayQA-v1")
        error = ctypes.get_last_error()
        require(mutex, "exclusive_lock_unavailable")
        try:
            require(error != 183, "another_qa_runner")
            yield
        finally:
            self.close_handle(mutex)

    def ensure_idle(self):
        class Entry(ctypes.Structure):
            _fields_ = [("size", W.DWORD), ("usage", W.DWORD), ("pid", W.DWORD),
                        ("heap", ctypes.c_size_t), ("module", W.DWORD), ("threads", W.DWORD),
                        ("parent", W.DWORD), ("priority", W.LONG), ("flags", W.DWORD),
                        ("exe", W.WCHAR * 260)]
        snapshot = api(self.kernel, "CreateToolhelp32Snapshot", W.HANDLE, W.DWORD, W.DWORD)
        first = api(self.kernel, "Process32FirstW", W.BOOL, W.HANDLE, ctypes.POINTER(Entry))
        nxt = api(self.kernel, "Process32NextW", W.BOOL, W.HANDLE, ctypes.POINTER(Entry))
        handle = snapshot(2, 0)  # TH32CS_SNAPPROCESS
        require(handle not in (None, ctypes.c_void_p(-1).value), "process_inventory_unavailable")
        try:
            row = Entry()
            row.size = ctypes.sizeof(row)
            require(first(handle, ctypes.byref(row)), "process_inventory_unavailable")
            while True:
                require(row.exe.casefold() not in GAMES, "game_already_running")
                if not nxt(handle, ctypes.byref(row)):
                    require(ctypes.get_last_error() == 18, "process_inventory_unavailable")
                    break
        finally:
            self.close_handle(handle)

    def request_close(self, process):
        self.post_owned(process, 0x10)  # WM_CLOSE

    def post_owned(self, process, message):
        callback = ctypes.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
        enumerate_windows = api(self.user, "EnumWindows", W.BOOL, callback, W.LPARAM)
        window_pid = api(self.user, "GetWindowThreadProcessId", W.DWORD, W.HWND, ctypes.POINTER(W.DWORD))
        visible = api(self.user, "IsWindowVisible", W.BOOL, W.HWND)
        post = api(self.user, "PostMessageW", W.BOOL, W.HWND, W.UINT, W.WPARAM, W.LPARAM)

        @callback
        def notify_owned(hwnd, _):
            pid = W.DWORD()
            if (visible(hwnd) and process.poll() is None
                    and window_pid(hwnd, ctypes.byref(pid)) and pid.value == process.pid):
                post(hwnd, message, 0, 0)
            return True

        enumerate_windows(notify_owned, 0)


def plain(path, kind=None):
    s = path.lstat()
    require(not (getattr(s, "st_file_attributes", 0) & REPARSE_OR_OFFLINE), "linked_or_offline_path")
    require(stat.S_ISREG(s.st_mode) or stat.S_ISDIR(s.st_mode), "non_plain_path")
    if kind:
        require(kind(s.st_mode), "unexpected_path_type")
    return s


def checked_path(value, host, kind=None, missing=False):
    p = local_path(str(value))
    require(p.is_absolute() and p != p.parent and host.fixed(p), "fixed_absolute_path_required")
    require(all(x not in (".", "..") and not x.endswith((".", " ")) and "~" not in x
                for x in p.parts[1:]), "ambiguous_path")
    for ancestor in reversed(p.parents):
        plain(ancestor, stat.S_ISDIR)
    try:
        plain(p, kind)
    except FileNotFoundError:
        require(missing, "required_path_missing")
    return p


def tree(root, *, skip_git=False):
    # Check every encountered item; never follow a link, reparse point or device.
    stack = [root]
    seen = 0
    while stack:
        p = stack.pop()
        s = plain(p)
        seen += 1
        require(seen <= MAX_ENTRIES, "tree_entry_limit")
        yield p, s
        if stat.S_ISDIR(s.st_mode):
            with os.scandir(p) as listing:
                for item in listing:
                    if skip_git and item.name.casefold() == ".git":
                        continue
                    stack.append(Path(item.path))
                    require(len(stack) + seen <= MAX_ENTRIES, "tree_entry_limit")


def bounded_bytes(path, limit):
    plain(path, stat.S_ISREG)
    with input_file(path) as f:
        data = f.read(limit + 1)
    require(len(data) <= limit, "small_file_limit")
    return data


def stable_key(s):
    return s.st_dev, s.st_ino, s.st_size, s.st_mtime_ns


def digest(path, size):
    with input_file(path) as f:
        before = os.fstat(f.fileno())
        require(before.st_size == size, "input_changed_during_read")
        sha = hashlib.sha256()
        bytes_left = size
        while bytes_left:
            chunk = f.read(min(bytes_left, MIB))
            require(chunk, "input_changed_during_read")
            sha.update(chunk)
            bytes_left -= len(chunk)
        require(stable_key(before) == stable_key(os.fstat(f.fileno())), "input_changed_during_read")
        return sha.hexdigest()


def snapshot(paths):
    # Contents and presence, scoped; not a file/registry monitor.
    result, total = {}, 0
    for p in paths:
        try:
            plain(p)
        except FileNotFoundError:
            result[p] = None
            continue
        for item, s in tree(p, skip_git=True):
            if item in result:
                continue
            require(len(result) < MAX_ENTRIES, "protected_entry_limit")
            if stat.S_ISDIR(s.st_mode):
                result[item] = "dir"
            else:
                total += s.st_size
                require(total <= MAX_BYTES, "protected_byte_limit")
                result[item] = digest(item, s.st_size)
    return result


def same_root(a, b):
    return a == b or a in b.parents or b in a.parents


def native_header(replay_file, build):
    require(replay_file.suffix.lower() == ".scfareplay", "native_replay_required")
    with input_file(replay_file) as f:
        parts = f.read(HEADER_LIMIT).split(b"\0", 3)
    require(len(parts) == 4 and bool(parts[3]) and parts[1] in (b"", b"\r\n", b"\n"),
            "unsupported_replay_header")
    v = re.fullmatch(VERSION, parts[0])
    m = re.fullmatch(MAP, parts[2].replace(b"\\", b"/"), re.I | re.ASCII)
    require(v and m, "unsupported_replay_header")
    require(int(v[1]) == build, "replay_build_mismatch")
    # Native 3841: CRLF, optional DOS EOF, NUL, then length-prefixed Lua sim mods.
    require(re.match(rb"^\r\n\x1a?\x00\x02\x00\x00\x00\x04\x05", parts[3]),
            "missing_or_nonempty_sim_mods")
    names = tuple(part.decode("ascii", "replace") for part in m.groups())
    require(all(safe_segment(p) for p in names), "unsafe_replay_map_path")
    return names


def check_exe(path, build):
    with input_file(path) as f:
        dos = f.read(64)
        require(len(dos) == 64 and dos[:2] == b"MZ", "unsupported_engine")
        offset = int.from_bytes(dos[60:64], "little")
        require(64 <= offset <= 65536, "unsupported_engine")
        f.seek(offset)
        require(f.read(6) == b"PE\0\0\x4c\x01", "unsupported_engine")
        for offset in ENGINE_STAMPS:
            f.seek(offset)
            stamp = f.read(4)
            require(len(stamp) == 4 and int.from_bytes(stamp, "little") == build, "engine_build_mismatch")


def check_archives(archives, build, revision=None):
    # Read a literal stock version, not package filenames or the init banner.
    stamp = None
    for p in archives:
        with input_file(p) as stream, zipfile.ZipFile(stream) as z:
            require(len(z.infolist()) <= 500_000, "archive_entry_limit")
            candidates = [m for m in z.infolist() if m.filename.replace("\\", "/").lower() == "lua/version.lua"]
            if not candidates:
                continue
            require(p.name.lower() == "lua.nx2" and len(candidates) == 1 and stamp is None,
                    "ambiguous_lua_version")
            m = candidates[0]
            require(0 < m.file_size <= HEADER_LIMIT and m.compress_size <= HEADER_LIMIT, "lua_version_size")
            with z.open(m) as f:
                stamp = f.read(HEADER_LIMIT + 1)
            require(len(stamp) <= HEADER_LIMIT, "lua_version_size")
    require(stamp is not None, "lua_version_unavailable")
    version = re.findall(rb"""(?m)^\s*local Version\s*=\s*["']([0-9]{1,9})["'][ \t]*(?:--[^\r\n]*)?\r?$""", stamp)
    game = re.findall(rb"""(?m)^\s*local GameType\s*=\s*["']([A-Za-z]+)["'][ \t]*(?:--[^\r\n]*)?\r?$""", stamp)
    require(version == [str(build).encode()] and [g.lower() for g in game] == [b"faf"], "lua_build_or_game_type_mismatch")
    if revision:
        commits = re.findall(rb"""(?m)^\s*local Commit\s*=\s*["']([0-9a-f]{40})["']""", stamp)
        require(commits == [revision.encode("ascii")], "fixture_revision_mismatch")


def mod_manifest(path, uid):
    data = bounded_bytes(path / "mod_info.lua", HEADER_LIMIT)
    uids = re.findall(rb"""(?m)^[ \t]*uid\s*=\s*["']([^"'\r\n]+)["'][ \t]*,?[ \t]*(?:--[^\r\n]*)?\r?$""", data)
    flags = re.findall(rb"(?m)^[ \t]*ui_only\s*=\s*(true|false)[ \t]*,?[ \t]*(?:--[^\r\n]*)?\r?$", data)
    require(uids == [uid.encode("ascii")] and flags == [b"true"], "ui_mod_manifest_mismatch")


def lua_ascii_path(path):
    value = path.as_posix()
    require(value.isascii() and all(32 <= ord(ch) < 127 for ch in value), "unsupported_lua_path")
    return '"' + value.replace("\\", "\\\\").replace('"', '\\"') + '"'


def check_cache(prefs, a):
    cache = prefs / "cache"
    try:
        plain(cache, stat.S_ISDIR)
    except FileNotFoundError:
        return "missing"
    index = 0
    with os.scandir(cache) as contents:
        for index, entry in enumerate(contents, 1):
            require(a.allow_shared_cache and a.expect_init_sha256.lower() == AUDITED_INIT_SHA256,
                    "stock_shader_cache_not_empty")
            s = plain(Path(entry.path), stat.S_ISREG)
            require(index <= len(AUDITED_CACHE_FILES) and s.st_nlink == 1
                    and entry.name.casefold() in AUDITED_CACHE_FILES, "unsupported_shader_cache")
        return "accepted_stock_churn" if index else "empty"


def no_retail_collision(retail, names):
    # The custom map mounts at /maps/<folder>; the retail root also owns /maps.
    # Treat case/trailing-space-or-dot aliases as collisions even on test hosts
    # whose local filesystem happens to be case-sensitive.
    plain(retail / "maps", stat.S_ISDIR)
    key = names[0].rstrip(" .").casefold()
    with os.scandir(retail / "maps") as entries:
        require(not any(entry.name.rstrip(" .").casefold() == key for entry in entries),
                "custom_map_collides_with_retail")


def check_skirmish(folder, name):
    # Only stock loose skirmishes with unambiguous scenario and map filenames.
    data = bounded_bytes(folder / (name + "_scenario.lua"), MIB)
    types = re.findall(rb"""(?mi)^\s*type\s*=\s*['"]([^'"]+)['"]""", data)
    maps = re.findall(rb"""(?mi)^\s*map\s*=\s*['"]([^'"]+)['"]""", data.lower())
    expected = f"/maps/{name}/{name}.scmap".lower().encode()
    require(types == [b"skirmish"] and maps == [expected], "unsupported_skirmish_map")


def check_mode(a):
    # Reject mixed or empty player options before discovery can touch replay paths.
    skirmish = getattr(a, "skirmish", None)
    if skirmish is not None:
        require(re.fullmatch(r"SCMP_[0-9]{3}", skirmish), "invalid_retail_skirmish")
        require(a.replay is None and a.map_dir is None and a.replay_metadata is None,
                "skirmish_replay_conflict")
    require(not getattr(a, "predeployed", False) or skirmish, "predeployed_requires_skirmish")


def preflight(a, host):
    check_mode(a)
    require(a.expect_build == AUDITED_BUILD, "unsupported_build")
    require(a.expect_init_sha256.lower() == AUDITED_INIT_SHA256, "unsupported_init_digest")
    require(5 <= a.seconds <= 300 and 640 <= a.window[0] <= 3840 and 480 <= a.window[1] <= 2160,
            "invalid_time_or_window")
    require(0.75 <= a.ui_scale <= 2 and len(a.ui_mod) <= 16 and len(a.protect) <= 32, "invalid_scope")
    require(len({u for u, _ in a.ui_mod}) == len(a.ui_mod)
            and all(re.fullmatch(NAME, u) for u, _ in a.ui_mod), "invalid_or_duplicate_mod_uid")
    directory = lambda p: checked_path(p, host, stat.S_ISDIR)
    root, retail, out, prefs = map(directory, (a.faf_root, a.retail_root, a.output_root, a.prefs_dir))
    skirmish = getattr(a, "skirmish", None)
    recipe = getattr(a, "fixture", None)
    if recipe is not None:
        require(skirmish == faf_fixture.BASE and not getattr(a, "predeployed", False)
                and getattr(a, "scenario", None), "fixture_requires_stock_036_and_scenario")
    if skirmish is not None:
        game_replay = None
        map_names = (skirmish, skirmish + ".scmap")
    else:
        game_replay = checked_path(a.replay, host, stat.S_ISREG)
        map_names = native_header(game_replay, a.expect_build)
    primary = checked_path(prefs / PREFS, host, stat.S_ISREG, missing=True)
    require(prefs == directory(host.prefs_dir()), "preferences_do_not_match_known_folder")
    cache_status = check_cache(prefs, a)
    guards = (primary, *(checked_path(p, host) for p in a.protect))
    mods, names = [], set()
    for uid, value in a.ui_mod:
        mod = directory(value)
        require(re.fullmatch(r"[A-Za-z0-9][A-Za-z0-9_.-]{0,62}", mod.name)
                and mod.suffix.lower() not in {".zip", ".rar", ".scd"}
                and mod.name.lower() not in names, "unsupported_or_duplicate_mod_folder")
        names.add(mod.name.lower())
        mod_manifest(mod, uid)
        mods.append((uid, mod))
    scenario = None
    if getattr(a, "scenario", None) or skirmish:
        scripts = getattr(a, "scenario", None) or []
        require(len(scripts) <= faf_scenario.MAX_CHECKS, "too_many_scenarios")
        data = []
        for script in scripts:
            path = checked_path(Path(script).absolute(), host, stat.S_ISREG)
            require(path.suffix.lower() == ".lua", "lua_scenario_required")
            data.append(bounded_bytes(path, HEADER_LIMIT))
        require(faf_scenario.UID not in {u.lower() for u, _ in mods}
                and faf_scenario.FOLDER.lower() not in names, "reserved_probe_identity")
        scenario = faf_scenario.Scenario(data or faf_scenario.PLAYER_SMOKE, a.capture, skirmish=bool(skirmish))
    custom_map = directory(a.map_dir) if a.map_dir else None
    if custom_map:
        require(custom_map.name.casefold() == map_names[0].casefold(), "wrong_custom_map_folder")
    map_dir = custom_map or directory(retail / "maps" / map_names[0])
    stem = Path(map_names[1]).stem
    for suffix in (".scmap", "_scenario.lua", "_save.lua", "_script.lua"):
        plain(map_dir / (stem + suffix), stat.S_ISREG)
    if custom_map:
        no_retail_collision(retail, map_names)
    if skirmish:
        check_skirmish(map_dir, skirmish)
    fixtures = [map_dir, *(m for _, m in mods)]
    fixture = None
    generated = {}
    profile = "FAFQA-" + secrets.token_hex(12)
    if recipe is not None:
        path = checked_path(faf_fixture.source(recipe), host, stat.S_ISREG)
        fixture = faf_fixture.Fixture(path, bounded_bytes(path, HEADER_LIMIT), scenario.run)
        generated = fixture.generated(profile)
        scenario.fixture = fixture
        fixtures.append(path)
        map_names = (fixture.name, fixture.name + ".scmap")
        no_retail_collision(retail, map_names)
    if game_replay:
        fixtures.append(game_replay)
    if scenario:
        guards = tuple(dict.fromkeys((*guards, *fixtures)))
    distinct = [root, retail, prefs, *fixtures, *guards]
    require(not any(same_root(out, p) for p in distinct)
            and not any(g == prefs or g in prefs.parents for g in guards),
            "output_or_guard_overlaps_inputs")
    require(all(not same_root(prefs, p) for p in (root, retail, *(m for _, m in mods))),
            "preferences_overlap_install")
    # Verify the retail mount root, not the FAF override root.
    plain(retail / "gamedata" / "lua.scd", stat.S_ISREG)
    for name in ("gamedata", "maps", "movies", "fonts", "sounds"):
        for _ in tree(directory(retail / name)):
            pass
    lua_ascii_path(retail)
    lua_ascii_path(out)
    bin_dir, data_dir = directory(root / "bin"), directory(root / "gamedata")
    engine = bin_dir / EXE
    plain(engine, stat.S_ISREG)
    stock_init = bin_dir / INIT
    require(hashlib.sha256(bounded_bytes(stock_init, MIB)).hexdigest() == a.expect_init_sha256.lower(),
            "stock_init_hash_mismatch")
    check_exe(engine, a.expect_build)
    libraries = [p for p in bin_dir.iterdir() if p.suffix.lower() == ".dll"]
    require(any(p.name.lower() == "bugsplat.dll" for p in libraries), "stock_libraries_missing")
    packs = [p for p in data_dir.iterdir() if p.name.lower() in PACKS]
    require(len({p.name.lower() for p in packs}) == len(packs), "ambiguous_gamedata")
    check_archives(packs, a.expect_build, faf_fixture.REVISION if fixture else None)
    files = [(engine, Path("bin") / EXE), (stock_init, Path("bin") / INIT)]
    if game_replay:
        files.append((game_replay, Path("fixture.scfareplay")))
    files += [(p, Path("bin") / p.name) for p in libraries]
    files += [(p, Path("gamedata") / p.name) for p in packs]
    if fixture:
        fixture.check_units(data_dir / "units.nx2")
        for suffix, expected in faf_fixture.RETAIL.items():
            path = map_dir / (skirmish + suffix)
            require(digest(path, path.stat().st_size) == expected, "fixture_base_mismatch")
            files.append((path, fixture.folder / (fixture.name + suffix)))
    overlays = [(p, Path("vault/mods") / p.name) for _, p in mods]
    if custom_map:
        overlays.append((custom_map, Path("vault/maps") / custom_map.name))
    for src, dst in overlays:
        for p, s in tree(src):
            require(not any(n.lower() in (".git", PREFS.lower()) or n.lower().endswith(".prefs")
                            for n in p.relative_to(src).parts), "non_fixture_file_in_overlay")
            if stat.S_ISREG(s.st_mode):
                files.append((p, dst / p.relative_to(src)))
    require(len(files) + len(generated) <= MAX_ENTRIES, "stage_entry_limit")
    file_keys = {dst: stable_key(plain(src, stat.S_ISREG)) for src, dst in files}
    sizes = {dst: v[2] for dst, v in file_keys.items()}
    sizes.update({dst: len(data) for dst, data in generated.items()})
    require(len(sizes) == len(files) + len(generated) and sum(sizes.values()) <= MAX_BYTES, "stage_collision_or_byte_limit")
    require(shutil.disk_usage(out).free >= sum(sizes.values()) + 64 * MIB, "insufficient_scratch_space")
    require(all(len(str(out / ("faf-qa-" + "0" * 24) / d)) < 240 for d in sizes),
            "stage_path_too_long")
    staged_hooks = {"/" + dst.relative_to("vault").as_posix().lower() for dst in sizes
                    if dst.parts[:2] == ("vault", "mods") and dst.parts[3].lower() == "hook"}
    hooks = {p for p in staged_hooks if p.endswith("/hook/lua/ui/game/gamemain.lua")}
    for value in getattr(a, "require_hook", []):
        path = value.lower()
        require(path in staged_hooks and path.endswith(".lua"), "expected_hook_not_staged")
        hooks.add(path)
    uids = [uid for uid, _ in mods]
    if scenario:
        hooks.add("/mods/fafqaprobe/hook/lua/ui/game/gamemain.lua")
        uids.append(faf_scenario.UID)
    return dict(scenario=scenario, skirmish=skirmish, fixture=fixture, profile=profile, generated=generated,
                hooks=sorted(hooks), out=out, prefs=prefs,
                retail=retail, primary=primary, guards=guards, files=files,
                sizes=sizes, file_keys=file_keys, cache_status=cache_status,
                map_names=map_names, custom_map=bool(custom_map), uids=uids)


def write_new(path, data):
    with path.open("xb") as f:
        f.write(data)


def copy_new(src, dst, expected):
    size = expected[2]
    dst.parent.mkdir(parents=True, exist_ok=True)
    plain(src, stat.S_ISREG)
    with input_file(src) as f:
        before = os.fstat(f.fileno())
        require(stable_key(before) == expected, "source_changed_before_copy")
        with dst.open("xb") as out:
            left = size
            while left:
                chunk = f.read(min(MIB, left))
                require(chunk, "source_changed_during_copy")
                out.write(chunk)
                left -= len(chunk)
        require(stable_key(before) == stable_key(os.fstat(f.fileno())), "source_changed_during_copy")


def stage(a, plan, job):
    for src, rel in plan["files"]:
        copy_new(src, job / rel, plan["file_keys"][rel])
    for name in ("vault/maps", "vault/mods"):
        (job / name).mkdir(parents=True, exist_ok=True)
    fa_path = lua_ascii_path(plan["retail"])
    vault = lua_ascii_path(job / "vault")
    write_new(job / "fa_path.lua", (
        f'fa_path = {fa_path}\ncustom_vault_path = {vault}\n'
        f'GameType = "faf"\nGameVersion = "{a.expect_build}"\n'
        'ClientVersion = "1.1.0"\nForceAffinity = "false"\n').encode("ascii"))
    require(hashlib.sha256(bounded_bytes(job / "bin" / INIT, MIB)).hexdigest() == a.expect_init_sha256.lower(),
            "staged_init_hash_mismatch")
    check_exe(job / "bin" / EXE, a.expect_build)
    fixture = plan["fixture"]
    check_archives((job / "gamedata").iterdir(), a.expect_build, faf_fixture.REVISION if fixture else None)
    if fixture:
        folder = job / fixture.folder
        for suffix, expected in faf_fixture.RETAIL.items():
            dest = folder / (fixture.name + suffix)
            require(digest(dest, dest.stat().st_size) == expected, "staged_fixture_base_mismatch")
        for dest, data in plan["generated"].items():
            write_new(job / dest, data)
    if not plan["skirmish"]:
        require(native_header(job / "fixture.scfareplay", a.expect_build) == plan["map_names"], "staged_replay_changed")
    for mod_uid, old in a.ui_mod:
        mod_manifest(job / "vault" / "mods" / Path(old).name, mod_uid)


def prefs_bytes(profile, uids, scale, selected_info=False):
    active = "".join(f'    ["{uid}"] = true,\n' for uid in uids)
    selection = '    gui_enhanced_unitview = 1, gui_detailed_unitview = 0,\n' if selected_info else ''
    return (
        'version = {major = 1}\n'
        f'profile = {{current = 1, profiles = {{{{Name = "{profile}", options = {{\n'
        '    primary_adapter = "windowed", secondary_adapter = "disabled",\n'
        f'    ui_scale = {scale:g}, ui_scale_auto = false, master_volume = 0,\n'
        f'{selection}'
        '} } } }\n'
        'active_mods = {\n' + active + '}\n'
    ).encode("ascii")


def command(job, qa_prefs, profile, window, skirmish=None, predeployed=False, fixture=None):
    if fixture:
        require(skirmish == faf_fixture.BASE and not predeployed and re.fullmatch(r"fafqa_[0-9a-f]{16}", fixture.name),
                "invalid_fixture_launch")
    if skirmish:
        require(re.fullmatch(r"SCMP_[0-9]{3}", skirmish), "invalid_retail_skirmish")
        session = ["/map", fixture.name if fixture else skirmish, "/noAi", "/faction", "1", "/seed", "42",
                   *(["/predeployed"] if predeployed else []),
                   "/savereplay", str(job / "local.scfareplay")]
    else:
        session = ["/replay", str(job / "fixture.scfareplay")]
    return [str(job / "bin" / EXE), "/init", INIT, "/prefs", qa_prefs.name, "/profile", profile,
            "/log", str(job / "game.log"), *session, "/nobugreport",
            "/windowed", str(window[0]), str(window[1])]


@contextmanager
def cancel_flag():
    cancel = [False]
    def request(_sig, _frame):
        cancel[0] = True
    previous = signal.signal(signal.SIGINT, request)
    try:
        yield cancel
    finally:
        signal.signal(signal.SIGINT, previous)


def stop_owned(child, host):
    if child.poll() is not None:
        return "exited"
    try:
        host.request_close(child)
        child.wait(CLOSE_SECONDS)
        return "closed"
    except (OSError, subprocess.TimeoutExpired):
        if child.poll() is None:
            try:
                child.terminate()  # subprocess retains the original Windows HANDLE
            except OSError:
                if child.poll() is None:
                    raise
            child.wait(CLOSE_SECONDS)
        return "terminated"


def play(a, host, job, argv, cancelled, scenario=None):
    require(not cancelled[0], "cancelled")
    startup = None
    if os.name == "nt" and scenario:
        startup = subprocess.STARTUPINFO()
        startup.dwFlags |= subprocess.STARTF_USESHOWWINDOW
        startup.wShowWindow = 4  # SW_SHOWNOACTIVATE is a request, FAF can still activate itself.
    child = subprocess.Popen(argv, executable=argv[0], cwd=job / "bin", shell=False, startupinfo=startup,
                             stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                             creationflags=getattr(subprocess, "CREATE_NEW_PROCESS_GROUP", 0))
    reason = "window_elapsed"
    try:
        try:
            print(json.dumps({"schema": 1, "event": "owned_process_started",
                              "process_id": child.pid, "private_artifact_dir": str(job)}),
                  file=sys.stderr, flush=True)
        except OSError:
            pass  # A disconnected reporter does not own the original child.
        deadline = time.monotonic() + a.seconds
        next_wake = 0
        while child.poll() is None and time.monotonic() < deadline and not cancelled[0]:
            try:
                s = plain(job / "game.log", stat.S_ISREG)
                if s.st_size > LOG_LIMIT:
                    reason = "log_size_limit"
                    break
                if scenario and scenario.poll(job, child.pid, deadline):
                    reason = "scenario_complete"
                    try:
                        child.wait(max(0, min(5, deadline - time.monotonic())))
                    except subprocess.TimeoutExpired:
                        pass
                    break
            except FileNotFoundError:
                pass
            # On 3841 the D3D window can wait for a message after PrintWindow.
            # WM_NULL wakes the owned window without focus, keyboard or pointer input.
            if scenario and scenario.images and time.monotonic() >= next_wake:
                host.post_owned(child, 0)
                next_wake = time.monotonic() + 0.25
            time.sleep(0.05 if scenario else 0.20)
        if cancelled[0]:
            reason = "cancelled"
        elif child.poll() is not None and reason == "window_elapsed":
            reason = "exited"
    finally:
        try:
            shutdown = stop_owned(child, host)
        except (OSError, subprocess.TimeoutExpired) as e:
            raise Invalid("owned_process_exit_unconfirmed") from e
    return dict(stop=reason, shutdown=shutdown, process_exit_code=child.returncode,
                exit_before_requested_close=reason == "exited")


def log_summary(job, plan, build):
    data = bounded_bytes(job / "game.log", LOG_LIMIT)
    archive_build = re.compile(rb"[ \t]*info:[ \t]+Supreme Commander: Forged Alliance Lua version "
                               + str(build).encode() + rb" at faf \([^)]+\)[ \t]*", re.I)
    # Stock userInit prints this even when no mod happens to call version.GetVersion().
    user_build = re.compile(rb"[ \t]*debug:[ \t]+Lua user environment initialized with game version "
                            + str(build).encode() + rb", game type FAF and at commit hash ([0-9a-f]{40})", re.I)
    revision = None
    heading = re.compile(rb"[ \t]*info:[ \t]+Active mods in session:[ \t]*", re.I)
    mod_line = re.compile(rb'[ \t]*info:[ \t]+"[^"\r\n]*"[ \t]+v[ \t]*[^ \t]{1,24}'
                          rb"[ \t]+\((" + NAME.encode() + rb")\)[ \t]+by[ \t]+.*", re.I)
    wanted = ('Background task "Map loader /maps/' + '/'.join(plan["map_names"]) + '" finished.').encode()
    runtime_build = active = map_loaded = malformed = False
    sessions = 0
    active_uids = set()
    counts = {"warning": 0, "error": 0}
    hooks = set()
    local_replay = ('info: Saving replay to "' + str(job / "local.scfareplay") + '"').encode("ascii")
    replay_redirected = False
    faults = []
    stock_icons = []
    icon_header = -10
    for number, row in enumerate(data.splitlines(keepends=True), 1):
        line = row.rstrip(b"\r\n")
        level = re.match(rb"[ \t]*(warning|error):", line, re.I)
        if level:
            counts[level[1].decode().lower()] += 1
            # Stock Blueprints.lua:318-338 reads icon settings from ordinary Game.prefs.
            # Only classify its two caught, pre-session missing-vault diagnostics.
            if not sessions and line.startswith(b"warning: Blueprints.lua - Unable to load icons from mod "):
                icon_header = number
            if (not sessions and number == icon_header + 1 and
                    (re.fullmatch(rb"warning: Unable to find file /mods/.+/mod_icons\.lua", line)
                     or line.lower().endswith(b'blueprints.lua(338): access to nonexistent global variable "scriptediconassignments"'))):
                stock_icons.append(number)
            elif stock_icons and number == stock_icons[-1] + 1 and line.strip() == b"warning: stack traceback:":
                pass
            elif re.search(rb"(?i)(?:error running|lua error|stack traceback|attempt to |nonexistent global|"
                         rb"error importing|error loading|syntax error|cannot yield|yield across)", line):
                faults.append(number)
        if not row.endswith(b"\n"):
            continue  # never accept a positive marker from a partial line
        hook = re.fullmatch(rb"[ \t]*info:[ \t]+Hooked (/[^ ]+) with (/mods/[^ ]+/hook/[^ ]+)", line, re.I)
        if hook and hook[2].lower().endswith(b"/hook" + hook[1].lower()):
            hooks.add(hook[2].decode("ascii", "replace").lower())
        if line == local_replay:
            replay_redirected = True
        stamp = user_build.fullmatch(line)
        if stamp:
            revision = stamp[1].decode("ascii")
        runtime_build = runtime_build or bool(stamp or archive_build.fullmatch(line))
        info = re.match(rb"[ 	]*info:[ 	]+(.*)", line, re.I)
        map_loaded = map_loaded or bool(info and info[1].lower().rstrip() == wanted.lower())
        if heading.fullmatch(line):
            sessions += 1
            active = True
        elif sessions:
            m = mod_line.fullmatch(line)
            if m:
                uid = m[1].decode("ascii")
                malformed = malformed or not active or uid in active_uids
                active_uids.add(uid)
            elif active and re.match(rb'[ 	]*info: *(?:	| +")', line, re.I):
                # The stock block prints indented quoted rows. Do not silently
                # stop on a bad row and greenlight a partial active-mod list.
                malformed = True
            else:
                active = False
    expected = set(plan["uids"])
    return dict(lua_revision=revision, replay_redirected=replay_redirected, required_hooks={p: p in hooks for p in plan.get("hooks", [])},
                stock_icon_warning_lines=stock_icons[:20], lua_fault_lines=faults[:20], lua_fault_count=len(faults),
                lua_build_stamp_seen=runtime_build, map_loader_line_seen=map_loaded,
                session_mod_list_seen=sessions >= 1, session_mod_list_malformed=malformed or sessions > 1,
                active_mod_set_matches=sessions == 1 and not malformed and active_uids == expected,
                unexpected_active_mods=len(active_uids - expected),
                selected_ui_uids_seen=[uid for uid in plan["uids"] if uid in active_uids],
                whole_log_severity_lines=counts, incomplete_log_tail=bool(data and not data.endswith(b"\n")),
                native_input="not_checked", visual="not_checked",
                assertions="not_checked")


def cleanup_stage(job):
    # Only the fresh job's runtime copies. Keep log, images and profile evidence.
    try:
        for name in ("bin", "gamedata", "vault"):
            root = job / name
            if root.exists():
                for _ in tree(root):
                    pass
                shutil.rmtree(root)
        for name in ("fixture.scfareplay", "local.scfareplay", "fa_path.lua"):
            (job / name).unlink(missing_ok=True)
        return True
    except (OSError, Invalid):
        return False


def run(a, host, plan, result):
    require(a.qualified_test_session, "qualified_test_session_confirmation_required")
    job = Path(tempfile.mkdtemp(prefix="faf-qa-", dir=plan["out"]))
    result["private_artifact_dir"] = str(job)
    result["log"] = str(job / "game.log")
    scenario = plan["scenario"]
    fixture = plan["fixture"]
    baseline = snapshot(plan["guards"])
    if fixture:
        require(baseline[fixture.path] == fixture.sha256, "fixture_changed_before_stage")
    require(all(baseline[p] is not None for p in plan["guards"][1:]), "protected_input_missing")
    result["prefs_before_sha256"] = baseline[plan["primary"]]
    if (scenario or a.backup_prefs) and baseline[plan["primary"]] is not None:
        data = bounded_bytes(plan["primary"], 16 * MIB)
        require(hashlib.sha256(data).hexdigest() == baseline[plan["primary"]], "primary_changed_before_backup")
        write_new(job / "private-original-prefs.backup", data)
        result["original_prefs_backup_written"] = True
    profile = plan["profile"]
    qa_prefs = plan["prefs"] / (profile + ".prefs")
    created = False
    safe_to_clean = True
    with cancel_flag() as cancelled:
        try:
            stage(a, plan, job)
            if scenario:
                faf_scenario.stage(job, scenario, profile, a.ui_scale, a.window)
            require(snapshot(plan["guards"]) == baseline, "protected_input_changed_before_launch")
            result["stock_cache_check"] = check_cache(plan["prefs"], a)
            if plan["custom_map"] or fixture:
                no_retail_collision(plan["retail"], plan["map_names"])
            host.ensure_idle()
            require(not cancelled[0], "cancelled")
            with qa_prefs.open("xb") as f:
                created = True
                f.write(prefs_bytes(profile, plan["uids"], a.ui_scale, fixture and fixture.selected_info))
            argv = command(job, qa_prefs, profile, a.window, plan["skirmish"], getattr(a, "predeployed", False), fixture)
            result.update(play(a, host, job, argv, cancelled, scenario=scenario))
        except Invalid as e:
            if str(e) == "owned_process_exit_unconfirmed":
                safe_to_clean = False
            raise
        finally:
            try:
                after = snapshot(plan["guards"])
                result["prefs_after_sha256"] = after[plan["primary"]]
                result["protected_inputs"] = "unchanged" if after == baseline else "changed"
            except (Invalid, OSError):
                result["protected_inputs"] = "unverified"
            if created:
                result["disposable_prefs_removed"] = False
                if safe_to_clean:
                    try:
                        data = bounded_bytes(qa_prefs, 16 * MIB)
                        write_new(job / "test-profile.prefs", data)
                        qa_prefs.unlink()
                        result["disposable_prefs_removed"] = True
                    except (Invalid, OSError):
                        pass
            if safe_to_clean:
                result["stage_removed"] = cleanup_stage(job)
    require(result["protected_inputs"] != "changed", "protected_input_changed_no_restore")
    require(result["protected_inputs"] == "unchanged", "protected_input_unverified_no_restore")
    require(result.get("disposable_prefs_removed"), "disposable_cleanup_unverified")
    result.update(log_summary(job, plan, a.expect_build))
    good = (result["stage_removed"] and all(result["required_hooks"].values())
            and result["stop"] not in ("cancelled", "log_size_limit")
            and (result["shutdown"] == "terminated" or result["process_exit_code"] == 0)
            and result["lua_build_stamp_seen"] and result["map_loader_line_seen"]
            and result["active_mod_set_matches"] and not result["incomplete_log_tail"]
            and result["whole_log_severity_lines"]["error"] == 0)
    if scenario:
        if scenario.poll(job, None, time.monotonic()) and result["stop"] == "exited":
            result["stop"] = "scenario_complete"
        passed = scenario.report(job, result)
        good = (good and passed and result["stop"] == "scenario_complete"
                and (not fixture or result["lua_revision"] == faf_fixture.REVISION)
                and (not plan["skirmish"] or result["replay_redirected"])
                and not result["lua_fault_count"] and result["process_exit_code"] == 0)
        result["status"] = "PASS" if good else "FAIL"
    else:
        result["status"] = "replay_log_observed" if good else "runtime_unverified_or_failed"
    return 0 if good else 1


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("command", choices=("preflight", "run"))
    parser.add_argument("--faf-root", help="trusted installed stock FAF root (bin and gamedata)")
    parser.add_argument("--retail-root", help="trusted retail Forged Alliance root")
    parser.add_argument("--skirmish", type=str.upper, metavar="SCMP_NNN",
                        help="offline single-player sandbox on a retail map, no replay input or bots")
    parser.add_argument("--replay", help="trusted local native stock .scfareplay")
    parser.add_argument("--expect-build", type=int)
    parser.add_argument("--expect-init-sha256", help="pinned SHA-256 for the reviewed stock 3841 init_faf.lua")
    parser.add_argument("--prefs-dir", help="actual Windows known-folder FA preferences directory")
    parser.add_argument("--quick", action="store_true",
                        help="shorthand for --discover --skirmish SCMP_036 --capture (no replay search)")
    parser.add_argument("--discover", action="store_true",
                        help="resolve installed paths; search replays only without --skirmish or --replay")
    parser.add_argument("--predeployed", action="store_true", help="start a local skirmish with a stock base")
    parser.add_argument("--fixture", metavar="NAME_OR_JSON",
                        help="private SCMP_036 world recipe; requires --scenario, excludes --predeployed")
    parser.add_argument("--replay-metadata", help="check a companion .fafreplay header during discovery")
    parser.add_argument("--scenario", action="append", metavar="FILE",
                        help="trusted Lua scenario, repeat to run in order in the same game")
    parser.add_argument("--capture", action="store_true", help="require fresh window PNGs for declared frames")
    parser.add_argument("--require-hook", action="append", default=[], help="additional /mods/.../hook/... path")
    parser.add_argument("--output-root", required=True, help="private existing local directory, outside all inputs")
    parser.add_argument("--protect", action="append", default=[], metavar="PATH", help="extra existing path to hash (excludes descendant .git metadata)")
    parser.add_argument("--map-dir", help="trusted unpacked fixture map directory; omit for a retail map")
    parser.add_argument("--ui-mod", action="append", nargs=2, default=[], metavar=("UID", "DIR"),
                        help="copy one trusted UI-only mod; repeat for its UI dependencies")
    parser.add_argument("--seconds", type=int, default=45, help="bounded run observation window (5–300 seconds)")
    parser.add_argument("--window", nargs=2, type=int, default=(1280, 800), metavar=("WIDTH", "HEIGHT"))
    parser.add_argument("--ui-scale", type=float, default=1.0)
    parser.add_argument("--qualified-test-session", action="store_true",
                        help="affirm exclusive, authorized test desktop and audited stock known-folder effects")
    parser.add_argument("--backup-prefs", action="store_true",
                        help="also save a copy of the real Game.prefs to a verified-private job folder")
    parser.add_argument("--allow-shared-cache", action="store_true",
                        help="allow audited stock init to clear ordinary entries in the shared shader cache")
    a = parser.parse_args()
    result = {"schema": 1, "command": a.command, "sandbox": False}
    try:
        if a.quick:
            require(a.skirmish is None, "quick_already_selects_SCMP_036")
            a.discover, a.skirmish, a.capture = True, "SCMP_036", True
        check_mode(a)
        result["mode"] = "skirmish" if a.skirmish else "replay"
        result["replay_search"] = a.discover and not a.skirmish and a.replay is None
        host = Windows()
        host.ensure_idle()
        require(a.fixture is None or a.skirmish, "fixture_requires_skirmish")
        require(a.scenario or a.skirmish or not a.capture, "capture_requires_scenario")
        if a.discover:
            result["discovery"] = faf_discover.resolve(a, host, sys.modules[__name__])
        else:
            require(not a.replay_metadata, "metadata_requires_discovery")
            require(all((a.faf_root, a.retail_root, a.replay or a.skirmish, a.expect_build, a.expect_init_sha256,
                         a.prefs_dir)), "supply_paths_or_use_discover")
        plan = preflight(a, host)
        result.update(build=a.expect_build, map=list(plan["map_names"]))
        if plan["fixture"]:
            result.update(fixture_base=a.skirmish, fixture_sha256=plan["fixture"].sha256,
                          fixture_events=len(plan["fixture"].events))
        if a.predeployed:
            result["predeployed"] = True
        if a.command == "preflight":
            result.update(expected_uids=plan["uids"], required_hooks=plan["hooks"])
            if plan["scenario"]:
                result.update(expected_checks=plan["scenario"].checks, expected_frames=plan["scenario"].frames)
            baseline = snapshot(plan["guards"])
            require(all(baseline[p] is not None for p in plan["guards"][1:]), "protected_input_missing")
            result.update(status="candidate", stock_cache_check=plan["cache_status"],
                          stage_bytes=sum(plan["sizes"].values()), protected_roots=len(plan["guards"]))
            code = 0
        else:
            with host.lock():
                host.ensure_idle()
                code = run(a, host, plan, result)
    except Invalid as e:
        result.update(status="blocked", reason=str(e))
        hints = {
            "stock_shader_cache_not_empty": "Use --allow-shared-cache only if normal stock shader cache changes are approved.",
            "output_or_guard_overlaps_inputs": "Choose a separate private output folder outside all inputs and protected paths.",
            "fixed_absolute_path_required": "Use absolute local paths for directories, including --ui-mod and --output-root.",
            "required_path_missing": "Check the input paths and create the private --output-root directory first.",
            "ui_mod_manifest_mismatch": "Match --ui-mod to the literal uid and ui_only = true in mod_info.lua.",
            "qualified_test_session_confirmation_required": "Review first-check.md before confirming an exclusive test session.",
        }
        if str(e) in hints:
            result["hint"] = hints[str(e)]
        code = 2
    except (OSError, ValueError, RuntimeError, zipfile.BadZipFile) as exc:
        result.update(status="blocked", reason="filesystem_launch_or_format_error", detail=type(exc).__name__)
        if isinstance(exc, OSError):
            result.update(errno=exc.errno, path=exc.filename)
        code = 2
    except KeyboardInterrupt:
        result.update(status="blocked", reason="cancelled")
        code = 2
    if "private_artifact_dir" in result:
        try:
            write_new(Path(result["private_artifact_dir"]) / "result.json",
                      json.dumps(result, sort_keys=True, indent=2).encode("ascii"))
        except OSError:
            result.update(status="blocked", reason="report_write_failed")
            code = 2
    print(json.dumps(result, sort_keys=True, separators=(",", ":")))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
