# SPDX-License-Identifier: 0BSD
import unittest
from unittest.mock import patch

import scope


class ReviewScope(unittest.TestCase):
    def setUp(self):
        self.engine = {"generation": "one", "saves": "two"}
        self.record = {"engine": self.engine, "sites": {"place.next.example": "same"}}

    def plan(self, identity="place.next.example", sha="same", **extra):
        return scope.assess(self.record, self.engine, identity, sha, {"terrain": {}, **extra})

    def test_existing_site(self):
        self.assertEqual(self.plan()["checks"], [])

    def test_new_stock_site(self):
        plan = self.plan(identity="place.next.new")
        self.assertEqual(plan["design"], "new")
        self.assertEqual(plan["changed_systems"], [])
        self.assertIn("capacity", " ".join(plan["checks"]))
        self.assertNotIn("doors", " ".join(plan["checks"]))

    def test_changed_underground(self):
        plan = self.plan(sha="different", paired_doors=True, terrain={"cover": 2})
        self.assertEqual(plan["design"], "edited")
        self.assertEqual(plan["changed_systems"], [])
        self.assertIn("roof", " ".join(plan["checks"]))
        self.assertIn("doors", " ".join(plan["checks"]))

    def test_changed_runtime_with_unchanged_site(self):
        self.record["engine"] = {"generation": "one", "saves": "old"}
        plan = self.plan()
        self.assertEqual(plan["changed_systems"], ["saves"])
        self.assertIn(scope.AFFECTED["saves"], plan["checks"])
        self.assertNotIn(scope.AFFECTED["generation"], plan["checks"])

    def test_removed_dependencies(self):
        self.record["engine"] = dict(self.engine, structures="old")
        self.assertEqual(self.plan()["changed_systems"], ["structures"])

    def test_unknown_reader(self):
        self.record = {}
        self.assertIn("No shared baseline", self.plan()["checks"][0])

    def test_newlines_in_text_only(self):
        root = scope.recipes.ROOT
        text = root / "addons/structures/shape_catalog.gd"
        binary = root / "addons/structures/textures/arrays/original.res"

        def hashes(content):
            with patch.object(type(root), "read_bytes", return_value=content):
                return [scope.digest(root, [path]) for path in (text, binary)]

        a, b = hashes(b"a\r\nb"), hashes(b"a\nb")
        self.assertEqual(a[0], b[0])
        self.assertNotEqual(a[1], b[1])
