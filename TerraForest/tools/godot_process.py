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


def _pipe(child, parent, key, text, encoding, errors):
    """Only the child's end is inherited. Never attach a console input handle."""
    read, write = os.pipe()
    incoming = key == "stdin"
    local, remote = (write, read) if incoming else (read, write)
    other = child.enter_context(os.fdopen(remote, "rb" if incoming else "wb"))
    if text:
        stream = os.fdopen(local, "w" if incoming else "r", encoding=encoding or "utf-8", errors=errors)
    else:
        stream = os.fdopen(local, "wb" if incoming else "rb")
    parent.enter_context(stream)
    return stream, other


def start(command, *, isolated_render=None, **options):
    """Use a private desktop for every unattended Windows child, including headless."""
    _environment(options)
    if os.name != "nt":
        if isolated_render:
            raise OSError("Isolated rendered checks currently require Windows")
        return subprocess.Popen(command, **options)
    if isolated_render is False and render_isolation(command):
        # Only an explicitly attended rendered session can use the input desktop.
        return subprocess.Popen(command, **options)
    options.setdefault("cwd", os.getcwd())
    if "stdout" in options and isolated_render:
        options.setdefault("stderr", subprocess.STDOUT)
    encoding = options.pop("encoding", None)
    errors = options.pop("errors", None)
    text = options.pop("text", False) or encoding or errors
    streams = {}
    with ExitStack() as parent, ExitStack() as child:
        for key in ("stdin", "stdout", "stderr"):
            stream = options.get(key, None if key == "stdin" else getattr(sys, key))
            if stream == subprocess.PIPE:
                streams[key], stream = _pipe(child, parent, key, text, encoding, errors)
            elif stream is None or stream == subprocess.DEVNULL:
                stream = child.enter_context(open(os.devnull, "rb" if key == "stdin" else "wb"))
            elif key == "stdin":
                raise ValueError("Automated checks accept only a private stdin pipe or DEVNULL")
            options[key] = stream
        process = isolated.IsolatedRenderProcess(command, **options)
        for key, stream in streams.items():
            setattr(process, key, stream)
        parent.pop_all()  # Process owns only the parent's pipe ends.
        return process


def run(command, *, timeout=None, check=False, **options):
    """Blocking check with separate pipe capture, text decoding and timeout diagnostics."""
    if os.name != "nt":
        return subprocess.run(command, timeout=timeout, check=check, **options)
    if options.get("isolated_render") is False:
        raise ValueError("Blocking automation requires a private desktop")
    capture = options.pop("capture_output", False)
    encoding = options.pop("encoding", None)
    errors = options.pop("errors", None)
    text = options.pop("text", False) or encoding or errors
    if capture:
        if "stdout" in options or "stderr" in options:
            raise ValueError("capture_output cannot be combined with stdout or stderr")
        options.update(stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    payload = options.pop("input", None)
    if payload is not None:
        if options.get("stdin") is not None:
            raise ValueError("input cannot be combined with stdin")
        options["stdin"] = subprocess.PIPE
        if text:
            payload = payload.encode(encoding or "utf-8", errors or "strict")
    process = start(command, **options)
    data = {}

    def drain(key, pipe):
        with pipe:
            data[key] = pipe.read()

    def feed():
        try:
            with process.stdin as pipe:
                if payload is not None:
                    pipe.write(payload)
        except BrokenPipeError:
            pass  # The child exited before consuming all scripted commands.

    workers = [threading.Thread(target=drain, args=(key, getattr(process, key)))
               for key in ("stdout", "stderr") if getattr(process, key) is not None]
    if process.stdin is not None:
        workers.append(threading.Thread(target=feed))
    try:
        for worker in workers:
            worker.start()
        try:
            code = process.wait(timeout)
        finally:
            if process.poll() is None:
                process.kill()
                process.wait()
            for worker in workers:
                worker.join()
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
