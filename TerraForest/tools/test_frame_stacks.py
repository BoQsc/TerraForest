# SPDX-License-Identifier: 0BSD
import unittest
from analyze_frame_stacks import clock_mapping


class StackClockTests(unittest.TestCase):
    def test_independent_clock_origins_match_with_explicit_uncertainty(self):
        offset, uncertainty = clock_mapping(
            dict(ticks_before=100000, ticks_after=100004, unix_us=10001000),
            dict(qpc_before_ns=2000000000, qpc_after_ns=2000002000, unix_ns=10000000000))
        self.assertAlmostEqual(2001001000/1000+offset,100002)
        self.assertEqual(uncertainty,1003)


if __name__ == '__main__':
    unittest.main()
