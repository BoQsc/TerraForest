# SPDX-License-Identifier: 0BSD
"""Read the pinned M2 engine observation format. No game, process or scheduler access."""
from array import array
from bisect import bisect_right
from collections import defaultdict, namedtuple
import hashlib
import struct
from typing import NamedTuple

from analyze_fixed_simulation import ROOT, require
from retained_artifacts import CHUNK_BYTES, Store, digest, load_manifest

MAGIC = 0x314B434F4C434654
LANES = 13
CONTROL = 0x80000000
LIMIT = 90 * 2**20
CLOCK = 10_000_000
HEADER = struct.Struct('<3Q28I')
TRIAL = struct.Struct('<5I')
FRAME = struct.Struct('<32I')
TICKET = struct.Struct('<38I')
SLICE = struct.Struct('<4IQ')
READ = struct.Struct('<IIHBB')
SWEEP = struct.Struct('<I' + 'IIHBB' * LANES)
FOOTER = struct.Struct('<Q')
PHASES = (
    'PhysLo PhysHi Sync3 Flush3 Sync2 Flush2 SceneIn PhysicsScript '
    'PhysicsSignal LateNodes Deferred Timers Transforms DeleteStart DeleteEnd SceneOut '
    'NavFlush EndSync3 Step3 Return3 Step2 Return2 Iteration EndLo '
    'EndHi ProcLo ProcHi ProcessScript ProcessSignal ProcessSignalDone'
).split()
MARKS = (
    'Born QueueCall Enqueued QueueReturn Dequeued AtWrapper Claim BodyDone '
    'Finished SignalBegin SignalEnd BeforeLock LockEnter LockExit AfterLock '
    'Released PoolDone Notify JoinBegin JoinEnd QuickReturn WaitBegin '
    'WaitEnd MainTry MainReturn DelayBegin DelayEnd'
).split()
TYPES = 'Space PreSolve Solve PostSolve Reclaim Barrier Acquire DeleteItem'.split()
STATES = {0: 'Initialized', 1: 'Ready', 2: 'Running', 3: 'Standby', 4: 'Terminated',
          5: 'Waiting', 6: 'Transition', 7: 'DeferredReady', 8: 'GateWait', 9: 'ProcessInSwap'}
Frame = namedtuple('Frame', ['tick', 'armed', *PHASES])
Job = namedtuple('Job', ['id', 'tick', 'name', 'dependencies', 'task', 'creator', 'submitter',
                         'pool_lane', 'winner', 'joiner', 'named_us', 'delay', *MARKS])
Span = namedtuple('Span', 'tick type first last argument')
Trial = namedtuple('Trial', 'busy end_busy sleep awake id')


class Reading(NamedTuple):
    end: int
    switches: int
    width: int
    state: int
    reason: int

    @property
    def start(self):
        return self.end - self.width

    def inside(self, first, last):
        return self.width < 65535 and first <= self.start and self.end <= last


def archived(folder, note, mode, identity):
    """Read verified chunks in place, never restore retained traces into the checkout."""
    manifest = folder / 'ownership.archive.json'
    require(digest(manifest) == note['manifest'] and 0 < note['bytes'] <= LIMIT,
            'Invalid ownership manifest or length')
    record = load_manifest(manifest)
    require(record['provenance'] == dict(kind='simulation-engine-ownership', receipt=folder.name,
                                         mode=mode, inputs=identity)
            and not record['directories'] and len(record['files']) == 1, 'Different archived source')
    item = record['files'][0]
    require(item['path'] == 'ownership.bin' and item['sha256'] == note['sha256']
            and item['bytes'] == note['bytes']
            and len(item['chunks']) == (item['bytes'] + CHUNK_BYTES - 1) // CHUNK_BYTES,
            'Wrong archived member')
    store = Store(ROOT / 'reports/retained_artifacts/chunks')
    data = bytearray()
    for key in item['chunks']:
        part = store.get(key)
        require(len(part) == min(CHUNK_BYTES, item['bytes'] - len(data)), 'Unexpected chunk length')
        data.extend(part)
    require(len(data) == item['bytes'] and hashlib.sha256(data).hexdigest() == item['sha256'],
            'Changed ownership data')
    return data


def tag(name):
    value = 2166136261
    for byte in name.encode('ascii'):
        value = (value ^ byte) * 16777619 & 0xFFFFFFFF
    return value


def ordered(sequence):
    return all(x <= y for x, y in zip(sequence, sequence[1:]))


def armed(mode, tick):
    return int(mode == 'C' or ((tick // 32) % 2 == 0) == (mode == 'A'))


def validate_job(j):
    """Keep independent partial orders. The barrier caller may win before enqueue."""
    require(j.Born and j.creator < LANES and j.winner < LANES and j.joiner < LANES
            and j.submitter < LANES and j.pool_lane < LANES, 'Unknown thread')
    require(ordered((j.Born, j.Claim, j.BodyDone)), 'Missing claim or reversed job')
    if j.task:
        require(j.task < 1048576 and j.pool_lane != 0
                and ordered((j.Born, j.QueueCall, j.Enqueued, j.QueueReturn))
                and ordered((j.Enqueued, j.Dequeued, j.AtWrapper, j.PoolDone))
                and (not j.winner or (j.winner == j.pool_lane and j.AtWrapper <= j.Claim)),
                'Task identity, order or claimant')
    else:
        require(not any((j.QueueCall, j.Enqueued, j.Dequeued, j.QueueReturn, j.AtWrapper,
                         j.PoolDone, j.pool_lane, j.winner, j.JoinBegin)), 'Task missing')
    if j.tick > CONTROL:
        require(j.name == tag('TFKnown') and j.winner and j.PoolDone >= j.BodyDone and
                not any((j.Finished, j.MainTry, j.BeforeLock, j.named_us, j.delay)),
                'Unexpected control task')
    else:
        require(j.Finished >= j.BodyDone and bool(j.SignalBegin) == bool(j.SignalEnd)
                and (not j.SignalEnd or j.Finished <= j.SignalBegin <= j.SignalEnd)
                and bool(j.MainTry) == bool(j.MainReturn)
                and (not j.MainTry or j.Born <= j.MainTry <= j.MainReturn), 'Bad Jolt order')
        last = j.SignalEnd or j.Finished
        if not j.winner:
            require(0 < j.MainTry <= j.Claim and last <= j.MainReturn, 'No barrier claim')
        if j.task:
            require(ordered((j.AtWrapper, j.BeforeLock, j.LockEnter, j.LockExit, j.AfterLock,
                             j.Released, j.PoolDone)) and (not j.winner or last <= j.BeforeLock)
                    and 10 * j.named_us <= j.BeforeLock - j.AtWrapper + 9,
                    'Invalid wrapper timing or lock')
    if j.JoinBegin:
        require(j.QueueReturn <= j.JoinBegin <= j.JoinEnd and j.PoolDone <= j.JoinEnd
                and bool(j.WaitBegin) == bool(j.WaitEnd) == bool(j.Notify)
                and not (j.QuickReturn and j.WaitBegin), 'Incomplete task join')
        if j.QuickReturn:
            require(max(j.PoolDone, j.JoinBegin) <= j.QuickReturn <= j.JoinEnd, 'Invalid quick join')
        elif j.WaitBegin:
            # Notification may happen after unlocking but before entering wait.
            require(not j.joiner and j.JoinBegin <= j.WaitBegin <= j.WaitEnd <= j.JoinEnd
                    and j.JoinBegin <= j.PoolDone <= j.Notify <= j.WaitEnd, 'Invalid semaphore join')
        else:
            require(j.joiner, 'Main join has no return path')
    else:
        require(not any((j.JoinEnd, j.Notify, j.WaitBegin, j.WaitEnd, j.QuickReturn, j.joiner)),
                'Join without a caller')
    require(0 <= j.delay <= 3 and bool(j.delay) == bool(j.DelayBegin) == bool(j.DelayEnd),
            'Missing or extra pulse')
    if j.delay:
        a, b = [(j.Claim, j.BodyDone), (j.BodyDone if j.winner else j.AtWrapper, j.BeforeLock),
                (j.LockEnter, j.LockExit)][j.delay-1]
        tick = 132 + 100 * (j.delay - 1)
        require(tick <= j.tick < tick + 14 and j.pool_lane and (j.delay != 1 or j.winner)
                and a <= j.DelayBegin < j.DelayEnd <= b, 'Misplaced calibration pulse')


class Trace:
    """Keep the big arrays packed. Index joins by their actual time, independently of job birth."""
    def __init__(self, raw, mode):
        require(mode in ('C', 'A', 'B') and HEADER.size + FOOTER.size <= len(raw) <= LIMIT,
                'Invalid clock length or mode')
        self.raw = raw
        self.mode = mode
        magic, self.origin, rate, version, label, nf, nj, ns, nr, nt, flags, clipped, slow, fast, n, *ids = (
            HEADER.unpack_from(raw))
        self.threads, self.pulses = tuple(ids[:LANES]), tuple(ids[LANES:])
        size = (HEADER.size + nt * TRIAL.size + nf * FRAME.size + nj * TICKET.size
                + ns * SLICE.size + nr * SWEEP.size + FOOTER.size)
        require(magic == MAGIC == FOOTER.unpack_from(raw, len(raw) - FOOTER.size)[0]
                and 0 < self.origin < 2**63 and rate == CLOCK and version == 1 and label == ord(mode)
                and 0 < nf <= 2200 and 0 < nj < 393216 and 0 < ns <= 131072 and 0 < nr <= 163840
                and nt == (3 if mode == 'C' else 0) and flags == clipped == 0
                and (slow, fast, n) == (1200, 240, LANES) and len(set(self.threads)) == n
                and min(self.threads) > 0 and size == len(raw), 'Incomplete, clipped or unsupported clock')
        self.counts = (nf, nj, ns, nr)
        pos = HEADER.size
        self.trials = [Trial(*TRIAL.unpack_from(raw, pos + i * TRIAL.size)) for i in range(nt)]
        pos += nt * TRIAL.size
        self.frames = {}
        last = 0
        for i in range(nf):
            f = Frame(*FRAME.unpack_from(raw, pos))
            pos += FRAME.size
            times = [t for t in f[2:] if t]
            require(f.tick == i + 1 and f.armed == armed(mode, f.tick) and last < f.PhysLo
                    and ordered(times), 'Bad frame order or sampling schedule')
            self.frames[f.tick] = f
            last = times[-1]
        self.first_job = pos
        self.by_tick = defaultdict(lambda: array('I'))
        self.joins = defaultdict(lambda: array('I'))
        self.late = defaultdict(lambda: array('I'))
        tasks = bytearray(1048576)
        pulses = [0, 0, 0]
        self.starts = [f.PhysLo for f in self.frames.values()]
        for i in range(1, nj + 1):
            j = self.job(i)
            validate_job(j)
            if j.task:
                require(not tasks[j.task], 'Reused worker pool task')
                tasks[j.task] = 1
            if i <= nt:
                require(self.trials[i-1].id == i and j.tick == CONTROL + i
                        and j.JoinEnd <= self.starts[0], 'Misaligned control job')
            else:
                require(j.tick in self.frames and self.at(j.Born) == j.tick, 'Unmatched job birth')
                if j.JoinBegin:
                    self.joins[self.at(j.JoinBegin)].append(i)
                # Account for wrappers that finish in a later frame, without changing their owner.
                end = self.at(max(j.PoolDone, j.BodyDone))
                for tick in range(j.tick + 1, end + 1):
                    self.late[tick].append(i)
            if j.delay:
                require(mode == 'C' and not pulses[j.delay-1], 'Duplicate or unexpected pulse')
                pulses[j.delay-1] = i
            self.by_tick[j.tick].append(i)
        require(tuple(pulses) == self.pulses and sum(map(bool, pulses)) == nt, 'Pulse count')
        pos += nj * TICKET.size
        self.spans = defaultdict(list)
        previous = 0
        for _ in range(ns):
            tick, kind, a, b, arg = SLICE.unpack_from(raw, pos)
            pos += SLICE.size
            require(kind < len(TYPES) and tick in self.frames and previous <= a <= b
                    and self.at(a) == self.at(b) == tick
                    and (arg > 0 if TYPES[kind] in ('DeleteItem', 'Acquire') else arg == 0),
                    'Bad span on main thread')
            previous = a
            self.spans[tick].append(Span(tick, TYPES[kind], a, b, arg))
        self.scans = defaultdict(lambda: array('I'))
        switches = [0] * LANES
        previous = 0
        for _ in range(nr):
            sweep = SWEEP.unpack_from(raw, pos)
            tick = sweep[0]
            if tick > CONTROL:
                require(1 <= tick - CONTROL <= nt, 'Unexpected control sweep')
                trial = self.trials[tick - CONTROL - 1]
                start, stop = trial.busy, self.job(trial.id).JoinEnd
            else:
                require(tick in self.frames and self.frames[tick].armed, 'Unscheduled sweep')
                frame = self.frames[tick]
                start, stop = frame.PhysLo, frame.ProcessSignal
            # Query windows are ordered below, so the two outside edges enclose all lanes.
            require(start <= sweep[1] - sweep[3] <= sweep[-5] <= stop,
                    'Scheduler sweep outside its clock window')
            self.scans[tick].append(pos + 4)
            require(len(self.scans[tick]) <= 2048, 'Sweep overflow')
            for lane in range(LANES):
                p = 1 + 5 * lane
                end, count, width, state, reason = sweep[p:p+5]
                require(previous <= end - width and switches[lane] <= count and state < 16
                        and (reason < 255 if state == 5 else reason == 255),
                        'Nonmonotone scheduler sample or unexpected state')
                switches[lane] = count
                previous = end
            pos += SWEEP.size
        require(pos + FOOTER.size == len(raw), 'Misaligned ownership payload')

    def at(self, stamp):
        return bisect_right(self.starts, stamp)

    def job(self, i):
        require(1 <= i <= self.counts[1], 'Unknown job')
        return Job(i, *TICKET.unpack_from(self.raw, self.first_job + (i-1) * TICKET.size))

    def jobs(self, tick):
        return [self.job(i) for i in self.by_tick.get(tick, ())]

    def joining(self, tick):
        return [self.job(i) for i in self.joins.get(tick, ())]

    def readings_in(self, tick, lane, start, stop):
        """Decode only this lane in the requested interval, retaining both query edges."""
        require(0 <= lane < LANES and start <= stop, 'Invalid scheduler reading window')
        indices = self.scans.get(tick, ())
        if not indices:
            return
        offset = lane * READ.size
        # The decoder already established monotone, nonoverlapping lookups.
        lo = bisect_right(indices, start-1, key=lambda p: READ.unpack_from(self.raw, p+offset)[0])
        for i in range(lo, len(indices)):
            s = READ.unpack_from(self.raw, indices[i]+offset)
            end, width = s[0], s[2]
            if end > stop:
                break
            if width < 65535 and start <= end-width:
                yield s

    def reads(self, tick, lane=0):
        require(0 <= lane < LANES, 'Unknown scheduler lane')
        return [Reading(*READ.unpack_from(self.raw, pos + lane * READ.size))
                for pos in self.scans.get(tick, ())]


def inside(samples, start, stop):
    """Exclude the whole read if its width is censored or either edge falls outside."""
    return [s for s in samples if s.inside(start, stop)]


class Sequence(NamedTuple):
    first: int
    last: int
    number: int
    state: int
    reason: int
    switches: int

    @property
    def length(self):
        return self.last - self.first


def sequences(samples):
    """Lengths separate equal observations, not inferred time in a state."""
    first = prev = None
    n = 0
    for s in samples:
        if s.width > 240 or (prev and (s.start - prev.start > 480 or
                (prev.switches, prev.state, prev.reason) != (s.switches, s.state, s.reason))):
            if n >= 2:
                yield Sequence(first.end, prev.start, n, first.state, first.reason, first.switches)
            first = prev = None
            n = 0
        if s.width <= 240:
            first = first or s
            prev = s
            n += 1
    if n >= 2:
        yield Sequence(first.end, prev.start, n, first.state, first.reason, first.switches)


def longest(samples, state):
    return max((s.length for s in sequences(samples) if s.state == state), default=0)
