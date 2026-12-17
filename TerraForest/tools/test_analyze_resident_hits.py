# SPDX-License-Identifier: 0BSD
"""Adversarial checks on the offline reader. No engine or local receipts needed."""
from copy import deepcopy
import unittest

import analyze_resident_hits as h


A,B = 'a'*64,'b'*64
CLOCK = [40,12,0,0,0,0,64,0]


def trial(n,loot=-1):
    return [[A,n,['torso']*n+['']*(27-n),int(n>0)],A,loot]


def fixture(mode='actor'):
    actor = mode=='actor'
    visible = trial(10)
    missing = trial(0)
    missing[1] = B
    rules = dict(membership={p:[p,A] for p in h.PARTS},tie=[True]*3,rejected=[True]*3,
                 same_tick=[A,B,True],suspended=True,delivery=[A,True,B,False,[['torso',178]]],
                 door=['solid world object blocked contact',True,A,True,'torso'],
                 absent=[63,0,visible,deepcopy(visible) if actor else missing],
                 art=[.7,visible,deepcopy(visible) if actor else missing])
    data = dict(mode=mode,observations=[],rules=rules,shadow=[],memory=[[1]*4 for _ in h.LABELS],
                peak=1,tracks={},motion=[],clips=[],strikes=[],
                startup=([[0,0]] if mode=='control' else [[1,17]])*5)
    for i,(name,count) in enumerate(zip(h.LABELS,h.EXPECTED,strict=True)):
        corpse = 3<=i<=8
        shown = trial(count,1 if corpse else -1)
        if i==0:
            shown[0][3] += 480592-len(h.LABELS)
        hidden = deepcopy(shown) if actor else trial(0,0 if corpse else -1)
        row = dict(label=name,visible=shown,hidden=hidden,input=A,morphs=[0]*7,first=[B],repeat=[B],
                   single=CLOCK[:],rays=CLOCK[:],attacks=CLOCK[:])
        if mode!='control':
            row.update(cache=dict(selected=actor,arrays=14,bytes=144984,builds=14,reused=1,
                                  reads=2,vertices=12082,triangles=20,revisions=1))
        if mode=='shadow':
            data['shadow'].append([name,[],True])
        data['observations'].append(row)
    if actor:
        rules['no_draw'] = [deepcopy(data['observations'][16]['visible']),deepcopy(visible)]
    for clip in h.CLIPS:
        data['tracks'][clip] = [1]*7 if mode=='control' else []
        data['motion'].append([clip,CLOCK[:],A])
        for t in h.PHASES:
            data['clips'].append([clip,t,[0]*7,[A]*14,[] if mode=='control' else [A]*14])
            data['strikes'].append([CLOCK[:],A])
    return data


class HitProof(unittest.TestCase):
    def test_control_failure_and_corrected_query_match_same_visible_oracle(self):
        ref = h.verify_hits(fixture('control'),'control')
        for mode in ('shadow','actor'):
            h.same_outputs(ref,h.verify_hits(fixture(mode),mode),'fixture')

    def test_positive_hit_required_even_if_both_views_miss(self):
        data = fixture()
        data['observations'][0].update(visible=trial(0),hidden=trial(0))
        with self.assertRaisesRegex(ValueError,'Lost hit'):
            h.verify_hits(data,'actor')

    def test_changed_normal_or_position_despite_same_part_and_count(self):
        ref = h.verify_hits(fixture('control'),'control')
        data = fixture()
        for k in ('visible','hidden'):
            data['observations'][4][k][0][0] = B
        with self.assertRaisesRegex(ValueError,'Changed observed'):
            h.same_outputs(ref,h.verify_hits(data,'actor'),'fixture')

    def test_missing_body_and_channel(self):
        for op in ('membership','tracks','clips','shadow'):
            data = fixture('shadow')
            if op=='membership':
                del data['rules']['membership']['hand_r']
            elif op=='tracks':
                data['tracks'][h.CLIPS[1]] = [0]*7
            elif op=='clips':
                data['clips'][5][4][3] = B
            else:
                data['shadow'][2][1].append('head')
            with self.subTest(op=op),self.assertRaises(ValueError):
                h.verify_hits(data,'shadow')

    def test_visibility_eligibility_and_lifetime_are_separate(self):
        for rule,index,value in [('tie',2,False),('rejected',1,False),('door',1,False),('door',3,False),
                                 ('absent',1,1),('delivery',3,True),('delivery',4,[['torso',178]]*2),
                                 ('same_tick',1,A),('no_draw',0,trial(0))]:
            data = fixture()
            data['rules'][rule][index] = value
            with self.subTest(rule=rule,index=index),self.assertRaises(ValueError):
                h.verify_hits(data,'actor')

    def test_corpse_and_attack_must_survive_hidden_view(self):
        for field in (1,2):
            data = fixture()
            data['observations'][8]['hidden'][field] = B if field==1 else 0
            with self.subTest(field=field),self.assertRaisesRegex(ValueError,'host result'):
                h.verify_hits(data,'actor')

    def test_original_defect_must_be_observed(self):
        data = fixture('control')
        row = data['observations'][1]
        row['hidden'] = row['visible']
        with self.assertRaises(ValueError):
            h.verify_hits(data,'control')

    def test_wrong_owner_and_missing_clocks(self):
        for key in ('cache','startup','time'):
            data = fixture()
            if key=='cache':
                data['observations'][5]['cache']['selected'] = False
            elif key=='startup':
                data['startup'][0] = [0,0]
            else:
                data['strikes'][2][0][1] = 0
            with self.subTest(key=key),self.assertRaises(ValueError):
                h.verify_hits(data,'actor')

    def test_three_ms_is_inclusive_and_no_discarded_tail(self):
        rows = [[n,*CLOCK[1:]] for n in [30_000]*99+[30_001]]
        out = h.summary(rows,10_000_000)
        self.assertEqual((out['p99_ms'],out['max_ms'],out['over_3ms']),(3,3.0001,1))
        self.assertEqual(out['nodes_bytes_objects'],[0,6400,0])

    def test_pair_direction_and_baseline_noise(self):
        def sample(mode,n):
            return dict(mode=mode,**{k:dict(ms=n,main_Mcycles=n) for k in
                        ('single','rays','attacks','strikes','motion','admission','start','steps')})
        cases = dict(controls=[sample('control',10),sample('control',12)],
                     owner=[{},sample('control',10),sample('actor',5),sample('actor',9),sample('control',11)])
        result = h.report(cases)['rays']['ms']
        self.assertEqual(result['savings'],[5,2])
        self.assertFalse(result['both_above_noise'])
        cases['owner'][3] = sample('actor',8)
        self.assertTrue(h.report(cases)['rays']['ms']['both_above_noise'])

    def test_invalid_fresh_receipts_rejected_before_io(self):
        for ids in (['../sample']*5,['20001231T235959123456Z']*5):
            with self.assertRaises(ValueError):
                h.repeats(ids)


if __name__=='__main__':
    unittest.main()
