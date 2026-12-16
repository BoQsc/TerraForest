# SPDX-License-Identifier: 0BSD
"""Offline regression tests. No engine process, external files or save needed."""
import base64
import copy
import hashlib
import json
import struct
import unittest
from unittest.mock import patch
import zlib

import analyze_rig_motion as m


def vector(x,y=0,z=0):
    return struct.pack('<3f',x,y,z).hex()


def actor(x=0):
    state = m.MOTION.pack(x,*([0]*41),1,1,0,0,.25,1).hex()
    hit = [-1,0,vector(0,1)+vector(x)+vector(0)]
    slides = [[vector(x)+vector(0),'00000000',[hit]]]
    return [state, slides, 'standing','chase','idle']


def records():
    rows = []
    for t in range(192,224):
        rows += [['loaded',t,0,'input',actor()[0],1/60],
                 ['loaded',t,0,'output',actor()[0],False],
                 ['loaded',t,-1,'global',0,1,2,4,2,vector(1)],
                 ['loaded',t,0,'close',*actor()]]
    return rows


def probe(x,order):
    zero = vector(0)+vector(x)+vector(0)
    moving = vector(0,-.1)+vector(x)+vector(0)
    return ['loaded',196,0,order,[[True,[[0,''],[-2,'']],zero],
                                 [True,[[-1,vector(0,1)+vector(x)]],moving]]]


class Motion(unittest.TestCase):
    def test_trace_eof_and_membership(self):
        raw = json.dumps(records()).encode()
        def lines(payload):
            header = dict(v=1,length=len(raw),packed=len(payload),sha256=m.owner.digest(raw))
            return ['MOTION_BYTES '+json.dumps(header),'MOTION_CHUNK '+base64.b64encode(payload).decode()]
        blob = zlib.compress(raw)
        self.assertEqual(m.decode(lines(blob)),records())
        for wrong in (blob[:-2],blob+blob,zlib.compress(raw+b'0')):
            with self.assertRaises(ValueError):
                m.decode(lines(wrong))

    def test_rebuild_uses_ordered_support_and_float_bytes(self):
        rows = records()
        with patch.object(m,'BLOCKS',{'loaded':1}),patch.object(m,'STEPS',range(192,224)):
            indexed = m.index_rows(rows)
            key = m.witness_hash(indexed,'loaded')
            one = (struct.pack('<5d3f3i',0,1,2,4,2,1,0,0,1,1,-1)
                   +bytes(84)+bytes.fromhex(vector(0,1))+bytes(12)
                   +b'standing|chase|idle\n'+struct.pack('<d',.25))
            self.assertEqual(key,hashlib.sha256(one*32).hexdigest())
            indexed['loaded',196,0,'close'][1][0][2][0][2] = vector(0,1)+vector(-0.)+vector(0)
            self.assertNotEqual(key,m.witness_hash(indexed,'loaded'))
            for malformed in (rows[1:],rows+[rows[0]],rows[::-1]):
                with self.assertRaises(ValueError):
                    m.index_rows(malformed)

    def test_input_and_recovery_must_explain_first_contact(self):
        with patch.object(m,'BLOCKS',{'loaded':1}),patch.object(m,'STEPS',range(192,224)):
            a = m.index_rows(records())
            b = copy.deepcopy(a)
            b['loaded',196,0,'output'][0] = actor(.25)[0]
            b['loaded',196,0,'close'] = actor(.25)
            samples = [[probe(0,[-2,0])],[probe(.25,[0,-2])]]
            result = m.divergence(a,b,samples)['loaded']
            self.assertEqual((result['tick'],result['slot'],result['mm'],result['floor_mm']),(196,0,250,250))
            self.assertEqual(result['a']['recovery_hits'],result['b']['recovery_hits'])
            bad = copy.deepcopy(samples)
            bad[1][0][3].reverse()
            with self.assertRaisesRegex(ValueError,'overlap reversal'):
                m.divergence(a,b,bad)
            bad = copy.deepcopy(samples)
            bad[1][0][-1][0][2] = vector(0)*3
            with self.assertRaisesRegex(ValueError,'Recovery'):
                m.divergence(a,b,bad)
            b['loaded',196,0,'input'][0] = actor(.01)[0]
            with self.assertRaisesRegex(ValueError,'first difference'):
                m.divergence(a,b,samples)

    def test_later_work_and_geometry_are_required(self):
        with patch.dict(m.fixed.LENGTHS,{'cleanup':1,'ordinary':1},clear=True):
            original = dict(hashes={k:[[0,'live','saved']] for k in m.fixed.LENGTHS},
                            rows={k:[dict(residents=12,contacts=15,routes=1,scans=2,rays=4,sweeps=2,
                                          damage_milli=0)] for k in m.fixed.LENGTHS},meta={'events':[]})
            candidate = copy.deepcopy(original)
            candidate['hashes']['ordinary'][0][2] = 'variable'
            m.match_work(candidate,original)
            candidate['rows']['cleanup'][0]['contacts'] += 1
            with self.assertRaisesRegex(ValueError,'cleanup'):
                m.match_work(candidate,original)
            candidate = copy.deepcopy(original)
            candidate['hashes']['ordinary'][0][1] = 'changed'
            with self.assertRaisesRegex(ValueError,'ordinary'):
                m.match_work(candidate,original)
            candidate = copy.deepcopy(original)
            candidate['meta']['events'] = [dict(kind='ordinary',id=1,rig={'sha256':'different'})]
            with self.assertRaisesRegex(ValueError,'geometry'):
                m.match_work(candidate,original)

    def test_order_and_control_spread(self):
        runs = []
        for i,role in enumerate(m.ORDER):
            v = 13 if i==0 else 10 if role=='A' else 6
            sample = {name+'_'+unit:v for name in ('rig','attach','server') for unit in ('qpc','cycles')}
            runs.append(dict(receipt=str(i),mode=role,setup=sample,focus=sample,prefix=sample))
        runs[4]['setup']['rig_cycles'] = 7
        noise,pairs = m.pairing(runs)
        self.assertEqual(noise['registration'],{'qpc':3,'cycles':3})
        self.assertEqual([x['registration']['clears'] for x in pairs],[True,False,True,True,True])
        self.assertTrue(all(x['attachment']['clears'] for x in pairs))
        runs[4],runs[5] = runs[5],runs[4]
        with self.assertRaisesRegex(ValueError,'repeated'):
            m.pairing(runs)

    def test_first_use_is_an_independent_guard(self):
        def sample(seq):
            return {'ownership':{'first':{'states':seq,'contacts':12}}}
        ctrl = sample(['x','y'])
        self.assertIsNone(m.first_use(ctrl,ctrl)['first_changed'])
        self.assertEqual(m.first_use(sample(['z','y']),ctrl)['first_changed'],0)

    def test_exact_body_occupancy_and_activation_shapes(self):
        def sample(owned):
            stamp = [195,195,0 if owned else 182,195,'1'*64,182,'2'*64]
            groups = [dict(kind=kind,checks=[[i]+stamp for i in (-1,11,12,95,96,169,170,287)],
                           cost=[100,90,0,1],subtotals=[70,60,0,1,25,24,0,0],objects=20,nodes=18,net=100)
                      for kind in m.owner.CASES]
            first = dict(pre={'count':15},post={'count':45,'constraints':14,'specs':'3'*64},
                         states=['4'*64]*48,contacts=5)
            packet = dict(v=2,owned=owned,cohorts=groups,first=first,
                          exits=[[k,195,10,9,0,0] for k in m.owner.CASES])
            return dict(ownership=packet,label='B' if owned else 'A',rows={k:[] for k in m.owner.CASES})

        with patch.object(m.owner,'matched',return_value=[]):
            a,b = sample(False),sample(True)
            m.verify_binding(b,a)
            for field,value in ((2,0),(3,182),(4,194),(5,'0'*64),(6,181),(7,'0'*64)):
                changed = sample(True)
                changed['ownership']['cohorts'][1]['checks'][3][field] = value
                with self.assertRaisesRegex(ValueError,'census'):
                    m.verify_binding(changed,a)
            b['ownership']['first']['post']['constraints'] = 13
            with self.assertRaisesRegex(ValueError,'activation'):
                m.verify_binding(b,a)

    def test_first_solve_deltas_do_not_mask_changes_in_contacts(self):
        def capture(b):
            rows = []
            for phase in ('initial','fitted','bound','solved'):
                for i in range(15):
                    joint = int(not b and i>0 and phase=='initial')
                    origin = vector(.25 if phase=='solved' and b and i<3 else 0)
                    contacts = ['point'] if phase=='solved' and i<2 else []
                    rows.append([phase,[str(i),joint,0,0,1,False,origin+vector(0)*5,[],[],'shape',contacts]])
            return dict(snapshots=rows,label='B' if b else 'A',
                        ownership={'first':{'states':['b' if b else 'a'],'contacts':2}})
        runs = [capture(False),capture(False),capture(True)]
        self.assertEqual(len(m.activation_diff(runs,runs)['changes']),3)
        runs[-1]['snapshots'][-1][1][-1] = ['new']
        with self.assertRaisesRegex(ValueError,'contacts'):
            m.activation_diff(runs,runs)

    def test_stale_report_fails(self):
        doc = '<!-- motion:costs -->\ntable\n<!-- /motion:costs -->'
        m.verify_document(doc,{'costs':'table'})
        for change in (doc+doc,doc.replace('table','changed')):
            with self.assertRaises(ValueError):
                m.verify_document(change,{'costs':'table'})


if __name__=='__main__':
    unittest.main()
