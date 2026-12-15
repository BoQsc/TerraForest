# SPDX-License-Identifier: 0BSD
import json
import unittest

from analyze_replication_selection import CASES, PAIRS, measurements, paired, publications


def fixture(trial=False, saving=0):
    rows = []
    packets = payload = total = 0
    for spec in CASES:
        name, peers, families, count, rounds = spec
        relevant = 1 if name == 'sparse' else count
        visits = peers * rounds * relevant
        size = peers * relevant * 56
        a, b = [rounds*10, 10, 10, 10, 10, 60], [rounds*(10-saving), 10, 10, 12, 10, 60]
        rows.append('INTEREST_CASE ' + json.dumps([spec, size, visits, [[a, b]]*PAIRS]))
        payload += size * (PAIRS+1)
        packets += peers * families * rounds * (PAIRS+1)
        total += visits
    rows.append(f'INTEREST_OK failures=0 trial={str(trial).lower()} packets={packets} bytes={payload} visits_per_suite={total}')
    return rows


def sample(trial=False, saving=0):
    rows, totals = measurements(fixture(trial, saving), trial)
    return dict(ids={'fixture':'a'}, totals=totals, peak=1024, rows=rows)


class RegistryEvidence(unittest.TestCase):
    def test_publication_matrix_preserves_actual_maximum(self):
        lines, calls, bodies = [], 0, 0
        for peers, families in [(1, 4), (3, 4), (3, 16), (3, 32), (16, 4), (16, 16), (16, 32)]:
            for changing in (False, True):
                count = peers * families
                pairs = [[[800, 10, 10], [820, 10, 30 if j == 1 else 12]] for j in range(PAIRS)]
                lines.append('PUBLICATION_CASE ' + json.dumps([[peers, families], changing, count, pairs]))
                calls += peers * 80 * (PAIRS + 1)
                bodies += count * (PAIRS + 1)
        lines.append(f'PUBLICATION_OK failures=0 trial=false calls={calls} bodies={bodies}')
        rows, totals = publications(lines, False)
        item = dict(ids={'fixture':'a'}, totals=totals, peak=1024, rows=rows)
        self.assertEqual([10, 30], paired(item, item)['scenarios']['3p16f_changing']['round_us']['maximum'])
        for bad in (lines[1:], [lines[1], *lines[1:]], [*lines[:-1], lines[-1]+'0'], lines+['FAIL mismatched']):
            with self.assertRaises(ValueError):
                publications(bad, False)

    def test_strict_spread_threshold_and_tail(self):
        for saving, expected in ((2, 'faster'), (1, 'inconclusive'), (-2, 'slower')):
            row = paired(sample(), sample(True, saving))['scenarios']['dense']
            self.assertEqual(expected, row['result'])
            self.assertEqual([10, 12], row['round_us']['maximum'])
        self.assertEqual('inconclusive', paired(sample(False, 2), sample(True, 2))['scenarios']['dense']['result'])

    def test_require_seven_balanced_pairs(self):
        b = sample(True, 2)
        for i in range(2):
            b['rows'][0][3][i][1][0] = 1100
        self.assertEqual('inconclusive', paired(sample(), b)['scenarios']['sparse']['result'])

    def test_reject_unmatched_inputs(self):
        for field in ('ids', 'totals', 'rows'):
            b = sample(True)
            if field == 'rows':
                b['rows'][3][1] += 56
            else:
                b[field] = {}
            with self.assertRaises(ValueError):
                paired(sample(), b)

    def test_reject_missing_duplicate_or_wrong_run(self):
        lines = fixture()
        for bad in (lines[1:], lines + [lines[-1]], lines + ['INTEREST_MISMATCH x'],
                    [*lines[:-1], lines[-1]+'0'], [lines[1], *lines[1:]]):
            with self.assertRaises(ValueError):
                measurements(bad, False)
        with self.assertRaises(ValueError):
            measurements(lines, True)

    def test_reject_partial_or_incoherent_delivery(self):
        for variant in ('pairs', 'peak', 'size', 'visits'):
            lines = fixture()
            row = json.loads(lines[1].removeprefix('INTEREST_CASE '))
            if variant == 'pairs':
                row[3].pop()
            elif variant == 'peak':
                row[3][0][0][3] = 9
            elif variant == 'size':
                row[1] -= 56
            else:
                row[2] += 1
            lines[1] = 'INTEREST_CASE ' + json.dumps(row)
            with self.assertRaises(ValueError):
                measurements(lines, False)
