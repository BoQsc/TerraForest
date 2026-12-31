# SPDX-License-Identifier: 0BSD
"""Check the cemetery with the pinned block trial, never the main project."""
import argparse
import datetime
import json
from pathlib import Path
import build as lab
import churchyard
from development_storage import ROOT, admit
from retained_artifacts import ordinary_ancestors
from run import parse_args
from run_godot_check import command_for, execute, cemetery_review_bytes, loading_experiment_limits

PROJECT = lab.BASE / "fixtures/339bf5349a9129850458"
SCRIPT = ROOT / "tests/cemetery_review.gd"


def verify_project():
    ordinary_ancestors(PROJECT)
    record = json.loads(PROJECT.with_suffix(".json").read_bytes())
    if record["build"] != "da0ca3575b2da3889ade":
        raise ValueError("Requires the reviewed experimental DLLs")
    for path, digest in record["files"].items():
        if lab.native.digest(PROJECT / path) != digest:
            raise ValueError("Altered trial file " + path)
    if churchyard.ASSET.read_bytes() != churchyard.prefab():
        raise ValueError("The authored prefab and source disagree")
    return {"build":record["build"], "fixture":PROJECT.name, "script":lab.native.digest(SCRIPT),
            "prefab":lab.native.digest(churchyard.ASSET), "files":record["files"]}


def run(render):
    record = verify_project()
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = ROOT / "reports/checks" / stamp
    engine = parse_args([])[0].godot
    cmd, _ = command_for(engine, "cemetery_review", folder, [], headless=not render)
    cmd[cmd.index("--path")+1] = str(PROJECT)
    cmd[cmd.index("--script")+1] = str(SCRIPT)
    if render:
        cmd[cmd.index("--fullscreen")] = "--windowed"
        cmd.append("--isolated-render")
    size = cemetery_review_bytes(cmd)
    if not size:
        raise ValueError("Invalid trial launch")
    gate = admit(ROOT, report_bytes=size, scratch_bytes=0, world_bytes=0, limits=loading_experiment_limits(cmd))
    folder.mkdir(parents=True)
    (folder/".retain").write_text("Cemetery design review. Retain comparisons through decision.\n")
    print("Cemetery review", stamp, flush=True)
    result = execute(cmd, folder, 150, "CEMETERY PASS", isolated_render=render)
    valid = verify_project() == record and (folder/"results.json").is_file()
    if valid:
        data = json.loads((folder/"results.json").read_bytes())
        valid = not data["failures"] and len(data["views"]) == (6 if render else 0)
        for label, view in data["views"].items():
            valid = valid and lab.native.digest(folder/(label+".jpg")) == view["jpeg"]
    result["passed"] = bool(result["passed"] and result.get("private_desktop") and valid)
    record.update(utc=stamp, command=cmd, engine=lab.native.digest(Path(engine)), admission=gate,
                  verified=valid, result=result)
    lab.immutable(folder/"run.json", json.dumps(record,indent=2).encode())
    print("PASS" if result["passed"] else "FAIL", stamp, result.get("diagnostics",[])[:2])
    return result["passed"]


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--isolated-render",action="store_true")
    mode.add_argument("--headless",action="store_true")
    raise SystemExit(0 if run(parser.parse_args().isolated_render) else 1)
