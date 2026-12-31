# SPDX-License-Identifier: 0BSD
"""Compare the complete verified cemetery command streams in one isolated native process."""
import argparse
import ctypes
import datetime
import hashlib
import json
import os
from pathlib import Path
import statistics
import time

from yew_banks import REPORTS, FIXTURES, COMPILER, ROOT, checked_build, receipt, ordinary_ancestors, lab, digest
from yew_banks_build import TARGET, CACHE, bootstrap, build_lease, run_logged, SHARED_HEADERS, verified
from development_storage import admit, require_free_space
from storage_scan_session import scan_session
from runtime_slot import RuntimeSlot, runtime_processes
from yew_review_storage import limits, M


def inputs(key, mode):
    info=receipt(key,mode)
    row=json.loads((REPORTS/key/"results.json").read_bytes())
    if mode in ("original","survey"):
        item=FIXTURES/key/"regional.bin"
        ordinary_ancestors(item)
        if (row["commands"]!=(6398 if mode=="original" else 6399) or item.stat().st_size>2*M or
                digest(item)!=info["result"]["regional"] or row["regional"]!=digest(item) or
                not info["result"]["runtime_slot"]["qualified"]):
            raise ValueError("Invalid regional packets "+key)
        return item.read_bytes(),row["terrain"],info["build"]
    data=(REPORTS/key/"packets.bin").read_bytes()
    if not info["result"]["runtime_slot"]["qualified"] or row["commands"] not in ((59,) if mode=="basecost" else (59,60)) or lab.sha(data)!=row["packet_file"]:
        raise ValueError("Invalid input receipt "+key)
    return data,row["terrain"],info["build"]


def adapter(key,gate,baseline=None):
    checked_build(key)
    cfg=bootstrap()
    sdk=Path(cfg["godot_cpp"])/"godot-cpp"
    lib=sdk/"bin"/f"libgodot-cpp.windows.{TARGET}.x86_64.a"
    name="volumetric_terrain"
    native=ROOT/"addons"/name/"native"
    heads=sorted([*native.rglob("*.hpp"),*native.rglob("*.h"),*(ROOT/"addons"/h for h in SHARED_HEADERS[name])])
    flags=["-std=c++17","-fno-exceptions","-fno-sanitize=undefined","-fvisibility=hidden",
           "-ffp-contract=off","-Wno-nullability-completeness","-DGDEXTENSION","-DWINDOWS_ENABLED",
           "-DTHREADS_ENABLED","-O2","-DDEBUG_ENABLED","-g","-DTERRAFOREST_TYPED_BRIDGE"]
    for folder in ["include","gen/include","gdextension"]:
        flags.extend(["-I",str(sdk/folder)])
    common=lab.sha((cfg["lock_sha256"]+json.dumps(flags)+digest(lib)+"".join(digest(x) for x in heads)).encode())
    core_key=lab.sha((common+digest(native/"core.cpp")).encode())[:20]
    obj=COMPILER/name/("core-"+core_key+".o")
    proof=json.loads((COMPILER/(key+".json")).read_bytes())
    if not verified(obj) or any(proof["sources"][str(src.relative_to(ROOT))]!=digest(src) for src in [native/"core.cpp",*heads]):
        raise ValueError("Build the matching terrain core first")
    if baseline:
        # Link the same test adapter to the exact baseline cache entry
        # recorded by build_native. Verify the installed extension again.
        old=ROOT/".build/native"/name/TARGET
        state=json.loads((old/"state.json").read_bytes())
        installed=json.loads((ROOT/"reports"/("volumetric_terrain_build_"+TARGET+".json")).read_bytes())
        obj=old/"core.o"
        dll=ROOT/"addons/volumetric_terrain/bin/terrain_core.windows.x86_64.dll"
        ordinary_ancestors(obj)
        signature=state.pop("link")
        if (lab.sha(json.dumps(state,sort_keys=True).encode())!=signature or signature!=installed["link_signature"] or
                installed["sha256"]!=digest(dll) or not state.get("core.cpp") or
                receipt(baseline,("original","basecost"))["files"][str(dll.relative_to(ROOT))]!=installed["sha256"]):
            raise ValueError("Changed original terrain build")
    source=ROOT/"tests/native/covered_bank_profile.cpp"
    signature=lab.sha((digest(obj)+digest(source)+digest(ROOT/"addons/tf_runtime/api/thread_work.hpp")).encode())[:20]
    dll=COMPILER/("meter-"+signature+".dll")
    ordinary_ancestors(dll)
    if not verified(dll):
        forecast=24*M
        if gate["bytes"]["compiler_cache"]+gate.get("planned_compiler_cache_bytes",0)+forecast>limits()["compiler_cache"]:
            raise ValueError("Meter compiler ceiling")
        require_free_space(ROOT,forecast)
        gate["planned_compiler_cache_bytes"]=gate.get("planned_compiler_cache_bytes",0)+forecast
        env=dict(os.environ,ZIG_GLOBAL_CACHE_DIR=str(CACHE/"zig-global-cache"),
                 ZIG_LOCAL_CACHE_DIR=str(ROOT/".build/zig-local-cache"))
        run_logged([cfg["zig"],"c++","-target","x86_64-windows-gnu",*flags,"-I",str(native),
                    "-shared",str(source),str(obj),"-Wl,--no-undefined","-o",str(dll)],
                   env,dll.with_suffix(".log"))
        lab.immutable(dll.with_suffix(".ok"),digest(dll).encode())
    return dll,dict(core=digest(obj),meter=digest(dll),adapter=digest(source),runner=digest(Path(__file__)))


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--region",action="store_true",help="Replay every ordered earthwork and mineral packet with the matching native objects")
    parser.add_argument("--build", help="Replay the identical, authenticated commands with another private core. Field hashes must still match.")
    parser.add_argument("original")
    parser.add_argument("revised")
    args=parser.parse_args()
    base=inputs(args.original,"original" if args.region else "basecost")
    trial=inputs(args.revised,"survey" if args.region else "bankcost")
    build=args.build or trial[2]
    with RuntimeSlot(ROOT,exclusive=True),build_lease(),scan_session():
        start=time.monotonic()
        while runtime_processes():
            if time.monotonic()-start>300:
                raise RuntimeError("Profiling machine still busy")
            time.sleep(.5)
        gate=admit(ROOT,report_bytes=M,scratch_bytes=0,world_bytes=0,limits=limits())
        variants={}
        identity={}
        for label,stamp in [("A",args.original),("B",None)]:
            dll,identity[label]=adapter(build,gate,stamp)
            fn=ctypes.CDLL(str(dll))
            fn.bank_sample.argtypes=[ctypes.c_char_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,
                                     ctypes.POINTER(ctypes.c_int64),ctypes.c_void_p,ctypes.c_int]
            fn.bank_sample.restype=ctypes.c_int
            fn.bank_unreleased.restype=ctypes.c_int64
            variants[label]=fn
        output=ctypes.create_string_buffer(38*M if args.region else M)
        counters=(ctypes.c_int64*10)()
        key=datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
        p=REPORTS/key
        ordinary_ancestors(p)
        p.mkdir(parents=True)
        lab.immutable(p/".retain",b"Keep the covered-site native work comparison through review")
        record=dict(utc=key,mode="profile",region=args.region,original=args.original,revised=args.revised,
                    build=build,packet_build=trial[2],identity=identity,admission=gate,results={})
        for staged in [0,1]:
            rows=[]
            for pos,version in enumerate("ABAA"+"ABBA"*(3 if args.region else 12)):
                fn=variants[version]
                data,expected,_=base if version=="A" else trial
                tracking=int(pos<2)
                n=fn.bank_sample(data,len(data),staged,tracking,counters,output,len(output))
                if n<=0 or fn.bank_unreleased()!=0 or hashlib.sha256(memoryview(output)[:n]).hexdigest()!=expected:
                    raise RuntimeError(("Field identity or allocator balance",pos,n,fn.bank_unreleased()))
                row=dict(zip(["ns","cycles","thread_us","allocations","requested","peak","retained","pages",
                              "changed_samples","columns"],counters,strict=True))
                row.update(variant=version,bytes=n,tracking=tracking)
                rows.append(row)
            record["results"][str(staged)]=rows
            for index in (0,1):
                measured=[row for row in rows[4:] if row["variant"]=="AB"[index]]
                print("staged",staged,"AB"[index],"us p50",round(statistics.median(r["ns"] for r in measured)/1000),
                      "cycles",round(statistics.median(r["cycles"] for r in measured)),
                      "CPU us",sum(r["thread_us"] for r in measured),"allocs",rows[index]["allocations"],
                      "peak",rows[index]["peak"],"retained",rows[index]["retained"])
        record["other_jobs"]=runtime_processes()
        record["passed"]=not record["other_jobs"]
        lab.immutable(p/"run.json",json.dumps(record,indent=2).encode())
        print("PASS" if record["passed"] else "BUSY",key)


if __name__=="__main__":
    main()
