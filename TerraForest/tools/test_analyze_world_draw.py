# SPDX-License-Identifier: 0BSD
"""Offline tests for same-draw collision publication and independent receipt failures."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import analyze_world_draw as x
from test_analyze_world_handoff import complete_run


def data(trial=False, deep=False, load='pressure'):
    d = complete_run(True, deep)
    dc = d['draw_cost'] = dict(trial=trial, publications=96, rows=[])
    if load == 'pressure':
        p = d['publication']
        if trial:
            p['work'] = [814,828,167,167,11,448]
        if deep:
            if trial:
                p.update(audit='e'*64, bursts=[v for event in x.EVENTS.values() for v in event])
            dc.update(capacity=[320,320,384 if trial else 640,320], membership='1'*64, contact='2'*64,
                      rays=1960, hits=373, geometries=1125)
    else:
        d.pop('publication')
    for i, row in enumerate(x.b.rows(d['samples'], 27, 128)[:96], 1):
        command = [row[5]+20,row[5]+50,80,0] if load == 'pressure' and i in x.EVENTS else [0]*4
        plan = x.PLANNING.get(i,0)
        if deep:
            d['handoff']['details'][(i-1)*12] = plan
        dc['rows'].extend([row[3]+10,row[3]+30,50,0,*command,30,0,0,0,2,1,*row[:2],plan,1,2])
    return d


def run(i=0, trial=False, deep=False, load='pressure'):
    raw = data(trial, deep, load)
    mode = ('deep-' if deep else '') + ('owned' if trial else 'reference')
    trace, spans = x.validate(raw, load, mode)
    return dict(id=str(i+100), start=2*i+1, end=2*i+2, data=raw, trace=trace, spans=spans,
                rss=1000, private=2000, pin='same', mode=mode)


class CollisionDraw(unittest.TestCase):
    def test_exact_work_and_old_contract(self):
        for load in ('small','pressure'):
            for deep in (True, False):
                a, d = (run(trial=t, deep=deep, load=load)['data'] for t in (False, True))
                x.compare(a, d)
                x.scene.validate(a, load, 'deep-owned' if deep else 'owned', surfaces=True)
                if load == 'pressure':
                    with self.assertRaises(ValueError):
                        x.scene.validate(d, load, 'deep-owned' if deep else 'owned', surfaces=True)

    def test_reject_changed_geometry_schedule_and_jolt_membership(self):
        for a,b in zip(x.pub.EVENTS.values(),x.EVENTS.values(),strict=True):
            self.assertEqual(a[:4], b[:4])
            self.assertEqual(sum(a[4:]), sum(b[4:]))
        for field in range(6):
            d = data(True, True)
            # Same total on both turns, changed first allocation or selection.
            burst = d['publication']['bursts']
            burst[42+field] += 1
            burst[48+field] -= 1
            with self.assertRaises(ValueError):
                x.validate(d,'pressure','deep-owned')
        for k in ('membership','contact'):
            d = data(True, True)
            d['draw_cost'][k] = 'a'*64
            with self.assertRaises(ValueError):
                x.compare(data(False,True), d)
        for k,v in [('hits',372),('rays',1959),('geometries',1124),('capacity',[320,320,320,320]),
                    ('trial',False),('publications',95)]:
            d = data(True, True)
            d['draw_cost'][k] = v
            with self.assertRaises(ValueError, msg=k):
                x.validate(d,'pressure','deep-owned')

    def test_missed_call_and_reversed_counter(self):
        for k,v in [(0,0),(1,123700),(2,0),(3,-1),(4,0),(5,123990),(6,0),(7,1),(8,41),
                    (9,-1),(10,1),(11,2),(14,99),(15,11),(16,0),(17,-1),(18,-1)]:
            d = data()
            d['draw_cost']['rows'][k] = v
            with self.assertRaises(ValueError, msg=str(k)):
                x.validate(d,'pressure','reference')
        d = data()
        d['draw_cost']['rows'][x.WIDTH+6] = 50
        with self.assertRaises(ValueError):
            x.validate(d,'pressure','reference')

    def test_hold_spills_one_turn_without_changing_total(self):
        d = data()
        d['draw_cost']['rows'][54*x.WIDTH+16] = 1
        d['draw_cost']['rows'][55*x.WIDTH+16] = 10
        with self.assertRaisesRegex(ValueError,'planning changed at 55'):
            x.validate(d,'pressure','reference')

    def test_both_turns_commands_admission_and_edits(self):
        r = x.costs(run(trial=True))
        self.assertEqual(r['ledger'][10], 350)
        self.assertEqual(r['ledger'][r['shared']], 300)
        self.assertEqual(r['with_plans'][r['shared']], 360)
        self.assertEqual(r['metrics']['translation.models'], (200,1))
        self.assertEqual(r['metrics']['translation.commands'], (100,1))
        self.assertEqual(r['metrics']['translation.prep_cycles'], (320,1))
        self.assertEqual(sum(r['ledger'].values()), 200+96*120+10*30+2*24)
        self.assertEqual(r['metrics']['models.positive_bytes'], (192,96))
        self.assertEqual(len([s for spans in r['cells'].values() for s in spans if s[0]=='main']), 96)
        self.assertEqual(x.side([r],[0])['missed'], [])

    def test_over_budget_only_together(self):
        r = run()
        for i in (69,70):
            row = list(r['trace'][i])
            for j in range(8,14):
                row[j] += 3600
            r['trace'][i] = tuple(row)
        s = x.costs(r)
        self.assertEqual(x.side([s],[0])['missed'], [])
        self.assertEqual(s['ledger'][s['shared']], 7500)
        r['data']['draw_cost']['rows'][70*x.WIDTH+5] += 1
        result = x.side([x.costs(r)],[0])
        self.assertEqual(result['full']['over'], 0)
        self.assertEqual(result['missed'][0]['entries'], [('main',70,3750),('main',71,3751)])
        self.assertEqual(result['peak']['cost'],7501)

    def test_planning_is_charged_once_and_cannot_exceed_host(self):
        d = data()
        d['draw_cost']['rows'][18] = 100
        with self.assertRaisesRegex(ValueError,'outside host'):
            x.validate(d,'pressure','reference')
        # A long host with high route cost can exhaust the draw by itself.
        r = run()
        r['data']['draw_cost']['rows'][18] = 780
        row = list(r['trace'][0])
        for j in range(6,14):
            row[j] += 8000
        r['trace'][0] = tuple(row)
        s = x.costs(r)
        report = x.side([s],[0])
        self.assertEqual(report['missed'], [])
        issue, = report['with_plans_late']
        self.assertEqual(issue['total'],350+10+7800)
        self.assertEqual(issue['remaining'],-310)
        self.assertEqual(issue['excess'],660)
        self.assertEqual(report['movement_with_plans'],[360])

    def test_isolation_and_cross_build_guards(self):
        old = [dict(run(i),pin=x.BASE) for i in range(2)]
        proof = [run(i+2, i >= 2, True) for i in range(4)]
        pairs = [run(i+6,side == 'owned') for i,side in enumerate(x.b.SERIES['pairs'])]
        result = x.reconcile(old, proof, pairs)
        self.assertEqual(result['reference']['steps'],480)
        self.assertEqual(result['trial']['edited']['count'],120)
        self.assertEqual(result['trial']['movement'],[300]*5)
        for changes in (dict(pin='changed'),dict(mode='owned'), dict(start=proof[-1]['end']-.1)):
            with self.assertRaises(ValueError):
                x.reconcile(old,proof,[dict(pairs[0],**changes),*pairs[1:]])
        mixed = deepcopy(proof)
        mixed[2]['data']['draw_cost']['contact']='e'*64
        with self.assertRaises(ValueError):
            x.reconcile(old,mixed,pairs)

    def test_only_collision_switch_varies(self):
        args = ['godot', '--path', 'project', '--log-file', 'out', '--headless', '--max-fps', '60',
                '--fixed-fps', '60', '--script', 'res://tests/world_publication.gd', '--', '--temporary',
                '--world-slot=check', '--derived-cache=cache', '--check-evidence-dir=report',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary', '--crowd-steps',
                '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--publication-check',
                '--publication-load', '--tf-owned-step', '--tf-world-turn', '--world-handoff',
                '--tf-world-residents', '--tf-scene-turn', '--tf-scene-library','--tf-scene-support',
                '--draw-collision-check']
        hashes = dict.fromkeys(x.scene.SURFACE_PINS, 'a'*64)
        hashes.update(engine=x.b.ENGINE, selected='b'*64)
        for mode in ('owned','reference'):
            receipt = dict(command=args+['--tf-draw-collision']*int(mode=='owned'),
                           fixed_inputs=hashes, utc='fixture', previous=[], mode='draw:pressure:'+mode,
                           scope='world_publication', required_text=x.b.MARK)
            def parse(m):
                return x.scene.session(m,'fixture',[],'pressure',mode,surfaces=True,draws=True)
            with patch.object(x.scene,'validate_process',return_value='pin') as process:
                self.assertEqual(parse(receipt),'pin')
                for i in range(17,len(receipt['command'])):
                    with self.assertRaises(ValueError):
                        cmd = receipt['command']
                        parse(dict(receipt,command=cmd[:i]+cmd[i+1:]))
                with self.assertRaises(ValueError):
                    parse(dict(receipt,command=receipt['command']+['--tf-draw-collision']))
                process.assert_called_once_with(receipt)

    def test_archived_evidence_cannot_be_substituted(self):
        stamp = '20261220T000000000000Z'
        buf = {'run.json':b'{}', 'engine.log':b'engine', 'console.log':b'console'}
        def digest(name):
            return x.hashlib.sha256(buf[name]).hexdigest()
        record = dict(source_root=str(x.ROOT/'reports/checks'/stamp),
                      provenance=dict(kind='world-draw',run_sha256=digest('run.json')),
                      files=[dict(path=k,chunks=[k],bytes=len(v),sha256=digest(k)) for k,v in buf.items()])
        with patch.object(x,'load_manifest',return_value=record):
            self.assertEqual(x.archived(stamp,buf),({},['console']))
            for name in buf:
                with self.assertRaises(ValueError):
                    x.archived(stamp,{**buf,name:b'changed'})
            record['provenance']['run_sha256']='a'*64
            with self.assertRaises(ValueError):
                x.archived(stamp,buf)
        for invalid in ('','..',stamp+'x','../'+stamp):
            with self.assertRaises(ValueError):
                x.archived(invalid,buf)


if __name__ == '__main__':
    unittest.main()
