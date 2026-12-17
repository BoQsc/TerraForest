# SPDX-License-Identifier: 0BSD
"""Offline failure injections for the resident rig comparison."""
import base64
import copy
import hashlib
import math
import struct
import unittest

import analyze_resident_rig as rig
from test_analyze_resident_authority import fixture
from test_analyze_resident_first_use import row


def encode(binary):
    return base64.b64encode(binary).decode()


def contact(peer=-1, local=0, other=0, value=0.):
    return rig.ENTRY.pack(peer,local,other,value,*([0.]*17))


def packet(*points):
    return encode(rig.HEADER.pack(2,len(points))+b''.join(points))


def sample(motion,points):
    return [encode(struct.pack('<18f',*motion)),[False],packet(*points),{},False,[]]


class RigEvidence(unittest.TestCase):
    def test_digest_includes_serialized_type_and_length(self):
        data = bytes(range(20))
        self.assertEqual(rig.fingerprint(data),hashlib.sha256(bytes([29,0,0,0,20,0,0,0])+data).hexdigest())
        self.assertNotEqual(rig.fingerprint(data),hashlib.sha256(data).hexdigest())
        with self.assertRaises(ValueError):
            rig.fingerprint(b'x')

    def test_contacts_preserve_duplicates_and_signed_zero(self):
        a,b = contact(),contact(value=-0.)
        points = rig.packet(packet(a,a,b),{2:1})
        self.assertEqual([p[1] for p in points],[a,a,b])
        self.assertNotEqual(a,b)
        with self.assertRaises(ValueError):
            rig.packet(packet(b,a),{2:1})

    def test_reject_bad_peer_proxy_count_and_packet(self):
        invalid = [packet(contact(-3)),packet(contact(4)),packet(contact(2,0,1)),
                   packet(contact(local=1)),packet(contact(value=math.inf)),packet(*([contact()]*180)),
                   encode(rig.HEADER.pack(1,0)),encode(rig.HEADER.pack(2,1)),
                   encode(rig.HEADER.pack(2,-1)),encode(rig.HEADER.pack(2,0)+b'x')]
        for item in invalid:
            with self.assertRaises(ValueError):
                rig.packet(item,{2:1})

    def test_separate_motion_from_first_contact(self):
        state = [0.]*18
        a = sample(state,[contact()])
        state[1],state[4],state[12],state[16] = .25,5,7,3
        b = sample(state,[contact()])
        self.assertEqual(a[2],b[2])
        self.assertEqual(rig.motion([a,a],[a,b]),((.25,1,0),7,3))
        with self.assertRaises(ValueError):
            rig.motion([a],[a,b])
        with self.assertRaises(ValueError):
            rig.vectors(encode(struct.pack('<fff',math.nan,0,0)))

    def test_support_features_distinct_from_packet(self):
        a = dict(key=encode(contact()),bone=2,valid=1,moving=False)
        self.assertEqual(rig.decision(a),rig.decision(dict(a,key=encode(contact(value=1)),valid=3)))
        for delta in [dict(bone=4),dict(moving=True),dict(key=encode(contact(4))),dict(patch=[0,1,0])]:
            self.assertNotEqual(rig.decision(a),rig.decision(dict(a,**delta)))

    def test_shapes_compare_all_extrema_and_identity(self):
        basis = encode(struct.pack('<12f',0,0,0,1,0,0,0,1,0,0,0,1))
        def body(cloud):
            return [['bone',0,basis,0,[[basis,.003,encode(struct.pack('<12f',*cloud)),False]],[]]]
        points = [0.,0.,0.,1.,0.,0.,0.,1.,0.,0.,0.,1.]
        a = body(points)
        b = body(points[:-1]+[2.])
        self.assertEqual(rig.shape_delta(a,b),(1,1.))
        b[0][4][0][3]=True
        with self.assertRaises(ValueError):
            rig.shape_delta(a,b)
        with self.assertRaises(ValueError):
            rig.parse_geometry(a,False)

    def test_all_supported_removals_keep_original_deadlines(self):
        for mask in (0,2,16,30,128,144,16382):
            plan=rig.library_jobs(mask,'full','')
            self.assertEqual(len(plan),rig.authority.appointment(mask))
            self.assertEqual(plan[:25],rig.authority.expected_jobs(mask)[:25])
            self.assertEqual(plan[-1],'publish')
            self.assertEqual(plan.count('validate'),15-mask.bit_count())
        self.assertEqual(rig.library_jobs(0,'early','validate').count('hold'),33)
        self.assertEqual(rig.library_jobs(0,'late','revalidate pelvis')[-1],'miss')
        for args in [(1,'full',''),(0,'late',''),(0,'early','install')]:
            with self.assertRaises(ValueError):
                rig.library_jobs(*args)

    def test_reject_early_delivery_missing_member_or_wrong_hold_count(self):
        ref = fixture()
        rig.authority.check_case(ref,30,True)
        tests = copy.deepcopy(ref)
        jobs = rig.library_jobs(0,'paused','')
        for r,job in zip(tests['units'],jobs,strict=True):
            r[2]=job
        tests['lease']['held']=32
        rig.authority.check_case(tests,30,True,job_plan=rig.library_jobs)
        with self.assertRaises(ValueError):
            rig.authority.check_case(tests,30,True)
        def alter(k):
            item=copy.deepcopy(tests)
            if k==0:
                item['published']-=1
            if k==1:
                item['units'][32][2]='hold'
            if k==2:
                item['lease']['held']-=1
            if k==3:
                item['units'][32][0]=item['units'][31][0]
            return item
        for k in range(4):
            with self.assertRaises(ValueError):
                rig.authority.check_case(alter(k),30,True,job_plan=rig.library_jobs)

    def test_complete_step_and_draw_include_all_cost(self):
        r=row(2)
        r[-1][1]=3001
        self.assertEqual(rig.distribution([r],1000000)[-1],0)
        s=copy.deepcopy(r)
        s[-1][1]+=1
        self.assertEqual(rig.distribution([r]*99+[s],1000000)[1:],['3.000','3.000','3.001',1])
        self.assertEqual(rig.draw_service({'service':[[0,0,1,55],[1,1,1,400],[2,1,1,351],[3,2,1,750]]}),(751,1))

    def test_equal_counts_do_not_imply_same_outcome(self):
        entry = [[0]*8,[13,1,3]+[0]*9,'actor',[14,1],'motion',7,'ordered',0]
        d = dict(qpc=1,worlds=[dict(loaded=True,owner={},requests=[],work=[entry,[[0]*8]])])
        for i in [2,4,6]:
            b = copy.deepcopy(d)
            b['worlds'][0]['work'][0][i]='other'
            with self.assertRaises(ValueError):
                rig.compare_crowds(d,b,True)
            if i==2:
                with self.assertRaises(ValueError):
                    rig.compare_crowds(d,b,False)
            else:
                rig.compare_crowds(d,b,False)

    def test_stream_keeps_surface_identity_and_raw_hash(self):
        frame = sample([0.]*18,[contact(2)])
        frame[5]=[[1,1,'NativeResidentPhysicalBone',2]]
        player = encode(bytes(60))
        def streams():
            return 'RIG_FOREST '+rig.json.dumps([[player,frame]]*5)
        hashes = (bytes(32)+hashlib.sha256(rig.raw(frame[2])).digest())*5
        rig.surface_samples(streams(),hashes,{2:1})
        with self.assertRaises(ValueError):
            rig.surface_samples(streams(),bytes(320),{2:1})
        frame[5][0][3]=3
        with self.assertRaises(ValueError):
            rig.surface_samples(streams(),hashes,{2:1})

    def test_actor_screen_preserves_threshold_and_counts_each_step_once(self):
        rows,work=[],[]
        for i,(actors,other) in enumerate([(2000,1000),(1600,1600),(3210,100),(500,3500),(3100,3100),(3010,100)]):
            r=row(i+2)
            for s in r[3:]:
                s[0]+=actors*10
                s[1]+=actors*10
            r[-1][1]=r[2][0]+(actors+other)*10
            rows.append(r)
            work.append([[],[13,0,0,actors]])
        over,actors,other,both,combined=rig.actor_screen(rows,work,10000000)
        self.assertEqual((over,both,combined),(5,1,1))
        self.assertEqual(actors,(3,2,2,'3.210'))
        self.assertEqual(other,(2,2,3,'3.500'))
        for invalid in [12,14]:
            work[0][1][0]=invalid
            with self.assertRaises(ValueError):
                rig.actor_screen(rows,work,10000000)
        work[0][1][:4]=[13,0,0,2028]
        with self.assertRaises(ValueError):
            rig.actor_screen(rows,work,10000000)

    def test_original_step_keeps_one_step_clock_and_serial_dependencies(self):
        def measured(usec):
            trace = row(2)
            for stamp in trace[4:]:
                stamp[0] += usec*10
                stamp[1] += usec*10
            return trace
        live,dual = measured(10000),measured(19000)
        last = dict(longest_us=2200,points=8211,build_us=7000,install_us=400,total_us=8500)
        single = dict(last=last,prepared=1,shapes=45,build_us=7000,install_us=400)
        act = dict(shape_fit_us=8600,activation_us=700)
        pair = dict(prepared=2,requests=2,shapes=90,fallback=0,build_us=15000,builder_us=17000)
        def screen():
            return rig.original_transition(live,dual,single,act,pair,10000000)
        self.assertEqual(screen(),['10.006','7.000','3.300','19.006','4.006'])
        for record,key,value in [(last,'longest_us',7001),(single,'prepared',0),
                                 (act,'shape_fit_us',9800),(pair,'requests',3),
                                 (pair,'fallback',1),(pair,'builder_us',19002)]:
            old = record[key]
            record[key] = value
            with self.assertRaises(ValueError):
                screen()
            record[key] = old

    def test_original_step_excludes_alternate_geometry_and_registration(self):
        reference = [(k,None) for k in 'FMFM']
        for variant in ('FGFG','FEFE','FFFF','FM'):
            other = [(k,None) for k in variant]
            for fixed,crowd in [(reference,other),(other,reference)]:
                with self.assertRaises(ValueError):
                    rig.original_step(dict(models=fixed,model_crowd=crowd))

    def test_view_witness_requires_independent_layers_on_the_due_ticks(self):
        off = [False,[]]
        left = [False,[[4096,'BoxMesh'],[8192,'QuadMesh']]]
        right = [False,[[4096,'QuadMesh'],[8192,'BoxMesh']]]
        rows = [[0,off],[28,left],[40,right],[56,off],[80,left],[96,right],[112,left],[133,right]]
        rig.check_view('split',2,rows)
        rig.check_view('hidden',0,[[0,off]])
        for i in range(len(rows)):
            altered = copy.deepcopy(rows)
            altered[i][0] += 1
            with self.assertRaises(ValueError):
                rig.check_view('split',2,altered)
        for bad in (rows[:-1],rows[:6]+[[112,right]]+rows[7:]):
            with self.assertRaises(ValueError):
                rig.check_view('split',2,bad)
        with self.assertRaises(ValueError):
            rig.check_view('hidden',40,[[0,off]])
        with self.assertRaises(ValueError):
            rig.check_view('original',0,[[0,off]])

    def test_raw_listing_is_visible_separately_from_solved_gameplay(self):
        ref = dict(states=[[1,2,3,d] for d in range(6)])
        other = copy.deepcopy(ref)
        self.assertEqual(rig.raw_offsets(ref,other),'None')
        for i in [3,4,5]:
            other['states'][i][-1] += 1
        self.assertEqual(rig.raw_offsets(ref,other),'3–5')
        other['states'][1][-1] += 1
        self.assertEqual(rig.raw_offsets(ref,other),'1, 3, 4, 5')
        other['states'].pop()
        with self.assertRaises(ValueError):
            rig.raw_offsets(ref,other)

    def test_capacity_and_pressure(self):
        s=dict(enabled=True,invalid=0,limit=2,ready=1,pending=1,consumed=8,prepared=9,
               slices=2,peak_us=751,overruns=1)
        rig.bound(dict(supply=s))
        for change in (dict(pending=2),dict(prepared=8),dict(overruns=0),dict(invalid=1)):
            with self.assertRaises(ValueError):
                rig.bound(dict(supply=dict(s,**change)))


if __name__=='__main__':
    unittest.main()
