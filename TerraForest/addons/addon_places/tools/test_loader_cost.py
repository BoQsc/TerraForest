# SPDX-License-Identifier: 0BSD
import unittest

import stage_runtime  # Add the maintained shared tools directory.
import recipes
import loader_cost
import review_inputs


class LoadingMeasurements(unittest.TestCase):
    def test_includes_edges(self):
        rows = [[n,n+2,n*2,n//2,n//4] for n in range(0,100,10)]
        m = loader_cost.bounds(rows,13,75)
        self.assertEqual(m["samples"],6)
        self.assertEqual(m["cycles"],[100,140])
        self.assertEqual(m["cpu_us"],[37,53])
        self.assertEqual(m["edges"], [rows[i] for i in [1,2,7,8]])
        for start,end in ((0,75),(13,100),(75,13),(15,30)):
            with self.assertRaises(ValueError):
                loader_cost.bounds(rows,start,end)
        with self.assertRaises(ValueError):
            loader_cost.bounds(rows[::-1],13,75)
        with self.assertRaises(ValueError):
            loader_cost.bounds([[0,1,1,1,1]]+rows[1:],5,6)

    def test_generation_timings_group_short_transitions(self):
        rows = [[n,n+2,n*2,n//2,n//4] for n in range(0,1000000,10000)]
        phases = loader_cost.transitions(rows,20000,850000,[(10000,"first"),(200000,"end"),
                                                             (240000,"short"),(590000,"later")])
        self.assertEqual(list(phases),["end","later","shutdown"])
        self.assertEqual([x["elapsed_us"] for x in phases.values()],[200000,390000,240000])
        with self.assertRaises(ValueError):
            loader_cost.transitions(rows,20000,850000,[(990000,"bad")])

    def test_split_overlapping_render_preparation(self):
        rows = [[n,n+2,n*2,n//2,n//4] for n in range(0,200,10)]
        parts = loader_cost.inputs(rows, 13, 184, 67)
        self.assertEqual(parts["models"],loader_cost.bounds(rows,13,80))
        self.assertEqual(parts["overlap"],loader_cost.bounds(rows,80,184))
        for duration in (-3,0,171,200):
            with self.assertRaises(ValueError):
                loader_cost.inputs(rows, 13,184,duration)

    def test_alternating_mesh_overlap(self):
        rows = [[n,n+2,n*2,n//2,n//4] for n in range(0,2000,10)]
        waves = [dict(arm=k, window=[100*i+7,100*i+94],ok=True,render_cycles=20,thread_cycles=30)
                 for i,k in enumerate("AA"+"ABBA"*3)]
        self.assertEqual(len(loader_cost.wave_bounds(rows,0,1800,waves)),14)
        for bad in (waves[1:],waves[::-1],waves[:-1]+[dict(waves[-1],ok=False)],
                    waves[:-1]+[dict(waves[-1],window=[10,20])]):
            with self.assertRaises(ValueError):
                loader_cost.wave_bounds(rows,0,1800,bad)

    def test_one_known_loader_per_queue(self):
        current = (recipes.ROOT / "addons/world_runtime/startup_resources.gd").read_bytes()
        choices = review_inputs.STARTUP
        sources = {key:review_inputs.bind(current,choices,key) for key in choices}
        self.assertEqual(len(set(sources.values())), len(choices))
        self.assertIn(current.replace(b"\r\n",b"\n"),sources.values())
        for data in sources.values():
            for requested, wanted in sources.items():
                self.assertEqual(review_inputs.bind(data,choices,requested),wanted)
