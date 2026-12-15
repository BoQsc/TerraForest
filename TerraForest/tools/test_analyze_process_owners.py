# SPDX-License-Identifier: 0BSD
import base64
import hashlib
import unittest
import zlib

import analyze_process_owners as trace


def fixture():
    r=dict.fromkeys(trace.COLUMNS,0)
    r['frame']=310
    for i,k in enumerate(trace.OWNERS):
        r[k+'_start']=i*100
        r[k+'_us']=90
        r[k+'_inside']=90 if k in trace.NATIVE else 45
    r.update({'controller process':55,'world process':85,'base controller':50,'LOD requests':42,
              'block_upload_us':80,'block_collision_us':10,'cells_before':3,'cells_after':3})
    c=dict(frame=310,process_us=100,dispatch_us=50,receive_us=10,staging_us=20,
           selected=511,motion=3,prior_dirty=6,radius=4,evicted=1,select_us=45,cover_publish_us=40,
           uploaded=8,removed=16,detail_changed=8,shadow_changed=32,stable=255,blocked=0)
    f=dict(frame=310,segments=dict(process_callbacks=1290))
    return r,c,f


def packet(r):
    raw=trace.ROW.pack(*(r[k] for k in trace.COLUMNS))
    return dict(columns=trace.COLUMNS,count=1,present=trace.OWNERS,
                sha256=hashlib.sha256(raw).hexdigest(),
                i32le_zlib=base64.b64encode(zlib.compress(raw)).decode())


class Owners(unittest.TestCase):
    def test_account_once(self):
        r,c,f=fixture()
        p=trace.attribute(r,trace.OWNERS,c,f)
        self.assertEqual(p['other'],110)
        self.assertEqual(p['world'],90)
        self.assertEqual(sum(p.values()),1290)
        self.assertEqual(p['cover'],100)
        r.update(lights_start=-1,lights_us=0,lights_inside=0)
        with self.assertRaises(ValueError):
            trace.attribute(r,trace.OWNERS,c,f)
        present=set(trace.OWNERS)-{'lights'}
        self.assertEqual(200,trace.attribute(r,present,c,f)['other'])
        r.update(rocks_start=-1,rocks_us=0,rocks_inside=0)
        with self.assertRaises(ValueError):
            trace.attribute(r,present,c,f)
        self.assertEqual(290,trace.attribute(r,present-{'rocks'},c,f)['other'])

    def test_reject_stale_overlapping_and_nested_overruns(self):
        r,c,f=fixture()
        for key,value in [('frame',311),('terrain_start',89),('canopy_us',-1),('world_start',-1),
                          ('lights_start',1201),('blocks_inside',89),('ground_inside',91),('page_reads',-1),
                          ('LOD coverage',10),('world interaction',20),('controller process',86),
                          ('world process',91),('lighting schedule',11)]:
            with self.subTest(key=key),self.assertRaises(ValueError):
                trace.attribute(dict(r,**{key:value}),trace.OWNERS,c,f)
        with self.assertRaises(ValueError):
            trace.attribute(r,trace.OWNERS,dict(c,process_us=211),f)

    def test_digest_and_stride(self):
        r,_,_=fixture()
        data=packet(r)
        self.assertEqual(trace.decode(data,1),[r])
        old=dict(data,columns=trace.BASE+trace.CELLS+trace.PHASES)
        self.assertEqual(trace.decode(old,1),[{k:v for k,v in r.items() if k!='page_jobs'}])
        with self.assertRaises(ValueError):
            trace.decode(packet(dict(r,page_reads=2,page_jobs=1)),1)
        with self.assertRaises(ValueError):
            trace.decode(dict(packet(dict(r,page_jobs=2)),columns=old['columns']),1)
        self.assertEqual(len(set(trace.COLUMNS)),len(trace.COLUMNS))
        for change in (dict(count=2),dict(count=True),dict(columns=trace.COLUMNS[::-1]),
                       dict(present=trace.NATIVE),dict(present=trace.OWNERS+['lights']),
                       dict(sha256='0'*64),dict(i32le_zlib='x'*(2**20+1)),
                       dict(i32le_zlib=data['i32le_zlib'][:-4]),
                       dict(i32le_zlib=base64.b64encode(base64.b64decode(data['i32le_zlib'])+b'!').decode())):
            with self.assertRaises((ValueError,zlib.error)):
                trace.decode(dict(data,**change),1)

    def test_retirement_and_exact_partition(self):
        r,c,f=fixture()
        for change in (dict(retire=1),dict(retire=1,cells_after=0),dict(cells_after=2),
                       dict(restore=1,retire=1),dict(restore=1,cells_after=5),
                       dict(block_residency_us=1),dict(block_horizon_us=-1,block_occlusion_us=1)):
            with self.subTest(change=change),self.assertRaises(ValueError):
                trace.attribute(dict(r,**change),trace.OWNERS,c,f)
        frames=[]
        for change in (dict(retire=1,cells_after=1),dict(restore=1,cells_after=4),{}):
            counter=dict(r,**change)
            frames.append(dict(counters=counter,parts=trace.attribute(counter,trace.OWNERS,c,f),
                               cover=c,elapsed=16590,pre=10190))
        groups=trace.activity(frames)
        self.assertEqual(groups['retired_cells'],2)
        self.assertEqual(groups['retire']['selectors'],9)
        self.assertEqual(groups['restore_attempts']['count'],1)
        self.assertEqual(groups['restored_cells'],1)
        self.assertEqual(groups['transition']['unmarked'],12)
        self.assertEqual(groups['transition']['unmarked_quiet'],4)
        self.assertEqual(groups['transition']['frames_without_writes'],0)
        self.assertEqual(groups['neither']['motion'],2)
        self.assertEqual(groups['block_phases']['block_upload_us']['total'],240)
        self.assertEqual(groups['free_ground_cover'],dict(over_10ms=3,late=3,pre_over_10ms=0))
        self.assertEqual(groups['free_three']['late'],0)
        for frame in frames:
            frame['counters']={k:r[k] for k in trace.COMMON}
        self.assertNotIn('retire', trace.activity(frames))

    def test_group_by_observed_steps_and_deadlines(self):
        r,c,f=fixture()
        f.update(parts=trace.attribute(r,trace.OWNERS,c,f),counters=r,cpu_cycles=1000,
                 recorder=70,cover=dict(c,dispatch_us=0),steps=1,pre=10000,elapsed=16393)
        hot=dict(f,pre=10001,elapsed=16394)
        data=trace.groups([dict(f,steps=0),f,hot,dict(hot,cover=c),dict(hot,steps=2)])
        self.assertEqual([data[k]['count'] for k in ('all','single','slow_single','no_schedule',
            'slow_no_schedule','fast_no_schedule','no_tick','catchup','late')],[5,3,2,2,1,1,1,1,3])
        self.assertEqual(data['all']['owners_us']['other']['total'],550)
        self.assertIsNone(trace.groups([f])['late'])

    def test_inclusive_terrain_overlap_and_strict_ground_threshold(self):
        r,c,f=fixture()
        parts=trace.attribute(r,trace.OWNERS,c,f)
        parts.update(ground=1000,cover=1001,terrain=1000)
        frame=dict(counters=dict(r,retire=1,cells_after=2),parts=parts,cover=c,
                   elapsed=16394,pre=10000)
        data=trace.activity([frame,dict(frame,parts=dict(parts,terrain=999))])
        self.assertEqual(data['terrain_pairs']['cover'],dict(frames=1,late=1,scheduled=1,transitions=1))
        self.assertEqual(data['terrain_pairs']['ground']['frames'],1)
        self.assertEqual(data['terrain_pairs']['lakes']['frames'],0)
        self.assertEqual(data['ground_over']['count'],0)

    def test_summary_requires_both_groups_and_positive_increase(self):
        r,c,f=fixture()
        f.update(parts=trace.attribute(r,trace.OWNERS,c,f),counters=r,cpu_cycles=1000,
                 recorder=70,cover=dict(c,dispatch_us=0),steps=1,pre=10000,elapsed=16393)
        f['segments']['draw']=6393
        def summarize(group):
            return trace.summary(dict(source='x',save='s',frames=len(group),ticks=len(group),
                                      diagnostic={},peaks={},sets=trace.groups(group)))
        self.assertNotIn('share_of_increase_percent',summarize([f]))
        hot=dict(f,pre=10002,elapsed=16395)
        self.assertIsNone(summarize([f,hot])['share_of_increase_percent'])
        hot.update(segments=dict(f['segments'],process_callbacks=1292),parts=dict(f['parts'],ground=91,other=111))
        self.assertEqual(summarize([f,hot])['share_of_increase_percent'],50)
