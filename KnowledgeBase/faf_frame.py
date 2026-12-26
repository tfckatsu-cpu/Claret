"""Client-only Windows frame capture and offline BGRA checks for faf_run."""
from collections import Counter
import ctypes
import hashlib
from ctypes import wintypes as W
import os
from pathlib import Path
import struct
import zlib

from faf_artifact import write_chunks
from faf_smoke import Invalid


def _size(width, height):
    if (type(width) is not int or type(height) is not int or width <= 0 or height <= 0
            or width * height > 0xFFFFFFFF // 4):
        raise Invalid("invalid_frame_size")
    return width * height * 4


def _pixels(pixels):
    if not isinstance(pixels, (bytes, bytearray)) or not pixels or len(pixels) % 4:
        raise Invalid("invalid_frame_pixels")
    return len(pixels) // 4


def nonblank(pixels: bytes) -> bool:
    """Reject black, flat and marker-only output. This does not establish freshness."""
    count = _pixels(pixels)
    colors = Counter()
    lit = samples = 0
    bands = set()
    # An odd stride avoids repeatedly sampling a single column on common client sizes.
    step = (count // 8192) | 1
    for i in range(0, count, step):
        b, g, r = pixels[4 * i:4 * i + 3]
        colors[b >> 3, g >> 3, r >> 3] += 1
        samples += 1
        if max(b, g, r) >= 16:
            lit += 1
            bands.add(i * 4 // count)
    return (len(bands) >= 2 and lit * 100 > samples
            and (samples - max(colors.values())) * 100 > samples)


def _chunk(tag, data):
    return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(data, zlib.crc32(tag)))


def save_png(path: Path, pixels: bytes, width: int, height: int, rect=None):
    """Create an RGB PNG from top-down BGRA. Right and bottom are exclusive."""
    if not isinstance(path, Path):
        raise Invalid("invalid_frame_path")
    if _size(width, height) != _pixels(pixels) * 4:
        raise Invalid("invalid_frame_pixels")
    if rect is None:
        rect = (0, 0, width, height)
    if (not isinstance(rect, (tuple, list)) or len(rect) != 4
            or any(type(n) is not int for n in rect)):
        raise Invalid("invalid_frame_rect")
    left, top, right, bottom = rect
    if not (0 <= left < right <= width and 0 <= top < bottom <= height):
        raise Invalid("invalid_frame_rect")
    w, h = right - left, bottom - top
    header = struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)
    try:
        # Filter byte 0 followed by RGB triples. Skip alpha and any pixels outside the crop.
        row = bytearray(1 + 3 * w)
        compressor = zlib.compressobj(3)
        data = bytearray()
        for y in range(top, bottom):
            start = 4 * (y * width + left)
            end = start + 4 * w
            row[1::3] = pixels[start + 2:end:4]
            row[2::3] = pixels[start + 1:end:4]
            row[3::3] = pixels[start:end:4]
            data.extend(compressor.compress(row))
        data.extend(compressor.flush())
        chunks = (b"\x89PNG\r\n\x1a\n", _chunk(b"IHDR", header), _chunk(b"IDAT", data), _chunk(b"IEND", b""))
        write_chunks(path, chunks)
        checksum = hashlib.sha256()
        for chunk in chunks:
            checksum.update(chunk)
        return checksum.hexdigest()
    except (OSError, ValueError, zlib.error, MemoryError, OverflowError):
        raise Invalid("frame_png_write_failed") from None


def _win32():
    if os.name != "nt":
        raise Invalid("windows_required")
    user, gdi = ctypes.WinDLL("user32"), ctypes.WinDLL("gdi32")
    callback = ctypes.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)

    def bind(fn, result, *args):
        fn.restype, fn.argtypes = result, list(args)

    bind(user.SetThreadDpiAwarenessContext, W.HANDLE, W.HANDLE)
    bind(user.EnumWindows, W.BOOL, callback, W.LPARAM)
    bind(user.GetWindowThreadProcessId, W.DWORD, W.HWND, W.LPDWORD)
    bind(user.IsWindowVisible, W.BOOL, W.HWND)
    bind(user.IsIconic, W.BOOL, W.HWND)
    bind(user.GetClientRect, W.BOOL, W.HWND, W.LPRECT)
    bind(user.PostMessageW, W.BOOL, W.HWND, W.UINT, W.WPARAM, W.LPARAM)
    bind(user.PrintWindow, W.BOOL, W.HWND, W.HDC, W.UINT)
    bind(gdi.CreateCompatibleDC, W.HDC, W.HDC)
    bind(gdi.CreateDIBSection, W.HBITMAP, W.HDC, ctypes.c_void_p, W.UINT,
         ctypes.POINTER(ctypes.c_void_p), W.HANDLE, W.DWORD)
    bind(gdi.SelectObject, W.HGDIOBJ, W.HDC, W.HGDIOBJ)
    bind(gdi.GdiFlush, W.BOOL)
    bind(gdi.DeleteObject, W.BOOL, W.HGDIOBJ)
    bind(gdi.DeleteDC, W.BOOL, W.HDC)
    return user, gdi, callback


def grab(pid: int, width: int, height: int) -> bytes:
    """Print exactly one matching client into a private top-down 32-bit DIB."""
    size = _size(width, height)
    if type(pid) is not int or not 0 < pid <= 0xFFFFFFFF:
        raise Invalid("invalid_frame_pid")
    try:
        user, gdi, callback = _win32()
    except (AttributeError, OSError):
        raise Invalid("frame_api_unavailable") from None

    def matches(hwnd):
        owner, box = W.DWORD(), W.RECT()
        return (user.GetWindowThreadProcessId(hwnd, ctypes.byref(owner)) and owner.value == pid
                and user.IsWindowVisible(hwnd) and not user.IsIconic(hwnd)
                and user.GetClientRect(hwnd, ctypes.byref(box))
                and (box.right - box.left, box.bottom - box.top) == (width, height))

    windows = []

    @callback
    def visit(hwnd, _):
        if matches(hwnd):
            windows.append(hwnd)
        return True

    previous = user.SetThreadDpiAwarenessContext(-4)  # PER_MONITOR_AWARE_V2
    if not previous:
        raise Invalid("frame_dpi_unavailable")
    dc = bitmap = old = None
    try:
        if not user.EnumWindows(visit, 0) or len(windows) != 1:
            raise Invalid("frame_window_not_unique")
        hwnd = windows[0]
        dc = gdi.CreateCompatibleDC(None)
        if not dc:
            raise Invalid("frame_dc_failed")
        # BITMAPINFOHEADER, BI_RGB. A negative height selects top-down scanlines.
        info = ctypes.create_string_buffer(struct.pack("<IiiHHIIiiII", 40, width, -height,
                                                       1, 32, 0, size, 0, 0, 0, 0), 44)
        bits = ctypes.c_void_p()
        bitmap = gdi.CreateDIBSection(dc, info, 0, ctypes.byref(bits), None, 0)
        if not bitmap or not bits.value:
            raise Invalid("frame_bitmap_failed")
        old = gdi.SelectObject(dc, bitmap)
        if not old:
            raise Invalid("frame_select_failed")
        ctypes.memset(bits, 0, size)
        if not matches(hwnd):
            raise Invalid("frame_window_changed")
        # PW_CLIENTONLY | PW_RENDERFULLCONTENT. No fallback to a screen DC.
        if not user.PrintWindow(hwnd, dc, 3) or not gdi.GdiFlush():
            raise Invalid("frame_print_failed")
        if not matches(hwnd):
            raise Invalid("frame_window_changed")
        # A stale D3D frame must be able to advance before the next retry.
        user.PostMessageW(hwnd, 0, 0, 0)
        return ctypes.string_at(bits, size)
    except (MemoryError, OSError, OverflowError, ctypes.ArgumentError):
        raise Invalid("frame_capture_failed") from None
    finally:
        if old:
            gdi.SelectObject(dc, old)
        if dc:
            gdi.DeleteDC(dc)
        if bitmap:
            gdi.DeleteObject(bitmap)
        user.SetThreadDpiAwarenessContext(previous)
