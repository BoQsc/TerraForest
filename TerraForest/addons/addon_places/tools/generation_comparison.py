# SPDX-License-Identifier: 0BSD
"""Compare the actual generation products of one independent Place across runs."""
import hashlib
import json
from statistics import median

import runtime_review as review
from bootstrap_native import digest
from retained_artifacts import ordinary_ancestors

FILES = ("house_sleepers", "exploration", "outdoor_objects", "door_reinforcement",
         "container_locks", "house_lights", "building_parking")


def stable(value):
    """Prune measurement fields. Preserve operation counts, order, poses and identifiers."""
    if isinstance(value, dict):
        return {key: stable(item) for key, item in value.items()
                if key not in {"microseconds", "milliseconds", "peak_native_state_bytes"}
                and not key.endswith("_us")}
    if isinstance(value, list):
        return [stable(item) for item in value]
    return value


def signature(value):
    payload = json.dumps(stable(value), sort_keys=True, separators=(",", ":"), allow_nan=False)
    return hashlib.sha256(payload.encode()).hexdigest()


def task_costs(stats,measure,assets):
    # Older reports measured the entire process, including the private DLL
    # mount. Reject mixed runs rather than comparing unlike time windows.
    if "cpu_window" not in stats and "loader" not in measure:
        return {}
    sample=measure["loader"]
    start,end=stats["cpu_window"]
    cpu=sample["cpu_us"]
    cycles=sample["cycles"]
    if (sample["elapsed_us"]!=end-start or abs(end-start-stats["elapsed_us"])>75000
            or not 0<cpu[0]<=cpu[1] or not 0<cycles[0]<=cycles[1]
            or assets["started"]!=assets["completed"] or not 0<=assets["peak_pending"]<=4):
        raise ValueError("Incomplete task work or timing window")
    return dict(task_cpu_low_s=cpu[0]/1e6,task_cpu_high_s=cpu[1]/1e6,
                task_cycles_low_M=cycles[0]/1e6,task_cycles_high_M=cycles[1]/1e6,
                assets_loaded=assets["completed"],render_models=assets["render_models"],
                render_setup_ms=assets["render_prepare_ms"])


def read_run(stamp, spec):
    record = review.source_receipt(stamp)
    result = record["result"]
    if not (record["mode"] == "validate" and record["identity"] == spec["id"]
            and result["passed"] and result["private_desktop"] and result["runtime_slot"]["qualified"]
            and not result["changed"] and not result["resources"]["exceeded"]):
        raise ValueError(f"{stamp}: not an eligible temporary creation")
    stats = json.loads((review.storage.REPORTS / stamp / "results.json").read_bytes())
    directory = review.storage.FIXTURES / stamp

    def fixture(name):
        path = directory / (name+".json")
        ordinary_ancestors(path)
        if record.get("fixtures", {}).get(path.name) != digest(path):
            raise ValueError(f"{stamp}: unsigned or changed {path.name}")
        data = json.loads(path.read_bytes())
        if not data.get("ok", True):
            raise ValueError(f"{stamp}: unsuccessful {path.name}")
        return data

    plan = fixture("generation_plan_identity")
    requested = record["enabled"] and record["generator"] >= spec["minimum_generator"]
    if (stats["failures"] or not stats["published"] or not stats["private_profile"] or plan["cache_hit"]
            or not fixture("arrival_validation")["ready"]
            or (plan["seed"], plan["generator"]) != (record["seed"], record["generator"])):
        raise ValueError(f"{stamp}: incomplete, warm or mismatched generation")
    grading = fixture("earthworks_bake")
    buildings = fixture("building_generation")
    water = fixture("generated_lakes_bake")
    checks = buildings["checks"]
    original = [row for row in checks if row["label"] != spec["label"]]
    addition = [row for row in checks if row["label"] == spec["label"]]
    if len(checks) != buildings["buildings"] or len(addition) != int(requested):
        raise ValueError(f"{stamp}: missing or duplicate building")
    outputs = {name: fixture(name) for name in FILES}
    beach = outputs["outdoor_objects"].get("terraforest.desert_content.beach", {})
    rejected = beach.get("coastal_filter_counts", [0]*6)
    if len(rejected) != 6 or any(type(n) is not int or n < 0 for n in rejected):
        raise ValueError(f"{stamp}: invalid coastal survey counts")
    # Keep every selected pose, ID, sampling count, accepted and rejected
    # total in the comparison. Track reasons separately as operation costs.
    if "coastal_filter_counts" in beach:
        beach["coastal_filter_counts"] = [sum(rejected[:-1]),rejected[-1]]
    normal = {name: signature(output) for name, output in outputs.items()}
    normal.update(navigation=stats["navigation"], roads=stats["roads"],
                  places=stats["places"]-int(requested), checks=signature(original),
                  options=signature(plan["options"]), water=signature({k:v for k,v in water.items()
                    if k not in ("steps", "slices")}))
    measure = result["process_observer"]
    if not measure["passed"]:
        raise ValueError("Missing CPU measurements")
    ram = result["resources"]["peak_private_commit_bytes"]
    total = measure["user_us"]+measure["kernel_us"]
    costs = dict(cpu_s=total/1e6, task_s=stats["elapsed_us"]/1e6, grading_ms=grading["worker_ms"],
                 us_per_edit=grading["worker_ms"]*1000/grading["completed"],
                 buildings_ms=buildings["profile"]["total_us"]/1000,
                 lot_ms=sum(row["microseconds"] for row in addition)/1000,
                 peak_process_MiB=ram/2**20, peak_engine_MiB=stats["peak_bytes"]/2**20,
                 objects_at_start=stats["before"]["objects"], objects_at_exit=stats["after"]["objects"],
                 max_stage_objects=max(row[2] for row in stats["stages"].values()),
                 water_steps=water["steps"], water_slices=water["slices"])
    costs.update(task_costs(stats,measure,plan.get("independent_resources",{})))
    costs.update({f"coast_reject_{k}": n for k,n in enumerate(rejected[:-1])})
    work = dict(lots=buildings["buildings"], cells=buildings["cells"], edits=grading["completed"],
                models=stats["models"], props=sum(stats.get("loaded", {}).values()),
                roads=stats["roads"], markers=stats["places"])
    generated = dict(work=work, digest=plan["digest"], marker=stats["marker"],
                     contacts=signature(addition), props=signature(stats.get("loaded", {})))
    return record, normal, generated, costs


def validate_inputs(records):
    """Compare every executable and authoring input before interpreting time differences."""
    readings = {}
    seen = {}
    for record in records:
        # A reference run uses the installed DLLs. Its counterpart adds
        # private staged DLLs. Check both sets by hash within their arms.
        candidate = record["enabled"]
        config = record["config"]
        if (config!="debug" if candidate else config not in ("library","reference")):
            raise ValueError(f"{record['utc']}: unmatched generation reader")
        if record["result"]["live_storage"]["reason"]:
            raise ValueError(f"{record['utc']}: storage check failed")
        shared = {key:record[key] for key in ("seed","generator","recipe","engine","identity",
                 "marker","support","providers","prefetch","changed_native","object_profiles")}
        shared["project"] = {path:digest for path,digest in record["inputs"].items()
                             if not path.startswith(".build/places_integration/runtime/")}
        if seen and seen!=shared:
            raise ValueError(f"{record['utc']}: changed inputs during generation comparison")
        seen = shared
        state = config, record["build"], record["libraries"], record["inputs"]
        if state != readings.setdefault(candidate,state):
            raise ValueError(f"{record['utc']}: different runtime within a generation variant")
    if len(readings)!=2 or (readings[False][0]=="library" and readings[False][1:]!=readings[True][1:]):
        raise ValueError("Both arms must use the same staged runtime for a Place comparison")
    order = "".join("B" if record["enabled"] else "A" for record in records)
    if order!="AAABABAB":
        raise ValueError("Use two controls followed by three full generation pairs")


def report(spec, stamps, strict=False):
    if len(stamps) < 3 or sorted(set(stamps)) != stamps:
        raise ValueError("Provide two controls first and then one or more comparisons in time order")
    rows = [read_run(stamp, spec) for stamp in stamps]
    if strict or (len(rows)==8 and all("task_cpu_low_s" in row[3] for row in rows)):
        validate_inputs([row[0] for row in rows])
    first, ordinary = rows[0][:2]
    by_variant = {}
    metrics = {}
    for record, shared, generated, costs in rows:
        stamp = record["utc"]
        if any(record[key] != first[key] for key in ("seed", "generator", "recipe", "engine", "identity")):
            raise ValueError(f"{stamp}: different inputs")
        variant = "B" if record["enabled"] else "A"
        if costs.keys() != rows[0][3].keys():
            raise ValueError(f"{stamp}: incompatible task counters")
        for field in ("assets_loaded","render_models"):
            if costs.get(field)!=rows[0][3].get(field):
                raise ValueError(f"{stamp}: mismatched startup asset count {field}")
        if shared != ordinary:
            changed = [key for key, value in ordinary.items() if shared.get(key) != value]
            raise ValueError(f"{stamp}: unexpected change outside the selected Place in {changed}")
        if generated != by_variant.setdefault(variant, generated):
            changed = [key for key in generated if generated[key] != by_variant[variant][key]]
            raise ValueError(f"{stamp}: {variant} changed across repeats in {changed}")
        metrics.setdefault(variant, []).append(costs)
    order = "".join("B" if r[0]["enabled"] else "A" for r in rows)
    if not order.startswith("AA") or not "B" in order:
        raise ValueError("Need two original runs followed by at least one candidate")
    counts = {k:v["work"] for k,v in by_variant.items()}
    keys = list(rows[0][3])
    output = [f"{first['identity']} {first['recipe']} {first['seed']} {first['generator']} {order}",
              f"Common generation {signature(ordinary)}", f"Operations {counts}",
              "Run | " + " | ".join(keys)]
    for stamp, item in zip(stamps, rows):
        output.append(stamp+" | "+" | ".join(f"{item[3][k]:.3f}" for k in keys))
    for variant, data in metrics.items():
        output.append(variant+" median | "+" | ".join(f"{median(r[k] for r in data):.3f}" for k in keys))
    output.append("Structural parity verified. Cost and visual acceptance require separate review.")
    return "\n".join(output)
