# SPDX-License-Identifier: 0BSD
"""M07 source-bound native controls; no world generation, export or save copy.

Each batch admits up to512KiB reports/16MiB scratch and zero worlds. Only individually
audited native controls are enabled here. Scene/transport ensembles require an
explicit owned-overlay adapter before admission. Preserve failed receipts; cold
retain exact completed output after exit, with one ready selector set.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import time
import zlib

from check_workshop_variant import ROOT, git, sha, user_files, put_compressed, protection_bytes, run_test
from check_shared_building import fixture_selection, scratch_identity, output_bytes
from check_building_addon import protected
from check_network_document import wait_project_runtime
from development_storage import admit
from runtime_slot import RuntimeSlot
from retained_artifacts import Store, archive, retire, load_manifest
from maintain_performance_artifacts import owned_lease

BASE = ROOT/'reports/coop_gameplay'
MAP = ROOT/'docs/COOP_GAMEPLAY_FILE_MAP.json'
FIXTURE = ROOT/'reports/inhabited_island_world/m05_fixture_20261203T163419Z/m05_fixture.json'
# A reconciled guard retains its own immutable receipt; the original default
# remains available. Every file still participates in exact before/after checks.
PROTECTION = Path(os.environ.get('TF_COOP_PROTECTION_PATH', str(ROOT/'reports/shared_building/fixture_protection/20261203T164603Z/protected.json.z'))).resolve()
if not PROTECTION.is_relative_to((ROOT/'reports').resolve()):
    raise ValueError('M07 protection receipt must remain within project reports')
# Audited native owners only. Mapping a control does not establish safe I/O.
NATIVE_CONTROLS = frozenset('''game_session_identity game_session_transport
player_replication player_prediction player_resync game_session_lifecycle
shared_building_session container_patch object_pack_storage player_inventory player_progression inventory_transfer inventory_grants
inventory_crafting backpack_storage model_inventory reward_inbox world_archive
region_world_archive terrain_region_store model_region_store water_region_store
ground_cover_state ground_cover_picker ground_scatter
water_storage_snapshot terrain_residency block_region_checkpoints harvest_state harvest_hit_native impact_resources
construction_inventory shared_building_placement prefab_transaction package_lifecycle package_save_retention
coop_world_manifest coop_world_transfer coop_world_scheduler coop_world_overlay coop_world_journal coop_world_catchup coop_world_replay coop_world_catchup_stream
water_patch terrain_field_patch terrain_cube_patch vegetation_patch vegetation_terrain_support
water_deferred_ownership water_region_retirement ocean_residency
coop_construction coop_profiles coop_inventory coop_controls coop_pickups coop_containers coop_gathering attack_animation_timing item_pack content_pack
universal_item_drop physical_item_drops original_size_drops
world_presentation'''.split())
REPORT_BYTES = 512*1024
SCRATCH_BYTES = 16*1024**2
SCENE_CONTROLS = frozenset({'drop_key_standard'}) # Existing run_test owned/read-only world adapter.
RENDER_CONTROLS = frozenset({'content_pack','original_size_drops','drop_key_standard'})


def selectors(names):
    plan = json.loads(MAP.read_text())
    mapped = {Path(p).stem for suite in plan['regression_suites']
              for p in suite['original_controls']+suite['planned_controls']
              if p.startswith('tests/') and p.endswith('.gd')}
    if not names or len(set(names)) != len(names):
        raise ValueError('Select distinct audited controls')
    for name in names:
        if not re.fullmatch('[a-z][a-z0-9_]{0,63}', name) or name not in mapped & (NATIVE_CONTROLS | SCENE_CONTROLS):
            raise ValueError('Control needs an explicit audited adapter: '+name)
        path = ROOT/'tests'/f'{name}.gd'
        if not path.is_file():
            raise ValueError('Unimplemented control: '+name)
        if 'res://demo/world.tscn' in path.read_text() and name not in SCENE_CONTROLS:
            raise ValueError('Scene control requires an owned-overlay adapter: '+name)
    return tuple(names)


def inputs(names):
    plan = json.loads(MAP.read_text())
    paths = {ROOT/r['path'] for r in plan['rows'] if not r['path'].startswith('docs/')}
    paths |= {ROOT/'tests'/f'{name}.gd' for name in names}
    return {p.relative_to(ROOT).as_posix(): sha(p) if p.is_file() else None for p in sorted(paths)}


def retain_scratch(record, folder, store):
    boundary = (ROOT/'.build/coop_gameplay').resolve()
    scratch = (ROOT/record['scratch_root']).resolve()
    if not scratch.is_relative_to(boundary) or len(scratch.relative_to(boundary).parts) != 2:
        raise ValueError('Scratch retirement must stay within the receipt-owned M07 family')
    manifest = ROOT/'reports/retained_artifacts/manifests/coop_gameplay'/folder.parent.name/folder.name/'scratch.archive.json'
    actual = scratch_identity(scratch)
    if manifest.exists():
        retained = load_manifest(manifest)
        expected = {r['path']: {'bytes': r['bytes'], 'sha256': r['sha256']} for r in retained['files']}
        if any(expected.get(name) != value for name, value in actual.items()):
            raise ValueError('Receipt-owned scratch changed; no retirement')
    else:
        payload = json.dumps(actual, separators=(',', ':')).encode()
        if hashlib.sha256(payload).hexdigest() != record['scratch_identity']:
            raise ValueError('Receipt-owned scratch changed; no retirement')
        retained = archive(scratch, [p.name for p in scratch.iterdir()], manifest, store,
                           {'kind': 'completed-coop-gameplay-scratch', 'identity': record['scratch_identity']})
    # There is nothing to retire when report recovery has archived the link to
    # an already-cold scratch tree. Rechecking every cold chunk on each launch
    # would read the old fixture again without releasing a single ready byte.
    if actual:
        retire(retained, store, scratch)
    (folder/'scratch.archive.link.json').write_text(json.dumps({
        'path': manifest.relative_to(ROOT).as_posix(), 'sha256': sha(manifest)}, separators=(',', ':'))+'\n')


def retain_previous(names, ready_limit=2):
    if type(ready_limit) is not int or ready_limit not in (1,2):
        raise ValueError('Keep one or two ordinary ready family runs')
    ready = []
    for path in BASE.glob('*/*/run.json'):
        row = json.loads(path.read_text())
        if (row.get('status') != 'Completed' or row.get('tests') != list(names)
                or any((path.parent/p).exists() for p in ('.retain', 'RETAIN_READY'))):
            continue
        if (path.parent/'evidence.archive.json').exists():
            # Report-only recovery does not retire its separate scratch owner.
            # A cold report must not make that owned, hash-verified work immortal.
            if row.get('scratch_root') and not (path.parent/'scratch.archive.link.json').exists():
                admit(ROOT, report_bytes=16*1024, scratch_bytes=0, world_bytes=0)
                with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
                    retain_scratch(row,path.parent,Store(ROOT/'reports/retained_artifacts/chunks'))
            continue
        ready.append(path)
    ordered=sorted(ready, key=lambda p: p.stat().st_mtime_ns)
    for path in (ordered if ready_limit==1 else ordered[:-1]):
        admit(ROOT, report_bytes=16*1024, scratch_bytes=0, world_bytes=0)
        with owned_lease(ROOT/'reports/retained_artifacts/writer', ROOT):
            store = Store(ROOT/'reports/retained_artifacts/chunks')
            retain_scratch(json.loads(path.read_text()), path.parent, store)
            retained = archive(path.parent, [p.name for p in path.parent.iterdir()],
                               path.parent/'evidence.archive.json', store,
                               {'kind': 'completed-coop-gameplay-control', 'receipt_sha256': sha(path)})
            retire(retained, store, path.parent, keep=('run.json',))


def execute(stage, names):
    if not re.fullmatch(r's0[0-7]_[a-z0-9_]{1,39}', stage):
        raise ValueError('Expected s00–s07 stage label')
    names = selectors(names)
    with RuntimeSlot(ROOT, exclusive=True, timeout=900), fixture_selection(FIXTURE) as selected:
        foreign = wait_project_runtime()
        retain_previous(names,ready_limit=1)
        # Native-only receipts observed <=164KiB for nine controls. Reserve
        #128KiB for shared identities plus24KiB per compressed control; enforce
        # that declared forecast below, with the original512KiB outer ceiling.
        report_budget = min(REPORT_BYTES, 128*1024+24*1024*len(names))
        allocation = admit(ROOT, report_bytes=report_budget, scratch_bytes=SCRATCH_BYTES, world_bytes=0)
        before = protected(full=True)
        if before != json.loads(protection_bytes(PROTECTION)):
            raise ValueError('Protected data changed; reconcile without restoring older data')
        stamp = time.strftime('%Y%m%dT%H%M%SZ', time.gmtime())
        folder, scratch = BASE/stage/stamp, ROOT/'.build/coop_gameplay'/stage/stamp
        folder.mkdir(parents=True, exist_ok=False)
        scratch.mkdir(parents=True, exist_ok=False)
        source, work = inputs(names), user_files()
        record = dict(stage=stage, status='Running', tests=list(names), head=git('rev-parse', 'HEAD').decode().strip(),
                      admission=allocation, other_project_processes=foreign, fixture=selected[0],
                      protection=dict(path=PROTECTION.relative_to(ROOT).as_posix(), sha256=sha(PROTECTION), entries=len(before)),
                      source_manifest=put_compressed(folder/'sources.json.z', json.dumps(source, separators=(',', ':')).encode()),
                      work_manifest=put_compressed(folder/'work.json.z', json.dumps(work, separators=(',', ':')).encode()),
                      checks=[], scope='Selected actual native controls only; no scene, M07 or physical-device qualification inferred.',
                      lifecycle='One ordinary ready run per selector family; exact verified cold retention, including failures; no saves/source copies/exports.')
        def publish():
            (folder/'run.json').write_text(json.dumps(record, separators=(',', ':'))+'\n')
        publish()
        try:
            for name in names:
                if inputs(names) != source or protected() != before or user_files() != work:
                    raise ValueError('Sources/preserved data changed while queued')
                output, temporary = folder/name, scratch/name
                output.mkdir(); temporary.mkdir()
                remaining = SCRATCH_BYTES-output_bytes(scratch)
                if remaining < 65536:
                    raise ValueError('Declared scratch exhausted')
                # This original control writes three bounded native packets to
                # its explicit directory; never let its empty default mean cwd.
                arguments=('--water-patch-dir='+(temporary/'outputs').as_posix(),) if name=='water_patch' else ()
                row = run_test(name, output, temporary,render=name in RENDER_CONTROLS,arguments=arguments,max_output_bytes=remaining,stop_on_script_error=True)
                if name == 'world_presentation':
                    # This unchanged original reports its accumulated failures,
                    # without individual PASS lines. Keep that real contract;
                    # do not change its assertions or manufacture a pass count.
                    console = zlib.decompress((output/'console.log.z').read_bytes()).decode('utf-8',errors='replace')
                    row['completion_summary'] = len(re.findall(r'(?m)^WORLD_PRESENTATION failures=0\s*$',console)) == 1
                    row['passed'] = (row['exit']==0 and not row['timeout'] and not row['output_limit']
                                     and not row['diagnostics'] and not row['resources'].get('exceeded',False)
                                     and row['completion_summary'])
                record['checks'].append(row); publish()
                if output_bytes(folder) > report_budget or output_bytes(scratch) > SCRATCH_BYTES:
                    raise ValueError('Declared outputs exceeded')
                print(json.dumps({k: row[k] for k in ('test', 'passed', 'assertions_passed')}), flush=True)
        except Exception as error:
            record['error'] = str(error)
        finally:
            record.update(status='Completed', protected_unchanged=protected(full=True) == before,
                          inputs_unchanged=inputs(names) == source, working_unchanged=user_files() == work)
            payload = json.dumps(scratch_identity(scratch), separators=(',', ':')).encode()
            record.update(scratch_root=scratch.relative_to(ROOT).as_posix(), scratch_identity=hashlib.sha256(payload).hexdigest(),
                          scratch_manifest=put_compressed(folder/'scratch.json.z', payload))
            record['passed'] = (not record.get('error') and all(record[k] for k in ('protected_unchanged', 'inputs_unchanged', 'working_unchanged'))
                                and len(record['checks']) == len(names) and all(c['passed'] for c in record['checks']))
            publish()
        print(folder/'run.json', flush=True)
        return int(not record['passed'])


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--stage', required=True)
    parser.add_argument('--tests', nargs='+', required=True)
    args = parser.parse_args()
    raise SystemExit(execute(args.stage, args.tests))
