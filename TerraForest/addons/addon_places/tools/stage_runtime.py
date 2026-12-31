# SPDX-License-Identifier: 0BSD
"""Stage the production extension set once per native revision for private Places checks."""
import concurrent.futures
import hashlib
import json
import re
from pathlib import Path
import sys

ROOT = Path(__file__).resolve().parents[3]
sys.path.insert(0, str(ROOT / "tools"))

from build_native import bootstrap, build_lease, build_plan, dictionary_binding, digest, link_plan, run_logged
from development_storage import admit, require_free_space
from contextlib import ExitStack
from storage_registry import pin_data
from places_review_storage import M, FIXTURES, limits
from retained_artifacts import ordinary_ancestors
from storage_scan_session import scan_session

ADDONS = ("world_runtime", "volumetric_terrain", "structures", "player_runtime")
TARGETS = ("template_debug", "template_release")
CACHE = ROOT / ".build/native/places"
BUILDS = FIXTURES / "runtime"


def immutable(path, data):
    ordinary_ancestors(path)
    if path.exists():
        if path.read_bytes() != data:
            raise ValueError(f"Changed private file {path}")
        return
    with path.open("xb") as stream:
        stream.write(data)


def hash_record(items):
    return hashlib.sha256(json.dumps(items, sort_keys=True).encode()).hexdigest()


def key(plans):
    return hash_record({p.target + "/" + p.addon: p.signatures for p in plans})[:20]


def configurations(info):
    return [build_plan(target, addon, info) for target in TARGETS for addon in ADDONS]


def receipt_for(build, plans):
    """Read only retained, immutable stages with a matching full signature map."""
    if not isinstance(build, str) or not re.fullmatch(r"[a-f0-9]{20}", build):
        raise ValueError("Invalid native revision")
    folder = BUILDS / build
    ordinary_ancestors(folder)
    receipt = json.loads((folder / "ready.json").read_bytes())
    rows = receipt["outputs"]
    mapping = {p.target + "/" + p.addon: rows[p.output.name]["sources"] for p in plans}
    if receipt["key"] != build or hash_record(mapping)[:20] != build or len(rows) != len(plans):
        raise ValueError("Unrecognised native build receipt")
    return rows


def verified_library(row, name, revision):
    owner = row.get("owner", revision)
    if not re.fullmatch(r"[a-f0-9]{20}", owner):
        raise ValueError("Invalid library owner")
    dll = BUILDS / owner / name
    ordinary_ancestors(dll)
    record = dict(row["sources"], dictionary_binding=row["binding_repair"]["object_sha256"])
    if digest(dll) != row["sha256"] or row["link_signature"] != hash_record(record):
        raise ValueError(f"Unverified staged library {dll}")
    return dll


def source_delta(plans, rows):
    changes = set()
    for plan in plans:
        old = rows[plan.output.name]["sources"]
        for name in set(old) | set(plan.signatures):
            if old.get(name) != plan.signatures.get(name):
                changes.add(plan.addon + "/" + name)
    return changes


def checked(build=None, *, controls=()):
    """Strict current stage, or an explicit paired control with an exact native change list."""
    info = json.loads((ROOT / ".build/native_toolchain.json").read_bytes())
    if info["lock_sha256"] != digest(ROOT / "native_toolchain.lock.json"):
        raise ValueError("Changed toolchain")
    plans = configurations(info)
    revision = build or key(plans)
    rows = receipt_for(revision, plans)
    changes = source_delta(plans, rows)
    if changes != set(controls) or (controls and not build):
        raise ValueError(f"Runtime {revision} native difference: {sorted(changes)}")
    files = {(p.target, p.addon): verified_library(rows[p.output.name], p.output.name, revision)
             for p in plans}
    return revision, files


def verified(path):
    ordinary_ancestors(path)
    confirmation = path.with_suffix(".ok")
    if not confirmation.exists():
        return False
    if not path.is_file() or digest(path) != confirmation.read_text():
        raise ValueError(f"Stale staged object {path}")
    return True


def compile_unit(job):
    plan, source, obj = job
    obj.parent.mkdir(parents=True, exist_ok=True)
    before = digest(source)
    run_logged(plan.compiler + plan.flags + ["-c", str(source), "-o", str(obj)], plan.env, obj.with_suffix(".log"))
    if digest(source) != before:
        raise ValueError(f"Changed during build: {source}")
    immutable(obj.with_suffix(".ok"), digest(obj).encode())


def matching_targets(plans, revisions):
    """Reuse complete target libraries by source signature, including transitive owners."""
    matches = {}
    for revision in revisions:
        rows = receipt_for(revision, plans)
        for plan in plans:
            name = plan.output.name
            if name in matches or rows[name]["sources"] != plan.signatures:
                continue
            path = verified_library(rows[name], name, revision)
            matches[name] = dict(rows[name], owner=path.parent.name)
        if len(matches) == len(plans):
            break
    return matches


def retained_revisions():
    if not BUILDS.exists():
        return []
    ordinary_ancestors(BUILDS)
    ready = []
    for folder in BUILDS.iterdir():
        if not re.fullmatch(r"[a-f0-9]{20}", folder.name):
            continue
        receipt = folder / "ready.json"
        pin = folder / ".retain"
        ordinary_ancestors(receipt)
        ordinary_ancestors(pin)
        if receipt.is_file() and pin.is_file():
            ready.append((receipt.stat().st_mtime_ns, folder.name))
    return [name for _, name in sorted(ready, reverse=True)]


def stage(reuse=None):
    with build_lease(), scan_session(), ExitStack() as storage:
        budget = limits()
        gate = admit(ROOT, report_bytes=0, scratch_bytes=128*1024, world_bytes=0, limits=budget)
        info = bootstrap()
        plans = configurations(info)
        revision = key(plans)
        folder = BUILDS / revision
        ordinary_ancestors(folder)
        if (folder / "ready.json").is_file():
            checked(revision)
            print("Reusing verified Places runtime", revision)
            return
        jobs, links = [], []
        # New recipes normally match the complete build above. If a reader
        # changed, only re-link the affected debug/release targets.
        outputs = matching_targets(plans, [reuse] if reuse else retained_revisions())
        for plan in plans:
            name = plan.output.name
            if name in outputs:
                continue
            objects = []
            for source in plan.sources:
                obj = CACHE / plan.addon / (source.stem + "-" + plan.signatures[source.name][:24] + ".o")
                if not verified(obj):
                    jobs.append((plan, source, obj))
                objects.append(obj)
            links.append((plan, objects))
        estimate = (len(jobs)*5 + 96)*M
        if gate["bytes"]["compiler_cache"] + estimate > budget["compiler_cache"]:
            raise OSError("Insufficient compiler headroom for staging")
        # Include PDBs, response files and temporary linker output. Shared
        # targets stay in the original, retained revision without file copies.
        space = (16 + sum({'structures': 42, 'world_runtime': 32, 'volumetric_terrain': 24,
                          'player_runtime': 20}[plan.addon] for plan, _ in links))*M
        require_free_space(ROOT, estimate + space)
        gate = admit(ROOT, report_bytes=0, scratch_bytes=space, world_bytes=0, limits=budget,
                     lifecycle=storage, owner="places-runtime/" + revision)
        folder.mkdir(parents=True, exist_ok=True)
        immutable(folder / ".retain", pin_data("places-runtime", "Private binaries for " + revision,
                                                "Release after all dependent reviews and recovery checks close"))
        immutable(folder / "owner.json", json.dumps(dict(key=revision, family="places_integration")).encode())
        print("Staging", revision, "translation units", len(jobs), flush=True)
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            for index, _ in enumerate(pool.map(compile_unit, jobs), 1):
                if index % 20 == 0:
                    print("Compiled", index, "of", len(jobs), flush=True)
        for plan, objects in links:
            if not all(verified(obj) for obj in objects):
                raise ValueError("Unverified compiler output")
            binding, repair = dictionary_binding(plan.sdk, plan.target, plan.compiler, plan.flags, plan.env,
                                                 info["lock_sha256"])
            dll = folder / plan.output.name
            link_plan(plan, objects, binding, dll, dll.with_suffix(".log"))
            records = dict(plan.signatures, dictionary_binding=repair["object_sha256"])
            outputs[dll.name] = dict(sha256=digest(dll), sources=plan.signatures, binding_repair=repair,
                                     link_signature=hash_record(records))
            print("Linked", dll.name, flush=True)
        if revision != key(configurations(info)):
            raise ValueError("Changed native inputs during staging")
        admit(ROOT, report_bytes=0, scratch_bytes=128*1024, world_bytes=0, limits=limits())
        immutable(folder / "ready.json", json.dumps(dict(key=revision, admission=gate, outputs=outputs),
                                                   indent=2).encode())
        checked(revision)
        print("Verified both configurations", revision)


if __name__ == "__main__":
    stage()
