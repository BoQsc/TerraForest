# SPDX-License-Identifier: 0BSD
import copy
import json
from pathlib import Path
import tempfile
import unittest

from analyze_actor_intent import PASSES, TICKS, STATES, WIDTHS, compare, read, window


def sample(size, mode):
    counts = dict.fromkeys(STATES, 1)
    counts['idle'] += TICKS*size - len(STATES)
    result = dict(mode=mode, size=size, counts=counts, suspended=13*size//2,
                  peak=8000, digest='a'*64, status_us=[51]*TICKS, measurements=[])
    total = PASSES*TICKS
    for listeners in (0, 1, size):
        reports = (listeners if mode == 'rows' else size)*total
        result['measurements'].append(dict(
            observers=listeners, records=size*total, ticks=TICKS, passes=PASSES, reports=reports,
            input_bytes=184, decision_bytes=64, trace_bytes=184*size*TICKS, window_bytes=4096,
            tick_ns=[1800, 2000, 2200, 2800], elapsed_ns=[2000*TICKS]*PASSES,
            cpu_us=[0]*PASSES, cycles=[(400 if mode == 'rows' else 500)*TICKS]*PASSES))
    return result


def make(index, mode):
    return dict(name=str(index), mode=mode, ids=('engine', 'script', {}), private_peak=8096,
                start=index*2+1, end=index*2+2,
                groups={n: window(sample(n, mode), mode, n) for n in WIDTHS})


class IntentReplay(unittest.TestCase):
    def setUp(self):
        self.runs = [make(i, mode) for i, mode in enumerate(('full', 'full', 'full', 'rows'))]

    def test_exact_cost_and_granularity(self):
        group = compare(self.runs)['groups'][16]
        case = group['cases'][1]
        self.assertAlmostEqual(case['pair_cycles_saved_percent'][0], 20)
        self.assertEqual(case['samples'][3]['reports'], TICKS*PASSES)
        self.assertEqual(case['samples'][3]['records'], 16*TICKS*PASSES)
        self.assertEqual(case['samples'][3]['mean_us'], 2.)
        self.assertEqual(case['samples'][3]['tick_us'], [1.8, 2., 2.2, 2.8])
        self.assertEqual(group['cases'][0]['samples'][3]['cpu_us'], 0)
        self.assertEqual(compare(self.runs[:2])['groups'][6]['cases'][6]['pair_cycles_saved_percent'], [])

    def test_bad_order_or_duplicate(self):
        for bad in (self.runs[:1], self.runs[:-1], list(reversed(self.runs)),
                    [self.runs[0], self.runs[0]], self.runs[:2]+self.runs[2:][::-1]):
            with self.assertRaises(ValueError):
                compare(bad)
        self.runs[1]['start'] = 1.5
        with self.assertRaises(ValueError):
            compare(self.runs)

    def test_receipt_requires_the_real_owner_and_both_windows(self):
        args = ['--headless', '--temporary', 'res://tests/zombie_pressure.gd', '--crowd-steps',
                '--lab-runtime-watch', '--lab-exclusive-runtime', '--intent-lab', '--intent-mode=full']
        native = {n+'.windows.template_debug.x86_64.dll': 'b'*64 for n in ('tf_runtime', 'world_runtime')}
        receipt = dict(command=args, headless=True, persistent=False, packaged=False,
                       native_sha256=native, engine_sha256='e'*64, test_sha256='d'*64,
                       result=dict(private_desktop=True, diagnostics=[], exit_code=0, timed_out=False,
                                   passed=True, cancelled=False, engine_started_unix_s=1, engine_ended_unix_s=2,
                                   resources=dict(peak_private_commit_bytes=12345, exceeded=False, samples=4),
                                   runtime_slot=dict(exclusive=True, qualified=True, periodic_sampling=True)))
        with tempfile.TemporaryDirectory() as tmp:
            p = Path(tmp)
            lines = ['INTENT_WINDOW '+json.dumps(sample(n, 'full')) for n in WIDTHS]
            lines.append('CROWD_STEPS checks=2 failures=0')
            (p/'run.json').write_text(json.dumps(receipt))
            log = p/'console.log'
            log.write_text('\n'.join(lines))
            self.assertEqual(read(p)['private_peak'], 12345)
            for bad in (lines[1:], lines+[lines[0]], lines[:2]+['CROWD_STEPS checks=1 failures=0']):
                log.write_text('\n'.join(bad))
                with self.assertRaises(ValueError):
                    read(p)
            log.write_text('\n'.join(lines))
            del native['world_runtime.windows.template_debug.x86_64.dll']
            (p/'run.json').write_text(json.dumps(receipt))
            with self.assertRaises(ValueError):
                read(p)

    def test_changed_input_or_native(self):
        for field in ('digest', 'states', 'suspended', 'storage'):
            runs = copy.deepcopy(self.runs)
            runs[3]['groups'][16]['proof'][field] = 'other'
            with self.assertRaises(ValueError):
                compare(runs)
        self.runs[2]['ids'] = 'another'
        with self.assertRaises(ValueError):
            compare(self.runs)

    def test_incomplete_window(self):
        for k, bad in [('counts', {'idle': 6*TICKS}), ('size', 16), ('peak', 0),
                       ('suspended', 0), ('mode', 'full'), ('measurements', []), ('status_us', [])]:
            row = sample(6, 'rows')
            row[k] = bad
            with self.assertRaises(ValueError, msg=k):
                window(row, 'rows', 6)

    def test_inconsistent_counts_or_missing_work(self):
        for k, bad in [('cycles', [0]*PASSES), ('cpu_us', [1]),
                       ('tick_ns', [10, 0, 20, 200]), ('tick_ns', [9000]*4),
                       ('tick_ns', [0, 0, 0, 9999999]), ('elapsed_ns', [False]*PASSES),
                       ('observers', 6), ('records', 3), ('reports', TICKS*PASSES*6),
                       ('trace_bytes', 1), ('window_bytes', 1), ('passes', 0), ('input_bytes', 65)]:
            row = sample(6, 'rows')
            row['measurements'][1][k] = bad
            with self.assertRaises(ValueError, msg=k):
                window(row, 'rows', 6)


if __name__ == '__main__':
    unittest.main()
