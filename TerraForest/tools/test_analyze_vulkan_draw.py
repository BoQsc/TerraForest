# SPDX-License-Identifier: 0BSD
import unittest

from analyze_vulkan_draw import (
    HEADER, RECORD, PASS_HEADER, PASS_RECORD, Event, Pass, decode, join_calls, join_passes,
    validate_targets, summarize, device_frames, group_passes, compare_lists,
)


class DrawTrace(unittest.TestCase):
    def setUp(self):
        self.hz = 1000000
        self.meta = dict(columns='frame frame_ms before_process_ms process_to_draw_ms draw_ms '
                         'physics_callbacks_ms process_callbacks_ms after_process_ms physics_steps'.split(),
                         start_ticks_us=0, phases=[{}]*7+[dict(first=0)])
        self.rows = [[i,20,5,4,11,2,3,1,1] for i in [3,4]]
        self.calls = []
        self.passes = []
        for i in [3,4]:
            start = (i-3)*20000+10000
            def add(name,offset,duration,fence=0):
                self.calls.append(Event(start+offset,start+offset+duration,i,7,name,fence,0,1))
            add('acquire',0,10)
            add('submit',20,10,9)
            add('submit',4000,45,1+i%2)
            add('present',4050,50)
            if i==4:
                add('wait',4101,4000,2)
            add('reset',8120,3,2-i%2)
            self.passes.append(Pass(start+40,start+1040,i,7,1,2,1,6,0,1,2,1,1,0))

    def analyze(self):
        frames, by_frame, other = join_calls(self.meta,self.rows,self.hz,self.calls)
        validate_targets(frames,by_frame)
        join_passes(frames,by_frame,self.hz,self.passes)
        return frames,other

    def test_idle_slot_and_preceding_submission(self):
        frames,_ = self.analyze()
        self.assertIsNone(frames[0]['target'])
        self.assertEqual(3,frames[1]['target'])
        self.assertFalse(frames[0]['waited'])
        self.assertTrue(frames[1]['waited'])
        self.assertEqual(1000,frames[1]['record_us'])
        s = summarize(frames)
        self.assertEqual((1,1,2),(s['late_without_wait'],s['free_wait']['late'],s['free_wait']['over_10']))
        self.assertEqual(2,s['commands'])

    def test_worker_exclusion(self):
        self.calls.insert(1,self.calls[0]._replace(thread=8,kind='wait'))
        frames,workers=self.analyze()
        self.assertEqual({'wait':1},workers)
        self.assertEqual(0,frames[0]['calls']['wait'])

    def test_cannot_invent_target_or_duration(self):
        for i,changes in [(2,dict(fence=9)),(-2,dict(fence=1)),(-2,dict(count=2)),
                          (3,dict(result=-1)),(2,dict(end=self.calls[3].end)),
                          (-1,dict(end=self.calls[-1].end+5000)),(-1,dict(frame=5))]:
            with self.subTest(i=i,changes=changes):
                old = self.calls[i]
                self.calls[i] = old._replace(**changes)
                with self.assertRaises(ValueError):
                    self.analyze()
                self.calls[i] = old

    def test_no_pass_overlap(self):
        p = self.passes[0]
        self.passes[0] = p._replace(end=p.begin+4200)
        with self.assertRaises(ValueError):
            self.analyze()

    def test_equal_counts_and_ambiguous_marker(self):
        names = ['Render Depth Pre-Pass','Render Opaque Pass']
        p = self.passes[0]
        match = [dict(passes=[p,p._replace(marker=2,descriptor=3)])]
        counts = compare_lists(match,names)
        self.assertEqual((1,1,0),(counts['direct'],counts['instances'],counts['descriptor']))
        with self.assertRaises(ValueError):
            compare_lists(match,names+names)
        with self.assertRaises(ValueError):
            compare_lists([dict(passes=[p])],names)

    def test_binary_bounds_and_versions(self):
        event = RECORD.pack(1,2,3,4,5,0,0,1)
        def header(version=1,lost=0):
            return HEADER.pack(version,self.hz,1,lost,0,RECORD.size)
        v1 = header()+event
        v2 = header(2)+event+PASS_HEADER.pack(1,0,0,PASS_RECORD.size)+PASS_RECORD.pack(*self.passes[0])
        self.assertEqual(self.passes[:1],decode(v2)[2])
        self.assertEqual([],decode(v1)[2])
        for payload in [v1[:-1],v1+event,header(lost=1)+event,header(0)+event,v2+event,v2[:-PASS_RECORD.size]]:
            with self.assertRaises(ValueError):
                decode(payload)

    def test_aggregate_requires_both_clocks_and_stable_names(self):
        frames,_=self.analyze()
        meta=dict(self.meta,turn_markers=dict(overflow=0,rows=[[3,7,0,False,0,0,9200,10300,1200000]]),
                  late_render_matches=dict(overflow=0,rows=[[3,7,9200,10300,1200000]]),
                  render_marker_stats=dict(repeated=0,truncated=0,reversed=0),
                  turn_passes=dict(names=['first','last'],changes=0,cpu_us=[1100,0],gpu_ns=[1200000,0]))
        matched=device_frames(meta,frames)
        self.assertEqual(1,len(matched))
        self.assertEqual(1200,group_passes(meta,matched,self.hz)[0]['gpu_us'])
        for changes in [dict(cpu_us=[1099,0]),dict(gpu_ns=[1200001,0]),dict(changes=1)]:
            with self.assertRaises(ValueError):
                group_passes(dict(meta,turn_passes=dict(meta['turn_passes'],**changes)),matched,self.hz)
