# SPDX-License-Identifier: 0BSD
import contextlib
import io
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import performance_lab as lab


def args(*extra):
    return lab.options(['--source','Wild_Forest',*extra])


def frame(i):
    row = dict.fromkeys(('before_process_ms','process_to_draw_ms','draw_ms','physics_callbacks_ms',
        'process_callbacks_ms','after_process_ms','gpu_delayed_ms','render_cpu_delayed_ms',
        'cover_ms','forest_ms','zombies_residency_ms','terrain_queued','draw_calls','primitives',
        'recorder_us','before_process_cycles','process_cycles','after_process_cycles','draw_cycles'),0.)
    return dict(row,frame=i,end_us=i*10000,x=i,z=0,physics_steps=i%3,frame_ms=10 if i<60 else 20)


class PerformanceLab(unittest.TestCase):
    def test_scenario_controls(self):
        for mode, flags in lab.MODES.items():
            cli = args('--mode',mode)
            with patch.object(lab.walking,'main',return_value=2) as run:
                self.assertEqual(lab.run(cli),2)
                command = run.call_args.args[0]
                self.assertIn('saved',command)
                self.assertTrue(set(flags)<=set(command))
                probe = run.call_args.kwargs['lab']
                self.assertEqual(probe.observe is None,mode=='capacity')
                self.assertIn('--performance-lab',probe.arguments())
                self.assertEqual(len(probe.arguments()),2 if mode=='layers' else 1)

    def test_guardrails(self):
        for invalid in (['--source','../world'], ['--layers','terrain'],
                        ['--mode','layers','--layers','terrain,terrain'],
                        ['--mode','layers','--layers','shadows,lighting'],
                        ['--mode','layers','--layers','bad'],
                        ['--mode','multiplayer','--variant','props'],
                        ['--mode','capacity','--pacing','cap61'],
                        ['--compare','../run.json']):
            with self.subTest(invalid=invalid), contextlib.redirect_stderr(io.StringIO()), self.assertRaises(SystemExit):
                args(*invalid)

    def test_subset_and_order(self):
        self.assertIn('--lab-layers=forest,terrain',lab.Lab(args('--mode','layers','--layers','forest,terrain')).arguments())

    def test_without_shell(self):
        with patch.object(lab,'wait_for_game',side_effect=RuntimeError('game still running')), \
                patch.object(lab.walking,'main') as run, contextlib.redirect_stderr(io.StringIO()):
            self.assertEqual(lab.main(['--source','Wild_Forest','--after-pid','1']),1)
            run.assert_not_called()

    def test_rolling_window_and_bands(self):
        rows = [frame(i) for i in range(120)]
        m, groups = lab.summarize(rows,[dict(first=0,end=60,label='retreat')])
        self.assertEqual((m['slow60'],m['worst_start'],m['over61'],m['over60']),(50,60,60,60))
        self.assertEqual(groups['retreat']['fps'],100)
        self.assertEqual(sum(v['n'] for k,v in groups.items() if 'physics' in k),120)
        self.assertIn('40+ m · 2+ physics',groups)

    def test_route_cpu_excludes_partial_intervals_and_weights_by_duration(self):
        samples = [dict(utc_start_s=t, interval_s=dt, process_cpu_ms=ms)
                   for t,dt,ms in [(12.5,1,4000), (13,0.5,1000), (15,2,1000), (17,2,8000)]]
        result = dict(engine_started_unix_s=10, resources=dict(sample_intervals=samples))
        meta = dict(start_ticks_us=2000000, presentation=dict(logical_processors=4))
        self.assertEqual(lab.route_cpu(dict(result=result), meta, 4000), dict(percent=20., sampled_s=2.5))
        self.assertIsNone(lab.route_cpu(dict(result=result), meta, 2500))

    def test_uncapped_thresholds_include_exact_budget_and_first_frame(self):
        rows = [dict(frame(i), frame_ms=1000/hz) for i,hz in enumerate([60, 61, 90, 120]*15)]
        metrics, _ = lab.summarize(rows, [])
        self.assertEqual([metrics[f'over{hz}'] for hz in (60, 61, 90, 100, 120)], [0, 15, 30, 45, 45])
        rows = [dict(frame(i), frame_ms=10 if i else 10.001) for i in range(60)]
        metrics, _ = lab.summarize(rows, [])
        self.assertEqual(metrics['over100'], 1)

    def test_chart_distinguishes_design_reserve_and_stability(self):
        chart = lab.chart([dict(frame(i), frame_ms=t) for i,t in enumerate((10, 10.001, 13.115, 16.394))])
        for color in ('#11887a', '#367caf', '#9965bc', '#dd5929'):
            self.assertEqual(chart.count('fill="' + color + '"'), 1)

    def test_clock_scope(self):
        record = {'result':{'process_observer':{'samples':[[i*1000,800 if i>=6 else 200,None,50] for i in range(16)]}}}
        meta = {'start_ticks_us':5000000,'presentation':{'adapter':'NVIDIA'}}
        self.assertEqual(lab.conditions(record,meta,10000),{'MHz':[800,800,800],'C':[50,50,50]})
        meta['presentation']['adapter']='Other'
        self.assertFalse(lab.conditions(record,meta,10000))

    def test_capacity_omits_disabled_probes(self):
        rows = [dict(frame(i),physics_steps=-1,gpu_delayed_ms=-1) for i in range(60)]
        _, groups = lab.summarize(rows,[])
        self.assertIn('0–20 m',groups)
        self.assertFalse(any('physics' in label for label in groups))
        self.assertIsNone(groups['All frames']['gpu_delayed_ms'])

    def test_no_credit_for_mismatched_clocks_or_route(self):
        base = dict(key='A',stamp='reference',valid=True,conditions={'MHz':[800]*3},
                    metrics=dict(slow60=60,fps=67,cadence={'p95':16,'p99':20}))
        for changes in (dict(key='B'),dict(valid=False),dict(conditions={}),
                        dict(conditions={'MHz':[800,800,1400]}),dict(conditions={'MHz':[1200]*3})):
            self.assertNotIn(' vs ',lab.compare(base,dict(base,**changes))[0])
        self.assertFalse(lab.compare(base,base)[1])
        self.assertTrue(lab.compare(dict(base,metrics=dict(base['metrics'],slow60=50)),base)[1])

    def test_order_and_restore(self):
        def window(stage,t):
            return dict(owner='lab/departure/'+stage,window_us=[0,1000000],frame_ms=[t]*64,gpu_ms=[t]*64,
                        render_cpu_ms=[1]*64,draw_calls=[100]*64,primitives=[1000]*64)
        controls = [window('full',15),window('empty',1),window('terrain',6)]
        controls += controls[::-1]+[dict(owner='lab/departure/check',restored=True,difference={'max':0},
                                      repeat={'max':0},groups={'terrain':5})]
        controls += [dict(v,owner=v['owner'].replace('departure','turn')) for v in controls]
        rows, errors = lab.layer_results(controls,['terrain'])
        self.assertFalse(errors)
        self.assertIsNone(rows[2][6])
        rows, errors = lab.layer_results(controls,['terrain'],[[500,800]])
        self.assertEqual((len(rows),rows[2][6]),(6,5))
        controls[-1]['difference']={'max':1}
        self.assertTrue(lab.layer_results(controls,['terrain'])[1])
        self.assertTrue(lab.layer_results(controls[1:],['terrain'])[1])

    def test_image_requirement(self):
        control = dict(owner='full_model_pixels',candidate={'max':0},repeat={'max':0})
        self.assertFalse(lab.pixel_results([control],'props')[1])
        self.assertTrue(lab.pixel_results([control],'shadows')[1])
        control['candidate']['max']=2
        self.assertTrue(lab.pixel_results([control],'props')[1])

    def test_failed_launch_is_reported_and_escaped(self):
        with tempfile.TemporaryDirectory() as path:
            labrun=lab.Lab(args())
            record=dict(lab=labrun.identity(),jobs_after=[],source_unchanged=True,source_identity_sha256='1',
                        revision='2',result={})
            with contextlib.redirect_stdout(io.StringIO()):
                labrun.finish(Path(path),record,dict(valid=False,errors=['<script>']))
            self.assertEqual(labrun.exit_code,1)
            self.assertIn('&lt;script&gt;',labrun.output.read_text(encoding='utf-8'))

    def test_archived_history(self):
        with tempfile.TemporaryDirectory() as temp:
            root=Path(temp)
            path=root/'20261212T131446933522Z'
            path.mkdir()
            (path/'walking_analysis.json').write_text('{}')
            (path/'run.json').write_text(json.dumps({'performance_lab':{'schema':lab.VERSION}}))
            self.assertEqual(len(list(lab.history(root))),1)
            with self.assertRaises(ValueError):
                list(lab.history(root,'../'))

    def test_local_pair_guard_only_accepts_additions(self):
        import run_coop_session as coop
        import zlib
        base = {'save':'A'}
        fixture = {'island':'B'}
        current = dict(base,**fixture,new='C')
        self.assertEqual(json.loads(zlib.decompress(coop.lab_guard(base,fixture,current))),current)
        for invalid in [base,fixture,dict(current,save='D'),dict(current,island='E')]:
            with self.assertRaises(ValueError):
                coop.lab_guard(base,fixture,invalid)
        with self.assertRaises(ValueError):
            coop.execute(lab_pair=True)

    def test_local_pair_uses_owned_fixture(self):
        import run_coop_session as coop
        with tempfile.TemporaryDirectory() as temp, patch.object(coop,'BASE',Path(temp)):
            def launch(**kwargs):
                self.assertEqual(kwargs,dict(profile_session=True,moving_views=True,walk_trace=True,lab_pair=True))
                folder=coop.BASE/'s06_moving_views'/'stamp'
                folder.mkdir(parents=True)
                (folder/'run.json').write_text('{}')
                return 0
            with patch.object(coop,'execute',launch), contextlib.redirect_stdout(io.StringIO()):
                self.assertEqual(lab.main(['--mode','multiplayer']),0)


if __name__ == '__main__':
    unittest.main()
