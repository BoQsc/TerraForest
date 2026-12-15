# SPDX-License-Identifier: 0BSD
"""Read-only, on-demand size breakdown. No cleanup or admission rights."""
import argparse
from collections import defaultdict
import json
import os
from pathlib import Path
import shutil
import stat

from development_storage import LIMITS, ROOT
from resource_limits import load_budgets


def stream_size(path, info):
    """Use logical length for ordinary files. Small-file allocation overhead is excluded."""
    if os.name != 'nt' or not info.st_file_attributes & (stat.FILE_ATTRIBUTE_COMPRESSED | stat.FILE_ATTRIBUTE_SPARSE_FILE):
        return info.st_size
    high = wintypes.DWORD()
    ctypes.set_last_error(0)
    low = compressed_size(path, ctypes.byref(high))
    error = ctypes.get_last_error()
    if low == 0xffffffff and error:
        raise ctypes.WinError(error)
    return (high.value << 32) + low


if os.name == 'nt':
    import ctypes
    from ctypes import wintypes
    compressed_size = ctypes.WinDLL('kernel32', use_last_error=True).GetCompressedFileSizeW
    compressed_size.argtypes = [wintypes.LPCWSTR, ctypes.POINTER(wintypes.DWORD)]
    compressed_size.restype = wintypes.DWORD


def project_group(parts):
    name = parts[0]
    if name == 'reports':
        return 'archive' if parts[1:2] == ('retained_artifacts',) else 'reports'
    if name == '.build':
        compiler = ('native', 'zig-local-cache', 'zig-global-cache')
        return 'compiler_cache' if len(parts) > 1 and parts[1] in compiler else 'scratch'
    if name == '.godot':
        return 'import_cache'
    return name if name in ('addons', 'docs', 'issues', 'dist') else 'other project files'


def scan(root, group):
    """Return one bucket per file, skips and failures. Never follow a reparse point."""
    counts = defaultdict(lambda: dict(files=0, logical=0, stream=0))
    skipped = errors = 0
    pending = [(str(root.absolute()), ())]
    while pending:
        path, parts = pending.pop()
        try:
            info = os.lstat(path)
            if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                skipped += 1
                continue
            with os.scandir(path) as entries:
                for entry in entries:
                    try:
                        info = entry.stat(follow_symlinks=False)
                        key = parts + (entry.name,)
                        if stat.S_ISLNK(info.st_mode) or getattr(info, 'st_file_attributes', 0) & 0x400:
                            skipped += 1
                        elif stat.S_ISDIR(info.st_mode):
                            pending.append((entry.path, key))
                        elif stat.S_ISREG(info.st_mode):
                            amount = stream_size(entry.path, info)
                            row = counts[group(key)]
                            row['files'] += 1
                            row['logical'] += info.st_size
                            row['stream'] += amount
                    except OSError:
                        errors += 1
        except OSError:
            errors += 1
    return dict(groups=dict(counts), skipped_links=skipped, errors=errors)

def footprint(project, game, tools):
    registered = {p.stem for p in (project/'reports/test_cache_registry').glob('*.json')}
    def game_group(parts):
        if parts[0] in ('worlds', 'terrain_cache', 'generation_reports', 'shader_cache', 'screenshots',
                        'cartography', 'generation_plans'):
            return parts[0]
        if parts[0] in registered:
            return 'registered test caches'
        return 'other game data'
    def tool_group(parts):
        return parts[0] if parts[0] in ('source_assets', 'toolchains', 'LocalMultiplayer') else 'other tools'
    areas = {'project': scan(project, project_group)}
    for name in ('.git', 'Launcher', 'state'):
        folder = project.parent / name
        if folder.is_dir():
            areas[name] = scan(folder, lambda _: 'all')
    for label, root, group in [('game', game, game_group), ('tools', tools, tool_group)]:
        if root is not None and root.is_dir():
            areas[label] = scan(root, group)
    limits = load_budgets()
    usage = {}
    for label, root in [('project', project), ('game', game), ('tools', tools)]:
        if label in areas:
            free = shutil.disk_usage(root).free
            status = ('below reserve' if free < limits['minimum_free_bytes'] else
                      'warning' if free < limits['free_space_warning_bytes'] else 'within budget')
            usage[label] = dict(free_bytes=free, status=status)
    for name, row in areas['project']['groups'].items():
        if name in LIMITS:
            row['remaining_logical'] = LIMITS[name] - row['logical']
    saves = areas.get('game', {}).get('groups', {}).get('worlds')
    if saves:
        saves['warning'] = saves['logical'] >= limits['saved_world_warning_bytes']
    return dict(areas=areas, space=usage, complete=all(a['errors'] == 0 for a in areas.values()))


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--json', action='store_true')
    args = parser.parse_args()
    game = Path(os.environ['APPDATA'])/'Godot/app_userdata/TerraForest' if 'APPDATA' in os.environ else None
    tools = Path(os.environ['LOCALAPPDATA'])/'TerraForest' if 'LOCALAPPDATA' in os.environ else None
    summary = footprint(ROOT, game, tools)
    if args.json:
        print(json.dumps(summary, indent=2))
    else:
        for name, volume in summary['space'].items():
            print(f"{name} drive  {volume['free_bytes']/2**30:.2f} GiB free  {volume['status']}")
        print('MiB by directory. Stream sizes account for Windows compression. No deletion implied.')
        print(f"{'Area':<32} {'Files':>8} {'Logical':>10} {'Stream':>10} {'Budget left':>13}")
        for area, values in summary['areas'].items():
            print(f"{area}  ({values['skipped_links']} links skipped, {values['errors']} errors)")
            for name, row in sorted(values['groups'].items(), key=lambda pair: -pair[1]['stream']):
                hint = 'save warning' if row.get('warning') else ''
                if 'remaining_logical' in row:
                    hint = f"{row['remaining_logical']/2**20:.1f}"
                print(f"{name:<32} {row['files']:8} {row['logical']/2**20:10.1f} {row['stream']/2**20:10.1f} {hint:>13}")
    return 0 if summary['complete'] else 1


if __name__ == '__main__':
    raise SystemExit(main())
