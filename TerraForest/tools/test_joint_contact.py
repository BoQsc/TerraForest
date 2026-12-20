# SPDX-License-Identifier: 0BSD
"""Offline regression checks for coupled contact ownership and diagnostics."""
from copy import deepcopy
import json
import math
import unittest
from unittest.mock import patch

import analyze_joint_contact as review
import read_joint_contact as jc
import run_joint_piles as trial
import run_joint_wake as probe


def record():
    # A full pile, a single child and parent, a singleton woken by
    # another articulation, a full tree and the withdrawal.
    rows=[
        [5,120,112,8,0,0,3,7,0,2,4,3,.019,.02,8500,[15]*8],
        [727,2,1,1,0,1,1,0,0,0,0,1,.012,.02,4200,[0]*6+[2,0]],
        [728,16,14,2,1,1,1,1,1,0,0,0,.01,.012,3200,[0]*6+[15,1]],
        [729,30,28,2,0,0,3,1,0,0,0,0,.011,.02,2600,[0]*6+[15,15]],
        [967,120,112,8,0,0,0,1,0,0,0,0,.015,0.,1500,[15]*8]]
    t=dict(version=2,active=1,fault=0,fault_frame=0,spaces=1090,bound=5,frames=5,
           first=5,last=967,partial_frames=2,first_partial=727,last_partial=728,after_partial=2,
           peak_active=120,union_actors=255,supported_frames=1,plane_min=-.12,plane_max=0.,slop=.02,
           islands=5,velocity=80,position=40,split=24,points=5,loaded=2,vertices=6800,
           gap_in=.08,gap_out=.019,depth_in=.041,depth_out=.02,shift=.032,closing=1.5,pin_error=1.e-6,
           linear_error=2.e-8,angular_error=3.e-8,energy_gain=0.,horizontal_error=1.e-7,downward=3.e-7,
           work=-12.,normal=1.4,bytes=222016,ns=[1900,4000,8000,8000,8500])
    t.update({k:sum(r[i] for r in rows)*(24 if k=='partial' else 1) for i,k in enumerate(jc.FIELDS,1)})
    return t,rows


def log(t,rows=None,wake=False):
    lines=['TF_JOINT '+json.dumps(t)]
    if rows is not None:
        lines.append('TF_CONTACT_HISTORY '+json.dumps(rows))
    if wake:
        lines.append('PHYSICAL_PARTIAL [722,727,6,"Head",1]')
    return '\n'.join(lines)


class Contact(unittest.TestCase):
    def setUp(self):
        self.t,self.rows=record()

    def test_graph_history_and_rejoin(self):
        text=log(self.t,self.rows,True)
        self.assertEqual(trial.telemetry(text,'partial_coupled'),self.t)
        jc.check_run(text,self.t,'partial_coupled','ground_pile',dict(steps=1082,cases=[1,2,3],failure=[]))
        self.assertEqual(len(jc.traversal(text)),5)
        rows=deepcopy(self.rows)
        rows[0][14]+=1000
        self.assertEqual(jc.traversal(text),jc.traversal(log(self.t,rows)))
        rows[1][15].reverse()
        self.assertNotEqual(jc.traversal(text),jc.traversal(log(self.t,rows)))

    def test_missing_or_unexpected_step(self):
        for rows in (None,[],self.rows[1:],self.rows[::-1],self.rows+[self.rows[-1]]):
            self.assertRaises(ValueError,trial.telemetry,log(self.t,rows),'coupled')
        text=log(self.t,self.rows)
        self.assertRaises(ValueError,trial.telemetry,text+'\n'+text.splitlines()[1],'coupled')
        for mode in ('steam','tree','control','partial_control'):
            self.assertRaises(ValueError,trial.telemetry,text,mode)

    def test_reject_stale_counts_and_unbalanced_physics(self):
        for k,v in (('frames',6),('islands',1),('partial',49),('version',1),('velocity',79),('position',39),
                    ('split',25),('normal',-1.),('work',1.),('gap_out',.079),('depth_out',.021),('points',2),
                    ('slop',.08),('fault',2),('fault_frame',729),('peak_active',119),('union_actors',254),
                    ('free_ends',0),('singles',0),('ground',9),('partial_frames',1),('after_partial',1),
                    ('first_partial',728),('supported_frames',0),('bytes',256*1024),('ns',[1]*5),
                    ('linear_error',1.e-4),('angular_error',2.e-5),('pin_error',1.e-3),('energy_gain',.001),
                    ('horizontal_error',.0001),('downward',.01),('shift',float('nan')),('plane_min',-.2)):
            with self.subTest(field=k):
                self.assertRaises(ValueError,trial.telemetry,log(self.t|{k:v},self.rows),'coupled')

    def test_forest_integrity_beyond_aggregate_totals(self):
        for i,k,v in ((0,1,119),(1,5,0),(2,6,-1),(2,8,2),(2,4,2),(3,2,27),(3,3,1),
                      (4,13,.08),(4,15,[16]*7+[8]),(4,15,[0]*8)):
            rows=deepcopy(self.rows)
            rows[i][k]=v
            self.assertRaises(ValueError,jc.validate_history,rows,self.t)

    def test_inactive_control_must_be_empty(self):
        t=dict.fromkeys(self.t,0)|dict(version=2,spaces=1089,bytes=self.t['bytes'],ns=[0]*5)
        self.assertEqual(trial.telemetry(log(t),'control'),t)
        self.assertEqual(trial.telemetry(log(t,None,True),'partial_control'),t)
        for k in ('bound','vertices','slop','work','partial','first','ground','linear_error'):
            self.assertRaises(ValueError,trial.telemetry,log(t|{k:1}),'control')
        self.assertRaises(ValueError,trial.telemetry,log(t,[]),'control')

    def test_partial_wake_requires_a_single_body_and_rejoin(self):
        case=dict(steps=1082,failure=[],cases=[1,2,3])
        text=log(self.t,self.rows,True)
        for bad in (text.replace('Head','Spine2'),text.replace('727,6','727,7'),text.replace('Head",1','Head",2'),
                    log(self.t,self.rows),text.replace('722,727','724,729')):
            self.assertRaises(ValueError,jc.check_run,bad,self.t,'partial_coupled','ground_pile',case)
        self.assertRaises(ValueError,jc.check_run,text,self.t,'coupled','ground_pile',case)
        self.assertRaises(ValueError,jc.check_run,text,self.t,'partial_control','pile',case)
        self.assertRaises(ValueError,jc.check_run,text,self.t|{'after_partial':0},
                          'partial_coupled','ground_pile',case)

    def test_motion_and_withdrawal_endpoints_are_distinct(self):
        def rejected(t,reason):
            return dict(steps=t,failure=['ground_pile',t,111,t+4,reason])
        self.assertEqual(trial.observations(rejected(1082,['withdrawal',5,.06])),1082)
        self.assertEqual(trial.observations(rejected(45,[3,['motion',50,[13,0,0,0]]])),46)

    def test_owner_assignment_may_be_ambiguous_but_must_be_consistent(self):
        body=tuple(range(15))
        flags={0:[body]*8,1:[body]+[()]*7,2:[()]*4+[(2,)]+[()]*3,3:[()]*8}
        order=[0]*8
        order[6]=15
        counts={0:[15]*8,1:order,2:[0,1]+[0]*6,3:order}
        result=review.occupants(flags,counts)
        self.assertEqual((result['possible_mappings'],result['same_population'],result['excess']),
                         (720,3,15))
        for bad in (counts|{2:order},counts|{2:[0]*8},counts|{0:[15]*7+[14]}):
            self.assertRaises(ValueError,review.occupants,flags,bad)

    def test_head_probe_cannot_diverge_at_settle(self):
        for step,label in ((721,'wake/4'),(722,'solve/7'),(722,'wake/6')):
            key=['ground_pile',step,label]
            with patch.object(review.piles,'first_difference',return_value=[5787,key,key,22]):
                if label=='wake/6':
                    self.assertEqual(review.probe_prefix('a','b'),5787)
                else:
                    self.assertRaises(ValueError,review.probe_prefix,'a','b')

    def test_motion_bound_uses_final_drift_and_is_rotation_safe(self):
        zero=(0.,0.,0.)
        a=[zero,(1.,0.,0.),(0.,1.,0.),(0.,0.,1.),zero,zero]
        b=[(.10,0.,0.),*a[1:4],(6.,0.,0.),zero]
        self.assertAlmostEqual(review.movement(a,b),0.)
        b[4]=zero
        self.assertAlmostEqual(review.movement(a,b),.10)
        b[1]=(0.,1.,0.)
        b[2]=(-1.,0.,0.)
        b[0]=(.1,.05,-.12)
        self.assertAlmostEqual(review.movement(a,b),.12)
        for point in (zero,(.1,.2,.3),(-.1,.07,.55),(-.09,.08,.08)):
            self.assertLessEqual(review.movement(a,b),math.dist(
                review.audit.project(a[:4],point),review.audit.project(b[:4],point))+1e-10)
        self.assertRaises(ValueError,review.movement,a,b,0)

    def test_interior_and_separating_axis_certificates_are_distinct(self):
        body=[(0.,0.,0.),(1.,0.,0.),(0.,1.,0.),(0.,0.,1.)]
        for tetra in ([0,1,2,3],[2,1,0,3]):
            sep,faces=review.witness(body,[(.10,.10,.10)],0,tetra)
            self.assertLess(sep,0.)
            self.assertAlmostEqual(min(faces),100.)
            sep,faces=review.witness(body,[(1.2,0.,0.),(1.3,0.,0.)],0,tetra)
            self.assertGreaterEqual(sep,199.99)
            self.assertLess(min(faces),0.)
            _,boundary=review.witness(body,[(0.,.1,.1)],0,tetra)
            self.assertAlmostEqual(min(boundary),0.)
        self.assertRaises(ValueError,review.witness,body,body,1,[0,0,1,2])
        self.assertRaises(ValueError,review.witness,body[:3]+[(1.,1.,0.)],body,1,[0,1,2,3])

    def test_accounting_uses_same_step_then_optimal_binding_credit(self):
        samples=[(1,2_000_000),(2,5_000_000),(3,3_000_000),(4,3_500_000),(5,3_000_001)]
        credits={1:5_000_000,2:500_000,4:499_999}
        result=review.account(samples,10**9,credits,2)
        self.assertEqual((result['raw'],result['after'],result['beyond']),(3,3,1))
        self.assertAlmostEqual(result['remaining_ms'],1.5)
        self.assertEqual(review.account(samples,10**9,credits,1)['beyond'],2)
        self.assertEqual(review.account(samples,10**9,credits,1_500_002)['beyond'],0)
        self.assertRaises(ValueError,review.account,samples,10**9,{3:-1},0)

    def test_partial_reference_is_exact_and_never_treated_as_a_pass(self):
        data=dict(rows=8322,steps=1037,
                  failure=['ground_pile',1037,8322,1042,[6,['joint',1042,'Physical_RightHand',.173243075609207]]])
        row=(probe.REFERENCE,{},probe.DIGEST,data)
        probe.original(row)
        for bad in ((probe.REFERENCE,{},'changed',data),('other',{},probe.DIGEST,data),
                    row[:3]+(data|{'failure':[]},),row[:3]+(data|{'steps':1038},)):
            self.assertRaises(ValueError,probe.original,bad)
        for ids in ([],[probe.REFERENCE]*6,['a','b','c','d'],[probe.REFERENCE,'a','b']):
            self.assertRaises(ValueError,probe.schedule,ids)



if __name__=='__main__':
    unittest.main()
