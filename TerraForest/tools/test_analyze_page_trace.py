# SPDX-License-Identifier: 0BSD
import unittest

from analyze_page_trace import analyze_trace, DECISIONS, MEASURED, REFERENCE, LENGTH


def trace():
    def window(i, active, read):
        start = i*3000000
        wall = 8000 if active else 9000
        return dict(active=active, valid=True, window_us=[start, start+LENGTH*wall],
                    samples=[] if read else [[wall, 80 if active else 0, 5000, 3000, 50] for _ in range(LENGTH)],
                    digests=['a'*64 for _ in range(LENGTH//16)] if read else [])

    order = [False, True, True, False, True, False, False, True]
    rows = []
    for q in (0, 16, 64):
        group = [[60, min(q or 40, 40), 0, 0, 1, 1, 0],
                 [50, min(q, 39), 1, 0, 1, 0, 0], [30, min(q, 40), 0, 1, 0, 0, 1]]
        group.extend([[20, min(q, 40), 0, 0, 0, 0, 0] for _ in range(LENGTH-3)])
        rows.append(group)
    return dict(valid=True, restored=True, same_revision=True, unsafe=0, script_differences=0,
                layout=[1920, 1080, 4, 6220800], tested=40, gather_us=170, max_eye_error_mm=.03, first=200-LENGTH,
                columns=DECISIONS, reference_columns=REFERENCE, window_columns=MEASURED,
                quotas=[0, 16, 64], rows=rows,
                reference_rows=[[i*100, 0, 0, 700, int(i<4)] for i in range(LENGTH)],
                images=[window(i, m, True) for i, m in enumerate(order[:4])],
                windows=[window(4+i, m, False) for i, m in enumerate(order)])


class TraceTests(unittest.TestCase):
    def test_exact_timing_and_transitions(self):
        r = analyze_trace(trace(), 200, [(15768, 2000)])
        self.assertEqual(r['policies'][1]['share'], .5)
        self.assertEqual(r['policies'][0]['expired'], 1)
        self.assertEqual(r['policies'][2]['max_changes'], 1)
        self.assertEqual(r['original']['frames'], LENGTH*4)
        self.assertEqual(r['sparse']['slowest_60_fps'], 125)
        self.assertEqual(r['saved_window_medians_us'], [1000]*4)
        self.assertEqual(r['free_update_mean_us'], 7920)
        self.assertEqual(r['sections'][0]['omitted'], 2)
        self.assertEqual(r['sections'][-1]['free_update_saved_us'], [1080]*4)
        self.assertEqual(r['approx_MHz'], [None, 2000]+[None]*6)
        self.assertAlmostEqual(r['path_m'], 19.1)

    def test_empty_coverage_reports_no_fraction(self):
        t = trace()
        for row in t['reference_rows']:
            row[-1] = 0
        for group, q in zip(t['rows'], t['quotas']):
            for i, row in enumerate(group):
                row[1:] = [40 if q == 0 and i == 0 else min(q, 40), 0, 0, 0, 0, 0]
        self.assertIsNone(analyze_trace(t, 200)['policies'][1]['share'])

    def test_fails_closed(self):
        for change in (
                lambda t: t.update(layout=[1920, 1080, 5, 6220800]),
                lambda t: t.update(first=10), lambda t: t.update(restored=False),
                lambda t: t.update(same_revision=False), lambda t: t.update(unsafe=1),
                lambda t: t.update(max_eye_error_mm=3), lambda t: t.update(script_differences=1),
                lambda t: t['reference_rows'][1].__setitem__(4, 0),
                lambda t: t['rows'][2].pop(), lambda t: t['rows'][0][0].__setitem__(1, 39),
                lambda t: t['rows'][1][0].__setitem__(1, 17),
                lambda t: t['rows'][1][2].__setitem__(6, 0),
                lambda t: t['rows'][1][1].__setitem__(2, 0),
                lambda t: t['images'][1]['digests'].__setitem__(4, 'b'*64),
                lambda t: t['images'][0]['digests'].pop(),
                lambda t: t['windows'].reverse(), lambda t: t['windows'][2]['samples'].pop(),
                lambda t: t['windows'][1]['samples'][1].__setitem__(1, 0),
                lambda t: t['windows'][0]['samples'][1].__setitem__(1, 1),
                lambda t: t['windows'][0]['samples'][1].__setitem__(4, 51),
                lambda t: t['windows'][1]['window_us'].__setitem__(0, 0),
                lambda t: t['windows'][1]['digests'].append('a'*64)):
            with self.subTest(change=change):
                t = trace()
                change(t)
                with self.assertRaises(ValueError):
                    analyze_trace(t, 200)


if __name__ == '__main__':
    unittest.main()
