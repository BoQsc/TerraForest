# SPDX-License-Identifier: 0BSD
import tempfile
from pathlib import Path
import unittest
from check_project_scripts import scripts

class DiscoveryTests(unittest.TestCase):
    def test_managed_scripts_follow_godot_directory_boundaries(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory).resolve()
            for name in ['main.gd','addons/pack/entry.gd','tests/runtime.gd',
                         '.build/copied.gd','dist/copied.gd','independent/main.gd']:
                path=root/name;path.parent.mkdir(parents=True,exist_ok=True);path.write_text('extends Node\n')
            (root/'project.godot').write_text('config_version=5\n')
            (root/'dist/.gdignore').write_text('')
            (root/'independent/project.godot').write_text('config_version=5\n')
            self.assertEqual([p.relative_to(root).as_posix() for p in scripts(root)],
                             ['addons/pack/entry.gd','main.gd','tests/runtime.gd'])

    def test_new_addon_is_discovered_without_updating_an_inventory(self):
        with tempfile.TemporaryDirectory() as directory:
            root=Path(directory).resolve()
            self.assertEqual(scripts(root),[])
            path=root/'addons/addon_new/entry.gd';path.parent.mkdir(parents=True);path.write_text('extends RefCounted\n')
            self.assertEqual(scripts(root),[path])
            (path.parent/'.gdignore').write_text('')
            self.assertEqual(scripts(root),[])

if __name__=='__main__':unittest.main()
