# SPDX-License-Identifier: 0BSD
"""Find the last local evidence for each step without running Godot or granting admission."""
import json
from pathlib import Path
import re

import admission
import recipes
import runtime_review as runner
from retained_artifacts import ordinary_ancestors

STEPS = ("survey", "plan", "validate", "create", "generate", "recreate", "switch", "interact",
         "resume", "damage", "inspect", "sprint", "flats", "replay", "travel")
CHECK_PREFIX = ("addons/addon_places/tools/", "tests/", "tools/")


def select(records, identity, recipe, seed):
    """Choose by timestamp first, including failed attempts. Do not mix editor and game readers."""
    rows = {}
    for stamp, record in records:
        mode = record.get("mode")
        if record.get("identity") != identity or mode not in STEPS:
            continue
        cases = record.get("survey_cases") or [(record["recipe"],record["generator"],record["seed"])]
        if not any((recipe is None or recipe==name) and (seed is None or seed==n) for name,_,n in cases):
            continue
        site = record.get("created_with_site", record.get("enabled"))
        role = "site" if site else "without site"
        if mode=="replay":
            role = "checkpoint "+str(record["checkpoint"]["phase"])
        if record.get("diagnose_layout"):
            role += " layout diagnostic"
        if record.get("snapshot"):
            role += " snapshot"
        if record.get("phase_timing"):
            role += " diagnostic"
        key = (mode,record["config"],role)
        if key not in rows or stamp>rows[key][0]:
            rows[key] = stamp,record
    return rows


def local_records():
    folder = runner.storage.REPORTS
    ordinary_ancestors(folder)
    for path in sorted(folder.glob("*")):
        if not re.fullmatch(runner.storage.STAMP,path.name):
            continue
        receipt = path/"run.json"
        ordinary_ancestors(receipt)
        if not receipt.exists():
            receipt = runner.storage.FIXTURES/path.name/"owner.json"
        ordinary_ancestors(receipt)
        if not receipt.is_file():
            raise ValueError(f"{path.name} has no receipt or owner. Cannot establish latest evidence")
        record = json.loads(receipt.read_bytes())
        if record["utc"] != path.name:
            raise ValueError("Wrong receipt stamp at "+path.name)
        yield path.name,record


def signatures(home):
    # Only open paths selected by the installed project and verified build.
    # A report cannot supply arbitrary local file paths to the hash reader.
    base = set(runner.inputs(home))
    _, installed, _, _ = runner.bundle("installed",home,None,None)
    base.update(installed)
    stage, staged = None, []
    try:
        stage, staged, _, _ = runner.bundle("debug",home,None,None)
    except (OSError,ValueError,KeyError):
        pass
    extra = {Path(__file__).with_name(k+".py") for k in ("survey_review","play_review","loader_cost",
                                                               "sprint_review","route_fixture")}
    extra.update(recipes.ROOT/"tests"/k for k in ("walking_performance.gd","vegetation_gameplay.gd"))
    paths = base | set(staged) | extra
    current = {}
    for path in paths:
        ordinary_ancestors(path)
        key = path.relative_to(recipes.ROOT).as_posix()
        current[key] = runner.digest(path)
    return current, {p.relative_to(recipes.ROOT).as_posix() for p in base}, stage


def differences(record, current, required, stage, site):
    old = record["inputs"]
    changed = {k for k in required | old.keys() if k not in current or current[k]!=old.get(k)}
    reasons = set()
    if record.get("build") and record["build"]!=stage:
        reasons.add("native stage")
    for path in changed:
        if path==site+"/review.json":
            reasons.add("review recipe")
        elif path.startswith(site+"/"):
            reasons.add("Place")
        elif path.startswith(CHECK_PREFIX):
            reasons.add("checks")
        elif path.startswith((".build/yew_banks/","reports/yew_banks/")):
            reasons.add("separate replay inputs")
        else:
            reasons.add("runtime")
    return ", ".join(sorted(reasons)) or "match"


def outcome(stamp, record):
    test = record.get("result")
    if not test:
        return "unfinished"
    if not test.get("passed"):
        return "failed"
    if "live_storage" not in test:
        return "prior format"
    if not (test["private_desktop"] and test["runtime_slot"]["qualified"] and not test["changed"]
            and not test["resources"]["exceeded"] and not test["live_storage"]["reason"]):
        return "disqualified"
    # Check the result hash even for an old revision. A valid single route
    # or a successful private launch says nothing about paired performance.
    if runner.source_receipt(stamp) != record:
        raise ValueError("Receipt changed "+stamp)
    return "recorded"


def describe(items, spec, home, recipe, seed):
    draft = admission.describe(spec,home,recipes.outputs(items))
    decision = home/"admission.json"
    enabled = decision.exists() and admission.approved(json.loads(decision.read_bytes()),draft,recipes.ROOT)
    current, required, stage = signatures(home)
    site = home.relative_to(recipes.ROOT).as_posix()
    rows = select(local_records(),spec["id"],recipe,seed)
    lines = [spec["label"]+" | "+spec["id"]+" | revision "+str(draft["revision"]),
             "Candidate "+draft["sha256"],
             "Normal generation "+("ON" if enabled else "OFF")+" | verified private stage "+(stage or "unavailable"),
             "Latest attempt per reader and world type. Each result describes one launch.",
             "Step | reader | contents | scenario | result | changed inputs | receipt"]
    for step in STEPS:
        keys = sorted(k for k in rows if k[0]==step)
        for key in keys:
            stamp,record = rows[key]
            result = outcome(stamp, record)
            changed = differences(record,current,required,stage,site) if "inputs" in record else "unknown"
            scenario = f"{record['recipe']} {record['generator']} seed {record['seed']}"
            if record.get("survey_cases"):
                scenario = str(len(record["survey_cases"]))+" surveys"
            if record.get("prefetch"):
                scenario += " · loader " + record["prefetch"]
            lines.append(" | ".join((*key,scenario,result,changed,stamp)))
    if not rows:
        lines.append("No matching local runs.")
    missing = [step for step in STEPS if not any(k[0]==step for k in rows)]
    if missing:
        lines.append("No recorded attempt (includes optional checks) | "+", ".join(missing))
    lines += ["Evidence categories | "+", ".join(draft["evidence"]),
              "Source hashes cover the recorded inputs. Use survey, audit and cost to verify complete comparisons.",
              "Retained reports | "+str(runner.storage.REPORTS)]
    return "\n".join(lines)
