# SPDX-License-Identifier: 0BSD
"""Read the same protected route format for a regional replay or normal Last World."""
import review_metrics as metrics
import runtime_review as review
import travel
from recipes import require
from retained_artifacts import ordinary_ancestors


def per_frame(laps):
    """Report CPU work per displayed pose, separately from GPU time and elapsed intervals."""
    count = sum(len(lap["frame_usec"]) for lap in laps)
    require(count>0, "No timed poses")
    thread_ms = sum(lap["thread_us"] for lap in laps)/1000
    cycles = sum(lap["cycles"] for lap in laps)/1e6
    return dict(thread_ms=thread_ms, cycles=cycles, thread_ms_per_frame=thread_ms/count,
                million_cycles_per_frame=cycles/count)


def phase_report(laps):
    """Diagnose waits and CPU work on all frames. Never use as a speed comparison."""
    totals = [0]*7
    rows = []
    peak = None
    for index, lap in enumerate(laps):
        n = len(lap["frame_usec"])
        values = lap["phases"]
        require(n>0 and len(values)==7*n and all(type(v) is int and v>=0 for v in values),
                "Incomplete phase timings")
        current = [0]*7
        for i, duration in enumerate(lap["frame_usec"]):
            row = values[i*7:i*7+7]
            require(sum(row[:3])==duration,"A frame contains unaccounted time")
            if peak is None or peak[0]<duration:
                peak = duration,index,i,row
            rows.append(row)
            current = [a+b for a,b in zip(current,row)]
        require(0<sum(current[3:6])==lap["phase_cycles"]<=lap["cycles"] and current[6]==lap["ticks"],
                "Frame work differs from lap totals")
        totals = [a+b for a,b in zip(totals,current)]
    require(peak is not None, "Missing phases")
    def split(row):
        return dict(ms=[round(x/1000,3) for x in row[:3]],
                    million_cycles=[round(x/1e6,3) for x in row[3:6]],ticks=round(row[6],3))
    return dict(order="pre-process, process to pre-draw, pre-draw to post-draw",
                frames=len(rows), physics_ticks=totals[6], mean=split([v/len(rows) for v in totals]),
                longest=dict(lap=peak[1], pose=peak[2], **split(peak[3])))


def observation(record, data, cadences):
    stamp = record["utc"]
    result = record["result"]
    observed = result["process_observer"]
    require(result["passed"] and observed["passed"] and result["private_desktop"]
            and result["runtime_slot"]["qualified"] and result["runtime_slot"]["periodic_sampling"]
            and not result["changed"] and not result["resources"]["exceeded"]
            and not result["live_storage"]["reason"], f"{stamp}: disqualified route")
    require(record["mode"] == data["mode"] and record["mode"] in ("replay", "travel")
            and not data["failures"] and data["coverage"]["ready"] and not data["coverage"]["pending"]
            and data["horizon"]["active"] and data["horizon"]["ready"], f"{stamp}: incomplete route")
    path = review.storage.REPORTS / stamp / "route.deflate"
    ordinary_ancestors(path)
    require(path.stat().st_size == data["motion"]["packed"] <= 1024**2
            and record["files"][path.name] == data["motion"]["sha256"], f"{stamp}: invalid timeline")
    groups = metrics.load_route(path.read_bytes(), data["motion"])
    readings = metrics.trip(groups, observed, cadences)
    for name, laps in groups.items():
        counters = readings[name][1]
        require(len(laps)==4 and all(len(lap["frame_usec"])==608 for lap in laps),
                f"{stamp}: missing poses")
        for lap in laps:
            require(("phases" in lap)==record.get("phase_timing",False), f"{stamp}: wrong timing mode")
        if record.get("phase_timing"):
            counters["phase_report"] = phase_report(laps)
        counters.update(**per_frame(laps),
                        above60=counters["miss_60Hz"], above_capacity=counters["miss_capacity"],
                        object_delta=laps[-1]["after"]["objects"]-laps[0]["before"]["objects"],
                        static_delta=laps[-1]["after"]["static"]-laps[0]["before"]["static"],
                        uploads=data["horizon"]["uploads"], foliage=data["foliage"],
                        static_peak=data["peak_bytes"]/2**20,
                        private_peak=result["resources"]["peak_private_commit_bytes"]/2**20,
                        gpu_peak=result["resources"]["peak_dedicated_gpu_bytes"]/2**20)
    return readings


def same_scenario(common, record, data):
    stamp = record["utc"]
    def same(key, value):
        require(common.setdefault(key, value) == value, f"{stamp}: changed {key}")

    require(data["quality"][:3] == [1920,1080,1] and data["quality"][3] >= 1,
            f"{stamp}: not full quality")
    same("settings", [record[k] for k in ("engine", "seed", "generator", "recipe", "identity",
         "marker", "config", "mode", "providers", "support", "enabled", "build")])
    same("rendering and coverage", [data[k] for k in ("route_sha", "quality", "coverage", "models")])
    same("driver and assets", {k:v for k,v in record["inputs"].items()
         if not k.startswith((".build/yew_banks/", "reports/yew_banks/"))})
    if "actor_before" in data or "actor_after" in data:
        prior = data.get("actor_before",{})
        after = data.get("actor_after",{})
        require(prior.get("health",0)>0 and prior.get("health")==after.get("health")
                and prior.get("deaths",-1)>=0 and prior.get("deaths")==after.get("deaths"),
                f"{stamp}: actor damaged during the route")
        same("observer position and life", prior)
    if record["mode"] == "replay":
        conditions = record.get("result",{}).get("replay_conditions")
        if conditions is not None:
            require(conditions.get("restored") is True and conditions.get("active") is True,
                    f"{stamp}: external test conditions were not met or restored")
        same("replay conditions", conditions)
        fixture = record["checkpoint"]
        phase = fixture["phase"]
        require(phase in ("A","B") and data["props"] == fixture["props"], f"{stamp}: wrong checkpoint")
        same("regional content", [fixture["groups"][key] for key in ("generated_region","structures","world_recipe_v1")])
        same("marker, model IDs and population", [fixture["marker"], data["instances"], data["props"]])
        same("checkpoint "+phase, fixture)
        same("planting "+phase, data["foliage"])
        return phase
    if record.get("snapshot"):
        world = record.get("read_only_world")
        require(world and record.get("source") and record.get("profile"), f"{stamp}: missing read-only input")
        # Assign A to the initial source. The launch order and pair checker
        # also validate that each later launch used the intended source.
        sources = common.setdefault("inspections",{})
        phase = sources.setdefault(record["source"],"A" if not sources else "B")
        require(len(sources)<=2, f"{stamp}: unexpected third snapshot")
        other = common.get("checkpoint "+("B" if phase=="A" else "A"))
        require(other is None or other["archive"]!=world, f"{stamp}: duplicate world")
        same("checkpoint "+phase, dict(archive=world,profile=record["profile"],source=record["source"]))
        same("regional content", [data[key] for key in ("navigation","places","roads","marker","basis","loaded")])
        same("saved actions",[data.get("opened",{}),data.get("removed")])
        same("planting "+phase, [data.get("population",{}),data["foliage"]])
        return phase
    same("world", [record.get("read_only_world"),data.get("population",{}),
                   *[data[k] for k in ("navigation","marker","loaded","places","roads")]])
    return "current"


def check_clocks(stamp, readings, previous=None):
    """Stop as soon as the full run cannot meet the existing comparison rule."""
    require(set(readings)=={"gameplay","uncapped"}, "Both full-quality cadences are required")
    current = {name: row[0] for name,row in readings.items()}
    for name, rates in current.items():
        first = previous[name] if previous is not None else rates
        if not metrics.comparable_clocks(first,rates):
            detail = f"{first} and {rates}" if previous is not None else str(rates)
            raise ValueError(f"{stamp}: inconclusive {name} GPU clocks, min/median/max MHz {detail}. "
                             "The 10% limit requires comparable runs. Retained all measured frames. "
                             "Stopped the remaining launches.")
    return current


class ReplayProgress:
    """Check original coverage and the two clocks of each pair before paying for another trip."""
    def __init__(self):
        self.shared = {}
        self.cadences = {}
        self.partner = None

    def accept(self, expected, record, data):
        require(not record.get("phase_timing"), "An instrumented route can only diagnose a single run")
        require(same_scenario(self.shared,record,data)==expected, "Wrong replay order or checkpoint")
        readings = observation(record,data,self.cadences)
        current = check_clocks(record["utc"],readings,self.partner)
        self.partner = current if self.partner is None else None


def summarize(observations):
    fields = ("count","thread_ms_per_frame","million_cycles_per_frame","thread_ms","cycles","median","miss_10ms","streak_10ms","above_capacity","streak_capacity",
              "miss_61Hz","streak_61Hz","above60","streak_60Hz","draws","triangles","uploads","foliage",
              "object_delta","static_delta","static_peak","private_peak","gpu_peak")
    lines = ["Whole-game main thread. The two per-frame means use every measured pose.",
             "Thread time in ms, cycles in millions over the full run, allocation delta in bytes, peaks in MiB.",
             "Capacity is 80% of 1/61 second. A streak counts consecutive late frames inside a lap."]
    for name, series in observations.items():
        lines.append(name+" | "+" | ".join(fields))
        for stamp, (_, clocks, counters) in series.items():
            lines.append(stamp+" | "+" | ".join(str(round(counters[key],3)) for key in fields))
            if len(series) == 1:
                lines.append("Clock min/median/max MHz "+str(clocks))
                lines.append("Frames and intervals "+str({k:v for k,v in counters.items() if k not in fields}))
    return "\n".join(lines)


def describe(rows):
    seen, cadences = {}, {}
    observations = {"gameplay": {}, "uncapped": {}}
    for record, data in rows:
        require(not record.get("phase_timing") or len(rows)==1, "Do not compare diagnostic probes")
        phase = same_scenario(seen, record, data)
        require(phase!="current" or len(rows)==1, "Use a single Last World receipt for a diagnostic")
        for key,(mhz,values) in observation(record, data, cadences).items():
            observations[key][record["utc"]] = (phase=="B", mhz, values)
    text = summarize(observations)
    if len(rows) == 1:
        if rows[0][0].get("phase_timing"):
            text += "\nPhase timings include waits. The draw interval ends at the engine signal, before any unmeasured display delay."
        return text+"\nSingle diagnostic. No comparison."
    require("checkpoint A" in seen and "checkpoint B" in seen and
            seen["checkpoint A"]["archive"] != seen["checkpoint B"]["archive"], "Require both versions")
    return travel.describe(observations)+"\n"+text
