# SPDX-License-Identifier: 0BSD
import unittest
from unittest.mock import patch

import review_status as status


def sample(**changes):
    values = dict(identity="site", config="release", created_with_site=True, mode="inspect",
                  recipe="island", generator=38, seed=1703, enabled=True)
    return dict(values, **changes)


class LastAttempt(unittest.TestCase):
    def test_select_latest_even_when_failed_or_unfinished(self):
        old = sample(result={"passed":True})
        bad = sample(result={"passed":False})
        records = [("b",bad),("a",old),("d",sample(identity="different"))]
        key = ("inspect","release","site")
        rows = status.select(records,"site",None,None)
        self.assertEqual(list(rows),[key])
        self.assertEqual(status.outcome(*rows[key]),"failed")
        records.append(("c",sample()))
        rows = status.select(records,"site",None,None)
        self.assertEqual(status.outcome(*rows[key]),"unfinished")

    def test_preset_filter_reads_all_grouped_seeds(self):
        group = sample(mode="survey",survey_cases=[["island",38,1703],["expedition",33,0]])
        data = [("b",group)]
        self.assertEqual(len(status.select(data,"site","expedition",0)),1)
        self.assertFalse(status.select(data,"site","island",0))
        self.assertFalse(status.select(data,"site","metropolis",None))

    def test_old_saves_and_probes_cannot_replace_the_latest_normal_run(self):
        jobs = [sample(mode="travel"),sample(mode="travel",phase_timing=True),
                sample(mode="travel",config="installed"),sample(mode="travel",created_with_site=False)]
        self.assertEqual(len(status.select(enumerate(jobs),"site",None,None)),4)

    def test_changed_files_and_missing_inputs_have_separate_reasons(self):
        now = {"a/place/art.res":"current","tests/test.gd":"new","world.gd":"changed"}
        receipt = sample(inputs=now,build="R2")
        self.assertEqual(status.differences(receipt,now,set(now),"R2","a/place"),"match")
        old = sample(inputs={"a/place/art.res":"old","tests/test.gd":"old"},build="R1")
        self.assertEqual(status.differences(old,now,set(now),"R2","a/place"),
                         "Place, checks, native stage, runtime")

    def test_review_recipe_does_not_change_runtime_identity(self):
        now={"a/place/review.json":"new","a/place/props.res":"original"}
        old=sample(inputs={**now,"a/place/review.json":"old"},build="stage")
        self.assertEqual(status.differences(old,now,set(now),"stage","a/place"),"review recipe")
        now["a/place/props.res"]="changed"
        self.assertEqual(status.differences(old,now,set(now),"stage","a/place"),"Place, review recipe")

    def test_completed_requires_verified_result(self):
        trial = sample(result=dict(passed=True,private_desktop=True,changed=[],runtime_slot=dict(qualified=True),
                                   resources=dict(exceeded=False),live_storage=dict(reason="")))
        with patch.object(status.runner,"source_receipt",return_value=trial):
            self.assertEqual(status.outcome("b",trial),"recorded")
        with patch.object(status.runner,"source_receipt",return_value=sample()):
            with self.assertRaises(ValueError):
                status.outcome("b",trial)
        trial["result"]["runtime_slot"]["qualified"]=False
        self.assertEqual(status.outcome("b",trial),"disqualified")
        del trial["result"]["live_storage"]
        self.assertEqual(status.outcome("b",trial),"prior format")
