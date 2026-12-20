# SPDX-License-Identifier: 0BSD
"""Reject misattributed and incomplete scene measurements using synthetic evidence."""
from copy import deepcopy
import unittest
from unittest.mock import patch

import analyze_world_handoff as h
from test_analyze_world_publication import sample


def scene(trial=True, deep=False):
    data = sample('deep-owned' if deep else 'owned')
    data['digest'] = h.WORLD
    data['hooks'] = [int(trial)]*2
    data['publication']['digest'] = h.MODELS
    if deep:
        data['snapshot_hash'] = h.STORES
        data['publication']['audit'] = h.BATCHES
    sub = data['handoff'] = dict(driver=trial, trial=trial, hooks=[0, 0], pool=[True, trial, 0],
                                 before=[4 if trial else 0, 0, 0], after=[4, 4, 1],
                                 fixture=[1000, 500, 300, 2, 200, 30], prepare=[200, 100, 50, 0, 50, 2],
                                 dispose=[300, 90, 0, 0, -250, -32], rows=[], details=[], draw=10)
    if deep:
        sub['edit'] = [3, 21, 100, True, '1'*64, '2'*64]
    if trial:
        sub['receipt'] = dict(open=False, fault=False, completed=96, serial=96, last=105, turns=90,
                              requested=-1, driven=-1, active=1, admitted=1, following=25)
    for i, row in enumerate(h.b.rows(data['samples'], 27, 128)[:96], 1):
        active = int(i not in h.HOLD)
        edit = int(i in h.EDIT)
        sub['rows'].extend([row[6]+10, row[7]-20, 10, 20, 30, 40, 50, 0, 0, 0, 0, 1,
                            row[0] if trial else -1, active, 1, 2, 3, 0, 0, 0, 0,
                            row[10]+50 if deep else 0, int(not trial), active, edit])
        if deep:
            sub['details'].extend([0, 0, 1-edit, int(54 <= i <= 56), 0, 0, 0, 0, 0,
                                   1-edit, 0 if i in (32, 33) else 1-edit, active])
    return data


def run(index, trial=False, deep=False):
    data = scene(trial, deep)
    mode = ('deep-' if deep else '') + ('owned' if trial else 'reference')
    trace, spans = h.validate(data, 'pressure', mode)
    return dict(id=str(index+100), start=2*index+1, end=2*index+2, data=data, trace=trace, spans=spans,
                rss=1000, private=2000, sources=dict.fromkeys(h.PINS, 'a'*64), pin='same')


def complete_run(trial, deep):
    data = scene(trial, deep)
    part = data['handoff']
    part.update(navigator='NativeSceneNavigator', fresh=[], support=[], navigation=[], surfaces=[],
                edit=[3, 21, 101, True, '300cae7167d1d8520d8ae4ec411c90747f9389c4235895761bd84792330da3c3',
                      'ede1612791cb7d5be87642aa1afddee544a0d7f6615ab596955ee114783b7632'])
    base = h.b.rows(data['samples'], 27, 128)[95]
    totals = 0
    if deep:
        if trial:
            part['faults'] = [True]*7
        part['cases'] = []
        for name in h.CASES:
            match = trial and name in ('floor', 'moved', 'excluded', 'far')
            part['cases'].append([name, 'd'*64, [18, 1, 1, 1, 17, 17, 0] if match else [18, 18, 0, 0, 0, 0, 0]])
    for tick in range(1, h.b.N+1):
        edges, samples, shared = {1:(12,252,220), 2:(1,2,0), 43:(12,251,219), 57:(12,235,200)}.get(tick, (0,0,0))
        totals += edges
        data['turns'][tick*5-1] = totals
        if not deep:
            continue
        if not trial:
            shared = 0
        part['navigation'].extend([1, 2, 1, edges, 120, 0, edges, samples, samples-shared, edges, edges, 0, 0, 1, 0, 1])
        part['surfaces'].extend([int(bool(shared)), int(bool(shared)), shared, shared, 0])
    qpc = base[13]+100
    for i in range(24):
        frame = base[0]+2+i
        part['fresh'].extend([frame, base[1]+2+i, *(qpc+k for k in range(10)), frame if trial else -1, int(i >= 3),
                              int(i < 3), max(0, i-2), 10 if i == 3 else 0, 100, 30, 200, 300, qpc+15, 1, 2, -10, -1])
        qpc += 20
        if deep:
            part['support'].extend([0]*12 if i != 3 else
                                   ([10,195,35,10,10,0,9,9,160,160,0,20] if trial
                                    else [10,195,195,10,10,0,0,0,0,0,0,30]))
    for i in range(96,128):
        for j in (0, 1):
            data['samples'][i*27+j] += 30
        for j in range(3,14):
            data['samples'][i*27+j] += 2000
    return data


class EditedTerrain(unittest.TestCase):
    def test_timing_and_audit(self):
        for deep in (True, False):
            a, d = complete_run(False, deep), complete_run(True, deep)
            h.validate(a, 'pressure', ('deep-' if deep else '')+'reference', surfaces=True)
            trace, spans = h.validate(d, 'pressure', ('deep-' if deep else '')+'owned', surfaces=True)
            h.compare(a, d)
            values = h.measures(dict(trace=trace, spans=spans, data=d, rss=1000, private=2000))
            self.assertEqual(values['metrics']['changed.total'], (60, 4))
            self.assertEqual(values['metrics']['restart.total'], (15, 1))
            self.assertEqual(values['metrics']['floor.cycles'], (4800, 24))
            self.assertEqual(h.report([values], [0])['edited']['count'], 24)

    def test_missing_shadow_reused_cache_and_wrong_epoch(self):
        for key, i, value in [('surfaces', 3, 0), ('surfaces', 4, 1), ('navigation', 7, 45),
                              ('navigation', 11, 1), ('faults', 2, False), ('fresh', 13, 1),
                              ('fresh', 3*26+12, 0), ('fresh', 3*26+21, 0), ('support', 45, 0),
                              ('support', 46, 1), ('edit', 4, 'c'*64), ('edit', 5, 'a'*64)]:
            data = complete_run(True, True)
            data['handoff'][key][i] = value
            with self.assertRaises(ValueError, msg=(key, i)):
                h.validate(data, 'pressure', 'deep-owned', surfaces=True)

    def test_ambiguous_support_and_case_drift(self):
        a = complete_run(False, True)
        d = complete_run(True, True)
        d['handoff']['cases'][2][2] = [18, 1, 1, 1, 17, 17, 0]
        with self.assertRaises(ValueError):
            h.validate(d, 'pressure', 'deep-owned', surfaces=True)
        d = complete_run(True, True)
        d['handoff']['cases'][4][1] = 'f'*64
        with self.assertRaises(ValueError):
            h.compare(a, d)

    def test_idle_overlap(self):
        d = complete_run(True, False)
        d['handoff']['fresh'][-5] = d['samples'][96*27+3]+1
        with self.assertRaises(ValueError):
            h.validate(d, 'pressure', 'owned', surfaces=True)


class Handoff(unittest.TestCase):
    def test_strict_reference_and_one_live_reader(self):
        for deep in (True, False):
            a, d = scene(False, deep), scene(True, deep)
            h.validate(a, 'pressure', ('deep-' if deep else '')+'reference')
            h.validate(d, 'pressure', ('deep-' if deep else '')+'owned')
            h.compare(a, d)
            with self.assertRaises(ValueError):
                h.b.compare(a, d)
            with self.assertRaises(ValueError):
                h.b.validate_data(d, 'deep-owned' if deep else 'owned')
            with self.assertRaises(ValueError):
                h.validate(d, 'small', 'deep-owned' if deep else 'owned')

    def test_missing_doubled_or_late_turn(self):
        for field, value in [('admitted', 0), ('turns', 96), ('completed', 95), ('following', 24), ('last', 106),
                             ('driven', 105), ('open', True), ('fault', True)]:
            data = scene()
            data['handoff']['receipt'][field] = value
            with self.assertRaises(ValueError, msg=field):
                h.validate(data, 'pressure', 'owned')
        for column, value in [(0, 1), (1, 1), (2, 4000), (11, 2), (12, 0), (13, 1), (14, -1), (21, 50),
                              (22, 1), (23, 1), (24, 0)]:
            data = scene()
            data['handoff']['rows'][39*25+column] = value
            with self.assertRaises(ValueError, msg=str(column)):
                h.validate(data, 'pressure', 'owned')

    def test_real_edit_and_route_proof(self):
        for i, value in enumerate((2, 20, 0, False, '', 'bad')):
            data = scene(True, True)
            data['handoff']['edit'][i] = value
            with self.assertRaises(ValueError):
                h.validate(data, 'pressure', 'deep-owned')
        a = scene(False, True)
        for key, i, value in [('edit', 4, '3'*64), ('edit', 5, '4'*64), ('details', 0, 1), ('details', 11, 2)]:
            d = scene(True, True)
            d['handoff'][key][i] = value
            with self.assertRaises(ValueError):
                h.compare(a, d)

    def test_early_physics_and_stale_listeners(self):
        for key, value in [('driver', False), ('pool', [True, True, 1]), ('before', [4, 1, 0]), ('after', [4, 0, 0]),
                           ('hooks', [0, 1]), ('prepare', [10, 0, 1, 2, 3, 4]), ('details', [1])]:
            data = scene()
            data['handoff'][key] = value
            with self.assertRaises(ValueError, msg=key):
                h.validate(data, 'pressure', 'owned')

    def test_complete_time_and_overlapping_workers(self):
        m = h.measures(run(1, True))
        self.assertEqual(m['metrics']['live.total'], (96000, 96))
        self.assertEqual(m['metrics']['admitted.total'], (1200, 1))
        self.assertEqual(m['metrics']['reserve_scene_dispose.total'], (96500, 1))
        self.assertEqual(m['metrics']['live.pool_cycles'], (1920000, 96))
        self.assertEqual(m['metrics']['edit.total'], (4000, 4))
        self.assertEqual(m['metrics']['all.residents'], (6720, 96))
        self.assertEqual(m['metrics']['all.completion'], (9600, 96))
        self.assertEqual(m['prep'][10], 300)
        self.assertEqual(max(v for k, v in m['prep'].items() if k != 10), 200)
        self.assertEqual(sum(m['prep'].values()), 9800)

    def test_engine_miss_and_exact_threshold(self):
        d = run(1, True)
        final = list(d['trace'][95])
        for i in (11, 12, 13):
            final[i] += 29000
        d['trace'][95] = final
        self.assertEqual(h.report([h.measures(d)], [0])['late'], [])
        for i in (11, 12, 13):
            final[i] += 1000
        d['data']['handoff']['prepare'][0] = 7401
        result = h.report([h.measures(d)], [0])
        self.assertEqual([x['tick'] for x in result['late']], [96])
        self.assertEqual(result['completion']['peak'], 30100)
        self.assertEqual(result['signal']['over'], 1)
        self.assertEqual(result['late_prep_draws'], 1)
        self.assertEqual(result['draws_over'][0]['total'], 7501)

    def test_two_due_publications_on_one_draw(self):
        d = run(1, True)
        for i in (69, 70):
            row = list(d['trace'][i])
            for j in range(8, 14):
                row[j] += 3700
            d['trace'][i] = row
        report = h.report([h.measures(d)], [0])
        self.assertEqual(report['full']['over'], 0)
        self.assertEqual(report['draws_over'][0]['steps'], [('steps', 70, 3800), ('steps', 71, 3800)])
        self.assertEqual(report['prep_draw_peak'], 7600)

    def test_controls_frozen_and_distinct(self):
        controls = [dict(run(0), pin=h.ORIGINAL), dict(run(1), pin=h.ORIGINAL)]
        deep = [run(i+2, i >= 2, True) for i in range(4)]
        pairs = [run(i+6, side == 'owned') for i, side in enumerate(h.SERIES['pairs'])]
        fixed = {k:controls[0]['sources'][k] for k in h.FROZEN}
        pairs[0]['sources']['fixed'] = h.hashlib.sha256(h.json.dumps(fixed, sort_keys=True).encode()).hexdigest()
        comparison = h.reconcile(controls, deep, pairs)
        self.assertEqual(comparison['trial']['steps'], 480)
        self.assertEqual(comparison['reference']['steps'], 480)
        self.assertEqual(comparison['metrics']['all.completion']['savings'], [0]*5)
        for change in (dict(start=deep[-1]['end']-.1), dict(pin='other'), dict(id=deep[0]['id'])):
            with self.assertRaises(ValueError):
                h.reconcile(controls, deep, [dict(pairs[0], **change), *pairs[1:]])
        mixed = deepcopy(controls)
        mixed[0]['sources']['binaries'] = 'b'*64
        with self.assertRaises(ValueError):
            h.reconcile(mixed, deep, pairs)

    def test_wrong_game_command_or_clock(self):
        args = ['godot', '--path', 'project', '--log-file', 'out', '--headless', '--max-fps', '60',
                '--fixed-fps', '60', '--script', 'res://tests/world_publication.gd', '--', '--temporary',
                '--world-slot=check', '--derived-cache=cache', '--check-evidence-dir=report',
                '--lab-exclusive-runtime', '--lab-runtime-watch', '--world-boundary', '--crowd-steps',
                '--spacing-lab', '--spacing-clock-replay', '--separate-lanes', '--publication-check',
                '--publication-load', '--tf-owned-step', '--tf-world-turn', '--world-handoff',
                '--tf-world-residents', '--tf-scene-turn']
        hashes = dict.fromkeys(h.PINS, 'a'*64)
        hashes.update(engine=h.b.ENGINE, selected='b'*64)
        session = dict(command=args, fixed_inputs=hashes, utc='fixture', previous=['a'],
                       mode='handoff:pressure:owned', scope='world_publication', required_text=h.b.MARK)
        with patch.object(h, 'validate_process', return_value='pin'):
            self.assertEqual(h.session(session, 'fixture', ['a'], 'pressure', 'owned'), 'pin')
            for update in (dict(command=args[:-1]), dict(command=args+['--extra']), dict(mode='pressure:owned'),
                           dict(previous=[]), dict(fixed_inputs=dict(hashes, engine='c'*64))):
                with self.assertRaises(ValueError):
                    h.session(dict(session, **update), 'fixture', ['a'], 'pressure', 'owned')

        grouped = dict.fromkeys(h.SURFACE_PINS, 'a'*64)
        grouped.update(engine=h.b.ENGINE, selected='b'*64)
        for side in ('reference', 'owned'):
            suffix = ['--tf-scene-library']
            if side == 'owned':
                suffix = ['--tf-world-residents', '--tf-scene-turn', *suffix, '--tf-scene-support']
            m = dict(session, command=args[:-2]+suffix, fixed_inputs=grouped, mode='surface:pressure:'+side)
            with patch.object(h, 'validate_process', return_value='pin') as process:
                self.assertEqual(h.session(m, 'fixture', ['a'], 'pressure', side, surfaces=True), 'pin')
                for key in grouped:
                    partial = {k: v for k, v in grouped.items() if k != key}
                    with self.assertRaises(ValueError, msg=key):
                        h.session(dict(m, fixed_inputs=partial), 'fixture', ['a'], 'pressure', side, surfaces=True)
                for update in (dict(command=m['command'][:-1]), dict(mode='handoff:pressure:'+side),
                               dict(command=m['command']+['--tf-scene-support']),
                               dict(fixed_inputs=dict(grouped, selected='a'*64))):
                    with self.assertRaises(ValueError):
                        h.session(dict(m, **update), 'fixture', ['a'], 'pressure', side, surfaces=True)
                process.assert_called_once_with(m)


if __name__ == '__main__':
    unittest.main()
