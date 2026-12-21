"""Read-only replay preflight and scoped game-log evidence. See smoke-evidence.md."""
import argparse
import io
import json
import ntpath
import os
import re
import stat
from pathlib import Path, PureWindowsPath

HEADER_LIMIT = 64 * 1024
LOG_LIMIT = 16 * 1024 * 1024
NAME = r"[A-Za-z0-9][A-Za-z0-9_.-]{0,63}"
VERSION = rb"Supreme Commander v1(?:\.[0-9]{1,6}){1,3}\.([1-9][0-9]{0,8})"
MAP = rb"Replay v[0-9]+(?:\.[0-9]+){1,3}\r\n/maps/([^/]+)/([^/]+\.scmap)"
MARKER = re.compile(rb"[ \t]*(?i:info):[ \t]+FAF-SMOKE/1 (\S+) (\S+) (.*)")


class Invalid(ValueError):
    """Fixed reason code, never a path or input text."""


def reserved(s):
    if hasattr(ntpath, "isreserved"):
        return ntpath.isreserved(s)
    return PureWindowsPath(s).is_reserved()


def local_path(value):
    w = PureWindowsPath(value)
    if w.drive.startswith("\\\\") or any(":" in s or reserved(s)
                                      for s in w.parts if s != w.anchor):
        raise Invalid("local_path_required")
    return Path(value)


def ordinary(path, kind):
    s = path.lstat()
    return (kind(s.st_mode) and not stat.S_ISLNK(s.st_mode)
            and not getattr(s, "st_file_attributes", 0) & stat.FILE_ATTRIBUTE_REPARSE_POINT)


def input_file(path):
    if not ordinary(path, stat.S_ISREG):
        raise Invalid("regular_file_required")
    # Refuse a swapped link/FIFO on systems with these open flags.
    fd = os.open(path, os.O_RDONLY | getattr(os, "O_NOFOLLOW", 0)
                 | getattr(os, "O_NONBLOCK", 0) | getattr(os, "O_BINARY", 0))
    stream = os.fdopen(fd, "rb")
    if not stat.S_ISREG(os.fstat(fd).st_mode):
        stream.close()
        raise Invalid("regular_file_required")
    return stream


def loose_map(root, names):
    # Only stat the two safe segments from the header; never enumerate a vault.
    try:
        if not ordinary(root, stat.S_ISDIR):
            return "root_not_plain_directory"
        folder = root / names[0]
        if not ordinary(folder, stat.S_ISDIR):
            return "not_plain_directory"
        return "regular_file_found" if ordinary(folder / names[1], stat.S_ISREG) else "not_plain_file"
    except FileNotFoundError:
        return "not_found_in_supplied_root"


def safe_segment(s):
    return (re.fullmatch(r"[A-Za-z0-9_][A-Za-z0-9_.() -]{0,127}", s)
            and not s.endswith((".", " ")) and not reserved(s))


def wrapped(stream):
    line = stream.readline(HEADER_LIMIT + 1)
    if len(line) > HEADER_LIMIT or not line.endswith(b"\n"):
        raise Invalid("invalid_container_header")
    try:
        h = json.loads(line.decode("utf-8"))
    except (ValueError, RecursionError):
        raise Invalid("invalid_container_header") from None
    if not isinstance(h, dict) or not any(k in h for k in ("version", "featured_mod", "compression")):
        raise Invalid("unrecognized_container_header")
    if os.fstat(stream.fileno()).st_size <= len(line):
        raise Invalid("no_container_payload")
    method = h.get("compression")
    version = h.get("version")
    complete = h.get("complete")
    return 1, dict(status="declared_incomplete" if complete is False else "needs_native",
                   build=None, map_check="not_checked",
                   declared_container_version=version if type(version) is int and 0 <= version <= 99 else None,
                   declared_complete=complete if type(complete) is bool else None,
                   declared_compression=("zstd" if method == "zstd" else
                                         "unspecified" if method is None else "other"))


def replay(args):
    p = local_path(args.file)
    root = local_path(args.maps_root) if args.maps_root else None
    with input_file(p) as stream:
        if p.suffix.lower() == ".fafreplay":
            return wrapped(stream)
        if p.suffix.lower() != ".scfareplay":
            raise Invalid("unsupported_extension")
        parts = stream.read(HEADER_LIMIT).split(b"\0", 3)
        if len(parts) != 4 or parts[1] not in (b"", b"\r\n", b"\n"):
            raise Invalid("unsupported_native_header")
        if os.fstat(stream.fileno()).st_size <= sum(len(x) + 1 for x in parts[:3]):
            raise Invalid("no_native_payload")
    v = re.fullmatch(VERSION, parts[0])
    m = re.fullmatch(MAP, parts[2].replace(b"\\", b"/"), re.I | re.ASCII)
    if not v or not m:
        raise Invalid("unsupported_native_header")
    try:
        names = [s.decode("ascii") for s in m.groups()]
    except UnicodeDecodeError:
        raise Invalid("unsupported_map_path") from None
    if not all(safe_segment(s) for s in names):
        raise Invalid("unsupported_map_path")
    build = int(v[1])
    build_check = ("not_requested" if args.expect_build is None else
                   "match" if args.expect_build == build else "mismatch")
    map_check = loose_map(root, names) if root else "not_requested"
    ok = build_check != "mismatch" and map_check in ("regular_file_found", "not_requested")
    return (0 if ok else 1), dict(status="candidate" if ok else "preflight_not_met",
                                  build=build, build_check=build_check, map_check=map_check)


def check_log(args):
    p = local_path(args.file)
    if p.suffix.lower() != ".log":
        raise Invalid("expected_log_extension")
    if (not re.fullmatch(r"[0-9a-f]{32}", args.run) or not re.fullmatch(NAME, args.uid)
        or not 1 <= len(args.expect) <= 16 or len(args.expect) != len(set(args.expect))
        or not all(re.fullmatch(NAME, n) for n in args.expect)):
        raise Invalid("invalid_run_uid_or_expectation")
    with input_file(p) as stream:
        before = os.fstat(stream.fileno())
        if before.st_size > LOG_LIMIT:
            raise Invalid("log_too_large")
        data = stream.read(before.st_size + 1)
        after = os.fstat(stream.fileno())
        if len(data) != before.st_size or after.st_mtime_ns != before.st_mtime_ns:
            raise Invalid("log_changed")
    run, uid = args.run.encode(), args.uid.encode()
    checks = {n: "not_seen" for n in args.expect}
    probe = hook = end = invalid = False
    severity = {"warning": 0, "error": 0}
    severity_prefix = re.compile(rb"[ \t]*(warning|error):", re.I | re.ASCII)
    for line in io.BytesIO(data):
        level = severity_prefix.match(line)
        if level:
            severity[level[1].decode("ascii").lower()] += 1
        if b"FAF-SMOKE/1" not in line:
            continue
        m = MARKER.fullmatch(line.removesuffix(b"\n").removesuffix(b"\r"))
        if not m or (m[1], m[2]) != (run, uid):
            continue
        if m.end(3) - m.start(3) > 80:
            invalid = True
            continue
        fields = m[3].split(b" ")
        if end or not line.endswith(b"\n"):
            invalid = True
        elif fields == [b"probe"] and not probe:
            probe = True
        elif fields == [b"hook"] and not hook:
            hook = True
        elif fields == [b"end"] and hook:
            end = True
        elif len(fields) == 2 and fields[0] in (b"pass", b"fail") and hook:
            name = fields[1].decode("ascii", "replace")
            if checks.get(name) != "not_seen":
                invalid = True
            else:
                checks[name] = "passed" if fields[0] == b"pass" else "failed"
        else:
            invalid = True
    state = ("invalid_sequence" if invalid else "assertion_failed" if "failed" in checks.values()
             else "assertions_passed" if end and all(v == "passed" for v in checks.values())
             else "incomplete")
    if state == "assertions_passed" and severity["error"]:
        state = "logged_errors"
    return (0 if state == "assertions_passed" else 1), dict(
        status=state, probe_seen=probe, target_hook_seen=hook, end_seen=end, assertions=checks,
        whole_log_severity_lines=severity, native_input="not_checked", visual="not_checked")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    sub = parser.add_subparsers(dest="command", required=True)
    rep = sub.add_parser("replay", help="inspect one native header or identify a wrapped replay")
    rep.add_argument("file")
    rep.add_argument("--expect-build", type=int, help="numeric build from the intended FAF install")
    rep.add_argument("--maps-root", help="one explicit unpacked maps directory (not the game root)")
    log = sub.add_parser("log", help="verify one instrumented run in a closed game log")
    log.add_argument("file")
    log.add_argument("--run", required=True, help="fresh 32-character lowercase hex nonce")
    log.add_argument("--uid", required=True, help="instrumented target mod UID")
    log.add_argument("--expect", action="append", required=True, help="required named assertion; repeat per check")
    a = parser.parse_args()
    try:
        if a.command == "replay" and a.expect_build is not None and not 1 <= a.expect_build <= 999999999:
            raise Invalid("invalid_expected_build")
        code, result = replay(a) if a.command == "replay" else check_log(a)
    except Invalid as e:
        code, result = 2, {"status": "invalid", "reason": str(e)}
    except (OSError, ValueError):
        code, result = 2, {"status": "invalid", "reason": "input_unavailable"}
    print(json.dumps({"schema": 1, "command": a.command, **result}, separators=(",", ":"), sort_keys=True))
    return code


if __name__ == "__main__":
    raise SystemExit(main())
