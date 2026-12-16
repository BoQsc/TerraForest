# SPDX-License-Identifier: 0BSD
import copy
import unittest
from unittest.mock import patch

import analyze_resident_collision as cold


def sample():
    state = [['actor','other','pose','reports'] for _ in range(160)]
    restored = dict(identity=7,save='saved',handoff='first',published=81,pending=79,
                    states=[['body','contacts'] for _ in range(12)])
    live = dict(events=[], contacts=8, slides=2, instances=40, ownership={}, states=state, restore=restored)
    packet = dict(events=[],owner={'last':310,'cold':4},sample={'geometry':{'points':30}},
                  pressure=[dict(name='full',geometry=[{'name':'shape'}],states=[['pose']])])
    return live,packet


class TestCold(unittest.TestCase):
    def test_exact_boundary_and_overlapping_cpu(self):
        cost = cold.totals([[30000,6,7,9,80000,1,3,4], [30001,10,9,16,60000,-1,5,0]], 10_000_000)
        self.assertEqual((cost['over_3_ms'], cost['maximum_ns'], cost['elapsed_ns']),
                         (1, 3_000_100, 6_000_100))
        self.assertEqual(cost['net_nodes_bytes_objects'], [0,8,4])
        self.assertEqual((cost['main_cycles'],cost['pool_cpu_100ns']), (16,140000))

    def test_missing_counters_or_samples(self):
        with self.assertRaises(ValueError):
            cold.totals([[1,-1,0,0,0]], 1)
        a,b = sample(),sample()
        b[0]['states'].pop()
        with self.assertRaises(ValueError):
            cold.compare(a,b)

    def test_delivery_is_separate_from_geometry_and_contacts(self):
        a,b = sample(),sample()
        self.assertEqual(cold.compare(a,b), {})
        b[0]['restore']['published'] += 1
        b[0]['restore']['states'][6][1] = 'order'
        b[0]['states'][112][2] = 'first'
        b[0]['states'][133][3] = 'wake'
        b[1]['pressure'][0]['geometry'][0]['name'] = 'another'
        b[1]['owner']['last'] += 1
        self.assertEqual(cold.compare(a,b), dict(restore_published=True,restore_contacts=[6],
                         solved=[112], ordered_contacts=[133], full_geometry=True))
        b[1]['owner']['cold'] -= 1
        self.assertTrue(cold.compare(a,b)['pressure_owner'])

    def test_no_control_selection(self):
        a,b = sample(),sample()
        a[0]['states'][134][3] = 'wake'
        with patch.object(cold, 'read', side_effect=[('pin',a),('pin',b),('pin',copy.deepcopy(b))]), \
             patch.object(cold, 'summarize', return_value={}):
            result = cold.analyze(['a','b','c'])
            self.assertTrue(result['unscored'])
            self.assertEqual(result['comparisons'], dict(A1_A2={'ordered_contacts':[134]},
                             A1_B={'ordered_contacts':[134]},A2_B={}))

    def test_worker_limit_and_cancellation(self):
        def counts(req, ready, fallback, stale, full, withdrawn):
            return dict(requests=req, prepared=ready, fallback=fallback, stale=stale, full=full,
                        withdrawn=withdrawn)

        shared = dict(lanes=3, peak=3, held=0, outstanding=0, in_flight=0, wrong_source=0, rejected=0)
        data = dict(main=dict(**shared, prepared=1, fallback=0, shapes=45, points=8100, bound=2,
                              queries=60, templates=1, joins=3, allocated=90, hand_nodes=32),
                    extra=dict(**shared, **counts(4,2,2,1,1,1), bound=6, high=2, queries=105,
                               joins=5, shapes=90, allocated=270, hand_nodes=64),
                    costs=[{'delivery':v} for v in [counts(2,2,0,0,0,0), counts(3,2,1,1,0,0),
                                                     counts(4,2,2,1,1,1)]],
                    sample={'geometry':{'points':8100}})
        cold.validate_delivery(data, 12)
        for key in ('peak', 'wrong_source', 'allocated', 'held', 'in_flight', 'withdrawn'):
            changed = copy.deepcopy(data)
            changed['extra'][key] += 1
            with self.assertRaises(ValueError):
                cold.validate_delivery(changed, 12)
        # Main-thread queries leave one geometry join per successful pose.
        current = copy.deepcopy(data)
        for label in ('main', 'extra'):
            row = current[label]
            del row['in_flight']
            row.update(physics_owner=True, rejected_threads=0, fitted_bodies=15*row['prepared'],
                       joins=row['prepared'])
        cold.validate_delivery(current, 12)
        for key in ('physics_owner', 'fitted_bodies', 'rejected_threads', 'joins', 'lanes'):
            changed = copy.deepcopy(current)
            changed['extra'][key] = False if key == 'physics_owner' else changed['extra'][key] + 1
            with self.assertRaises(ValueError):
                cold.validate_delivery(changed, 12)
        del current['main']['physics_owner']
        with self.assertRaisesRegex(ValueError, 'physics ownership'):
            cold.validate_delivery(current, 12)
        data['costs'][0], data['costs'][1] = data['costs'][1], data['costs'][0]
        with self.assertRaisesRegex(ValueError, 'fallback order'):
            cold.validate_delivery(data, 12)

    def test_document_uses_all_three_receipts_and_unrounded_costs(self):
        cost = cold.totals([[30001, 4, 5, 6, 7, 0, 100, 1]], 10_000_000)
        work = {k:cost for k in ('startup', 'admission', 'first', 'release', 'live', 'restore',
                                  'close', 'both_first', 'changed_first', 'full_first')}
        data = dict(ids=['run1','run2','run3'], comparisons={
            'A1_A2': {}, 'A1_B': {'solved': [111, 112], 'restore_pending': True},
            'A2_B': {'ordered_contacts': [130, 133]}}, series=[
            dict(work=work, process_peak_bytes=2048, engine_peak_bytes=512) for _ in range(3)])
        report = ('* A1 `run1`\n* A2 `run2`\n* B `run3`\n<!-- resident-collision -->\n' + cold.tables(data)
                  + '\n<!-- /resident-collision -->')
        cold.check_document(data, report)
        self.assertIn('111–112', report)
        self.assertIn('130, 133', report)
        for hidden in ('3.0001', 'run2', 'restore_pending', 'A1 / A2', '111–112'):
            with self.assertRaises(ValueError):
                cold.check_document(data, report.replace(hidden, 'changed'))

    def test_distinct_matching_inputs(self):
        with self.assertRaises(ValueError):
            cold.analyze(['one','one','two'])
        with patch.object(cold,'read',side_effect=[('v1',sample()),('v2',sample()),('v1',sample())]):
            with self.assertRaisesRegex(ValueError, 'Inputs differ'):
                cold.analyze(['a','b','c'])


if __name__ == '__main__':
    unittest.main()
