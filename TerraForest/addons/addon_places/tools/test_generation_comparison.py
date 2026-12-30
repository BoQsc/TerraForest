# SPDX-License-Identifier: 0BSD
import unittest

import generation_comparison as audit


class GenerationCost(unittest.TestCase):
    def test_isolated_cost_excludes_mount(self):
        stats=dict(cpu_window=[500,2000500],elapsed_us=2000000)
        meter=dict(loader=dict(elapsed_us=2000000,cpu_us=[1800000,1900000],cycles=[5000000,5100000]))
        inputs=dict(started=17,completed=17,render_models=110,peak_pending=3,render_prepare_ms=1020)
        self.assertEqual(audit.task_costs({}, {}, {}), {})
        item=audit.task_costs(stats,meter,inputs)
        self.assertEqual(item["task_cpu_low_s"],1.8)
        self.assertEqual(item["task_cycles_high_M"],5.1)
        for q in (dict(inputs,started=18),dict(inputs,peak_pending=5)):
            with self.assertRaises(ValueError):
                audit.task_costs(stats,meter,q)
        for key,val in (("elapsed_us",1),("cycles",[7,0]),("cpu_us",[2,1])):
            wrong=dict(meter["loader"])
            wrong[key]=val
            with self.assertRaises(ValueError):
                audit.task_costs(stats,dict(loader=wrong),inputs)


    def test_strict_generation_verifies_code_and_assets(self):
        rows = [dict(utc=str(i), config="library" if phase=="A" else "debug",
                     build="bb", libraries={"terrain":"v1"}, inputs={"world.gd":"x"},
                     enabled=phase=="B", result={"live_storage":{"reason":""}},
                     identity="one", engine="4", seed=3, generator=35, marker=7300,
                     recipe="expedition",support=None,providers=None,prefetch=None,
                     changed_native=[],object_profiles=None) for i,phase in enumerate("AAABABAB")]
        audit.validate_inputs(rows)
        for key,value in [("inputs",{"world.gd":"y"}),("seed",2),("config","release"),
                          ("libraries",{}),("providers","other"),("build","aa"),
                          ("result",{"live_storage":{"reason":"growth"}})]:
            with self.assertRaises(ValueError):
                audit.validate_inputs(rows[:-1]+[dict(rows[-1],**{key:value})])
        with self.assertRaises(ValueError):
            audit.validate_inputs(rows[:-1])
        for row in rows:
            if not row["enabled"]:
                row.update(config="reference",build="",libraries={})
            else:
                row["inputs"][".build/places_integration/runtime/private.dll"]="2"
        audit.validate_inputs(rows)
