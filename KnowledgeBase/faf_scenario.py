"""Disposable UI scenario and frame evidence for an owned offline session."""
import argparse
import json
import multiprocessing
from pathlib import Path
import re
import secrets
import sys
import time

import faf_frame
from faf_smoke import Invalid, NAME, check_log, input_file

UID = "faf-qa-probe"
FOLDER = "FafQaProbe"
HERE = Path(__file__).parent
PLAYER_SMOKE = b"""-- checks: player
-- frames: game
function Run(qa)
    qa.check('player', SessionIsActive() and GetFocusArmy() > 0)
    qa.capture('game')
end
"""
BUILTINS = ["profile", "scale", "window"]
MAX_CHECKS = 16 - len(BUILTINS)  # faf_smoke.check_log contract


def declared(data, key, limit):
    rows = re.findall(rb"(?m)^-- " + key + rb":[ \t]*([^\r\n]*)", data)
    names = rows[0].decode("ascii", "replace").split() if rows else []
    if (len(rows) != 1 or not 1 <= len(names) <= limit or len(set(names)) != len(names)
            or not all(re.fullmatch(NAME, name) for name in names)):
        raise Invalid("invalid_scenario_" + key.decode())
    return names


def frame_tag(nonce, index):
    # Seven RGB cells carry 15 random bits and a six-bit frame index. Cyan anchors the tag.
    digits = f"{nonce:05o}{index:02o}"
    palette = ("000000", "0000ff", "00ff00", "00ffff", "ff0000", "ff00ff", "ffff00", "ffffff")
    return ["00ffff"] + [palette[int(digit)] for digit in digits]


def stage(job, scenario, profile, scale, window):
    root = job / "vault" / "mods" / FOLDER
    hook = root / "hook/lua/ui/game"
    hook.mkdir(parents=True)
    tags = []
    for tag in scenario.tags:
        tags.append("{" + ",".join('"ff' + color + '"' for color in tag) + "}")
    scripts = [(root / ("scenario.lua" if i == 1 else f"scenario{i}.lua"), data)
               for i, data in enumerate(scenario.sources, 1)]
    names = ",".join(f'"{path.name}"' for path, _ in scripts)
    config = (f'scripts = {{{names}}}\n'
              f'run = "{scenario.run}"\nprofile = "{profile}"\nscale = {scale:g}\n'
              f'width = {window[0]}\nheight = {window[1]}\n'
              f'skirmish = {str(scenario.skirmish).lower()}\n'
              f'capture = {str(scenario.capture).lower()}\ntags = {{{",".join(tags)}}}\n')
    if scenario.fixture:
        config += (f'fixture = "{scenario.fixture.name}"\nevents = {len(scenario.fixture.events)}\n'
                   f'initial = {scenario.fixture.initial}\n')
    else:
        config += 'fixture = false\n'
    manifest = f'name = "FAF QA Probe"\nuid = "{UID}"\nversion = 1\nauthor = "QA"\nui_only = true\n'
    for path, data in [(root / "mod_info.lua", manifest.encode()), (root / "config.lua", config.encode()),
                       *scripts,
                       (root / "visual_layout.lua", (HERE / "visual_layout.lua").read_bytes()),
                       (hook / "gamemain.lua", (HERE / "faf_probe.lua").read_bytes())]:
        with path.open("xb") as out:
            out.write(data)


def marked(pixels, width, tag):
    for index, color in enumerate(tag):
        row, column = divmod(index, 4)
        offset = 4 * (width * (row * 4 + 2) + column * 4 + 2)
        rgb = pixels[offset:offset + 3][::-1]
        expected = bytes.fromhex(color)
        if len(rgb) != 3 or any(abs(a - b) > 48 for a, b in zip(rgb, expected)):
            return False
    return True


def capture_frame(pipe, pid, size, tag, destination, bounds):
    # PrintWindow is synchronous and may block. Do not let it own the game deadline.
    try:
        width, height = size
        deadline = time.monotonic() + 1
        while True:
            try:
                pixels = faf_frame.grab(pid, width, height)
            except Invalid as exc:
                if str(exc) != "frame_window_not_unique" or time.monotonic() >= deadline:
                    raise
                time.sleep(0.06)
                continue
            if not faf_frame.nonblank(pixels):
                reason = "blank_frame"
            elif not marked(pixels, width, tag):
                reason = "stale_or_wrong_frame"
            else:
                full = faf_frame.save_png(destination, pixels, width, height)
                crop = None
                if bounds != [0, 0, width, height]:
                    # The parent can retain this exact completed full frame if
                    # the crop fails or times out. Never discover it by filename.
                    pipe.send(("full_saved", full))
                    crop = faf_frame.save_png(destination.with_suffix(".crop.png"), pixels, width, height, bounds)
                pipe.send(("saved", full, crop))
                return
            if time.monotonic() >= deadline:
                raise Invalid(reason)
            time.sleep(0.04)
    except Invalid as exc:
        pipe.send(str(exc))
    finally:
        pipe.close()


def bounded_capture(pid, size, tag, destination, bounds, deadline):
    reader, writer = multiprocessing.Pipe(duplex=False)
    worker = multiprocessing.Process(target=capture_frame, args=(writer, pid, size, tag, destination, bounds))
    with reader, writer:
        worker.start()
        try:
            worker.join(max(0, min(3, deadline - time.monotonic())))
            timed_out = worker.is_alive()
            if timed_out:
                worker.terminate()
                worker.join(1)
            # Tiny bounded receipts only; the worker never sends pixel bytes.
            full, status = None, "capture_worker_failed"
            while True:
                try:
                    if not reader.poll():
                        break
                    message = reader.recv()
                except (EOFError, BrokenPipeError):
                    # Windows PeekNamedPipe can report a closed peer directly
                    # from poll(), after a queued receipt has been received.
                    # Retain only complete messages; exit status is checked below.
                    break
                if isinstance(message, tuple) and message[0] == "full_saved":
                    full = message[1]
                else:
                    status = message
                    if isinstance(message, tuple) and message[0] == "saved":
                        full = message[1]  # full-only captures have no intermediate receipt
            if timed_out:
                status = "capture_timeout"
            elif worker.exitcode != 0:
                status = "capture_worker_failed"
            return (status, full, None) if full and isinstance(status, str) else status
        finally:
            if worker.is_alive():
                worker.terminate()
                worker.join(1)
            worker.close()


class Scenario:
    def __init__(self, data, capture, skirmish=False, locale=None):
        self.skirmish = skirmish
        self.locale = locale
        self.observed_locale = None
        self.artifacts = None
        self.fixture = None
        self.fixture_ids = {}
        self.enemy_army = 0
        self.fixture_completed = 0
        self.fixture_timeout = None
        self.mode = None
        self.focus = None
        self.sources = [data] if isinstance(data, bytes) else data
        if not 1 <= len(self.sources) <= MAX_CHECKS:
            raise Invalid("invalid_scenario_count")
        self.capture = capture
        self.completed = 0
        self.steps = [dict(checks=declared(source, b"checks", MAX_CHECKS),
                           frames=declared(source, b"frames", 32) if capture else [])
                      for source in self.sources]
        self.checks = BUILTINS + [name for step in self.steps for name in step["checks"]]
        self.frames = [name for step in self.steps for name in step["frames"]]
        if len(self.checks) > 16 or len(self.frames) > 32:
            raise Invalid("scenario_sequence_too_large")
        if len(set(self.checks)) != len(self.checks):
            raise Invalid("reserved_check")
        if len(set(self.frames)) != len(self.frames):
            raise Invalid("duplicate_frame")
        self.links = {}
        for source, step in zip(self.sources, self.steps):
            for row in re.findall(rb"(?m)^-- evidence:[ \t]*([^\r\n]*)", source):
                names = row.decode("ascii", "replace").split()
                if (len(names) < 2 or names[0] in self.links or names[0] not in declared(source, b"frames", 32)
                        or len(set(names[1:])) != len(names[1:]) or not set(names[1:]) <= set(step["checks"])):
                    raise Invalid("invalid_frame_evidence")
                self.links[names[0]] = names[1:]
        self.run = secrets.token_hex(16)
        nonce = secrets.randbits(15)
        self.tags = [frame_tag(nonce, i + 1) for i in range(len(self.frames))]
        self.prefix = "FAF-QA/1 " + self.run + " "
        self.smoke = f"FAF-SMOKE/1 {self.run} {UID} "
        self.end = self.smoke + "end"
        self.offset = 0
        self.size = None
        self.geometry = {}
        self.images = []
        self.done = False
        self.invalid = False
        self.first_invalid = None
        self.seen_checks = {}
        self.seen_hook = False

    def reject(self, reason):
        self.invalid = True
        if self.first_invalid is None:
            self.first_invalid = dict(reason=reason, step=self.completed + 1, log_byte_end=self.offset)

    def poll(self, job, pid, deadline, limit=None):
        # Never dispatch a live event ahead of the active-mod check.
        with input_file(job / "game.log") as log:
            log.seek(self.offset)
            while limit is None or self.offset < limit:
                line = log.readline(-1 if limit is None else limit - self.offset)
                if not line.endswith(b"\n"):
                    break
                self.offset += len(line)
                m = re.fullmatch(rb"[ \t]*info:[ \t]+(FAF-(?:QA|SMOKE)/1 [^\r\n]+)\r?\n", line)
                if not m:
                    continue
                message = m[1].decode("ascii", "replace")
                if message == self.end:
                    self.done = True
                elif message.startswith(self.smoke):
                    fields = message[len(self.smoke):].split()
                    if fields == ["hook"]:
                        self.seen_hook = True
                    elif len(fields) == 2 and fields[0] in ("pass", "fail") and fields[1] not in BUILTINS:
                        if self.fixture and self.fixture_completed < self.fixture.initial:
                            self.reject("check_before_fixture")
                        elif self.completed >= len(self.steps) or fields[1] not in self.steps[self.completed]["checks"]:
                            self.reject("check_outside_step")
                        elif self.seen_hook and not self.done:
                            name = fields[1]
                            self.seen_checks[name] = ("invalid_sequence" if name in self.seen_checks else
                                                      "passed" if fields[0] == "pass" else "failed")
                elif message.startswith(self.prefix):
                    fields = message[len(self.prefix):].split()
                    try:
                        self.event(fields, job, pid, deadline)
                    except Invalid as exc:
                        self.reject(str(exc))  # fixed parser reason; never echo event arguments
                    except (ValueError, IndexError, OverflowError):
                        kind = fields[0] if fields else ""
                        known = ("ready", "locale", "fixture", "fixture_timeout", "step", "rect", "capture")
                        self.reject("invalid_" + kind + "_event" if kind in known else "unknown_probe_event")
        return self.done

    def event(self, fields, job, pid, deadline):
        kind, *args = fields
        if self.done:
            raise ValueError()
        if kind == "ready" and self.size is None:
            width, height, scale, mode, focus = args
            size = [int(width), int(height)]
            if not (1 <= size[0] <= 3840 and 1 <= size[1] <= 2160 and 0 < float(scale) <= 4):
                raise ValueError()
            self.focus = int(focus)
            self.mode = mode
            self.size = size
            self.scale = float(scale)
            if mode != ("skirmish" if self.skirmish else "replay") or (self.skirmish and self.focus <= 0):
                raise ValueError()
        elif kind == "locale" and self.size and self.observed_locale is None:
            language, = args
            if not re.fullmatch("[A-Z]{2}", language):
                raise ValueError()
            self.observed_locale = language
        elif kind == "fixture" and self.size and self.fixture:
            name, count, enemy, *pairs = args
            if not re.fullmatch(r"[1-9][0-9]?", count) or not re.fullmatch(r"0|[1-9][0-9]?", enemy) or len(pairs) > 32:
                raise ValueError()
            count, enemy = int(count), int(enemy)
            ids = {}
            for entry in pairs:
                key, value = entry.split(":")
                if key in ids or not re.fullmatch(r"[1-9][0-9]{0,9}", value):
                    raise ValueError()
                entity = int(value)
                if entity > 0xffffffff or entity in ids.values():
                    raise ValueError()
                ids[key] = entity
            if (self.focus != 1 or name != self.fixture.name or not self.fixture_completed < count <= len(self.fixture.events)
                    or count < self.fixture.initial or set(ids) != self.fixture.names_at(count)
                    or (enemy != 0) != self.fixture.enemy_at(count) or (enemy and not 2 <= enemy <= 18)
                    or (self.enemy_army and self.enemy_army != enemy)
                    or not self.fixture_ids.items() <= ids.items()):
                raise ValueError()
            self.fixture_ids = ids
            self.enemy_army = enemy
            self.fixture_completed = count
        elif kind == "fixture_timeout" and self.fixture:
            index, = args
            self.fixture_timeout = int(index)
            self.reject("fixture_timeout")
        elif self.fixture and self.fixture_completed < self.fixture.initial:
            raise ValueError()
        elif kind == "step" and self.size and len(self.steps) > 1:
            if self.completed >= len(self.steps) or args != [str(self.completed + 1)]:
                raise ValueError()
            self.completed += 1
        elif kind == "rect" and self.size:
            if len(args) != 7:
                raise Invalid("rect_field_count")
            name, left, top, right, bottom, alpha, hidden = args
            if not re.fullmatch(NAME, name):
                raise Invalid("invalid_rect_name")
            if name in self.geometry:
                raise Invalid("duplicate_rect_name")
            if len(self.geometry) >= 128:
                raise Invalid("rect_limit")
            if hidden not in ("0", "1") or not 0 <= float(alpha) <= 1:
                raise Invalid("invalid_rect_visibility")
            self.geometry[name] = dict(bounds=list(map(int, (left, top, right, bottom))),
                                       alpha=float(alpha), hidden=hidden == "1")
        elif kind == "capture" and self.size:
            name, index, left, top, right, bottom, timestamp = args
            if name not in self.steps[self.completed]["frames"]:
                raise ValueError()
            i = len(self.images)
            if self.frames[i] != name or int(index) != i + 1 or not 0 <= float(timestamp) < 1e12:
                raise ValueError()
            bounds = list(map(int, (left, top, right, bottom)))
            path = (self.artifacts or job) / f"{i + 1:02d}-{name}.png"
            checks = {name: self.seen_checks.get(name, "not_seen") for name in self.links.get(name, [])}
            if "not_seen" in checks.values():
                self.reject("linked_check_not_seen_at_capture")
            receipt = (bounded_capture(pid, self.size, self.tags[i], path, bounds, deadline)
                       if pid else "process_already_exited")
            status, full_sha, crop_sha = receipt if isinstance(receipt, tuple) else (receipt, None, None)
            diagnostic = bool(full_sha and status != "saved")
            image = dict(name=name, status=status, bounds=bounds, game_seconds=float(timestamp),
                         step=self.completed + 1, checks=checks)
            if diagnostic or status == "saved":
                image["file"] = path.name
                if full_sha:
                    image["capture_file_sha256"] = full_sha
                if crop_sha:
                    image["capture_crop_sha256"] = crop_sha
                if diagnostic:
                    image["diagnostic_only"] = True
                elif bounds != [0, 0, *self.size]:
                    image["crop"] = path.with_suffix(".crop.png").name
                if self.artifacts:
                    try:
                        event = "diagnostic_frame_saved" if diagnostic else "frame_saved"
                        print(json.dumps(dict(event=event, run_id=self.run, name=name, path=str(path),
                                              step=image["step"], checks=list(checks), checks_at_capture=checks)),
                              file=sys.stderr, flush=True)
                    except OSError:
                        pass  # Reporting is optional. Still finish the run and its cleanup.
            self.images.append(image)
        else:
            raise ValueError()

    def report(self, job, result):
        code, smoke = check_log(argparse.Namespace(file=str(job / "game.log"), run=self.run,
                                                  uid=UID, expect=self.checks))
        images_ok = len(self.images) == len(self.frames) and all(f["status"] == "saved" for f in self.images)
        result.update(requested_locale=self.locale, observed_locale=self.observed_locale,
                      locale_matches=None if not self.locale else self.locale == self.observed_locale)
        result.update(assertions=smoke["assertions"], scenario_status=smoke["status"],
                      probe_create_ui=smoke["target_hook_seen"], ui_ready=bool(self.size),
                      observed_mode=self.mode, focus_army=self.focus, client=self.size,
                      applied_scale=getattr(self, "scale", None), geometry=self.geometry,
                      frames=self.images, invalid_events=self.invalid, first_invalid_event=self.first_invalid, run_id=self.run)
        if self.capture:
            result["visual"] = "frames_saved_unreviewed" if images_ok else "capture_failed"
        if self.fixture:
            result.update(fixture_ready=self.fixture_completed >= self.fixture.initial, fixture_ids=self.fixture_ids,
                          fixture_enemy_army=self.enemy_army or None,
                          fixture_completed=self.fixture_completed, fixture_timeout=self.fixture_timeout)
        if len(self.steps) > 1:
            result["steps"] = [dict(step, returned=i <= self.completed) for i, step in enumerate(self.steps, 1)]
            if self.completed != len(self.steps):
                return False
        return (not code and smoke["probe_seen"] and self.done and bool(self.size)
                and (not self.fixture or self.fixture_completed == len(self.fixture.events))
                and result["locale_matches"] is not False and not self.invalid and images_ok)
