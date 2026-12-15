# SPDX-License-Identifier: 0BSD
import copy
import unittest

from analyze_surface_work import STAGES, census, frozen_comparison, labels, summarize
from analyze_vulkan_draw import (Event, HEADER, PASS_HEADER, PASS_RECORD, PERIOD,
                                 RECORD, SAMPLE_RECORD, STATE_RECORD, Pass, State, deadlines, decode)


class SurfaceSamples(unittest.TestCase):
    def setUp(self):
        self.pass_ = Pass(1,2,PERIOD,5,1,2,1,4,0,1,1,1,1,0)
        self.a = State(PERIOD,349,12,1,1,2,3,4,5,6,7,8,9,10,15,3)
        self.b = self.a._replace(instances=3,descriptors=12,push=13,fixed=14,
                                 no_material=15,static_no_material=16)
        self.frames = [dict(frame=PERIOD,elapsed=10000,segments=dict(draw=4000)),
                       dict(frame=PERIOD+1,elapsed=9500,segments=dict(draw=3000))]
        self.groups = {PERIOD+1:[Event(0,1,PERIOD+1,1,'results',0,0,20)]}
        slots = [[i+1,name,25,100] for i,name in enumerate(STAGES)]
        self.meta = dict(surface_markers=dict(overflow=0,rows=[[PERIOD,4,20,6500,9700,850,slots]]),
                         render_marker_stats=dict(repeated=0,truncated=0,reversed=0),start_ticks_us=0)

    def packet(self, version=4, rows=None, bad=0, period=PERIOD):
        rows = [self.a,self.b] if rows is None else rows
        fmt = SAMPLE_RECORD if version==3 else STATE_RECORD
        return (HEADER.pack(version,10**6,1,0,0,RECORD.size)+RECORD.pack(2,3,PERIOD,5,1,0,0,1)
                +PASS_HEADER.pack(1,0,0,PASS_RECORD.size)+PASS_RECORD.pack(*self.pass_)
                +PASS_HEADER.pack(period,len(rows),bad,fmt.size)
                +b''.join(fmt.pack(*d._replace(flags=d.flags&255)[:8] if version==3 else d) for d in rows))

    def test_strict_stream_bounds_and_totals(self):
        for version in (3,4):
            blob = self.packet(version)
            expected = self.b._replace(flags=self.b.flags&255) if version==3 else self.b
            self.assertEqual(expected[:8],decode(blob,samples=True)[3][self.pass_][1][:8])
            for bad in (blob[:-1],blob+b'x',self.packet(version,bad=1),self.packet(version,period=1),
                        self.packet(version,rows=[self.a]),self.packet(version,rows=[self.a]*2),
                        self.packet(version,rows=[self.a,self.b,self.b])):
                with self.assertRaises(ValueError):
                    decode(bad)
        for changes in (dict(frame=4),dict(bound=0),dict(dynamic=0),dict(dynamic=31),
                        dict(geometry=0),dict(no_material=0),dict(instances=2)):
            with self.assertRaises(ValueError):
                decode(self.packet(rows=[self.a,self.b._replace(**changes)]))

    def test_differing_instances_and_bindings(self):
        s = census([self.a,self.b])
        self.assertEqual((2,1,4,48,1,1,0,0,0,0),
                         tuple(s[k] for k in ('draws','single','instances','elements','repeat_geometry',
                               'adjacent_no_transforms','repeat_fixed','repeat_no_material','repeat_sets',
                               'single_repeat_no_transforms')))
        self.assertEqual(0,census([self.a,self.b._replace(pipeline=8)])['repeat_no_transforms'])

    def test_unknowns_and_order_breaks(self):
        for flags in [2,32,128]:
            stats = census([self.a,self.a._replace(flags=self.a.flags|flags),self.a])
            self.assertEqual((1,1,0),(stats['unclassified'],stats['repeat_sets'],stats['adjacent_geometry']))
        counts = census([self.a,self.b._replace(geometry=12),self.a])
        self.assertEqual(1,counts['single_repeat_sets'])
        self.assertEqual(0,counts['single_adjacent_sets'])

    def test_validate_selected_intervals(self):
        def read(meta):
            return labels(meta,self.frames,self.groups,PERIOD)
        self.assertEqual(('depth',25,100),read(self.meta)[PERIOD][1])
        for i,v in [(0,2),(2,19),(3,5999),(4,10001),(5,299),(6,[])]:
            altered = copy.deepcopy(self.meta)
            altered['surface_markers']['rows'][0][i]=v
            with self.assertRaises(ValueError):
                read(altered)
        self.meta['surface_markers']['rows'][0][6][1][0]=1
        with self.assertRaises(ValueError):
            read(self.meta)

    def test_never_group_distinct_passes(self):
        parts = [self.pass_._replace(marker=i+1) for i in range(4)]
        parts.append(self.pass_._replace(marker=3,begin=4,end=5))
        self.frames[0]['passes']=parts
        samples = {p:[self.a,self.b] for p in parts}
        result = summarize(self.meta,self.frames,self.groups,samples,PERIOD)
        shadow = result['phases']['movement']['shadows']
        self.assertEqual((1,2,4,2,100),tuple(shadow[k] for k in
                         ('frames','passes','draws','repeat_geometry','gpu_ns')))


class FrozenControls(unittest.TestCase):
    def setUp(self):
        self.rows, self.calls, self.passes, self.samples = [], [], [], {}
        for i,grouped in enumerate([False,True,True,False,True,False,False,True]):
            tag = 73000000+PERIOD*i
            start = 10+i*20
            self.rows.append(dict(tag=tag,grouped=grouped,device=10+i,begin=start,end=start+16,
                                  draws=5,primitives=20,slots={n:j+1 for j,n in enumerate(STAGES)}))
            for j,kind in [(0,'acquire'),(10,'submit'),(12,'present')]:
                self.calls.append(Event(start+j,start+j+1,tag,5,kind,0,0,0))
            for j in range(4):
                p = Pass(start+1+2*j,start+2+2*j,tag,5,j+1,1,1,3,0,1,1,1,1,0)
                self.passes.append(p)
                self.samples[p] = [State(tag,349,12,3,1,2,3,4,5,6,7,8,9,10,15,3)]

    def read(self):
        return frozen_comparison(dict(frozen_draws=self.rows),self.calls,self.passes,self.samples,10**6)

    def test_account_for_instances_in_every_pass(self):
        results = self.read()
        self.assertEqual(len(results),8)
        for row in results:
            self.assertEqual((4,12,144,36,20),tuple(row[k] for k in
                             ('draws','instances','elements','opaque_elements','monitor_primitives')))

    def test_require_named_balanced_windows(self):
        for change in (dict(tag=1),dict(grouped=False),dict(slots={}),dict(device=10),dict(begin=14)):
            old = self.rows[1]
            self.rows[1] = dict(old,**change)
            with self.assertRaises(ValueError):
                self.read()
            self.rows[1] = old
        self.calls.pop()
        with self.assertRaises(ValueError):
            self.read()

    def test_equal_totals_can_hide_changed_draw_kinds(self):
        samples = self.samples[self.passes[5]]
        samples[0] = samples[0]._replace(flags=samples[0].flags & ~1)
        rows = self.read()
        self.assertEqual(rows[1]['elements'],rows[0]['elements'])
        self.assertEqual([(False,3),(True,-3)],[(r['indexed'],r['delta_instances'])
                         for r in rows[1]['size_changes'] if r['stage']=='opaque'])
        self.assertFalse(any(row['size_changes'] for row in rows[2:]))

    def test_reject_ambiguous_submissions(self):
        old = self.passes[0]
        for change in (dict(begin=1),dict(thread=6),dict(secondary=1),dict(indirect=1)):
            self.passes[0] = old._replace(**change)
            with self.assertRaises(ValueError):
                self.read()


class RouteControls(unittest.TestCase):
    def test_exact_content_and_deadline_thresholds(self):
        self.assertEqual(dict(over_10=5,over_reserve=3,late=1),
                         deadlines([10000,10001,13114,13115,16393,16394]))

    def setUp(self):
        from compare_surface_routes import TRIAL
        self.left = dict(command=['engine','--log-file','one/engine.log','--lab-vulkan-surfaces'],
                         source_unchanged=True,source_identity_sha256='src',engine_sha256='engine',
                         test_sha256='fixture',vulkan_draw=dict(signature='obs',dll_sha256='bin'),
                         result=dict(passed=True,runtime_slot=dict(qualified=True)))
        self.right = copy.deepcopy(self.left)
        self.right['command'][2] = 'two/engine.log'
        self.right['command'].extend(sorted(TRIAL))

    def test_require_matched_source_and_modes(self):
        from compare_surface_routes import validate_sources
        validate_sources(self.left,self.right)
        for changes in (dict(source_identity_sha256='diff'),dict(engine_sha256='diff'),
                        dict(source_unchanged=False),dict(test_sha256='diff'),
                        dict(command=self.left['command']),dict(command=self.right['command']+['--extra'])):
            with self.assertRaises(ValueError):
                validate_sources(self.left,dict(self.right,**changes))

    def test_radius_and_sampled_cost(self):
        from compare_surface_routes import compare
        frame = dict(frame=1,draw_commands=150,instances=250,primitives=1000,
                     record_us=10,pre=40,draw=50,elapsed=90)
        result = compare([(.25,frame,dict(frame,draw_commands=80)),(.251,frame,frame),
                          (.1,frame,dict(frame,frame=PERIOD,draw_commands=50))])
        self.assertEqual(2,result['pairs'])
        self.assertEqual(1,result['unsampled_pairs'])
        self.assertEqual(65,result['all']['draw_commands']['grouped'])
        with self.assertRaises(ValueError):
            compare([(.3,frame,frame)])

    def test_require_balanced_previews(self):
        from compare_surface_routes import windows
        rows = [dict(owner='material_clusters',visible=v,frame_ms=[8.]*64,gpu_ms=[6.]*64,
                     draw_calls=[300]*64,primitives=[5000]*64,render_cpu_ms=[4.5]*64)
                for v in [False,True,True,False,True,False,False,True]]
        self.assertEqual([300.]*8, windows(dict(barrel_render_controls=rows))['draw_calls'])
        rows[1]['frame_ms'].pop()
        with self.assertRaises(ValueError):
            windows(dict(barrel_render_controls=rows))
