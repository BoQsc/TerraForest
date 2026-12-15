# SPDX-License-Identifier: 0BSD
"""Start Windows checks on a private desktop outside the user's input session."""
from contextlib import contextmanager
import ctypes as C
from ctypes import wintypes as W
import os
import shutil
import subprocess
import time
import uuid


# A hidden desktop still shares the window station's cursor. Both ClipCursor
# and SetCursorPos require WINSTA_WRITEATTRIBUTES (0x10). Keep the render
# device and the normal input API, but withhold that right from the child.
WINSTA_WRITEATTRIBUTES = 0x0010
RENDER_ACCESS = 0x037F & ~(WINSTA_WRITEATTRIBUTES | 0x0040)  # Also omit EXITWINDOWS.
PROC_THREAD_ATTRIBUTE_HANDLE_LIST = 0x00020002
EXTENDED_STARTUPINFO_PRESENT = 0x00080000
UOI_IO = 6  # Is this desktop receiving the user's input?


def _checked(value):
    if not value:
        raise C.WinError(C.get_last_error())
    return value


def require_inactive_desktop(user, desktop):
    receiving = W.BOOL()
    _checked(user.GetUserObjectInformationW(
        desktop, UOI_IO, C.byref(receiving), C.sizeof(receiving), None))
    if receiving.value:
        raise OSError("Refusing to start a check on the Windows input desktop")


@contextmanager
def _render_handles(user, kernel, outputs, job):
    # Windows chooses the first inherited station. Pass exactly one, and
    # exclude unrelated inheritable handles (including other render jobs).
    name = C.create_unicode_buffer(256)
    current = _checked(user.GetProcessWindowStation())
    _checked(user.GetUserObjectInformationW(current, 2, name, C.sizeof(name), None))
    station = _checked(user.OpenWindowStationW(name.value, True, RENDER_ACCESS))
    try:
        handles = (W.HANDLE * (1 + len(outputs)))(station, *outputs)
        count = 2 if job else 1
        size = C.c_size_t()
        kernel.InitializeProcThreadAttributeList(None, count, 0, C.byref(size))
        if not size.value:
            raise C.WinError(C.get_last_error())
        attributes = C.create_string_buffer(size.value)
        _checked(kernel.InitializeProcThreadAttributeList(attributes, count, 0, C.byref(size)))
        try:
            _checked(kernel.UpdateProcThreadAttribute(
                attributes, 0, PROC_THREAD_ATTRIBUTE_HANDLE_LIST, handles, C.sizeof(handles), None, None))
            if job:
                # Bind a nested renderer to its supervisor before it can run.
                jobs = (W.HANDLE * 1)(job)
                _checked(kernel.UpdateProcThreadAttribute(
                    attributes, 0, 0x0002000D, jobs, C.sizeof(jobs), None, None))
            yield attributes
        finally:
            kernel.DeleteProcThreadAttributeList(attributes)
    finally:
        user.CloseWindowStation(station)


class StartupInfo(C.Structure):
    _fields_ = [("cb", W.DWORD), ("reserved", W.LPWSTR), ("desktop", W.LPWSTR),
                ("title", W.LPWSTR), ("x", W.DWORD), ("y", W.DWORD),
                ("width", W.DWORD), ("height", W.DWORD), ("chars_x", W.DWORD),
                ("chars_y", W.DWORD), ("fill", W.DWORD), ("flags", W.DWORD),
                ("show", W.WORD), ("reserved_size", W.WORD), ("reserved_bytes", C.c_void_p),
                ("stdin", W.HANDLE), ("stdout", W.HANDLE), ("stderr", W.HANDLE)]


class StartupInfoEx(C.Structure):
    _fields_ = [("base", StartupInfo), ("attributes", C.c_void_p)]


class ProcessInfo(C.Structure):
    _fields_ = [("process", W.HANDLE), ("thread", W.HANDLE), ("pid", W.DWORD), ("tid", W.DWORD)]


class IsolatedRenderProcess:
    private_desktop = True

    def __init__(self, command, cwd, stdout, *, stdin=None, stderr=subprocess.STDOUT, env=None, job=None,
                 creationflags=0):
        if os.name != "nt":raise OSError("Isolated rendered checks currently require Windows")
        import msvcrt
        self.user = C.WinDLL("user32", use_last_error=True)
        self.kernel = C.WinDLL("kernel32", use_last_error=True)
        self.user.GetProcessWindowStation.restype = W.HANDLE
        self.user.OpenWindowStationW.argtypes = [W.LPCWSTR, W.BOOL, W.DWORD]
        self.user.OpenWindowStationW.restype = W.HANDLE
        self.user.CloseWindowStation.argtypes = [W.HANDLE]
        self.user.GetUserObjectInformationW.argtypes = [W.HANDLE, C.c_int, C.c_void_p, W.DWORD, C.POINTER(W.DWORD)]
        self.user.CreateDesktopW.argtypes = [W.LPCWSTR, C.c_void_p, C.c_void_p, W.DWORD, W.DWORD, C.c_void_p]
        self.user.CreateDesktopW.restype = W.HANDLE
        self.user.CloseDesktop.argtypes = [W.HANDLE]
        self.kernel.InitializeProcThreadAttributeList.argtypes = [C.c_void_p, W.DWORD, W.DWORD, C.POINTER(C.c_size_t)]
        self.kernel.UpdateProcThreadAttribute.argtypes = [C.c_void_p, W.DWORD, C.c_size_t, C.c_void_p, C.c_size_t, C.c_void_p, C.c_void_p]
        self.kernel.DeleteProcThreadAttributeList.argtypes = [C.c_void_p]
        self.kernel.DeleteProcThreadAttributeList.restype = None
        self.kernel.CreateProcessW.argtypes = [W.LPCWSTR, W.LPWSTR, C.c_void_p, C.c_void_p, W.BOOL, W.DWORD, C.c_void_p, W.LPCWSTR, C.POINTER(StartupInfoEx), C.POINTER(ProcessInfo)]
        self.kernel.CreateProcessW.restype = W.BOOL
        self.kernel.CloseHandle.argtypes = [W.HANDLE]
        self.kernel.GetExitCodeProcess.argtypes = [W.HANDLE, C.POINTER(W.DWORD)]
        self.kernel.WaitForSingleObject.argtypes = [W.HANDLE, W.DWORD]
        self.kernel.TerminateProcess.argtypes = [W.HANDLE, W.UINT]
        self.name = "TerraForestCheck_" + uuid.uuid4().hex
        self.desktop = None
        self.handle = None
        self.returncode = None
        self.stdin = self.stdout = self.stderr = None
        if creationflags & (subprocess.CREATE_NEW_CONSOLE | subprocess.DETACHED_PROCESS):
            raise ValueError("An automated check cannot request its own interactive console")
        output = msvcrt.get_osfhandle(stdout.fileno())
        error = output if stderr == subprocess.STDOUT else msvcrt.get_osfhandle(stderr.fileno())
        source = msvcrt.get_osfhandle(stdin.fileno()) if stdin is not None else None
        inherited = {h: os.get_handle_inheritable(h) for h in (source, output, error) if h is not None}
        environment = None
        if env is not None:
            pairs = []
            for key, value in sorted(env.items(), key=lambda item: item[0].upper()):
                if not key or "=" in key or "\0" in key or "\0" in value:
                    raise ValueError("Invalid environment entry")
                pairs.append(key + "=" + value)
            environment = C.create_unicode_buffer("\0".join(pairs) + "\0")
        try:
            # The parent can create and inspect windows here, but has no need
            # to switch to this desktop or install input hooks on it.
            self.desktop = _checked(self.user.CreateDesktopW(self.name, None, None, 0, 0x00C7, None))
            require_inactive_desktop(self.user, self.desktop)
            for handle in inherited:
                os.set_handle_inheritable(handle, True)
            with _render_handles(self.user, self.kernel, inherited, job) as attributes:
                # Qualifying the desktop with a station name would re-open
                # the station at maximum access instead of using our handle.
                info = StartupInfoEx()
                info.base.cb = C.sizeof(info)
                info.base.desktop = self.name
                info.base.flags = 0x100 | 0x80  # USESTDHANDLES, FORCEOFFFEEDBACK
                info.base.stdin = source
                info.base.stdout = output
                info.base.stderr = error
                info.attributes = C.addressof(attributes)
                process = ProcessInfo()
                flags = subprocess.CREATE_NO_WINDOW | EXTENDED_STARTUPINFO_PRESENT | creationflags
                if environment is not None:
                    flags |= 0x400  # CREATE_UNICODE_ENVIRONMENT
                # CreateProcessW with an explicit application name does not
                # search PATH. Preserve the headless tools' bare "godot" option.
                executable = str(command[0])
                if not os.path.dirname(executable):
                    executable = shutil.which(executable) or executable
                _checked(self.kernel.CreateProcessW(
                    executable, C.create_unicode_buffer(subprocess.list2cmdline(command)),
                    None, None, True, flags, environment, str(cwd), C.byref(info), C.byref(process)))
            self.handle = process.process;self.pid = process.pid
            self.kernel.CloseHandle(process.thread)
        except BaseException:
            self.close();raise
        finally:
            for handle, was_inheritable in inherited.items():
                os.set_handle_inheritable(handle, was_inheritable)

    def poll(self):
        if self.returncode is None and self.kernel.WaitForSingleObject(self.handle, 0) == 0:
            code = W.DWORD()
            if not self.kernel.GetExitCodeProcess(self.handle, C.byref(code)):raise C.WinError(C.get_last_error())
            self.returncode = code.value
            # Older headless drivers only wait/poll. Release the Windows
            # objects on exit while leaving buffered pipe data readable.
            self._close_handles()
        return self.returncode

    def wait(self, timeout=None):
        deadline = time.monotonic() + timeout if timeout is not None else float("inf")
        while self.poll() is None:
            if time.monotonic() >= deadline:raise subprocess.TimeoutExpired(self.name, timeout)
            time.sleep(.02)
        return self.returncode

    def kill(self):
        if self.poll() is None and not self.kernel.TerminateProcess(self.handle, 1):raise C.WinError(C.get_last_error())

    terminate = kill

    def _close_handles(self):
        if self.handle:self.kernel.CloseHandle(self.handle);self.handle = None
        if self.desktop:self.user.CloseDesktop(self.desktop);self.desktop = None

    def close(self):
        self._close_handles()
        for stream in (self.stdin, self.stdout, self.stderr):
            if stream is not None and not stream.closed:
                stream.close()

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc, tb):
        try:
            if self.poll() is None:
                self.kill()
                self.wait()
        finally:
            self.close()
