# SPDX-License-Identifier: 0BSD
import argparse
import json
import re
import posixpath
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
TARGET = ROOT / 'addons/world_runtime/startup_index.json'
ENTRIES = ['demo/world.gd', 'addons/world_runtime/world_generation_plan.gd',
           'addons/world_runtime/generation_coordinator.gd',
           'addons/world_runtime/generate_world_task.gd',
           'addons/world_runtime/prepare_combined_world_task.gd',
           'addons/world_runtime/capture_world_previews_task.gd']
PATTERN = re.compile(r'\bpreload\s*\(\s*[\"\']([^\"\']+)[\"\']\s*\)|^\s*extends\s+[\"\']([^\"\']+)[\"\']', re.M)


def dependency_path(owner, target):
    """Use the loading script's directory for local addon preloads."""
    if target.startswith("res://"):
        relative = target[6:]
    elif "://" in target:
        return None  # External and UID references do not provide a project path.
    else:
        relative = posixpath.join(posixpath.dirname(owner[6:]), target)
    relative = posixpath.normpath(relative)
    if (relative in (".","..") or relative.startswith(("../","/")) or
            ":" in relative or "\\" in relative or not (ROOT/relative).resolve().is_relative_to(ROOT)):
        raise ValueError(f"{owner} resolves outside the project: {target}")
    return "res://" + relative


def synchronize(*, write):
    contents = build()
    if TARGET.is_file() and TARGET.read_text(encoding="utf-8")==contents:
        return
    if not write:
        raise ValueError("Startup dependency index is stale. Run tools/build_startup_index.py")
    TARGET.write_text(contents, encoding="utf-8", newline="\n")


def build():
    graph = {}
    def visit(path):
        if path in graph:
            return
        graph[path] = []
        source = (ROOT / path[6:]).read_text(encoding='utf-8-sig')
        for match in PATTERN.finditer(source):
            dependency = dependency_path(path, match.group(1) or match.group(2))
            if dependency is None:
                continue
            if dependency not in graph[path]:
                graph[path].append(dependency)
            if dependency.endswith('.gd'):
                visit(dependency)
    for path in ENTRIES:
        visit('res://' + path)
    graph['res://addons/world_runtime/material_pickups.gd'].extend(
        'res://' + path.relative_to(ROOT).as_posix()
        for path in sorted((ROOT / 'addons/player_runtime/art/drops').glob('*.res')))
    return json.dumps(graph, indent=2, sort_keys=True) + '\n'

if __name__ == '__main__':
    parser = argparse.ArgumentParser()
    parser.add_argument('--check', action='store_true')
    args = parser.parse_args()
    try:
        synchronize(write=not args.check)
    except ValueError as error:
        raise SystemExit(str(error)) from error
    print('STARTUP_INDEX current')
