# SPDX-License-Identifier: 0BSD
"""Receipt-owned fixture for native covered sites. Never uses the player's slot."""
import argparse
import datetime
import json
import re
from pathlib import Path
import build as lab
from yew_build import TARGET, ROOT, OUT, CEILING, M, digest, admit, ordinary_ancestors
from run import parse_args
from run_godot_check import command_for, execute, hollow_yew_bytes

HOME=lab.BASE/"hollow_yew"
INGREDIENTS=("structures/structures_world.gd","structures/material_startup.gd","structures/pack_render_mesh.gd",
             "structures/building_lod.gd","structures/render_bake.gd","presentation/fullscreen_policy.gd",
             "structures/foundation_check.gd","structures/terrain_contact.gd","volumetric_terrain/surface_tokens.gd")


def fixture(key):
    if len(key)!=20 or any(x not in "0123456789abcdef" for x in key):
        raise ValueError("Invalid native build identity")
    record=json.loads((OUT/(key+".json")).read_bytes())
    original=lab.BASE/"terrain/80067e135769fbfe1859"
    files={f:original/f for f in json.loads(original.with_suffix(".json").read_bytes())["files"] if f!="cemetery_review.gd"}
    for a,path in record["files"].items():
        src=ROOT/path
        if digest(src)!=src.with_suffix(".ok").read_text():raise ValueError(src)
        files[f"addons/{a}/bin/{a}.windows.{TARGET}.x86_64.dll"]=src
    for name in INGREDIENTS:
        files["addons/"+name]=ROOT/"addons"/name
    if key!="b83bad1a61f63709f94b":
        def dependency(name):
            if name in files:
                return
            src=ROOT/name
            if not src.is_file() or not src.resolve().is_relative_to(ROOT/"addons"):
                raise ValueError(name)
            files[name]=src
            if src.suffix==".gd":
                for dep in re.findall(r'res://(addons/[\w./-]+\.gd)"',src.read_text("utf8")):
                    dependency(dep)
        for name in ("world_runtime/world_generation_plan.gd","exploration/small_locations.poi.json",
                     "exploration/watchtower_w1.tres","tf_vehicles/vehicle_runtime.gdextension",
                     "tf_vehicles/bin/vehicle_runtime.windows.template_debug.x86_64.dll",
                     "volumetric_terrain/runtime_assets.gd","volumetric_terrain/terrain.gdshader",
                     "addon_places/next/hollow_yew/site.tres","addon_places/next/hollow_yew/props.res"):
            dependency("addons/"+name)
        dependency("addons/structures/props/world_art.gd")
        for spec in ("structures/props/*.res","structures/props/*.scn",
                     "structures/prefabs/*.tres","structures/mansion/*.tres","structures/grand_buildings/*.tres",
                     "structures/packs/*/pack.json","structures/packs/*/models/*.tres",
                     "volumetric_terrain/terrain_textures/*_albedo.trtex"):
            for path in sorted((ROOT/"addons").glob(spec)):
                dependency(path.relative_to(ROOT).as_posix())
        for asset in list(files.values()):
            if asset.suffix!=".tres":
                continue
            for path in re.findall(r'path="res://(addons/[\w./-]+\.png)"',asset.read_text("utf8")):
                if path in files:
                    continue
                dependency(path)
                dependency(path+".import")
                for imported in re.findall(r'path(?:\.\w+)?="res://(\.godot/imported/[\w.-]+\.ctex)"',
                                           files[path+".import"].read_text("utf8")):
                    files[imported]=ROOT/imported
    manifest={k:digest(f) for k,f in files.items()}
    fid=lab.sha(json.dumps(manifest,sort_keys=True).encode())[:20]
    path=HOME/fid
    ordinary_ancestors(path)
    owner=path.with_suffix(".json")
    if not owner.exists() and len([p for p in HOME.glob("*.json") if not (p.with_suffix("")/"RETAIN_READY").is_file()])>=2:
        raise ValueError("Two active fixtures already present")
    return path,owner,files,manifest


def run(key,action,prior):
    project,owner,files,manifest=fixture(key)
    # A separately hashed, append-only mine asset set for regional planning.
    # Only complete sets are eligible for a regional comparison.
    supplement={}
    if action in ("baseline","region","island","save","reopen","replay-view"):
        for path in sorted((ROOT/"addons/structures/prefabs").glob("*.res")):
            relative=path.relative_to(ROOT).as_posix()
            supplement[relative]=digest(path)
            files[relative]=path
    if action in ("save","reopen","replay-view"):
        for name in ("addons/tf_runtime/tf_runtime.gdextension","addons/tf_runtime/bin/tf_runtime.windows.template_debug.x86_64.dll"):
            files[name]=ROOT/name
            supplement[name]=digest(files[name])
    script={"replay-view":"hollow_yew_world","save":"hollow_yew_world","reopen":"hollow_yew_world","ordinary":"generation_buildings","legacy":"hollow_yew_bench"}.get(action,"hollow_yew_native")
    stamp=datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder=ROOT/"reports/checks"/stamp
    engine=parse_args([])[0].godot
    cmd,_=command_for(engine,script,folder,[],headless=action!="replay-view")
    cmd[cmd.index("--path")+1]=str(project)
    src=ROOT/"tests"/(script+".gd")
    cmd[cmd.index("--script")+1]=str(src)
    if action=="replay-view":
        cmd[cmd.index("--fullscreen")]="--windowed"
        cmd.append("--isolated-render")
    if action=="create":
        cmd.append("--create")
    elif action in ("baseline","region","island"):
        cmd.append("--"+action)
    elif action=="save":
        cmd.append("--save-yew")
    elif action in ("restore","legacy","reopen","replay-view"):
        if not prior or not re.fullmatch(r"[0-9]{8}T[0-9]{12}Z",prior):raise ValueError("Provide the original receipt")
        previous=ROOT/"reports/checks"/prior
        ordinary_ancestors(previous)
        old=json.loads((previous/"run.json").read_bytes())
        if not old["result"]["passed"] or not old["result"].get("private_desktop"):
            raise ValueError("Unverified checkpoint")
        if action in ("reopen","replay-view"):
            if old["fixture"]!=project.name or "--save-yew" not in old["command"]:
                raise ValueError("Mismatched regional archive")
            checkpoint=project/"checkpoints"/prior/"region.trw"
            ordinary_ancestors(checkpoint)
            if checkpoint.stat().st_size>118*M or digest(checkpoint)!=json.loads((previous/"results.json").read_bytes())["file_sha256"]:
                raise ValueError("Unexpected archive")
            cmd.append("--reopen-yew="+prior)
        elif action=="legacy":
            if "res://tests/hollow_yew_bench.gd" not in old["command"] or not (previous/"legacy.bin").is_file():
                raise ValueError("Missing installed-writer receipt")
            cmd.append("--legacy="+prior)
        elif old["fixture"]!=project.name or "--create" not in old["command"]:
            raise ValueError("Mismatched fixture")
        else:
            cmd.append("--restore="+prior)
    required="GENERATION_BUILDINGS checks=" if action=="ordinary" else "HOLLOW YEW PASS"
    size=hollow_yew_bytes(cmd)
    if not size:raise ValueError("Unexpected launch arguments")
    estimate=sum(p.stat().st_size for f,p in files.items() if not (project/f).exists()) + M
    # This temporary archive lives in the private fixture. Charge against
    # both world and scratch headroom. There is never a user:// slot.
    planned=120*M if action=="save" else 0
    gate=admit(ROOT,report_bytes=size,scratch_bytes=estimate+planned,world_bytes=planned,limits=CEILING)
    if action=="save":
        ordinary_ancestors(project/"checkpoints"/stamp)
        for ready in (project/"checkpoints").glob("*/region.trw"):
            if ready.stat().st_size>0:
                raise ValueError("Reopen the existing regional checkpoint by receipt")
        (project/"checkpoints"/stamp).mkdir(parents=True)
    for f,source in files.items():
        lab.immutable(project/f,source.read_bytes())
    lab.immutable(owner,json.dumps({"build":key,"files":manifest},indent=2).encode())
    if supplement:
        lab.immutable(project/("world_assets.json" if action in ("save","reopen","replay-view") else "mine_assets.json"),json.dumps(supplement,indent=2).encode())
        manifest.update(supplement)
    folder.mkdir(parents=True)
    (folder/".retain").write_text("Covered site validation through integration review. Retire by receipt.")
    print("Fixture",project.name,"receipt",stamp,flush=True)
    sources=[src,ROOT/"tests/hollow_yew_native.gd",ROOT/"tests/cemetery_review.gd",ROOT/"addons/addon_places/next/hollow_yew/site.tres",
             ROOT/"addons/addon_places/next/hollow_yew/site.gd",ROOT/"addons/addon_places/next/hollow_yew/props.res",
             ROOT/"addons/addon_places/next/hollow_yew/fixtures.gd"]
    script_hashes={str(p.relative_to(ROOT)):digest(p) for p in sources if p.is_file()}
    result=execute(cmd,folder,240 if supplement else 150,required,isolated_render=action=="replay-view")
    valid=all(digest(project/f)==h for f,h in manifest.items()) and all(digest(ROOT/p)==h for p,h in script_hashes.items())
    result["passed"]=bool(result["passed"] and result.get("private_desktop") and valid)
    receipt=dict(script_hashes=script_hashes,utc=stamp,command=cmd,engine=digest(Path(engine)),
                 fixture=project.name,files=manifest,admission=gate,result=result)
    lab.immutable(folder/"run.json",json.dumps(receipt,indent=2).encode())
    print("PASS" if result["passed"] else "FAIL",stamp,result.get("diagnostics",[])[:2])
    return result["passed"]


if __name__=="__main__":
    parser=argparse.ArgumentParser()
    parser.add_argument("key")
    parser.add_argument("action",choices=("ordinary","create","restore","survey","baseline","region","island","legacy","save","reopen","replay-view"))
    parser.add_argument("--prior")
    args=parser.parse_args()
    raise SystemExit(0 if run(args.key,args.action,args.prior) else 1)
