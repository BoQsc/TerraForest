# SPDX-License-Identifier: 0BSD
import base64
import unittest
from unittest.mock import patch
import zlib

import analyze_m2_integration as m


class CostTests(unittest.TestCase):
    def test_deadline_is_inclusive_and_unrounded(self):
        d = m.deadlines(enumerate((30000, 30001, 30002, 29999, 30001)))
        self.assertEqual((d['count'], d['first'], d['key'], d['over'], d['margin'], d['longest']),
                         (5, 1, 2, 3, -2, 2))
        self.assertEqual(m.qpc(3000.1), m.LIMIT + 1)
        self.assertRaises(ValueError, m.qpc, 3000.04)

    def test_percentiles_keep_cold_step(self):
        d = m.deadlines(enumerate(range(100, 0, -1)))
        self.assertEqual((d['p95'], d['p99'], d['peak'], d['longest'], d['first']), (95, 99, 100, 0, None))
        self.assertRaises(ValueError, m.deadlines, [])
        self.assertRaises(ValueError, m.deadlines, [(1, -3)])

    def test_free_actors_keeps_model_probes_other_and_tail(self):
        parts = (9000, 0, 0, 0, 0, 0, 1000, 1000, 10000, 18000)
        row = m.design.Step('2170', 11000, 28000, 1000, 10, parts, catch_up=True).validate(40010)
        data = m.route_budget([row])
        self.assertEqual(data['charged']['margin'], -10010)
        self.assertEqual(data['free_actors']['margin'], -10)
        self.assertEqual(data['tail']['margin'], 2000)
        self.assertEqual(data['catchup'], 1)
        self.assertRaises(ValueError, m.route_budget, [m.design.Step('missing', 0, 0, 0, 0)])

    def test_owner_costs_keep_nested_intervals_separate(self):
        row = dict(index=0, step=3600, service=200, lifetime=50, host=150, callbacks=2000,
                   intent_us=600, move_us=600, anim_us=250, scene=400, delete=200,
                   defer=100, timers=100, server=600, action='tick', corpse=0)
        costs = m.owner_gaps({'fixed': [row]})
        self.assertEqual(costs['intent_us']['left'], 0)
        self.assertEqual(costs['scene']['total'], 6000)
        self.assertEqual(costs['delete']['left'], 1)
        self.assertEqual(costs['callbacks']['location'], 'fixed/0')
        self.assertRaises(ValueError, m.owner_gaps, {'fixed': [row | dict(step=50)]})

    def test_timing_never_hides_a_different_output(self):
        self.assertIsNone(m.first_difference([1, 2], [1, 2]))
        self.assertEqual(m.first_difference([0, 1], [1, 1]), 0)
        self.assertRaises(ValueError, m.first_difference, [1, 2], [1])

    def test_first_activation_nested_costs(self):
        shapes = {str(i): dict(total_us=110, install_us=100, points=500) for i in range(12)}
        for side in ('LeftHand', 'RightHand'):
            shapes[side] = dict(total_us=300, install_us=250, groups=16, points=1000)
        shapes['Head'] = dict(total_us=2250, install_us=2000, points=170)
        timing = dict(staged=False, slices=0, bodies=15, shapes=shapes, total_us=4800, activation_us=500,
                      shape_fit_us=4200, constraints_capture_us=100, constraints_restore_us=300,
                      pose_transfer_us=50, simulator_start_us=50)
        sample = dict(through=[50000])
        result = m.first_cost(timing, sample, 10000000)
        self.assertEqual((result['install'], result['hand'], result['total']), (3700, 500, 4800))
        self.assertRaises(ValueError, m.first_cost, timing, dict(through=[47000]), 10000000)
        self.assertRaises(ValueError, m.first_cost, timing | dict(total_us=4810), sample, 10000000)

    def test_contact_sequence_and_world_type(self):
        full = dict(contacts=3, pre=1, post=2, transfer=[30], start=[34], through=[500, 120],
                    states=['a' * 64] * 48, snapshots='3' * 64)
        candidate = full | dict(states=full['states'][:4] + ['b' * 64] * 44)
        self.assertEqual(m.contact(candidate, full, full, 10000000)['divergence'], 4)
        for change in (dict(states=['b' * 64] * 48), dict(states=full['states'][:-1]),
                       dict(contacts=0), dict(snapshots='0' * 64), dict(transfer=[35])):
            self.assertRaises(ValueError, m.contact, full | change, full, full, 10000000)


class OwnerTests(unittest.TestCase):
    def setUp(self):
        self.packet = dict(v=1, owned=True, invalid=4, admissions=173, trailing=24, trailing_hash='f' * 64,
                           worlds=[[31, 31, 25, 6, 0, 0, 31, 31, 12192, 12192, 992, 137856, 53344, 8238,
                                    0, 19, 0, 0, 0],
                                   [121, 121, 49, 0, 0, 72, 49, 121, 8376, 8376, 672, 95616, 34948, 5954,
                                    0, 13, 0, 0, 0],
                                   [18, 18, 12, 6, 0, 0, 18, 18, 3600, 3600, 300, 39600, 14210, 2490,
                                    0, 18, 0, 0, 0]]
                           + [[1, 1, 1, 0, 1, 0, 1, 1, 0, 0, 0, 0, 0, 0, 0, 1, 0, 0, 0]] * 3)

    def test_all_generations_closed(self):
        m.verify_worlds(self.packet, 'B', self.packet)
        for field in (1, 5, 7, 8, 9, 15, 16, 17, 18):
            with self.subTest(field=field):
                self.packet['worlds'][1][field] += 1
                self.assertRaises(ValueError, m.verify_worlds, self.packet, 'B', self.packet)
                self.packet['worlds'][1][field] -= 1

    def test_cannot_drop_final_notification(self):
        for change in (dict(trailing=23), dict(trailing_hash='e' * 64), dict(worlds=[]), dict(invalid=3)):
            self.assertRaises(ValueError, m.verify_worlds, self.packet | change, 'B', self.packet)

    @patch.dict(m.fixed.LENGTHS, fixed=1, ordinary=1)
    def test_progress_chunk_integrity_and_alignment(self):
        raw = b''.join(m.PROGRESS.pack(n, 0, 6, 0, -1, -1, 0, 0, 0) for n in (0, 1))
        packet = dict(length=len(raw), service_hash=m.owner.digest(raw))
        encoded = base64.b64encode(zlib.compress(raw)).decode()
        rows = {k: [dict(active=6, action='publish', corpse=40, remaining=0)] for k in ('fixed', 'ordinary')}
        lines = ['M2_SERVICE 0 ' + encoded[:8], 'M2_SERVICE 8 ' + encoded[8:]]
        self.assertEqual(m.decode_progress(lines, packet, rows)['ordinary'][0][:2], (1, 0))
        self.assertRaises(ValueError, m.decode_progress, lines[::-1], packet, rows)
        self.assertRaises(ValueError, m.decode_progress, lines, packet | dict(service_hash='f' * 64), rows)
        rows['ordinary'][0]['active'] = 5
        self.assertRaises(ValueError, m.decode_progress, lines, packet, rows)

    def test_report_tables_unique_and_exact(self):
        doc = '<!-- combined:sample -->\n5\n<!-- /combined:sample -->'
        m.verify_document(doc, dict(sample='5'))
        self.assertRaises(ValueError, m.verify_document, doc + doc, dict(sample='5'))
        self.assertRaises(ValueError, m.verify_document, doc, dict(sample='4'))


if __name__ == '__main__':
    unittest.main()
