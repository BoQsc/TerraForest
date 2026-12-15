# SPDX-License-Identifier: 0BSD
import unittest

from analyze_turn_markers import join_markers, summary, timing_changes


class MarkerJoin(unittest.TestCase):
    def setUp(self):
        self.rows = [[i, 7, 20*(i+1)*1000, 20, 4, 3, 13, 3, 2, 1, 1] for i in range(8)]
        turns = [[i, 100+i, 300, True, 4, 500, 8000+20000*i, 15000+20000*i, 12400000]
                 for i in range(7)]
        self.meta = dict(columns='frame phase end_us frame_ms before_process_ms process_to_draw_ms '
                         'draw_ms physics_callbacks_ms process_callbacks_ms after_process_ms physics_steps'.split(),
                         phases=[{}]*7 + [dict(first=0)], start_ticks_us=0,
                         render_marker_stats=dict(repeated=0, reversed=0, truncated=0),
                         turn_markers=dict(overflow=0, rows=turns),
                         late_render_matches=dict(overflow=0, columns='process_frame device_frame begin_cpu_us '
                                                  'end_cpu_us gpu_span_ns after'.split(),
                                                  rows=[r[:2]+r[6:]+['Depth'] for r in turns]))

    def test_exact_host_accounting_and_missing_end(self):
        frames, missing = join_markers(self.meta, self.rows)
        self.assertEqual([dict(frame=7, dt=20000, late=True)], missing)
        f = frames[0]
        self.assertEqual(20000, sum(f[k] for k in ('pre', 'before', 'gap', 'lights', 'other', 'tail')))
        self.assertEqual(6200, f['other'])
        s = summary(frames)
        self.assertEqual(7, s['late'])
        self.assertEqual(0, s['gpu_late'])
        self.assertEqual(7, s['stages']['lights']['still_late'])
        self.assertEqual(0, s['stages']['tail']['still_late'])
        self.assertIsNone(s['changes']['offsets'][1]['tail_r'])

    def test_conflicting_duration_or_device(self):
        for col in (1, 2, 3, 4):
            row = self.meta['late_render_matches']['rows'][2]
            row[col] += 1
            with self.assertRaisesRegex(ValueError, 'disagree'):
                join_markers(self.meta, self.rows)
            row[col] -= 1

    def test_reject_gap_and_ambiguous_light_accounting(self):
        row = self.meta['turn_markers']['rows'][2]
        for col, value in [(0, 4), (1, 101), (3, False), (4, 3), (5, 6800), (6, 46000), (8, 0)]:
            old, row[col] = row[col], value
            with self.assertRaisesRegex(ValueError, 'mismatch'):
                join_markers(self.meta, self.rows)
            row[col] = old

    def test_reject_overflow_or_two_missing(self):
        turns = self.meta['turn_markers']
        turns['overflow'] = 1
        with self.assertRaises(ValueError):
            join_markers(self.meta, self.rows)
        turns['overflow'] = 0
        turns['rows'].pop()
        with self.assertRaises(ValueError):
            join_markers(self.meta, self.rows)


class HostChanges(unittest.TestCase):
    def test_offsets_use_same_pairs_and_stay_inside_turn(self):
        group = []
        for phase in (7, 8):
            prior = 0
            for i, t in enumerate([8, 4, 5, 1, 6, 3, 7, 5, 9, 6]):
                group.append(dict(phase=phase, steps=2 if i == 6 else 1, dt=11000+prior, tail=prior,
                                  inside=5500, gpu_ns=t*1000))
                prior = t
        s = timing_changes(group)
        self.assertEqual(8, s['pairs'])
        self.assertEqual(0, s['offsets'][1]['median_error_us'])
        self.assertEqual(1, s['offsets'][1]['tail_r'])
        for i in (-1, 0, 2):
            self.assertGreater(s['offsets'][i]['median_error_us'], 0)
        with self.assertRaises(ValueError):
            timing_changes(group[:5])
