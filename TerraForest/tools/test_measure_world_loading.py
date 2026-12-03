# SPDX-License-Identifier: 0BSD
"""Loading measurement exclusion and refusal lifecycle; no engine or world."""
from contextlib import contextmanager
from pathlib import Path
import os
import tempfile
import unittest
from unittest.mock import patch

from measure_world_loading import execute_measurement,main,source_identity,measurement_lease


class MeasurementLaunchTests(unittest.TestCase):
    def test_requested_modes_require_real_dispatch_and_overlap(self):
        from measure_world_loading import loading_schedule_verified
        self.assertTrue(loading_schedule_verified({},'pipeline','serial'))
        self.assertFalse(loading_schedule_verified({},'gpu','serial'))
        loading={'profile':{'work':[{'region_stages':{'pipeline':{'gpu':{'calls':4,'failures':0}}}}]}}
        self.assertTrue(loading_schedule_verified(loading,'gpu','serial'))
        loading['profile']['work'][0]['region_stages']['pipeline']['gpu']['failures']=1
        self.assertFalse(loading_schedule_verified(loading,'gpu','serial'))
        loading={'resources':{'parallel_decode':True},'forest_preparation':{'timings':{'cpu_only':True,'published':True,'overlap_ms':500}}}
        self.assertTrue(loading_schedule_verified(loading,'pipeline','overlap'))
        loading['forest_preparation']['timings']['overlap_ms']=0
        self.assertFalse(loading_schedule_verified(loading,'pipeline','overlap'))
        loading['forest_preparation']['timings']['overlap_ms']=500
        loading['forest_preparation']['timings']['cpu_only']=False
        self.assertFalse(loading_schedule_verified(loading,'pipeline','overlap'))


    def test_warm_schedule_identity_rejects_mixed_cpu_gpu_or_startup_modes(self):
        from measure_world_loading import loading_schedule_arguments,loading_schedule_matches
        for landscape in ('batches','pipeline','gpu'):
            for startup in ('serial','overlap'):
                command=['engine','unrelated flag',*loading_schedule_arguments(landscape,startup)]
                self.assertTrue(loading_schedule_matches(command,landscape,startup))
                for other in ('batches','pipeline','gpu'):
                    if other!=landscape:self.assertFalse(loading_schedule_matches(command,other,startup))
                self.assertFalse(loading_schedule_matches(command,landscape,'serial' if startup=='overlap' else 'overlap'))
        self.assertFalse(loading_schedule_matches(['--benchmark-gpu-landscape'],'gpu','serial'))
        self.assertNotIn('--benchmark-gpu-landscape',loading_schedule_arguments('pipeline','serial'))


    def test_loaded_helpers_stay_bound_but_world_edits_change_identity(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);(root/'demo').mkdir();(root/'tools').mkdir()
            (root/'project.godot').write_text('[application]\n')
            world=root/'demo/world.gd';world.write_text('extends Node\n')
            helper=root/'tools/run_godot_check.py';helper.write_text('original helper\n')
            with patch('measure_world_loading.ROOT',root),patch('measure_world_loading.LOADED_HARNESS',{'run_godot_check.py':'bound-at-import'}):
                original=source_identity()
                helper.write_text('later on-disk edit; loaded module stays unchanged\n')
                self.assertEqual(source_identity(),original)
                world.write_text('extends Node3D\n')
                self.assertNotEqual(source_identity(),original)

    def test_complete_comparison_holds_one_profile_reservation(self):
        events=[]
        @contextmanager
        def reserve(root,**options):
            self.assertTrue(options['exclusive'])
            events.append('reserved')
            try:yield
            finally:events.append('released')
        def compare():events.append('cold and warm');return 7
        @contextmanager
        def writer():
            events.append('writer held')
            try:yield
            finally:events.append('writer released')
        with patch('runtime_slot.RuntimeSlot',reserve),patch('measure_world_loading.measurement_lease',writer),patch('measure_world_loading._measure_main',compare):
            self.assertEqual(main(),7)
        self.assertEqual(events,['reserved','writer held','cold and warm','writer released','released'])

    def test_comparison_exception_releases_early_reservation(self):
        released=[]
        @contextmanager
        def reserve(*args,**kwargs):
            try:yield
            finally:released.append(True)
        @contextmanager
        def writer():yield
        with patch('runtime_slot.RuntimeSlot',reserve),patch('measure_world_loading.measurement_lease',writer),patch('measure_world_loading._measure_main',side_effect=RuntimeError('refused')):
            with self.assertRaisesRegex(RuntimeError,'refused'):main()
        self.assertEqual(released,[True])

    @unittest.skipUnless(os.name=='nt','Windows native file leases')
    def test_nested_archive_reservation_keeps_outer_ownership(self):
        from maintain_performance_artifacts import owned_lease
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);folder=root/'reports/retained_artifacts';folder.mkdir(parents=True)
            with patch('measure_world_loading.ROOT',root):
                with measurement_lease():
                    with measurement_lease():pass
                    with self.assertRaises(OSError):
                        with owned_lease(folder/'writer',root):pass
                with owned_lease(folder/'writer',root):pass

    @unittest.skipUnless(os.name=='nt','Windows native file leases')
    def test_archive_exception_releases_ownership(self):
        from maintain_performance_artifacts import owned_lease
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary);folder=root/'reports/retained_artifacts';folder.mkdir(parents=True)
            with patch('measure_world_loading.ROOT',root):
                with self.assertRaisesRegex(ValueError,'refused'):
                    with measurement_lease():raise ValueError('refused')
                with owned_lease(folder/'writer',root):pass

    def run_fixture(self, refuse=False, reservation_error=False):
        events=[]
        @contextmanager
        def writer():
            self.assertIn('profile enter',events)
            events.append('writer enter')
            try:yield
            finally:events.append('writer exit')
        def inputs():
            events.append('inputs')
            if refuse:raise OSError('source changed')
            return {'source':'verified'}
        def execute(*args,**kwargs):
            self.assertNotIn('writer enter',events)
            if reservation_error:raise OSError('profile busy')
            events.append('profile enter')
            try:
                kwargs['pre_launch']()
                events.append('engine')
                return {'passed':True}
            finally:events.append('profile exit')
        with patch('measure_world_loading.measurement_lease',writer), \
             patch('measure_world_loading.wait_idle'), \
             patch('measure_world_loading.execute',side_effect=execute):
            result=execute_measurement(['engine'],Path('unused'),inputs)
        return result,events

    def test_writer_is_acquired_after_profile_and_held_through_exit(self):
        result,events=self.run_fixture()
        self.assertTrue(result['passed'])
        self.assertEqual(events,['profile enter','writer enter','inputs','engine','profile exit','writer exit'])

    def test_input_refusal_releases_writer_without_launching_engine(self):
        result,events=self.run_fixture(refuse=True)
        self.assertFalse(result['passed'])
        self.assertEqual(result['launch_error'],'source changed')
        self.assertNotIn('engine',events)
        self.assertEqual(events[-2:],['profile exit','writer exit'])

    def test_profile_refusal_never_acquires_writer(self):
        result,events=self.run_fixture(reservation_error=True)
        self.assertFalse(result['passed'])
        self.assertEqual(result['launch_error'],'profile busy')
        self.assertEqual(events,[])


if __name__=='__main__':unittest.main()
