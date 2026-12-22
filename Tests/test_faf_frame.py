"""Synthetic frame tests. No real window, desktop or game access."""
import ctypes
from ctypes import wintypes as W
from pathlib import Path
import struct
import sys
import tempfile
import unittest
from unittest.mock import Mock, call, patch
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "KnowledgeBase"))
import faf_frame as f


class OfflineFrames(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "frame.png"
        self.pixels = bytes(range(24))  # 3 x 2 BGRA, six different alpha bytes

    def check_png(self, width, height, rows):
        data = self.path.read_bytes()
        self.assertEqual(data[:8], b"\x89PNG\r\n\x1a\n")
        offset = 8
        chunks = {}
        for tag in (b"IHDR", b"IDAT", b"IEND"):
            size, name = struct.unpack_from(">I4s", data, offset)
            self.assertEqual(name, tag)
            offset += 8
            chunks[tag] = data[offset:offset + size]
            offset += size
            self.assertEqual(struct.unpack_from(">I", data, offset)[0], zlib.crc32(name + chunks[tag]))
            offset += 4
        self.assertEqual(offset, len(data))
        self.assertEqual(chunks[b"IEND"], b"")
        self.assertEqual(struct.unpack(">IIBBBBB", chunks[b"IHDR"]), (width, height, 8, 2, 0, 0, 0))
        self.assertEqual(zlib.decompress(chunks[b"IDAT"]), bytes(rows))

    def test_rgb_top_down_without_alpha(self):
        f.save_png(self.path, self.pixels, 3, 2)
        self.check_png(3, 2, [0, 2, 1, 0, 6, 5, 4, 10, 9, 8,
                              0, 14, 13, 12, 18, 17, 16, 22, 21, 20])
        before = self.path.read_bytes()
        with self.assertRaisesRegex(f.Invalid, "^frame_png_write_failed$"):
            f.save_png(self.path, self.pixels, 3, 2, (0, 0, 1, 1))
        self.assertEqual(self.path.read_bytes(), before)

    def test_exclusive_crop(self):
        f.save_png(self.path, self.pixels, 3, 2, (1, 1, 3, 2))
        self.check_png(2, 1, [0, 18, 17, 16, 22, 21, 20])

    def test_bad_rect_or_pixels_create_nothing(self):
        for rect in ((-1, 0, 1, 1), (0, -1, 1, 1), (0, 0, 4, 2), (0, 0, 3, 3),
                     (2, 0, 2, 2), (0, 2, 3, 1), (0, 0, 3), (0, False, 1, 1), (0, 0, 1.0, 1)):
            with self.subTest(rect=rect), self.assertRaisesRegex(f.Invalid, "^invalid_frame_rect$"):
                f.save_png(self.path, self.pixels, 3, 2, rect)
        for width, height in ((0, 1), (2, -1), (3, 3), (3.0, 2)):
            with self.assertRaises(f.Invalid):
                f.save_png(self.path, self.pixels, width, height)
        self.assertFalse(self.path.exists())

    def test_reject_flat_and_marker_only(self):
        black, white = b"\0" * 4, b"\xff" * 4
        for color in (black, white):
            image = bytearray(color * (800 * 600))
            image[3::8] = b"\x7f" * (800 * 600 // 2)
            self.assertFalse(f.nonblank(image))
            for y in range(10):
                image[3200 * y:3200 * y + 400] = b"\xff\0\xff\0" * 100
            self.assertFalse(f.nonblank(image))
        self.assertTrue(f.nonblank((black + white) * (800 * 600 // 2)))
        for broken in (b"", b"xyz"):
            with self.assertRaises(f.Invalid):
                f.nonblank(broken)


class ClientCapture(unittest.TestCase):
    def setUp(self):
        user, gdi = self.user, self.gdi = Mock(), Mock()
        stub = patch.object(f, "_win32", return_value=(user, gdi, lambda fn: fn))
        stub.start()
        self.addCleanup(stub.stop)
        self.buffer = ctypes.create_string_buffer(8)
        self.handles = [1]
        self.owner = 17
        self.width = 2

        def owner(hwnd, ptr):
            ctypes.cast(ptr, W.LPDWORD)[0] = self.owner
            return 1

        def client(hwnd, ptr):
            ctypes.cast(ptr, W.LPRECT)[0] = W.RECT(0, 0, self.width, 1)
            return True

        def bitmap(dc, info, usage, ptr, section, offset):
            self.assertEqual(struct.unpack_from("<IiiHH", info), (40, 2, -1, 1, 32))
            ctypes.cast(ptr, ctypes.POINTER(ctypes.c_void_p))[0] = ctypes.addressof(self.buffer)
            return 42

        def render(hwnd, dc, flags):
            self.buffer.raw = bytes(range(8))
            return True

        user.EnumWindows.side_effect = lambda visit, data: all(visit(h, data) for h in self.handles)
        user.GetWindowThreadProcessId.side_effect = owner
        user.IsIconic.return_value = False
        user.GetClientRect.side_effect = client
        user.SetThreadDpiAwarenessContext.return_value = 10
        gdi.CreateCompatibleDC.return_value = 12
        gdi.CreateDIBSection.side_effect = bitmap
        gdi.SelectObject.return_value = 16
        user.PrintWindow.side_effect = render

    def check_cleanup(self):
        self.assertEqual(self.gdi.SelectObject.call_args_list, [call(12, 42), call(12, 16)])
        self.gdi.DeleteDC.assert_called_once_with(12)
        self.gdi.DeleteObject.assert_called_once_with(42)
        self.assertEqual(self.user.SetThreadDpiAwarenessContext.call_args_list, [call(-4), call(10)])

    def test_one_matching_client(self):
        self.assertEqual(f.grab(17, 2, 1), bytes(range(8)))
        self.user.PrintWindow.assert_called_once_with(1, 12, 3)
        self.user.PostMessageW.assert_called_once_with(1, 0, 0, 0)
        self.check_cleanup()

    def test_wrong_pid_size_hidden_minimized_or_ambiguous(self):
        for handles, pid, width, visible, iconic in (
            ([1], 18, 2, True, False), ([1], 17, 3, True, False),
            ([1], 17, 2, False, False), ([1], 17, 2, True, True), ([1, 2], 17, 2, True, False)
        ):
            self.handles = handles
            self.user.IsWindowVisible.return_value = visible
            self.user.IsIconic.return_value = iconic
            with self.assertRaisesRegex(f.Invalid, "^frame_window_not_unique$"):
                f.grab(pid, width, 1)
        self.user.PrintWindow.assert_not_called()
        self.gdi.CreateCompatibleDC.assert_not_called()

    def test_owner_changed_during_print(self):
        def replace(*_):
            self.owner += 1
            return True

        self.user.PrintWindow.side_effect = replace
        with self.assertRaisesRegex(f.Invalid, "^frame_window_changed$"):
            f.grab(17, 2, 1)
        self.check_cleanup()

    def test_failed_print(self):
        self.user.PrintWindow.side_effect = None
        self.user.PrintWindow.return_value = False
        with self.assertRaisesRegex(f.Invalid, "^frame_print_failed$"):
            f.grab(17, 2, 1)
        self.check_cleanup()


if __name__ == "__main__":
    unittest.main()
