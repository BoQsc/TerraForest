# SPDX-License-Identifier: 0BSD
"""Stage and inspect one hand-only survivor edit. Publication requires independent receipts."""
import argparse
import contextlib
import datetime
import json
import os
from pathlib import Path
import re
import sys
import time
import zlib
from hashlib import sha256

from handoff import LAB, ROOT, REPORTS, WORK, SOURCE, BEFORE, STAGE, BACKUP, digest, reserve

sys.path[:0] = [str(LAB), str(ROOT/'tools')]
import development_storage as storage
from runtime_slot import RuntimeSlot, runtime_processes
from storage_scan_session import scan_session
from verify_survivor import fitted, performance, verify
from expand import bake
from check_hands import construction
from pack_survivor import document
from hand_source import REVIEWED_HANDS, validate_change


def receipt(stamp, mode):
    if not re.fullmatch(r"[0-9]{8}T[0-9]{12}Z", stamp):
        raise ValueError("Use the receipt directory name")
    path = REPORTS/stamp
    data = json.loads((path/'run.json').read_bytes())
    result = data["result"]
    if data["mode"] != mode or not result["passed"] or result.get("source_changes"):
        raise ValueError(f"{stamp}: missing clean {mode} receipt")
    if mode in ("form","proof","sealed") and result.get("private_desktop") is not True:
        raise ValueError("No protected check")
    return path, data


def reviewed_prefix(stamp, spec, raw):
    """Recover the exact packet inspected in the protected, in-memory review."""
    path, review = receipt(stamp, "form")
    designer = Path(__file__).with_name("hand_form.py")
    sources = review["sources"]
    if (sources[SOURCE.relative_to(ROOT).as_posix()] != BEFORE or
            sources[designer.relative_to(ROOT).as_posix()] != digest(designer)):
        raise ValueError("Sculpt base or design changed")
    packed = (path/"form.bin").read_bytes()
    if len(packed)>395*1024 or len(packed)<69 or sha256(packed).hexdigest()!=review["form_sha256"]:
        raise ValueError("Reviewed hand study changed")
    size = int.from_bytes(packed[:4],"little")
    if (size!=sum(spec["palm"]) or sha256(raw[:size]).digest()!=packed[4:36] or
            packed[36:68].hex()!=REVIEWED_HANDS):
        raise ValueError("Hand input identity mismatch")
    stream = zlib.decompressobj()
    diff = stream.decompress(packed[68:],size+1)
    if len(diff)!=size or stream.unused_data or not stream.eof:
        raise ValueError("Invalid hand review data")
    fresh = (int.from_bytes(raw[:size],"little") ^ int.from_bytes(diff,"little")).to_bytes(size,"little")
    if sha256(fresh).hexdigest()!=REVIEWED_HANDS:
        raise ValueError("Unexpected output identity")
    return fresh


def verify_proof(original, proof):
    """Both the raw skin projection and every support vertex must replay."""
    path, _ = receipt(original, "form")
    def frames(folder):
        log = (folder/"console.log").read_text(encoding="utf-8")
        return re.findall(r"ITEM first-person uncompressed ([a-f0-9]{64})",log)
    a, b = frames(path), frames(proof)
    if len(a)!=3 or a!=b or digest(path/"support.bin") != digest(proof/"support.bin"):
        raise ValueError("The direct GLB view diverged from the reviewed grip")
    if "ITEM saved hand "+REVIEWED_HANDS not in (proof/"console.log").read_text(encoding="utf-8"):
        raise ValueError("Missing direct hand proof")


def continuity(old, new, stamp):
    if sha256(old).hexdigest()!=BEFORE or construction(old)!=construction(new):
        raise ValueError("Changed original construction")
    a, b = [document(x)[0] for x in (old,new)]
    for key in ("skins","cameras","nodes","scenes"):
        if key == "skins":
            if a[key][0]["joints"] != b[key][0]["joints"]:
                raise ValueError("Changed joint order")
        elif a[key]!=b[key]:
            raise ValueError("Changed "+key)
    for k in ("performanceSHA256","profileArchiveSHA256","performanceArchiveSHA256","previousSHA256"):
        if a["extras"]["terraForest"][k]!=b["extras"]["terraForest"][k]:
            raise ValueError("Modified archived source or motion")
    if [m["name"] for m in a["animations"]]!=[m["name"] for m in b["animations"]]:
        raise ValueError("Different clip sequence")
    spec, v = fitted(old)
    current, q = fitted(new)
    prefix = reviewed_prefix(stamp,spec,v)
    if current!=spec or prefix+v[len(prefix):]!=q:
        raise ValueError("The stage does not contain the reviewed hands")
    validate_change(spec,v,q)
    # Check every unchanged track by stable node, time and channel.
    def tracks(src, doc):
        _, at = document(src)
        def signature(i):
            acc = doc["accessors"][i]
            ref = doc["bufferViews"][acc["bufferView"]]
            start = at+ref["byteOffset"]
            return acc["type"], acc["count"], sha256(memoryview(src)[start:start+ref["byteLength"]]).digest()
        for clip in doc["animations"]:
            for ch in clip["channels"]:
                node, path = ch["target"]["node"], ch["target"]["path"]
                name = doc["nodes"][node]["name"]
                sampler = clip["samplers"][ch["sampler"]]
                flex = path=="weights" and name in ("FitOpenL","OpenL","FitOpenR","OpenR",
                                                       "FitShaftL","ShaftL","FitShaftR","ShaftR")
                yield (clip["name"],name,path,signature(sampler["input"]),sampler.get("interpolation"),
                       None if flex else signature(sampler["output"]))
    n = 0
    for before, after in zip(tracks(old,a), tracks(new,b), strict=True):
        if before != after:
            raise ValueError("Changed playback "+str(before[:3]))
        n += 1
    print("Continuity:", n,"channels, exact source performance, full construction and archives")
    print("Hand residuals:",{k:v for k,v in b["extras"]["terraForest"]["fit"].items() if k.startswith(("Open","Shaft"))})


def write_stage(stamp):
    if STAGE.exists() or BACKUP.exists() or digest(SOURCE)!=BEFORE:
        raise ValueError("Preserve and inspect the existing files")
    old = SOURCE.read_bytes()
    info, raw = fitted(old)
    perf, tail = performance(old)
    prefix = reviewed_prefix(stamp,info,raw)
    fresh = prefix + raw[len(prefix):]
    validate_change(info,raw,fresh)
    stage = bake(dict(info,performance=perf), fresh+tail, old)
    continuity(old,stage,stamp)
    if len(stage)>256*1024**2:
        raise ValueError("Stage exceeds agreed file size")
    if digest(SOURCE)!=BEFORE:
        raise ValueError("Source changed during export")
    WORK.mkdir(exist_ok=True, parents=True)
    with STAGE.open('xb') as f:
        f.write(stage)
        f.flush()
        os.fsync(f.fileno())
    if digest(STAGE)!=sha256(stage).hexdigest():
        raise IOError("Stage changed on disk")
    print("Candidate",len(stage),digest(STAGE))


def check_disk(stamp):
    packet = STAGE.read_bytes()
    continuity(SOURCE.read_bytes(),packet,stamp)
    verify(packet)
    if digest(STAGE)!=sha256(packet).hexdigest():
        raise ValueError("Stage changed during verification")


def reviewed(stage_stamp, verify_stamp, proof_stamp, import_stamp, cache_stamp,
             identity_stamp, lighting_stamp, track_stamp, bind_stamp, cost_stamp):
    """Match all independent checks to the file that would be installed."""
    if not STAGE.is_file() or digest(SOURCE)!=BEFORE:
        raise ValueError("Source or candidate no longer matches the review")
    candidate = digest(STAGE)
    from handoff import LIBRARY
    cache = digest(LIBRARY)
    src, dest = (p.relative_to(ROOT).as_posix() for p in (SOURCE,STAGE))
    _, stage = receipt(stage_stamp,"stage")
    [original] = stage["inputs"]
    for mode, stamp, tool, upstream in (("tracks",track_stamp,"hand_tracks.py",[]),
                                        ("binds",bind_stamp,"bind_audit.py",[BEFORE])):
        _, measured = receipt(stamp,mode)
        if measured["inputs"] != [candidate, *upstream, digest(Path(__file__).with_name(tool))]:
            raise ValueError("Unmatched candidate audit "+mode)
    for mode, stamp in (("stage",stage_stamp),("verify",verify_stamp),("proof",proof_stamp),
                        ("roundtrip",import_stamp),("cache",cache_stamp),("sealed",identity_stamp),
                        ("lighting",lighting_stamp),("alternating",cost_stamp)):
        path, data = receipt(stamp,mode)
        result = data["result"]
        if mode in ("stage","verify"):
            if data["inputs"]!=[original] or result[src]["sha256"]!=BEFORE or result[dest]["sha256"]!=candidate:
                raise ValueError("Different sculpt input or stage")
        else:
            if not result["private_desktop"] or data["sources"][src]!=BEFORE or data["sources"][dest]!=candidate:
                raise ValueError("Different check input for "+mode)
            if mode in ("cache","sealed","lighting","alternating") and data["stage"]["sha256"]!=cache:
                raise ValueError("Library changed after "+mode)
            if mode=="proof":
                verify_proof(original,path)
        for key, value in data["sources"].items():
            # Live weapon trials can keep developing after a registered
            # capture. Require stable inputs during each of those checks.
            if key.startswith(("authoring/lab_survivor/", "authoring/survivor_controls/")) and digest(ROOT/key)!=value:
                raise ValueError("Reviewed input changed: "+key)
    return candidate


def publish(*stamps):
    import ctypes as c
    from ctypes import wintypes as w
    if os.name!="nt":
        raise RuntimeError("The retained atomic swap requires Windows")
    for path in (SOURCE,STAGE,BACKUP):
        if path.resolve()!=path or path.is_symlink() or path.is_junction():
            raise ValueError("Unexpected linked path")
    candidate = reviewed(*stamps)
    if os.path.lexists(BACKUP) or digest(STAGE)!=candidate or digest(SOURCE)!=BEFORE:
        raise ValueError("Do not overwrite another study or a changed source")
    api = c.WinDLL("kernel32",use_last_error=True)
    replace = api.ReplaceFileW
    replace.argtypes = [w.LPCWSTR,w.LPCWSTR,w.LPCWSTR,w.DWORD,c.c_void_p,c.c_void_p]
    replace.restype = w.BOOL
    if not replace(str(SOURCE),str(STAGE),str(BACKUP),0,None,None):
        raise c.WinError(c.get_last_error())
    if digest(SOURCE)!=candidate or digest(BACKUP)!=BEFORE or STAGE.exists():
        raise OSError("Inspect the retained files before doing anything further")
    print("Installed",candidate,"with recovery",BEFORE)


def record(mode, stamps, action):
    now = datetime.datetime.now(datetime.timezone.utc).strftime('%Y%m%dT%H%M%S%fZ')
    path = REPORTS/now
    result = dict(passed=False)
    sources = [*sorted(LAB.glob("*.py")),Path(__file__),Path(__file__).with_name("handoff.py"),
               Path(__file__).with_name("hand_form.py")]
    with RuntimeSlot(ROOT,exclusive=True,timeout=3600):
        start = time.monotonic()
        while runtime_processes():
            if time.monotonic()-start>300:
                raise RuntimeError("Other runtime in use")
            time.sleep(.5)
        with scan_session() as session:
            before = storage.usage(ROOT,session=session)
            admission = reserve(storage,before,64*1024,256*1024**2 if mode=="stage" else 0)
        data = dict(mode=mode, inputs=stamps, storage=admission, result=result,
                    sources={p.relative_to(ROOT).as_posix():digest(p) for p in sources})
        path.mkdir(parents=True)
        (path/'.retain').write_text("Retain until the shared survivor release is accepted.\n")
        manifest = path/"run.json"
        manifest.write_text(json.dumps(data,indent=2))
        t,c = time.monotonic(),time.process_time()
        try:
            print("Starting",mode,path,flush=True)
            with (path/'console.log').open('w',encoding='utf-8') as log, contextlib.redirect_stdout(log):
                action(*stamps)
            result["passed"] = True
        except Exception as e:
            result["error"] = str(e)[:800]
            raise
        finally:
            result.update(seconds=time.monotonic()-t, python_cpu=time.process_time()-c)
            for item in (SOURCE,STAGE,BACKUP):
                if item.is_file():
                    result[item.relative_to(ROOT).as_posix()] = dict(sha256=digest(item),size=item.stat().st_size)
            result["source_changes"]=[k for k,v in data["sources"].items() if digest(ROOT/k)!=v]
            if result["source_changes"] or (path/'console.log').stat().st_size>48*1024:
                result["passed"]=False
            manifest.write_text(json.dumps(data,indent=2))
            print((path/'console.log').read_text(encoding="utf-8")[-900:])
            print(path, result["passed"], round(result["seconds"],2), flush=True)
    return 0 if result["passed"] else 1


if __name__=="__main__":
    commands = {"stage":write_stage,"verify":check_disk,"publish":publish}
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("mode",choices=commands)
    parser.add_argument("stamps",nargs="+")
    args=parser.parse_args()
    sys.exit(record(args.mode,args.stamps,commands[args.mode]))
