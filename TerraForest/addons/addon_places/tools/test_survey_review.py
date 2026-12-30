# SPDX-License-Identifier: 0BSD
import copy
import unittest
from unittest.mock import patch

import survey_review as review


class SurveyMatrix(unittest.TestCase):
    site = "place.next.example"
    case = ("island",38,0)

    def test_seed_list_and_minimum_version(self):
        spec = dict(id=self.site,minimum_generator=38)
        with patch.object(review.review_batch,"seeds",return_value=[0,174]):
            self.assertEqual(review.cases(spec,None,None),[self.case,("island",38,174)])
            with self.assertRaises(ValueError):
                review.cases(spec,"expedition",0)
        self.assertEqual(review.cases(spec,"island",0),[self.case])
        self.assertEqual(review.cases(dict(spec,minimum_generator=29),None,0),
                         [("expedition",33,0),("metropolis",33,0),self.case])
        for bad in [True,-1,2147483648]:
            with self.assertRaises(ValueError):
                review.cases(spec,"island",bad)

    def examples(self):
        info = dict(identity=self.site,recipe="island",seed=0,generator=38,inputs={},marker=7201,build="x",
                    engine="godot",libraries={},support=None,providers=None,changed_native=[],enabled=False,config="library")
        plan = dict(ordinary="old",digest="old",roads=14,places=7,buildings=11,lake_audit={"count":3},fit={},skipped="")
        new = dict(info,enabled=True,config="debug")
        site = dict(ok=True,entrance="(1,2,3)",rotation=1,attempts=17,max_cut=2,max_fill=.25)
        return [(info,plan),copy.deepcopy((info,plan)),(new,dict(plan,places=8,buildings=12,fit=site,digest="new"))]

    def test_order_and_exclusions(self):
        rows = self.examples()
        self.assertIn("turn 1",review.compare(self.site,self.case,rows))
        rows[-1][1].update(places=7,buildings=11,fit={},skipped="no fit")
        self.assertIn("Skipped",review.compare(self.site,self.case,rows))
        rows[-1][1].update(places=8)
        with self.assertRaises(ValueError):
            review.compare(self.site,self.case,rows)

    def test_identity_and_unintended_changes(self):
        for i,col,k in [(0,0,"engine"),(1,0,"marker"),(2,0,"libraries"),(2,0,"generator"),(1,1,"digest"),
                        (2,1,"ordinary"),(2,1,"lake_audit"),(2,1,"roads"),(2,1,"places"),(2,1,"buildings")]:
            rows = self.examples()
            rows[i][col][k] = "changed"
            with self.subTest(field=k),self.assertRaises(ValueError):
                review.compare(self.site,self.case,rows)

    def test_differing_model_inputs_fail_comparison(self):
        rows = self.examples()
        for row in rows:
            row[0]["authoring_identity"]=(14,"a"*64)
        rows[1][0]["authoring_identity"]=(14,"b"*64)
        with self.assertRaisesRegex(ValueError,"authoring inputs"):
            review.compare(self.site,self.case,rows)

    def test_upstream_layout_refusal_is_separate_from_placement(self):
        rows = self.examples()
        reason = dict(reason="A / block 1: No complete terrain-fitting layout in bounded search",
                      street_candidates=10,road_rejections={},lot_rejections={},attempts=25,
                      grid_rejections=3,best_missing=2)
        failures = [(dict(r,diagnose_layout=True),dict(cache_hit=False,layout_refusal=dict(reason)))
                    for r,_ in rows]
        self.assertIn("Unavailable",review.compare(self.site,self.case,failures))
        for index in range(3):
            mixed = failures.copy()
            mixed[index]=rows[index]
            with self.assertRaises(ValueError):
                review.compare(self.site,self.case,mixed)
        failures[2][1]["layout_refusal"]["attempts"]+=1
        with self.assertRaisesRegex(ValueError,"refusal differs"):
            review.compare(self.site,self.case,failures)

    def test_group_budget_and_order(self):
        from types import SimpleNamespace
        jobs = [("island",38,i) for i in range(19)]
        self.assertEqual(list(map(len,review.group(jobs,False))),[9,9,1])
        self.assertEqual(len(review.group(jobs,True)),19)
        job = SimpleNamespace(mode="survey",source=None,config="library",recipe="island",generator=38,seed=0,
                              survey_case=["island/0","island/1"])
        spec = dict(id=self.site,minimum_generator=35)
        self.assertEqual(review.requested(job,spec),jobs[:2])
        for bad in (["island/0","island/0"],["island/1","island/0"],["island/0","island/-1"],
                    ["island/0","bogus/1"],["island/0","island/2147483648"],["island/0","island/00"],
                    ["island/0"],["island/"+str(i) for i in range(10)]):
            with self.assertRaises(ValueError):
                job.survey_case=bad
                review.requested(job,spec)

    def test_all_group_members_uncached(self):
        batch = [self.case,("metropolis",35,42)]
        info = dict(utc="test",mode="survey",recipe="island",generator=38,seed=0,survey_cases=list(map(list,batch)))
        data = dict(mode="survey",failures=[],cases=[
            dict(scenario=list(key),plan=dict(cache_hit=False,digest=key[0])) for key in batch])
        series=review.unpack(info,data,batch)
        self.assertEqual([r["seed"] for r,_ in series],[0,42])
        self.assertEqual(series[1][1]["digest"],"metropolis")
        warm = dict(data,authoring=dict(inputs=114,us=333,sha256="0"*64))
        self.assertEqual(review.unpack(info,warm,batch)[0][0]["authoring_identity"],(114,"0"*64))
        warm["authoring"]["inputs"]=0
        with self.assertRaisesRegex(ValueError,"invalid survey resources"):
            review.unpack(info,warm,batch)
        for bad in (data["cases"][:1],data["cases"][::-1],data["cases"]*2):
            with self.assertRaises(ValueError):
                review.unpack(info,dict(data,cases=bad),batch)
        data["cases"][1]["plan"]["cache_hit"]=True
        with self.assertRaises(ValueError):
            review.unpack(info,data,batch)
