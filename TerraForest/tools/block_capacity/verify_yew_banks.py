# SPDX-License-Identifier: 0BSD
"""Read only. Verify paired bank checks and report each independent run."""
import argparse
import hashlib
import json
import math
from pathlib import Path
import re
from statistics import median
import sys

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0,str(ROOT / "addons/addon_places/tools"))
import review_metrics
REPORTS = ROOT / "reports/yew_banks"
FIXTURES = ROOT / ".build/yew_banks"
VIEWS = ("gate","bank","grounds","overhead","courtyard")
EXTENDED = (*VIEWS,"street","district")
M = 2**20


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def sha(path):
    with path.open("rb") as stream:
        return hashlib.file_digest(stream,"sha256").hexdigest()


def read(key, modes, qualified=True):
    require(re.fullmatch(r"[0-9]{8}T[0-9]{12}Z",key), "Run ID")
    p = REPORTS / key
    info = json.loads((p/"run.json").read_bytes())
    data = json.loads((p/"results.json").read_bytes())
    result = info["result"]
    require(data["mode"]==info["mode"] and info["mode"] in modes, key+" mode")
    require(info["utc"]==key and not data["failures"] and result["passed"] and
            not result["changed"] and result["private_desktop"] and
            result["process_observer"]["passed"], key+" engine result")
    require(not qualified or (result["runtime_slot"]["qualified"] and
            result["runtime_slot"]["periodic_sampling"]),key+" competing workload")
    require(info["bindings"]==sha(FIXTURES/key/"bindings.zip"),key+" bindings")
    for label, digest in info["photos"].items():
        require(label in EXTENDED or (label.endswith("_pair") and label[:-5] in EXTENDED), "unknown view")
        require(data["views"][label]["hash"]==digest==sha(p/(label+".jpg")),key+" altered image")
    if info["archive"]:
        require(info["archive"]==data["file_sha256"]==sha(FIXTURES/key/"region.trw"),key+" changed fixture")
    cpu = result["process_observer"]
    resources = result["resources"]
    print(key,info["mode"],"process CPU s",round((cpu["user_us"]+cpu["kernel_us"])/1e6,2),
          "private MiB",round(resources["peak_private_commit_bytes"]/M,1),
          "dedicated MiB",round((resources.get("peak_dedicated_gpu_bytes") or 0)/M,1))
    return info,data


def verify_fields(keys,revisions):
    require(len(set(keys))>=2,"Two original runs are required")
    base = None
    changed = None
    for key in [*keys,*revisions]:
        candidate = key in revisions
        record,row = read(key,("grade","survey") if candidate else ("original",))
        if base is None:
            base = row
        lip="lip" in row
        require(not lip or candidate,key+" unexpected road edit")
        require(row["site"]==dict(base["site"],edits=60 if lip else 59),key+" changed lot")
        if "road_crossing" in row:
            cross=row["road_crossing"]
            if lip:require(row["buried_ore"]==16 and row["pavement"]==0,key+" changed strata")
            require(row.get("pavement",0)==0 and cross["hits"]==315 and len(cross["centre"])==35,key+" crossing checks")
            require((cross["walk_slope"]<27 and cross["max_slope"]<32) if lip else cross["walk_slope"]>45,key+" road grade")
            print("  crossing at 1/2 m intervals | 2 m and 4 m widths | slopes",
                  round(cross["walk_slope"],3),round(cross["max_slope"],3))
        for field in ("ordinary","structure","published","buildings","cells"):
            require(row[field]==base[field],key+" unexpected "+field)
        for field in ("foundation","deep_support","clearance","surfaces","soil_cover"):
            require(row["footprint"][field]==base["footprint"][field],key+" "+field)
        require(row["cells"]==84573 and row["buildings"]==51 and row["footprint"]["soil_cover"]==2640
                and row["commands"]==row["bake"]["completed"]==(6399 if lip else 6398), key+" work counts")
        require(row["pages"]["outside"]==0 and len(row["heights"])==1081 and len(row["mesh"]["tiles"])==168,
                key+" coverage")
        collision = row["collision"]
        require(collision["hits"]==1271 and collision["misses"]==0,key+" collision")
        if candidate:
            if changed is None:
                changed=row
            require(row["pages"]["samples"]>0 and row["terrain"]!=base["terrain"] and
                    collision["walk_slope"]<10 and collision["max_slope"]<25, key+" grading")
            require(row["layout"]["samples"]==9677 and row["layout"]["batches"]==19, key+" probes")
            reference=changed
        else:
            require(row["pages"]["samples"]==0 and collision["walk_slope"]>35 and
                    collision["max_slope"]>55,key+" did not reproduce bank")
            reference=base
        for field in ("terrain","plan_digest","packet_digest","heights","collision","pages"):
            require(row[field]==reference[field],key+" divergent "+field)
        if lip:
            for field in ("street","lip","grade_digest","road_crossing"):
                require(row[field]==reference[field],key+" changed crossing "+field)
        require(row["mesh"]["tiles"]==reference["mesh"]["tiles"],key+" mesh mismatch")
        touched=0
        for pos,tile in row["mesh"]["tiles"].items():
            if tile==base["mesh"]["tiles"][pos]:
                continue
            touched+=1
            x,y,z=map(int,re.findall(r"-?\d+",pos))
            require(1712<=x<=1808 and y in (0,32,64) and 976<=z<=1040,key+" unrelated mesh "+pos)
        print("  plan, grade, mesh, collision ms",
              *[round(v/1000,3) for v in [row["planner_us"],row["bake_us"],row["mesh"]["us"],row["collision_us"]]],
              "changed tiles",touched,"faces",row["mesh"]["faces"],"max bank, walk degrees",
              round(collision["max_slope"],2),round(collision["walk_slope"],2),"Godot peak MiB",round(row["peak"]/M,2))
    return changed


def stats(values):
    require(len(values)>0 and all(math.isfinite(v) and v>=0 for v in values),"invalid counters")
    return "/".join(str(round(v,3)) for v in (median(values),sorted(values)[math.ceil(.95*len(values))-1]))


def clocks(observer,windows):
    return review_metrics.clocks(observer,windows)


def paired_travel(rows,observer):
    require([r["state"] for r in rows]==["all","all","split","all","all","split"],"route order")
    require(all(len(r[k])==240 for r in rows for k in ("gpu","cpu","draws","triangles","frame_usec")),
            "paired route missing frames")
    available=[]
    print("   matched route A/A GPU ms",*[round(median(r["gpu"]),3) for r in rows[:2]])
    for state in ("all","split"):
        group=[r for r in rows[2:] if r["state"]==state]
        mhz=clocks(observer,[(r["first_ms"],r["last_ms"]) for r in group])
        available.append(mhz)
        print("   ",state,"p50/p95 CPU, GPU, frame us",*[stats([v for r in group for v in r[k]]) for k in
            ("cpu","gpu","frame_usec")],"graphics MHz",mhz)
    good=review_metrics.comparable_clocks(*available)
    print("   matched travel GPU clocks comparable",good)


def verify_probe(row,observer):
    views=row["plant_probe"]["views"]
    require(set(views)==set(VIEWS),"missing isolated plant angle")
    for label,view in views.items():
        guard=view["guard"]
        require(guard["checked"]+guard.get("off_camera",0)>1400 and not guard["missed"] and not guard["extra"],"invalid plant transforms")
        require(guard["metric"]>0 and guard["opaque"]+guard["proxy"]>=guard["checked"],"incomplete detail guards")
        rows=view["samples"]
        require([r["state"] for r in rows]==["all","all","split","all","all","split","split","all"],"probe order")
        require(all(len(r[k])==30 for r in rows for k in ("gpu","cpu","draws","primitives")),"probe counts")
        def group(field,state):
            return [value for entry in rows[2:] if entry["state"]==state for value in entry[field]]
        first=[round(median(values["gpu"]),3) for values in rows[:2]]
        rates=[clocks(observer,[entry["window_ms"] for entry in rows[2:] if entry["state"]==state and
                "window_ms" in entry]) for state in ("all","split")]
        print("   plants",label,"A/A GPU ms",*first,"MHz",rates,"all/split p50/p95 GPU then CPU",
              *[stats(group(k,state)) for k in ["gpu","cpu"] for state in ["all","split"]])


def verify_expedition(key,grade):
    info,row=read(key,("expedition","fullbase","fullgrade"))
    require(row["published"] and (row["props"],row["places"],row["roads"],row["models"])==(103,18,3608,152),
            "expedition publication")
    require(row["ordinary_map"]=="757115525ad2e5006504efba0a4efe0fd1533826b325543f2c277b6484b79e6b",
            "different regional roads or markers")
    if grade is not None and info["mode"]!="fullbase":
        if info["mode"]=="fullgrade":
            require(row["terrain"]==grade["terrain"],"generation and survey are different")
        require(row["heights"]==grade["heights"],"approach differs from generated design")
    require(row["published_heights"]==sha(REPORTS/key/"bank.f32"),"published samples")
    for file,digest in info["result"]["preparation"].items():
        require(sha(FIXTURES/key/file)==digest,"preparation changed")
    result=json.loads((FIXTURES/key/"building_generation.json").read_bytes())
    require(result["ok"] and (result["buildings"],result["cells"],result["checks"][-1]["soil_cover"])==(51,84573,2640),
            "building checks")
    print("   complete temporary expedition, gate",row["marker"],"models",row["models"],"elapsed ms",row["elapsed_ms"])


def terrain_pages(run):
    import struct
    view=memoryview((FIXTURES/run/"region.trw").read_bytes())
    require(struct.unpack_from("<8sII",view)==(b"TFWORLD1",1,4),"archive format")
    at=48
    for name in ("generated_region","structures","terrain","world_recipe_v1"):
        n,size=struct.unpack_from("<II",view,at)
        at+=8
        require(view[at:at+n]==name.encode(),run+" section layout")
        at+=n
        if name=="terrain":
            field=view[at:at+size]
            count=struct.unpack_from("<I",field,12)[0]
            require(len(field)==36+count*12292 and struct.unpack_from("<I",field,28)[0]==35,
                    "terrain profile")
            require(hashlib.sha256(field).hexdigest()==json.loads((REPORTS/run/"results.json").read_bytes())["terrain"],
                    "terrain section identity")
            pages={struct.unpack_from("<I",field,i)[0]-1:field[i+4:i+12292] for i in range(32,len(field)-4,12292)}
            require(len(pages)==count,"duplicate page keys")
            return pages
        at+=size
    raise ValueError("no terrain section")


def audit_road(a,b):
    # Compare complete columns in the read-only generated region. Include
    # densities below the pavement, not just the visible surface material.
    first,second=terrain_pages(a),terrain_pages(b)
    bed=set()
    changed=set()
    altered=0
    for key in first.keys()|second.keys():
        x,y,z=16*(key%126),16*(key//(126*126)),16*((key//126)%126)
        if not (1776<=x<=1824 and 976<=z<=1024):
            continue
        left=first.get(key)
        right=second.get(key)
        if x>=1808:
            require(left is not None and right is not None,"added/removed page at the road")
        if left is None or right is None:
            continue
        for offset in range(4096):
            world=(x+offset%16,z+(offset//16)%16)
            if left[8192+offset]==4 or right[8192+offset]==4:
                bed.add(world)
            if world[0]<1803:continue
            if (left[8192+offset]!=right[8192+offset] or
                    left[2*offset:2*offset+2]!=right[2*offset:2*offset+2]):
                require(1804<=world[0]<=1814 and 1003<=world[1]<=1019 and
                        41<=y+offset//256<=57,"change outside landing")
                changed.add(world)
                altered+=1
    require(bed and not bed.intersection(changed),"changed a paved column")
    print("   Road",len(bed),"whole paved columns preserved. Landing",len(changed),"soil columns,",altered,"samples.")
    return len(changed)


def expedition_pair(a,b):
    # The generator's in-band timing counters are not part of the lots.
    def normalized(record):
        snapshot=[]
        for name in ["building_generation","building_parking","house_lights","door_reinforcement","container_locks",
                     "house_sleepers","outdoor_objects","exploration"]:
            data=json.loads((FIXTURES/record/(name+".json")).read_bytes())
            if name in ("house_lights","building_parking"):
                raw=(FIXTURES/record/(name+".bin")).read_bytes()
                require(int.from_bytes(raw[-4:],"little")==data.pop("elapsed_us"),name+" timer")
                snapshot.append(raw[:-4])
            if name=="building_generation":
                for check in data["checks"]:
                    check.pop("microseconds")
            if name in ("building_generation","outdoor_objects"):
                profiles=[data]
                if name=="outdoor_objects":
                    coast=data["terraforest.desert_content.beach"]
                    coast.pop("exclusion_wait_us")
                    profiles.append(coast)
                for entry in profiles:
                    entry["profile"]={k:v for k,v in entry["profile"].items() if not k.endswith("_us")}
            snapshot.append(data)
        arrival=json.loads((FIXTURES/record/"arrival_validation.json").read_bytes())
        require(arrival["ready"] and arrival["forest"]["ready"] and arrival["boulders"]["ready"],
                "incomplete starting area")
        row=json.loads((REPORTS/record/"results.json").read_bytes())
        for part in ["generated_region","structures","world_recipe_v1"]:
            snapshot.append(row["sections"][part])
        return snapshot
    require(normalized(a)==normalized(b),"regional publication changed")
    print("   Matched structure and navigation bytes, all lot contacts, locks, parking, lights, sleepers and outdoor placements.")


def verify_native(key):
    require(re.fullmatch(r"[0-9]{8}T[0-9]{12}Z",key),"profile ID")
    profile=json.loads((REPORTS/key/"run.json").read_bytes())
    require(profile["passed"] and profile["mode"]=="profile" and not profile["other_jobs"],key+" instrument result")
    inputs={}
    region=bool(profile.get("region",False))
    for tag,field,mode in [("A","original","original" if region else "basecost"),
                           ("B","revised","survey" if region else "bankcost")]:
        ref=profile[field]
        receipt,data=read(ref,(mode,))
        if region:
            require(sha(FIXTURES/ref/"regional.bin")==data["regional"]==receipt["result"]["regional"],
                    "regional command identity")
            require(data["commands"]==(6398 if tag=="A" else 6399),"regional edit count")
            inputs[tag]=dict(bytes=data["density_size"],pages=(data["density_size"]-36)//12292)
        else:
            require(sha(REPORTS/ref/"packets.bin")==data["packet_file"],"command stream")
            inputs[tag]=data
    if "region" in profile:
        require(profile["identity"]["A"]["core"]!=profile["identity"]["B"]["core"],"same object file")
        print("   Native builds compared with", "all regional work" if region else "the exact site commands")
    for stage,rows in profile["results"].items():
        require("".join(row["variant"] for row in rows)=="ABAA"+"ABBA"*(3 if region else 12),"native order")
        for i,row in enumerate(rows):
            expected=inputs[row["variant"]]
            require(row["bytes"]==expected["bytes"] and row["pages"]==expected["pages"] and
                    row["ns"]>0 and row["cycles"]>0 and row["tracking"]==int(i<2),"native accounting")
        for tag in "AB":
            allocation=rows[int(tag=="B")]
            batch=[r for r in rows[4:] if r["variant"]==tag]
            print("   column reuse",stage,tag,"time us",stats([r["ns"]/1000 for r in batch]),
                  "cycles",stats([r["cycles"] for r in batch]),"CPU us",sum(r["thread_us"] for r in batch),
                  "alloc/bytes/peak/retained",*[allocation[k] for k in ("allocations","requested","peak","retained")])


def verify_views(controls,measures,review):
    require(len(set(controls))>=2,"Two original gameplay runs are required")
    reference = None
    reference_world = json.loads((REPORTS/controls[0]/"run.json").read_bytes())["world"]
    for key in [*controls,*measures]:
        candidate=key in measures
        rec,row=read(key,("measure","after") if candidate else ("control","before"))
        require(row["props"]==103 and row["models"]==152 and row["horizon"]["ready"],key+" models")
        if not candidate:
            require(rec["world"]==reference_world,key+" unmatched controls")
        for stage in ("forest","forest_end"):
            f=row[stage]
            require(f["owners"]==1024 and f["ready"] and not f["rejected"] and not f["pending"],key+" forest")
        place=row["landscape"]
        require(place["candidates"]==1859 and place["planted"]==sum(place["species"].values())
                and place["planted"]>=1600 and place["groups"]==len(place["species"])==7,key+" coverage")
        if reference is None:
            reference=row
        views=EXTENDED if "street" in row["viewpoints"] else VIEWS
        require(reference["viewpoints"]==row["viewpoints"] and set(row["viewpoints"])==set(views),key+" viewpoints")
        expected_layout=reference["landscape"]["positions"]
        if rec.get("verge"):
            bank,verge=read(rec["verge"],("bankcost",))
            layout=verge["verge"]
            source=REPORTS/bank["utc"]/"verge.res"
            require(layout["count"]==373 and layout["distance"]<4.1 and layout["sha256"]==sha(source),
                    "unexpected spread")
            import zipfile
            with zipfile.ZipFile(FIXTURES/key/"bindings.zip") as overlay:
                require(overlay.read("addons/addon_places/next/hollow_yew/planting.res")==source.read_bytes(),
                        "overlay uses different plants")
            expected_layout=layout["digest"]
        elif candidate:
            files={Path(name).as_posix().replace("\\","/"):digest for name,digest in rec["files"].items()}
            if files["addons/addon_places/next/hollow_yew/planting.res"]=="e5883b172aff4958d4101d83eb0a1207bf2bc613fa895d0839291c5778aa1ff7":
                expected_layout="3f362f9451017a7bab81a8768f3e22a3fc1f5ed90024a74809d1cc9ab2f81631"
        require(place["positions"]==expected_layout,key+" planting")
        if candidate:
            if "road_access" in place:
                require(place["road_access"] and len(place["trail"])==3,key+" path clearance")
                print("   natural cover tested, cleared, total us",*place["trail"])
            world,grade=read(rec["world"],("grade","fullgrade"))
            from yew_banks import same_grader
            require(same_grader(rec["build"],world["build"]),key+" generation")
            if world["mode"]=="fullgrade":
                original_id=reference_world
                _,base=read(original_id,("fullbase",))
                for section in ("structures","generated_region","world_recipe_v1"):
                    require(grade["sections"][section]==base["sections"][section],key+" changed "+section)
                require(grade["terrain"]!=base["terrain"],key+" unchanged field")
            else:
                require(grade["layout"]["digest"] in (expected_layout,reference["landscape"]["positions"]),key+" layout")
            if review is not None:
                require(grade["heights"]==review["heights"],key+" wrong revision")
            require(place["queries"]==19,key+" request count")
        else:
            require(place["planted"]==1651 and place["queries"]==26,key+" baseline")
        if rec["mode"]=="after":
            # The first image-only baseline is not used as timing evidence.
            earlier,prev=read(rec["before"],("before",),False)
            require(bool(earlier["world"])==(world["mode"]=="fullgrade") and prev["viewpoints"]==row["viewpoints"] and earlier["engine"]==rec["engine"]
                    and set(earlier["photos"])==set(views),key+" unmatched before")
            selected=rec.get("pairs") or list(views)
            require(set(selected)<=set(views) and len(selected)==len(set(selected)),key+" camera selection")
            if rec.get("pairs"):
                require("--bank-pairs="+",".join(selected) in rec["command"] and len(selected)<=3,key+" camera receipt")
            require(set(rec["photos"])==set(selected)|{label+"_pair" for label in selected},key+" missing pairs")
            for label in selected:
                require(row["views"][label+"_pair"]["size"]=="(3840, 1080)" and
                        row["views"][label]["size"]==prev["views"][label]["size"]=="(1920, 1080)", key+" sizes")
        print("  plants",place["planted"],"setup, contact, worker, publish us",
              *[place[f+"_usec"] for f in ("setup","surface","worker","publish")])
        for angle in views:
            rows=row["timings"][angle]
            require([r["state"] for r in rows]==["full","surface","plain","plain","surface","full"],"toggle order")
            require(all(len(r[k])==48 for r in rows for k in ("gpu","cpu","draws","primitives")),"frame counts")
            def samples(field,n=0):
                return rows[n][field]+rows[-1-n][field]
            print("  ",angle, "full CPU GPU ms p50/p95",stats(samples("cpu")),stats(samples("gpu")),
                  "surface, plain GPU p50",*[round(median(samples("gpu",i)),3) for i in [1,2]],
                  "draws, primitives",*[int(median(samples(k))) for k in ("draws","primitives")])
        if "plant_probe" in row:
            verify_probe(row,rec["result"]["process_observer"])
            if "tiers" in row:
                require(len(row["tiers"])==2 and all(r["indices"]==r["retained_vertices"]<r["original"] and
                        not r["different"] for r in row["tiers"].values()),key+" middle tier")
            if "banded_approach" in row:
                paired_travel(row["banded_approach"],rec["result"]["process_observer"])
        move=row["approach"]
        require(all(len(move[k])==240 for k in ("gpu","cpu","draws","triangles","frame_usec")),key+" travel")
        print("   travel CPU, GPU ms, draws, primitives, frame us p50/p95",
              *[stats(move[k]) for k in ("cpu","gpu","draws","triangles","frame_usec")])


def verify_trip(controls,measures):
    require(len(set(controls))>=2,"Two original return trips required")
    base=None
    variants={}
    series={}
    cadences={}
    common_files={}
    variants_code={}
    require(len(set(controls+measures))==len(controls)+len(measures),"Duplicate run used as a new trip")
    for key in [*controls,*measures]:
        revised=key in measures
        info,row=read(key,("newroute",) if revised else ("oldroute",))
        _,source=read(info["world"],("fullgrade",) if revised else ("fullbase",))
        require(row["props"]==103 and row["models"]==152 and row["horizon"]["ready"],key+" population")
        require(row["forest"]==row["forest_end"] and row["forest"]["owners"]==1024 and
                row["forest"]["ready"] and not row["forest"]["rejected"],key+" forest")
        place=row["landscape"]
        require(place["candidates"]==1859 and place["planted"]==row["renewed"]["count"]==1651 and
                place["groups"]==len(place["species"])==7 and place["queries"]==row["renewed"]["requests"]==
                (19 if revised else 26) and place["patches"]==row["renewed"]["patches"],key+" plant refresh")
        work=[row["route_sha"],place["species"],row["trees"]["outside"],info["engine"],
              *[source["sections"][name] for name in ("structures","generated_region","world_recipe_v1")]]
        if base is None:
            base=work
        require(work==base,key+" changes beyond stamp or different camera path")
        state=[info["world"],row["trees"],place["positions"]]
        require(variants.setdefault(revised,state)==state,key+" unstable trees or placements")
        if revised:
            require(len(row["guard"])>=30 and all(not r["missed"] and not r["extra"] and
                    r["checked"]+r["off_camera"]==1457 for r in row["guard"]),key+" motion coverage")
        observer=info["result"]["process_observer"]
        dual="--bank-headroom" in info["command"]
        require(("motion" in row)==dual and ("laps" in row)!=dual,key+" route format")
        if dual:
            # Both versions need identical gameplay, camera and measurement code.
            # The protected overlays own the deliberate version differences.
            inputs={k.replace(chr(92),"/"):v for k,v in info["files"].items()}
            for name in ("tests/hollow_yew_banks.gd","tests/hollow_yew_game.gd","demo/world.gd","demo/controller.gd",
                         "demo/world.tscn","addons/addon_places/tools/route_capture.gd","addons/addon_places/tools/site_review.gd"):
                require(common_files.setdefault(name,inputs[name])==inputs[name],key+" changed "+name)
            require(variants_code.setdefault(revised,info["bindings"])==info["bindings"],key+" changed overlay")
            require(info["result"]["motion_sha256"]==row["motion"]["sha256"],key+" motion receipt")
            passes=review_metrics.load_route((REPORTS/key/"route.deflate").read_bytes(),row["motion"])
            timing=review_metrics.trip(passes,observer,cadences)
        else:
            passes={"gameplay":row["laps"]}
        require(not series or series.keys()==passes.keys(),key+" different pacing selection")
        for phase in ("gameplay","uncapped") if dual else ("gameplay",):
            laps=passes[phase]
            require(len(laps)==4,key+" trip count")
            for i,lap in enumerate(laps):
                require(all(len(lap[k])==608 for k in ("cpu","gpu","frame_usec","updates","draws","triangles")),
                        key+" missing interval")
                require(lap["cycles"]>0 and lap["thread_us"]>0 and min(lap["cpu"])>0 and min(lap["gpu"])>0,
                        key+" timer")
                counters=lap["updates"]
                require((max(counters)>0)==revised,key+" tier update counter")
                print("  lap",i,"p50/p95 CPU GPU frame us",*[stats(lap[k]) for k in ("cpu","gpu","frame_usec")],
                      "over 20/25/33ms",*[sum(x>n*1000 for x in lap["frame_usec"]) for n in (20,25,33)],
                      "main ms",round(lap["thread_us"]/1000,1),"updates us sum/max",sum(counters),max(counters),
                      "MHz",clocks(observer,[(lap["first_ms"],lap["last_ms"])]))
            if dual:
                mhz,frames=timing[phase]
            else:
                frames=review_metrics.frames(laps)
                mhz=clocks(observer,[(lap["first_ms"],lap["last_ms"]) for lap in laps])
            series.setdefault(phase,{})[key]=(revised,mhz,frames)
            print("  Trip",phase,key,"MHz",mhz,*(f"{k}={round(v,3)}" for k,v in frames.items()),
                  "thread ms",round(sum(lap["thread_us"] for lap in laps)/1000,3))
            memory=[lap[k] for lap in laps for k in ("before","after")]
            print("  Work",phase,key,"main Mcycles",round(sum(l["cycles"] for l in laps)/1e6,1),
                  "plant updates us",sum(sum(l["updates"]) for l in laps),"max texture/buffer/static bytes",
                  *(max(m[k] for m in memory) for k in ("tex","buffers","peak")))
    for phase,runs in series.items():
        comparison=review_metrics.compare_series(runs)
        print("  Evidence",phase,"alternating pairs",comparison["alternating"],"baseline clocks",comparison["baseline_clocks"],
              "full series clock match",comparison["matched"])
        print("  Time order",phase,comparison["order"],"A/A absolute difference",*(f"{k}={round(v,3)}" for k,v in comparison["noise"].items()))
        for i,pair in enumerate(comparison["pairs"]):
            print("  Pair",phase,i+1,"GPU clocks comparable",pair["clocks"],"revised minus original",
                  *(f"{k}={round(v,3)}" for k,v in pair["delta"].items()))
    if measures:
        a,b=[variants[k][1] for k in (False,True)]
        removed=sorted(a["near"].keys()-b["near"].keys())
        added=sorted(b["near"].keys()-a["near"].keys())
        shifted=sorted(k for k in a["near"].keys() & b["near"].keys() if a["near"][k]!=b["near"][k])
        require(a["count"]-len(removed)+len(added)==b["count"],"tree population mismatch")
        print("  trees",a["count"],b["count"],"removed",[(k,a["near"][k][:3]) for k in removed],
              "added",added,"shifted",shifted)


def verify_cost(controls,measures):
    require(len(set(controls))>=2,"Two original grade benchmarks are required")
    matched = {}
    headings = {}
    for key in [*controls,*measures]:
        mode = "basecost" if key in controls else "bankcost"
        _,row=read(key,(mode,))
        samples=row["samples"]
        require(row["commands"] in ((59,) if mode=="basecost" else (59,60)) and len(samples)==25 and row["dig"][0]-row["dig"][1]>1, key+" grading and dig")
        identity=[row[k] for k in ("terrain","packet_digest","pages","bytes","dig")]
        require(matched.setdefault(mode,identity)==identity,key+" grade changed on repeat")
        if "headings" in row:
            cases=row["headings"]
            require(len(cases)==12 and {(s[0],s[1]) for s in cases}=={(seed,t) for seed in [1703,42,0] for t in range(4)},
                    key+" rotation coverage")
            require(all(s[3]==1271 and s[7]==(59 if s[1]%2 else 52) for s in cases),key+" stamp count")
            require(headings.setdefault(mode,cases)==cases,key+" inconsistent heading samples")
        cycles=[s["thread_cycles"] for s in samples[1:]]
        us=[s["us"] for s in samples[1:]]
        require(min(cycles)>0 and min(us)>0,key+" invalid durations")
        print("  first us",samples[0]["us"],"warm us, cycles p50/p95",stats(us),stats(cycles),
              "CPU ms total",sum(s["thread_cpu_us"] for s in samples[1:])/1000,
              "Godot retained bytes p50/p95", stats([s["godot_delta"] for s in samples[1:]]),
              "field bytes",row["bytes"])
    if measures:
        require(matched["basecost"][0]!=matched["bankcost"][0],"No physical bank change")
    if len(headings)==2:
        a,b=headings["basecost"],headings["bankcost"]
        for old,new in zip(a,b,strict=True):
            require(old[:4]==new[:4] and old[7]==new[7] and new[4]<.02 and new[5]<old[5] and new[6]<old[6],
                    "other seed or rotation did not improve")
        print("  12 matching sites, peak sampled walk / bank rise angles",
              *[round(max(s[i] for s in matrix),2) for matrix in (a,b) for i in (5,6)])


def main():
    parser=argparse.ArgumentParser(description=__doc__)
    for flag in ("original","grade","control","measure","basecost","bankcost","expedition","walk","profile","oldroute","newroute"):
        parser.add_argument("--"+flag,nargs="+",default=[])
    args=parser.parse_args()
    require(args.original or args.control or args.basecost or args.expedition or args.walk or args.profile or args.oldroute,"No comparison requested")
    if args.oldroute or args.newroute:
        verify_trip(args.oldroute,args.newroute)
    if args.basecost:
        verify_cost(args.basecost,args.bankcost)
    revision=verify_fields(args.original,args.grade) if args.original else None
    if revision and "grade_digest" in revision:
        for key in args.bankcost:
            data=json.loads((REPORTS/key/"results.json").read_bytes())
            require(data["packet_digest"]==revision["grade_digest"],key+" measured different stamps")
    for key in args.walk:
        info,row=read(key,("walk",))
        source,field=read(info["world"],("fullgrade","grade"))
        require(row["terrain"]==field["terrain"] and row["structure"]==field["structure"],"wrong traversal field")
        extended = "access" in row
        lanes=row.get("access",{}).get("lanes",[])
        require(not lanes or lanes==[-1.25,0,1.25],key+" missing side passage")
        require(row["reloaded"] and len(row["route"])==(38 if lanes else 31 if extended else 27) and
                row["route"][-1][-1] and row["ticks"]>1200,"traversal")
        if extended:
            heights=row["access"]["surface"]
            require(len(heights)==47 and all(math.isfinite(h) and abs(h)<=3.6 for h in heights)
                    and 44<=row["access"]["road"]<=48, "street connection")
            steep=max(abs(a-b) for a,b in zip(heights,heights[1:]))
            if lanes:require(steep<.26,"abrupt half-metre step")
            print("  maximum rise per half metre",round(steep,3),"at road lanes",lanes)
            print("  verge to street, road begins at local Z",row["access"]["road"],"elevation",heights[-1])
        if revision is not None:
            require(row["terrain"]==revision["terrain"] and row["props"]==103 and row["models"]==152,"restored terrain and objects")
        print("   walk ticks",row["ticks"],"on",row["cells"],"blocks",len(row["route"]),"stops")
    for key in args.expedition:
        verify_expedition(key,revision)
    if len(args.expedition)==2:
        expedition_pair(*args.expedition)
        changed=audit_road(*args.expedition)
        if revision is not None:require(bool(changed)==("lip" in revision),"landing changes")
    for key in args.profile:
        verify_native(key)
    if args.control:
        verify_views(args.control,args.measure,revision)
    print("Verified inputs and work. Assess individual timings and noise separately.")


if __name__=="__main__":
    main()
