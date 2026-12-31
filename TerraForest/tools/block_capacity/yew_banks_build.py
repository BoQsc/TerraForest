# SPDX-License-Identifier: 0BSD
"""Private banks build. Reuse verified objects, never publish into addon bins."""
from concurrent.futures import ThreadPoolExecutor
import json
import os
from pathlib import Path
import time

from yew_build import TARGET, ROOT, CACHE, OUT as PRIOR, lab, bootstrap, build_lease, digest, run_logged, SHARED_HEADERS
from development_storage import admit, require_free_space
from retained_artifacts import ordinary_ancestors
from storage_scan_session import scan_session
from yew_review_storage import M, limits

OUT = ROOT / ".build/native/yew_banks"
ADDONS = ("world_runtime", "volumetric_terrain")


def verified(path):
    stamp = path.with_suffix(".ok")
    if not stamp.is_file():
        return False
    if not path.is_file() or digest(path) != stamp.read_text():
        raise ValueError(f"Stale compiler object {path}")
    return True


def source_paths(addon):
    src = ROOT/"addons"/addon/"native"
    heads = sorted([*src.rglob("*.hpp"),*src.rglob("*.h"),*(ROOT/"addons"/h for h in SHARED_HEADERS[addon])])
    units = [p for p in sorted(src.glob("*.cpp"))
             if not (addon == "volumetric_terrain" and p.name == "godot_bridge.cpp")]
    return heads, units


def matched_build(key=None):
    """Reuse only unambiguous receipts for exactly this native source set."""
    from yew_banks import checked_build
    sources = {str(path.relative_to(ROOT)): digest(path)
               for addon in ADDONS for group in source_paths(addon) for path in group}
    candidates = []
    ordinary_ancestors(OUT)
    for path in sorted(OUT.glob("*.json")):
        if key is not None and path.stem != key:
            continue
        ordinary_ancestors(path)
        record = json.loads(path.read_bytes())
        if record.get("sources") != sources:
            continue
        if lab.sha(json.dumps(record["files"]).encode())[:20] != path.stem:
            raise ValueError(f"Unverified private build manifest {path.name}")
        checked_build(path.stem)
        candidates.append(path.stem)
    if not candidates:
        raise ValueError("No matching private Places runtime. Check the build receipt and native inputs.")
    if len(candidates) != 1:
        raise ValueError(f"Choose the reviewed runtime with --build from {candidates}")
    return candidates[0]


def build():
    ordinary_ancestors(OUT)
    start = time.monotonic()
    with build_lease(), scan_session():
        budget = limits()
        gate = admit(ROOT, report_bytes=0, scratch_bytes=0, world_bytes=0, limits=budget)
        cfg = bootstrap()
        sdk = Path(cfg["godot_cpp"])/"godot-cpp"
        lib = sdk/"bin"/f"libgodot-cpp.windows.{TARGET}.x86_64.a"
        cc = [cfg["zig"],"c++","-target","x86_64-windows-gnu"]
        env = dict(os.environ, ZIG_GLOBAL_CACHE_DIR=str(CACHE/"zig-global-cache"),
                   ZIG_LOCAL_CACHE_DIR=str(ROOT/".build/zig-local-cache"))
        units, links, sources = [], [], {}
        for addon in ADDONS:
            flags = ["-std=c++17","-fno-exceptions","-fno-sanitize=undefined","-fvisibility=hidden",
                     "-ffp-contract=off","-Wno-nullability-completeness","-DGDEXTENSION","-DWINDOWS_ENABLED",
                     "-DTHREADS_ENABLED","-O2","-DDEBUG_ENABLED","-g"]
            if addon == "volumetric_terrain":
                flags.append("-DTERRAFOREST_TYPED_BRIDGE")
            for folder in ["include","gen/include","gdextension"]:
                flags.extend(["-I",str(sdk/folder)])
            heads, cpp_sources = source_paths(addon)
            for head in heads:
                sources[head] = digest(head)
            common = lab.sha((cfg["lock_sha256"]+json.dumps(flags)+digest(lib)+"".join(sources[h] for h in heads)).encode())
            objects = []
            for cpp in cpp_sources:
                sources[cpp] = digest(cpp)
                key = lab.sha((common+sources[cpp]).encode())[:20]
                obj = OUT/addon/(cpp.stem+"-"+key+".o")
                prior = PRIOR/addon/obj.name
                if verified(prior):
                    obj = prior
                elif not verified(obj):
                    units.append((cpp, obj, flags))
                objects.append(obj)
            name = "native" if addon=="world_runtime" else addon
            fix = json.loads((ROOT/"reports"/(name+"_build_template_debug.json")).read_bytes())["binding_repair"]
            binding = ROOT/".build/native/bindings"/TARGET/fix["signature"]/"dictionary.o"
            if digest(binding) != fix["object_sha256"]:
                raise ValueError(binding)
            sign = lab.sha((str(objects)+digest(binding)).encode())[:20]
            links.append((addon,objects,binding,OUT/addon/(sign+".dll")))
        planned = (6*len(units)+26*sum(not verified(dll) for *_,dll in links)+1)*M
        if gate["bytes"]["compiler_cache"]+planned > budget["compiler_cache"]:
            raise ValueError(("cache",planned))
        require_free_space(ROOT,planned)
        print("Units",len(units),"compiler budget",planned//M,flush=True)
        for addon in ADDONS:
            (OUT/addon).mkdir(parents=True,exist_ok=True)

        def one(unit):
            cpp,obj,flags = unit
            run_logged(cc+flags+["-c",str(cpp),"-o",str(obj)],env,obj.with_suffix(".log"))
            if sources[cpp] != digest(cpp):
                raise ValueError("Source changed during build")
            lab.immutable(obj.with_suffix(".ok"),digest(obj).encode())

        with ThreadPoolExecutor(max_workers=4) as pool:
            list(pool.map(one,units))
        ready = {}
        for addon,objects,binding,dll in links:
            if not verified(dll):
                run_logged(cc+["-shared",*map(str,objects),str(binding),str(lib),"-Wl,--no-undefined","-o",str(dll)],
                           env,dll.with_suffix(".log"))
                lab.immutable(dll.with_suffix(".ok"),digest(dll).encode())
            ready[addon] = {"path":str(dll.relative_to(ROOT)), "sha256":digest(dll)}
        if any(digest(k)!=v for k,v in sources.items()):
            raise ValueError("Native sources changed during build")
        key = lab.sha(json.dumps(ready).encode())[:20]
        gate["planned_compiler_cache_bytes"] = planned
        proof = dict(files=ready,admission=gate,sources={str(k.relative_to(ROOT)):v for k,v in sources.items()})
        if not (OUT/(key+".json")).exists():
            lab.immutable(OUT/(key+".json"),json.dumps(proof,indent=2).encode())
        print("Banks build",key,"seconds",round(time.monotonic()-start,1),flush=True)


if __name__=="__main__":
    build()
