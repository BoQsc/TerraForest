# SPDX-License-Identifier: 0BSD
"""Required terrain/block contract checks for source and exported builds."""
import argparse
import datetime
import hashlib
import json
import re
from pathlib import Path

from run import ROOT, parse_args
from run_godot_check import command_for, execute, revision_metadata, loading_experiment_limits
from development_storage import admit
from maintain_building_checks import Bundle, TEXTURES, ensure_output_directory, maintain, source_assets
from maintain_performance_artifacts import owned_lease
from retained_artifacts import confined, digest, ordinary_ancestors
from storage_scan_session import scan_session


def release_inputs(root):
    """Snapshot only the exact inputs used by the headless release project."""
    data = {'project.godot': b'config_version=5\n[application]\nconfig/name="Building Contract Release Check"\n'}
    extensions = []
    for addon, descriptor, library in (
        ("structures", "structures.gdextension", "structures.windows.template_release.x86_64.dll"),
        ("player_runtime", "player_runtime.gdextension", "player_runtime.windows.template_release.x86_64.dll"),
        ("volumetric_terrain", "terrain_core.gdextension", "terrain_core.windows.template_release.x86_64.dll"),
        ("world_runtime", "world_runtime.gdextension", "world_runtime.windows.template_release.x86_64.dll"),
    ):
        binary = f"addons/{addon}/bin/{library}"
        data[binary] = confined(root / binary, root).read_bytes()
        path = f"addons/{addon}/{descriptor}"
        text = confined(root / path, root).read_text().replace("template_debug", "template_release")
        data[path] = text.replace("terrain_core.windows.x86_64.dll", library).encode()
        extensions.append("res://" + path)
    data['.godot/extension_list.cfg'] = ("\n".join(extensions) + "\n").encode()
    _, textures = source_assets(root)
    for name in (
        "addons/structures/foundation_check.gd", "addons/structures/terrain_contact.gd",
        "addons/structures/site_plan.gd", "addons/volumetric_terrain/mesh_codec.gd",
        "addons/volumetric_terrain/surface_tokens.gd", "addons/world_runtime/generation_earthworks.gd",
        "tests/terrain_block_contract.gd", "tests/building_expansion.gd", "addons/structures/shape_catalog.gd",
        "addons/structures/textures/town_and_yard/catalog.gd",
        "addons/structures/textures/town_and_yard/surfaces.res",
        "addons/structures/textures/town_and_yard/icons.res",
        *textures, (TEXTURES / 'provenance.json').as_posix(), (TEXTURES / 'ASSET_LICENSE.md').as_posix(),
    ):
        data[name] = confined(root / name, root).read_bytes()
    return data


def fingerprint(files):
    return hashlib.sha256(json.dumps(files, sort_keys=True).encode()).hexdigest()


def verify_project(root, project, files):
    confined(project, root)
    actual = {}
    for member in project.rglob('*'):
        confined(member, root)
        if member.is_file():
            actual[member.relative_to(project).as_posix()] = digest(member)
    if actual != files:
        raise ValueError('Release check inputs changed. Retained for inspection: ' + str(project))


def ready_bundle(root, receipt):
    base = receipt.parent
    stamp = base.name
    manifest = base / 'project.archive.json'
    if manifest.exists() or not re.fullmatch(r'[0-9]{8}T[0-9]{12}Z', stamp):
        return None
    checksum = digest(confined(receipt, root))
    row = json.loads(receipt.read_bytes())
    if row.get('family') != 'building_contract' or row.get('run') != stamp:
        return None
    bundle = Bundle(base / 'project', receipt, manifest, row['files'], checksum)
    if bundle.protected(root):
        return None
    report = confined(root / 'reports/building_standards' / stamp / 'run.json', root)
    result = json.loads(report.read_bytes())
    fixture = result.get('release_fixture', {})
    if (digest(report) != row['run_sha256'] or result.get('passed') is not True
            or fixture.get('project') != str(bundle.base) or fixture.get('key') != row.get('key')
            or fingerprint(bundle.files) != row.get('key')):
        raise ValueError('Release fixture ownership differs: ' + stamp)
    return bundle


def prepare(root, stamp, data, *, limits=None):
    files = {path: hashlib.sha256(content).hexdigest() for path, content in data.items()}
    base = root / '.build/building_contract_cache'
    ordinary_ancestors(base)
    ready_count = 0
    for receipt in sorted(base.glob('*/fixture.json'), reverse=True):
        bundle = ready_bundle(root, receipt)
        if not bundle:
            continue
        ready_count += 1
        if bundle.files != files:
            continue
        verify_project(root, bundle.base, files)
        return bundle.base, files, True
    if limits is not None and ready_count >= 2:
        raise ValueError("Both ready fixture slots are occupied. The scoped check cannot retire evidence.")
    # Charge exact immutable input sizes plus bounded project metadata.
    admit(root, report_bytes=0, scratch_bytes=sum(map(len, data.values())) + 2**20, world_bytes=0, limits=limits)
    folder = base / stamp
    folder.mkdir(parents=True)
    project = folder / 'project'
    for name, content in data.items():
        target = project / name
        target.parent.mkdir(parents=True, exist_ok=True)
        with target.open('xb') as output:
            output.write(content)
    verify_project(root, project, files)
    return project, files, False


def fixture_candidates(root):
    base = root / '.build/building_contract_cache'
    ready = []
    for receipt in sorted(base.glob('*/fixture.json'), key=lambda p: p.stat().st_mtime_ns):
        bundle = ready_bundle(root, receipt)
        if not bundle:
            continue
        verify_project(root, bundle.base, bundle.files)
        ready.append(bundle)
    return ready[:-2]


def run_suite(engine, root, *, town_yard=False):
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    report = root / "reports/building_standards" / stamp
    report.mkdir(parents=True)
    results = []
    source_tests = ("terrain_block_contract", "terrain_block_catalog", "building_expansion", "building_materials",
                    "building_expansion_pack", "production_building_catalog", "door_dimensions", "town_yard_contract")
    if town_yard:
        source_tests = ("building_expansion", "building_expansion_pack", "town_yard_contract")
    for test in source_tests:
        folder = report / test
        folder.mkdir()
        command, _ = command_for(engine, test, folder, [], headless=True)
        result = execute(command, folder, 180, test.upper() + " checks=")
        results.append({"test": test, "command": command, **result})
        print(("PASS " if result["passed"] else "FAIL ") + test, flush=True)

    data = release_inputs(root)
    limits = loading_experiment_limits(results[0]["command"]) if town_yard else None
    project, files, reused = prepare(root, stamp, data, limits=limits)
    hashes = {Path(name).name: checksum for name, checksum in files.items() if name.endswith('.dll')}
    for name, test in (('release', 'terrain_block_contract'), ('expansion_release', 'building_expansion')):
        if town_yard and test != 'building_expansion':
            continue
        folder = report / name
        folder.mkdir()
        if town_yard:
            command, _ = command_for(engine, test, folder, [], headless=True)
            command[command.index("--path") + 1] = str(project)
        else:
            command = [str(engine), "--headless", "--path", str(project), "--log-file", str(folder / "engine.log"),
                       "--script", f"res://tests/{test}.gd"]
        result = execute(command, folder, 120, test.upper() + " checks=")
        results.append({"test": test + "_release", "command": command, "native_sha256": hashes, **result})
        print(("PASS " if result["passed"] else "FAIL ") + name, flush=True)

    passed = all(row["passed"] for row in results)
    issue = None
    try:
        verify_project(root, project, files)
        if release_inputs(root) != data:
            raise ValueError("Source inputs changed before release validation completed")
    except (OSError, ValueError) as error:
        issue = str(error)
        passed = False
    fixture = dict(key=fingerprint(files), project=str(project), reused=reused, issue=issue)
    receipt = report / "run.json"
    receipt.write_text(json.dumps({**revision_metadata(), "scope": "town_yard" if town_yard else "full",
                                   "passed": passed, "results": results,
                                   "release_fixture": fixture}, indent=2) + "\n", encoding="utf-8")
    if passed:
        ready = project.parent / 'fixture.json'
        if reused:
            ready.touch(exist_ok=True)
        else:
            with ready.open('x') as out:
                json.dump(dict(family='building_contract', key=fixture['key'], files=files,
                               run=stamp, run_sha256=digest(receipt)), out)
    else:
        (project.parent / 'RETAIN_READY').touch()
    print(("PASS " if passed else "FAIL ") + str(report), "fixture", "reused" if reused else "created")
    return passed


@scan_session()
def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot")
    parser.add_argument("--town-yard", action="store_true", help="Only the in-memory expansion contracts, without maintenance")
    options = parser.parse_args()
    engine = options.godot or parse_args([])[0].godot
    if options.town_yard:
        command, _ = command_for(engine, "building_expansion", ROOT, [], headless=True)
        admit(ROOT, report_bytes=4*320*1024, scratch_bytes=64*1024, world_bytes=0,
              limits=loading_experiment_limits(command))
    else:
        # Eight 1536-square RGB material sheets plus small contract logs/JSON.
        admit(ROOT, report_bytes=64*2**20, scratch_bytes=64*1024, world_bytes=0)
    build = ensure_output_directory(ROOT, '.build')
    with owned_lease(build / 'building_contract_suite', ROOT):
        passed = run_suite(engine, ROOT, town_yard=options.town_yard)
        if not options.town_yard:
            print(maintain(ROOT, apply=True, fixtures=fixture_candidates(ROOT)))
    return 0 if passed else 1


if __name__ == "__main__":
    raise SystemExit(main())
