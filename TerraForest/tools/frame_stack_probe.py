# SPDX-License-Identifier: 0BSD
"""Bounded, opt-in native stack sampling of this launcher's own Windows child."""
import ctypes
import json
import os
import subprocess
import threading
import time
from pathlib import Path

from bootstrap_native import CACHE, LOCK, ROOT, digest
from development_storage import admit


def build():
    source = ROOT/'tools/frame_stack_probe.cpp'
    signature = digest(source)
    base = ROOT/'.build/frame_stack_probe'
    folder = base/signature
    dll = folder/'probe.dll'
    receipt = folder/'build.json'
    if receipt.is_file() and dll.is_file():
        record = json.loads(receipt.read_text())
        if record['dll_sha256'] == digest(dll) and record['compiler_version'] == LOCK['zig']['version']:
            return dll
        raise ValueError('Stack probe build changed; preserve and inspect it')
    from maintain_homestead_captures import no_game_processes, owned_lease
    from retained_artifacts import Store, archive, retire
    no_game_processes()
    admission = admit(ROOT, report_bytes=512*1024, scratch_bytes=16*2**20, world_bytes=0)
    folder.mkdir(parents=True, exist_ok=True)
    zig_root = CACHE/('zig-'+LOCK['zig']['sha256'][:16])
    zig = next(zig_root.rglob('zig.exe'))  # Existing verified tool only; never install.
    verified = json.loads((zig_root/'.verified.json').read_text())
    if verified['sha256'] != LOCK['zig']['sha256']:
        raise ValueError('Unverified existing compiler')
    env = os.environ.copy()
    env['ZIG_GLOBAL_CACHE_DIR'] = str(CACHE/'zig-global-cache')
    env['ZIG_LOCAL_CACHE_DIR'] = str(ROOT/'.build/zig-local-cache')
    command = [str(zig), 'c++', '-target', 'x86_64-windows-gnu', '-std=c++17',
               '-O2', '-fno-exceptions', '-fno-sanitize=undefined', '-shared', str(source),
               '-ldbghelp', '-o', str(dll)]
    with (folder/'compile.log').open('w', encoding='utf-8') as output:
        result = subprocess.run(command, env=env, stdout=output, stderr=subprocess.STDOUT)
    record = dict(source_sha256=signature, command=command, admission=admission,
                  exit_code=result.returncode, compiler_version=LOCK['zig']['version'])
    if result.returncode == 0:
        record['dll_sha256'] = digest(dll)
    receipt.write_text(json.dumps(record, indent=2)+'\n')
    if result.returncode:
        raise RuntimeError('Probe compile failed: '+str(folder/'compile.log'))
    # Keep two ready hash-addressed builds; archive only verified owned outputs.
    older = sorted((p for p in base.glob('*/build.json') if p.parent != folder
                    and not (p.parent/'build.archive.json').exists()), key=lambda p:p.stat().st_mtime)
    with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
        for old in older[:-1]:
            data = json.loads(old.read_text())
            if data.get('exit_code') != 0 or (old.parent/'.retain').exists():
                continue
            binary = old.parent/'probe.dll'
            if digest(binary) != data['dll_sha256']:
                raise ValueError('Old probe build differs from receipt')
            store = Store(ROOT/'reports/retained_artifacts/chunks')
            members = [p.name for p in old.parent.iterdir() if p.is_file() and p.name != 'build.json']
            manifest = archive(old.parent, members, old.parent/'build.archive.json', store,
                               dict(kind='owned-stack-probe-build', receipt_sha256=digest(old)))
            retire(manifest, store, old.parent)
    return dll


def load(dll):
    library = ctypes.CDLL(str(dll))
    library.probe_owned.argtypes = [ctypes.c_ulong, ctypes.c_wchar_p]
    library.probe_owned.restype = ctypes.c_int
    library.probe_self_test.argtypes = [ctypes.c_wchar_p]
    library.probe_self_test.restype = ctypes.c_int
    return library


class Probe:
    def __init__(self, process, folder, dll):
        self.folder = folder
        self.library = load(dll)
        self.result = dict(pid=process.pid, dll_sha256=digest(dll), diagnostic=True)
        # QPC/perf_counter use the same Windows clock; the scene separately
        # brackets UTC reads for alignment to its own monotonic tick origin.
        before = time.perf_counter_ns()
        utc = time.time_ns()
        after = time.perf_counter_ns()
        self.result['clock'] = dict(qpc_before_ns=before, unix_ns=utc, qpc_after_ns=after)
        self.thread = threading.Thread(target=self._run, args=(process.pid,))
        self.thread.start()

    def _run(self, pid):
        self.result['exit_code'] = self.library.probe_owned(pid, str(self.folder))

    def close(self):
        stop = self.folder/'stack_stop.json'
        if not stop.exists():
            stop.write_text('{"reason":"owned process ended"}\n')
        self.thread.join()  # Never kill a sampler while it could own a suspension.
        trace = self.folder/'stacks.jsonl'
        if trace.is_file():
            self.result['trace_sha256'] = digest(trace)
            rows = [json.loads(line) for line in trace.read_bytes().splitlines()]
            samples = [row for row in rows if row['kind'] == 'sample']
            self.result['passed'] = (self.result.get('exit_code') == 0
                and not rows[0]['overflow'] and bool(samples)
                and all(not row['error'] for row in samples))
        else:
            self.result['passed'] = False
        return self.result
