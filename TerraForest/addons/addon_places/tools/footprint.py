# SPDX-License-Identifier: 0BSD
"""Read logical file sizes without creating a report, a profile or an export."""
from collections import Counter
import os
from pathlib import Path
import stat


def category(path):
    if path.parts[0] == "runtime":
        return "runtime_builds"
    if path.parts[0] != "profiles":
        return "check_files"
    # Count each private file exactly once, including worlds. Keep all
    # profiles anonymous. Never walk the player's application data.
    if path.parts[2:5] == ("Godot", "app_userdata", "TerraForest") and len(path.parts) > 6:
        name = path.parts[5]
        if name in ("terrain_cache", "cartography", "generation_plans", "worlds"):
            return name
        if name in ("shader_cache", "vulkan"):
            return "graphics_caches"
    return "other_profile_files"


def sizes(root, key):
    from retained_artifacts import ordinary_ancestors
    ordinary_ancestors(root)
    result = Counter()
    pending = [root] if root.exists() else []
    while pending:
        with os.scandir(pending.pop()) as entries:
            for entry in entries:
                info = entry.stat(follow_symlinks=False)
                if stat.S_ISLNK(info.st_mode) or getattr(info, "st_file_attributes", 0) & 0x400:
                    raise ValueError(f"Linked file in size review: {entry.name}")
                if stat.S_ISDIR(info.st_mode):
                    pending.append(Path(entry.path))
                elif stat.S_ISREG(info.st_mode):
                    result[key(Path(entry.path).relative_to(root))] += info.st_size
    return dict(sorted(result.items()))


def measure(root, library, rows, identity):
    if identity not in rows:
        raise ValueError(f"No Place registered as {identity}")
    _, group, key = identity.split(".")
    folder = library / group / key
    if not folder.is_dir() or folder.resolve() != folder:
        raise ValueError(f"No separate Place folder for {identity}. See its source with author.py show.")
    site = sizes(folder, lambda p: p.name if len(p.parts) == 1 else p.parts[0]+"/")
    scratch = sizes(root / ".build/places_integration", category)
    return {"id": identity, "place_folder_bytes": sum(site.values()), "place_entries": site,
            "all_places_private_scratch_bytes": sum(scratch.values()), "scratch_groups": scratch,
            "scope": "Source files in this Place folder only. Shared assets, libraries, reports and export compression are excluded."}
