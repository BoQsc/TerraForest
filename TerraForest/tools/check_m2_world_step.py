# SPDX-License-Identifier: 0BSD
"""Run native lifecycle assertions on archived inputs. No Godot, output binary or trial."""
import argparse
import json
import os
import subprocess

import analyze_m2_due_turn as evidence
import build_native as native
from development_storage import admit
import retained_artifacts as saved

require = evidence.require
ROOT = native.ROOT
ARCHIVE = 'resident-world-restore-20261216.archive.json'
PIN = 'fa4e6571c789c0649328c62d7be60f24863a5d84c4732819928f6cc824f261c4'


def archived_contract():
    """Read the three recorded sources without installing the optional runtime."""
    base = ROOT / 'reports/retained_artifacts'
    manifest = base / ARCHIVE
    require(saved.digest(manifest) == PIN, 'Different resident restore archive')
    files = {row['path']: row for row in saved.load_manifest(manifest)['files']}
    store = saved.Store(base / 'chunks')

    def read(name):
        row = files[name]
        data = b''.join(store.get(key) for key in row['chunks'])
        require(len(data) == row['bytes'] and evidence.owner.digest(data) == row['sha256'],
                'Changed lifecycle input: ' + name)
        return data.decode('ascii')

    # Inline the two project includes so the compiler cannot pick up a
    # different local contract. A single translation unit needs no once guard.
    owner = read('addons/characters/runtime/resident_step.hpp').replace('#pragma once', '')
    adapter = read('tests/native/m2_world_step.hpp').replace(
        '#include "../../addons/characters/runtime/resident_step.hpp"', owner)
    spec = read('tests/native/m2_world_step_spec.cpp').replace('#include "m2_world_step.hpp"', adapter)
    require('#include' not in spec and owner in spec, 'Incomplete recorded contract')
    return spec


def native_checks(local=False):
    # m.capture validates both the retained receipt and console bytes.
    info, _ = evidence.archive()
    yield '#include "m2_world_step_spec.cpp"' if local else archived_contract()
    reference = None
    ids = {}

    def identity(state):
        frozen = tuple((name, record[:3], tuple(record[3])) for name, record in state.items())
        return ids.setdefault(frozen, len(ids) + 1)

    for index, entry in enumerate(info['captures']):
        folder, receipt, log = evidence.m.capture(entry)
        run = evidence.read(folder, receipt, log)
        lines = log.decode('utf-8-sig').splitlines()
        packet = json.loads(evidence.fixed.one(lines, 'DUE_PACKET'))
        body = evidence.decode_bodies(lines, packet, run['samples'])
        if reference is None:
            reference = body
        for space, (control, observations) in enumerate(zip(reference, body, strict=True)):
            require(len(observations) == 48, 'Wrong body stream length')
            rows = ['{%d,%d}' % (identity(a), identity(b))
                    for a, b in zip(control, observations, strict=True)]
            name = f'body_{index}_{space}'
            yield 'constexpr Observation ' + name + '[] = {' + ','.join(rows) + '};'
            expected = 21 if index == 1 and space in (0, 2) else -1
            yield f'static_assert(first_mismatch({name}) == {expected});'
        if index != 2:
            continue
        for kind, count in [('fixed', 576), ('ordinary', 300)]:
            slots = []
            for slot, step in zip(run['progress'][kind], run['rows'][kind], strict=True):
                require(slot[1] == step['index'] == len(slots) and slot[2] == step['active'],
                        'Misaligned record')
                due = step['corpse'] if step['action'] == 'publish' else 0
                slots.append('{%d,%d,%d}' % (slot[3], due, slot[2]))
            require(len(slots) == count, 'Wrong service stream length')
            yield 'constexpr RestoreSlot ' + kind + '[] = {' + ','.join(slots) + '};'
            yield f'static_assert(restore({kind}));'
    require(len(info['captures']) == 3 and len(reference) == 3, 'Incomplete workload')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--local', action='store_true',
                        help='Check the local prototype sources instead of the pinned contract')
    args = parser.parse_args()
    source = '\n'.join(native_checks(args.local)) + '\n'
    with native.build_lease():
        admit(report_bytes=0, world_bytes=0, scratch_bytes=16 * 1024**2)
        meta = native.bootstrap()
        env = dict(os.environ, ZIG_GLOBAL_CACHE_DIR=str(native.CACHE/'zig-global-cache'),
                   ZIG_LOCAL_CACHE_DIR=str(ROOT/'.build/zig-local-cache'))
        # Invoke the front end directly. The Zig driver otherwise tries to
        # link the full C++ runtime even for a syntax-only check from stdin.
        subprocess.run([meta['zig'], '-cc1', '-std=c++17', '-Wall', '-Wextra', '-Werror',
                        '-fsyntax-only', '-I.', '-x', 'c++', '-'],
                       cwd=ROOT/'tests/native', env=env, input=source.encode('ascii'),
                       check=True, timeout=30)
    origin = 'local' if args.local else 'archived'
    print(f'Native world-step contract verified ({origin}). Two saved schedules, 876 slots and 12 '
          'publications. Nine body streams checked. Both known control mismatches '
          'detected on wake at 21. Engine completion remains unverified.')


if __name__ == '__main__':
    main()
