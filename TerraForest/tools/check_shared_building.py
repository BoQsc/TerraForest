# SPDX-License-Identifier: 0BSD
"""M05 source-bound controls; bounded outputs, preservation and explicit failures.

This S00 runner executes unchanged controls, including owned native component
create/reopen processes. It does not claim shared-building ensemble coverage.
"""
import argparse
from contextlib import contextmanager
import hashlib
import json
from pathlib import Path
import re
import time
import zlib

import check_workshop_variant as world_guard

from check_workshop_variant import (ROOT, REPO, WORLD_TESTS, git, sha, user_files,
                                    put_compressed, protection_bytes, run_test)
from check_building_addon import protected, process_cpu_probe
from check_network_document import wait_project_runtime
from development_storage import admit
from runtime_slot import RuntimeSlot
from retained_artifacts import Store, archive, retire, load_manifest, confined
from maintain_performance_artifacts import owned_lease

BASE = ROOT/'reports/shared_building'
MAP = ROOT/'docs/SHARED_BUILDING_FILE_MAP.json'
REPORT_BYTES = 512*1024
SCRATCH_BYTES = 16*1024**2
# These selectors require their existing multi-process/specialized launchers.
SPECIALIZED = {'network_document', 'network_replication',
               'network_client_ui', 'network_impairment', 'network_cost',
               'network_lifecycle', 'building_addon_world',
               'workshop_variant_world', 'building_addon_lifecycle'}
OWNER_PATCH_ARGUMENTS = {'model_patch':'--model-patch-dir=',
                         'location_owner_patches':'--owner-patch-dir='}


@contextmanager
def fixture_selection(receipt):
    """Select the one pinned, user-authorized creation, never a new world copy."""
    if receipt is None:
        yield ({}, {})
        return
    path = confined(Path(receipt).resolve(), ROOT/'reports/inhabited_island_world')
    if path.name != 'm05_fixture.json' or not (path.parent/'.retain').is_file():
        raise ValueError('Expected the pinned M05 island creation receipt')
    record = json.loads(path.read_text())
    slot = record.get('world', {}).get('slot', '')
    if (record.get('purpose') != 'M05 authorized single ordinary island creation fixture'
            or not record.get('fixture_created') or not record.get('world_root_exists')
            or not re.fullmatch(r'Island_1703_[0-9a-f]{8}', slot)):
        raise ValueError('Island creation is not qualified for fixture reuse')
    identity = confined(path.parent/'fixture_identity.json.z', path.parent)
    if identity.stat().st_size > 1024**2:raise ValueError('Oversized fixture identity')
    decoder = zlib.decompressobj()
    data = decoder.decompress(identity.read_bytes(), 8*1024**2+1)
    if (len(data)>8*1024**2 or not decoder.eof or decoder.unused_data
            or hashlib.sha256(data).hexdigest()!=record.get('fixture_identity_sha256')):
        raise ValueError('Fixture identity checksum or bound differs')
    expected = json.loads(data)
    if (not isinstance(expected,dict) or len(expected)!=record.get('fixture_members')
            or not expected or any(not name.startswith('worlds/'+slot+'.') for name in expected)):
        raise ValueError('Fixture contains foreign or missing members')
    prior = world_guard.PROTECTED_SLOT
    world_guard.PROTECTED_SLOT = slot
    try:
        yield (dict(receipt=path.relative_to(ROOT).as_posix(),sha256=sha(path),slot=slot,
                    members=len(expected),identity=record['fixture_identity_sha256']), expected)
    finally:
        world_guard.PROTECTED_SLOT = prior


def selected(names, rendered=False):
    plan = json.loads(MAP.read_text())
    allowed = {name for suite in plan['regression_suites'].values()
               for name in suite.get('tests', [])}
    if not names or len(set(names)) != len(names):
        raise ValueError('Select distinct, planned single-process controls')
    for name in names:
        if (not re.fullmatch(r'[a-z][a-z0-9_]{0,63}', name) or name not in allowed
                or name in SPECIALIZED or not (ROOT/'tests'/f'{name}.gd').is_file()):
            raise ValueError('Unavailable or specialized selector: '+name)
        if name in WORLD_TESTS and not rendered:
            raise ValueError('World/input selectors require isolated rendering')
        if 'res://demo/world.tscn' in (ROOT/'tests'/f'{name}.gd').read_text() and name not in WORLD_TESTS:
            raise ValueError('Full-world selector requires an audited read-only fixture adapter: '+name)
    return tuple(names)


def inputs(names):
    plan = json.loads(MAP.read_text())
    # Track execution documents separately: recording a result must not make
    # unchanged gameplay inputs stale or create a self-referential test gate.
    paths = {ROOT/row['path'] for row in plan['rows']
             if Path(row['path']).parts[0]!='docs'}
    paths |= {ROOT/'tests'/f'{name}.gd' for name in names}
    paths |= {ROOT/'tools'/name for name in ('check_shared_building.py',
              'check_workshop_variant.py', 'check_building_addon.py',
              'development_storage.py', 'retained_artifacts.py', 'runtime_slot.py')}
    return {p.relative_to(ROOT).as_posix():sha(p) if p.is_file() else None
            for p in sorted(paths)}


def output_bytes(folder):
    total = 0
    for path in folder.rglob('*'):
        try:
            if path.is_symlink() or path.lstat().st_file_attributes & 0x400:
                raise ValueError('Linked output refused: '+str(path))
            if path.is_file():total += path.stat().st_size
        except FileNotFoundError:continue # Live bounded-cache eviction.
    return total


def scratch_identity(folder):
    # Include every native/component output, not just console logs. A changed
    # member prevents retirement rather than silently discarding new evidence.
    output_bytes(folder)
    return {p.relative_to(folder).as_posix():{'bytes':p.stat().st_size,'sha256':sha(p)}
            for p in sorted(folder.rglob('*')) if p.is_file()}


def run_owner_patch(name, output, temporary, ceiling):
    # The original launchers used these same create/reopen flags but copied a
    # complete test project/DLLs. Reuse this checkout and only bounded component
    # bytes; original assertions and native consumer calls remain unchanged.
    if name not in OWNER_PATCH_ARGUMENTS or not temporary.resolve().is_relative_to(
            (ROOT/'.build/shared_building').resolve()):
        raise ValueError('Owner patch requires this runner\'s owned component directory')
    data = temporary/'components'
    data.mkdir()
    arguments = (OWNER_PATCH_ARGUMENTS[name]+data.as_posix(),)
    phases = []
    for phase in ('create','reopen'):
        folder = output/phase
        folder.mkdir()
        row = run_test(name,folder,temporary,False,
                       arguments=arguments+(('--reopen',) if phase=='reopen' else ()),
                       max_output_bytes=ceiling)
        phases.append(row)
        if not row['passed']:break
    return dict(test=name,passed=len(phases)==2 and all(row['passed'] for row in phases),
                assertions_passed=sum(row['assertions_passed'] for row in phases),phases=phases,
                scope='Original create and actual fresh-process reopen of bounded owned components; no project/DLL/source copy or world creation.')


def run_export(output, temporary, rendered, ceiling):
    if not temporary.resolve().is_relative_to((ROOT/'.build/shared_building').resolve()):
        raise ValueError('Export probe requires this runner\'s owned directory')
    probe = temporary/'outputs/cpu'
    with process_cpu_probe(probe) as samples:
        row = run_test('building_addon_export',output,temporary,rendered,
                       arguments=('--process-cpu-probe='+probe.as_posix(),),max_output_bytes=ceiling)
    row['process_cpu_boundaries']=samples
    return row


def scratch_path(record):
    relative = Path(record['scratch_root'])
    path = (ROOT/relative).resolve()
    if relative.is_absolute() or '..' in relative.parts or not path.is_relative_to(
            (ROOT/'.build/shared_building').resolve()):
        raise ValueError('Scratch retirement must stay in this runner family')
    return path


def retain_scratch(record, folder, store):
    scratch = scratch_path(record)
    if any((scratch/pin).exists() for pin in ('.retain','RETAIN_READY')):
        raise ValueError('Pinned scratch remains ready')
    manifest = folder/'scratch.archive.json'
    if manifest.exists():
        # Resume only a verified exact publication; a manifest's presence is
        # never permission to discard modified or newly introduced members.
        retained = load_manifest(manifest)
        expected = {row['path']:{'bytes':row['bytes'],'sha256':row['sha256']}
                    for row in retained['files']}
        if any(expected.get(name)!=value for name,value in scratch_identity(scratch).items()):
            raise ValueError('Changed scratch retained; no retirement')
        retire(retained,store,scratch)  # Verifies every chunk before resumable retirement.
        return
    actual = json.dumps(scratch_identity(scratch),separators=(',',':')).encode()
    if hashlib.sha256(actual).hexdigest() != record['scratch_identity']:
        raise ValueError('Changed scratch retained; no retirement')
    retained = archive(scratch,[p.name for p in scratch.iterdir()],manifest,store,
                       {'kind':'completed-shared-building-scratch','identity':record['scratch_identity']})
    retire(retained,store,scratch)


def retain_previous(names):
    ready = []
    for path in BASE.glob('*/*/run.json'):
        row = json.loads(path.read_text())
        if (row.get('status') == 'Completed' and row.get('tests') == list(names)
                and not (path.parent/'evidence.archive.json').exists()
                and not any((path.parent/pin).exists() for pin in ('.retain','RETAIN_READY'))):
            ready.append(path)
    for path in sorted(ready,key=lambda p:p.stat().st_mtime_ns)[:-1]:
        admit(ROOT, report_bytes=16*1024, world_bytes=0)
        with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
            store = Store(ROOT/'reports/retained_artifacts/chunks')
            retain_scratch(json.loads(path.read_text()),path.parent,store)
            record = archive(path.parent, [p.name for p in path.parent.iterdir()],
                             path.parent/'evidence.archive.json', store,
                             {'kind':'completed-shared-building-control','run_sha256':sha(path)})
            retire(record, store, path.parent, keep=('run.json',))


def execute(stage, names, prior, rendered=False, fixture=None, without_shared=False):
    if not re.fullmatch(r's0[0-7]_[a-z0-9_]{1,39}', stage):
        raise ValueError('Expected an S00–S07 stage label')
    names = selected(names, rendered)
    if any(name in WORLD_TESTS for name in names) and fixture is None:
        raise ValueError('Rendered world checks require the pinned M05 fixture receipt')
    prior = Path(prior).resolve()
    if not prior.is_relative_to((ROOT/'reports').resolve()) or not prior.is_file():
        raise ValueError('Reuse only an existing repository-owned protection receipt')
    report_bytes = 1024**2 if rendered else REPORT_BYTES
    scratch_bytes = 32*1024**2 if rendered else SCRATCH_BYTES
    with RuntimeSlot(ROOT, exclusive=True, timeout=900), fixture_selection(fixture) as selected_fixture:
        foreign = wait_project_runtime()
        retain_previous(names)
        allocation = admit(ROOT, report_bytes=report_bytes, scratch_bytes=scratch_bytes, world_bytes=0)
        before = protected(full=True)
        fixture_info, expected_fixture = selected_fixture
        if expected_fixture:
            actual_fixture = {name:value for name,value in before.items()
                              if name.startswith('worlds/'+fixture_info['slot']+'.')}
            if actual_fixture != expected_fixture:
                raise ValueError('Pinned island changed; preserve it and reconcile before reuse')
        if protection_bytes(prior) != json.dumps(before,separators=(',',':')).encode():
            raise ValueError('Current data differs; preserve it and capture a fresh admitted baseline')
        stamp = time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())
        folder = BASE/stage/stamp
        scratch = ROOT/'.build/shared_building'/stage/stamp
        folder.mkdir(parents=True, exist_ok=False);scratch.mkdir(parents=True, exist_ok=False)
        source, work = inputs(names), user_files()
        receipt = dict(stage=stage,status='Running',tests=list(names),head=git('rev-parse','HEAD').decode().strip(),
                       admission=allocation,other_project_processes=foreign,checks=[],
                       execution_map_sha256=sha(MAP),
                       fixture=fixture_info,
                       protection=dict(path=prior.relative_to(ROOT).as_posix(),sha256=sha(prior),entries=len(before)),
                       source_manifest=put_compressed(folder/'sources.json.z',json.dumps(source,separators=(',',':')).encode()),
                       work_manifest=put_compressed(folder/'work.json.z',json.dumps(work,separators=(',',':')).encode()),
                       scope='Selected original controls; owner-patch selectors include fresh-process component reopening. Not M05 shared-session qualification.',
                       lifecycle='Two ordinary ready runs per exact selector family; verified cold retention preserves failed and passing evidence. No world/source copy or export.')
        def publish():
            (folder/'run.json').write_text(json.dumps(receipt,separators=(',',':'))+'\n')
        publish()
        try:
            for name in names:
                if protected()!=before or inputs(names)!=source:
                    raise ValueError('Preservation/source changed; retain evidence without restoring data')
                output, temporary = folder/name, scratch/name
                output.mkdir();temporary.mkdir()
                remaining = scratch_bytes-output_bytes(scratch)
                if remaining <= 65536:raise ValueError('Insufficient admitted scratch for another control')
                if name in OWNER_PATCH_ARGUMENTS:
                    row = run_owner_patch(name,output,temporary,remaining)
                elif name in ('shared_building_ensemble','shared_building_cost'):
                    from shared_building_lab import run_ensemble
                    row = run_ensemble(output,temporary,rendered,cost=name=='shared_building_cost')
                elif name=='network_restart':
                    from shared_building_lab import run_legacy_restart
                    row = run_legacy_restart(output,temporary)
                elif name=='water_player_world':
                    from shared_building_lab import run_saved_shoreline
                    row = run_saved_shoreline(output,temporary,fixture_info['slot'],remaining,without_shared)
                elif name=='inventory_drop_persistence':
                    from shared_building_lab import run_drop_persistence
                    row = run_drop_persistence(output,temporary,remaining)
                elif name=='building_addon_export':
                    row = run_export(output,temporary,rendered,remaining)
                else:
                    row = run_test(name,output,temporary,rendered,max_output_bytes=remaining)
                receipt['checks'].append(row)
                publish()
                if output_bytes(scratch)>scratch_bytes or output_bytes(folder)>report_bytes:
                    raise ValueError('Declared output forecast exceeded; run remains unqualified')
                print(json.dumps({key:row[key] for key in ('test','passed','assertions_passed')}),flush=True)
        except Exception as error:
            receipt['error']=str(error)
        finally:
            receipt.update(status='Completed',protected_unchanged=protected(full=True)==before,
                           inputs_unchanged=inputs(names)==source,working_unchanged=user_files()==work)
            snapshot = json.dumps(scratch_identity(scratch),separators=(',',':')).encode()
            receipt.update(scratch_root=scratch.relative_to(ROOT).as_posix(),
                           scratch_identity=hashlib.sha256(snapshot).hexdigest(),
                           scratch_manifest=put_compressed(folder/'scratch.json.z',snapshot))
            receipt['passed'] = (not receipt.get('error') and all(receipt[key] for key in
                ('protected_unchanged','inputs_unchanged','working_unchanged')) and
                len(receipt['checks'])==len(names) and all(row['passed'] for row in receipt['checks']))
            publish()
        print(folder/'run.json',flush=True)
        return int(not receipt['passed'])


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage',required=True)
    parser.add_argument('--tests',nargs='+',required=True)
    parser.add_argument('--reuse-protection',required=True,type=Path)
    parser.add_argument('--rendered',action='store_true')
    parser.add_argument('--without-shared-building',action='store_true',help='Explicit shoreline negative control; original assertions remain unchanged')
    parser.add_argument('--fixture-receipt',type=Path,
                        help='Pinned user-authorized island creation; full exact input preservation')
    args=parser.parse_args()
    if args.without_shared_building and args.tests!=['water_player_world']:parser.error('Negative control requires the shoreline selector alone')
    return execute(args.stage,args.tests,args.reuse_protection,args.rendered,args.fixture_receipt,args.without_shared_building)


if __name__=='__main__':raise SystemExit(main())
