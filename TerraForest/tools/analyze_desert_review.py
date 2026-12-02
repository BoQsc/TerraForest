# SPDX-License-Identifier: 0BSD
"""Summarize bounded desert review telemetry without rewriting its evidence."""
import argparse
import json
import math
from pathlib import Path
import statistics


def percentile(values, fraction):
    ordered = sorted(values)
    return ordered[min(len(ordered)-1, math.ceil(fraction*len(ordered))-1)]


def summarize(windows):
    frames = [frame for window in windows for frame in window['frames']]
    if not frames: return {}
    result = {'frames': len(frames)}
    for column, name in enumerate(('cadence_ms', 'gpu_ms', 'render_cpu_ms', 'draw_calls', 'native_process_us', 'native_upload_us')):
        values = [frame[column] for frame in frames]
        result[name] = {'p50': statistics.median(values), 'p95': percentile(values, .95),
                        'p99': percentile(values, .99), 'worst': max(values)}
    result['critical_frames'] = sum(frame[0] > 1000/61 for frame in frames)
    result['residency'] = windows[-1]['after']
    for name in ('prepare_us', 'publish_us', 'settle_us'):
        values = [window[name] for window in windows if name in window]
        if values: result[name] = {'median': statistics.median(values), 'maximum': max(values)}
    return result


def analyze(data):
    windows = data['windows']
    result = {'hardware': data['hardware'], 'first_use': data['first_use'], 'cases': [],
              'acceptance': 'Unqualified for automatic scatter, whole-game performance and human visual approval'}
    controls = [w for w in windows if w['label'] == 'control_repeatability']
    if controls:
        result['control_median_ranges'] = {name: [min(values), max(values)] for index, name in ((0, 'cadence_ms'), (1, 'gpu_ms'))
                                          for values in [[statistics.median(frame[index] for frame in w['frames']) for w in controls]]}
    for count in (0, 32, 128):
        selected = [w for w in windows if w['count_per_species'] == count]
        direct = [w for w in selected if w['label'] == 'direct']
        pack = [w for w in selected if w['label'] == 'pack']
        if not direct: continue
        comparison = {}
        for column, name in ((0, 'cadence_ms'), (1, 'gpu_ms'), (4, 'native_process_us')):
            differences = []
            for repeat in range(5):
                reference = next(w for w in direct if w['repeat'] == repeat)
                candidate = next(w for w in pack if w['repeat'] == repeat)
                differences.append(statistics.median(f[column] for f in candidate['frames'])-statistics.median(f[column] for f in reference['frames']))
            mean = statistics.mean(differences)
            radius = 2.776445*statistics.stdev(differences)/math.sqrt(5)
            low, high = mean-radius, mean+radius
            comparison[name] = {'paired_median_deltas': differences, 'mean_delta': mean,
                                't_interval_95': [low, high],
                                'finding': 'repeatable regression signal' if low > 0 else 'lower in fixture' if high < 0 else 'inconclusive'}
        result['cases'].append({'total_instances': count*3, 'direct': summarize(direct), 'pack': summarize(pack), 'comparison': comparison})
    result['streaming_motion'] = summarize([w for w in windows if w['label'] == 'streaming_motion'])
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('review', type=Path)
    args = parser.parse_args()
    print(json.dumps(analyze(json.loads(args.review.read_text(encoding='utf-8'))), indent=2))


if __name__ == '__main__': main()
