# SPDX-License-Identifier: 0BSD
"""Play the locally recorded origin/master without rebuilding or replacing local trials.

Windows only. Share unchanged directories and files. Materialize only differing
runtime blobs from the existing Git object store for the lifetime of the game.
"""
import argparse
from contextlib import contextmanager, ExitStack
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import subprocess

from cleanup_generation_copies import lease
from development_storage import admit
from runtime_slot import RuntimeSlot

ROOT = Path(__file__).resolve().parents[1]
RUNTIME = ("project.godot", "addons", "assets", "authoring", "demo", "mods", "vehicle_demo",
           "tools/compile_render_bake.gd", "tools/compile_render_bake.gd.uid")
CHECKS = {"build_stamp": "BUILD_STAMP_PASS", "server_directory": "SERVER_DIRECTORY failures=0"}
VIEW = ROOT / ".build" / "pushed_play"
RECEIPT = VIEW.with_suffix(".json")
ENGINE = ROOT / "TerraForest.exe"


def git(*args):
    return subprocess.check_output(["git", "--no-optional-locks", *args], cwd=ROOT)


def changes(revision, inputs):
    tracked = git("diff", "--relative", "--name-only", "--no-renames", "-z", revision, "--", *inputs)
    extra = git("ls-files", "--others", "--exclude-standard", "-z", "--", *inputs)
    return {Path(name.decode()) for name in (tracked + extra).split(b"\0") if name}


def plan(revision, dirty, inputs):
    # Split only directories that need a different entry. A local addition
    # is omitted, a local deletion gets its committed bytes back in the view.
    split = {parent for path in dirty for parent in path.parents}
    split.add(Path("."))
    entries = {}
    verify = {}
    tree = git("ls-tree", "--full-tree", "-rlz", revision + ":TerraForest", "--", *inputs)
    for row in tree.split(b"\0"):
        if not row:
            continue
        meta, name = row.split(b"\t", 1)
        path = Path(name.decode())
        if path.anchor or ".." in path.parts:
            raise ValueError("Invalid project path")
        mode, kind, oid, size = meta.decode().split()
        if kind != "blob" or mode not in ("100644", "100755"):
            raise ValueError(f"Unsupported game input {path}")
        if path.suffix in (".gd", ".gdextension", ".dll", ".godot"):
            verify[path] = oid
        # Native source is never compiled or executed by this launcher.
        if "native" in path.parts[:-1] and path.suffix in (".cpp", ".hpp", ".h", ".c"):
            continue
        member = path
        while member.parent not in split:
            member = member.parent
        if member != path:
            entries[member] = ("junction", 0, "")
            continue
        entries[path] = ("blob" if path in dirty else "link", int(size), oid)
    if Path("project.godot") not in entries:
        raise ValueError("The selected commit has no TerraForest project")
    return entries, verify


def verify_runtime(root, expected):
    extensions = {"res://" + p.as_posix() for p in expected if p.suffix == ".gdextension"}
    configured = (root / ".godot/extension_list.cfg").read_text(encoding="utf-8").splitlines()
    if not extensions or sorted(extensions) != sorted(configured):
        raise OSError("Godot's extension list differs from the pushed project. Prepare the checkout with Worlds.cmd.")
    for path, oid in expected.items():
        data = (root / path).read_bytes()
        # Compare actual file bytes to Git blob IDs, including line endings.
        digest = hashlib.new("sha1" if len(oid) == 40 else "sha256", usedforsecurity=False)
        digest.update(b"blob %d\0" % len(data))
        digest.update(data)
        if digest.hexdigest() != oid:
            raise OSError(f"{path} changed during preparation. Retry the launch.")
    return len(expected)


def remove_owned(path, identity, junction):
    if path.parent.resolve() != path.parent or not path.is_relative_to(VIEW):
        raise OSError(f"Project view path changed, retained {path}")
    if path.lstat().st_ino != identity or path.is_junction() != junction:
        raise OSError(f"Project view entry changed, retained {path}")
    if junction:
        path.rmdir()  # Remove only this directory entry. Never recurse into its target.
    else:
        path.unlink()


@contextmanager
def game_view(check=False):
    import _winapi
    revision = git("rev-parse", "--verify", "refs/remotes/origin/master^{commit}").decode().strip()
    print(f"Preparing multiplayer from origin/master {revision[:12]}. Keep this window open while playing.", flush=True)
    top = git("ls-tree", "--full-tree", "--name-only", "-z", revision + ":TerraForest")
    inputs = (*RUNTIME, *(p.decode() for p in top.split(b"\0") if p.endswith((b".png", b".png.import"))))
    dirty = changes(revision, inputs)
    entries, expected = plan(revision, dirty, inputs)
    entries[Path(".godot")] = ("junction", 0, "")
    if check:
        entries[Path("tests")] = ("junction", 0, "")
    if not (ROOT / ".godot/extension_list.cfg").is_file() or not ENGINE.is_file():
        raise OSError("Prepare this checkout with Worlds.cmd first.")
    size = sum(item[1] for item in entries.values())
    if size > 32 * 2**20:
        raise OSError("Runtime changes exceed the 32 MiB small override limit.")
    admit(ROOT, scratch_bytes=size + 1024 * 1024, report_bytes=0, world_bytes=0)
    VIEW.parent.mkdir(exist_ok=True)
    if VIEW.parent.resolve() != VIEW.parent or RECEIPT.is_symlink():
        raise OSError("Expected an ordinary project scratch directory")
    with lease(VIEW), ExitStack() as cleanup:
        if VIEW.exists():
            raise OSError(f"An earlier game view remains at {VIEW}. Its files have been left intact.")
        VIEW.mkdir()
        cleanup.callback(VIEW.rmdir)
        receipt = {"revision": revision, "working_overrides": {}, "launcher": os.getpid(),
                   "path": str(VIEW), "planned_bytes": size + 1024 * 1024}
        for member, (kind, length, oid) in entries.items():
            path = VIEW / member
            source = ROOT / member
            for parent in reversed(member.parents):
                folder = VIEW / parent
                if not folder.exists():
                    folder.mkdir()
                    cleanup.callback(folder.rmdir)
                elif folder.resolve() != folder:
                    raise OSError(f"Unexpected link inside the project view at {parent}")
            if kind == "blob":
                data = git("cat-file", "blob", oid)
                if len(data) != length:
                    raise OSError(f"Unexpected blob size for {member}")
                with path.open("xb") as output:
                    output.write(data)
                receipt["working_overrides"][member.as_posix()] = hashlib.sha256(data).hexdigest()
            elif kind == "junction":
                if not source.is_dir() or source.resolve() != source:
                    raise OSError(f"Missing or linked project folder {member}")
                _winapi.CreateJunction(str(source), str(path))
            else:
                if not source.is_file() or source.resolve() != source:
                    raise OSError(f"Missing or linked project file {member}")
                os.link(source, path)
            cleanup.callback(remove_owned, path, path.lstat().st_ino, kind == "junction")
        receipt["verified_files"] = verify_runtime(VIEW, expected)
        if dirty != changes(revision, inputs):
            raise OSError("Game files changed during preparation. Retry the launch.")
        RECEIPT.write_text(json.dumps(receipt, indent=2), encoding="utf-8")
        print(f"Multiplayer · origin/master {revision[:12]} · {receipt['verified_files']} files verified", flush=True)
        for name in receipt["working_overrides"]:
            print("Using pushed version of", name, flush=True)
        try:
            yield receipt
        finally:
            cleanup.close()
            receipt["released"] = True
            RECEIPT.write_text(json.dumps(receipt, indent=2), encoding="utf-8")


def check_game(test, receipt):
    from run_godot_check import command_for, execute, planned_report_bytes
    from maintain_homestead_captures import maintain
    stamp = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = ROOT / "reports/checks" / stamp
    command, _ = command_for(ENGINE, test, folder, [])
    command[command.index("--path") + 1] = str(VIEW)
    admit(ROOT, report_bytes=planned_report_bytes(command), world_bytes=0)
    folder.mkdir(parents=True)
    record = dict(command=command, utc=stamp, pushed=receipt, headless=True)
    record["result"] = execute(command, folder, 90, CHECKS[test])
    (folder / "run.json").write_text(json.dumps(record, indent=2), encoding="utf-8")
    print("Check receipt", folder, flush=True)
    try:
        maintain(apply=True, only_family=test)
    except OSError as error:
        print("Retention pending", error)
    if not record["result"]["passed"]:
        raise RuntimeError(f"Check failed. See {folder}")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify launch hashes and local ENet admission without opening a world")
    args = parser.parse_args()
    with game_view(args.check) as receipt:
        if args.check:
            for test in CHECKS:
                check_game(test, receipt)
            return 0
        command = [str(ENGINE), "--path", str(VIEW), "res://demo/worlds.tscn"]
        with RuntimeSlot(ROOT) as slot:
            process = slot.launch(lambda: subprocess.Popen(command, cwd=ROOT))
        receipt["pid"] = process.pid
        try:
            RECEIPT.write_text(json.dumps(receipt, indent=2), encoding="utf-8")
        except OSError as error:
            print("Could not update the launch receipt", error)
        while True:
            try:
                return process.wait()
            except KeyboardInterrupt:
                print("Close TerraForest first. The multiplayer files are still in use.")


if __name__ == "__main__":
    raise SystemExit(main())
