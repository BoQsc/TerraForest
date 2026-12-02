# SPDX-License-Identifier: 0BSD
"""Join bounded diagnostic stack samples to walking frames; never qualify FPS."""
import argparse
import bisect
import collections
import hashlib
import json
from pathlib import Path

from analyze_walking_performance import read_run, distribution
from retained_artifacts import Store, load_manifest


def owned_bytes(folder, name):
    path = folder/name
    if path.is_file():
        return path.read_bytes()
    manifest = load_manifest(folder/'homestead.archive.json')
    if Path(manifest['source_root']).resolve() != folder.resolve():
        raise ValueError('Cold capture ownership mismatch')
    entry = next(row for row in manifest['files'] if row['path'] == name)
    store = Store(Path(__file__).resolve().parents[1]/'reports/retained_artifacts/chunks')
    data = b''.join(store.get(key) for key in entry['chunks'])
    if len(data) != entry['bytes'] or hashlib.sha256(data).hexdigest() != entry['sha256']:
        raise ValueError('Cold stack capture byte/hash mismatch')
    return data


def clock_mapping(anchor, clock):
    # Godot's UTC value can be quantized to milliseconds. Keep a conservative
    # 1 ms margin in addition to the measured clock-read brackets. This is not
    # proof against an external wall-clock adjustment between the two anchors.
    offset = ((anchor['ticks_before']+anchor['ticks_after'])/2
              +(clock['unix_ns']/1000-anchor['unix_us'])
              -(clock['qpc_before_ns']+clock['qpc_after_ns'])/2000)
    uncertainty = (1000+(anchor['ticks_after']-anchor['ticks_before'])/2
                   +(clock['qpc_after_ns']-clock['qpc_before_ns'])/2000)
    return offset, uncertainty


def analyze_stacks(folder):
    receipt = json.loads((folder/'run.json').read_text())
    observer = receipt['result']['process_observer']
    raw = owned_bytes(folder, 'stacks.jsonl')
    if len(raw) > 8*2**20:
        raise ValueError('Stack capture exceeds bound')
    expected = observer.get('trace_sha256')
    if expected and hashlib.sha256(raw).hexdigest() != expected:
        raise ValueError('Stack trace digest mismatch')
    data = [json.loads(line) for line in raw.splitlines()]
    header = data[0]
    samples = [row for row in data if row['kind'] == 'sample']
    symbols = {row['pc']: row for row in data if row['kind'] == 'symbol'}
    anchor = json.loads(owned_bytes(folder, 'stack_start.json'))
    if header['pid'] != observer['pid'] or anchor['pid'] != observer['pid']:
        raise ValueError('Stack/clock process mismatch')
    offset, uncertainty = clock_mapping(anchor, observer['clock'])
    meta, packed = read_run(folder)
    rows = [dict(zip(meta['columns'], row)) for row in packed]
    ends = [meta['start_ticks_us']+row['end_us'] for row in rows]
    by_frame = collections.defaultdict(list)
    counts = collections.Counter()
    def name(pc):
        symbol = symbols[pc]
        # A stripped engine can resolve every address to an unrelated export
        # tens of MiB away. Such a result is NOT a function identification.
        suffix = (symbol['symbol']+'+'+hex(symbol['displacement'])
                  if symbol['symbol'] and symbol['displacement'] < 4096
                  else '+'+symbol['rva'])
        return symbol['module']+'!'+suffix
    for sample in samples:
        tick = sample['qpc']*1e6/header['frequency']+offset
        index = bisect.bisect_left(ends, tick)
        if index == len(rows):
            continue
        row = rows[index]
        start = ends[index]-row['frame_ms']*1000
        if tick < start:
            continue
        process = start+row['before_process_ms']*1000
        draw = ends[index]-row['draw_ms']*1000
        phase = 'draw' if tick >= draw else 'process' if tick >= process else 'before_process'
        ambiguous = min(abs(tick-boundary) for boundary in (start,process,draw,ends[index])) <= uncertainty
        stack = [name(pc) for pc in sample['pc']]
        if stack:
            counts[(phase if not ambiguous else 'boundary_uncertain', stack[0])] += 1
        by_frame[int(row['frame'])].append(dict(phase=phase, boundary_uncertain=ambiguous,
            at_ms=(tick-start)/1000, hold_us=sample['hold_us'], error=sample['error'], stack=stack))
    worst = sorted(rows,key=lambda row:row['frame_ms'],reverse=True)[:24]
    result = dict(schema=1, diagnostic=True, save_sha256=meta['save_sha256'],
        scope='Statistical CPU snapshots, not inclusive operation durations or proof of a bottleneck. Decoding is outside the route in the deferred sampler. Export names with large displacement are unresolved. UTC alignment assumes no intervening wall-clock adjustment.',
        source_unchanged=receipt.get('source_unchanged'), engine_passed=receipt['result']['passed'],
        hash_verified=bool(expected), samples=len(samples), overflow=header['overflow'],
        errors=sum(bool(s['error']) for s in samples), clock_uncertainty_us=uncertainty,
        hold_us=distribution([s['hold_us'] for s in samples]),
        decode_us=distribution([s['unwind_us'] for s in samples]),
        depth=distribution([len(s['pc']) for s in samples]),
        top=[dict(phase=k[0], location=k[1], samples=v) for k,v in counts.most_common(24)],
        worst_frames=[dict({k:row[k] for k in ('frame','frame_ms','before_process_ms','process_to_draw_ms','draw_ms')},
                           samples=by_frame[int(row['frame'])]) for row in worst])
    return result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('folder', type=Path)
    args = parser.parse_args()
    result = analyze_stacks(args.folder)
    (args.folder/'stack_analysis.json').write_text(json.dumps(result, indent=2)+'\n')
    print(json.dumps({key:result[key] for key in ('samples','errors','hold_us','clock_uncertainty_us')}))
