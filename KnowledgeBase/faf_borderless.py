"""Fit the owned windowed game to the primary monitor without activating it."""
import ctypes
from ctypes import wintypes as W
import threading
import time

from faf_run import api

GWL_STYLE = -16
FRAME = 0x00CF0000  # caption, sizing frame, system menu and min/max boxes
POSITION = 0x0004 | 0x0010 | 0x0020 | 0x0200 | 0x4000  # no z-order/activation, frame changed, async


def fit(user, pid, size):
    callback = ctypes.WINFUNCTYPE(W.BOOL, W.HWND, W.LPARAM)
    enum = api(user, 'EnumWindows', W.BOOL, callback, W.LPARAM)
    owner = api(user, 'GetWindowThreadProcessId', W.DWORD, W.HWND, W.LPDWORD)
    parent = api(user, 'GetWindow', W.HWND, W.HWND, W.UINT)
    visible = api(user, 'IsWindowVisible', W.BOOL, W.HWND)
    iconic = api(user, 'IsIconic', W.BOOL, W.HWND)
    client = api(user, 'GetClientRect', W.BOOL, W.HWND, W.LPRECT)
    rect = api(user, 'GetWindowRect', W.BOOL, W.HWND, W.LPRECT)
    style = api(user, 'GetWindowLongW', W.LONG, W.HWND, ctypes.c_int)
    change = api(user, 'SetWindowLongW', W.LONG, W.HWND, ctypes.c_int, W.LONG)
    position = api(user, 'SetWindowPos', W.BOOL, W.HWND, W.HWND, ctypes.c_int, ctypes.c_int,
                   ctypes.c_int, ctypes.c_int, W.UINT)
    matches = []

    def owned(hwnd):
        process = W.DWORD()
        return owner(hwnd, ctypes.byref(process)) and process.value == pid

    @callback
    def visit(hwnd, _):
        box = W.RECT()
        if (owned(hwnd) and visible(hwnd) and not iconic(hwnd) and not parent(hwnd, 4)
                and client(hwnd, ctypes.byref(box)) and box.right >= 640 and box.bottom >= 480):
            matches.append(hwnd)
        return True

    if not enum(visit, 0) or len(matches) != 1:
        return False
    hwnd = matches[0]
    flags = style(hwnd, GWL_STYLE)
    bounds, area = W.RECT(), W.RECT()
    if not flags or not owned(hwnd):
        return False
    if flags & FRAME:
        change(hwnd, GWL_STYLE, flags & ~FRAME)
    elif (rect(hwnd, ctypes.byref(bounds)) and client(hwnd, ctypes.byref(area))
          and (bounds.left, bounds.top, bounds.right, bounds.bottom) == (0, 0, *size)
          and (area.right, area.bottom) == size):
        return True
    if owned(hwnd):
        position(hwnd, None, 0, 0, *size, POSITION)
    return False


def watch(user, child, size):
    # A busy renderer can block cross-process window messages. Keep the runner's
    # cancellation and process deadline independent of the window operations.
    ready = threading.Event()

    def follow():
        dpi = api(user, 'SetThreadDpiAwarenessContext', W.HANDLE, W.HANDLE)
        if not dpi(-4):
            return
        while child.poll() is None:
            if fit(user, child.pid, size):
                ready.set()
            else:
                ready.clear()
            time.sleep(.15)

    threading.Thread(target=follow, daemon=True).start()
    return ready
