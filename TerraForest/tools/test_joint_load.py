# SPDX-License-Identifier: 0BSD
"""Offline validations for pile measurements and recorded rejection boundaries."""
import json
import math
import unittest
from unittest.mock import patch

import analyze_joint_piles as analysis
import check_joint_load as core
import run_joint_piles as loads


class TreeChecks(unittest.TestCase):
    def test_exact_pins_conserve_centroid_on_branches(self):
        for slot in range(1,15):
            gaps=[core.ORIGIN]*15
            gaps[slot]=(.15,-.12,.025)
            changes=core.reference(gaps)
            self.assertLess(math.hypot(*core.weighted(changes)),1e-14)
            for i in range(1,15):
                error=core.minus(core.plus(gaps[i],changes[i]),changes[core.PARENTS[i]])
                self.assertLess(math.hypot(*error),1e-14)

    def test_work_is_minimal_among_rigid_translations(self):
        d=[(i*.004,-i*.006,(-1)**i*.01) for i in range(15)]
        moves=core.reference(d)
        def work(shift):
            return sum(m*math.hypot(*core.plus(shift,c))**2 for m,c in zip(core.MASS,moves))
        for t in ((.1,0,0),(-.04,-.07,0),(0,0,-.1)):
            self.assertGreater(work(t),work(core.ORIGIN))

    def test_floor_depth_respects_body_orientation_and_lowered_floor(self):
        pose=[(0,0,0),(0,1,0),(-1,0,0),(0,0,1)]
        cloud=(.3,[(-.2,.06,.02),(.11,-.06,.02)])
        self.assertAlmostEqual(analysis.depth(cloud,pose,0.),200)
        self.assertAlmostEqual(analysis.depth(cloud,pose,-.12),80)
        pose[0]=(0,1,0)
        self.assertEqual(analysis.depth(cloud,pose,0.),0.)
        pose[0]=(51,0,0)
        self.assertRaises(ValueError,analysis.depth,cloud,pose,0.)

    def test_floor_lift_includes_existing_gap_and_all_branches(self):
        axes=[(1,0,0),(0,1,0),(0,0,1)]
        poses=[]
        links=[]
        for i in range(15):
            poses.extend([(0,i*.001,0),*axes,core.ORIGIN,core.ORIGIN])
            if i:
                links.append((6*i,6*core.PARENTS[i],core.ORIGIN,core.ORIGIN,core.NAMES[i]))
        distance=[3,4,5,5,6,7,5,6,7,4,5,6,2,1,0]
        result=analysis.lift_bound(poses,links,[1]*15,14)
        self.assertAlmostEqual(result['zero_gap_mm'],-7)
        self.assertAlmostEqual(result['limit_mm'],80*sum(distance)/15-7)
        self.assertRaises(ValueError,analysis.lift_bound,poses,links[:-1],core.MASS,14)

    def test_motion_bound_counts_translation_along_the_rotation_axis(self):
        pose=[(0,0,0),(1,0,0),(0,1,0),(0,0,1)]
        translated=[(.04,0,0),*pose[1:]]
        twist=[(.04,0,.06),(0,1,0),(-1,0,0),(0,0,1)]
        self.assertAlmostEqual(analysis.motion_bound(pose,translated),.04)
        self.assertAlmostEqual(analysis.motion_bound(pose,twist),.06)
        for offset in ((0,0,0),(.02,.07,.09),(.99,0,0),(-.01,.5,.5)):
            self.assertLessEqual(analysis.motion_bound(pose,twist),
                math.dist(analysis.audit.project(pose,offset),analysis.audit.project(twist,offset)))
        self.assertIsNone(analysis.closing_motion({}))
        self.assertRaises(ValueError,analysis.closing_motion,{(0,'Hips'):{692:pose}})

    def test_sleep_rejection_has_no_phantom_723rd_observation(self):
        data=dict(rows=5787,steps=722,contacts=942,
                  failure=['pile',722,5787,726,['settling',0,120]],
                  cases=[['pile','settle',0,722,120,0,942,[20.,47.,.91,.06043]]])
        self.assertEqual(loads.observations(data),722)
        self.assertEqual(loads.observations(dict(steps=1082,failure=[])),1082)
        self.assertEqual(loads.observations(dict(steps=53,
            failure=['pile',53,438,58,[4,['joint',58,'Physical_RightLeg',.09371]]])),54)
        loads.verify_settle_rejection(data,'','pile')
        for bad in [data|{'rows':5786},data|{'contacts':943},
                data|{'failure':['pile',722,5787,727,['settling',0,120]]},
                data|{'failure':['pile',722,5787,726,['settling',120,120]]}]:
            self.assertRaises(ValueError,loads.verify_settle_rejection,bad,'','pile')
        self.assertRaises(ValueError,loads.verify_settle_rejection,data,'PHYSICAL_DROP []','pile')
        data['cases'][0][7][-1]=.08
        self.assertRaises(ValueError,loads.verify_settle_rejection,data,'','pile')

    def report(self):
        return dict(version=1,active=1,fault=0,spaces=40,frames=4,first=16,last=22,peak_trees=3,
                    trees=10,interfaces=9,velocity=160,position=80,iterations=96,split=48,
                    ns=[8700,9000,8000,16000],bytes=124300,gap_in=.12,gap_out=1e-7,
                    correction=.03,pin_rate=1e-6,centroid=1e-8,rate_in=3.0,work=-21.0,
                    linear_error=2e-8,angular_error=1e-7,energy_error=1e-8)

    def test_reject_incomplete_or_invalid_observations(self):
        row=self.report()
        def log(v):
            return 'TF_JOINT '+json.dumps(v)+'\n'
        self.assertEqual(loads.telemetry(log(row),'tree'),row)
        self.assertIsNone(loads.telemetry('normal run','steam'))
        for mode,text in (('tree',''),('tree',log(row)*2),('steam',log(row)),('control',log(row))):
            self.assertRaises(ValueError,loads.telemetry,text,mode)
        for key,value in (('trees',14),('split',53),('iterations',123),('frames',2),
                          ('first',22),('active',0),('fault',2),('velocity',159),('position',79),
                          ('interfaces',0),('bytes',500000),('ns',[0]*4),('gap_out',.08),
                          ('pin_rate',float('nan')),('centroid',.0001),('gap_in',float('inf')),
                          ('linear_error',1e-4),('angular_error',2e-5),('work',1.),('energy_error',.01)):
            with self.subTest(field=key):
                self.assertRaises(ValueError,loads.telemetry,log(row|{key:value}),'tree')

    def test_solver_fault_always_stops_even_after_a_passed_room(self):
        record=self.report()|{'fault':2}
        log='TF_JOINT '+json.dumps(record)
        self.assertEqual(loads.solver_report(log,'tree')['fault'],2)
        self.assertRaises(ValueError,loads.telemetry,log,'tree')
        rows=['a','b','c','d']
        with patch('builtins.print'),patch.object(loads,'read',return_value=('a',{},'hash',{'failure':[]})), \
                patch.object(loads,'console',return_value=log), \
                patch.object(loads,'first_change',return_value=(0,0,0)), \
                patch.object(loads.audit,'reconstruct',return_value={'pile':{'joints':121184,'peak':(.04,)}}):
            self.assertFalse(loads.batch('pile',True,rows))
            self.assertRaises(ValueError,loads.batch,'pile',True,rows+['e'])

    def test_reject_intervention_in_reference(self):
        row={k:0 for k in self.report()}
        row.update(version=1,spaces=50,bytes=100000,ns=[0]*4)
        self.assertEqual(loads.telemetry('TF_JOINT '+json.dumps(row),'control'),row)
        for name in ('velocity','position','interfaces','correction'):
            self.assertRaises(ValueError,loads.telemetry,'TF_JOINT '+json.dumps(row|{name:1}),'control')



if __name__=='__main__':
    unittest.main()
