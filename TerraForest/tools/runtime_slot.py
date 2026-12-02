# SPDX-License-Identifier: 0BSD
"""Cooperative profiling exclusion, with a launch gate closing the start race."""
from contextlib import ExitStack
import ctypes
from ctypes import wintypes as W
from pathlib import Path
import threading
import time

from maintain_performance_artifacts import owned_lease

_active = threading.local()


def runtime_processes():
    # One native process snapshot, no PowerShell subprocess or engine callbacks.
    from check_generation_interruption import ProcessEntry
    api = ctypes.WinDLL('kernel32', use_last_error=True)
    api.CreateToolhelp32Snapshot.argtypes = [W.DWORD, W.DWORD]
    api.CreateToolhelp32Snapshot.restype = W.HANDLE
    api.Process32FirstW.argtypes = [W.HANDLE, ctypes.POINTER(ProcessEntry)]
    api.Process32NextW.argtypes = [W.HANDLE, ctypes.POINTER(ProcessEntry)]
    api.CloseHandle.argtypes = [W.HANDLE]
    snapshot = api.CreateToolhelp32Snapshot(2, 0)
    if snapshot == ctypes.c_void_p(-1).value:
        raise ctypes.WinError(ctypes.get_last_error())
    result = []
    try:
        entry = ProcessEntry(); entry.size = ctypes.sizeof(entry)
        more = api.Process32FirstW(snapshot, ctypes.byref(entry))
        while more:
            if any(name in entry.exe.lower() for name in ('godot', 'terraforest', 'zig.exe', 'clang', 'lld.exe')):
                result.append({'pid': entry.pid, 'name': entry.exe})
            more = api.Process32NextW(snapshot, ctypes.byref(entry))
    finally:
        api.CloseHandle(snapshot)
    return result


class RuntimeSlot:
    def __init__(self, root, exclusive=False, timeout=900, interval=.1, continuous=False):
        self.root = Path(root).resolve()
        self.continuous = continuous
        self.borrowed = False
        self.gate = self.root/'reports/runtime-launch'
        self.profile = self.root/'reports/runtime-profile'
        self.exclusive, self.timeout, self.interval = exclusive, timeout, interval
        self.stack = ExitStack()
        self.stop = threading.Event()
        self.thread = None
        self.pid = None
        self.stats = dict(exclusive=exclusive, wait_seconds=0, samples=0,
                          scan_total_ms=0., scan_max_ms=0., other_jobs=[], errors=[],
                          periodic_sampling=continuous,
                          scope='Cooperative launch exclusion and native boundary checks; optional one-second sampling is diagnostic. Unmanaged short jobs and unrelated applications remain outside this guarantee.')

    def _retry(self, action):
        started = time.monotonic()
        while True:
            attempted = time.monotonic()
            try:
                value = action()
                self.stats['wait_seconds'] += attempted-started
                return value
            except OSError as error:
                busy = str(error) in {'World is in use: '+str(p) for p in (self.gate, self.profile)}
                if not busy or time.monotonic()-started >= self.timeout:
                    raise
                time.sleep(self.interval)

    def __enter__(self):
        parent = getattr(_active, "profile", None)
        if parent is not None and parent.root == self.root:
            self.exclusive = True
            self.stats['exclusive'] = True
            self.borrowed = True
            self.stats["borrowed_reservation"] = True
            return self
        def reserve():
            with owned_lease(self.gate, self.root):
                if self.exclusive:
                    self.stack.enter_context(owned_lease(self.profile, self.root))
                else:
                    # Check before admission; launch checks again atomically.
                    with owned_lease(self.profile, self.root):
                        pass
        self._retry(reserve)
        if self.exclusive:
            self.previous = getattr(_active, "profile", None)
            _active.profile = self
        return self

    def launch(self, factory, *args, **kwargs):
        if self.exclusive:
            process = factory(*args, **kwargs)
            self.pid = process.pid
            self._sample()
            if self.continuous:
                self.thread = threading.Thread(target=self._observe, daemon=True)
                self.thread.start()
            return process
        def start():
            with owned_lease(self.gate, self.root):
                with owned_lease(self.profile, self.root):
                    # Keep the gate until creation finishes: profiling cannot
                    # reserve between an ordinary launch's check and Popen.
                    return factory(*args, **kwargs)
        return self._retry(start)

    def _sample(self):
        began = time.perf_counter()
        try:
            for row in runtime_processes():
                row = dict(pid=row['pid'], name=str(row['name'])[:96])
                if row['pid'] != self.pid and row not in self.stats['other_jobs']:
                    if len(self.stats['other_jobs']) < 32:
                        self.stats['other_jobs'].append(row)
                    else:
                        self.stats['truncated'] = True
        except Exception as error:
            message = str(error)[:256]
            if message not in self.stats['errors'] and len(self.stats['errors']) < 4:
                self.stats['errors'].append(message)
        elapsed = (time.perf_counter()-began)*1000
        self.stats['samples'] += 1
        self.stats['scan_total_ms'] += elapsed
        self.stats['scan_max_ms'] = max(self.stats['scan_max_ms'], elapsed)

    def _observe(self):
        while not self.stop.wait(1.):
            if self.stats['samples'] >= 1024:
                self.stats['truncated'] = True
                break
            self._sample()

    def __exit__(self, kind, value, trace):
        self.stop.set()
        if self.thread is not None:
            self.thread.join(timeout=3)
            if self.thread.is_alive():
                self.stats['errors'].append('Engine ownership observer did not finish')
        if self.exclusive and self.pid is not None:
            self._sample()  # Final boundary while new cooperative launches are still blocked.
        self.stats["ownership_ended_unix_s"] = time.time()
        self.stack.close()
        if self.exclusive and not self.borrowed:
            _active.profile = self.previous
        if self.exclusive:
            self.stats['qualified'] = bool(self.pid and self.stats['samples'] and
                not self.stats['other_jobs'] and not self.stats['errors'] and not self.stats.get('truncated'))
