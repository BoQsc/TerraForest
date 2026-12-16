# SPDX-License-Identifier: 0BSD
"""Offline packet accounting and decision tests. No project data or game required."""
import base64
import json
import unittest
import zlib

import analyze_pose_shape_transfer as t


def make_log(mode):
    rows,records = [],[]
    n = 0
    for i,ident in enumerate(t.fixed.IDS):
        count = 26 if ident==44 else 44
        bones = 11 if ident==44 else 14
        points = t.POINTS[ident]
        tag = dict(id=ident,index=(i+1)*96-1,bones=bones,points=points,segments=16 if i==0 else 32,
                   rig=dict(count=count,sha256=t.GEOMETRY[ident]),all='c'*64,hand_install_us=2,
                   install_us=5,activation_us=1,joints_us=1,slices=count+1)
        if mode=='B':
            tag['packet'] = [count,count,points,1,1]
        records.append(tag)
        for j in range(96):
            phase = {0:1,1:2,30:3,31:4,95:6}.get(j,5 if 32<=j<32+count else 0)
            n += bones if j==95 else 0
            rows.append((ident,phase,n,i+int(j==95)))
    rows += [(0,7,n,6)]*32
    raw = b''.join(t.PACK.pack(8+i,i,ident,phase,10,20,0,0,100,200,0,3,4,1,10,12,15,9,
                               bones,bones,active,0,0,2,0,1,1)
                   for i,(ident,phase,bones,active) in enumerate(rows))
    states = bytes(32*len(rows))
    data = raw+states
    batch = dict(first=8,mode=mode,records=records,free_cycles=1,free_qpc=1,free_cpu=0,
                 private_before=10,private_after=10,static_after=9)
    meta = dict(version=2,hz=10000000,workers=12,section=t.fixed.SECTION,width=27,phases=t.PHASES,
                length=len(data),peak=99,packages=[batch],motion=t.sha(states),sha256=t.sha(data))
    encoded = base64.b64encode(zlib.compress(data)).decode('ascii')
    chunks = [f'POSE_CHUNK {i} {encoded[i:i+8192]}' for i in range(0,len(encoded),8192)]
    return ('POSE_TRANSFER '+json.dumps(meta)+'\n'+'\n'.join(chunks)+'\nPOSE_TRANSFER_COMPLETE true\n').encode()


def measurements():
    return [dict(mode=mode,fit_cycles=8 if mode=='B' else 10,fit_qpc=98 if mode=='B' else 100,
                 active_qpc=110,paid_qpc=120,paid_cycles=15) for mode in t.ORDER]


class TestPoseTransfer(unittest.TestCase):
    def test_round_trip_and_charge(self):
        batches = [t.decode(make_log(mode),mode) for mode in t.ORDER]
        t.validate_equal(batches)
        r = t.totals(batches[3])
        self.assertEqual((r['observed_steps'],r['fits'],r['configurations']),(608,246,6))
        self.assertEqual((r['paid_qpc'],r['fit_cycles'],r['following_qpc']),(2580,4920,1800))
        self.assertEqual(r['paid_objects'],258*4)
        self.assertEqual(r['all_pool_cycles'],608*2)
        self.assertEqual(r['paid_qpc'],r['prep_qpc']+r['active_qpc'])
        self.assertEqual(r['paid_cycles'],r['fit_cycles']+r['pub_cycles']+r['prep_cycles'])

    def test_corrupt_log(self):
        raw = make_log('A')
        for bad in (raw.replace(b'POSE_CHUNK 0 ',b'POSE_CHUNK 1 '),
                    raw.replace(b'true',b'false'),raw.replace(b'"motion": "',b'"motion": "d'),
                    raw.replace(b'"hz": 10000000',b'"hz": 1000000')):
            with self.assertRaises(ValueError):
                t.decode(bad,'A')

    def test_reject_incomplete_or_duplicate_consumption(self):
        b = t.decode(make_log('B'),'B')
        b['records'][1]['packet'][0] -= 1
        with self.assertRaisesRegex(ValueError,'packet'):
            t.validate_batch(b,6)
        b['records'][1]['packet'][0] += 1
        b['records'][0]['rig']['sha256'] = 'f'*64
        with self.assertRaisesRegex(ValueError,'Geometry'):
            t.validate_batch(b,6)

    def test_reject_late_publication_and_skipped_work(self):
        for index in (0,30,31,32,95,607):
            b = t.decode(make_log('A'),'A')
            b['steps'][index] = b['steps'][index]._replace(phase=0)
            with self.assertRaises(ValueError):
                t.validate_batch(b,6)

    def test_detailed_shapes_and_motion_are_independent(self):
        a,b = (t.decode(make_log(mode),mode) for mode in 'AB')
        series = [a if label=='A' else b for label in t.ORDER]
        b['records'][0]['all'] = '9'*64
        with self.assertRaisesRegex(ValueError,'detailed'):
            t.validate_equal(series)
        b['records'][0]['all'] = a['records'][0]['all']
        b['motion'] = b'1'+b['motion'][1:]
        with self.assertRaisesRegex(ValueError,'Physical state'):
            t.validate_equal(series)

    def test_only_configuration_may_vary(self):
        a,b = (t.decode(make_log(mode),mode) for mode in 'AB')
        series = [a if label=='A' else b for label in t.ORDER]
        b['steps'][2] = b['steps'][2]._replace(phase=2)
        t.validate_equal(series)
        b['steps'][98] = b['steps'][98]._replace(awake=0)
        with self.assertRaisesRegex(ValueError,'physical work'):
            t.validate_equal(series)

    def test_both_strict_thresholds_and_reverse_order(self):
        rows = measurements()
        limits,pairs = t.compare(rows)
        self.assertEqual(limits,dict(fit_cycles=1,fit_qpc=1))
        self.assertTrue(all(p['clears'] for p in pairs))
        rows[4]['fit_cycles'] = 9
        self.assertEqual([p['clears'] for p in t.compare(rows)[1]],[True,False,True,True,True])
        rows[0]['fit_qpc'] -= 2
        self.assertFalse(any(p['clears'] for p in t.compare(rows)[1]))
        with self.assertRaises(ValueError):
            t.compare(rows[:-1])

    def test_require_exact_tables(self):
        text = '<!-- shapes:x -->\nvalue\n<!-- /shapes:x -->'
        t.check_document(text,{'x':'value'})
        for sample in (text+text,text.replace('value','old'),text[:-2]):
            with self.assertRaises(ValueError):
                t.check_document(sample,{'x':'value'})
