# SPDX-License-Identifier: 0BSD
"""Shared process boundary for Godot tools. Callers own admission, logs and retention."""
from contextlib import ExitStack
import ctypes as C
from ctypes import wintypes as W
import os
from pathlib import Path
import subprocess
import sys
import threading

import isolated_render_process as isolated


def render_isolation(command, requested=None):
    """Only engine arguments select the display driver. Never trust script flags."""
    if requested is not None:
        return requested
    if os.name != "nt":
        return False
    args = iter(command[1:])
    headless = False
    for arg in args:
        if arg in ("--", "++"):
            break
        if arg == "--headless":
            headless = True
        elif arg == "--display-driver":
            if next(args, None) != "headless":
                return True  # A conflicting or incomplete driver request is unsafe.
            headless = True
    return not headless


def _environment(options):
    if os.name == "nt":
        # A packed or temporary project may have no Python tools of its own.
        # Direct the GDScript bridge to this exact checkout and interpreter.
        options["env"] = dict(os.environ if options.get("env") is None else options["env"],
                              TF_CHECK_PYTHON=sys.executable,
                              TF_CHECK_RUNNER=str(Path(__file__).resolve()))
        options.setdefault("creationflags", subprocess.CREATE_NO_WINDOW)


def start(command, *, isolated_render=None, **options):
    """Start an owned child. Rendered callers supply a log stream and close after exit."""
    _environment(options)
    if not render_isolation(command, isolated_render):
        return subprocess.Popen(command, **options)
    options.setdefault("cwd", os.getcwd())
    return isolated.IsolatedRenderProcess(command, **options)


def run(command, *, timeout=None, check=False, **options):
    """Blocking check with separate pipe capture, text decoding and timeout diagnostics."""
    if not render_isolation(command):
        _environment(options)
        return subprocess.run(command, timeout=timeout, check=check, **options)
    capture = options.pop("capture_output", False)
    encoding = options.pop("encoding", None)
    errors = options.pop("errors", None)
    text = options.pop("text", False) or encoding or errors
    if capture and ("stdout" in options or "stderr" in options):
        raise ValueError("capture_output cannot be combined with stdout or stderr")
    pipes = {}
    with ExitStack() as sinks:
        for key in ("stdout", "stderr"):
            stream = subprocess.PIPE if capture else options.get(key, getattr(sys, key))
            if stream == subprocess.PIPE:
                reader, writer = os.pipe()
                stream = sinks.enter_context(os.fdopen(writer, "wb"))
                pipes[key] = os.fdopen(reader, "rb")
            elif stream is None or stream == subprocess.DEVNULL:
                stream = sinks.enter_context(open(os.devnull, "wb"))
            options[key] = stream
        try:
            process = start(command, **options)
        except BaseException:
            for pipe in pipes.values():
                pipe.close()
            raise

    data = {}

    def drain(key, pipe):
        with pipe:
            data[key] = pipe.read()

    readers = [threading.Thread(target=drain, args=pair) for pair in pipes.items()]
    try:
        for reader in readers:
            reader.start()
        try:
            code = process.wait(timeout)
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
            for reader in readers:
                reader.join()
    except subprocess.TimeoutExpired:
        raise subprocess.TimeoutExpired(command, timeout, data.get("stdout"), data.get("stderr")) from None
    finally:
        process.close()
    if text:
        data = {k: v.decode(encoding or "utf-8", errors or "strict").replace("\r\n", "\n")
                for k, v in data.items()}
    result = subprocess.CompletedProcess(command, code, **data)
    if check:
        result.check_returncode()
    return result


def call(command, **options):
    return run(command, **options).returncode


class _JobLimits(C.Structure):
    # JOBOBJECT_EXTENDED_LIMIT_INFORMATION. Only LimitFlags is set.
    _fields_ = [("times", C.c_int64 * 2), ("flags", W.DWORD),
                ("working_set", C.c_size_t * 2), ("process_count", W.DWORD),
                ("affinity", C.c_size_t), ("priority", W.DWORD), ("scheduling", W.DWORD),
                ("io", C.c_uint64 * 6), ("memory", C.c_size_t * 4)]


def supervise(command):
    """GDScript waits on this PID. Cancellation must also stop the actual renderer."""
    kernel = C.WinDLL("kernel32", use_last_error=True)
    kernel.CreateJobObjectW.restype = W.HANDLE
    kernel.SetInformationJobObject.argtypes = [W.HANDLE, C.c_int, C.c_void_p, W.DWORD]
    kernel.CloseHandle.argtypes = [W.HANDLE]
    job = kernel.CreateJobObjectW(None, None)
    if not job:
        raise C.WinError(C.get_last_error())
    try:
        limits = _JobLimits()
        limits.flags = 0x2000  # JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE
        if not kernel.SetInformationJobObject(job, 9, C.byref(limits), C.sizeof(limits)):
            raise C.WinError(C.get_last_error())
        with open(os.devnull, "wb") as null:
            child = start(command, isolated_render=True, job=job, stdout=sys.stdout or null,
                          stderr=subprocess.STDOUT)
            try:
                return child.wait()
            finally:
                child.close()
    finally:
        kernel.CloseHandle(job)


if __name__ == "__main__":
    if os.name != "nt" or len(sys.argv) < 3 or sys.argv[1] != "--child":
        raise SystemExit("Expected --child ENGINE [arguments] on Windows")
    raise SystemExit(supervise(sys.argv[2:]))
