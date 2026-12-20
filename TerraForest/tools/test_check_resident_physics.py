# SPDX-License-Identifier: 0BSD
"""Reject incomplete or inexact physical evidence without a game launch."""
import base64
import unittest

import check_resident_physics as check

rig = check.rig


def encoded(data):
    return base64.b64encode(data).decode('ascii')


def member_rows(cut=False):
    # R4 body order and the full set of nearest physical neighbours.
    links = [[2,6,12],[1,14,33,37],[12],[12,15],[14,16],[15],
             [12,38],[37,39],[38],[1,3],[2,4],[3],[1,7],[6,8],[7]]
    if cut:
        links[4] = [14]
    return [[bone,1 << 18,(1 << 18) | 7,check.MASSES[i],.20 if i in (11,14) else .85,
             0,.12,1.5 if i in (5,8,11,14) else .6,check.JOINTS[i],links[i]]
            for i,bone in enumerate(check.BONES) if not cut or i != 5]


class PhysicsEvidence(unittest.TestCase):
    def test_log_lossless_and_closed(self):
        value = b'{"float":-0.0,"duplicates":[3,3]}'
        prefix = 'CONTACT_Z RIG_TRACES '
        raw = check.zlib.compress(value)
        self.assertEqual(check.contact_log(prefix+encoded(raw)), 'RIG_TRACES '+value.decode())
        for data in (raw[:-1],raw+b'extra',check.zlib.compress(value+b'\nMORE')):
            self.assertRaises(ValueError,check.contact_log,prefix+encoded(data))

    def test_exact_membership(self):
        for cut in (False,True):
            check.check_members(member_rows(cut),cut)
        self.assertRaises(ValueError,check.check_members,member_rows(True))
        self.assertRaises(ValueError,check.check_members,member_rows(),True)
        rows = member_rows(True)
        rows[4][-1].append(16)  # old reciprocal link
        self.assertRaises(ValueError,check.check_members,rows,True)

    def test_descriptors(self):
        for field,value in ((2,7),(3,18.9),(4,.20),(6,0),(7,1.5),(8,5),(9,[1,14,33,33])):
            rows = member_rows()
            rows[1][field] = value
            self.assertRaises(ValueError,check.check_members,rows)
        rows = [[b,j,m,f,e,l,a,peers,0,False] for b,_,_,m,f,e,l,a,j,peers in member_rows()]
        check.check_members(rows,dormant=True)
        rows[0][-2] = 2
        self.assertRaises(ValueError,check.check_members,rows,False,True)

    def test_generation(self):
        proof = dict(failure=[],sequence=[[5,1,[3,'Physical_Hips']],[6,0,[4,'Physical_Hips']]])
        with self.assertRaisesRegex(ValueError,'Stale'):
            check.check_proof(proof,False)
        proof['sequence'] = [[5,1,[3+(i==7),'Physical_'+name]] for i,name in enumerate(check.NAMES)]
        with self.assertRaisesRegex(ValueError,'insertion order'):
            check.check_proof(proof,False)

    def test_contact_multiplicity_and_capacity(self):
        point = rig.ENTRY.pack(-1,0,0,*([0.0]*18))
        def packet(count,shapes=1):
            return rig.packet(encoded(rig.HEADER.pack(1,count)+point*count),{1:shapes})
        for limit,shapes in ((180,1),(960,16)):
            self.assertEqual(len(packet(limit-1,shapes)),limit-1)
            self.assertRaises(ValueError,packet,limit,shapes)
        header = rig.HEADER.pack(1,2)
        other = rig.ENTRY.pack(-1,0,1,*([0.0]*18))
        rig.packet(encoded(header+point+other),{1:1})
        for invalid in (header+other+point,header+point,header+point*3):
            self.assertRaises(ValueError,rig.packet,encoded(invalid),{1:1})

    def test_byte_comparison_includes_motion(self):
        a,b = bytearray(72),bytearray(72)
        b[19] = 128  # the sign of a float32 zero
        one = dict(generation=7,frames=[[encoded(a),'same contacts']])
        two = dict(generation=7,frames=[[encoded(b),'same contacts']])
        def record(w):
            return ('fixed',{},(None,None,dict(records=[w])))
        with self.assertRaisesRegex(ValueError,r'Live generation 7/frames/0/0 byte 19'):
            check.compare(record(one),record(two),rig.FIXTURE)

    def test_crowd_cannot_silently_run_the_six_slot_path(self):
        c = dict(capacity=6,bound=6,full=7,packets=8,allocated=360,queries=15,templates=1,
                 held=0,shapes=0,queued=0,outstanding=0,fallback=0,stale=0)
        check.crowd_packets(c,'M','new')
        check.crowd_packets(c,'R','new')
        self.assertRaises(ValueError,check.crowd_packets,c,'C','new')
        c.update(capacity=16,bound=13,full=0,packets=15,allocated=675)
        check.crowd_packets(c,'C','new')
        c['held'] = 1
        self.assertRaises(ValueError,check.crowd_packets,c,'C','new')


if __name__ == '__main__':
    unittest.main()
