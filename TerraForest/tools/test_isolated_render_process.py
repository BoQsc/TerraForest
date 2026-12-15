# SPDX-License-Identifier: 0BSD
"""Check Windows render isolation without moving the pointer or switching desktops."""
import ctypes as C
from ctypes import wintypes as W
import os
from pathlib import Path
import sys
import tempfile
import unittest
from unittest.mock import patch

from run_godot_check import _render_isolation, execute


PROTECTED = "CURSOR_PROTECTED ClipCursor=denied SetCursorPos=denied"


def probe_position():
    # Only the parent is on the input desktop. Keep the sample out of logs
    # and command lines. Never select the screen center or a test offset.
    point = W.POINT()
    user = C.WinDLL("user32", use_last_error=True)
    if not user.GetCursorPos(C.byref(point)):
        raise C.WinError(C.get_last_error())
    return {"TF_PROBE_POSITION": f"{point.x},{point.y}"}


def probe():
    # Inspect the station Windows actually selected, not just the requested
    # access mask. A qualified desktop name can silently restore full access.
    user = C.WinDLL("user32", use_last_error=True)
    user.GetProcessWindowStation.restype = W.HANDLE
    user.GetThreadDesktop.restype = W.HANDLE
    desktop = user.GetThreadDesktop(C.windll.kernel32.GetCurrentThreadId())
    name = C.create_unicode_buffer(256)
    if not user.GetUserObjectInformationW(W.HANDLE(desktop), 2, name, C.sizeof(name), None):
        raise C.WinError(C.get_last_error())
    if not name.value.startswith("TerraForestCheck_"):
        raise RuntimeError("The test did not start on its private desktop")

    station = W.HANDLE(user.GetProcessWindowStation())
    info = (W.DWORD * 14)()  # PUBLIC_OBJECT_BASIC_INFORMATION, GrantedAccess at index 1.
    status = C.windll.ntdll.NtQueryObject(station, 0, info, C.sizeof(info), None)
    if status or info[1] & 0x0010:  # WINSTA_WRITEATTRIBUTES
        raise RuntimeError("Cannot verify that cursor writes are prohibited")

    # Only after proving the right is absent, request the unchanged bounds.
    # Never install a smaller rectangle, clear a clip or warp the pointer.
    bounds = W.RECT()
    if not user.GetClipCursor(C.byref(bounds)):
        raise C.WinError(C.get_last_error())
    C.set_last_error(0)
    if user.ClipCursor(C.byref(bounds)) or C.get_last_error() != 5:
        raise RuntimeError("Expected Windows to deny ClipCursor")

    # Confinement and recentering are separate Windows operations. Require
    # both the restricted station above and denial of input-desktop access
    # before trying SetCursorPos with the parent's sampled position.
    C.set_last_error(0)
    if user.GetCursorPos(C.byref(W.POINT())) or C.get_last_error() != 5:
        raise RuntimeError("The private desktop should not have input-desktop access")
    x, y = map(int, os.environ["TF_PROBE_POSITION"].split(","))
    C.set_last_error(0)
    if user.SetCursorPos(x, y) or C.get_last_error() != 5:
        raise RuntimeError("Expected Windows to deny SetCursorPos")
    print(PROTECTED)


@unittest.skipUnless(os.name == "nt", "Windows window stations")
class RenderIsolationTests(unittest.TestCase):
    def test_only_engine_flags_establish_headless_mode(self):
        for args in (["--headless"], ["--display-driver", "headless"]):
            self.assertFalse(_render_isolation(["godot", *args], None))
        for args in (["--position", "-2400,-1600"], ["--fullscreen"],
                     ["--headless", "--display-driver", "windows"],
                     ["--display-driver", "windows", "--headless"],
                     ["--display-driver", "--", "--headless"],
                     ["--", "--headless"], ["++", "--display-driver", "headless"]):
            self.assertTrue(_render_isolation(["godot", *args], None))
        self.assertFalse(_render_isolation(["godot", "--windowed"], False))

    def test_default_and_explicit_render_cannot_clip_or_recenter(self):
        command = [sys.executable, "-B", str(Path(__file__).resolve()), "--probe",
                   "--position", "-2400,-1600", "--", "--headless"]
        for options in ({}, {"isolated_render": True}):
            with self.subTest(options=options), tempfile.TemporaryDirectory() as path:
                folder = Path(path)
                # Replace the mapping only. Clearing and repopulating the Windows
                # process environment would drop inherited empty values.
                with patch("godot_process.os.environ", dict(os.environ, **probe_position())):
                    result = execute(command, folder, 10, PROTECTED, **options)
                self.assertTrue(result["passed"], (result, (folder / "console.log").read_text()))
                self.assertTrue(result["isolated_render"])

    def test_denied_station_never_falls_back_to_an_ordinary_window(self):
        with tempfile.TemporaryDirectory() as path, patch(
                "isolated_render_process._render_handles", side_effect=OSError("station unavailable")):
            result = execute([sys.executable, "-c", "print('unexpected')"], Path(path), 5, "unexpected")
        self.assertFalse(result["passed"])
        self.assertEqual(result["launch_error"], "station unavailable")
        self.assertNotIn("pid", result)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--probe"]:
        probe()
    else:
        unittest.main()
