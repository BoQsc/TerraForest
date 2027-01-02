# SPDX-License-Identifier: 0BSD
"""Run the same world lifecycle for installed or privately staged Places in a runner-owned profile."""
import ctypes
from ctypes import wintypes
import datetime
import io
import json
from pathlib import Path
import re
import time
import uuid
import zipfile

import check
import capacity
import recipes
import review_inputs
import stage_runtime as native
from bootstrap_native import digest
from development_storage import admit
from storage_registry import pin_data
import places_review_storage as storage
from retained_artifacts import ordinary_ancestors
from run_godot_check import command_for, execute, parse_args
from runtime_slot import RuntimeSlot, runtime_processes
from storage_scan_session import scan_session
from windows_process_metrics import ProcessMetrics, ticks

ROOT = recipes.ROOT
CONFIGS = ("installed", "reference", "library", "debug", "release", "landscape", "encounters", "candidate")
# At creation the browser checks both ocean and buildable ground.
# A saved or replayed world owns the original terrain version instead.
GENERATORS = {"expedition":33, "metropolis":33, "island":38}


def scenario(args, prior):
    source = prior or {}
    if args.recipe is None:
        args.recipe = source.get("recipe","expedition")
    if args.seed is None:
        args.seed = source.get("seed",1703)
    if args.generator is None:
        # The four-turn mine regression and frozen road are terrain 35.
        default = 35 if args.mode in ("rotations","replay") else GENERATORS[args.recipe]
        args.generator = source.get("generator",default)


def benchmark_cpu(process, core):
    """Optional single-core controls only on a runner-owned CPU microbenchmark.
    Do not touch the parent, process priority, power settings or graphical runs.
    """
    if core is None:
        return None
    if not getattr(process, "private_desktop", False) or not 0 <= core < 64:
        raise ValueError("Invalid isolated CPU benchmark")
    kernel = ctypes.WinDLL("kernel32", use_last_error=True)
    mask = ctypes.c_size_t
    kernel.GetProcessId.argtypes = [wintypes.HANDLE]
    kernel.GetProcessAffinityMask.argtypes = [wintypes.HANDLE,ctypes.POINTER(mask),ctypes.POINTER(mask)]
    kernel.SetProcessAffinityMask.argtypes = [wintypes.HANDLE,mask]
    current, system = mask(),mask()
    h = process.handle
    if kernel.GetProcessId(h) != process.pid or not kernel.GetProcessAffinityMask(
            h, ctypes.byref(current), ctypes.byref(system)) or not current.value & (1 << core):
        raise ValueError("Benchmark core unavailable")
    original = current.value
    if not kernel.SetProcessAffinityMask(h,1 << core) or not kernel.GetProcessAffinityMask(
            h, ctypes.byref(current), ctypes.byref(system)) or current.value != 1 << core:
        raise ValueError("Cannot isolate single-thread CPU benchmark")
    return dict(core=core, originally_available=original, measured_mask=current.value)


class Cost:
    def __init__(self, process, folder, core=None, loader=False):
        from performance_lab import ClockSamples
        self.benchmark = benchmark_cpu(process, core)
        self.cpu = ProcessMetrics(process.pid)
        self.clocks = ClockSamples(process, folder)
        self.folder = folder
        self.loader = None
        if loader:
            from loader_cost import Interval
            self.loader = Interval(self.cpu)

    def close(self):
        try:
            values = [wintypes.FILETIME() for _ in range(4)]
            ok = self.cpu.kernel.GetProcessTimes(self.cpu.handle, *(ctypes.byref(v) for v in values))
            result = dict(self.clocks.close(), passed=bool(ok), benchmark=self.benchmark, kernel_us=ticks(values[2])//10,
                          user_us=ticks(values[3])//10)
            if self.loader:
                try:
                    result["loader"] = self.loader.close(self.folder)
                except (KeyError,ValueError,OSError) as exc:
                    result.update(passed=False,loader_error=str(exc))
            return result
        finally:
            self.cpu.close()


def setup(parser):
    parser.add_argument("identity", help="Compiled Place identity")
    parser.add_argument("mode", choices=[*storage.HEADLESS, *storage.RENDER])
    parser.add_argument("--config", choices=CONFIGS, default="installed")
    parser.add_argument("--planting-bake", help="Protected studio receipt for a private landscape planting sheet")
    parser.add_argument("--grove-build", help="Private vegetation build digest, only for a landscape reload")
    parser.add_argument("--providers", choices=tuple(review_inputs.PROVIDERS), help="Private save-component admission comparison")
    parser.add_argument("--bench-core",type=int,help="Pin just the private CPU microbenchmark process to this logical CPU")
    parser.add_argument("--prefetch", choices=tuple(review_inputs.STARTUP), help="Private texture loader comparison")
    parser.add_argument("--input-pairs", action="store_true", help="Repeat the two cold texture queues with the same model data")
    parser.add_argument("--support", choices=("existing", "revised"), help="Private Blackridge support comparison")
    parser.add_argument("--checkpoint", help="Pre-library read-only replay receipt")
    parser.add_argument("--connection-views", action="store_true", help="Frame the junction and the whole approach on a private reload")
    parser.add_argument("--preview-map", action="store_true", help="Verify actual browser map, cached plan and published gate")
    parser.add_argument("--route-msaa", choices=(4,8), type=int,
                        help="Higher multisampling in a private replay, for a paired graphics diagnostic")
    parser.add_argument("--snapshot", action="store_true", help="Reinspect, photograph or travel through an inspected private save without updating it")
    parser.add_argument("--phase-timing", action="store_true", help="Diagnostic only. Split frame intervals and main-thread cycles at process and pre-draw signals")
    parser.add_argument("--motion-stills", action="store_true", help="Record six full-size views after both trips")
    parser.add_argument("--object-profiles", choices=("original", "compiled"), help="Private object binding control")
    parser.add_argument("--control-build", help="Verified retained build for a native comparison")
    parser.add_argument("--changed-native", action="append", default=[], metavar="ADDON/FILE",
                        help="Exact list of native sources changed since the control, repeatable")
    parser.add_argument("--expect-edit", help="Inspect a completed tool edit against its pre-edit source")
    parser.add_argument("--source", help="Reuse a previous check's private profile, by successful receipt")
    parser.add_argument("--diagnose-layout", action="store_true", help="Record a bounded regional layout refusal as diagnostic evidence")
    parser.add_argument("--survey-case", action="append", default=[], help="Ordered recipe/seed for a private survey group")
    parser.add_argument("--seed", type=int, help="Defaults to the receipt seed or 1703")
    parser.add_argument("--generator", type=int, help="Defaults to the receipt or the selected browser preset")
    parser.add_argument("--recipe", choices=GENERATORS, help="Defaults to the receipt preset or expedition")


def published_baseline(record, results):
    # A previous browser run produced a validated world but exceeded its
    # private cache forecast. Allow its output only as a legacy input under
    # the revised allowance. Never convert that failed run to timing evidence.
    test = record["result"]
    observed = json.loads(results.read_bytes())
    return (record["mode"] == "generate" and record["config"] == "installed"
            and record.get("created_with_site") is False
            and 448*storage.M < record["used_before_receipt"][1] <= storage.FIXTURE_LIMIT
            and test["exit_code"] == 0 and not test["diagnostics"] and test["private_desktop"]
            and test["runtime_slot"]["qualified"] and test["required_text_found"]
            and not test["changed"] and not observed["failures"] and observed["private_profile"]
            and observed["publication"]["ok"] and observed["publication"]["slot"] == record["slot"]
            and observed["validation"]["ok"] and "complete" in observed["stages"])


def observed_edit(record, observed, prior):
    """Treat a completed private edit as a prediction to verify, never as a pass."""
    action = observed.get("removed")
    result = record["result"]
    fields = ("identity", "seed", "generator", "recipe", "profile", "slot", "created_with_site")
    if (record.get("source") != prior["utc"] or record["mode"] != "damage"
            or any(record[k] != prior[k] for k in fields) or not record["created_with_site"]
            or not result["private_desktop"] or not result["runtime_slot"]["qualified"]
            or result["changed"] or result["diagnostics"] or result["live_storage"]["reason"]
            or result["exit_code"] != 1 or result["passed"] or result["timed_out"] or result["cancelled"]
            or not observed["private_profile"] or "complete" not in observed["stages"]
            or not action or action != observed.get("repaired") or not action["salvage"]
            or observed["loaded"].get(action["asset"],0) <= 0 or observed["loaded"] != observed["expected"]
            or observed["failures"] != ["activation changed placement " + action["asset"]]):
        raise ValueError("No matching isolated tool edit for this profile")
    return action


def inspection_edit(stamp, prior):
    if not prior or not re.fullmatch(storage.STAMP, stamp):
        raise ValueError("Specify a private source and its edit receipt")
    path = storage.REPORTS / stamp / "run.json"
    ordinary_ancestors(path)
    record = json.loads(path.read_bytes())
    proof = path.with_name("results.json")
    ordinary_ancestors(proof)
    if record["utc"] != stamp or digest(proof) != record["files"]["results.json"]:
        raise ValueError("Unverified edit prediction")
    return observed_edit(record, json.loads(proof.read_bytes()), prior)


def source_receipt(stamp):
    if not re.fullmatch(storage.STAMP, stamp):
        raise ValueError("Invalid source receipt")
    path = storage.REPORTS / stamp / "run.json"
    ordinary_ancestors(path)
    record = json.loads(path.read_bytes())
    if not (record["utc"] == stamp and
            re.fullmatch("[0-9a-f]{32}", record["profile"]) and
            digest(path.with_name("results.json")) == record["files"]["results.json"]):
        raise ValueError("Unverified source receipt")
    if not record["result"]["passed"] and not published_baseline(record, path.with_name("results.json")):
        raise ValueError("Source did not publish a validated profile")
    return record


def grove_binding(revision, bindings):
    """Only allow both verified vegetation targets from the same source revision."""
    info = json.loads((ROOT/".build/native_toolchain.json").read_bytes())
    plans = [native.build_plan(t, "vegetation_runtime", info) for t in native.TARGETS]
    if revision != native.key(plans) or info["lock_sha256"] != digest(ROOT/"native_toolchain.lock.json"):
        raise ValueError("Vegetation stage differs from current sources")
    folder = storage.FIXTURES / "vegetation" / revision
    receipt = folder / "ready.json"
    ordinary_ancestors(receipt)
    proof = json.loads(receipt.read_bytes())
    descriptor = ROOT / "addons/vegetation_runtime/vegetation_runtime.gdextension"
    replacement = descriptor.read_bytes()
    paths = [descriptor, receipt]
    if proof["key"] != revision:
        raise ValueError("Incorrect vegetation receipt")
    for p in plans:
        dll = folder/p.output.name
        ordinary_ancestors(dll)
        row = proof["outputs"][dll.name]
        record = dict(p.signatures, dictionary_binding=row["binding_repair"]["object_sha256"])
        name = p.output.relative_to(ROOT).as_posix().encode()
        if (row["sources"] != p.signatures or digest(dll) != row["sha256"]
                or row["link_signature"] != native.hash_record(record) or replacement.count(name) != 1):
            raise ValueError("Unverified vegetation extension")
        replacement = replacement.replace(name, dll.relative_to(ROOT).as_posix().encode())
        paths.extend((dll, p.output))
    stream = io.BytesIO(bindings)
    with zipfile.ZipFile(stream, "a") as archive:
        archive.writestr(zipfile.ZipInfo(descriptor.relative_to(ROOT).as_posix()), replacement)
    return stream.getvalue(), paths


def planting_preview(home, stamp, bindings):
    """Use only the verified offline bake for this exact design, in a private overlay."""
    if not re.fullmatch(storage.STAMP, stamp):
        raise ValueError("Invalid planting receipt")
    folder = ROOT/"reports/places_studio"/home.name/stamp
    sheet, log, receipt = (folder/name for name in ("planting.res","console.log","run.json"))
    for path in (sheet,log,receipt):
        ordinary_ancestors(path)
    proof = json.loads(receipt.read_bytes())
    if (home/"landscaping.preview.json").exists():
        raise ValueError("A planting bake requires its exact landscaping.json, without a separate preview layout")
    source = f"PLANTING SOURCE res://{home.relative_to(ROOT).as_posix()}/ {digest(home/'planting.gd')} {digest(home/'landscaping.json')}"
    lines = log.read_text(encoding="utf-8").splitlines()
    if not (proof["result"]["passed"] and proof["result"]["private_desktop"] and
            "--planting-preview" in proof["command"] and source in lines and
            0 < sheet.stat().st_size <= 128 * 1024 and
            any(re.fullmatch(r"PLANTING [1-9][0-9]* roots "+digest(sheet), line) for line in lines)):
        raise ValueError("Missing or stale protected planting sheet")
    stream = io.BytesIO(bindings)
    paths = [sheet,log,receipt]
    with zipfile.ZipFile(stream, "a") as archive:
        archive.writestr(zipfile.ZipInfo((home/"planting.res").relative_to(ROOT).as_posix()),sheet.read_bytes())
    return stream.getvalue(), paths


def encounter_preview(home):
    """Only override the reviewed sites' static data inside the private runner."""
    items = recipes.inputs(check.catalogue()[0])
    files = recipes.outputs(items, preview_encounters=True)
    stream = io.BytesIO()
    with zipfile.ZipFile(stream, "w") as archive:
        for _spec, _, folder in items:
            site = recipes.LIB / folder / "site.gd"
            enabled = b"const ENABLED = true" in site.read_bytes()
            if site.parent != home and (not enabled or not (site.parent/"encounters.preview.json").exists()):
                continue
            if recipes.encounters.sheet(site.parent, True) is None:
                raise ValueError(f"Missing encounter sheet for {folder}")
            if not enabled:
                capacity.require_fit(capacity.plan(items,recipes.LIB,None,capacity.bundled(ROOT),(_spec["id"],)))
            data = files[site].replace(b"const ENABLED = false", b"const ENABLED = true")
            archive.writestr(zipfile.ZipInfo(site.relative_to(ROOT).as_posix()), data)
        if not archive.namelist():
            raise ValueError("No encounters.preview.json sheets")
    return stream.getvalue()


def landscape_preview(home):
    """Compile the next landscape against an admitted Place without changing its live bindings."""
    source = home / "landscaping.preview.json"
    if not source.exists():
        source = home / "landscaping.json"
    ordinary_ancestors(source)
    if not source.is_file() or b"const ENABLED = true" not in (home/"site.gd").read_bytes():
        raise ValueError("A landscape comparison needs landscaping.json and an active Place")
    items = recipes.inputs(check.catalogue()[0])
    spec, row, _ = next(item for item in items if recipes.LIB/item[2] == home)
    spec["revision"] += 1
    spec["landscape"] = json.loads(source.read_bytes())
    surface = home/"ground.preview.txt"
    if surface.exists():
        ordinary_ancestors(surface)
    recipes.validate_landscape_preview(home, row, spec, surface if surface.exists() else None)
    recipes.grove_budget(items)
    outputs = recipes.outputs(items)
    site = home/"site.gd"
    outputs[site] = outputs[site].replace(b"const ENABLED = false", b"const ENABLED = true")
    overlay = io.BytesIO()
    with zipfile.ZipFile(overlay, "w") as archive:
        for path in (site, home/"landscape.gd", recipes.LIB/"runtime/world_index.gd"):
            archive.writestr(zipfile.ZipInfo(path.relative_to(ROOT).as_posix()), outputs[path])
        if surface.exists():
            archive.writestr(zipfile.ZipInfo((home/"ground.gdshaderinc").relative_to(ROOT).as_posix()),surface.read_bytes())
    return overlay.getvalue()


def bundle(config, home, support, providers, control_build=None, changes=(), object_profiles=None, replay=None, prefetch=None):
    if config == "candidate":
        # Mount only this compiled site in the runner-owned process. Keep all
        # installed native libraries, registration and save verification intact.
        if any((support, providers, control_build, changes, object_profiles, replay, prefetch)):
            raise ValueError("A Place candidate uses unchanged installed libraries")
        build, paths, _, libraries = bundle("installed", home, None, None)
        source = home / "site.gd"
        data = source.read_bytes()
        if data.count(b"const ENABLED = false") != 1:
            raise ValueError("Review admitted sites using installed configuration")
        buf = io.BytesIO()
        with zipfile.ZipFile(buf, "w") as archive:
            archive.writestr(zipfile.ZipInfo(source.relative_to(ROOT).as_posix()),
                             data.replace(b"const ENABLED = false", b"const ENABLED = true"))
        return build, paths, buf.getvalue(), libraries
    if config == "encounters":
        if any((support, providers, control_build, changes, object_profiles, replay, prefetch)):
            raise ValueError("Encounter review uses installed libraries")
        build, paths, _, libraries = bundle("installed", home, None, None)
        return build, paths, encounter_preview(home), libraries
    if config == "landscape":
        if any((support, providers, control_build, changes, object_profiles, replay, prefetch)):
            raise ValueError("Landscape review uses unchanged installed libraries")
        build, paths, _, libraries = bundle("installed", home, None, None)
        return build, paths, landscape_preview(home), libraries
    staged = config != "installed"
    if (control_build or changes) and (not control_build or not changes or config in ("reference", "installed")):
        raise ValueError("A control requires staged libraries and an exact list of native changes")
    build, libraries = native.checked(control_build, controls=changes) if staged and config != "reference" else ("", {})
    expected = {}
    paths = []
    output = io.BytesIO()
    with zipfile.ZipFile(output, "w") as archive:
        for name in native.ADDONS:
            base = "terrain_core" if name == "volumetric_terrain" else name
            descriptor = f"addons/{name}/{base}.gdextension"
            paths.append(ROOT/descriptor)
            text = (ROOT/descriptor).read_text()
            for target in native.TARGETS:
                label = target.removeprefix("template_")
                match = re.findall(r'(?m)^windows\.' + label + r'\.x86_64\s*=\s*"res://([^"]+)"', text)
                if len(match) != 1:
                    raise ValueError("Unexpected extension target: "+descriptor)
                paths.append(ROOT/match[0])
                if libraries:
                    binary = libraries[target, name]
                    paths.append(binary)
                    if label == ("release" if config == "release" else "debug"):
                        expected[name] = "res://" + binary.relative_to(ROOT).as_posix()
                    text = text.replace("res://"+match[0], "res://"+binary.relative_to(ROOT).as_posix())
            if staged:
                # The editor executable selects the debug tag. A release ABI
                # smoke test must explicitly bind it to the release target.
                if config == "release":
                    text = text.replace(libraries["template_debug", name].relative_to(ROOT).as_posix(),
                                        libraries["template_release", name].relative_to(ROOT).as_posix())
                archive.writestr(zipfile.ZipInfo(descriptor), text.encode())
        for name, profiles, setting in (("addons/tf_runtime/engine/save_store.gd", review_inputs.PROVIDERS, providers),
                                        ("addons/world_runtime/world_persistence.gd", review_inputs.RECEIVER,
                                         "world" if providers=="world" else "existing" if providers else None),
                                        ("addons/exploration/coal_mine.gd", review_inputs.COAL, support),
                                        ("addons/world_runtime/startup_resources.gd", review_inputs.STARTUP, prefetch)):
            if not setting:
                continue
            if not staged:
                raise ValueError("The installed process has no overlays")
            source = ROOT / name
            paths.append(source)
            archive.writestr(zipfile.ZipInfo(name), review_inputs.bind(source.read_bytes(), profiles, setting))
        for name, blob in (replay or {}).items():
            archive.writestr(zipfile.ZipInfo(name), blob)
        if object_profiles:
            if not staged:
                raise ValueError("No overrides for installed runtime")
            path = "addons/addon_places/runtime/recipe.gd"
            archive.writestr(zipfile.ZipInfo(path), review_inputs.bind(
                (ROOT/path).read_bytes(), review_inputs.OBJECTS, object_profiles))
            if object_profiles == "original":
                path = home / "fixtures.gd"
                text = path.read_bytes().decode().replace("\r\n","\n")
                row = next(line for line in text.splitlines() if line.startswith("const PROFILES = "))
                source = json.loads(row.split(" = ", 1)[1])
                original = {key: values[:3] for key, values in source.items()}
                archive.writestr(zipfile.ZipInfo(path.relative_to(ROOT).as_posix()),
                                 text.replace(row, "const PROFILES = " + recipes.literal(original)).encode())
        if staged:
            site = home / "site.gd"
            data = site.read_bytes()
            if data.count(b"const ENABLED = false") + data.count(b"const ENABLED = true") != 1:
                raise ValueError("Unexpected compiled Place switch")
            if config in ("debug", "release"):
                data = data.replace(b"const ENABLED = false", b"const ENABLED = true")
            elif config == "library":
                # Suppress this specific entry for the original map in a
                # cold survey, even after it has passed world admission.
                data = data.replace(b"const ENABLED = true", b"const ENABLED = false")
            archive.writestr(zipfile.ZipInfo(site.relative_to(ROOT).as_posix()), data)
    return build, paths, output.getvalue() if staged else b"", expected


def inputs(home):
    paths = [ROOT / "tests/places_integration.gd", ROOT / "tests/package_save_retention.gd", ROOT / "project.godot", ROOT / "addons/tf_runtime/engine/save_store.gd", Path(__file__), Path(review_inputs.__file__),
             ROOT / "tools/places_review_storage.py", ROOT / "demo/worlds.gd", ROOT / "demo/world_launch.gd",
             ROOT / "demo/world_creation_panel.gd", ROOT / "addons/player_runtime/player_view.gd",
             ROOT / "addons/player_runtime/entry_fly_in.gd",
             ROOT / "addons/world_ecosystem/ground_cover.gd", ROOT / "addons/world_ecosystem/world_ecosystem.gd",
             ROOT / "addons/vegetation_runtime/vegetation_runtime.gdextension",
             *(ROOT / f"addons/vegetation_runtime/bin/vegetation_runtime.windows.{target}.x86_64.dll"
               for target in native.TARGETS),
             ROOT / "demo/world.gd", ROOT / "demo/controller.gd", ROOT / "addons/exploration/coal_mine.gd",
             ROOT / "addons/exploration/generation.gd", ROOT / "addons/exploration/cave_layouts.gd"]
    for folder in (recipes.LIB/"runtime", home, ROOT/"addons/world_runtime", ROOT/"addons/structures",
                   ROOT/"addons/volumetric_terrain", ROOT/"addons/house_lights", recipes.LIB/"tools"):
        paths.extend(path for path in folder.glob("*") if path.suffix in
                     (".gd", ".tres", ".res", ".gdshader", ".gdshaderinc", ".json"))
    return paths


def run(args):
    return int(not execute_review(args)["result"]["passed"])


def execute_review(args, *, replay_conditions=None):
    if replay_conditions is not None and (args.mode!="replay" or args.phase_timing or args.route_msaa):
        raise ValueError("External conditions apply only to ordinary protected replays")
    with RuntimeSlot(ROOT, exclusive=True, timeout=3600), scan_session():
        rows = check.catalogue()[0]
        items = recipes.inputs(rows)
        selected = [(s, recipes.LIB/f) for s, _, f in items if s["id"] == args.identity]
        prior = source_receipt(args.source) if args.source else None
        scenario(args,prior)
        if len(selected) != 1 or not 0 <= args.seed <= 2147483647 or not 29 <= args.generator <= 38:
            raise ValueError("Choose one compiled Place, seed and supported generator")
        spec, home = selected[0]
        if args.config == "encounters" and args.mode not in ("occupied", "encounters"):
            raise ValueError("Encounter previews require temporary headless checks")
        if args.mode in ("occupied", "encounters") and (prior or args.config not in ("installed", "encounters")):
            raise ValueError("Use a fresh private memory-only profile")
        if args.config == "landscape" and args.mode not in ("inspect","resume","interact","recreate","survey","validate","contacts"):
            raise ValueError("Choose a scoped landscape review")
        if args.config in ("debug", "release", "candidate"):
            capacity.require_fit(capacity.plan(items,recipes.LIB,None,capacity.bundled(ROOT),(args.identity,)))
        if args.diagnose_layout and (args.mode!="survey" or args.config not in ("library","debug")):
            raise ValueError("Layout refusal diagnostics need a private survey")
        if args.expect_edit and (args.mode != "inspect" or not prior):
            raise ValueError("Edit predictions require inspection of a verified source")
        if args.mode in storage.REGRESSION and (args.config!="installed" or prior or args.support or args.providers or args.prefetch):
            raise ValueError("Ordinary regression checks use a fresh installed profile")
        if args.mode == "replay":
            if args.config not in ("debug", "release") or not args.checkpoint:
                raise ValueError("Choose a private checkpoint and staged configuration")
            if prior and (prior["mode"] != "replay" or "created_with_site" in prior or
                          prior["config"] != args.config or (storage.PROFILES/prior["profile"]/
                          "Godot/app_userdata/TerraForest/worlds").exists()):
                raise ValueError("Replay may reuse only a private graphics cache from the same configuration")
        elif args.checkpoint:
            raise ValueError("Only a replay may load a regional checkpoint")
        if args.mode=="recreate" and b"const ENABLED = true" not in (home/"site.gd").read_bytes():
            raise ValueError("Recreation needs an admitted Place in ordinary generation")
        if args.connection_views and args.mode != "resume":
            raise ValueError("Use --connection-views on a rendered reload")
        if args.preview_map and (args.mode not in ("create","resume","recreate")
                                 or args.mode=="resume" and (not prior or not prior.get("created_with_site"))):
            raise ValueError("Check preview in a rendered creation or a published private Place")
        if args.route_msaa is not None and args.mode != "replay":
            raise ValueError("Only a protected read-only replay may override multisampling")
        if prior and prior.get("snapshot"):
            raise ValueError("Continue with the original inspection after a read-only journey")
        if args.snapshot:
            check_snapshot(args,prior,(prior or {}).get("world_digest"))
        if args.phase_timing and args.mode not in ("travel","replay"):
            raise ValueError("Phase probes require a complete motion diagnostic")
        if args.motion_stills and args.mode not in ("travel", "replay"):
            raise ValueError("Use --motion-stills with a trip")
        if args.bench_core is not None and (args.mode not in ("compat","scatter","fixtures","placement","providers","catalogue","rotations","inputio","limits")
                                            or not 0 <= args.bench_core < 64):
            raise ValueError("Select one valid logical core for a CPU-only microbenchmark")
        if args.object_profiles and args.mode != "fixtures":
            raise ValueError("Object controls are for fixture benchmarks only")
        if args.recipe == "island" and args.generator != 38:
            raise ValueError("The island creation form uses generator 38")
        if prior and (prior["identity"], prior["seed"], prior["generator"], prior.get("recipe","expedition")) != (
                args.identity, args.seed, args.generator, args.recipe):
            raise ValueError("Mismatched Place, seed or generator")
        if args.mode in ("inspect","interact","resume","travel","switch","damage",*storage.SPRINTS) and (
                not prior or "created_with_site" not in prior):
            raise ValueError("A successful ordinary world-creation receipt is required")
        if args.mode in ("create","generate") and prior and "created_with_site" in prior:
            raise ValueError("A saved profile cannot be reused for a second creation")
        # A previous nonexclusive launch can still be active when the gate is reserved.
        deadline = time.monotonic()+300
        while runtime_processes():
            if time.monotonic() > deadline:
                raise OSError("Runtime already in use, no new process launched")
            time.sleep(.5)
        return launch(args, spec, home, prior, replay_conditions=replay_conditions)


def browser_slot(mode, profile, prior, config):
    stem = "Places_" + profile[:16]
    slot = prior["slot"] if prior else stem
    if slot not in (stem, stem+"_2", stem+"_3"):
        raise ValueError("Invalid private slot")
    if slot == stem+"_3" and prior.get("sibling") != stem:
        raise ValueError("Missing original control for the third slot")
    if mode == "recreate":
        if config not in ("installed", "landscape") or not prior or not prior.get("created_with_site"):
            raise ValueError("Recreation needs an original private Place profile and installed libraries")
        if slot == stem:
            return stem+"_2", stem
        if slot == stem+"_2" and prior.get("sibling")==stem and config=="landscape":
            return stem+"_3", stem
        raise ValueError("No unused comparison slot for this private profile")
    return slot, stem if slot != stem else ""


def retained_controls(profile, slot, stem):
    """Seal both earlier saves, including their sidecars, for a third visual revision."""
    if not stem:
        return {}
    controls = [stem, stem+"_2"] if slot == stem+"_3" else [stem]
    return {name: immutable_world(profile, name) for name in controls}


def validate_route(mode, prior, last):
    if mode != "flats":
        return
    # The expedition style has no city district, even if a village apartment
    # model happens to share a name with a city landmark.
    if prior.get("recipe","expedition") == "expedition" or (
            "landmarks" in last and 3000 not in last["landmarks"]):
        raise ValueError("The apartment sprint needs Foundry Court (3000). Choose an island or metropolis receipt.")


def check_snapshot(args, prior, fingerprint):
    """Only revisit the exact world that the ordinary saved-game reader inspected."""
    # A retained first island can cease to be Last World after its matched
    # sibling is made. Read it directly for stills without changing either save.
    # An installed reader may also photograph the original after a private
    # landscape inspection. The digest check still binds the exact same bytes.
    photos = args.mode=="resume" and args.config=="installed"
    compatible = {args.config, "landscape"} if photos else {args.config}
    if ((args.mode not in ("travel","inspect") and not photos) or not prior or prior["mode"]!="inspect" or
            not prior.get("created_with_site") or prior["config"] not in compatible or
            not fingerprint or fingerprint!=prior.get("world_digest")):
        raise ValueError("A read-only visit needs an unchanged inspection from a compatible reader")


def world_files(profile, slot):
    """Fingerprint the inactive runner world and every original archive sidecar."""
    root = storage.PROFILES / profile / "Godot/app_userdata/TerraForest/worlds"
    ordinary_ancestors(root)
    if not (root/(slot+".trw")).is_file():
        raise ValueError("Missing original private world")
    files = {}
    for member in sorted(root.glob(slot+".*")):
        ordinary_ancestors(member)
        for file in [member] if member.is_file() else sorted(member.rglob("*")):
            ordinary_ancestors(file)
            if file.is_file():
                files[file.relative_to(root).as_posix()]=digest(file)
    return files


def immutable_world(profile, slot):
    return native.hash_record(world_files(profile, slot))


def measure_replay(execution, conditions):
    """Allow an attended lab to bracket each launch and record its conditions.
    Nothing in the CLI, a save or a Place can install a controller. Returning
    from the protected runner or raising must always close the window.
    """
    if conditions is None:
        return execution(None)
    try:
        result = execution(conditions.acquire)
    finally:
        conditions.release()
    result["replay_conditions"] = conditions.receipt()
    if not result["replay_conditions"].get("restored",False):
        result["passed"]=False
    return result


def launch(args, spec, home, prior, *, replay_conditions=None):
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    report = storage.REPORTS / stamp
    work = storage.FIXTURES / stamp
    mode = args.mode
    profile = prior["profile"] if prior else uuid.uuid4().hex
    slot, sibling = browser_slot(mode, profile, prior, args.config)
    retained = retained_controls(profile, slot, sibling)
    render = mode in storage.RENDER
    sprint = mode in storage.SPRINTS
    if mode == "flats":
        validate_route(mode, prior, json.loads((storage.REPORTS / prior["utc"] / "results.json").read_bytes()))
    before = immutable_world(profile, slot) if sprint or args.snapshot else None
    if args.snapshot:
        check_snapshot(args,prior,before)
    engine = parse_args([])[0].godot
    extra = ["--places-mode="+mode, "--places-profile="+profile, "--lab-exclusive-runtime", "--lab-runtime-watch"]
    if render:
        extra.append("--isolated-render")
        # Offscreen sessions skip the entry animation unless a check opts in.
        if mode in ("create", "recreate", "resume") and (home / "starts.json").is_file():
            extra.append("--wakeup-test")
    extra.extend(storage.sprint_flags(mode,slot))
    extra.extend(storage.STARTUP_MODES.get(mode,[]))
    test = storage.REGRESSION.get(mode, "places_integration")
    command, _ = command_for(engine, test, report, extra, headless=not render)
    plan = storage.request(command)
    if not plan:
        raise ValueError("Invalid isolated Places command")
    checkpoint, overlay, legacy = None, {}, []
    if args.checkpoint:
        import route_fixture
        checkpoint, overlay, legacy = route_fixture.open_legacy(args, home)
        legacy.append(Path(route_fixture.__file__))
    if args.input_pairs:
        if (mode!="inputio" or args.config!="reference" or args.prefetch not in ("serialized","guarded","owner")
                or args.checkpoint or args.source):
            raise ValueError("Compare the isolated cold input queues on an original reader")
        loader = ROOT/"addons/world_runtime/startup_resources.gd"
        overlay["addons/addon_places/tools/previous_queue.gd"] = review_inputs.bind(
            loader.read_bytes(),review_inputs.STARTUP,"existing")
    build, files, bindings, libraries = bundle(args.config, home, args.support, args.providers,
                                                args.control_build, args.changed_native, args.object_profiles, overlay, args.prefetch)
    if args.planting_bake:
        if args.config != "landscape":
            raise ValueError("A planting preview requires a private landscape comparison")
        bindings, checked_paths = planting_preview(home, args.planting_bake, bindings)
        files.extend(checked_paths)
    if args.grove_build:
        if args.config != "landscape" or mode not in ("inspect", "resume", "interact"):
            raise ValueError("Choose a private landscape reload for a vegetation stage")
        bindings, checked_paths = grove_binding(args.grove_build, bindings)
        files.extend(checked_paths)
    files.extend(legacy)
    if args.survey_case:
        import survey_review
        cases = survey_review.requested(args,spec)
        files.extend([Path(survey_review.__file__), Path(survey_review.play_review.__file__)])
    if mode in ("textureio","prefetchio","inputio","validate"):
        files.append(Path(__file__).with_name("loader_cost.py"))
    if sprint:
        files.extend(ROOT / "tests" / f for f in ("walking_performance.gd","vegetation_gameplay.gd"))
        files.append(Path(__file__).with_name("sprint_review.py"))
    if mode in storage.REGRESSION:
        files.append(ROOT / "tests" / (test+".gd"))
        if mode=="coalmine":
            files.extend(ROOT/"tests"/f for f in ("exploration_layouts.gd", "terrain_block_contract.gd"))
    files.extend(inputs(home))
    if mode in ("occupied", "encounters"):
        for _, _, folder in recipes.inputs(check.catalogue()[0]):
            files.extend(f for f in (recipes.LIB/folder).glob("*") if f.suffix in (".gd",".tres",".res",".json"))
        files += [recipes.LIB/"tools/encounters.py", Path(recipes.__file__)]
        files += [ROOT/"addons/characters/runtime"/name for name in
                  ("zombie_population.gd","zombie_world.gd","zombie_sleeper.gd","zombie_a.gd","assets/ZombieA.res","assets/Zombie.sleepers.res")]
    if args.config == "landscape":
        files += [recipes.LIB/"kits/woodland.gd", Path(recipes.__file__)]
        if (home/"ground.preview.txt").exists():
            files.append(home/"ground.preview.txt")
    hashed = {f.relative_to(ROOT).as_posix(): digest(f) for f in set(files)}
    gate = admit(ROOT, limits=storage.limits(), **storage.reservation(plan))
    data = dict(utc=stamp, mode=mode, identity=spec["id"], marker=spec["marker"], seed=args.seed, grove_build=args.grove_build or "",
                planting_bake=args.planting_bake or "",
                connection_views=args.connection_views,
                object_profiles=args.object_profiles, motion_stills=args.motion_stills, bench_core=args.bench_core,
                phase_timing=args.phase_timing, snapshot=args.snapshot,
                prefetch=args.prefetch, input_pairs=args.input_pairs, diagnose_layout=args.diagnose_layout, route_msaa=args.route_msaa or 0, preview_map=args.preview_map or mode=="recreate",
                libraries=libraries, control_build=args.control_build, changed_native=sorted(args.changed_native),
                generator=args.generator, recipe=args.recipe, support=args.support, providers=args.providers, profile=profile, config=args.config, build=build, source=args.source,
                slot=slot, sibling=sibling, retained=retained, enabled=args.config in ("debug", "release", "encounters", "candidate") or
                (args.config!="library" and b"const ENABLED = true" in (home/"site.gd").read_bytes()))
    if args.survey_case:
        data["survey_cases"] = cases
    if checkpoint:
        data["checkpoint"] = checkpoint
    if args.snapshot:
        data["read_only_world"] = before
    if sprint:
        data["read_only_world"]=before
        if prior["created_with_site"] and not data["enabled"]:
            raise ValueError("This read-only world requires its content catalogue")
    elif mode in ("create","generate","recreate"):
        data["created_with_site"] = data["enabled"]
    elif prior and "created_with_site" in prior:
        data["created_with_site"] = prior["created_with_site"]
        last = json.loads((storage.REPORTS / prior["utc"] / "results.json").read_bytes())
        if "removed" in last:
            data["removed"] = last["removed"]
        if args.expect_edit:
            if "removed" in data:
                raise ValueError("This source already has a verified removal")
            data["removed"] = inspection_edit(args.expect_edit, prior)
            data["edit_prediction"] = args.expect_edit
        if mode == "damage" and "removed" in data:
            raise ValueError("The reviewed prop was already removed from this private slot")
        if "collected_supply" in last:
            data["expected_supply"] = last["collected_supply"]
        if "opened" in last:
            data["expected_open"] = {key: pos["pose"] for key, pos in last["opened"].items()}
        if "library_at_exit" in last:
            data["expected_library"] = last["library_at_exit"]
        if data["created_with_site"] and not data["enabled"]:
            raise ValueError("Cannot open a newer world in a runtime without its content")
    report.mkdir(parents=True)
    work.mkdir(parents=True)
    if not prior:
        plan["profile"].mkdir(parents=True)
        native.immutable(plan["profile"]/"owner", profile.encode())
    native.immutable(report/".retain", pin_data(spec["id"], "Places lifecycle, compatibility and paired cost evidence",
                                             "Release after the paired checks and visual review close"))
    native.immutable(work/"owner.json", json.dumps(data).encode())
    if bindings:
        native.immutable(work/"bindings.zip", bindings)
    print("Places", mode, args.config, stamp, flush=True)
    budget = storage.LiveBudget(gate)
    if budget.reason:
        raise OSError(budget.reason)
    def observer(process, folder):
        cost = Cost(process, folder, args.bench_core, mode in ("textureio","prefetchio","inputio","validate"))
        budget.observe(cost.cpu.handle)
        return cost
    success = test.upper()+" checks=" if mode in storage.REGRESSION else "PLACES INTEGRATION PASS"
    if sprint:
        success="WALKING_LAB_COMPLETE"
    def protected(prepare):
        return execute(command, report, 800, success, isolated_render=render,
                       process_observer=observer, cancel_requested=budget.stop,
                       require_resource_budget=render, pre_launch=prepare)
    result = measure_replay(protected, replay_conditions)
    budget.refresh()
    result["live_storage"] = budget.report()
    result["changed"] = [name for name, old in hashed.items() if digest(ROOT/name) != old]
    if sibling and retained != retained_controls(profile, slot, sibling):
        result["changed"].append("original runner world")
    if mode=="inspect" and result["passed"]:
        data["world_digest"]=immutable_world(profile,slot)
    if (sprint or args.snapshot) and before != immutable_world(profile,slot):
        result["changed"].append("read-only runner world")
    if sprint:
        import sprint_review
        if result["passed"]:
            try:
                summary=sprint_review.read(report,mode,slot,plan["profile"])
                native.immutable(report/"results.json",json.dumps(summary).encode())
            except (OSError,ValueError,TypeError,KeyError) as error:
                result["diagnostics"].append("Sprint audit: "+str(error))
                result["passed"]=False
    used = storage.totals()
    if mode in storage.REGRESSION and result["passed"]:
        console = (report/"console.log").read_text(encoding="utf-8", errors="replace")
        counts = re.findall("(?m)^"+re.escape(success)+r"([1-9][0-9]*) failures=0$",console)
        if len(counts)==1:
            native.immutable(report/"results.json",json.dumps(dict(mode=mode, checks=int(counts[0]), failures=[])).encode())
        else:
            result["passed"] = False
    outputs = {p.name:digest(p) for p in report.glob("*") if p.is_file()}
    report_limit, fixture_limit = budget.report_limit, budget.fixture_limit
    result["passed"] = bool(result["passed"] and result.get("private_desktop") and not result["changed"]
                            and "results.json" in outputs and used[0]+256*1024 <= report_limit
                            and used[1] <= fixture_limit and not budget.reason and result["runtime_slot"].get("qualified"))
    artifacts = {p.name: digest(p) for p in work.glob("*.json")}
    proof = dict(data, command=command, engine=digest(Path(engine)), admission=gate, inputs=hashed, fixtures=artifacts,
                 source_unchanged=not result["changed"], runtime_isolation_required=True,
                 files=outputs, used_before_receipt=used, result=result)
    native.immutable(report/"run.json", json.dumps(proof, separators=(",", ":")).encode())
    print("PASS" if result["passed"] else "FAIL", stamp, used, result.get("diagnostics", [])[:2],
          result.get("launch_error"), result["changed"][:2])
    return proof
