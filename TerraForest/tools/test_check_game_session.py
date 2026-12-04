# SPDX-License-Identifier: 0BSD
"""M06 launcher admission guards; no engine, saved fixture or capture output."""
import unittest
from unittest.mock import patch
import check_game_session as check
from check_workshop_variant import run_test


class SessionGuards(unittest.TestCase):
    def test_unmapped_and_duplicate_controls_refuse(self):
        for names in (['not_a_mapped_control'], ['game_session_identity']*2, []):
            with self.subTest(names=names), self.assertRaises(ValueError):
                check.selectors(names, False)

    def test_scene_controls_cannot_fall_back_to_headless_or_writable_worlds(self):
        for name in ('game_session_controls','game_session_ownership',
                     'game_session_client_scene_process','water_barrel_world'):
            with self.subTest(name=name), self.assertRaises(ValueError):
                check.selectors([name], False)
            self.assertEqual(check.selectors([name], True), (name,))

    def test_invalid_stage_refuses_before_lock_or_save_reads(self):
        with patch.object(check,'RuntimeSlot') as slot, patch.object(check,'protected') as saved:
            with self.assertRaises(ValueError):check.execute('../escape',['game_session_identity'])
            slot.assert_not_called();saved.assert_not_called()

    def test_water_forecast_cannot_widen_other_selectors(self):
        for name,render in (('game_session_identity',False),('water_barrel_world',False)):
            with self.subTest(name=name),self.assertRaises(ValueError):
                run_test(name,None,None,render,saved_water_fixture=True,max_output_bytes=48*1024**2)
        with self.assertRaisesRegex(ValueError,'output bound'):
            run_test('game_session_identity',None,None,max_output_bytes=32*1024**2+1)
        with self.assertRaisesRegex(ValueError,'output bound'):
            run_test('water_player_world',None,None,True,max_output_bytes=48*1024**2+1)


if __name__=='__main__':unittest.main()
