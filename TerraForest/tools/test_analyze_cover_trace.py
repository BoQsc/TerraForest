# SPDX-License-Identifier: 0BSD
import base64
import hashlib
import unittest
import zlib
from unittest.mock import patch

import analyze_cover_trace as trace


def native(**values):
    row = dict.fromkeys(trace.FIELDS, 0)
    row.update(processed=511, frame=100, process_us=900, select_us=450)
    row.update(values)
    return row


def packed(rows):
    raw = b''.join(trace.ROW.pack(*(row[k] for k in trace.FIELDS)) for row in rows)
    return dict(columns=trace.FIELDS, count=len(rows), reuse=False, sha256=hashlib.sha256(raw).hexdigest(),
                i32le_zlib=base64.b64encode(zlib.compress(raw)).decode())


def frame():
    return dict(frame=100, steps=1, elapsed=17000, segments=dict(process_callbacks=1100, draw=9000))


class CoverTrace(unittest.TestCase):
    def test_schedule_frequency_and_nested_costs(self):
        samples = [native(frame=i,dispatch_us=s,elapsed=18001,draw_us=8000,steps=1)
                   for i,s in enumerate([1100,0,500,700])]
        samples[2]['steps']=2
        samples[3]['elapsed']=18000
        stages = {'LOD schedule/cut/evict':1.1,'LOD requests':.9,'LOD coverage':.12}
        details = [dict(frame=0,stages_ms=stages),dict(frame=1,stages_ms={})]
        result = trace.schedule_cost(samples,details)
        self.assertEqual((2300,700,1100),(result['total_us'],result['median_us'],result['p95_us']))
        self.assertEqual((2,1),(result['single_over_10_before_draw'],result['scheduled_on_single_over_10']))
        self.assertEqual(1100,result['slow_frames']['total_us'])
        self.assertIsNone(trace.schedule_cost(samples[1:2],details[1:])['median_us'])
        for key in ('LOD eviction','LOD schedule/cut/evict'):
            with self.assertRaises(ValueError):
                trace.schedule_cost(samples,[dict(frame=0,stages_ms={**stages,key:.23})])

    def test_free_callback_window_moves_and_retains_first_tie(self):
        samples = [dict(frame=i, elapsed=15000, process_us=5000) for i in range(62)]
        samples[0].update(elapsed=20000, process_us=14000)
        samples[60].update(elapsed=20000, process_us=0)
        self.assertIsNone(trace.free_window(samples[:59], ('process_us',)))
        window = trace.free_window(samples, ('process_us',))
        self.assertEqual((window['first'], window['last']), (1, 60))
        self.assertAlmostEqual(window['fps'], 60_000_000 / 610000)
        self.assertEqual((window['misses'], window['over_design']), (1, 1))

    def test_only_disjoint_work_counts(self):
        samples = [native(receive_us=1000, staging_us=999, attach_us=999, cover_publish_us=2000),
                   native(process_us=1000, dispatch_us=1000)]
        for r in samples:
            r.update(elapsed=18000)
        self.assertEqual([g['frames'] for g in trace.overlap(samples)], [0, 1, 1, 0, 0])
        with self.assertRaisesRegex(ValueError, 'process callbacks'):
            trace.validate(native(receive_us=201), frame(), False)

    def test_strict_packet(self):
        rows = [native(), native(frame=101)]
        control = packed(rows)
        self.assertEqual(trace.unpack(control, 2), rows)
        for override in (dict(count=3), dict(reuse=1), dict(columns=trace.FIELDS[::-1]),
                         dict(sha256='0'*64), dict(i32le_zlib=control['i32le_zlib'][:-4]),
                         dict(i32le_zlib=base64.b64encode(base64.b64decode(control['i32le_zlib'])+b'x').decode())):
            with self.assertRaises((ValueError,zlib.error)):
                trace.unpack(dict(control, **override), 2)
        with self.assertRaises(ValueError):
            trace.unpack(dict(control, count=1), 1)

    def test_owner_masks_and_output_counts(self):
        trace.validate(native(selected=3, stable=1, awaiting=2, uploaded=2, uploads=2, bytes=192,
                              scanned=1, rebuilt=2, detail_changed=3, mesh_writes=2,
                              rebuild_pages=16, scan_pages=45), frame(), False)
        for changes in (dict(selected=512), dict(processed=510), dict(duplicates=1),
                        dict(frame=99), dict(prior_dirty=-1), dict(selected=3, motion=4),
                        dict(selected=3, awaiting=2, stable=2), dict(uploads=1),
                        dict(uploads=1, uploaded=3, bytes=128), dict(scanned=1, rebuilt=1),
                        dict(mesh_writes=1, detail_changed=1), dict(shadow_writes=4),
                        dict(selected=1, reused=1), dict(uploads=1, uploaded=1, bytes=65),
                        dict(groups=1, in_range=3), dict(process_us=400), dict(process_us=1101)):
            with self.subTest(changes=changes), self.assertRaises(ValueError):
                trace.validate(native(**changes), frame(), False)

    def test_simultaneous_updates_and_bounds(self):
        rows = [native(selected=127, reused=7, rebuilt=3, uploaded=1, uploads=1, bytes=64),
                native(selected=3), native()]
        for r in rows:
            trace.validate(r, frame(), True)
            r.update(elapsed=17000, callbacks_us=1100, draw_us=9000)
        result = trace.metrics(rows)
        self.assertEqual(result['simultaneous']['frames'], 1)
        self.assertEqual(result['partial']['frames'], 1)
        self.assertEqual(result['no_selection']['frames'], 1)
        self.assertEqual(result['per_selection']['without_output_change'], 8)
        self.assertEqual(result['per_selection']['reused_then_rebuilt'], 2)
        self.assertEqual(result['all']['misses'], 3)
        self.assertEqual(result['all']['free_callbacks_misses'], 0)
        self.assertEqual(result['changed']['frames'], 1)
        self.assertEqual(result['unchanged']['frames'], 2)
        self.assertIsNone(trace.summarize([]))

    @patch.object(trace, 'slowest_60', return_value={})
    @patch.object(trace, 'split', return_value=frame())
    @patch.object(trace, 'analyze', return_value=dict(valid=True, over_61fps_budget=1))
    def test_match_detailed_snapshots(self, *_):
        batch = dict(process_us=100, selection_us=50, upload_us=0, cleanup_us=0)
        detail = dict(frame=100, frame_ms=17., cover_batches=[dict(batch) for _ in range(9)])
        meta = dict(cover_trace=packed([native()]), diagnostic=True, columns=[], physics_frames=1,
                    sprint_jump=True, pacing='uncapped', worst_frame_details=[detail],
                    presentation=dict(renderer='forward_plus', isolated_desktop=True))
        frames, _ = trace.reconcile(meta, [()])
        self.assertEqual(frames[0]['elapsed'], 17000)
        meta['cover_trace'] = packed([native(selected=3, limit_mask=2, candidates=4, blocked=1)])
        meta['cover_order'] = dict(mode=2, fit=1, fallback=1, diverged=False)
        trace.reconcile(meta, [()])
        for override in (dict(mode=3), dict(diverged=True), dict(fit=2, fallback=0), dict(fit=2)):
            with self.assertRaisesRegex(ValueError, 'Ordered admissions'):
                trace.reconcile(dict(meta, cover_order=dict(meta['cover_order'], **override)), [()])
        detail['cover_batches'][1]['selection_us'] = 51
        with self.assertRaisesRegex(ValueError, 'timing differs'):
            trace.reconcile(meta, [()])
        detail['cover_batches'].pop()
        with self.assertRaisesRegex(ValueError, 'cover set'):
            trace.reconcile(meta, [()])


if __name__ == '__main__':
    unittest.main()
