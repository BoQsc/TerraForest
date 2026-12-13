# SPDX-License-Identifier: 0BSD
"""Short-lived Windows directory change tracking for repeated admission in a batch."""
from contextlib import contextmanager
from contextvars import ContextVar
import ctypes
from ctypes import wintypes
import os
import stat

_active = ContextVar('storage_scan_session', default=None)


class Notifications:
    def __init__(self):
        api = ctypes.WinDLL('kernel32', use_last_error=True)
        self.start = api.FindFirstChangeNotificationW
        self.start.argtypes = [wintypes.LPCWSTR, wintypes.BOOL, wintypes.DWORD]
        self.start.restype = wintypes.HANDLE
        self.wait = api.WaitForSingleObject
        self.wait.argtypes = [wintypes.HANDLE, wintypes.DWORD]
        self.wait.restype = wintypes.DWORD
        self.close = api.FindCloseChangeNotification
        self.close.argtypes = [wintypes.HANDLE]
        self.close.restype = wintypes.BOOL

    def watch(self, path):
        # File/directory names, attributes, size, last write and creation.
        handle = self.start(str(path), True, 0x5F)
        return None if handle == ctypes.c_void_p(-1).value else handle

    def clean(self, handle):
        return self.wait(handle, 0) == 258  # WAIT_TIMEOUT only. Errors invalidate.


def directory_id(path):
    info = path.lstat()
    if not stat.S_ISDIR(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
        raise OSError('Changed development directory during admission: ' + str(path))
    return info.st_dev, info.st_ino


class ScanSession:
    def __init__(self, notifications):
        self.notifications = notifications
        self.cached = {}
        self.calls = 0
        self.hits = 0

    def clear(self):
        for handle, _, _ in self.cached.values():
            self.notifications.close(handle)
        self.cached.clear()

    def begin(self):
        # Periodic full reconciliation even in long-running suites.
        if self.calls % 12 == 0:
            self.clear()
        self.calls += 1

    def measure(self, path, scan):
        previous = self.cached.get(path)
        if previous:
            handle, identity, amount = previous
            if directory_id(path) == identity and self.notifications.clean(handle):
                self.hits += 1
                return amount
            self.notifications.close(handle)
            del self.cached[path]
        if len(self.cached) >= 128:
            return scan(path)[0]
        handle = self.notifications.watch(path)
        if not handle:
            return scan(path)[0]
        try:
            identity = directory_id(path)
            amount, work = scan(path)
            if (work >= 256 and identity[1] and directory_id(path) == identity
                    and self.notifications.clean(handle)):
                self.cached[path] = handle, identity, amount
                handle = None
            return amount
        finally:
            if handle:
                self.notifications.close(handle)


@contextmanager
def scan_session():
    """Never reuse an unwatched total or persist a size estimate across processes."""
    if os.name != 'nt' or _active.get() is not None:
        yield _active.get()
        return
    session = ScanSession(Notifications())
    token = _active.set(session)
    try:
        yield session
    finally:
        _active.reset(token)
        session.clear()


def current_session():
    return _active.get()
