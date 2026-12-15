# SPDX-License-Identifier: 0BSD
import base64
import hashlib
import struct
import unittest
import zlib

import analyze_page_bindings as binding
import analyze_view_plan as plan


def row(mode=4):
    # Two carry over, one leaves, two enter. A second source restores
    # two originals after trying to replace two pages with one overlap.
    r = dict.fromkeys(plan.COLUMNS+binding.EXTRA, 0)
    r.update(frame=42, pages=9, sources=2, buckets=5, changed=2, deferred=1,
             planned=6, members=8, published=1, instances=6, bytes=288,
             restored=5, applied=4, common=2, common_shadow=1, left=1, entered=2,
             failed_old=2, failed_target=2, failed_common=1, reads=9,
             base_writes=5, shadow_writes=4, checked_pages=8, checked_buckets=5,
             bucket_off=3, bucket_on=2, bucket_kept=1,
             hide_us=15, release_us=30, show_us=12, bind_us=20, total_us=100, other_us=100)
    if mode != 4:
        r.update(reads=7, base_writes=3, shadow_writes=2)
    return r


def record():
    windows = [dict(mode=k, us=100-k*35, cycles=1000-k*200, cpu_us=0,
                    delta=0, peak=10000) for k in binding.ORDER]
    work = [{k:row(mode)[k] for k in ('reads','base_writes','shadow_writes')} for mode in (4,6)]
    sample = dict(first=0,end=2,visits=9,common=2,failed=1,sources=2,work=work,windows=windows)
    return dict(mode=4,checked=1,pending_sources=1,event_count=2,id_count=9,
                staging_bytes=1024,transition_tag='cafe',passages=[sample])


class Bindings(unittest.TestCase):
    def test_bounds_exclude_incomplete_updates(self):
        a = dict(row(),bucket_kept=3,bucket_on=1,total_us=1550)
        b = dict(row(),deferred=0,bucket_kept=2,bucket_on=3,total_us=1500,frame=43)
        self.assertEqual(binding.reactivation([a,b]),dict(confirmed_frames=1,lower=2,upper=3))
        with self.assertRaises(ValueError):
            binding.reactivation([dict(a,deferred=0)])
        costs = binding.remaining_update([a,b])
        self.assertEqual(costs['measured']['over_1500us'],1)
        self.assertEqual(costs['free_pages']['over_1500us'],0)
        self.assertEqual(costs['free_both']['worst_us'],1473)

    def test_strict_new_series_and_old_timed_modes(self):
        for mode in [2,4,5,6,7]:
            columns = plan.COLUMNS+(binding.EXTRA if mode in binding.AUDITS else [])
            r = row(mode)
            raw = struct.pack('<'+'i'*len(columns), *(r[k] for k in columns))
            v = dict(mode=mode,columns=columns,count=1,failures=0,
                     sha256=hashlib.sha256(raw).hexdigest(),
                     i32le_zlib=base64.b64encode(zlib.compress(raw)).decode())
            self.assertEqual(plan.decode(v,1),[{k:r[k] for k in columns}])
            with self.assertRaises(ValueError):
                plan.decode(dict(v,mode=2 if mode in binding.AUDITS else 6),1)

    def test_fixed_timing_preserves_unfavorable_pair(self):
        v = record()
        w = v['passages'][0]['windows']
        w[0]['us']=120
        w[3]['us']=180
        a = binding.binding_report(v,[dict(plan=row(),phase=1)],{1:'movement'})
        costs = a['replay']['ranges'][0]['costs']
        self.assertEqual(costs['us']['savings'],[-80,35,35,35,35,35])
        self.assertEqual(costs['us']['beyond_control'],5)
        self.assertIsNone(costs['cpu_us']['reduction_pct'])
        self.assertEqual(a['changed']['totals']['avoidable_pct'],44.44)
        self.assertEqual(a['deferred']['rest_mean_us'],23)
        self.assertIsNone(a['turns'])

    def test_verify_binding_counts(self):
        for mode in (4,6):
            r=row(mode)
            binding.check_frame(r,mode,0)
            for k,val in [('common',1),('common_shadow',3),('entered',3),('failed_old',3),
                          ('failed_target',3),('failed_common',2),('reads',0),('left',2),
                          ('shadow_writes',1),('base_writes',4),('checked_pages',7),
                          ('checked_buckets',2),('bucket_kept',4),('hide_us',55),
                          ('release_us',-2),('recovered',2),('forced_pre',1)]:
                with self.subTest(mode=mode,key=k),self.assertRaises(ValueError):
                    binding.check_frame(dict(r,**{k:val}),mode,0)
        r=dict(row(4),shadow_writes=1,base_writes=8)
        with self.assertRaises(ValueError):
            binding.check_frame(r,4,0)

    def test_forced_abort_and_recovery(self):
        frames=[dict(plan=row(7),phase=1) for i in range(6)]
        frames[0]['plan']['forced_pre']=1
        frames[5]['plan']['forced_post']=1
        frames[4]['plan']['recovered']=1
        v=dict(mode=7,checked=6,pending_sources=1)
        result=binding.binding_report(v,frames,{1:'turns'})
        self.assertEqual(result['turns']['totals']['writes'],30)
        for i,k,val in [(5,'published',0),(0,'forced_pre',0),(2,'forced_pre',1),
                        (4,'recovered',0),(5,'revision',1)]:
            old=frames[i]['plan'][k]
            frames[i]['plan'][k]=val
            with self.assertRaises(ValueError):
                binding.binding_report(v,frames,{1:'turns'})
            frames[i]['plan'][k]=old

    def test_require_prior_deferrals(self):
        frames=[dict(plan=row(6),phase=1)]
        v=dict(mode=6,checked=1,pending_sources=2)
        with self.assertRaises(ValueError):
            binding.binding_report(v,frames,{1:'movement'})
        frames[0]['plan']['recovered']=1
        with self.assertRaises(ValueError):
            binding.binding_report(dict(v,pending_sources=0),frames,{1:'movement'})

    def test_reject_incomplete_or_reordered_replays(self):
        for update in (dict(transition_tag='unknown'),dict(event_count=3),dict(id_count=7),
                       dict(staging_bytes=7*2**20),dict(passages=[])):
            with self.assertRaises(ValueError):
                binding.verify_ranges(dict(record(),**update),[row()])
        for update in (dict(first=1),dict(end=4),dict(failed=0),dict(common=1),dict(sources=0)):
            v=record()
            v['passages'][0].update(update)
            with self.assertRaises(ValueError):
                binding.verify_ranges(v,[row()])
        for k,bad in [('mode',0),('cycles',0),('peak',-1),('cpu_us',True),('delta',0.25)]:
            v=record()
            v['passages'][0]['windows'][3][k]=bad
            with self.assertRaises(ValueError):
                binding.verify_ranges(v,[row()])

    def test_disjoint_end_ranges(self):
        v=record()
        v.update(event_count=4000,id_count=18000,staging_bytes=200000)
        v['passages'].append(dict(record()['passages'][0],first=3998,end=4000))
        binding.verify_ranges(v,[row()]*2000)
        v['passages'][1]['failed']=0
        with self.assertRaises(ValueError):
            binding.verify_ranges(v,[row()]*2000)
        v['passages'][1]['failed']=1
        v['passages'][1]['first']=1
        with self.assertRaises(ValueError):
            binding.verify_ranges(v,[row()]*2000)

    def test_partial_frames_only_relax_boundary_counts(self):
        rows=[dict(row(),frame=i) for i in range(3)]
        item=dict(first=1,end=5,failed=1,common=2,visits=13)
        self.assertEqual(binding.coverage(item,rows),dict(first_frame=0,last_frame=2,changed_frames=3))
        for change in (dict(common=1),dict(visits=8),dict(failed=0),dict(failed=4)):
            with self.assertRaises(ValueError):
                binding.coverage(dict(item,**change),rows)


if __name__ == '__main__':
    unittest.main()
