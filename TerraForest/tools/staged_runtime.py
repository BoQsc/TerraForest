# SPDX-License-Identifier: 0BSD
"""Short-lived Godot runtime inputs for a partial commit in a busy checkout."""
from contextlib import contextmanager
import hashlib
import difflib
import os
from pathlib import Path
import subprocess
import time

from retained_artifacts import confined, ordinary, ordinary_ancestors
from storage_operations import reserve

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


class Runtime:
    def __init__(self, path):
        self.path = path
        self.tree = tree()
        self.mounted = {}
        self.metadata = {}
        self.size = 0

    def prepare(self, export):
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
        for name in names:
            src = ROOT/name
            dst = self.path/name
            dst.parent.mkdir(parents=True, exist_ok=True)
            if name in dirty:
                # Read only the indexed variant, including binary filters.
                data = git("cat-file", "--filters", ":./"+name)
                if data.startswith(b"version https://git-lfs.github.com/spec/v1"):
                    raise ValueError(f"Unresolved staged asset {name}")
                dst.write_bytes(data)
            else:
                ordinary(src)
                # Windows locks every hard link to a loaded DLL. Keep the
                # verification copy disposable while the game is running.
                if (os.name == "nt" and src.suffix == ".dll") or (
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
    with RuntimeSlot(ROOT, exclusive=True), temporary_build("checks/indexed_runtime", 1010) as path:
        runtime = Runtime(path)
        runtime.prepare(False)
        yield runtime
        runtime.verify()
