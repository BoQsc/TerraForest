# SPDX-License-Identifier: 0BSD
"""Small, in-memory checks for the unscored joint safety measurements."""
import base64
from compression import zstd
import json
import struct
import unittest
from unittest.mock import patch

import analyze_resident_ankle as audit
import run_resident_ankle as trial


def encoded(data):
    return base64.b64encode(data).decode('ascii')


def words(*v):
    return struct.pack('<'+'I'*len(v),*v)


def text(value):
    data = value.encode()
    return words(4,len(data))+data+b'\x00'*(-len(data)%4)


def block(data):
    compressed = zstd.compress(data)
    return words(len(data),len(compressed))+compressed


def row(tick, label, value, room='ledge'):
    return words(28,4)+text(room)+words(2,tick)+text(label)+value


def chain(*edges):
    raw = words(28,len(edges))
    for a,b in edges:
        raw += words(28,4,2,a,2,b)+text('Detached_hand_l')+text(encoded(bytes(24)))
    return raw


class JointSafety(unittest.TestCase):
    def test_record_and_matrix_keep_order_and_multiplicity(self):
        raw = row(56,'solve/1',words(28,0))
        data = raw+words(2,0,1,12)
        self.assertEqual(list(trial.unpack_rows(block(data))), [raw])
        both = (words(len(data))+data)*2
        self.assertEqual(list(trial.unpack_rows(block(both),True)), [raw,raw])
        self.assertEqual(trial.key(raw)[:3], ('ledge',56,'solve/1'))
        for bad in (block(data)[:-1], block(raw+words(3)), block(raw+words(0xffff))):
            self.assertRaises(ValueError,list,trial.unpack_rows(bad))
        self.assertRaises(ValueError,list,trial.unpack_rows(block(words(len(data)+1)+data),True))

    def test_clock_rejects_missing_failed_step_or_repeat(self):
        def log(*ticks):
            sample = b''.join(struct.pack('<9q',t,5,6,7,0,9,10,-10,-1) for t in ticks)
            return 'PHYSICAL_CLOCK '+json.dumps([1000,[100,200,30,4],500,encoded(zstd.compress(sample))])
        hz,_,_,timing = trial.clocks(log(23,24),2)
        self.assertEqual(audit.metrics(timing,hz)['total'],10)
        self.assertEqual(audit.metrics(timing,hz)['net'],-20)
        self.assertRaises(ValueError,trial.clocks,log(23),2)
        self.assertRaises(ValueError,trial.clocks,log(24,24),2)

    def test_severed_members_are_a_tree_and_counted(self):
        valid = chain((13,12),(14,13))
        self.assertEqual(len(audit.chain(valid,0,0,12)),2)
        self.assertEqual(audit.chain(chain(),0,2,14),[])
        for bad in (chain((13,12)), chain((13,14),(14,13)), chain((13,12),(14,1)),
                    chain((14,12),(14,13)), chain((13,13),(14,13))):
            self.assertRaises(ValueError,audit.chain,bad,0,0,12)

    def test_pose_math_in_a_translated_frame(self):
        pose = [(1550,45,1550),(0,1,0),(-1,0,0),(0,0,1)]
        pin = (.125,.25,-.0625)
        self.assertEqual(audit.local(pose,audit.project(pose,pin)),pin)
        self.assertRaises(ValueError,audit.local,[pose[0]]*4,pin)

    def test_boot_uses_transformed_vertices_inside_the_support_footprint(self):
        pose = [(1550,45,1550),(0,1,0),(-1,0,0),(0,0,1)]
        face = (pose[0],4,20)
        self.assertEqual(audit.depth_below_face(pose,[(.5,0,0),(-.125,0,0)],*face),125.)
        self.assertEqual(audit.depth_below_face(pose,[(.5,0,0)],*face),0.)
        for point in ((-.125,4,0),(-.125,0,-21),(float('nan'),0,0)):
            self.assertRaises(ValueError,audit.depth_below_face,pose,[point],*face)

    def test_packet_keeps_duplicate_points_and_peer_count(self):
        point = struct.pack('<3i18f',-1,2,4,*([0.0]*18))
        data = words(1,2)+point*2+b''.join(words(k,0) for k in audit.BONES[1:])
        self.assertEqual(len(list(audit.manifold(data,[10,10]))),2)
        for raw,peers in ((data,[10]),(data,[10,-999]),(data[:-1],[10,10]),(data+b'\x00',[10,10])):
            self.assertRaises(ValueError,list,audit.manifold(raw,peers))

    def test_impact_requires_opposed_member_reports_and_inward_load(self):
        def event(actor,peer,speed,impulse):
            sign = 1 if actor==0 else -1
            points = [0,0,0,0,sign,0,0,0,0,0,-speed*sign,0,0,0,0,0,impulse*sign,0]
            m = words(1,1)+struct.pack('<3i18f',-1,0,0,*points)
            m += b''.join(words(k,0) for k in audit.BONES[1:])
            header = bytes(32+90*12)+words(30,15)+bytes(60)
            return row(3,'solve/'+str(actor),header+words(29,len(m))+m+words(30,1,peer),'pile')
        a = event(0,129,9,1)
        b = event(1,1,9,1)
        with patch.object(audit,'rows',return_value=[a,b]):
            self.assertEqual(list(audit.impact_history('test')),[(3,(0,1,0,1,1,0),9)])
        for first in (event(0,129,7,1),event(0,129,-9,1),event(0,129,9,0),
                      event(0,1,9,1),event(0,130,9,1)):
            with patch.object(audit,'rows',return_value=[first,b]):
                self.assertEqual(list(audit.impact_history('test')),[])

    def test_impact_guard_rejects_bad_work_or_lost_delivery(self):
        profile = dict(version='H1',bytes=73160,peak=54,loaded=4,scanned=1024,responses=1,jobs=1,
                       energy=-42.0,error=1e-6,writes=60,delivery=[500.,47.,2,0,.7],failure=[],
                       first=[46,32,131,12.0])
        for bad in (dict(energy=1.),dict(error=float('nan')),dict(peak=961),dict(writes=59),
                    dict(delivery=[500.,47.,2,0,0.]),dict(failure=['momentum'])):
            log = 'PHYSICAL_IMPACT '+json.dumps(['pile',profile|bad])
            self.assertRaises(ValueError,trial.impact,log,['pile'])

    def test_raw_limit_before_rounding(self):
        identity = [(0.,0.,0.),(1.,0.,0.),(0.,1.,0.),(0.,0.,1.)]
        records = [row(0,'geometry/0',b''),row(0,'solve/0',b'')]
        # A displaced joint must be rejected before the completion receipt.
        for gap in (.08,.08001,float('nan')):
            links = [(6,0,(0,0,0),(gap,0,0),'LeftFoot')]*14
            with patch.object(audit,'rows',return_value=records), patch.object(audit,'links',return_value=links), \
                    patch.object(audit,'poses',return_value=(identity+[(0,0,0)]*2)*15):
                self.assertRaisesRegex(ValueError,'Unsafe ledge',audit.reconstruct,'fixture')


if __name__ == '__main__':
    unittest.main()
