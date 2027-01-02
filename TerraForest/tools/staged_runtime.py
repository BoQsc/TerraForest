# SPDX-License-Identifier: 0BSD
"""Short-lived Godot runtime inputs for a partial commit in a busy checkout."""
from contextlib import contextmanager, ExitStack
from collections import defaultdict
import hashlib
import difflib
import os
from pathlib import Path
import subprocess
import time

from retained_artifacts import confined, ordinary, ordinary_ancestors
from storage_operations import reserve
from storage_scan_session import scan_session

ROOT = Path(__file__).resolve().parents[1]
MIB = 2**20
# trader_interaction loads the review scene directly. Only these indexed
# runtime dependencies belong in checks. Keep review sources out of exports.
TRADER_FIXTURE = (
    "reviews/civic_buildings/viewer.gd", "reviews/civic_buildings/recipes.gd",
    "reviews/city_buildings/recipes.gd", "reviews/modular_buildings/large_house_recipe.gd",
    "reviews/civic_buildings/baked/trader_t1.tres", "reviews/civic_buildings/baked/town_hall_t1.tres",
)
TRADER_FIXTURE += tuple(name + ".uid" for name in TRADER_FIXTURE if name.endswith(".gd"))


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def tree():
    return git("write-tree").decode().strip()


def inputs():
    # Mount only engine inputs, never a second checkout, development tools,
    # personal saves, local bakes or a working copy of the repository.
    names = git("ls-files", "-z", "--", "project.godot", "export_presets.cfg",
                "addons", "demo", "assets", "vehicle_demo", "mods", "tests",
                "*.png", "*.png.import").decode().split("\0")[:-1]
    names = [name for name in names if "/" not in name or name.split("/")[0] in
             ("addons", "demo", "assets", "vehicle_demo", "mods", "tests")]
    ignored = tuple(name[:-len(".gdignore")] for name in names if name.endswith("/.gdignore"))
    return [name for name in names if not name.startswith(ignored) and "/native/" not in name]


def asset_folders(names, dirty):
    """Share only complete, unchanged data directories. Split around private files."""
    groups = defaultdict(list)
    for name in names:
        path = Path(name)
        for parent in path.parents:
            if len(parent.parts) >= 2:
                groups[parent].append(name)
    shared = set()
    folders = {}
    for folder in sorted(groups, key=lambda p: len(p.parts)):
        members = groups[folder]
        if shared.intersection(members) or dirty.intersection(members):
            continue
        if any(name.endswith((".dll", ".gd", ".gdextension", ".gdignore")) for name in members):
            continue
        source = ROOT / folder
        ordinary_ancestors(source)
        if sum(ordinary(ROOT / name).st_size for name in members) < MIB:
            continue
        expected = set(members)
        if directory_files(source) == expected:
            folders[folder] = expected
            shared.update(expected)
    return folders, shared


def directory_files(source):
    # Never follow reparse points, or expose local additions through an alias.
    found = set()
    pending = [source]
    while pending:
        for child in pending.pop().iterdir():
            ordinary(child)
            if child.is_dir():
                pending.append(child)
            else:
                found.add(child.relative_to(ROOT).as_posix())
    return found


def unlink_folder(path, parent, identity):
    confined(path.parent, parent)
    if not path.is_junction() or path.lstat().st_ino != identity:
        raise OSError(f"Changed runtime input link retained: {path}")
    path.rmdir()  # Remove only this operation's junction, never its target.


class Runtime:
    def __init__(self, path):
        self.path = path
        self.tree = tree()
        self.mounted = {}
        self.metadata = {}
        self.size = 0
        self.folders = {}
        self.links = {}

    @staticmethod
    def layout(export):
        dirty = set(git("diff", "--relative", "--name-only", "-z", "--no-renames",
                        "--", "addons", "tests", "demo", "assets", "vehicle_demo", "mods",
                        "project.godot", "export_presets.cfg", "tools", *TRADER_FIXTURE,
                        ":(top)TerraForest/*.png").decode().split("\0"))
        names = inputs()
        if not export and "tests/trader_interaction.gd" in names:
            names.extend(TRADER_FIXTURE)
        if not export and "tests/render_bake.gd" in names:
            names.extend(["tools/compile_render_bake.gd", "tools/compile_render_bake.gd.uid",
                          "addons/structures/derived_render/.gdignore"])
        if not export and "addons/tf_ranger/assets/SUV.scn" in names:
            # The parked mesh check verifies every recipe input in a source
            # project. Mount the indexed builder and both native source hashes.
            names.extend(["tools/bake_vehicle_prototype.gd", "tools/bake_vehicle_prototype.gd.uid",
                          "addons/tf_vehicles/native/vehicle_prototype.cpp",
                          "addons/tf_vehicles/native/vehicle_prototype.hpp"])
        if export:
            for tool in ("ensure_render_bake", "compile_render_bake", "water_release_export", "performance_release_entry"):
                names.extend([f"tools/{tool}.gd", f"tools/{tool}.gd.uid"])
            names.append("addons/structures/derived_render/.gdignore")
        return names, dirty

    def prepare(self, export, layout=None, cleanup=None, aliases=None, limit=None):
        names, dirty = layout or self.layout(export)
        shared = set()
        if cleanup is not None:
            import _winapi
            self.folders, shared = aliases
            for folder in self.folders:
                dst = self.path / folder
                if directory_files(ROOT / folder) != self.folders[folder]:
                    raise ValueError(f"Shared folder changed before verification: {folder}")
                dst.parent.mkdir(parents=True, exist_ok=True)
                confined(dst.parent, self.path)
                _winapi.CreateJunction(str(ROOT / folder), str(dst))
                self.links[folder] = dst.lstat().st_ino
                cleanup.callback(unlink_folder, dst, self.path, self.links[folder])
        private_bytes = 0
        prepared = set()
        for name in names:
            src = ROOT/name
            dst = self.path/name
            if name not in shared and dst.parent not in prepared:
                dst.parent.mkdir(parents=True, exist_ok=True)
                confined(dst.parent, self.path)
                prepared.add(dst.parent)
            if name in shared:
                ordinary(src)
            else:
                data = None
                # Read only the indexed variant, including binary filters.
                if name in dirty:
                    data = git("cat-file", "--filters", ":./"+name)
                    if data.startswith(b"version https://git-lfs.github.com/spec/v1"):
                        raise ValueError(f"Unresolved staged asset {name}")
                private_bytes += len(data) if data is not None else ordinary(src).st_size
                if limit is not None and private_bytes > limit:
                    raise ValueError("Runtime input growth exceeded reservation")
                # Windows locks every hard link to a loaded DLL. Keep the
                # verification copy disposable while the game is running.
                if data is not None:
                    dst.write_bytes(data)
                elif (os.name == "nt" and src.suffix == ".dll") or (
                        export and (src.suffix in (".uid", ".import", ".cfg") or name == "project.godot")):
                    dst.write_bytes(src.read_bytes())
                else:
                    os.link(src, dst)
            info = dst.stat()
            self.size += info.st_size
            self.mounted[name] = (info.st_ino, info.st_size, info.st_mtime_ns)
            if export and (dst.suffix in (".uid", ".import", ".cfg") or name == "project.godot"):
                self.metadata[name] = dst.read_bytes()
        if not export:
            for name in ("extension_list.cfg", "global_script_class_cache.cfg", "uid_cache.bin"):
                dst = self.path/".godot"/name
                dst.parent.mkdir(exist_ok=True)
                dst.write_bytes((ROOT/".godot"/name).read_bytes())
            if cleanup is None:
                for src in (ROOT/".godot/imported").glob("*"):
                    if src.is_file():
                        dst = self.path/".godot/imported"/src.name
                        dst.parent.mkdir(exist_ok=True)
                        os.link(src, dst)
                        self.size += src.stat().st_size
        if self.size > 990*MIB:
            raise ValueError("Runtime mount exceeds planned footprint")
        self.verify()

    def verify(self):
        if tree() != self.tree:
            raise ValueError("Index changed during verification")
        for folder, members in self.folders.items():
            dst = self.path / folder
            if (not dst.is_junction() or dst.lstat().st_ino != self.links[folder]
                    or dst.resolve() != ROOT / folder or directory_files(ROOT / folder) != members):
                raise ValueError(f"Shared verification inputs changed: {folder}")
        for name, previous in self.mounted.items():
            info = (self.path/name).stat()
            if (info.st_ino, info.st_size, info.st_mtime_ns) == previous:
                continue
            # Godot rewrites sidecars as part of a fresh import. Compare
            # their actual contents (including UIDs and import settings).
            if name in self.metadata:
                before = self.metadata[name].replace(b"\r\n", b"\n")
                after = (self.path/name).read_bytes().replace(b"\r\n", b"\n")
                if before == after:
                    continue
                detail = [line for line in difflib.ndiff(before.decode().splitlines(), after.decode().splitlines())
                          if not line.startswith("  ")]
                raise ValueError(f"Editor metadata changed: {name} {str(detail)[:400]}")
            raise ValueError(f"Runtime input changed during verification: {name}")

    def native(self):
        return {str(p.relative_to(self.path)): hashlib.sha256(p.read_bytes()).hexdigest()
                for p in (self.path/"addons").glob("*/bin/*.dll")}


@contextmanager
def temporary_build(owner, mib):
    """Keep receipts in reports. Release only this operation's disposable build after shutdown."""
    with reserve(ROOT, owner=owner, report_bytes=4*MIB, scratch_bytes=mib*MIB) as op:
        path = ROOT/".build"/("verify_"+op.row["id"])
        ordinary_ancestors(path)
        path.mkdir(exist_ok=False)
        confined(path, ROOT/".build")
        try:
            yield path
        finally:
            # Never follow links or remove a source via a resolved target.
            for base, directories, files in os.walk(path, topdown=False, followlinks=False):
                current = confined(Path(base), path)
                for name in files:
                    ordinary(current/name)
                    # Windows scanners sometimes keep an input open briefly.
                    for retry in range(31):
                        try:
                            (current/name).unlink()
                            break
                        except PermissionError:
                            if retry == 30:
                                raise
                            time.sleep(.1)
                current.rmdir()
    if op.summary["pending"]:
        raise RuntimeError(op.summary)


@contextmanager
def staged_runtime():
    from runtime_slot import RuntimeSlot
    with RuntimeSlot(ROOT, exclusive=True), scan_session():
        candidate = tree()
        layout = Runtime.layout(False)
        mib = 1010
        aliases = None
        if os.name == "nt":
            # Like play_pushed, reference stable asset folders in place. Keep
            # scripts, DLLs, changes and the writable Godot metadata private.
            names, dirty = layout
            names.extend(p.relative_to(ROOT).as_posix() for p in (ROOT/".godot/imported").iterdir()
                         if p.is_file())
            aliases = asset_folders(names, dirty)
            _, shared = aliases
            amount = sum(int(git("cat-file", "-s", ":./"+n)) if n in dirty
                         else ordinary(ROOT/n).st_size for n in names if n not in shared)
            mib = (amount + MIB - 1) // MIB + 20
        with temporary_build("checks/indexed_runtime", mib) as path, ExitStack() as cleanup:
            runtime = Runtime(path)
            if runtime.tree != candidate:
                raise ValueError("Index changed during preparation")
            runtime.prepare(False, layout, cleanup if aliases else None, aliases, (mib - 20)*MIB)
            yield runtime
            runtime.verify()
