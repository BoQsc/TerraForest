# SPDX-License-Identifier: 0BSD
"""Build a private, receipt-owned ABI set for the Hollow Yew production checks."""
import concurrent.futures
import json
import os
from pathlib import Path
import time
import build as lab
from build_native import bootstrap, build_lease, CACHE, digest, run_logged, SHARED_HEADERS
from development_storage import ROOT, admit, require_free_space, LIMITS
from retained_artifacts import ordinary_ancestors

M = 2**20
CEILING = dict(LIMITS, reports=4595668838+32*M, scratch=2908625013+384*M,
               compiler_cache=4535549571+320*M, owned_worlds=57959237+256*M)
OUT = ROOT / ".build/native/yew"
TARGET = "template_debug"
ADDONS = ("structures", "world_runtime", "player_runtime")


def build():
    ordinary_ancestors(OUT)
    start=time.monotonic()
    with build_lease():
        gate=admit(ROOT,report_bytes=0,scratch_bytes=0,world_bytes=0,limits=CEILING)
        cfg=bootstrap()
        sdk=Path(cfg["godot_cpp"])/"godot-cpp"
        lib=sdk/"bin"/f"libgodot-cpp.windows.{TARGET}.x86_64.a"
        cc=[cfg["zig"],"c++","-target","x86_64-windows-gnu"]
        flags=["-std=c++17","-fno-exceptions","-fno-sanitize=undefined","-fvisibility=hidden",
               "-ffp-contract=off","-Wno-nullability-completeness","-DGDEXTENSION","-DWINDOWS_ENABLED",
               "-DTHREADS_ENABLED","-O2","-DDEBUG_ENABLED","-g"]
        for d in ["include","gen/include","gdextension"]:
            flags.extend(["-I",str(sdk/d)])
        env=dict(os.environ,ZIG_GLOBAL_CACHE_DIR=str(CACHE/"zig-global-cache"),
                 ZIG_LOCAL_CACHE_DIR=str(ROOT/".build/zig-local-cache"))
        units=[]
        links=[]
        for a in ADDONS:
            src=ROOT/"addons"/a/"native"
            heads=sorted([*src.rglob("*.hpp"),*src.rglob("*.h"),*(ROOT/"addons"/h for h in SHARED_HEADERS.get(a,()))])
            common=lab.sha((cfg["lock_sha256"]+json.dumps(flags)+digest(lib)+"".join(digest(h) for h in heads)).encode())
            objects=[]
            for cpp in sorted(src.glob("*.cpp")):
                key=lab.sha((common+digest(cpp)).encode())[:20]
                obj=OUT/a/(cpp.stem+"-"+key+".o")
                objects.append(obj)
                if not obj.with_suffix(".ok").exists():
                    units.append((cpp,obj))
                elif digest(obj)!=obj.with_suffix(".ok").read_text():
                    raise ValueError(obj)
            sign=lab.sha(str(objects).encode())[:20]
            binary=OUT/a/(sign+".dll")
            info=json.loads((ROOT/"reports"/(("native" if a=="world_runtime" else a)+"_build_template_debug.json")).read_bytes())
            fix=info["binding_repair"]
            binding=ROOT/".build/native/bindings"/TARGET/fix["signature"]/"dictionary.o"
            if digest(binding)!=fix["object_sha256"]:
                raise ValueError(binding)
            links.append((a,objects,binding,binary))
        planned=((232 if len(units)>20 else 6*len(units))+26*sum(not b.is_file() for *_,b in links))*M
        if gate["bytes"]["compiler_cache"]+planned>CEILING["compiler_cache"]:
            raise ValueError(("cache",planned))
        require_free_space(ROOT,planned)
        print("Units",len(units),"budget",planned//M,flush=True)
        for a in ADDONS:
            (OUT/a).mkdir(parents=True,exist_ok=True)
        def one(pair):
            cpp,obj=pair
            run_logged(cc+flags+["-c",str(cpp),"-o",str(obj)],env,obj.with_suffix(".log"))
            lab.immutable(obj.with_suffix(".ok"),digest(obj).encode())
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            for i,_ in enumerate(pool.map(one,units)):
                if i%10==0:print("Compiled",i+1,flush=True)
        ready={}
        for a,objects,binding,binary in links:
            if not binary.with_suffix(".ok").is_file():
                run_logged(cc+["-shared",*map(str,objects),str(binding),str(lib),"-Wl,--no-undefined","-o",str(binary)],env,binary.with_suffix(".log"))
                lab.immutable(binary.with_suffix(".ok"),digest(binary).encode())
            if digest(binary)!=binary.with_suffix(".ok").read_text():raise ValueError(binary)
            ready[a]=str(binary.relative_to(ROOT))
        key=lab.sha(json.dumps(ready).encode())[:20]
        gate["planned_compiler_cache_bytes"]=planned
        if not (OUT/(key+".json")).exists():
            lab.immutable(OUT/(key+".json"),json.dumps(dict(files=ready,admission=gate),indent=2).encode())
        print("Yew build",key,"seconds",round(time.monotonic()-start,1),flush=True)


if __name__=="__main__":
    build()
