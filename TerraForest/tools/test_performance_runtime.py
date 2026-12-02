# SPDX-License-Identifier: 0BSD
"""Package identity includes source assets; allowances cannot accumulate."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch

import prepare_performance_runtime as runtime


class PerformanceRuntimeTests(unittest.TestCase):
    def test_existing_investigation_allowance_is_not_added_twice(self):
        for reports in (4*2**30,4*2**30+64*2**20):
            with patch.dict(runtime.development_storage.LIMITS, reports=reports):
                self.assertEqual(runtime.package_limits()['reports'],4*2**30+64*2**20)

    def test_source_asset_change_invalidates_package_reuse(self):
        with tempfile.TemporaryDirectory() as temporary:
            root=Path(temporary)
            for name in ('assets','tools','docs'):(root/name).mkdir()
            (root/'assets/paint.png').write_bytes(b'original asset')
            (root/'docs/evidence.json').write_text('{}')
            (root/'export_presets.cfg').write_text('preset')
            for name in ('water_release_export.gd','performance_release_entry.gd'):(root/'tools'/name).write_text('script')
            files=b'assets/paint.png\0docs/evidence.json\0export_presets.cfg\0'
            with patch.object(runtime,'ROOT',root),patch.object(runtime,'identity',return_value={}),patch.object(runtime.subprocess,'check_output',return_value=files):
                before=runtime.package_inputs()
                self.assertNotIn('docs/evidence.json',before)
                (root/'assets/paint.png').write_bytes(b'changed asset')
                self.assertNotEqual(before,runtime.package_inputs())


if __name__=='__main__':unittest.main()
