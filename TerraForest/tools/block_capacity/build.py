# SPDX-License-Identifier: 0BSD
"""Build a test-only native overlay without editing the checkout or its DLLs."""
import hashlib
import json
import os
from pathlib import Path
import re
import sys
import time

LAB = Path(__file__).resolve().parent
sys.path.insert(0, str(LAB.parent))
import build_native as native
from development_storage import ROOT, admit, LIMITS
from retained_artifacts import ordinary_ancestors

MIB = 2**20
CEILING = dict(LIMITS, reports=4487657410+12*MIB, scratch=2602579680+256*MIB,
               compiler_cache=4411254360+192*MIB)
BASE = ROOT / ".build/block_capacity"
CACHE = ROOT / ".build/native/block_capacity"
ADDONS = ("structures", "player_runtime")
TARGET = "template_debug"
sha = lambda b: hashlib.sha256(b).hexdigest()


def read_patch():
    """Exact context only. Never invoke git apply against the working tree."""
    changes = {}
    chunks = (LAB / "native.patch").read_text(encoding="utf-8").splitlines()
    i = 0
    while i < len(chunks):
        m = re.fullmatch(r"--- a/([a-z_]+\.(?:cpp|hpp))", chunks[i])
        if not m or chunks[i+1] != "+++ b/"+m[1]:
            raise ValueError(f"Bad native overlay at line {i+1}")
        src = ROOT/"addons/structures/native"/m[1]
        lines = src.read_text(encoding="utf-8").splitlines()
        i += 2
        offset = 0
        while i < len(chunks) and chunks[i].startswith("@@ "):
            hunk = re.match(r"@@ -(\d+),?(\d*) \+(\d+),?(\d*) @@", chunks[i])
            if not hunk:
                raise ValueError(chunks[i])
            at = int(hunk[1])-1+offset
            old, new = [], []
            i += 1
            while i < len(chunks) and not chunks[i].startswith(("--- a/", "@@ ")):
                line = chunks[i]
                if line.startswith((" ", "-")):
                    old.append(line[1:])
                if line.startswith((" ", "+")):
                    new.append(line[1:])
                i += 1
            if (lines[at:at+len(old)] != old or len(old) != int(hunk[2] or 1)
                    or len(new) != int(hunk[4] or 1) or at != int(hunk[3])-1):
                raise ValueError(f"Native input changed at {src.name}:{at+1}")
            lines[at:at+len(old)] = new
            offset += len(new)-len(old)
        changes[src] = "\n".join(lines)+"\n"
    return changes


def immutable(dest, data):
    if dest.exists():
        if dest.read_bytes() != data:
            raise ValueError(f"Fixture changed: {dest}")
    else:
        dest.parent.mkdir(parents=True, exist_ok=True)
        with dest.open("xb") as stream:
            stream.write(data)


def inputs():
    # Emit only derived compilation inputs with changed code or include edges.
    # Every unchanged file, SDK header and unaffected object stays in place.
    patched, visited, generated = read_patch(), {}, {}
    def translate(src):
        if src in visited:
            return visited[src]
        visited[src] = src
        body = patched.get(src) or src.read_text(encoding="utf-8")
        def include(m):
            name = m[1]
            child = (src.parent/name).resolve()
            if child.is_file() and child.is_relative_to(ROOT/"addons"):
                path = translate(child)
            elif (LAB/name).is_file() and (LAB/name).resolve().parent == LAB:
                path = LAB/name
            else:
                raise ValueError(f"Unknown include {name} in {src}")
            return f'#include "{path.as_posix()}"'
        mapped = re.sub(r'^\s*#include\s+"([^"]+)"', include, body, flags=re.M)
        if src in patched or any(f'#include "{a.as_posix()}"' in mapped for a in generated):
            data = mapped.encode()
            dest = BASE/"inputs"/sha(data)[:20]/src.name
            generated[dest] = data
            visited[src] = dest
        return visited[src]
    jobs = {}
    for addon in ADDONS:
        for unit in sorted((ROOT/"addons"/addon/"native").glob("*.cpp")):
            jobs[unit] = translate(unit)
    if not set(patched).issubset(visited):
        raise ValueError("Unreachable overlay file")
    return jobs, generated


def build():
    jobs, generated = inputs()
    ordinary_ancestors(BASE)
    with native.build_lease():
        for addon in ADDONS:
            if not native.build(TARGET, addon, check_only=True):
                raise ValueError(f"Existing {addon} build must match the checkout")
        info = native.bootstrap()
        sdk = Path(info['godot_cpp'])/'godot-cpp'
        library = sdk/'bin'/f'libgodot-cpp.windows.{TARGET}.x86_64.a'
        compiler = [info['zig'], 'c++', '-target', 'x86_64-windows-gnu']
        flags = ['-std=c++17','-fno-exceptions','-fno-sanitize=undefined','-fvisibility=hidden',
                 '-ffp-contract=off','-Wno-nullability-completeness','-DGDEXTENSION','-DWINDOWS_ENABLED',
                 '-DTHREADS_ENABLED','-O2','-DDEBUG_ENABLED','-g']
        for d in ['include','gen/include','gdextension']:
            flags += ['-I', str(sdk/d)]
        env = dict(os.environ, ZIG_GLOBAL_CACHE_DIR=str(native.CACHE/'zig-global-cache'),
                   ZIG_LOCAL_CACHE_DIR=str(ROOT/'.build/zig-local-cache'))
        header_hash = sha(b''.join(p.read_bytes() for p in sorted(LAB.glob("capacity*.*")) if p.suffix in (".hpp",".inc")))
        originals = {a:native.digest(ROOT/f"addons/{a}/bin/{a}.windows.{TARGET}.x86_64.dll") for a in ADDONS}
        key = sha((header_hash+json.dumps(originals)+sha(Path(__file__).read_bytes())+
                   ''.join(sorted(p.parent.name for p in generated))).encode())[:20]
        target = BASE/"builds"/key
        ready = [f for f in (BASE/"builds").glob("*/receipt.json") if not (f.parent/"RETAIN_READY").is_file()]
        if not target.exists() and len(ready) >= 2:
            raise ValueError("Both ready native trial slots occupied")
        # Match the normal compiler's object, linked image and symbol lifecycle.
        # The runnable fixture owns separate copies, charged to scratch.
        cache = CACHE/key
        ordinary_ancestors(cache)
        if (target/"receipt.json").exists():
            stored = json.loads((target/"receipt.json").read_bytes())
            if any(native.digest(cache/(a+".dll"))!=stored["dlls"][a] for a in ADDONS):
                raise ValueError("Trial binary hash mismatch")
            print(target)
            return
        dependencies = dict(header_hash=header_hash, units={
            f'{src.parent.parent.name}_{src.stem}.o':str(unit.relative_to(BASE))
            for src,unit in jobs.items() if src!=unit})
        reuse = {}
        for prior in (BASE/"builds").glob("*/dependencies.json"):
            metadata = json.loads(prior.read_bytes())
            previous = json.loads((prior.parent/"receipt.json").read_bytes())
            if metadata["header_hash"]!=header_hash or previous["originals"]!=originals:
                continue
            for name,relative in dependencies["units"].items():
                if metadata["units"].get(name)!=relative:
                    continue
                candidates = [ROOT/path for path in previous["objects"] if Path(path).name==name]
                if len(candidates)==1 and native.digest(candidates[0])==previous["objects"][str(candidates[0].relative_to(ROOT))]:
                    reuse[name] = candidates[0]
        missing = set(dependencies["units"])-set(reuse)
        incremental = missing <= {"structures_block_lod.o"}
        compiler_bytes = (76 if incremental else 192)*MIB
        gate = admit(ROOT, report_bytes=96*1024, scratch_bytes=3*MIB, world_bytes=0, limits=CEILING)
        if gate["bytes"]["compiler_cache"]+compiler_bytes > CEILING["compiler_cache"]:
            raise ValueError("Insufficient approved compiler cache for the experiment")
        from development_storage import require_free_space
        require_free_space(ROOT,compiler_bytes+4*MIB)
        gate["planned_compiler_cache_bytes"] = compiler_bytes
        for path, data in generated.items():
            immutable(path, data)
        target.mkdir(parents=True,exist_ok=True)
        cache.mkdir(parents=True,exist_ok=True)
        receipt = dict(key=key, compiler_cache=True, originals=originals, objects={}, dlls={}, inputs={str(p.relative_to(BASE)):sha(data)
                       for p,data in generated.items()}, admission=gate)
        start = time.perf_counter()
        for addon in ADDONS:
            report = json.loads((ROOT/f"reports/{addon}_build_{TARGET}.json").read_bytes())
            objects = []
            for src, unit in jobs.items():
                if src.parent.parent.name != addon:
                    continue
                obj = ROOT/".build/native"/addon/TARGET/(src.stem+".o")
                if src != unit:
                    name = addon+"_"+src.stem+".o"
                    obj = reuse.get(name,cache/name)
                    if name not in reuse:
                        print("Trial:",src.name,flush=True)
                        native.run_logged(compiler+flags+['-c',str(unit),'-o',str(obj)], env, obj.with_suffix('.log'))
                receipt['objects'][str(obj.relative_to(ROOT))]=native.digest(obj)
                objects.append(obj)
            binding = ROOT/".build/native/bindings"/TARGET/report['binding_repair']['signature']/"dictionary.o"
            if native.digest(binding) != report['binding_repair']['object_sha256']:
                raise ValueError("Pinned binding mismatch")
            out = cache/(addon+".dll")
            native.run_logged(compiler+['-shared',*map(str,objects),str(binding),str(library),
                              '-Wl,--no-undefined','-o',str(out)],env,cache/(addon+".log"))
            receipt["dlls"][addon] = native.digest(out)
            if not native.build(TARGET,addon,check_only=True):
                raise ValueError("Native sources changed during the build")
        if inputs()[1]!=generated:
            raise ValueError("Inputs changed during build")
        receipt['seconds'] = time.perf_counter()-start
        immutable(target/"receipt.json",json.dumps(receipt,indent=2).encode())
        immutable(target/"dependencies.json",json.dumps(dependencies).encode())
        print(target)


if __name__ == "__main__":
    build()
