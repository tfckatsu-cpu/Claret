#!/usr/bin/env python3
"""Inspect named FAF Lua sources without extracting archives or running the game."""
import argparse
from bisect import insort
import hashlib
import os
import re
import stat
import sys
import zipfile
import zlib
from pathlib import Path

MIB = 1024 * 1024
MAX_FILE = 2 * MIB
MAX_SCAN = 96 * MIB
MAX_ENTRIES = 40000
MAX_ARCHIVE = 256 * MIB
MAX_ROOTS = 8
# Hide same-line quoted examples and comments when ranking; this is not a Lua parser.
NON_CODE = re.compile(r'''"(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|--.*$''')
SKIP_DIRS = {".git", ".hg", ".svn", "node_modules", "__pycache__"}
VERSION_PATH = "lua/version.lua"
# Deployment stamps in modern FAF are simple locals at the start of this file.
# Do not mistake function bodies, examples or computed expressions for build data.
STAMP = re.compile(r"""local\s+(Version|GameType|Commit)\s*=\s*(["'])([A-Za-z0-9._-]{1,80})\2\s*;?\s*(--.*)?""")
LONG_COMMENT = re.compile(r"--\[=*\[")
STAMP_ASSIGNMENT = re.compile(r"(?:local\s+)?(Version|GameType|Commit)\s*=")


def named_source(value):
    if not value.strip():
        raise argparse.ArgumentTypeError("empty source; supply an archive or tree, or '.' for this directory")
    return Path(value)


def lua_path(s):
    """Use virtual path spelling, never a path for filesystem extraction."""
    s = s.replace("\\", "/")
    if (len(s) > 320 or not s.lower().endswith(".lua") or ":" in s or
            any(not c.isprintable() for c in s) or
            any(p in {"", ".", ".."} for p in s.split("/"))):
        return None
    return s


def visible(s, width=220):
    # Source text is data, not terminal escape/control instructions.
    return "".join(c if c.isprintable() else " " for c in s[:width])


def excerpt(line, hit, size, width=220):
    """Show the matching literal, not an unrelated prefix of a long line."""
    first = len(line) - len(line.lstrip())
    end = len(line.rstrip())
    if end - first <= width:
        return visible(line[first:end], width)
    room = width - 6  # Allow a three-dot marker at either clipped end.
    start = max(first, min(hit - (room - size) // 2, end - room))
    stop = start + room
    return ("..." if start > first else "") + visible(line[start:stop], room) + ("..." if stop < end else "")


def sources(root, only, budget):
    """Yield path, bytes. No extraction, network requests or Lua execution."""
    def take(size, opener):
        if size > MAX_FILE or size > budget["left"]:
            raise ValueError("read limit exceeded; narrow the source root or use --path")
        with opener() as stream:
            data = stream.read(size + 1)
        if len(data) != size:
            raise ValueError("source changed or reported size was incorrect")
        budget["left"] -= size
        return data

    def entry():
        budget["entries"] += 1
        if budget["entries"] > MAX_ENTRIES:
            raise ValueError("too many entries; use a narrower source root")

    target = only.casefold() if only else None

    def wanted(s):
        return s and (not target or s.casefold() == target)

    def reraise(error):
        raise error

    if root.is_symlink():
        raise ValueError("choose a real source, not a symlink")
    if root.is_dir():
        for here, dirs, files in os.walk(root, followlinks=False, onerror=reraise):
            here = Path(here)
            allowed = []
            for name in sorted(dirs):
                entry()
                candidate = here / name
                if target and not target.startswith(candidate.relative_to(root).as_posix().casefold() + "/"):
                    continue  # An exact file never requires searching a sibling subtree.
                if name not in SKIP_DIRS and not candidate.is_symlink():
                    if not candidate.resolve().is_relative_to(root.resolve()):
                        raise ValueError("directory resolves outside the chosen root")
                    allowed.append(name)
            dirs[:] = allowed
            for name in sorted(files):
                entry()
                path = here / name
                virtual = lua_path(path.relative_to(root).as_posix())
                if not wanted(virtual):
                    continue
                props = path.lstat()
                if not stat.S_ISREG(props.st_mode):
                    continue
                yield virtual, take(props.st_size, lambda: path.open("rb"))
    elif root.is_file():
        if root.stat().st_size > MAX_ARCHIVE:
            raise ValueError("archive exceeds 256 MiB; choose a narrower source")
        with zipfile.ZipFile(root) as archive:
            for info in archive.infolist():
                entry()
                virtual = lua_path(info.filename)
                mode = info.external_attr >> 16
                if not wanted(virtual) or info.is_dir() or stat.S_ISLNK(mode):
                    continue
                yield virtual, take(info.file_size, lambda: archive.open(info))
    else:
        raise ValueError("source not found or not a directory/regular ZIP archive")


def describe_layer(root, path, command, label, budget):
    """Return one complete layer result, not a guess about runtime mount order."""
    hit = None
    for candidate in sources(root, path, budget):
        if hit is not None:
            raise ValueError("ambiguous duplicate virtual file: %s" % visible(path))
        hit = candidate
    if hit is None:
        print("%s %s not found" % (label, path))
        return 0
    name, data = hit
    if command == "locate":
        print("%s candidate %s bytes=%d sha256=%s" %
              (label, name, len(data), hashlib.sha256(data).hexdigest()))
        return 1

    # Read only the plain declaration header, never evaluate Lua. Unknown layouts
    # should stay unknown (including literals inside long comments/strings).
    stamps = {}
    for line_no, line in enumerate(data.decode("utf-8-sig", errors="replace").splitlines(), 1):
        line = line.strip()
        if not line or (line.startswith("--") and not LONG_COMMENT.match(line)):
            continue
        field = STAMP.fullmatch(line)
        if not field or LONG_COMMENT.match(field[4] or ""):
            assignment = STAMP_ASSIGNMENT.match(line)
            if assignment:
                stamps[assignment[1]] = None  # e.g. a later computed override; do not report the old value.
            break
        key, value = field[1], field[3]
        stamps[key] = None if key in stamps else (line_no, value)
    for key in ("Version", "GameType", "Commit"):
        stamp = stamps.get(key)
        if stamp is None:
            print("%s %s %s: no unambiguous header literal" % (label, name, key))
        else:
            print('%s %s:%d %s="%s"' % (label, name, stamp[0], key, stamp[1]))
    version = stamps.get("Version")
    return int(bool(version and version[1].isdigit()))


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__, epilog=(
        "From the public guide folder: python faf_source.py -s lua.nx2 find "
        "CreateUI. Multiple sources are labelled separately, not merged."))
    p.add_argument("-s", "--source", type=named_source, action="append", required=True,
                   help="repeat for separate archives or loose Lua trees; root just above lua/")
    sub = p.add_subparsers(dest="command", required=True)
    find = sub.add_parser("find", help="find a literal identifier, declarations first")
    find.add_argument("symbol")
    find.add_argument("--contains", action="store_true", help="discover identifiers containing this literal fragment (case-insensitive)")
    find.add_argument("--path", help="restrict to this exact virtual Lua file")
    find.add_argument("--limit", type=int, default=8, choices=range(1, 21), metavar="1..20")
    read = sub.add_parser("read", help="show a line window in each matching source")
    read.add_argument("path")
    read.add_argument("--line", type=int, default=1, help="first line, numbered from 1")
    read.add_argument("--count", type=int, choices=range(1, 41), default=12, metavar="1..40")
    sub.add_parser("info", help="show build literals from each layer's lua/version.lua (not the running build)")
    locate = sub.add_parser("locate", help="compare copies of an exact virtual Lua path; no load-order guess")
    locate.add_argument("path")
    a = p.parse_args(argv)
    if len(a.source) > MAX_ROOTS:
        p.error("at most eight source layers")
    q = a.command == "find"
    requested = VERSION_PATH if a.command == "info" else a.path
    only = lua_path(requested) if requested else None
    if requested is not None and not only:
        p.error("expected a relative virtual Lua filename, e.g. lua/ui/game/unitview.lua")
    if q:
        if not re.fullmatch(r"[A-Za-z_][A-Za-z0-9_]{0,95}", a.symbol):
            p.error("expected one literal Lua identifier, not a pattern")
        name = r"[A-Za-z0-9_]*" + a.symbol + r"[A-Za-z0-9_]*" if a.contains else a.symbol
        flags = re.ASCII | (re.IGNORECASE if a.contains else 0)
        literal = re.compile(a.symbol, flags)
        call = re.compile(r"\b(" + name + r")\s*\(", flags)
        match = re.compile(r"\b" + name + r"\b", flags)
        # A navigation aid, not a parser: verify a hit in its surrounding source.
        decl = re.compile(r"(?:\bfunction\s+(?:[\w.:]+[.:])?(" + name +
                          r")\s*\(|^\s*(?:local\s+|_G\.)?(" + name + r")\s*=\s*function\b)", flags)
    elif a.command == "read" and a.line < 1:
        p.error("--line must be positive")

    failed = False
    total = 0
    for i, root in enumerate(a.source, 1):
        label = "S%d" % i
        found = [[], [], []]
        hits = 0
        window = []  # At most --count rows from the one requested path.
        copies = {}
        # Independent budgets per layer; do not let an earlier root silently shadow later ones.
        budget = {"left": MAX_SCAN, "entries": 0}
        try:
            if a.command in {"locate", "info"}:
                total += describe_layer(root, only, a.command, label, budget)
                continue
            for path, data in sources(root, only, budget):
                key = path.casefold()
                if key in copies:
                    raise ValueError("ambiguous duplicate virtual file: %s" % visible(path))
                copies[key] = True
                lines = data.decode("utf-8-sig", errors="replace").splitlines()
                if q:
                    for n, line in enumerate(lines, 1):
                        hit = match.search(line)
                        if not hit:
                            continue
                        hits += 1
                        # Preserve character offsets so the excerpt shows the ranked code occurrence.
                        code = NON_CODE.sub(lambda m: " " * len(m[0]), line)
                        ranked = decl.search(code)
                        group = 0
                        if not ranked:
                            ranked = call.search(code)
                            group = 1 if ranked else 2
                        rows = found[group]
                        if len(rows) == a.limit and (key, n) >= rows[-1][:2]:
                            continue
                        ranked = ranked or hit
                        start, end = ranked.span(ranked.lastindex or 0)
                        focus = literal.search(line, start, end).start()
                        row = "%s %s:%d %s %s" % (label, path, n, ("def?", "call?", "ref?")[group],
                                                   excerpt(line, focus, len(a.symbol)))
                        insort(rows, (key, n, row))
                        del rows[a.limit:]  # Bounded by rank, regardless of archive traversal order.
                else:
                    for n, line in enumerate(lines[a.line-1:a.line-1+a.count], a.line):
                        window.append("%s %s:%d %s" % (label, path, n, visible(line)))
        except (OSError, ValueError, RuntimeError, EOFError, zipfile.BadZipFile, zlib.error) as err:
            print("%s incomplete: %s" % (label, visible(str(err))), file=sys.stderr)
            failed = True
            continue  # Discard this layer. Other complete layers can still report evidence.
        print("%s %s" % (label, visible(str(root), 320)))
        if q:
            defs, calls, refs = found
            # Keep one caller visible even when more definitions fill the display.
            slots = a.limit - int(a.limit > 1 and bool(calls))
            for _, _, row in (defs[:slots] + calls + defs[slots:] + refs)[:a.limit]:
                print(row)
            print("%s %d matching line(s); showing %d" % (label, hits, min(hits, a.limit)))
            total += hits
        else:
            for row in window:
                print(row)
            total += len(window)
    if failed:
        return 2
    if not total:
        notice = {"info": "No numeric Version header literal in the supplied layers.",
                  "locate": "No matching Lua file in the supplied layers."}
        print(notice.get(a.command, "No matching Lua lines in the supplied layers/window."), file=sys.stderr)
        return 1
    return 0


if __name__ == "__main__":
    # Redirected Windows output may use a legacy code page; keep readable evidence.
    for stream in (sys.stdout, sys.stderr):
        stream.reconfigure(errors="backslashreplace")
    sys.exit(main())
