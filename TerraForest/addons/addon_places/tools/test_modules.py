# SPDX-License-Identifier: 0BSD
"""Exercise offline assemblies independently of native placement and movement."""
from collections import Counter
import json
from pathlib import Path
import runpy
import sys
import unittest

import recipes

LIB = Path(__file__).resolve().parents[1]
HOME = LIB / "next/alder_run"
sys.path.insert(0, str(LIB / "kits"))
import modules as kit


class AssemblyTests(unittest.TestCase):
    def test_all_town_yard_poses(self):
        words = {kit.word(finish, shape, turn) for shape in range(1, 37)
                 for turn in range(4 if shape <= 8 else 24) for finish in range(7)}
        self.assertEqual(len(words), 704 * 7)
        self.assertTrue(all(recipes.stock_word(w) for w in words))
        for args in [(7,), (0, 0), (0, 37), (1, 3, 4), (0, 9, 24)]:
            with self.assertRaises(ValueError):
                kit.word(*args)

    def test_switchbacks(self):
        for pairs, rise, width, base in [(1, 3, 2, 0), (2, 3, 2, 0), (3, 4, 3, 2)]:
            s = kit.Structure("yard")
            path = kit.switchback(s, -6, base, 5, pairs=pairs, rise=rise, width=width)
            self.assertEqual(path[0][1], base)
            self.assertEqual(path[-1][1], base + 2 * rise * pairs)
            counts = Counter(s.cells.values())
            for yaw in [1, 3]:
                self.assertEqual(counts[kit.word(kit.TREAD, 3, yaw)], pairs * rise * width)
            self.assertEqual(counts[kit.word(kit.TREAD, 8)], pairs * 2 * width * (2*width+1))
            self.assertEqual(sum(name=="stair_side" for name, pose in s.parts), pairs * 4 * rise)
            with self.assertRaises(ValueError):
                s.cell(*next(iter(s.cells)), kit.PINE)
        with self.assertRaises(ValueError):
            kit.switchback(kit.Structure("test"), 0, 0, 0, width=1)

    def test_standard_frame(self):
        for pairs in (1, 2, 3):
            s = kit.Structure("yard")
            kit.switchback(s, 7, 3, -6, pairs=pairs, frame=True)
            parts = Counter(key for key, _ in s.parts)
            self.assertEqual(parts["leg"], 2 * (pairs*4-1))
            self.assertEqual(parts["cross_brace"], pairs*4-1)
            self.assertEqual(max(t[10] for key, t in s.parts if key=="leg"), 6*pairs)
        with self.assertRaises(ValueError):
            kit.switchback(kit.Structure("yard"), 0, 0, 0, width=3, frame=True)

    def test_turns_keep_cells_props_and_walk_together(self):
        module = kit.Structure("sample")
        module.cell(-1, 0, 0, kit.TREAD, 35, 10)
        module.cell(0, 1, 0, kit.TREAD, 3, 3)
        module.part("stair_side", .5, 1, -.075)
        path = [[.5, 1, .5]]
        s = kit.Structure("yard")
        self.assertEqual(s.assemble(module, (2,1,-1), 3, path), [[2.5, 2, -1.5]])
        self.assertEqual(s.cells[(2,1,-1)], kit.word(kit.TREAD, 35, 9))
        self.assertEqual(s.cells[(2,2,-2)], kit.word(kit.TREAD, 3, 2))
        self.assertEqual(s.parts[0][1], (0,0,1, 0,1,0, -1,0,0, 1.925,2,-1.5))
        with self.assertRaises(ValueError):
            s.assemble(module, (2,1,-1), 3)
        self.assertEqual(len(s.parts), 1)
        s = module
        for _ in range(4):
            dst = kit.Structure("sample")
            path = dst.assemble(s, (0,0,0), 1, path)
            s = dst
        self.assertEqual(s.cells, module.cells)
        self.assertEqual(s.parts, module.parts)
        self.assertEqual(path, [[.5,1,.5]])

    def test_hip(self):
        s = kit.Structure("test")
        kit.hip(s, -3, 1, 10, 12)
        self.assertEqual(len({(x,z) for x,y,z in s.cells}), 144)
        self.assertEqual(max(y for x,y,z in s.cells), 12)
        with self.assertRaises(ValueError):
            kit.hip(s, 0, 0, 0, 6)

    def test_depot_matches_authoring_sources(self):
        draft = runpy.run_path(str(HOME / "author.py"))
        for name, data in draft["outputs"]().items():
            self.assertEqual((HOME / name).read_bytes().replace(b"\r\n", b"\n"), data, name)
        s, _ = draft["design"]()
        self.assertEqual(set(draft["MODELS"]), {name for name, _ in s.parts})
        self.assertEqual(set(range(7)), {w & 7 for w in s.cells.values()})
        spec = json.loads((HOME / "reservations.json").read_bytes())["clearances"][0]
        self.assertEqual(spec["size"], [7, 3.5, 3.5])
        self.assertTrue(all((x,-1,z) in s.cells for x in range(-18,-11) for z in range(4)))


if __name__ == "__main__":
    unittest.main()
