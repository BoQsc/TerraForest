# SPDX-License-Identifier: 0BSD
"""Compare isolated trial receipts. Print metrics, never promote a build."""
import argparse
import hashlib
import json
from pathlib import Path
from statistics import median

CHECKS = Path(__file__).resolve().parents[2]/"reports/checks"


def load(stamp):
    path = (CHECKS/stamp).resolve()
    if path.parent!=CHECKS.resolve():
        raise ValueError(stamp)
    receipt = json.loads((path/"run.json").read_bytes())
    data = json.loads((path/"results.json").read_bytes())
    if not (receipt["result"]["passed"] and receipt["verified"] and receipt["result"]["private_desktop"]
            and data["failures"]==[]):
        raise ValueError("Invalid check "+stamp)
    if not receipt["result"]["isolated_render"]:
        if "--headless" not in receipt["command"]:
            raise ValueError("Expected protected headless or isolated render")
        return receipt, data
    if data["trial"]:
        shots = {"remapped": data["runs"]["remapped"]["render"], "profiles": data["profiles"]}
    else:
        shots = {"reference": data["runs"]["reference"]["render"]}
    for label, render in shots.items():
        if hashlib.sha256((path / (label+".jpg")).read_bytes()).hexdigest() != render["jpeg"]:
            raise ValueError("Capture changed "+label)
    return receipt, data


def comparison(tags):
    rows = [load(tag) for tag in tags]
    first, control = rows[0]
    if control["trial"] or not any(data["trial"] for _,data in rows):
        raise ValueError("Pass a baseline first, followed by at least one candidate")
    seen = {}
    rendered = first["result"]["isolated_render"]
    candidate = next(data for _,data in rows if data["trial"])
    for tag,(receipt,data) in zip(tags,rows):
        if receipt["result"]["isolated_render"] != rendered:
            raise ValueError("Compare headless and rendered checks separately")
        if data["trial"]:
            current = data["runs"]["remapped"]
            if (data["combinations"]!=131072 or current["version"]!=5 or
                current["snapshot"]!=candidate["runs"]["remapped"]["snapshot"] or
                current["stats"]["expanded_cells"]!=118 or current["stats"]["capacity_layers"]!=7):
                raise ValueError("Unexpected extended input or snapshot")
            if rendered and (data["stress_stats"]["capacity_layers"]!=200 or
                             data["stress_stats"]["cells"]!=200 or
                             any(data[k]["pixels"]!=candidate[k]["pixels"] for k in ("profiles","stress"))):
                raise ValueError("Diagnostic workload changed")
        manifest = (receipt["build"], receipt["files"])
        if seen.setdefault(data["trial"], manifest) != manifest:
            raise ValueError("Repeated check uses different binaries or inputs")
        if any(receipt[k]!=first[k] for k in ("engine","script")):
            raise ValueError("Mismatched driver or engine")
        if (first["files"].keys()!=receipt["files"].keys() or
                any(first["files"][p]!=value for p,value in receipt["files"].items() if not p.endswith(".dll"))):
            raise ValueError("Mismatched fixture")
        if data["codec"]!=control["codec"] or data["scenes"]!=control["scenes"]:
            raise ValueError("Old words, geometry, snapshots or work differ")
        print(tag,receipt["build"],"checks",data["checks"],"peak working set",receipt["result"]["resources"]["peak_working_set_bytes"])
        # Counters are cumulative. Each cycle publishes once on placement
        # and once on restore. The catalogue runs before the remapped case.
        jobs = 0
        for name in (["a","b","reference","remapped"] if data["trial"] else ["a","b","reference"]):
            r = data["runs"][name]
            old = control["runs"]["reference" if name=="remapped" else name]
            if old["geometry"]!=r["geometry"] or (
                name!="remapped" and any(old[k]!=r[k] for k in ("mesh","snapshot","version","snapshot_bytes"))):
                raise ValueError("Unexpected surface or storage change "+name)
            if name=="remapped":
                jobs += 2*sum(s["chunks"] for s in control["scenes"].values())
            jobs += 2*len(old["place"])*old["stats"]["chunks"]
            if (any(r["stats"][k]!=jobs for k in ("worker_jobs_submitted","worker_results_consumed","published_bakes")) or
                any(r["full"][k]!=old["full"][k] for k in ("faces","vertices","referenced")) or
                any(r["full"]["lod"][k]!=old["full"]["lod"][k] for k in ("index_bytes","lowest_triangles","levels","base_triangles","chunks_with_lods")) or
                any(r["stats"][k]!=old["stats"][k] for k in ("cells","triangles","chunks","mesh_chunks","collision_chunks","stale_bakes_rejected","worker_jobs")) or
                (rendered and any(r["render"][k]!=old["render"][k] for k in ("draws","primitives","pixels")))):
                raise ValueError("Mismatched work or pixels "+name)
            timings = [r[k][1:] for k in ("place","bake","save","load")]
            if any(len(series)!=16 for series in timings):
                raise ValueError("Workload length changed")
            metrics = []
            if rendered:
                v = r["render"]
                interval = sorted(v["interval"])
                metrics = ["CPU/GPU ms",median(v["cpu"]),median(v["gpu"]),
                           "p95/p99/max us",interval[60],interval[63],interval[-1],
                           "net objects",v["after"]["objects"]-v["before"]["objects"]]
            print(name,"place/bake/save/load us",*map(median,timings),"total us",sum(map(sum,timings)),
                  "cell bytes",r["stats"]["cell_bytes"],"snapshot",r["snapshot_bytes"],*metrics)
        if data["trial"] and rendered:
            print("texture bytes seven / 200",data["after_pack"]["tex"]-data["before_pack"]["tex"],
                  data["stress"]["after"]["tex"]-data["before_stress"]["tex"],
                  "bind us",data["bind_us"],data["stress_bind_us"])
    print("MATCH",len(control["scenes"]),"legacy buildings and",sum(s["cells"] for s in control["scenes"].values()),"cells")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("stamps",nargs="+")
    comparison(parser.parse_args().stamps)
