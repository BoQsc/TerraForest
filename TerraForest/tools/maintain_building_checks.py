# SPDX-License-Identifier: 0BSD
"""Verify and cold-retain duplicate building test textures and inspection sheets."""
import argparse
from dataclasses import dataclass
import json
from pathlib import Path
import re

from development_storage import ROOT, admit
from maintain_performance_artifacts import no_game_processes, owned_lease
from retained_artifacts import Store, archive, confined, digest, ordinary_ancestors, relative_name, retire

TEXTURES = Path('addons/structures/textures/expansion_v2')
PINS = ('.retain', 'RETAIN_READY')


def ensure_output_directory(root, relative):
    """Create the lease parent on first use, only after storage admission."""
    folder = root / relative_name(relative)
    ordinary_ancestors(folder)
    folder.mkdir(parents=True, exist_ok=True)
    return confined(folder, root)


@dataclass(frozen=True)
class Bundle:
    base: Path
    receipt: Path
    manifest: Path
    files: dict
    receipt_hash: str

    def protected(self, root):
        for folder in (self.base, self.receipt.parent):
            while folder.is_relative_to(root):
                if any((folder / pin).exists() for pin in PINS):
                    return True
                if folder == root:
                    break
                folder = folder.parent
        return False

    def matches(self, root):
        if self.manifest.exists() or self.protected(root):
            return False
        if digest(confined(self.receipt, root)) != self.receipt_hash:
            return False
        return all(digest(confined(self.base / name, root)) == value
                   for name, value in self.files.items())


def source_assets(root):
    source = json.loads(confined(root / TEXTURES / 'provenance.json', root).read_bytes())
    files = {}
    for item in source['assets']:
        name = item['name']
        if not re.fullmatch('[a-z0-9_]+', name):
            raise ValueError('Invalid texture identity')
        path = (TEXTURES / (name + '.trtex')).as_posix()
        expected = item['512']
        if expected['path'] != 'res://' + path or digest(confined(root / path, root)) != expected['sha256']:
            raise ValueError('Texture source changed')
        files[path] = expected['sha256']
    if len(files) != 8:
        raise ValueError('Unexpected building material catalog')
    return source, files


def legacy_textures(root, files):
    for receipt in sorted((root / 'reports/building_standards').glob('*/run.json')):
        stamp = receipt.parent.name
        manifest = receipt.with_name('fixture_textures.archive.json')
        if not re.fullmatch(r'[0-9]{8}T[0-9]{12}Z', stamp) or manifest.exists():
            continue
        base = root / '.build' / ('building_contract_release_' + stamp)
        if not base.is_dir():
            continue
        checksum = digest(confined(receipt, root))
        run = json.loads(receipt.read_bytes())
        if run.get('passed') is not True:
            continue
        rows = {r['test']: r for r in run['results']}
        for test in ('terrain_block_contract', 'building_expansion'):
            row = rows.get(test + '_release', {})
            cmd = row.get('command', [])
            if (row.get('passed') is not True or cmd.count('--path') != 1
                    or cmd[cmd.index('--path') + 1:cmd.index('--path') + 2] != [str(base)]
                    or cmd[-2:] != ['--script', 'res://tests/' + test + '.gd']):
                break
        else:
            yield Bundle(base, receipt, manifest, files, checksum)


def sheets(root, source):
    base = root / 'reports/building_expansion'
    pointer = base / 'latest_materials.json'
    if not pointer.exists():
        return
    latest = json.loads(confined(pointer, root).read_bytes())['folder']
    names = {item['name'] + '_repeat.png' for item in source['assets']}
    ready = []
    for receipt in sorted(base.glob('materials_*/result.json')):
        folder = receipt.parent
        manifest = folder / 'sheets.archive.json'
        if not re.fullmatch(r'materials_[0-9]+_[0-9]+', folder.name) or manifest.exists():
            continue
        checksum = digest(confined(receipt, root))
        result = json.loads(receipt.read_bytes())
        prefix = 'res://' + folder.relative_to(root).as_posix()
        if (result.get('failures') != 0 or result.get('source') != source
                or len(result.get('assets', [])) != len(names)
                or {item['repeat_image'] for item in result['assets']} != {prefix + '/' + n for n in names}):
            continue
        if not all((folder / n).is_file() for n in names):
            continue
        files = {n: digest(confined(folder / n, root)) for n in names}
        ready.append((prefix, Bundle(folder, receipt, manifest, files, checksum)))
    reference = next((b.files for prefix, b in ready if prefix == latest), None)
    for _, bundle in ready:
        if bundle.files == reference:
            yield bundle


def select(root, legacy):
    source, files = source_assets(root)
    groups = {'sheets': sheets(root, source)}
    if legacy:
        groups['textures'] = legacy_textures(root, files)
    selected = {}
    for family, bundles in groups.items():
        ready = [b for b in bundles if b.matches(root)]
        selected[family] = ready[:-2]
        if family == 'sheets' and ready:
            latest = json.loads((root / 'reports/building_expansion/latest_materials.json').read_bytes())['folder']
            selected[family] = [b for b in selected[family]
                                if 'res://' + b.base.relative_to(root).as_posix() != latest]
    return selected


def maintain(root=ROOT, *, apply=False, legacy=False, fixtures=None):
    selected = select(root, legacy)
    if fixtures is not None:
        selected['fixtures'] = fixtures
    plan = {key: len(rows) for key, rows in selected.items()}
    amount = 0
    if apply and sum(plan.values()):
        admit(root, report_bytes=12 * 1024 * sum(plan.values()),
              scratch_bytes=32 * 1024 * plan.get('fixtures', 0), world_bytes=0)
        no_game_processes()
        destination = ensure_output_directory(root, 'reports/retained_artifacts')
        with owned_lease(destination / 'writer', root):
            store = Store(root / 'reports/retained_artifacts/chunks')
            for family, bundles in selected.items():
                for bundle in bundles:
                    if not bundle.matches(root):
                        raise ValueError('Changed or pinned building run retained')
                    record = archive(bundle.base, list(bundle.files), bundle.manifest, store,
                                     dict(kind='building_' + family, receipt_sha256=bundle.receipt_hash))
                    if (record['directories'] or {r['path']: r['sha256'] for r in record['files']} != bundle.files
                            or digest(bundle.receipt) != bundle.receipt_hash or bundle.protected(root)):
                        raise ValueError('Building evidence changed during archival')
                    no_game_processes()
                    amount += retire(record, store, bundle.base)
    return dict(selected=plan, retired_bytes=amount)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--apply', action='store_true')
    parser.add_argument('--legacy', action='store_true', help='Include old timestamped release fixture copies.')
    args = parser.parse_args()
    print(json.dumps(maintain(apply=args.apply, legacy=args.legacy)))
