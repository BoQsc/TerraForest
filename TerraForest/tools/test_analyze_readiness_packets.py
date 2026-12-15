# SPDX-License-Identifier: 0BSD
import base64
import copy
import hashlib
import json
import struct
import unittest
from unittest.mock import MagicMock
import zlib

from analyze_readiness_packets import (FIELDS, ROW, balanced, before_draw, by_position, paired_costs, providers, resident,
                                       deadlines, motion, report, series, unpack, validate_history)


def workload():
    order = [False,True,True,False,True,False,False,True,False,True,True,False]
    rows = [dict(share=f,us=1000 if f else 1500,p95_tick_us=42,worst_tick_us=60,
                 cycles=100 if f else 150,scalar_hits=0,scalar_misses=1 if f else 120,
                 mismatches=0,frame_checks=100 if f else 600) for f in order]
    return dict(observed=120,requests=120,skipped=0,overflow=0,ticks=1800,samples=60,
                mismatched_packets=0,batches=[dict(exact_windows=rows,requests=120*n,
                scale=n,unavailable=2) for n in (1,2,4)])


class Windows(unittest.TestCase):
    def test_require_unchanged_exclusive_run_and_memory(self):
        folder = MagicMock()
        peaks = dict(peak_private_commit_bytes=3,peak_working_set_bytes=2,peak_dedicated_gpu_bytes=1)
        result = dict(private_desktop=True,passed=True,diagnostics=[],exit_code=0,timed_out=False,
                      cancelled=False,runtime_slot=dict(qualified=True,exclusive=True),resources=peaks)
        receipt = dict(command=['--lab-readiness-packet'],result=result,
                       source_unchanged=True,source_changed_paths=['changed.gd'])
        for change,error in (({},'inputs changed'),({'resources':dict(peaks,exceeded=True)},'memory'),
                             ({'resources':{}},'memory'),({'private_desktop':False},'private'),
                             ({'runtime_slot':dict(qualified=False,exclusive=True)},'private')):
            data = dict(receipt,result=dict(result,**change))
            (folder/'run.json').read_bytes.return_value=json.dumps(data).encode()
            with self.assertRaisesRegex(ValueError,error):
                report(folder)

    def test_worst_window_includes_final_frame(self):
        timing = dict(frames=61,slowest_60=dict(fps=60_000_000/610001),cadence_ms={},
                      frame_targets=dict(mean_fps=99,over_10ms={},over_reserve={},over_61fps={}))
        rows = [[10]]*60+[[20.001]]
        result = deadlines(timing,rows,['frame_ms'])
        self.assertEqual(10.1667,result['worst_60_mean_ms'])
        self.assertEqual(1,result['over_60fps'])
        with self.assertRaises(ValueError):
            deadlines(timing,rows[:-1],['frame_ms'])
        with self.assertRaises(ValueError):
            deadlines(timing,rows[:-1]+[[20]],['frame_ms'])

    def test_motion_counts_both_controls_and_actual_pair_order(self):
        windows = [dict(share=f,us=1000 if f else 1500,cold_us=150,cycles=32 if f else 100,
                        cpu_us=900 if f else 1300,checks=42,engine_delta=-10,private=22,
                        peak=24,working_peak=28,engine_peak=20,scalar_hits=0,scalar_misses=1 if f else 19981,
                        calls=3074 if f else 19981,result_arrays=3074,scratch_arrays=1537 if f else 0,
                        mismatches=0) for f in [False,False]+[False,True,True,False]*3]
        fixture = dict(actors=13,models=128,states=32,repeats=48,windows=windows,
                       sha256='91411d2f4d7619b6dfa1403da149e59f02efa5e4d5335923eee960266c416005')
        windows[0]['us'] += 25
        windows[4]['us'] += 650
        m = motion(fixture)
        self.assertEqual(279734,m['comparisons'])
        self.assertEqual(25,m['control_difference']['us'])
        self.assertEqual([500,-150,500,500,500,500],m['paired_savings']['us'])
        self.assertEqual(5400,m['shared']['totals']['cpu_us'])
        for change in (dict(actors=12),dict(windows=windows[1:]),dict(sha256='')):
            with self.assertRaises(ValueError):
                motion(dict(fixture,**change))
        for change in (dict(peak=3),dict(share=False),dict(calls=0),dict(mismatches=1),
                       dict(cpu_us=0),dict(scratch_arrays=0),dict(scalar_hits=-1)):
            with self.assertRaises(ValueError):
                motion(dict(fixture,windows=windows[:3]+[dict(windows[3],**change)]+windows[4:]))

    def test_structure_short_circuit(self):
        p=dict(terrain_calls=16,structures_calls=15,vegetation_calls=12,structures=50)
        m=dict(readiness_sweep=dict(observed=15),physics_frames=2,readiness_providers_us=p)
        self.assertEqual(providers(m),dict(calls=15,rejected=3,us_per_tick=25))
        p['vegetation_calls']=16
        with self.assertRaises(ValueError):
            providers(m)

    def test_control_order_and_costs(self):
        result = series(workload())
        self.assertEqual(result['comparisons'],10080)
        scale=result['scales'][0]
        self.assertEqual(scale['faster_pairs'],6)
        self.assertEqual(scale['fewer_cycle_pairs'],6)
        self.assertEqual(scale['scalar']['per_tick']['us'],25)
        self.assertEqual(scale['shared']['per_tick']['us'],16.67)

    def test_require_complete_comparison(self):
        for key in ('overflow','skipped','mismatched_packets','samples','requests'):
            with self.assertRaises(ValueError):
                series(dict(workload(),**{key:1}))
        for change in (dict(share=False),dict(us=-1),dict(mismatches=1),dict(cycles=0),
                       dict(worst_tick_us=9999),dict(scalar_hits=150)):
            batch=workload()['batches'][0]
            batch['exact_windows'][1].update(change)
            with self.assertRaises(ValueError):
                balanced(batch,60)
        s=workload()
        s['batches'][1]['requests']+=1
        with self.assertRaises(ValueError):
            series(s)

    def test_independent_comparison_is_separate_from_later_matches(self):
        s=dict(workload(),resident=workload(),live=dict(checked=120,largest=2,errors=0,
               same_answer=119,same_box=120,same_packets=59,source_us=1,packet_us=1))
        self.assertFalse(resident(s)['matching_prefixes'])
        s['live'].update(same_answer=120,same_packets=60)
        self.assertTrue(resident(s)['matching_prefixes'])
        s['live'].update(errors=1)
        with self.assertRaises(ValueError):
            resident(s)


class History(unittest.TestCase):
    def setUp(self):
        self.rows=[dict(zip(FIELDS,(i//2,500+i,2,int(i in (1,2)),15,40,30,100,10,2,
                                    int(i==0),0,3,2,2))) for i in range(4)]
        self.frames=[dict(steps=2,segments=dict(physics_callbacks=200)) for i in range(2)]
        self.s=dict(samples=1,observed=12,requests=3,live=dict(checked=2,same_box=2,
                    same_answer=2,same_packets=1,source_us=15,packet_us=30))
        packed=b''.join(ROW.pack(*r.values()) for r in self.rows)
        self.raw=zlib.compress(packed)
        self.data=dict(columns=FIELDS,count=4,sha256=hashlib.sha256(packed).hexdigest(),
                       data=base64.b64encode(self.raw).decode())

    def test_keep_cost_of_collecting_inputs(self):
        self.assertEqual(unpack(self.data,4),self.rows)
        validate_history(self.rows,self.frames,self.s)
        r=paired_costs(self.rows)
        self.assertEqual((4,0,45),(r['faster'],r['faster_with_collection'],r['including_collection_us']['mean']))

    def test_both_collectors_and_history_versions(self):
        rows = [dict(r,native_us=9,shared_bootstrap=0) for r in self.rows]
        packed = b''.join(ROW.pack(*(r[k] for k in FIELDS))+struct.pack('<i',r['native_us']) for r in rows)
        trace = dict(columns=FIELDS+['native_us'],count=4,sha256=hashlib.sha256(packed).hexdigest(),
                     data=base64.b64encode(zlib.compress(packed)).decode())
        self.assertEqual(unpack(trace,4,True),rows)
        for info,prepared in [(trace,False),(self.data,True),(dict(trace,columns=FIELDS),False)]:
            with self.assertRaises(ValueError):
                unpack(info,4,prepared)
        validate_history(rows,self.frames,self.s)
        summary = paired_costs(rows)
        self.assertEqual((55,39,4),(summary['whole_scalar_us']['mean'],summary['whole_shared_us']['mean'],
                                   summary['whole_faster']))
        self.assertNotIn('including_collection_us',summary)
        for key in ('first','second'):
            self.assertEqual(16,by_position(rows)[key]['whole_saving_us'])
        rows[0]['native_us'] = 40
        self.assertEqual(3,paired_costs(rows)['whole_faster'])
        with self.assertRaises(ValueError):
            validate_history(rows,self.frames,self.s)

    def test_isolate_first_call_cost(self):
        self.assertEqual(0,by_position(self.rows)['eligible'])
        for r in self.rows:
            r['shared_bootstrap']=0
            r['shared_us' if r['shared_first'] else 'separate_us']+=100
        result=by_position(self.rows+self.rows[:1])
        self.assertEqual((1,1),(result['eligible'],result['tail']))
        for key in ('first','second'):
            self.assertEqual(10,result[key]['median_saving_us'])
            self.assertEqual(0,result[key]['faster_with_collection'])
        self.rows[0]['equal_answers']=1
        self.assertEqual(0,by_position(self.rows)['eligible'])
        self.rows.reverse()
        self.rows[0]['shared_first']=1
        with self.assertRaises(ValueError):
            by_position(self.rows)

    def test_reject_damaged_or_oversized_stream(self):
        for change in (dict(count=4097),dict(count=3),dict(sha256='other'),dict(columns=[]),
                       dict(data=base64.b64encode(self.raw+b'!').decode()),
                       dict(data=base64.b64encode(self.raw[:-1]).decode())):
            with self.assertRaises(ValueError):
                unpack(dict(self.data,**change),4)

    def test_correlate_live_observations_and_frames(self):
        for key,value in [('sample',1),('tick',501),('shared_first',1),('equal_boxes',3),
                          ('observed',4),('prepare_us',10),('shared_us',31),('separate_us',300),
                          ('equal_answers',1),('unavailable',3),('shared_bootstrap',3)]:
            records=copy.deepcopy(self.rows)
            records[0][key]=value
            with self.subTest(key=key),self.assertRaises(ValueError):
                validate_history(records,self.frames,self.s)

    def test_before_draw_counts_every_tick_once(self):
        columns='frame frame_ms before_process_ms process_to_draw_ms draw_ms physics_callbacks_ms process_callbacks_ms after_process_ms physics_steps'.split()
        rows=[[1,24,12,5,7,10,4,1,2],[2,15,7,3,5,4,2,1,1],[3,12,6,5,1,4,4,1,1]]
        result=before_draw(dict(columns=columns,physics_frames=4),rows)
        self.assertEqual({2:1},result['late']['ticks'])
        self.assertEqual({1:1,2:1},result['over_10']['ticks'])
        self.assertEqual(11000,result['single_over_10']['mean_us']['pre'])
        with self.assertRaises(ValueError):
            before_draw(dict(columns=columns,physics_frames=2),rows)
