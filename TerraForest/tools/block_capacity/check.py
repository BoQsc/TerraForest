# SPDX-License-Identifier: 0BSD
"""Run the same immutable Godot fixture with the installed or trial DLLs."""
import argparse
import datetime
import json
from pathlib import Path
import sys
import build as lab
from development_storage import admit, ROOT
from retained_artifacts import ordinary_ancestors
from run import parse_args
from run_godot_check import command_for, execute, block_capacity_bytes

SCRIPT = ROOT/"tests/block_capacity.gd"


def inputs(key):
    files = {"project.godot": b'config_version=5\n[application]\nconfig/name="TerraForest isolated block capacity"\n[rendering]\ntextures/default_filters/use_nearest_mipmap_filter=false\n'}
    entry = []
    variant = key != "baseline"
    if variant:
        if len(key)!=20 or any(c not in "0123456789abcdef" for c in key):
            raise ValueError("Expected a native trial hash")
        build = lab.BASE/"builds"/key
        receipt = json.loads((build/"receipt.json").read_bytes())
        if receipt["key"]!=key:
            raise ValueError("Trial identity mismatch")
    for addon in lab.ADDONS:
        folder = ROOT/"addons"/addon
        descriptor = folder/(addon+".gdextension")
        dll = folder/"bin"/f"{addon}.windows.{lab.TARGET}.x86_64.dll"
        source = dll
        if variant:
            source = (lab.CACHE/key if receipt.get("compiler_cache") else build)/(addon+".dll")
        data = source.read_bytes()
        if variant and (lab.sha(data)!=receipt["dlls"][addon] or lab.native.digest(dll)!=receipt["originals"][addon]):
            raise ValueError("Mismatched extension or baseline")
        files[dll.relative_to(ROOT).as_posix()] = data
        files[descriptor.relative_to(ROOT).as_posix()] = descriptor.read_bytes()
        entry.append("res://"+descriptor.relative_to(ROOT).as_posix())
    files[".godot/extension_list.cfg"] = ("\n".join(entry)+"\n").encode()
    assets = ROOT/"addons/structures"
    for file in [*sorted((assets/"prefabs").glob("expansion_*_e2.tres")),
                 *sorted((assets/"textures/arrays").glob("*.res")),
                 assets/"textures/town_and_yard/surfaces.res"]:
        files[file.relative_to(ROOT).as_posix()] = file.read_bytes()
    return files


def run(key, engine, render):
    ordinary_ancestors(lab.BASE)
    files = inputs(key)
    manifest = {p:lab.sha(data) for p,data in files.items()}
    fid = lab.sha(json.dumps(manifest,sort_keys=True).encode())[:20]
    project = lab.BASE/"fixtures"/fid
    ordinary_ancestors(project)
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = ROOT/"reports/checks"/stamp
    command,_ = command_for(engine, "block_capacity", folder, [], headless=not render)
    command[command.index("--path")+1] = str(project)
    command[command.index("--script")+1] = str(SCRIPT)
    if render:
        command[command.index("--fullscreen")] = "--windowed"
        command.append("--isolated-render")
    planned = block_capacity_bytes(command)
    if not planned:
        raise ValueError("Invalid trial launch")
    ownership = project.parent/(fid+".json")
    ready = [f for f in project.parent.glob("*.json") if not (f.with_suffix("")/"RETAIN_READY").is_file()]
    if not ownership.exists() and len(ready)>=2:
        raise ValueError("Ready fixture limit reached")
    scratch = 2*lab.MIB + sum(len(b) for name,b in files.items() if not (project/name).is_file())
    gate = admit(ROOT, report_bytes=planned, scratch_bytes=scratch, world_bytes=0, limits=lab.CEILING)
    for name,data in files.items():
        lab.immutable(project/name,data)
    lab.immutable(ownership,json.dumps(dict(build=key, files=manifest),indent=2).encode())
    folder.mkdir(parents=True)
    (folder/".retain").write_text("Block capacity trial comparison, retain through review.\n")
    record = dict(utc=stamp, command=command, fixture=fid, build=key, admission=gate,
                  script=lab.native.digest(SCRIPT), engine=lab.native.digest(Path(engine)),
                  files=manifest)
    print("Fixture",fid,"report",stamp,flush=True)
    result = execute(command,folder,220,"CAPACITY PASS",isolated_render=render)
    valid = (record["script"]==lab.native.digest(SCRIPT) and all(
        lab.native.digest(project/name)==digest for name,digest in manifest.items()))
    if (folder/"results.json").exists():
        data = json.loads((folder/"results.json").read_bytes())
        valid = valid and data["trial"]==(key!="baseline") and not data["failures"]
    else:
        valid = False
    result["passed"] = bool(result["passed"] and result.get("private_desktop") and valid)
    record.update(result=result,verified=valid)
    lab.immutable(folder/"run.json",json.dumps(record,indent=2).encode())
    print("PASS" if result["passed"] else "FAIL",stamp,result.get("diagnostics",[])[:2])
    return result["passed"]


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("key",help="baseline or the immutable trial build hash")
    mode=parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--isolated-render",action="store_true")
    mode.add_argument("--headless",action="store_true")
    args=parser.parse_args()
    sys.exit(0 if run(args.key,parse_args([])[0].godot,args.isolated_render) else 1)
