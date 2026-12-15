# SPDX-License-Identifier: 0BSD
"""Use small Python stand-ins to test the Windows process boundary without a game."""
import os
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import unittest
from unittest.mock import patch

import godot_process as runner
from check_generation_interruption import ProcessHandle
from test_isolated_render_process import PROTECTED, probe_position


@unittest.skipUnless(os.name == "nt", "Windows process isolation")
class ProcessTests(unittest.TestCase):
    def test_headless_supplies_the_bridge_to_temporary_projects(self):
        with patch.object(subprocess, "run") as native:
            runner.run(["engine", "--headless"], env={"APPDATA": "private"})
        env = native.call_args.kwargs["env"]
        self.assertEqual(env["APPDATA"], "private")
        self.assertEqual(env["TF_CHECK_PYTHON"], sys.executable)
        self.assertTrue(Path(env["TF_CHECK_RUNNER"]).samefile(runner.__file__))

    def test_rendered_logs_and_environment(self):
        script = ("import os,sys; print(os.environ['TF_PROFILE'].encode().hex()); "
                  "sys.stderr.write('e'*131072); sys.stdout.write('o'*131072)")
        result = runner.run([sys.executable, "-B", "-c", script], timeout=10,
                            env=dict(os.environ, TF_PROFILE="Дані"), capture_output=True,
                            text=True, check=True)
        self.assertEqual(result.stdout, "Дані".encode().hex() + "\n" + "o"*131072)
        self.assertEqual(result.stderr, "e"*131072)

    def test_timeout_keeps_diagnostics(self):
        with self.assertRaises(subprocess.TimeoutExpired) as error:
            runner.run([sys.executable, "-B", "-c",
                        "import time; print('started',flush=True); time.sleep(20)"],
                       capture_output=True, timeout=2)
        self.assertIn(b"started", error.exception.stdout)

    def test_nested_renderer_cannot_clip_or_recenter(self):
        probe = Path(__file__).with_name("test_isolated_render_process.py")
        result = runner.run([sys.executable, "-B", runner.__file__, "--child",
                             sys.executable, "-B", str(probe), "--probe"],
                            env=dict(os.environ, **probe_position()), timeout=12, capture_output=True)
        self.assertEqual(result.returncode, 0, (result.stdout, result.stderr))
        self.assertIn(PROTECTED.encode(), result.stdout)

    def test_cancelling_supervisor_stops_verified_child(self):
        python = Path(sys.executable)
        with tempfile.TemporaryFile() as log:
            process = runner.start([sys.executable, "-B", runner.__file__, "--child",
                                    sys.executable, "-B", "-c", "import time; time.sleep(20)"],
                                   stdout=log)
            parent = child = None
            try:
                parent = ProcessHandle(process.pid, os.getpid(), python)
                deadline = time.monotonic() + 6
                while child is None and parent.alive() and time.monotonic() < deadline:
                    time.sleep(.04)
                    child = parent.renderer(python)
                self.assertIsNotNone(child)
                self.assertTrue(child.alive())
                process.kill()
                process.wait(3)
                self.assertEqual(child.api.WaitForSingleObject(child.handle, 3000), 0)
            finally:
                if process.poll() is None:
                    process.kill()
                    process.wait(3)
                process.close()
                for handle in (child, parent):
                    if handle:
                        handle.close()


if __name__ == "__main__":
    unittest.main()
