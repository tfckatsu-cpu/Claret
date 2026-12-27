"""Optional, local-only inputs for cinematic playback on Windows."""
from contextlib import contextmanager
import ctypes
import hashlib
from pathlib import Path
import re
import shutil
import stat

import faf_run as fa

# Draiget 2026.11.016, 51b37d2-dirty. Pin the entire runnable package, including
# shaders and Lua, but never stage the installer, debug symbols, log or replays.
PACKAGE = 'a3eb518502461eabfe98f5863104b6ae55c39bece055fbb1f6e9a9a51ddb9258'
EXE = Path('bin_x64/main_x64.exe')
CLARET = ('ReUI', 'ClaretCore', 'ClaretCinema')


def claret_mods(root, host):
    root = fa.checked_path(Path(root).absolute(), host, stat.S_ISDIR)
    mods = []
    for folder, prefix in zip(CLARET, ('reui-', 'claret-core-', 'claret-cinema-')):
        mod = fa.checked_path(root / folder, host, stat.S_ISDIR)
        data = fa.bounded_bytes(mod / 'mod_info.lua', fa.HEADER_LIMIT)
        match = re.search(rb'''(?m)^\s*uid\s*=\s*['"]([a-z0-9.-]+)['"]''', data)
        fa.require(match and match[1].startswith(prefix.encode()), 'unexpected_claret_manifest')
        uid = match[1].decode()
        fa.mod_manifest(mod, uid)
        if folder == 'ClaretCinema':
            dependencies = re.findall(rb'''(?m)^\s*requires\s*=\s*\{\s*['"]([a-z0-9.-]+)['"]\s*\}''', data)
            fa.require(dependencies == [mods[-1][0].encode()], 'cinema_core_mismatch')
        mods.append((uid, str(mod)))
    return mods


def package(root):
    files = [Path(name) for name in ('main_x64.exe', 'dxcompiler.dll', 'dxil.dll', 'faf-re-lua.nx2')]
    files.extend(p.relative_to(root) for p, s in fa.tree(root / 'fafengine') if stat.S_ISREG(s.st_mode))
    digest = hashlib.sha256()
    sizes = {}
    for rel in sorted(files, key=Path.as_posix):
        size = fa.plain(root / rel, stat.S_ISREG).st_size
        fa.require(size <= 64 * fa.MIB and rel.as_posix().isascii(), 'unsupported_draiget_package')
        sizes[rel] = size
        digest.update(rel.as_posix().encode() + b'\0' + bytes.fromhex(fa.digest(root / rel, size)))
    fa.require(digest.hexdigest() == PACKAGE, 'unsupported_draiget_package')
    return sizes


def add_engine(plan, host, args):
    root = fa.checked_path(Path(args.faf_root) / 'bin_x64', host, stat.S_ISDIR)
    for rel, size in package(root).items():
        dest = Path('bin_x64') / rel
        fa.require(len(str(plan['out'] / ('faf-cine-' + '0' * 24) / dest)) < 240, 'stage_path_too_long')
        plan['files'].append((root / rel, dest))
        plan['sizes'][dest] = size
        plan['file_keys'][dest] = fa.stable_key(fa.plain(root / rel, stat.S_ISREG))
    fa.require(len(plan['sizes']) <= fa.MAX_ENTRIES and sum(plan['sizes'].values()) <= fa.MAX_BYTES,
               'stage_collision_or_byte_limit')


def cleanup(job):
    root = job / 'bin_x64'
    if root.exists():
        for _ in fa.tree(root):
            pass
        shutil.rmtree(root)


@contextmanager
def protect_preferences(host, path):
    # Hold a read-only sharing handle for the alternate engine's lifetime.
    # It may read the ordinary profile for icons but cannot overwrite it.
    fa.plain(path, stat.S_ISREG)
    w = fa.W
    open_file = fa.api(host.kernel, 'CreateFileW', w.HANDLE, w.LPCWSTR, w.DWORD, w.DWORD,
                       w.LPVOID, w.DWORD, w.DWORD, w.HANDLE)
    handle = open_file(str(path), 0x80000000, 1, None, 3, 0, None)
    fa.require(handle not in (None, ctypes.c_void_p(-1).value), 'preferences_lock_failed')
    try:
        yield
    finally:
        host.close_handle(handle)
