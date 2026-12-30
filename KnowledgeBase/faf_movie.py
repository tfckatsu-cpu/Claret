"""Bounded client-only captures for cinematic review. No desktop or audio capture."""
import io
import multiprocessing as mp
import re
import struct
import time

import faf_frame
from faf_smoke import Invalid

FPS = 24


def check_encoder():
    try:
        from PIL import features
        if features.check('jpg'):
            return
    except ImportError:
        pass
    raise Invalid('record_requires_pillow_jpeg')


def chunk(tag, data):
    return tag + struct.pack('<I', len(data)) + data + b'\0' * (len(data) % 2)


def header(w, h, count, peak, payload):
    avih = struct.pack('<14I', round(1000000 / FPS), FPS * peak, 0, 16, count, 0, 1, peak,
                       w, h, 0, 0, 0, 0)
    stream = struct.pack('<4s4sIHH8I4h', b'vids', b'MJPG', 0, 0, 0, 0, 1, FPS, 0, count, peak,
                         0xffffffff, 0, 0, 0, w, h)
    bitmap = struct.pack('<IiiHH4sIiiii', 40, w, h, 1, 24, b'MJPG', w * h * 3, 0, 0, 0, 0)
    track = chunk(b'LIST', b'strl' + chunk(b'strh', stream) + chunk(b'strf', bitmap))
    meta = chunk(b'LIST', b'hdrl' + chunk(b'avih', avih) + track)
    size = 4 + len(meta) + 12 + payload + 8 + count * 16
    return b'RIFF' + struct.pack('<I', size) + b'AVI ' + meta + b'LIST' + struct.pack('<I', payload + 4) + b'movi'


class Movie:
    def __init__(self, file, w, h):
        self.file, self.w, self.h = file, w, h
        self.index = []
        self.peak = self.payload = 0
        file.write(header(w, h, 0, 0, 0))

    def append(self, jpeg):
        data = chunk(b'00dc', jpeg)
        if self.payload + len(data) > 1536 * 1024 * 1024:
            raise Invalid('movie_size_limit')
        self.index.append(struct.pack('<4sIII', b'00dc', 16, self.payload + 4, len(jpeg)))
        self.file.write(data)
        self.peak = max(self.peak, len(jpeg))
        self.payload += len(data)

    def finish(self):
        self.file.write(chunk(b'idx1', b''.join(self.index)))
        self.file.seek(0)
        self.file.write(header(self.w, self.h, len(self.index), self.peak, self.payload))


def sample(job, pid, w, h, seconds, record, capture, stop):
    from contextlib import nullcontext
    if record:
        from PIL import Image
    path = job / 'review.avi.part'
    shots = [seconds * fraction for fraction in (.01, .19, .38, .57, .76, .94)] if capture else []
    frames, samples, previous, changed = [], 0, None, False
    start = time.monotonic()
    with (path.open('xb') if record else nullcontext()) as file:
        movie = Movie(file, w, h) if record else None
        while not stop.is_set() and (movie or shots):
            t = time.monotonic() - start
            due = len(movie.index) / FPS if movie else shots[0]
            if t < due:
                stop.wait(min(.03, due - t))
                continue
            try:
                pixels = faf_frame.grab(pid, w, h)
            except Invalid:
                if stop.wait(.15):
                    break
                raise
            if not faf_frame.nonblank(pixels):
                if not samples and not frames:
                    start = time.monotonic()
                stop.wait(.02)
                continue
            t = time.monotonic() - start
            if movie:
                image = Image.frombytes('RGB', (w, h), pixels, 'raw', 'BGRX')
                buffer = io.BytesIO()
                image.save(buffer, 'JPEG', quality=88)
                jpeg = buffer.getvalue()
                changed |= previous is not None and previous != jpeg
                # Preserve wall time even if a particular readback missed a deadline.
                while len(movie.index) < int(t * FPS):
                    movie.append(previous or jpeg)
                movie.append(jpeg)
                previous = jpeg
                samples += 1
            if shots and t >= shots[0]:
                shots.pop(0)
                name = 'frame-%02d.png' % (len(frames) + 1)
                faf_frame.save_png(job / name, pixels, w, h)
                frames.append(dict(file=name, seconds=round(t, 3)))
        if shots:
            raise Invalid('missing_samples')
        if movie:
            if not changed or len(movie.index) < seconds * FPS * 5 / 6:
                raise Invalid('short_or_static_video')
            movie.finish()
    result = dict(samples=frames)
    if record:
        result.update(video='review.avi', fps=FPS, frames=len(movie.index), readbacks=samples)
    return result


def worker(pipe, stop, job, pid, seconds, record, capture):
    try:
        if record:
            check_encoder()
        size = pipe.recv()
        pipe.send(sample(job, pid, *size, seconds, record, capture, stop))
    except Invalid as exc:
        pipe.send(str(exc))
    except (OSError, ValueError, MemoryError):
        pipe.send('capture_failed')
    finally:
        pipe.close()


class Capture:
    """Keep synchronous PrintWindow in a child so it cannot own the deadline."""
    def __init__(self, job, pid, options, seconds, window):
        self.window = window
        self.job = job
        self.started = False
        self.stop = mp.Event()
        self.pipe, other = mp.Pipe()
        self.process = mp.Process(target=worker,
            args=(other, self.stop, job, pid, seconds, options.record, options.capture), daemon=True)
        self.process.start()
        other.close()

    def poll(self, data):
        if self.stop.is_set():
            return
        if not self.started:
            match = re.search(rb'FAF-CINE camera (\d+)x(\d+)\s', data)
            if match:
                size = tuple(map(int, match.groups()))
                if size != self.window:
                    raise Invalid('unexpected_capture_size')
                self.pipe.send(size)
                self.started = True
        if b'FAF-CINE complete' in data:
            self.stop.set()

    def finish(self):
        self.stop.set()
        if not self.started or not self.pipe.poll(5):
            raise Invalid('capture_timeout')
        try:
            result = self.pipe.recv()
        except EOFError:
            raise Invalid('capture_worker_failed') from None
        if isinstance(result, str):
            raise Invalid(result)
        if 'video' in result:
            (self.job / 'review.avi.part').rename(self.job / result['video'])
        return result

    def close(self):
        self.stop.set()
        self.pipe.close()
        self.process.join(1)
        if self.process.is_alive():
            self.process.terminate()
            self.process.join(2)
        if not self.process.is_alive():
            (self.job / 'review.avi.part').unlink(missing_ok=True)
