# SPDX-License-Identifier: 0BSD
import base64
import copy
import math
import unittest
from unittest.mock import patch

import analyze_resident_recovery as recovery


def record(peer=2, x=1.0, shape=0):
    return recovery.ENTRY.pack(peer,shape,0,x,*([0.0]*17))


def encoded(group, n=15):
    return base64.b64encode(b''.join(
        recovery.HEADER.pack(b,len(group) if b == 0 else 0) +
        (b''.join(group) if b == 0 else b'') for b in range(n))).decode()


class Recovery(unittest.TestCase):
    def test_exact_multiplicity_and_zero_signs(self):
        a,b = record(),record(x=-0.0)
        c = record(x=0.0)
        self.assertNotEqual(b,c)
        result = recovery.decode(encoded([a,b,a,c]))
        self.assertEqual(result[0], (a,b,a,c))
        self.assertEqual(len(result), 15)

    def test_complete_comparison_is_not_a_capped_permutation(self):
        a,b,c = record(),record(x=1.5),record(shape=3)
        rows = [recovery.decode(encoded(v)) for v in
                ([a,b,a,b],[b,a,b,a],[a,b,b,c],[b,a,b,a,c])]
        self.assertEqual(recovery.compare_frames(rows[:1],rows[1:2])['reordered'], 1)
        changed = recovery.compare_frames(rows[:1],rows[2:3])
        self.assertEqual((changed['lost'],changed['added'],changed['different']), (1,1,1))
        expanded = recovery.compare_frames(rows[:1],rows[3:])
        self.assertEqual((expanded['expanded'],expanded['lost'],expanded['added']), (1,0,1))

    def test_reject_clipped_bad_or_nonfinite_input(self):
        raw = encoded([record()]*4)
        self.assertEqual(len(recovery.decode(raw, False)[0]),4)
        with self.assertRaises(ValueError):
            recovery.decode(encoded([record()]*5),False)
        for payload in (encoded([record()]*64), encoded([record(x=math.inf)]),
                        encoded([record(shape=-1)]), encoded([],14), raw[:-4],
                        base64.b64encode(recovery.HEADER.pack(4,-1)).decode()):
            with self.assertRaises(ValueError):
                recovery.decode(payload)

    def test_wake_requires_new_tick_and_ordered_packet(self):
        one,two = record(),record(peer=-1)
        observed = [recovery.decode(encoded([two,one])) for _ in range(6)]
        events = [[n,f,encoded([one,two])] for n,f in
                  [(5,False),(6,False),(6,True),(6,True),(6,True),(10,False)]]
        recovery.check_delivery(observed,events,2)
        for i,k,bad in ((3,0,8),(2,1,False),(5,0,6),(5,2,encoded([two,one])),
                        (1,2,encoded([one,one])),(5,2,encoded([one]))):
            damaged = copy.deepcopy(events)
            damaged[i][k] = bad
            with self.assertRaises(ValueError):
                recovery.check_delivery(observed,damaged,2)

    def test_mismatched_frames_and_body_order(self):
        seq = recovery.decode(encoded([]))
        with self.assertRaises(ValueError):
            recovery.compare_frames([seq],[dict(reversed(list(seq.items())))])
        with self.assertRaises(ValueError):
            recovery.compare_frames([seq],[])

    def test_ledger_rejects_repeated_grants_and_stale_generation(self):
        owner = dict(admitted=7,released=7,canceled=3,restored=2,active=0,fault=False)
        audit = dict(frames=54,paused=6,frozen=3,resumed=3,attached=2,retired=2,incomplete=0,maximum=43)
        extra = dict(owner=owner,physical=dict(removed=1,frozen=5,resumed=5,incomplete=0),
                     generations=[6,7,8],canceled=['withdrawn','stale admission'])
        p = dict(audit=audit,grants=[[3,1,'pose'],[4,2,'publish']],peak_contacts=43,integrity=extra)
        recovery.check_lifetime(p,4)
        for path,value in [(('audit','incomplete'),1),(('grants',1,0),3),
                           (('integrity','generations',2),6),(('integrity','owner','active'),1),
                           (('integrity','physical','removed'),0)]:
            data = copy.deepcopy(p)
            entry = data
            for key in path[:-1]:
                entry = entry[key]
            entry[path[-1]] = value
            with self.assertRaises(ValueError):
                recovery.check_lifetime(data,4)

    def test_report_capacity_tracks_shapes_and_whole_packet(self):
        rows = [[b, 16, 960] if b < 2 else [b, 1, 180] for b in range(15)]
        limits = recovery.report_limits(rows, 'B')
        self.assertEqual(sum(limits.values()),4260)
        self.assertEqual(len(recovery.decode(encoded([record()]*131),limits=limits)[0]),131)
        for i,k,value in ((0,0,2),(0,1,1),(3,2,64),(1,2,180)):
            wrong = copy.deepcopy(rows)
            wrong[i][k] = value
            with self.assertRaises(ValueError):
                recovery.report_limits(wrong,'W')
        def frame(counts):
            return base64.b64encode(b''.join(
                recovery.HEADER.pack(b,n) + record()*n for b,n in enumerate(counts + [0]*(15-len(counts)))))
        for counts in ([100,100,180], [960], [900,60], [899,62]):
            with self.assertRaises(ValueError):
                recovery.decode(frame(counts),limits=limits)
        self.assertEqual(len(recovery.decode(frame([900,59]),limits=limits)),15)

    def test_lost_or_duplicated_input_cannot_form_an_equivalent_packet(self):
        a,b = record(),record(peer=-2)
        raw = [recovery.decode(encoded([a,b,a])) for _ in range(5)]
        delivered = [[i+1, 1 <= i < 4, encoded([a,a,b])] for i in range(5)]
        for i in range(1,4):
            delivered[i][:2] = [1,True]
        recovery.check_delivery(raw,delivered,1)
        delivered[4][2] = encoded([a,b,b])
        with self.assertRaisesRegex(ValueError, 'multiplicity'):
            recovery.check_delivery(raw,delivered,1)

    def test_existing_hash_formats_keep_order_and_limited_fields(self):
        line = recovery.decode(encoded([record(),record(peer=-2,x=-0.0,shape=4)]))
        live = '804dd9b1037b59d6c4008afe0ff8eabae2fc62129e5b7883fadcaee9e6e61e07'
        restored = '26df932bc7336fecf80f25f4737c245606cf7cfef3e89992bcdd564f0877866b'
        data = dict(states=[None]*112 + [[None,None,None,live]],
                    restore={'states':[[None,restored]]})
        recovery.verify_fingerprints(data, ([line],[line]))
        other_peer = recovery.decode(encoded([record(peer=7),record(peer=-2,x=-0.0,shape=4)]))
        recovery.verify_fingerprints(data, ([other_peer],[other_peer]))
        self.assertEqual(recovery.compare_frames([line],[other_peer])['lost'],1)
        wrong = {**line, 0:tuple(reversed(line[0]))}
        for streams in (([wrong],[line]),([line],[wrong])):
            with self.assertRaisesRegex(ValueError,'original witness'):
                recovery.verify_fingerprints(data, streams)

    def test_intermediate_success_does_not_authorize_adoption(self):
        pair = dict(delivery_matches=True, phases_match=True, matching_packets=True,
                    original_live=[], original_restored=[], other_changes=[],
                    live=dict(changed=[]), restored=dict(changed=[]))
        results = {key: copy.deepcopy(pair) for key in
                   ('A1_A2','A1_B1','A1_B2','A2_B1','A2_B2','B1_B2')}
        costs = {key: dict(host_over_750=0,live_over=[],restore_over=[],integrity_over=[]) for key in ('B1','B2')}
        data = dict(comparisons=results, work=costs)
        self.assertEqual(recovery.parity_failures(data), [])
        results['A1_A2']['delivery_matches'] = False
        results['A2_B1']['phases_match'] = False
        results['A1_B2']['restored']['changed'] = [(1,2,'reordered',0,0)]
        costs['B2']['host_over_750'] = 1
        self.assertEqual(set(recovery.parity_failures(data)),
                         {'A1_A2/delivery_matches','A2_B1/phases_match','A1_B2/raw_restored','B2/host_over_750'})

    def test_published_tables_and_receipts_are_bound_to_the_complete_series(self):
        ids = [str(i) for i in range(6)]
        rows = [f'* {role} `{stamp}`' for role,stamp in zip(recovery.LABELS,ids,strict=True)]
        text = '\n'.join(['**Adoption blocked.**',*rows,'<!-- resident-recovery -->',
                          'values','<!-- /resident-recovery -->'])
        data = dict(ids=ids)
        with patch.object(recovery,'tables',return_value='values'), \
                patch.object(recovery,'parity_failures',return_value=['failed']):
            recovery.check_document(data,text)
            for changed in (text.replace('B2','W2'), text.replace('values','smaller'),
                            text.replace('blocked','ready'), text + '\n' + rows[1]):
                with self.assertRaises(ValueError):
                    recovery.check_document(data,changed)

    def test_incomplete_or_duplicate_capture_group_fails(self):
        with patch.object(recovery,'archive_entries',return_value=([1,2,3,4],{})):
            with self.assertRaises(ValueError):
                recovery.entries('owner')
        fake = dict(files=[],provenance=dict(owner='resident-recovery',scored=False,
                                             captures=[['a','r','c']]*2))
        with patch.object(recovery,'load_manifest',return_value=fake):
            with self.assertRaisesRegex(ValueError,'Duplicate'):
                recovery.entries('controls')
            fake['provenance']['captures'].pop()
            with self.assertRaisesRegex(ValueError,'Unknown receipt'):
                recovery.entries('controls')

    def test_controls_cannot_be_chosen_or_repeated(self):
        with self.assertRaises(ValueError):
            recovery.analyze([['A'],['W'],['B']])
        with patch.object(recovery,'reading',return_value=('pin',())):
            with self.assertRaisesRegex(ValueError, 'Duplicate'):
                recovery.analyze([['a']]*4)
        with patch.object(recovery,'reading',side_effect=[('pin',()),('drift',())]):
            with self.assertRaisesRegex(ValueError, 'Inputs'):
                recovery.analyze([['a'],['b'],['c'],['d']])


if __name__ == '__main__':
    unittest.main()
