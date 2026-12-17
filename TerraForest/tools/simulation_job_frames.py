# SPDX-License-Identifier: 0BSD
"""Read only local lab frame messages. No shell, debugger commands, network binding or object decoding."""
import base64
import hashlib
import json
from math import isfinite
import zlib

LIMIT = 4098


def job_values(frame):
    if len(frame) < 8 or type(frame[6]) is not int or not 0 <= frame[6] <= 16:
        raise ValueError('Bad server frame')
    jobs = []
    pos = 7
    for _ in range(frame[6]):
        name, size = frame[pos:pos+2]
        pos += 2
        if type(size) is not int or size < 0 or size % 2 or pos+size >= len(frame):
            raise ValueError('Bad server function count')
        if name == 'physics_3d':
            for index in range(pos, pos+size, 2):
                key, duration = frame[index:index+2]
                if (type(key) is not str or not key or len(key) > 96 or type(duration) is not float
                        or not isfinite(duration) or not 0 <= duration <= 60):
                    raise ValueError('Bad physics job data')
                jobs.append((key, round(duration*1e6)))
        pos += size
    if type(frame[pos]) is not int or frame[pos] != len(frame)-pos-1:
        raise ValueError('Truncated profiler frame')
    return jobs


class JobFrames:
    def __init__(self):
        self.rows = []
        self.pending = []
        self.frames = 0
        self.maximum = 0
        self.window = None

    def consume(self, message, data):
        if message == 'tfstep:flush':
            if len(self.pending) >= 16 or len(data) != 2 or any(type(n) is not int or n < 0 for n in data):
                raise ValueError('Invalid flush marker')
            self.pending.append(data)
        elif message == 'tfstep:range':
            if (self.window or len(data) != 2 or any(type(n) is not int for n in data)
                    or not 0 < data[0] <= data[1] < data[0]+4096):
                raise ValueError('Missing or repeated simulation window')
            self.window = data
        elif message == 'servers:profile_total':
            if not self.window or any(flush-1 <= self.window[1] for _, flush in self.pending):
                raise ValueError('Profiler closed before measured work drained')
            self.pending.clear()
        elif message == 'servers:profile_frame':
            jobs = job_values(data)
            self.frames += 1
            if not self.pending:
                if jobs:
                    raise ValueError('Jolt timings without a flush marker')
                return
            count = len(self.pending)
            self.maximum = max(self.maximum, count)
            if not jobs or len(jobs) % count or len(self.rows)+count > LIMIT:
                raise ValueError(f'Expected complete 3D job sets, received {len(jobs)} for {count} ticks')
            width = len(jobs)//count
            names = [name for name, _ in jobs[:width]]
            if width > 64 or len(set(names)) != width:
                raise ValueError('Duplicate or excessive job names')
            for i, (frame, flush) in enumerate(self.pending):
                group = jobs[i*width:(i+1)*width]
                if ([name for name, _ in group] != names or frame != self.pending[0][0]
                        or (self.rows and self.rows[-1][0]+1 != flush-1)):
                    raise ValueError('Ambiguous multi-step server frame')
                self.rows.append([flush-1, frame, data[0], dict(group)])
            self.pending.clear()

    def report(self):
        if self.pending or not self.rows or not self.window:
            raise ValueError('Missing profiler flushes')
        first, last = self.window
        self.rows = [row for row in self.rows if first <= row[0] <= last]
        if [row[0] for row in self.rows] != list(range(first, last+1)):
            raise ValueError('Missing measured Jolt timings')
        names = sorted({key for row in self.rows for key in row[3]})
        if len(names) > 64:
            raise ValueError('Excessive Jolt job names')
        table = [[tick, frame, emitted, *[items.get(key, 0) for key in names]]
                 for tick, frame, emitted, items in self.rows]
        raw = json.dumps(table, separators=(',', ':')).encode('ascii')
        block = zlib.compress(raw)
        if len(raw) > 3*2**20 or len(block) > 384*1024:
            raise ValueError('Simulation job data exceeded bounds')
        return dict(frames=self.frames, ticks=len(table), maximum_flushes=self.maximum,
                    first=table[0][0], last=table[-1][0], names=names,
                    sha256=hashlib.sha256(raw).hexdigest(),
                    zlib_base64=base64.b64encode(block).decode('ascii'))
