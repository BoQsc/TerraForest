# SPDX-License-Identifier: 0BSD
"""Run the staged Windows game and its Last World path with an existing read-only save."""
import argparse
import contextlib
import datetime
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess

from build_native import build_lease
import check_experience
import godot_process
from retained_artifacts import digest
import run_godot_check as runner
from runtime_slot import RuntimeSlot
from staged_runtime import MIB, ROOT, Runtime, temporary_build, git


def prepare(engine, root, folder, name, args, env=None):
    log = folder/(name+".log")
    command = [str(engine), "--headless", "--path", str(root), "--log-file",
               str(folder/(name+".engine.log")), *args]
    with log.open("wb") as stream, godot_process.start(command, cwd=root, stdout=stream, env=env,
                                                       stderr=subprocess.STDOUT) as child:
        if os.name == "nt" and not child.private_desktop:
            raise RuntimeError("Export requires a private desktop")
        status = child.wait(300)
    content = log.read_text(encoding="utf-8", errors="replace")
    if status or "ERROR:" in content:
        raise RuntimeError(f"{name} failed, see {log}")
    return content


def build(dist, folder, record):
    # Match the project's Windows release template. An adjacent Steam
    # tools binary can be newer than the installed release engine.
    engine = ROOT/"TerraForest.exe"
    record["exporter_sha256"] = digest(engine)
    pack = dist.path/"TerraForest.pck"
    dist.drivers = {"player_view_compare": "--survivor-world-check",
                    "player_view_selection": "--survivor-selection-check"}
    manifest = folder/"drivers.json"
    manifest.write_text(json.dumps(["res://tests/"+key+".gd" for key in dist.drivers]))
    env = dict(os.environ, TERRAFOREST_PERFORMANCE_PACK=str(pack),
               TERRAFOREST_PERFORMANCE_FILES=str(manifest))
    with temporary_build("checks/survivor_export_inputs", 1030) as path:
        source = Runtime(path)
        source.prepare(True)
        with build_lease():
            prepare(engine, path, folder, "import", ["--import"])
            prepare(engine, path, folder, "bake", ["--script", "res://tools/ensure_render_bake.gd"])
            log = prepare(engine, path, folder, "export", ["--export-pack", "Windows Desktop", str(pack)], env)
            if "PERFORMANCE_RELEASE_MAIN_SCENE" not in log or "PERFORMANCE_RELEASE_HARNESS_FILES 2" not in log:
                raise RuntimeError("The release test entry or test drivers were not included")
        source.verify()
        if not pack.is_file() or not 0 < pack.stat().st_size <= 843*MIB:
            raise ValueError("Invalid or oversized export")
        shutil.copyfile(ROOT/"dist/TerraForest.exe", dist.path/"TerraForest.exe")
        for library in source.native():
            target = dist.path/library
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path/library, target)
        if not dist.native() or dist.native() != check_experience.native_hashes(True):
            raise ValueError("Mismatched export libraries")
        for name in ("addons/structures/MESHOPTIMIZER_LICENSE.txt", "assets/branding/GODOT_LOGO_LICENSE.txt"):
            (dist.path/name).parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path/name, dist.path/name)
        record.update(pack_sha256=digest(pack), size=pack.stat().st_size,
                      native_sha256=dist.native(), engine_sha256=digest(dist.path/"TerraForest.exe"))


def replay(dist, script, marker, flags, expected, rendered=True):
    name = "tests/"+script+".gd"
    if git("diff", "--name-only", "--", name):
        raise ValueError("Stage the current test driver before qualifying the export")
    stream = io.StringIO()
    with contextlib.redirect_stdout(stream):
        result = runner.main([script, "--executable", "--isolated-render" if rendered else "--headless",
                              "--timeout", "275", "--require", marker, "--", "--lab-exclusive-runtime",
                              *flags], distribution=dist)
    print(stream.getvalue().strip().splitlines()[-1], flush=True)
    folder = Path(stream.getvalue().strip().splitlines()[-1].split(" ", 1)[1])
    row = json.loads((folder/"run.json").read_bytes())
    log = (folder/"console.log").read_text(encoding="utf-8", errors="replace")
    if not row["result"].get("private_desktop") or not row["executable"]:
        raise RuntimeError(f"Release isolation failed, see {folder}")
    passed = (not result and all(text in log for text in expected)
              and not any(line.startswith(("FAIL ", "ERROR:", "SCRIPT ERROR:")) for line in log.splitlines()))
    return dict(receipt=folder.name, passed=passed)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("slot", help="Existing local save to replay without writes")
    slot = parser.parse_args().slot
    if not re.fullmatch(r"[a-zA-Z_]\w{0,47}", slot, re.ASCII):
        parser.error("Expected an existing save slot")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    with RuntimeSlot(ROOT, exclusive=True), temporary_build("checks/survivor_export", 1010) as path:
        dist = Runtime(path)
        folder = ROOT/"reports/checks"/stamp
        folder.mkdir(exist_ok=False)
        print(folder, flush=True)
        record = dict(index_tree=dist.tree, passed=False, checks={},
                      lifecycle="One temporary Windows export shared by every route and released after shutdown")
        try:
            build(dist, folder, record)
            print("PACK", record["size"], record["pack_sha256"], flush=True)
            record["checks"]["selection"] = replay(dist, "player_view_selection", "VIEW_SELECTION failures=0",
                [], ["PASS Last World Survivor first-person contacts, support grip and recovery"], False)
            for route in ("game", "resume"):
                args = ["--compare-slot="+slot, "--player-world", "--view-review"]
                required = ["VIEW_ACTIVE lab", "PASS Gameplay Survivor first-person actions and contacts"]
                if route == "resume":
                    args.append("--continue-last")
                    required.append("PASS Last World opened playable snapshot "+slot)
                record["checks"][route] = replay(dist, "player_view_compare", "VIEW_COMPARE failures=0",
                                                  args, required)
            failed = [route for route, row in record["checks"].items() if not row["passed"]]
            if failed:
                raise RuntimeError(f"Export failed {failed}, see {folder}")
            record["passed"] = True
        finally:
            (folder/"export.json").write_text(json.dumps(record, indent=2)+"\n", encoding="utf-8")


if __name__ == "__main__":
    main()
