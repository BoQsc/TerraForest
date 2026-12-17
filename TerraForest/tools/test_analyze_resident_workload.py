# SPDX-License-Identifier: 0BSD
"""Offline workload checks with synthetic ticks. No game, save or local reports needed."""
import unittest

import analyze_resident_workload as survey


def step(ticks):
    return [2, 1, [1, 1], *([[ticks, ticks]]*5), [ticks+1, ticks+1]]


def observation():
    return [[0]*8, [16]+[0]*11, 'a'*64, [210, 117], 'b'*64, 51, 'c'*64, 14, 0, 27, 8.0, 2, 0]


class WorkloadChecks(unittest.TestCase):
    def test_population_includes_pending_detachment(self):
        schedules = [list(survey.schedule(*case)) for case in survey.CASES]
        self.assertEqual(list(map(len, schedules)), [289, 294, 294, 294, 309])
        self.assertEqual(schedules[2][-6:-3], [(6, 5, 1, 0), (5, 5, 1, 1), (5, 5, 1, 0)])
        self.assertEqual(schedules[3][-6], (16, 14, 2, 0))
        self.assertEqual(schedules[4][:2], [(12, 10, 2, 0), (10, 8, 4, 0)])
        self.assertEqual(schedules[4][15:-6], [(16, 16, 12, 0)]*288)
        self.assertEqual(schedules[4][-6:], [(16, 16, 12, 12), (16, 14, 14, 0), (14, 14, 12, 0),
                                              (16, 16, 12, 0), (16, 16, 12, 0), (0, 0, 0, 0)])

    def test_no_dropped_body_or_clipped_contact(self):
        expected = 16, 14, 14, 0
        for key, value in ((3, [180, 90]), (7, 16), (8, 1), (9, 960), (5, 9), (6, ''), (11, 3)):
            row = observation()
            row[key] = value
            with self.subTest(field=key), self.assertRaises(ValueError):
                survey.observe(row, expected)

    def test_work_and_signatures_survive_time_noise(self):
        expected = 16, 14, 14, 0
        first = survey.observe(observation(), expected)
        later = observation()
        later[0][0], later[1][3], later[1][8], later[12] = 123, 123, 456, 789
        self.assertEqual(first, survey.observe(later, expected))
        for field in (1, 2, 4, 5, 6, 10):
            changed = observation()
            if field == 1:
                changed[1][9] += 1
            else:
                changed[field] = 'f'*64 if field in (2,4,6) else changed[field]+1
            with self.subTest(field=field):
                self.assertNotEqual(first, survey.observe(changed, expected))

    def test_gate_before_rounding_and_nearest_rank(self):
        data = [step(30000)]*99 + [step(30001)]
        self.assertEqual(survey.distribution(data, 10_000_000),
                         [100, 1, '3.000', '3.000', '3.000', '3.000', '-0.000'])
        self.assertEqual(survey.distribution([step(1000), step(3000)], 1_000_000)[2], '2.000')

    def test_do_not_mix_clocks_across_ticks(self):
        work = [observation(), observation()]
        room = dict(times=[step(6000), step(4000)], work=work, full=False)
        work[0][1][3], work[1][1][3] = 2999, 1500
        self.assertEqual(survey.residuals(room, 1_000_000), (1, '3.001'))
        work[1][1][3] = 4001
        with self.assertRaises(ValueError):
            survey.residuals(room, 1_000_000)

    def test_gate_includes_release_and_refill(self):
        rooms = [dict(times=[step(3000)], first={'supply':{'overruns':0}}) for _ in survey.CASES]
        samples = [dict(qpc=1_000_000, worlds=rooms)]
        self.assertEqual(survey.gates(samples), [])
        rooms[1]['first']['supply']['overruns'] = 1
        rooms[2]['times'].append(step(3001))
        self.assertEqual(survey.gates(samples), ['One refill','Six steps'])


if __name__ == '__main__':
    unittest.main()
