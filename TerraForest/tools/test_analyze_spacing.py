# SPDX-License-Identifier: 0BSD
import copy
import json
from pathlib import Path
import unittest
from unittest.mock import patch

from analyze_spacing import KINDS, TICKS, compare_live, inspect, synthetic, validate_play, work


class SpacingEvidence(unittest.TestCase):
    def setUp(self):
        self.data = dict(mode='direct',samples=6720,accepted=120,contacts=20,damage=1.5,
                         motion=['2'*64]*7,digest='3'*64,replay=True,routes=[12]*TICKS,
                         planning_us=[500]*TICKS,tick_us=[600]*TICKS,us=[100]*TICKS)
        self.command = ['--spacing-live=direct','--spacing-clock-replay',
                        '--spacing-units='+bytes([12]*TICKS).hex()]
        self.logs = ['SPACING_ADVANCE 16 runs=420 first=(1,2,3) end=(3,2,1) budget=true']
        for k in KINDS:
            for i in range(0,TICKS,60):
                self.logs.append(f'SPACING_HASH {k} {i} '+('a'*3840))

    def read(self, data=None, command=None, lines=None):
        return validate_play(command or self.command, (lines or self.logs)+
                             ['SPACING_PLAY '+json.dumps(data or self.data)])

    def test_partial_or_mislabeled_hashes(self):
        for logs in (self.logs[:-1], self.logs+[self.logs[-1]],
                     [line.replace('motion 0 ','state 0 ') for line in self.logs],
                     [line.replace('budget=true','budget=false') for line in self.logs]):
            with self.assertRaises(ValueError):
                self.read(lines=logs)

    def test_live_and_recorded_schedules(self):
        self.assertEqual(bytes([12]*TICKS), work(self.read()[0]))
        self.read(dict(self.data,replay=False),self.command[:1])
        for command in [self.command[:1],self.command[:-1],self.command[1:],
                        self.command[:-1]+['--spacing-units='+bytes([10]*TICKS).hex()]]:
            with self.assertRaises(ValueError):
                self.read(command=command)
        for changes in (dict(routes=[49]*TICKS),dict(contacts=0),dict(samples=6719),
                        dict(us=[1]*419),dict(planning_us=[501]*TICKS),dict(damage=float('nan')),
                        dict(mode='reference'),dict(motion=['1'*64]*6)):
            with self.assertRaises(ValueError):
                self.read(dict(self.data,**changes))

    def test_changes_are_visible_even_when_totals_match(self):
        ref = self.read()
        changed = copy.deepcopy(ref)
        changed[0]['routes'][7] = 3
        changed[1]['animation'][-1] = '0'*64
        report = compare_live([ref,changed])
        self.assertFalse(report[0]['changes'])
        self.assertEqual({'routes':dict(first=8,count=1),'animation':dict(first=420,count=1)},
                         report[1]['changes'])
        self.assertEqual(100, report[0]['spacing_us']['p95'])

    def test_compare_refuses_different_inputs(self):
        with patch('analyze_spacing.read_replay',side_effect=[('a',[],[]),('b',[],[])]):
            with self.assertRaisesRegex(ValueError,'Different fixtures'):
                inspect([Path('a'),Path('b')],'live')

    def test_matrix_requires_all_sizes_and_orders(self):
        live = dict(samples=3840,accepted=100,damage=4,digest='f'*64)
        rows = ['SPACING_LIVE '+json.dumps(live)]
        cases = [('edges',16)]+[(k,n) for k in ('dense','groups') for n in (6,16,32,64,128)]
        for k,n in cases:
            count = 12 if k=='edges' else 120
            row = dict(count=n,layout=k,rounds=count,digest='a'*64,accepted=10,
                       candidates=[20,11],us=[[1]*count]*5)
            rows.append('SPACING_CASE '+json.dumps(row))
        self.assertEqual(len(synthetic(rows)[1]),11)
        for bad in (rows[:-1],rows+[rows[-1]],
                    rows[:-1]+['SPACING_CASE '+json.dumps(dict(row,candidates=[20,9]))]):
            with self.assertRaises(ValueError):
                synthetic(bad)
        with patch('analyze_spacing.read_replay',return_value=('a',[],rows)):
            with self.assertRaisesRegex(ValueError,'both test orders'):
                inspect([Path('a'),Path('b')],'matrix')
