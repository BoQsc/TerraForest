# SPDX-License-Identifier: 0BSD
"""Open a pinned private Hollow Yew checkpoint with the game's own scene."""
import argparse
import datetime
import json
import io
import zipfile
from pathlib import Path
from yew_check import HOME, ROOT, M, CEILING, admit, ordinary_ancestors, digest, lab, parse_args
from storage_scan_session import scan_session
from run_godot_check import command_for, execute, hollow_yew_bytes, loading_experiment_limits

PRIOR = "20261228T182326003246Z"
NATIVE = ("world_runtime", "structures", "player_runtime")


class GenerationCPU:
    """Read cumulative CPU time only for the process owned by the runner."""

    def __init__(self, process, _folder):
        import ctypes
        self.api = ctypes.WinDLL("kernel32", use_last_error=True)
        self.api.OpenProcess.restype = ctypes.c_void_p
        self.handle = ctypes.c_void_p(self.api.OpenProcess(0x1000, False, process.pid))

    def close(self):
        import ctypes
        if not self.handle.value:
            return {"passed":False}
        try:
            values = [ctypes.c_uint64() for _ in range(4)]
            ok = self.api.GetProcessTimes(self.handle, *(ctypes.byref(v) for v in values))
            return {"passed":bool(ok), "kernel_us":values[2].value//10,
                    "user_us":values[3].value//10}
        finally:
            self.api.CloseHandle(self.handle)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--isolated-render", action="store_true")
    group.add_argument("--batch", action="store_true")
    group.add_argument("--generate", action="store_true")
    group.add_argument("--control", action="store_true")
    group.add_argument("--mounted-control", action="store_true")
    args = parser.parse_args()
    control = args.control or args.mounted_control
    generate = args.generate or control
    render, batch = args.isolated_render, args.batch
    previous = ROOT / "reports/checks" / PRIOR
    receipt = json.loads((previous/"run.json").read_bytes())
    if not receipt["result"]["passed"] or not receipt["result"]["private_desktop"]:
        raise ValueError("Unverified source")
    project = HOME / receipt["fixture"]
    private = project / "checkpoints" / PRIOR / "region.trw"
    ordinary_ancestors(private)
    if digest(private) != json.loads((previous/"results.json").read_bytes())["file_sha256"]:
        raise ValueError("Unexpected checkpoint")
    stamp = datetime.datetime.now(datetime.timezone.utc).strftime("%Y%m%dT%H%M%S%fZ")
    folder = ROOT / "reports/checks" / stamp
    engine = parse_args([])[0].godot
    cmd,_ = command_for(engine, "hollow_yew_generate" if generate else "hollow_yew_publish" if batch else "hollow_yew_game", folder, [], headless=not render)
    mode = "--yew-batch" if batch else "--yew-readonly"
    if generate:
        mode = "--yew-control" if args.control else "--yew-generate"
    cmd.append("--yew-mounted-control" if args.mounted_control else mode)
    if render:
        cmd[cmd.index("--fullscreen")] = "--windowed"
        cmd.append("--isolated-render")
    size = hollow_yew_bytes(cmd)
    if not size:
        raise ValueError("Unexpected launch arguments")
    gate = admit(ROOT, report_bytes=size, scratch_bytes=8*M if generate else 32768, world_bytes=0,
                 limits=loading_experiment_limits(cmd) if render else CEILING)
    companion = private.with_name("region.trw.regions")
    ordinary_ancestors(companion)
    ordinary_ancestors(companion / "blobs")
    descriptors = project / "scene_review"
    ordinary_ancestors(descriptors)
    descriptors.mkdir(exist_ok=True)
    inputs = [private, ROOT/"tests/hollow_yew_game.gd", ROOT/"demo/world.gd", ROOT/"demo/world.tscn",
              ROOT/"addons/world_runtime/world_services.gd", ROOT/"addons/house_lights/catalog.gd"]
    if render:
        inputs.extend([ROOT/"addons/volumetric_terrain/terrain.gdshader",
                       ROOT/"addons/world_ecosystem/ground_cover.gd", ROOT/"addons/world_ecosystem/woodland_mesh.gd"])
    if generate:
        inputs += [ROOT/"tests/hollow_yew_generate.gd",ROOT/"addons/world_runtime/generate_world_task.gd",
                   ROOT/"addons/world_runtime/custom_world_plan.gd"]
        preparation = descriptors / "generation" / stamp
        ordinary_ancestors(preparation)
        preparation.mkdir(parents=True,exist_ok=False)
        lab.immutable(preparation/"owner.json",json.dumps({"owner":stamp,"fixture":project.name}).encode())
    if batch:
        inputs += [ROOT/"tests/hollow_yew_publish.gd",ROOT/"tests/hollow_yew_native.gd",
                   ROOT/"addons/world_runtime/custom_world_plan.gd",ROOT/"addons/world_runtime/generate_world_task.gd"]
    inputs.extend(sorted((ROOT/"addons/addon_places/next/hollow_yew").glob("*.*")))
    for name in NATIVE:
        tag = f"addons/{name}/{name}.gdextension"
        dll = f"addons/{name}/bin/{name}.windows.template_debug.x86_64.dll"
        for item in (tag, dll):
            if digest(project/item) != receipt["files"][item]:
                raise ValueError("Incorrect private binary or descriptor")
            inputs.extend([project/item, ROOT/item])
        data = (project/tag).read_text().split("windows.release.")[0]
        data = data.replace("res://addons/", "res://"+project.relative_to(ROOT).as_posix()+"/addons/")
        target = descriptors/(name+".gdextension")
        lab.immutable(target, data.encode())
        inputs.append(target)
    overlay = io.BytesIO()
    with zipfile.ZipFile(overlay,"w") as archive:
        for name in NATIVE:
            archive.writestr(zipfile.ZipInfo(f"addons/{name}/{name}.gdextension"),
                             (descriptors/(name+".gdextension")).read_bytes())
        site="addons/addon_places/next/hollow_yew/site.gd"
        data=(ROOT/site).read_bytes()
        if data.count(b"const ENABLED = false") != 1:
            raise ValueError("Unexpected Places selection")
        if not args.mounted_control:
            data = data.replace(b"const ENABLED = false",b"const ENABLED = true")
        archive.writestr(zipfile.ZipInfo(site),data)
    if overlay.tell() > 12288:
        raise ValueError("Scene overlay too large")
    bundle = descriptors/("control.zip" if args.mounted_control else "bindings.zip")
    lab.immutable(bundle,overlay.getvalue())
    inputs.append(bundle)
    hashes = {str(f.relative_to(ROOT)):digest(f) for f in inputs}
    lab.immutable(descriptors/"owner.json",json.dumps({"source":PRIOR,"fixture":project.name}).encode())
    folder.mkdir()
    (folder/".retain").write_text("Hollow Yew game-scene review through integration decision.")
    print("Scene receipt",stamp,flush=True)
    banner = "GENERATION" if generate else "BATCH" if batch else "GAME"
    result = execute(cmd, folder, 480, f"HOLLOW YEW {banner} PASS", isolated_render=render,
                     process_observer=GenerationCPU if generate else None)
    result["passed"] = bool(result["passed"] and result.get("private_desktop") and
                            all(digest(ROOT/f)==value for f,value in hashes.items()))
    if batch and result["passed"]:
        observed=json.loads((folder/"results.json").read_bytes())
        result["passed"] = observed["digest"] == json.loads((previous/"results.json").read_bytes())["plan"]
    if generate:
        result["generation_files"] = {x.relative_to(preparation).as_posix():digest(x)
                                     for x in preparation.rglob("*") if x.is_file()}
        if result["passed"]:
            data = json.loads((preparation/"building_generation.json").read_bytes())
            expected = (50,82613,0) if control else (51,84573,2640)
            result["passed"] = data["ok"] and (data["buildings"],data["cells"],
                                data["checks"][-1].get("soil_cover",0)) == expected
    if not batch and not generate and result["passed"]:
        catalog = companion / "catalog.tfrc"
        inputs_after = json.loads((folder/"results.json").read_bytes())
        result["passed"] = (inputs_after["region_index"] == digest(catalog)
                            and not any((companion/"blobs").iterdir()))
        if render:
            pairs = inputs_after["pairs"]
            frames = inputs_after["views"]
            result["passed"] = (result["passed"] and set(pairs) == {"courtyard", "grounds", "overhead"}
                                and set(frames) == set(pairs) | {"stairs", "crypt", "player", "gate"}
                                and all(row["size"] == "(3840, 1080)" and
                                        digest(folder/(name+"-pair.jpg")) == row["hash"] for name,row in pairs.items())
                                and all(row["size"] == "(1920, 1080)" and
                                        digest(folder/(name+".jpg")) == row["hash"] for name,row in frames.items()))
    proof = dict(admission=gate, command=cmd, engine=digest(Path(engine)), files=hashes,
                 prior=PRIOR, utc=stamp, result=result)
    lab.immutable(folder/"run.json",json.dumps(proof,indent=2).encode())
    print("PASS" if result["passed"] else "FAIL",stamp,result.get("diagnostics",[])[:2])
    return int(not result["passed"])


if __name__=="__main__":
    with scan_session():
        raise SystemExit(main())
