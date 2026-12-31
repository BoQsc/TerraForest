# SPDX-License-Identifier: 0BSD
"""Pinned, private generator, scene and paired bank checks. No player slot."""
import argparse
import datetime
import io
import json
import re
import sys
import time
import zipfile
from pathlib import Path
from yew_game import GenerationCPU, PRIOR, HOME, ROOT, NATIVE, M, lab, parse_args, ordinary_ancestors, digest
from cleanup_generation_copies import lease
from development_storage import admit
from storage_scan_session import scan_session
from run_godot_check import command_for, execute
from runtime_slot import RuntimeSlot, runtime_processes
from yew_review_storage import REPORTS, FIXTURES, FIXTURE_LIMIT, PLANS, VIEWS, STAMP, totals, limits, review_bytes

COMPILER = ROOT/".build/native/yew_banks"
OLD = ROOT/"reports/checks"/PRIOR
FILE = "region.trw"
SITE = "addons/addon_places/next/hollow_yew/"
PACK_INPUTS = [SITE+"site.gd", SITE+"landscape.gd", SITE+"ground.gdshaderinc",
               "addons/volumetric_terrain/terrain.gdshader"]
FIXTURE = HOME/"cb41154e3f0620bb713f"
# The old scripts must travel with the matching private ABI. Repacking the
# current checkout for an A run would silently measure the revised recipe.
PINNED_BINDINGS = "e3a7a59bdb0d0f31147b2f0a7325f732a454eb74750238dfbb5307900bd91f40"


class ReviewCost(GenerationCPU):
    """Match the normal lab's one-second GPU observations to frame windows."""
    def __init__(self, process, folder):
        from performance_lab import ClockSamples
        super().__init__(process,folder)
        self.clocks=ClockSamples(process,folder)

    def close(self):
        return {**super().close(),**self.clocks.close()}


def receipt(key,mode):
    if not re.fullmatch(STAMP,key):
        raise ValueError("Invalid run ID")
    p = REPORTS/key
    ordinary_ancestors(p)
    r = json.loads((p/"run.json").read_bytes())
    if not r["result"]["passed"] or r["mode"] not in (mode if isinstance(mode,tuple) else (mode,)) or not r["result"]["private_desktop"]:
        raise ValueError("Unexpected or failed receipt")
    return r


def checked_build(build):
    if not re.fullmatch("[0-9a-f]{20}",build):
        raise ValueError("Need a content-addressed private build")
    item = COMPILER/(build+".json")
    ordinary_ancestors(item)
    record = json.loads(item.read_bytes())
    files = {}
    for name in ("world_runtime","volumetric_terrain"):
        entry = record["files"][name]
        dll = ROOT/entry["path"]
        ordinary_ancestors(dll)
        if dll.parent != COMPILER/name or digest(dll)!=entry["sha256"]:
            raise ValueError("Private library identity mismatch")
        files[name] = dll
    return files


def same_grader(old,new):
    # A render-only build can use a pinned terrain archive. Require the exact
    # terrain DLL and every native source except the independent foliage unit.
    def signature(key):
        files=checked_build(key)
        info=json.loads((COMPILER/(key+".json")).read_bytes())
        sources=dict(info["sources"])
        del sources[str(Path("addons/world_runtime/native/place_grounds.cpp"))]
        return digest(files["volumetric_terrain"]),sources
    return signature(old)==signature(new)


def make_bundle(build, previous="", verge="", *, request=None):
    inputs = []
    if not build:
        other = receipt(previous,"original")
        bundle = FIXTURES/previous/"bindings.zip"
        ordinary_ancestors(bundle)
        if digest(bundle)!=other["bindings"] or other["bindings"]!=PINNED_BINDINGS:
            raise ValueError("Changed baseline")
        for name in (*NATIVE,"volumetric_terrain"):
            if name=="volumetric_terrain":
                library = ROOT/"addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll"
            else:
                library = FIXTURE/f"addons/{name}/bin/{name}.windows.template_debug.x86_64.dll"
            ordinary_ancestors(library)
            if digest(library)!=other["files"].get(str(library.relative_to(ROOT))):
                raise ValueError("Changed original library "+name)
            inputs.append(library)
        return bundle.read_bytes(),[bundle,*inputs]
    private = checked_build(build)
    prior = json.loads((OLD/"run.json").read_bytes())
    packed = io.BytesIO()
    with zipfile.ZipFile(packed,"w") as archive:
        for name in (*NATIVE,"volumetric_terrain"):
            base = "terrain_core" if name=="volumetric_terrain" else name
            tag = f"addons/{name}/{base}.gdextension"
            dll = "addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll" if name=="volumetric_terrain" else f"addons/{name}/bin/{name}.windows.template_debug.x86_64.dll"
            inputs.extend([ROOT/tag,ROOT/dll])
            if name in private:
                binary = private[name]
            else:
                binary = FIXTURE/dll
                if digest(binary)!=prior["files"][dll]:
                    raise ValueError("Unverified checkpoint DLL")
            inputs.append(binary)
            descriptor = (ROOT/tag).read_text().split("windows.release.")[0]
            if descriptor.count("res://"+dll)!=1:
                raise ValueError("Expected one debug target")
            descriptor = descriptor.replace("res://"+dll,"res://"+binary.relative_to(ROOT).as_posix())
            archive.writestr(zipfile.ZipInfo(tag),descriptor.encode())
        if verge:
            receipt(verge,"bankcost")
            data = json.loads((REPORTS/verge/"results.json").read_bytes())["verge"]
            source = REPORTS/verge/"verge.res"
            ordinary_ancestors(source)
            if data["count"]<=0 or digest(source)!=data["sha256"]:
                raise ValueError("Unverified planting sheet")
            inputs.append(source)
            archive.writestr(zipfile.ZipInfo(SITE+"planting.res"),source.read_bytes())
        if request:
            sys.path.insert(0,str(ROOT/"addons/addon_places/tools"))
            from review_pack import pack
            inputs.extend(pack(archive, request))
        for path in (() if request else PACK_INPUTS):
            source = ROOT/path
            inputs.append(source)
            data = source.read_bytes()
            if path==SITE+"site.gd":
                if data.count(b"const ENABLED = false")!=1:
                    raise ValueError("Normal activation must stay off")
                data=data.replace(b"const ENABLED = false",b"const ENABLED = true")
            archive.writestr(zipfile.ZipInfo(path),data)
    if packed.tell()>128*1024:
        raise ValueError("Oversized process overlay")
    return packed.getvalue(),inputs


def run(args):
    mode = args.mode
    render = mode in VIEWS
    revised = mode in ("places","survey","grade","after","measure","bankcost","expedition","fullgrade","walk","newroute")
    if args.verge and mode not in ("measure","after"):
        raise ValueError("A planting variant requires a site view")
    if mode in ("oldroute","newroute") and not args.world:
        raise ValueError("The travel test requires a populated fixture")
    if mode in ("measure","after","walk","newroute"):
        world = receipt(args.world,("grade","fullgrade"))
        if args.build and not same_grader(world["build"],args.build):
            raise ValueError("Use matching generated world and grading code")
        args.build = args.build or world["build"]
    elif args.world and mode in ("before","control","oldroute"):
        world = receipt(args.world,"fullbase")
        if world["bindings"]!=receipt(args.baseline,"original")["bindings"]:
            raise ValueError("Different baseline between generation and gameplay")
    elif args.world:
        raise ValueError("A world fixture requires a view")
    if mode=="newroute" and world["mode"]!="fullgrade":
        raise ValueError("The travel test requires a populated fixture")
    if not revised and not args.baseline:
        raise ValueError("Use a pinned original as the baseline")
    if bool(args.build)!=revised or (args.baseline and revised):
        raise ValueError("Specify a private build only for the revised grader")
    # Generic Places reviews publish in memory. They have no dependency
    # on a cemetery checkpoint, a gameplay archive or a particular prefab.
    if mode!="places":
        source = FIXTURE/"checkpoints"/PRIOR/FILE
        ordinary_ancestors(source)
        if digest(source)!=json.loads((OLD/"results.json").read_bytes())["file_sha256"]:
            raise ValueError("Original archive changed")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    report = REPORTS/stamp
    work = FIXTURES/stamp
    ordinary_ancestors(work)
    ordinary_ancestors(report)
    if args.finish:
        if mode not in ("measure","after","newroute") or args.verge:
            raise ValueError("A retained finish requires the same rendered expedition")
        retained = receipt(args.finish,"after")
        if (retained["world"],retained["build"])!=(args.world,args.build):
            raise ValueError("Earlier surface must use identical terrain and native code")
        packed = FIXTURES/args.finish/"bindings.zip"
        ordinary_ancestors(packed)
        if digest(packed)!=retained["bindings"]:
            raise ValueError("Retained overlay changed")
        # Use the complete earlier shader and script bundle. Its resource
        # and both private DLLs still have to match the verified build.
        checked_build(args.build)
        files = [packed]
        bundle = packed.read_bytes()
        for path,sha in retained["files"].items():
            if path.endswith((".dll",".res")):
                item=ROOT/path
                ordinary_ancestors(item)
                if digest(item)!=sha:
                    raise ValueError("Retained input changed "+path)
                files.append(item)
    else:
        bundle,files = make_bundle(args.build,args.baseline,args.verge,request=args.request)
    files.extend([ROOT/"tests/hollow_yew_banks.gd",ROOT/"tests/hollow_yew_game.gd",
                  ROOT/"addons/world_runtime/world_services.gd",ROOT/"addons/world_runtime/custom_world_plan.gd",
                  ROOT/"addons/world_ecosystem/woodland_mesh.gd",ROOT/"addons/world_ecosystem/ground_cover.gd",
                  ROOT/"demo/world.gd",ROOT/"demo/world.tscn",ROOT/"demo/controller.gd",
                  ROOT/"addons/volumetric_terrain/runtime_assets.gd"])
    library=ROOT/"addons/addon_places"
    files.extend(sorted((library/"runtime").glob("*.gd")))
    files.extend(sorted((library/"runtime").glob("*.gdshaderinc")))
    files.extend([library/"tools/admission.py",library/"tools/site_review.gd",library/"tools/route_capture.gd",library/"tools/recipes.py",library/"tools/author.py",library/"tools/covered.py",
                  ROOT/"addons/world_runtime/world_generation_plan.gd",
                  ROOT/"addons/world_runtime/generate_world_task.gd",ROOT/"addons/house_lights/catalog.gd",
                  ROOT/"addons/structures/shape_catalog.gd",ROOT/"tests/hollow_yew_native.gd"])
    extra = ["--yew-readonly","--banks="+mode,"--lab-exclusive-runtime","--lab-runtime-watch"]
    if mode!="places":
        files.extend([source,*[ROOT/(SITE+name) for name in ("site.tres","props.res","review.json","world.json","fixtures.gd")]])
    if revised:
        files.append(library/"tools/planting.gd")
    if revised and mode!="places":
        files.extend([library/"tools/compile_yew_planting.gd",ROOT/(SITE+"planting.gd"),ROOT/(SITE+"planting.res")])
    if mode in ("expedition","fullbase","fullgrade"):
        files.extend([ROOT/"addons/world_runtime/generate_world_task.gd",ROOT/"addons/world_runtime/world_recipe.gd"])
    if (render or mode=="walk") and args.world:
        new = FIXTURES/args.world/FILE
        ordinary_ancestors(new)
        if digest(new)!=world["archive"]:
            raise ValueError("Candidate checkpoint changed")
        files.append(new)
        extra.append("--bank-world="+args.world)
    if render:
        extra.append("--isolated-render")
    if args.headroom:
        if mode not in ("oldroute","newroute"):
            raise ValueError("Headroom is a second pass over a populated return trip")
        extra.insert(-1, "--bank-headroom")
    if args.pairs:
        if mode!="after" or not args.world or not re.fullmatch(r"[a-z_]{1,40}(,[a-z_]{1,40}){0,2}",args.pairs):
            raise ValueError("Select one to three matched cameras from a populated review")
        extra.insert(-1, "--bank-pairs="+args.pairs)
    if mode=="after":
        prior=receipt(args.before,"before")
        if args.pairs and ("street" not in prior["photos"] or not set(args.pairs.split(",")) <= prior["photos"].keys()):
            raise ValueError("Missing selected reference views")
        if bool(prior["world"])!=(world["mode"]=="fullgrade"):
            raise ValueError("Both pictures must use the same structure coverage")
        for label,record in prior["photos"].items():
            path = REPORTS/args.before/(label+".jpg")
            if digest(path)!=record or not re.fullmatch("[a-z_]+",label):
                raise ValueError("Comparison input differs from capture")
            files.append(path)
    engine = parse_args([])[0].godot
    cmd,_ = command_for(engine,"hollow_yew_banks",report,extra,headless=not render)
    if render:
        cmd[cmd.index("--fullscreen")]="--windowed"
    size = review_bytes(cmd)
    if not size:
        raise ValueError("Invalid launch options")
    forecast = (50*M if mode in ("fullbase","fullgrade") else 42*M if mode=="grade" else 8*M if mode=="expedition" else 0)+256*1024
    if mode in ("original","survey"):
        forecast+=2*M  # exact regional command stream for the in-memory meter
    gate = admit(ROOT,report_bytes=size,scratch_bytes=forecast,world_bytes=0,limits=limits())
    report.mkdir(parents=True)
    work.mkdir(parents=True)
    lab.immutable(report/".retain",b"Preserve Hollow Yew bank comparisons until performance and visual review.")
    lab.immutable(work/"owner.json",json.dumps({"owner":stamp,"family":"hollow_yew_banks","retain":"integration review"}).encode())
    lab.immutable(work/"bindings.zip",bundle)
    if mode=="after":
        lab.immutable(work/"before.txt",args.before.encode())
    files.append(work/"bindings.zip")
    hashes = {str(f.relative_to(ROOT)):digest(f) for f in files}
    print("Banks",mode,stamp,flush=True)
    banner = "HOLLOW YEW GAME PASS" if render or mode=="walk" else "HOLLOW YEW BANK PLAN PASS"
    result = execute(cmd,report,540,banner,isolated_render=render,process_observer=ReviewCost if render else GenerationCPU)
    changed = [name for name,value in hashes.items() if digest(ROOT/name)!=value]
    result["passed"] = bool(result["passed"] and result.get("private_desktop") and not changed)
    result["changed"] = changed
    archive = ""
    photos = {p.stem:digest(p) for p in report.glob("*.jpg")}
    if mode in ("grade","fullbase","fullgrade") and result["passed"]:
        archive = digest(work/FILE)
        result["passed"] = archive == json.loads((report/"results.json").read_bytes())["file_sha256"]
    if mode in ("expedition","fullbase","fullgrade") and result["passed"]:
        console=(report/"console.log").read_text(encoding="utf-8",errors="replace")
        data=json.loads((work/"building_generation.json").read_bytes())
        edits = 6398 if mode=="fullbase" else 6399
        result["passed"] = (f"WORLD_GENERATED failures=0 buildings=53 edits={edits}" in console and data["ok"]
                            and (data["buildings"],data["cells"],data["checks"][-1].get("soil_cover"))==(51,84573,2640))
        result["preparation"]={p.relative_to(work).as_posix():digest(p) for p in work.rglob("*") if p.is_file()}
    if mode in ("original","survey") and result["passed"]:
        trace = work/"regional.bin"
        ordinary_ancestors(trace)
        result["regional"] = digest(trace)
        result["passed"] = result["regional"] == json.loads((report/"results.json").read_bytes())["regional"]
    if args.headroom and result["passed"]:
        motion = json.loads((report/"results.json").read_bytes())["motion"]
        timeline = report/"route.deflate"
        result["passed"] = motion["sha256"] == digest(timeline) and motion["packed"] == timeline.stat().st_size
        result["motion_sha256"] = motion["sha256"]
    if args.pairs:
        selected = set(args.pairs.split(","))
        result["passed"] = result["passed"] and set(photos)==selected|{x+"_pair" for x in selected}
    sizes = totals()
    result["passed"] = result["passed"] and sizes[0]+192*1024<=48*M and sizes[1]<=FIXTURE_LIMIT
    proof = dict(utc=stamp,mode=mode,command=cmd,build=args.build,original="" if args.request else PRIOR,world=args.world,places=args.request,
                 admission=gate,bindings=digest(work/"bindings.zip"),archive=archive,engine=digest(Path(engine)),
                 photos=photos,before=args.before,pairs=args.pairs.split(",") if args.pairs else [],verge=args.verge,finish=args.finish,
                 files=hashes,used_before_receipt=sizes,result=result)
    # Keep every resource sample. Dual route receipts omit indentation.
    data = json.dumps(proof,separators=(",",":")) if args.headroom else json.dumps(proof,indent=2)
    lab.immutable(report/"run.json",data.encode())
    print("PASS" if result["passed"] else "FAIL",stamp,sizes,result.get("diagnostics",[])[:1],changed[:2])
    return int(not result["passed"])


def main(argv=None, *, request=None):
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=[*PLANS,*VIEWS])
    parser.add_argument("--baseline",default="")
    parser.add_argument("--build",default="")
    parser.add_argument("--world",default="")
    parser.add_argument("--before",default="")
    parser.add_argument("--verge",default="")
    parser.add_argument("--pairs",default="",help="Only store selected after pairs, e.g. street,district. All cameras are measured.")
    parser.add_argument("--headroom",action="store_true",help="Repeat the same four laps uncapped after the gameplay test")
    parser.add_argument("--finish",default="",help="Reuse the process overlay of an earlier matched after run")
    args = parser.parse_args(argv)
    if args.mode=="places" and request is None:
        sys.path.insert(0,str(ROOT/"addons/addon_places/tools"))
        from review_pack import select
        request=select(["place.next.hollow_yew"],1703,35,True)
    if request and args.mode!="places":
        raise ValueError("A Place selection requires the headless authoring check")
    args.request=request
    # The cooperative profile lock blocks new launches, but a job that
    # already started may still be running. Never stop that job or count
    # its cost as part of this comparison. The inner runner monitors overlap.
    with RuntimeSlot(ROOT,exclusive=True):
        start=time.monotonic()
        while runtime_processes():
            if time.monotonic()-start>300:
                raise RuntimeError("Profiling machine still busy")
            time.sleep(.5)
        with scan_session(),lease(ROOT/"reports/yew_bank_review"):
            return run(args)


if __name__=="__main__":
    raise SystemExit(main())
