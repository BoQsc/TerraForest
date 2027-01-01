# SPDX-License-Identifier: 0BSD
"""Rebuild only the registered counter artwork. The runner owns Godot's logs."""
import base64
import json
from pathlib import Path
import subprocess
import sys

HERE = Path(__file__).resolve().parent
ROOT = HERE.parents[1]
sys.path.insert(0, str(ROOT / 'tools'))
import storage_operations
import run_godot_check


def main():
    owner = 'Trading post artwork. Retain the three published atlases. Release the PNG intermediates on exit.'
    with storage_operations.reserve(ROOT, owner=owner, scratch_bytes=32 << 20) as op:
        data = json.loads(subprocess.check_output(['node', HERE/'print.cjs'], cwd=ROOT, timeout=60))
        inputs = []
        for name in ['items', 'print', 'contours']:
            prefix, payload = data[name].split(',', 1)
            if prefix != 'data:image/png;base64':
                raise ValueError('Expected PNG')
            inputs.append(op.stage(base64.b64decode(payload, validate=True), '.png').as_posix())
        status = run_godot_check.main(['bake_trader_counter', '--isolated-render', '--timeout', '50',
                                       '--require', 'COUNTER ART verified', '--', '--counter-inputs', *inputs])
    if op.summary['pending']:
        raise RuntimeError(op.summary)
    if status:
        raise SystemExit(status)


if __name__ == '__main__':
    main()
