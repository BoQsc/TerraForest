# SPDX-License-Identifier: 0BSD
import json
from pathlib import Path
import tempfile
import unittest

from play_spikes import Frame, ROW, command, old_runs, report
from run_godot_check import planned_report_bytes


class PlaySpikesTest(unittest.TestCase):
    def setUp(self):
        area = tempfile.TemporaryDirectory()
        self.addCleanup(area.cleanup)
        self.path = Path(area.name)
        (self.path/'capture.json').write_text('{"format":1,"words":24,"limit":8192}')
        (self.path/'stages.jsonl').write_text('""\n"fixture"\n')
        self.frame = Frame(*([0]*23))._replace(us=2**32-50, cap=60, vsync=1)
        self.rows = [ROW.pack(*self.frame)]

    def add(self, dt, skip=0, flags=0):
        self.frame = self.frame._replace(draw=self.frame.draw+1+skip, us=self.frame.us+dt, flags=flags,
                                         callbacks=dt, stage=1, stage_us=dt-2)
        self.rows.append(ROW.pack(*self.frame))

    def result(self, **kw):
        (self.path/'frames.bin').write_bytes(b''.join(self.rows))
        return report(self.path, **kw)

    def test_deadlines_and_adjacent_hitches(self):
        for dt in (13114, 13115, 16393, 16394, 16666, 16667, 33333, 33334, 51000):
            self.add(dt, flags=256 if dt == 33334 else 0)
        (self.path/'done.json').write_text('{"observed":10,"saved":10,"reason":""}')
        printed = []
        summary = self.result(emit=lambda dt, *_: printed.append(dt))
        self.assertTrue(summary['complete'])
        self.assertEqual(len(printed), 9)
        self.assertEqual(summary['marker_draws'], [8])
        play = summary['play']
        self.assertEqual(play['over_61_budget'], 6)
        self.assertEqual(play['over_61_reserve'], 8)
        self.assertEqual(play['over_60_budget'], 4)
        self.assertEqual(play['over_two_60hz_periods'], 2)
        self.assertEqual(play['over_ms']['50'], 1)
        self.assertEqual([x['draw'] for x in play['worst'][:3]], [9, 8, 7])
        self.assertEqual(play['worst'][0]['stage'], 'fixture')

    def test_transitions_do_not_join_windows_or_hide_hitches(self):
        for _ in range(40): self.add(16000)
        for flags in (32, 32, 8, 8, 0): self.add(500000, flags=flags)
        for _ in range(40): self.add(16000)
        result = self.result()
        self.assertEqual(result['intervals'], dict(play=80, transition=3, background=1, menu=1))
        self.assertIsNone(result['play']['slowest_60'])
        self.assertEqual(result['play']['ms']['100'], 16)
        for _ in range(20): self.add(20000, flags=128)
        self.assertEqual(self.result()['play']['slowest_60']['fps'], 57.69)
        self.assertEqual(self.result(since=100)['intervals']['play'], 6)

    def test_truncation_and_gaps_are_incomplete(self):
        self.add(50000, skip=2)
        self.rows.append(b'x')
        result = self.result()
        self.assertFalse(result['complete'])
        self.assertEqual(result['missing_draws'], 2)
        self.assertEqual(result['partial_bytes'], 1)
        self.assertNotIn('play', result)
        self.rows.pop()
        self.add(0)
        with self.assertRaises(ValueError): self.result()

    def test_equal_duration_redraws_keep_both_samples(self):
        self.add(33334)
        self.add(33334, skip=-1, flags=256)
        result = self.result(top=2)
        self.assertEqual(result['repeated_draw_ids'], 1)
        self.assertEqual(result['intervals']['play'], 2)
        worst = result['play']['worst']
        self.assertEqual([(row['draw'], row['flags']) for row in worst], [(1, 256), (1, 0)])
        self.assertGreater(worst[0]['at_s'], worst[1]['at_s'])

    def test_extra_loading_draws_do_not_count_as_lost_gameplay(self):
        self.add(10000, flags=2)
        self.add(50000, skip=-1, flags=2)
        self.add(30000)
        self.add(16000)
        (self.path/'done.json').write_text('{"observed":5,"saved":5,"reason":""}')
        result = self.result()
        self.assertTrue(result['complete'])
        self.assertEqual(result['repeated_draw_ids'], 1)
        self.assertEqual(result['intervals'], dict(play=1, transition=2, loading=1))
        self.assertEqual(result['worst_ms_by_state']['loading'], 50)
        self.assertEqual(result['play']['ms']['100'], 16)
        (self.path/'done.json').write_text('{"observed":5,"saved":5,"reason":"row limit"}')
        self.assertFalse(self.result()['complete'])

    def test_only_completed_owned_unpinned_captures_age_out(self):
        candidates = []
        for i in range(7):
            folder = self.path / f'20261214T12000000000{i}Z'
            candidates.append(folder)
            folder.mkdir()
            receipt = dict(command=command(folder), pid=55, exit_code=0)
            if i == 0: (folder/'.retain').touch()
            if i == 1: (folder/'RETAIN_READY').touch()
            if i == 2: del receipt['exit_code']
            if i == 3: receipt['command'][-1] += 'other'
            (folder/'run.json').write_text(json.dumps(receipt))
            (folder/'capture.json').write_text('{"pid":55,"format":1}')
            (folder/'frames.bin').touch()
        self.assertEqual(old_runs(self.path), [candidates[4]])
        self.assertEqual(planned_report_bytes(['res://tests/play_spikes.gd','--temporary']), 2*2**20)
