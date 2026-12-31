# SPDX-License-Identifier: 0BSD
"""Small, in-memory checks for the native hand input audit."""
import unittest
from bind_audit import crossings, pierce, np


class CrossingTests(unittest.TestCase):
    def test_strict_contacts(self):
        points = np.array([
            [[0, 0, 0], [3, 0, 0], [0, 2, 0]],
            [[.3, .3, -1], [.3, .3, 1], [.5, .4, 1]],
            [[2, 2, 2], [3, 3, 3], [2, 2, 3]],
            [[.1, .1, 0], [.2, .1, 0], [.1, .15, 0]],
            [[3, 0, 0], [4, 0, 0], [3, 1, 1]]
        ], dtype=float)
        indices = np.arange(15).reshape(-1, 3)
        flat = points.reshape(-1, 3)
        for surface in (flat, flat*[-1., 1., 1.]):
            for faces in (indices, indices[:, ::-1]):
                self.assertEqual(crossings(surface, faces).tolist(), [[0, 1]])

    def test_shared_vertex(self):
        p = np.array([[0, 0, 0], [3, 0, 0], [0, 2, 0], [.3, .3, -1], [.3, .3, 1]], dtype=float)
        faces = np.array([[0, 1, 2], [0, 3, 4]])
        self.assertTrue(pierce(p[faces[1:]], p[faces[:1]])[0])
        self.assertEqual(len(crossings(p, faces)), 0)

    def test_sweep_against_all_pairs(self):
        v = np.random.default_rng(42).random((531, 3))
        f = np.arange(len(v)).reshape(-1, 3)
        i, j = np.triu_indices(len(f), k=1)
        a, b = v[f[i]], v[f[j]]
        hit = pierce(a, b) | pierce(b, a)
        result = crossings(v, f)
        self.assertEqual(len(result), int(hit.sum()))
        self.assertEqual(set(map(tuple, result)), set(zip(i[hit], j[hit])))


if __name__=="__main__":
    unittest.main()
