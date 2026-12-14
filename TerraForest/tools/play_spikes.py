# SPDX-License-Identifier: 0BSD
"""Launch Last World with full draw cadence recording, or inspect a live/closed run."""
import argparse
from collections import Counter, deque, namedtuple
from datetime import datetime, timezone
import heapq
import json
import math
from pathlib import Path
import re
import struct
import subprocess

from development_storage import admit
from maintain_performance_artifacts import ROOT, no_game_processes, owned_lease
from play_checkpoint import revision_metadata
from retained_artifacts import Store, archive, confined, digest, ordinary_ancestors, retire
from runtime_slot import RuntimeSlot


BASE = ROOT / 'reports/play_spikes'
DRIVER = 'res://tests/play_spikes.gd'
ROW = struct.Struct('<iiQ20i')
Frame = namedtuple('Frame', 'draw process us flags cap vsync x z before callbacks tail render physics steps '
                            'stage stage_us gpu kcycles calls pipelines residents observer setup')
STATES = ['browser', 'loading', 'entry', 'menu', 'inventory', 'background', 'exit']
MARK = 256
LIMIT = 524288
STAMP = re.compile(r'[0-9]{8}T[0-9]{12}Z')


def read(path):
    return json.loads(path.read_text(encoding='utf-8'))


def command(folder):
    return [str(ROOT / 'TerraForest.exe'), '--path', str(ROOT), '--script', DRIVER, '--',
            '--continue-last', '--play-spikes-run=' + folder.name]


def old_runs(base):
    """Only retire this launcher's closed, matching receipts, never other reports or worlds."""
    ready = []
    for path in sorted(base.glob('*/run.json')):
        folder = path.parent
        if not STAMP.fullmatch(folder.name) or not (folder / 'frames.bin').exists():
            continue
        if any((folder / pin).exists() for pin in ('.retain', 'RETAIN_READY')):
            continue
        run = read(confined(path, base))
        if run.get('command') != command(folder) or not isinstance(run.get('exit_code'), int):
            continue
        capture = read(confined(folder / 'capture.json', base))
        if run.get('pid') == capture.get('pid') and capture.get('format') == 1:
            ready.append(folder)
    return ready[:-2]


def retain():
    selected = old_runs(BASE)
    if not selected:
        return
    no_game_processes()
    admit(ROOT, report_bytes=64 * 1024 * len(selected), world_bytes=0)
    area = ROOT / 'reports/retained_artifacts'
    ordinary_ancestors(area)
    area.mkdir(exist_ok=True)
    with owned_lease(area / 'writer', ROOT):
        store = Store(area / 'chunks')
        for folder in selected:
            no_game_processes()
            if any((folder / pin).exists() for pin in ('.retain', 'RETAIN_READY')):
                continue
            members = [name for name in ('frames.bin', 'stages.jsonl') if (folder / name).is_file()]
            record = archive(folder, members, folder / 'frames.archive.json', store,
                             dict(kind='last-world-cadence', run_sha256=digest(folder / 'run.json')))
            retire(record, store, folder)


def launch():
    no_game_processes()
    ordinary_ancestors(BASE)
    retain()
    with RuntimeSlot(ROOT, exclusive=True, timeout=0) as slot:
        storage = admit(ROOT, report_bytes=LIMIT * ROW.size + 2**20, world_bytes=0)
        folder = BASE / datetime.now(timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
        cmd = command(folder)
        inputs = [ROOT / 'tests/play_spikes.gd', ROOT / 'tools/play_frame_recorder.gd',
                  ROOT / 'tools/play_spikes.py', ROOT / 'TerraForest.exe', *sorted(ROOT.glob('addons/*/bin/*.dll'))]
        run = dict(command=cmd, development_storage=storage, **revision_metadata(),
                   sha256={str(p.relative_to(ROOT)): digest(p) for p in inputs})
        no_game_processes()
        folder.mkdir(parents=True)
        receipt = folder / 'run.json'
        receipt.write_text(json.dumps(run, indent=2), encoding='utf-8')
        process = slot.launch(subprocess.Popen, cmd, cwd=ROOT, stdout=subprocess.DEVNULL, stderr=subprocess.STDOUT)
        run['pid'] = process.pid
        print(folder, 'pid', process.pid, flush=True)
        run['exit_code'] = process.wait()
    run['runtime'] = slot.stats
    receipt.write_text(json.dumps(run, indent=2), encoding='utf-8')
    if (folder / 'frames.bin').exists():
        print(json.dumps(report(folder), indent=2))
    retain()
    return run['exit_code']


def phase(frame):
    if not frame.flags & 127:
        return 'play'
    return '+'.join(name for i, name in enumerate(STATES) if frame.flags & (1 << i)) or 'play'


def detail(prev, frame, labels, state):
    stage = labels[frame.stage] if 0 <= frame.stage < len(labels) else 'unknown'
    return dict(draw=frame.draw, process=frame.process, at_s=frame.us / 1e6, ms=(frame.us - prev.us) / 1000, state=state,
                xz=[frame.x / 100, frame.z / 100], flags=frame.flags, cap=frame.cap, vsync=frame.vsync,
                before_us=frame.before, physics_us=frame.physics, steps=frame.steps, process_us=frame.callbacks,
                tail_us=frame.tail, draw_us=frame.render, setup_us=frame.setup, delayed_gpu_us=frame.gpu,
                main_kcycles=frame.kcycles, stage=stage, stage_us=frame.stage_us, calls=frame.calls,
                new_pipelines=frame.pipelines - prev.pipelines, residents=frame.residents, observer_us=frame.observer)


def window_detail(data, end, total):
    """Revisit just the worst contiguous 60, without averaging across a pause."""
    chunk = memoryview(data)[(end-59)*ROW.size:(end+1)*ROW.size]
    frames = [Frame(*values) for values in ROW.iter_unpack(chunk)]
    first, last = frames[0], frames[-1]
    def mean(name):
        samples = [getattr(row, name) for row in frames]
        return round(sum(samples)/len(samples), 1) if min(samples) >= 0 else None
    return dict(fps=round(60e6 / total, 2), end_draw=last.draw, end_s=last.us/1e6,
                from_xz=[first.x/100, first.z/100], to_xz=[last.x/100, last.z/100],
                residents=[min(f.residents for f in frames), max(f.residents for f in frames)],
                draw_calls_mean=mean('calls'), mean_us=dict(before=mean('before'), physics=mean('physics'),
                process=mean('callbacks'), tail=mean('tail'), draw=mean('render'), delayed_gpu=mean('gpu')))


def report(folder, top=5, emit=None, since=0):
    if (folder / 'frames.archive.json').exists():
        raise ValueError('Cold capture. Restore frames.archive.json to a new inspection directory first.')
    meta = read(folder / 'capture.json')
    if (meta['format'], meta['words'] * 4) != (1, ROW.size):
        raise ValueError('Unknown frame format')
    done = read(folder / 'done.json') if (folder / 'done.json').exists() else {}
    data = (folder / 'frames.bin').read_bytes()
    count, partial = divmod(len(data), ROW.size)
    if count > meta['limit'] or not count:
        raise ValueError('Invalid row count')
    names = (folder / 'stages.jsonl').read_bytes().split(b'\n')
    labels = [json.loads(line) for line in names[:-1]]
    previous = None
    durations, overhead, peaks, markers = [], [], [], []
    modes, states = Counter(), Counter()
    window = deque()
    total = slowest = missing = resets = repeats = incomplete_phases = 0
    worst_end = None
    worst_by_state = {}
    for index, values in enumerate(ROW.iter_unpack(memoryview(data)[:count * ROW.size])):
        prev, frame = previous, Frame(*values)
        previous = frame
        if prev is None:
            continue
        dt = frame.us - prev.us
        if dt <= 0:
            raise ValueError('Non-monotonic draw clock')
        # A forced loading redraw emits another post-draw with the same
        # Engine.get_frames_drawn() value. Preserve its time and actual state.
        advance = frame.draw - prev.draw
        missing += max(0, advance - 1)
        resets += int(advance < 0)
        repeats += int(advance == 0)
        if frame.draw < since:
            continue
        state = phase(frame)
        if advance > 1 or advance < 0:
            state = 'draw_gap'
        elif state != phase(prev) or (prev.cap, prev.vsync) != (frame.cap, frame.vsync):
            state = 'transition'
        states[state] += 1
        worst_by_state[state] = max(worst_by_state.get(state, 0), dt)
        if emit is not None:
            emit(dt, state, prev, frame, labels)
        if frame.flags & MARK:
            markers.append(frame.draw)
        if state != 'play':
            window.clear()
            total = 0
            continue
        modes[f'cap={frame.cap} vsync={frame.vsync}'] += 1
        durations.append(dt)
        overhead.append(frame.observer)
        if frame.before < 0 or frame.before + frame.callbacks + frame.tail + frame.render != dt:
            incomplete_phases += 1
        if top and (len(peaks) < top or dt > peaks[0][0]):
            # A redraw can repeat the draw ID and duration. The row index is
            # unique, so ties never fall through to comparing dictionaries.
            heapq.heappush(peaks, (dt, index, detail(prev, frame, labels, state)))
            if len(peaks) > top:
                heapq.heappop(peaks)
        window.append(dt)
        total += dt
        if len(window) > 60:
            total -= window.popleft()
        if len(window) == 60 and total > slowest:
            slowest = total
            worst_end = index
    complete = (done.get('saved') == done.get('observed') == count and not done.get('reason') and
                not partial and not missing and not resets)
    result = dict(path=str(folder), meta=meta, done=done or 'live or interrupted', complete=complete,
                  rows=count, partial_bytes=partial, missing_draws=missing, draw_resets=resets,
                  repeated_draw_ids=repeats, intervals=states, worst_ms_by_state={k:t/1000 for k,t in worst_by_state.items()},
                  play_modes=modes, marker_draws=markers, incomplete_play_phases=incomplete_phases)
    if durations:
        durations.sort()
        overhead.sort()
        n = len(durations)
        result['play'] = dict(fps=round(n * 1e6 / sum(durations), 3),
            ms={str(p): durations[math.ceil(n*p/100)-1]/1000 for p in (50, 95, 99, 100)},
            over_61_budget=sum(t*61 > 1000000 for t in durations), over_61_reserve=sum(t*61 > 800000 for t in durations),
            over_60_budget=sum(t*60 > 1000000 for t in durations),
            over_ms={str(p): sum(t > p*1000 for t in durations) for p in (20, 25, 50, 100)},
            over_two_60hz_periods=sum(t*60 > 2000000 for t in durations),
            slowest_60=window_detail(data, worst_end, slowest) if worst_end is not None else None,
            observer_us_p99=overhead[math.ceil(n*.99)-1], observer_us_max=overhead[-1],
            worst=[row for _, _, row in sorted(peaks, reverse=True)])
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('action', choices=['launch', 'report', 'frames'])
    parser.add_argument('folder', type=Path, nargs='?')
    parser.add_argument('--top', type=int, default=5)
    parser.add_argument('--since', type=int, default=0, help='First draw number to include')
    parser.add_argument('--over-ms', type=float, default=0, help='For frames, print every matching interval as JSON lines')
    parser.add_argument('--play-only', action='store_true')
    args = parser.parse_args()
    if args.action == 'launch':
        return launch()
    folder = args.folder or max((p.parent for p in BASE.glob('*/capture.json')), default=None)
    if folder is None or not (folder / 'frames.bin').exists() and not (folder / 'frames.archive.json').exists():
        parser.error('No recorded pages yet')

    def emit(dt, state, prev, frame, labels):
        if dt > args.over_ms*1000 and (not args.play_only or state == 'play'):
            print(json.dumps(detail(prev, frame, labels, state)))

    summary = report(folder, max(0, args.top), emit if args.action == 'frames' else None, args.since)
    if args.action == 'report':
        print(json.dumps(summary, indent=2))


if __name__ == '__main__':
    raise SystemExit(main())
