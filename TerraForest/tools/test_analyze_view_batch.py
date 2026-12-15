# SPDX-License-Identifier: 0BSD
import copy
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

from analyze_view_batch import cadence, compare, movement, validate_counts
from retained_artifacts import Store, archive, digest, read_check_console, retire


class Views(unittest.TestCase):
    def fixture(self, mode, stride=2):
        poses = 420//stride
        counts = dict(samples=5040,flushes=poses,queued=0,invalid=0,peak=12,unchanged=0,
                      replaced=5040-12*poses,writes=12*poses,cancelled=0)
        batch = dict(mode=mode,stride=stride,presented=poses,stats=counts if mode=='native' else {},
                     script_writes=12*poses if mode=='script' else 0)
        view = dict(hash='a'*64,publish=mode!='reference',updates=[1,3]*210,nodes=48)
        load = dict(motor_us=[8,9]*210,loop_us=[12]*420,bare=False,bodies=12,steps=9,contacts=6,
                    result='0'*64,commands='1'*64)
        return ['VIEW_BATCH '+json.dumps(batch),'MOTOR_VIEW '+json.dumps(view),
                'MOTOR_LOAD '+json.dumps(load),'MOTOR_STATE '+'2'*64,
                'MOTOR_MARKS '+','.join(['f'*16]*420)]

    def read(self,mode):
        return dict(ids=('engine','script',{}),animated=False,mode=mode,
                    **movement(self.fixture(mode),mode,1,2))

    def test_end_to_end_and_boundary_times(self):
        pair = [self.read(m) for m in ['reference','native','script']]
        result = compare(pair)
        timing = result['per_tick_us']['native']
        self.assertEqual((10.5,12,21),(timing['combined'],timing['tick_p95'],timing['boundary_p95']))
        self.assertEqual(2520,result['counts']['replaced'])

    def test_mixed_workload_or_wrong_result(self):
        ref = self.read('reference')
        trial = self.read('native')
        for field in ('motion','state','world','commands','nodes','contacts','steps','stride'):
            changed = copy.deepcopy(trial)
            changed['proof'][field] = 'different'
            with self.assertRaises(ValueError):
                compare([ref,changed])
        for changes in (dict(ids=()),dict(marks=[]),dict(animated=True)):
            with self.assertRaises(ValueError):
                compare([ref,dict(trial,**changes)])
        with self.assertRaises(ValueError):
            compare([ref,trial,trial])
        script = self.read('script')
        with self.assertRaises(ValueError):
            compare([ref,trial,dict(script,script_writes=5)])

    def test_counts_cover_every_step_and_reverted_pose(self):
        counts = self.read('native')['counts']
        validate_counts('native',12,2,dict(counts,cancelled=1,replaced=2519,writes=2519))
        for key in counts:
            bad = dict(counts)
            bad[key] += 1
            with self.subTest(key=key),self.assertRaises(ValueError):
                validate_counts('native',12,2,bad)

    def test_short_timing_or_markers(self):
        lines = self.fixture('native')
        for missing in range(len(lines)):
            with self.assertRaises(ValueError):
                movement(lines[:missing]+lines[missing+1:],'native',1,2)
        data = json.loads(lines[1].split(' ',1)[1])
        data['updates'].pop()
        lines[1] = 'MOTOR_VIEW '+json.dumps(data)
        with self.assertRaises(ValueError):
            movement(lines,'native',1,2)

    def test_no_tick_is_not_a_saving(self):
        values = [dict(steps=n,elapsed=dt) for n,dt in [(0,16394),(1,16393),(1,16394),(2,25000),(4,16000)]]
        report = cadence(values)
        self.assertEqual((8,4,50,3,2),tuple(report[k] for k in
                         ('ticks','extra','percent_of_ticks','late','late_with_at_most_one_tick')))
        for steps in (-1,0,1.5):
            with self.assertRaises(ValueError):
                cadence([dict(steps=steps,elapsed=10000)])


class CheckConsole(unittest.TestCase):
    def test_ready_and_archived_console_require_ownership(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            store = Store(root/'chunks')
            folder = root/'check'
            folder.mkdir()
            receipt = folder/'run.json'
            receipt.write_text('{}')
            (folder/'console.log').write_bytes(b'check')
            self.assertEqual(b'check',read_check_console(folder))
            manifest = archive(folder,['console.log'],folder/'homestead.archive.json',store,
                               dict(run_sha256=digest(receipt)))
            retire(manifest,store,folder)
            with patch('retained_artifacts.Store',return_value=store):
                self.assertEqual(b'check',read_check_console(folder))
                receipt.write_text('{"modified":true}')
                with self.assertRaises(ValueError):
                    read_check_console(folder)
