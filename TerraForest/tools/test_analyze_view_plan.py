# SPDX-License-Identifier: 0BSD
import base64
import hashlib
import unittest
import zlib

import analyze_view_plan as plan


def records():
    counters=dict.fromkeys(plan.COLUMNS,0)
    counters.update(frame=30,pages=50,sources=25,buckets=10,planned=7,members=10,
                    changed=5,restored=5,applied=3,published=4,instances=6,bytes=288,deferred=1,
                    setup_us=10,plan_us=300,packing_us=5,send_us=20,total_us=425,observer_us=45)
    frame=dict(frame=30,elapsed=16394,segments=dict(after_process=500,draw=8000,process_callbacks=1200))
    return counters,frame


def packet(r):
    raw=plan.ROW.pack(*(r[k] for k in plan.COLUMNS))
    return dict(columns=plan.COLUMNS,count=1,failures=0,sha256=hashlib.sha256(raw).hexdigest(),
                i32le_zlib=base64.b64encode(zlib.compress(raw)).decode())


def fixture():
    windows=[dict(mode=i,us=1000-100*i,cpu_us=1000-200*i,cycles=20000-2000*i,peak=1000000,delta=0)
             for i in plan.ORDER]
    work=[dict(visible=10,accepted=9,members=14,tests=68,plane_reads=6 if i else 68,
               lists=10,growths=3 if i==2 else 15,bytes=40 if i==2 else 76) for i in range(3)]
    return dict(views=[30],input='47f6',repeats=300,comparisons=2,checked=1,rejected=0,
                tracked=50,groups=12,sources=25,charged=900,allowance=1000,transforms=180,
                work=work,windows=windows)


class PlanChecks(unittest.TestCase):
    def test_require_ordinary_occlusion_policy(self):
        data=dict(occlusion_policy=dict(requested=False,first_mismatch_frame=-1),
                  terrain_occlusion=dict(uploads=0,nodes=0,bytes=0),
                  block_occlusion={},occlusion_publication_control={})
        plan.check_occlusion(data)
        for field,key,value in [('occlusion_policy','requested',True),
            ('occlusion_policy','first_mismatch_frame',0),('terrain_occlusion','uploads',1),
            ('block_occlusion','nodes',2),('occlusion_publication_control','disabled',True)]:
            with self.assertRaises(ValueError):
                plan.check_occlusion({**data,field:{**data[field],key:value}})

    def test_require_three_consecutive_unchanged_views(self):
        r,f=records()
        r.update(changed=0)
        f.update(steps=1,phase=1,plan=r,elapsed=sum(f['segments'].values()))
        a=[dict(f,frame=i) for i in range(3)]
        valid=plan.stable_intervals(a,{1:'movement'})['movement']
        self.assertEqual(valid['count'],1)
        self.assertEqual(valid['mean_us']['after_process'],30)
        self.assertEqual(valid['mean_remaining_us'],9230)
        for index,change in [(0,dict(phase=2)),(1,dict(frame=5)),(2,dict(steps=0)),
                             (0,dict(plan=dict(r,revision=1))),(1,dict(plan=dict(r,changed=1)))]:
            b=list(a)
            b[index]=dict(a[index],**change)
            self.assertIsNone(plan.stable_intervals(b,{1:'movement'})['movement'])

    def test_select_worst_after_subtracting_observation(self):
        r,f=records()
        frames=[dict(f,frame=i,plan=r,elapsed=14000) for i in range(61)]
        frames[0].update(elapsed=14200,plan=dict(r,observer_us=400),
                         segments=dict(draw=10000,after_process=900))
        frames[-1].update(elapsed=14100,segments=dict(draw=10001,after_process=500))
        report=plan.remaining_work(frames)
        self.assertEqual((report['first'],report['last']),(1,60))
        self.assertEqual(report['all']['draw_over_10ms'],1)
        self.assertEqual(report['worst_60']['mean_us'],13531.67)
        self.assertEqual(report['worst_60']['outside_draw_us'],5498.32)
        with self.assertRaises(ValueError):
            plan.remaining_work(frames[:59])
        frames[1]['elapsed']=8400
        with self.assertRaises(ValueError):
            plan.remaining_work(frames)

    def test_clocks_use_only_section_interiors(self):
        samples=[[t+500,rate] for t,rate in [(200,1),(1500,2400),(3000,2450),(4900,60),
                                             (7200,800),(8000,0),(9000,700),(11200,2300)]]
        obs=dict(columns=['elapsed_ms','MHz'],observer_unix_s=1,samples=samples)
        receipt=dict(result=dict(process_observer=obs,engine_started_unix_s=1.25))
        frames=[dict(phase=i,elapsed=t*1000000) for i,t in [(1,4),(2,2),(3,4),(1,3)]]
        all_clocks,parts=plan.section_clocks(receipt,dict(start_ticks_us=250000),frames,
                                            {1:'movement',2:'return',3:'turns'})
        self.assertEqual(all_clocks['samples'],6)
        self.assertIsNone(parts['return'])
        self.assertEqual(parts['movement']['median'],2350)
        self.assertEqual(parts['turns'],dict(samples=1,min=800,median=800,max=800))

    def test_strict_history(self):
        r,_=records()
        data=packet(r)
        self.assertEqual(plan.decode(data,1),[r])
        for change in (dict(count=True),dict(count=2),dict(failures=1),dict(columns=plan.COLUMNS[::-1]),
                       dict(i32le_zlib='x'*699053),dict(sha256='0'*64),
                       dict(i32le_zlib=base64.b64encode(base64.b64decode(data['i32le_zlib'])+b'!').decode())):
            with self.assertRaises(ValueError):
                plan.decode(dict(data,**change),1)

    def test_exact_costs_and_offsets(self):
        r,f=records()
        plan.reconcile([r],[f])
        self.assertEqual(f['plan']['other_us'],90)
        data=plan.groups([f,dict(f,elapsed=16393,plan=dict(r,other_us=90,published=0))])
        self.assertEqual(data['publish_plus_0']['late'],1)
        self.assertEqual(data['all']['free_plan_and_check'],dict(over_10ms=2,late=0))
        self.assertEqual(data['publish_plus_1']['late'],0)
        self.assertIsNone(data['publish_plus_2'])

    def test_bad_publication_or_nested_timing(self):
        r,f=records()
        for k,value in [('pages',6),('members',5),('packing_us',100),('observer_us',76),('changed',0),
                        ('deferred',6),('published',0),('instances',3),('bytes',280),('applied',9),
                        ('frame',31),('buckets',4097),('plan_us',-1)]:
            with self.subTest(field=k),self.assertRaises(ValueError):
                plan.reconcile([dict(r,**{k:value})],[f])
        with self.assertRaises(ValueError):
            plan.reconcile([dict(r,revision=1),r],[f,f])

    def test_repeated_inputs_and_unfavorable_pair(self):
        r,_=records()
        v=fixture()
        v['windows'][1]['us']+=110
        v['windows'][4]['us']=1300
        test=plan.replay(v,[r])
        self.assertEqual(test['control_gap']['us'],110)
        self.assertEqual(test['changes']['reference_to_scratch']['us']['pairs'],[-300]+[200]*5)
        self.assertEqual(test['changes']['reference_to_planes']['us']['above_control_gap'],0)
        self.assertEqual(test['trials']['scratch']['total']['us'],5300)

    def test_reject_stale_reordered_or_partial_work(self):
        r,_=records()
        for change in (dict(views=[29]),dict(input=''),dict(comparisons=1),dict(tracked=48),
                       dict(transforms=49),dict(checked=0),dict(rejected=1),dict(repeats=200),
                       dict(allowance=800),dict(windows=fixture()['windows'][:-1])):
            with self.assertRaises(ValueError):
                plan.replay(dict(fixture(),**change),[r])
        for key in ('accepted','members','visible','lists','tests','plane_reads','growths','bytes'):
            v=fixture()
            v['work'][1][key]+=1
            with self.subTest(field=key),self.assertRaises(ValueError):
                plan.replay(v,[r])
        for change in (dict(mode=2),dict(peak=0),dict(us=0),dict(cycles=1.5),dict(cpu_us=-1)):
            v=fixture()
            v['windows'][0].update(change)
            with self.assertRaises(ValueError):
                plan.replay(v,[r])

    def test_matched_visits_separate_return_from_rotation(self):
        labels=['approach_1','settlement_return','settlement_turn','turn_reverse_repeat']
        data=dict(source='s',engine='e',route='saved',save='world',mode='reference')
        meta=dict(save_sha256='world',slot='a',route='r',sha256='first',
                  presentation=dict(window_size=[1920,1080],render_scale=1,renderer='forward_plus',
                                    adapter='same',debug_build=True),
                  phases=[dict(label=k,id=i) for i,k in enumerate(labels)])
        r,f=records()
        r['other_us']=90
        a=[dict(f,frame=i,plan=r,phase=i,steps=1,grounded=1,position=(0,0,i),yaw=0,
                draw_calls=16,primitives=30) for i in range(4)]
        b=[dict(u,plan=dict(r,plan_us=120)) for u in a]
        left=(data,meta,a)
        right=(dict(data,mode='scratch'),dict(meta,sha256='second'),b)
        match=plan.matched(left,right)
        self.assertEqual(match['turns']['count'],2)
        self.assertEqual(match['movement']['smaller_plan'],1)
        self.assertEqual(match['return']['equal_counts'],1)
        self.assertEqual(match['turns']['same_publication_counts']['count'],2)
        b[2]['plan']['published']-=1
        b[3]['plan']['restored']=0
        smaller=plan.matched(left,right)['turns']
        self.assertIsNone(smaller['same_publication_counts'])
        self.assertEqual(smaller['eligible']['count'],1)
        b[0]['position']=(0,0,.26)
        self.assertIsNone(plan.matched(left,right)['movement'])
        for change in (dict(mode='check'),dict(mode='verify'),dict(mode='overlap'),dict(mode='interrupt'),
                       dict(source='changed'),dict(engine='changed')):
            with self.assertRaises(ValueError):
                plan.matched(left,(dict(data,**change),right[1],b))


if __name__ == '__main__':
    unittest.main()
