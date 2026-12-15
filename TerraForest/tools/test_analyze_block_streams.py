# SPDX-License-Identifier: 0BSD
import copy
import unittest

from analyze_block_streams import compare, repeat


def fixture():
    windows=[dict(bulk=b,us=1000 if b else 3100,cycles=300 if b else 1300,
                  cpu_us=0 if b else 3000,engine_peak=1800000,engine_delta=0,mismatches=0)
             for b in [False,False]+[False,True,True,False]*3]
    return dict(layout=0,vertices=1024,indices=1536,repeats=3072,bytes=47104,
                private_before=70000,private_after=71000,peak=80000,
                sha256='9'*64,windows=windows)


class Arrays(unittest.TestCase):
    def test_compare_pair_order_and_repeat_counts(self):
        data=fixture()
        data['windows'][1]['us']+=43
        data['windows'][4]['us']=3101
        stats=compare(0,data)
        self.assertEqual(stats['savings']['us'],[2100,-1,2100,2100,2100,2100])
        self.assertEqual(stats['sets']['total']['us'],18600)
        self.assertEqual(stats['bulk']['total']['cpu_us'],0)
        self.assertEqual(stats['control_difference']['us'],43)
        self.assertEqual(stats['arrays_per_window'],15360)

    def test_require_complete_geometry_and_samples(self):
        data=fixture()
        for change in (dict(layout=2),dict(vertices=0),dict(indices=1535),dict(bytes=3),dict(repeats=27),
                       dict(sha256='9'*63),dict(windows=data['windows'][:-1]),dict(private_before=80001)):
            with self.assertRaises(ValueError):
                compare(0,dict(data,**change))
        for change in (dict(bulk=True),dict(us=-1),dict(cycles=0),dict(mismatches=1),
                       dict(engine_delta=1.2),dict(engine_peak=0),dict(cpu_us=-1)):
            case=copy.deepcopy(data)
            case['windows'][0].update(change)
            with self.assertRaises(ValueError):
                compare(0,case)

    def test_require_independent_matched_runs_and_report_losses(self):
        a=dict(utc='first',test='a',engine='b',native={'structures':'c'},checks=3,
               layouts=[compare(0,fixture())])
        b=copy.deepcopy(a)
        with self.assertRaises(ValueError):
            repeat(a,b)
        b['utc']='second'
        b['layouts'][0]['savings']['cycles'][:2]=[0,-4]
        data=repeat(a,b)
        self.assertEqual(data['pairs'],12)
        self.assertEqual(data['meshes_including_controls'],86016)
        cycles=data['totals_excluding_controls']['cycles']
        self.assertEqual((cycles['wins'],cycles['losses'],cycles['ties']),(10,1,1))
        with self.assertRaises(ValueError):
            repeat(a,dict(b,native={'structures':'d'}))
        b['layouts'][0]['sha256']='1'*64
        with self.assertRaises(ValueError):
            repeat(a,b)
