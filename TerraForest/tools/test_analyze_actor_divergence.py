# SPDX-License-Identifier: 0BSD
"""Offline invariants for the M2 witness launch, historical comparisons and report."""
from copy import deepcopy
import json
from types import SimpleNamespace
import unittest
from unittest import mock

import analyze_actor_divergence as audit
from test_analyze_fixed_simulation import fake_receipt, fixed_rows


def receipt(label):
    m = fake_receipt()
    pin = m['fixed_inputs']
    full = label == 'C'
    name = 'capture'
    build = dict(engine='8'*64, sources=[], arguments=[], marker='9'*64,
                 owner=audit.OWNER, release=audit.engine.RELEASE)
    obs = dict(reference=pin['engine'], source=build['release'], marker={}, build=build,
               launcher='a'*64,raw_limit=audit.rec.LIMIT,temporary_allowance=4*2**30)
    ref = deepcopy(dict(pin, observation=obs, engine=build['engine']))
    if not label.startswith('S'):
        pin.update(observation=obs, engine=build['engine'])
    scope = 'full' if full else 'prefix'
    pin['witness'] = dict(length=288, prior=audit.engine.CAPTURES['C'][1], scope=scope,
                          script='1'*64, launcher='7'*64, retention='6'*64)
    cmd = m['command']
    cmd[1:1] = ['--ignore-error-breaks','--remote-debug','tcp://127.0.0.1:5000']
    cmd[7] = r'C:\capture\engine.log'
    cmd[12] = audit.SCRIPT
    cmd[16] = '--derived-cache=user://fixed_actor_witness_'+'a'*32
    cmd[17] = r'--check-evidence-dir=C:\capture'
    cmd += ['--fixed-calibration','--fixed-jobs','--server-brackets','--actor-witness='+scope]
    if full:
        cmd.append('--engine-job-clock=C')
        m['ownership'] = {'envelope':True}
    m.update(utc=name,mode=label,engine_sha256=pin['engine'],external_before=100,
             raw_reservation=audit.rec.LIMIT if full else 0,
             admission=dict(planned_report_bytes=audit.REPORT_BYTES))
    m['result']['launch_inputs']['sha256'] = audit.sha(json.dumps(pin,sort_keys=True).encode())
    return m, label, name, ref


class Evidence(unittest.TestCase):
    def test_only_declared_modes(self):
        for label in audit.LABELS:
            good = receipt(label)
            self.assertTrue(audit.validate_launch(*good))
            for ix, arg in ((3,'tcp://192.0.2.1:5023'),(8,'--fullscreen'),(10,'61'),(12,audit.fixed.SCRIPT),
                            (14,'--persistent'),(16,'--derived-cache=different'),(17,'--check-evidence-dir=x'),
                            (-1,'--engine-job-clock=A')):
                wrong = deepcopy(good)
                wrong[0]['command'][ix] = arg
                with self.subTest(mode=label,ix=ix), self.assertRaises(ValueError):
                    audit.validate_launch(*wrong)

    def test_changed_input_or_role(self):
        for label in ('S1','P1','C'):
            m,_,name,ref = receipt(label)
            with self.assertRaises(ValueError):
                audit.validate_launch(m,label,name,dict(ref,save='0'*64))
            for update in (dict(mode='A'),dict(engine_sha256='0'*64),dict(external_before=5*2**30),
                           dict(admission=dict(planned_report_bytes=1)),dict(native_sha256={})):
                with self.assertRaises(ValueError):
                    audit.validate_launch(dict(m,**update),label,name,ref)

    def test_partial_restore_is_strictly_opt_in(self):
        rows = fixed_rows()[:288]
        audit.fixed.verify_block('fixed', rows, prefix=True)
        with self.assertRaises(ValueError):
            audit.fixed.verify_block('fixed', rows)
        with self.assertRaises(ValueError):
            audit.fixed.verify_block('fixed', rows[:-1], prefix=True)
        with self.assertRaises(ValueError):
            audit.fixed.decode([],prefix=True)

    def test_separate_actor_and_rig_anchors(self):
        rows = [dict(x, scans=1,rays=2,sweeps=1,damage_milli=0) for x in fixed_rows()[:288]]
        run = dict(rows=dict(fixed=rows),hashes=dict(fixed=[[i*32+31,'a','b'] for i in range(9)]),
                   meta=dict(events=[dict(id=i,kind='fixed',rig=dict(sha256=str(i))) for i in (44,45,41)]))
        ref = deepcopy(run)
        rows[100]['contacts'] += 1
        with self.assertRaises(ValueError):
            audit.anchor(run,ref)
        run['hashes']['fixed'][3][1] = 'c'
        self.assertEqual(audit.anchor(run,ref)['differing_work'],[rows[100]['tick']])
        rows[0]['awake'] += 1
        with self.assertRaises(ValueError):
            audit.anchor(run,ref)
        run['hashes']['fixed'][0][2] = 'd'
        self.assertEqual(sum(audit.anchor(run,ref)['rigs']),8)
        rows[3]['tick'] += 1
        with self.assertRaises(ValueError):
            audit.anchor(run,ref)


class Reports(unittest.TestCase):
    def test_exact_tables_only_once(self):
        text = audit.section('windows','row')
        self.assertEqual(audit.check_doc({'windows':'row'},text),1)
        for other in (text+text,text.replace('row','other'),text.replace('windows','known'),''):
            with self.assertRaises(ValueError):
                audit.check_doc({'windows':'row'},other)

    def test_no_interpolated_observations(self):
        # A query crossing a trimmed edge cannot shorten the internal coverage gap.
        reads = {1:[audit.rec.Reading(1009,8,10,5,4),audit.rec.Reading(1012,8,2,5,4)],
                 2:[],3:[audit.rec.Reading(15004,8,4,1,255)]}
        job = SimpleNamespace(DelayBegin=1,DelayEnd=15000,JoinEnd=15200,pool_lane=1,tick=1,delay=3)
        trace = SimpleNamespace(at=lambda stamp:3,reads=lambda tick,lane:reads[tick])
        with mock.patch.object(audit.engine,'injected',return_value=[dict(job=job)]):
            text = audit.coverage(dict(control=dict(trace=trace)))
        self.assertIn('| control | 3 | 1 | 1299.9 | 1298.8 | 0.0 | 20.0 |',text)
        reads[1].clear()
        with mock.patch.object(audit.engine,'injected',return_value=[dict(job=job)]):
            text = audit.coverage(dict(control=dict(trace=trace)))
        self.assertIn('| control | 3 | 0 | 1299.9 | 1299.9 | 0.0 | 20.0 |',text)

    def test_aggregate_cost_record_rejects_missing_pair(self):
        record = dict(id='test',batch=audit.bench.BATCH,
                      times=[(key,1,1) for key in audit.bench.ORDER[:-1]])
        with self.assertRaisesRegex(ValueError,'Missing reader timings'):
            audit.bench.validate(record,dict(id='test'))

    def test_different_input_can_have_the_same_digest_bytes(self):
        f = audit.w.Frame(1,(),(),(),(),b'same',(b'a',))
        g = audit.w.Frame(1,(b'b',),(),(),(),b'same',(b'a',))
        a,b = (audit.w.Witness((),{1:f,2:r,3:r,4:f},()) for r in (f,g))
        self.assertEqual(audit.spans(a,b,True),[[1,4,True]])
        self.assertEqual(audit.spans(a,b,False),[[1,1,True],[2,3,False],[4,4,True]])


if __name__ == '__main__':
    unittest.main()
