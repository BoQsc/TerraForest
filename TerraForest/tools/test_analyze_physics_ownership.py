# SPDX-License-Identifier: 0BSD
"""Offline tests for ownership measurements. No engine, save or private capture required."""
import unittest
from unittest.mock import patch

import analyze_physics_ownership as p


def steps():
    sample = []
    for i in range(288):
        row = dict(index=i,residents=13,contacts=20,routes=6 if i in p.OFFSETS else 0,
                   scans=7,rays=14,sweeps=7,damage_milli=0)
        sample.append(row)
    return sample


def measurement(change=False):
    hashes = [[i*32+31,'B' if change and i>=6 else 'A','saved'] for i in range(9)]
    rows = steps()
    if change:
        rows[262]['contacts'] = 21
    return dict(hashes={'loaded':hashes},rows={'loaded':rows})


def cohort(owned):
    return dict(checks=[[i,195,0 if owned else 195,182,195,'1'*64]
                        for i in (-1,11,12,95,96,169,170,287)],
                cost=[100,200,0,1],subtotals=[80,160,0,1,20,40,0,0],objects=20,nodes=18,net=1000)


def window(end_min,end_max,total):
    return dict(before_min=end_min,before_max=end_max,server_qpc=total,
                after_min=total-end_max,after_max=total-end_min)


def totals(mode,qpc,cycles):
    data = {part+'_'+suffix:n for part in ('rig','attach','server')
            for suffix,n in [('cycles',cycles),('qpc',qpc)]}
    return dict(mode=mode,setup=data,focus=data,prefix=data)


class Ownership(unittest.TestCase):
    def test_exact_input_selection(self):
        rows = steps()
        self.assertEqual([x['index'] for x in p.matched(rows)],[12,96,170])
        for key in ('contacts','routes','scans','rays','sweeps','residents'):
            changed = steps()
            changed[96][key] += 1
            with self.assertRaisesRegex(ValueError,'matching work'):
                p.matched(changed)
        rows[4]['routes'] = 6
        with self.assertRaises(ValueError):
            p.matched(rows)

    def test_historical_target_rejects_unobserved_registration(self):
        row = dict(tick=2360,residents=13,contacts=20,route_units=6,rays=14,sweeps=7,body_ticks=13,
                   roster_delta=0,multiple=False,next_physics=False,groups=2,selection_queries=0,
                   body_builds=1,body_evictions=0,shape_builds=0,shape_reuses=0)
        tick = dict(tick=2360,allowed=7,rejected=0,shapes=7)
        with (patch.object(p.bounds,'pinned_surveys',return_value={'Settlement':[row]}),
              patch.object(p.survey,'read_run',return_value=({'tick_trace':{}},None)),
              patch.object(p.survey,'steps',return_value=([tick],None))):
            with self.assertRaisesRegex(ValueError,'historical registration'):
                p.target()

    def test_snapshot_identity_and_attachment(self):
        for owned in (True,False):
            p.membership(cohort(owned),owned)
        for k in range(6):
            row = cohort(True)
            row['checks'][2][k] = '2'*64 if k==5 else 1
            with self.assertRaises(ValueError):
                p.membership(row,True)
        row = cohort(True)
        row['subtotals'][4] = 81
        with self.assertRaisesRegex(ValueError,'setup accounting'):
            p.membership(row,True)

    def test_matching_prefix_does_not_erase_later_failure(self):
        a,b = measurement(),measurement(True)
        changes = p.certify_prefix(a,b,'loaded')
        self.assertEqual((changes['count'],changes['first'][0]),(1,262))
        self.assertIn('loaded live block ending 223',p.parity(
            dict(rows={**b['rows'],'bare':steps()},hashes={**b['hashes'],'bare':[]}),
            dict(rows={**a['rows'],'bare':steps()},hashes={**a['hashes'],'bare':[]})))

    def test_unequal_early_movement_or_work_invalidates_timing(self):
        a,b = measurement(),measurement(True)
        b['rows']['loaded'][171]['scans'] = 4
        with self.assertRaisesRegex(ValueError,'work inside'):
            p.certify_prefix(a,b,'loaded')
        b = measurement(True)
        b['hashes']['loaded'][5][1] = 'other'
        with self.assertRaisesRegex(ValueError,'outcomes inside'):
            p.certify_prefix(a,b,'loaded')

    def test_changes_in_saved_bones_cannot_hide_behind_contacts(self):
        a,b = measurement(),measurement(True)
        b['hashes']['loaded'][8][2] = 'unequal rig motion'
        with self.assertRaises(ValueError):
            p.certify_prefix(a,b,'loaded')

    def test_competing_handoff_bounds(self):
        a,b = window(40,85,100),window(42,72,80)
        self.assertEqual(p.handoff_difference(a,b),(-23,52))
        self.assertEqual(p.handoff_difference(window(25,25,40),window(30,30,40)),(5,5))
        a['after_max'] += 1
        with self.assertRaises(ValueError):
            p.handoff_difference(a,b)

    def test_both_measures_strict_and_nonzero_floor(self):
        a,b = totals('A',100,200),totals('B',90,190)
        limits = p.thresholds([a,totals('A',110,207)])
        self.assertFalse(p.savings(a,b,limits)['registration']['clears'])
        b = totals('B',89,193)
        self.assertFalse(p.savings(a,b,limits)['matched']['clears'])
        self.assertTrue(p.savings(a,b,p.thresholds([a,a]))['matched']['clears'])
        self.assertFalse(p.savings(a,totals('B',99,198),p.thresholds([a,a]))['matched']['clears'])
        with self.assertRaises(ValueError):
            p.savings(b,a,limits)

    def test_duplicated_or_stale_tables(self):
        text = '<!-- rig:x -->\nvalue\n<!-- /rig:x -->'
        p.verify_document(text,dict(x='value'))
        for bad in (text+text,text[:-1],text.replace('value','old')):
            with self.assertRaises(ValueError):
                p.verify_document(bad,dict(x='value'))
