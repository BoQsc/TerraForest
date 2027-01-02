# SPDX-License-Identifier: 0BSD
"""Check role-based experience contracts against the worktree or Git index."""
import argparse
import contextlib
import datetime as dt
import fnmatch
import hashlib
import io
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from collections import Counter

ROOT = Path(__file__).resolve().parents[1]
REGISTRY = "docs/experience_registry.json"
REPORTS = ROOT / "reports/checks"
ROLES = ("player", "developer", "admin", "multiplayer")
STAMP = "%Y%m%dT%H%M%S%fZ"
TAG = "--experience-source="
WINDOW = 300
MAX_AGE = dt.timedelta(days=7)
ROLE_PACKAGES = ("addons/player_runtime/", "addons/addon_game_session/", "addons/addon_coop_gameplay/",
                 "addons/addon_player_hud/", "addons/tf_player_hud/", "addons/tf_player_view_old/")
RUNTIME_ROOTS = ("addons/", "demo/", "vehicle_demo/", "mods/")
RUNTIME_SUFFIXES = (".gd", ".cs", ".gdextension", ".cpp", ".cc", ".cxx", ".c", ".hpp", ".h", ".inl",
                    ".dll", ".so", ".dylib", ".tscn", ".scn", ".tres", ".res", ".json", ".cfg",
                    ".gdshader", ".gdshaderinc", ".glsl")


def git(*args):
    return subprocess.check_output(["git", *args], cwd=ROOT)


def names(*args):
    return git(*args, "-z").decode().split("\0")[:-1]


def unique_fields(pairs):
    fields = {}
    for key, value in pairs:
        if key in fields:
            raise ValueError(f"duplicate registry key {key}")
        fields[key] = value
    return fields


def read_registry(ref):
    raw = (ROOT / REGISTRY).read_bytes() if ref is None else git("show", ref + ":./" + REGISTRY)
    return json.loads(raw, object_pairs_hook=unique_fields)


def snapshot(staged):
    """Use index blob identities, replacing only actually dirty files for live runs."""
    files = {}
    for entry in names("ls-files", "--stage"):
        meta, path = entry.split("\t", 1)
        mode, oid, stage = meta.split()
        if stage != "0":
            raise ValueError(f"unmerged path {path}")
        files[path] = oid
    changed = set(names("diff", "--relative", "--name-only", "--no-renames",
                        *(["--cached"] if staged else []), "HEAD"))
    if not staged:
        new = set(names("ls-files", "--others", "--exclude-standard"))
        changed.update(new)
        for path in new | set(names("diff-files", "--relative", "--name-only", "--no-renames")):
            if path:
                if (ROOT / path).is_file():
                    files[path] = None
                else:
                    files.pop(path, None)
    return files, changed - {""}


def digest(data):
    return hashlib.sha256(json.dumps(data, sort_keys=True, separators=(",", ":")).encode()).hexdigest()


def script(name):
    return "game_session_controls" if name in ("session_authority", "session_original") else name


def validate(reg, files):
    areas, probes, contracts = reg["areas"], reg["probes"], reg["contracts"]
    if reg["version"] != 1 or not probes or not contracts:
        raise ValueError("invalid or empty experience registry")
    matched = {}
    for area, patterns in areas.items():
        if not isinstance(patterns, list) or not patterns:
            raise ValueError(f"empty area {area}")
        paths = set()
        for pattern in patterns:
            if any(c in pattern for c in "*?["):
                found = set(filter(re.compile(fnmatch.translate(pattern)).match, files))
            else:
                found = {pattern} if pattern in files else set()
            if not found or ".." in pattern or pattern.startswith("/"):
                raise ValueError(f"{area}: missing or unsafe mapping {pattern}")
            paths.update(found)
        matched[area] = paths
    for name, spec in probes.items():
        if not re.fullmatch("[a-z][a-z0-9_]*", name) or f"tests/{script(name)}.gd" not in files:
            raise ValueError(f"missing probe {name}")
        if (spec["mode"] not in ("headless", "isolated-render") or not spec["marker"].strip()
                or type(spec.get("min_assertions", 0)) is not int or spec.get("min_assertions", 0) < 0
                or not isinstance(spec["expect"], list) or not spec["expect"]
                or not all(line.strip() for line in spec["expect"])):
            raise ValueError(f"incomplete probe {name}")
    if probes.get("game_session_controls") != probes.get("session_original"):
        raise ValueError("the default and Original sessions must prove the same outcomes")
    paths = {}
    for key, row in contracts.items():
        if (not re.fullmatch("[a-z]+[.][a-z][a-z0-9_]*", key) or key.split(".")[0] not in ROLES
                or row["priority"] not in ("P0", "P1", "P2", "P3") or not row["outcome"].strip()
                or not row["areas"] or set(row["areas"]) - areas.keys()
                or set(row["probes"]) - probes.keys() or not (row["probes"] or row.get("review"))):
            raise ValueError(f"invalid contract {key}")
        paths[key] = set.union(*(matched[a] for a in row["areas"]))
        paths[key].update(f"tests/{script(p)}.gd" for p in row["probes"])
        if "review" in row:
            gap = row["review"]
            drivers = {f"tests/{n}.gd" for n in gap["drivers"]}
            if (not drivers or not drivers <= files.keys() or gap["reference"] not in files
                    or not gap["reason"].strip()):
                raise ValueError(f"{key}: incomplete review or missing driver/reference")
            paths[key].update(drivers)
    for role in ROLES:
        if not any(k.startswith(role+".") and r["priority"] == "P0" and r["probes"]
                   for k, r in contracts.items()):
            raise ValueError(f"{role}: no automated P0")
    for field in ("areas", "probes"):
        unused = reg[field].keys() - {v for r in contracts.values() for v in r[field]}
        if unused:
            raise ValueError(f"unassigned {field}: {sorted(unused)}")
    return paths


def impact(reg, paths, changed):
    # A removed or renamed file is absent from the candidate snapshot. Match
    # the deletion against the glob too, even when other members still exist.
    areas = {area for area, patterns in reg["areas"].items()
             if any(fnmatch.filter(changed, pattern) for pattern in patterns)}
    return {key for key, row in reg["contracts"].items()
            if paths[key] & changed or areas.intersection(row["areas"])}


def multiplayer_gaps(reg, paths, changed, removed=(), previous=None):
    """Require a mandatory multiplayer probe for each runtime path, including removals."""
    pending = {p for p in changed if p == "project.godot" or (
        p.startswith(RUNTIME_ROOTS) and p.lower().endswith(RUNTIME_SUFFIXES))}
    deleted = pending.intersection(removed)
    for key, row in reg["contracts"].items():
        if not pending:
            break
        if not (key.startswith("multiplayer.") and row["priority"] in ("P0", "P1") and row["probes"]):
            continue
        pending.difference_update(paths[key])
        # A deleted member is absent from paths. A surviving wildcard selects
        # its owner via impact(). Removing an exact mapping requires a recorded
        # migration and retests the same stable ID via parity().
        if deleted:
            for source in (reg, previous):
                if source and key in source["contracts"]:
                    for area in source["contracts"][key]["areas"]:
                        for pattern in source["areas"][area]:
                            pending.difference_update(fnmatch.filter(deleted, pattern))
    return sorted(pending)


def parity(old, new):
    """Reject silent retirement. Compare semantics as well as file coverage."""
    altered = set()
    for key, before in old["contracts"].items():
        if key not in new["contracts"]:
            raise ValueError(f"{key}: stable ID removed")
        after = new["contracts"][key]
        reduced = bool(after["priority"] > before["priority"]
                   or before["outcome"] != after["outcome"]
                   or set(before["probes"]) - set(after["probes"])
                   or set(before["areas"]) - set(after["areas"])
                   or ("review" in before and set(before["review"]["drivers"])
                       - set(after.get("review", {}).get("drivers", []))))
        for area in before["areas"]:
            reduced |= bool(set(old["areas"][area]) - set(new["areas"].get(area, [])))
        for probe in before["probes"]:
            was, now = old["probes"][probe], new["probes"].get(probe, {})
            reduced |= (was["mode"] != now.get("mode") or was["marker"] != now.get("marker")
                        or now.get("min_assertions", 0) < was.get("min_assertions", 0)
                        or bool(set(was["expect"]) - set(now.get("expect", []))))
        if reduced and (not after.get("decision", "").strip() or before.get("decision") == after["decision"]):
            raise ValueError(f"{key}: lost coverage or changed promise, document the approved decision and replacement")
    for key, row in new["contracts"].items():
        previous = old["contracts"].get(key)
        if (previous != row or any(old["areas"].get(a) != new["areas"][a] for a in row["areas"])
                or any(old["probes"].get(p) != new["probes"][p] for p in row["probes"])):
            altered.add(key)
    return altered


def blobs(files, relevant):
    for path in sorted(relevant):
        if files[path] is None:
            # Git applies the same attributes and line endings it will use at add time.
            files[path] = git("hash-object", "--", path).decode().strip()
        yield path, files[path]


def signature(reg, paths, files, probe):
    rows = {k: r for k, r in reg["contracts"].items() if probe in r["probes"]}
    relevant = set.union(*(paths[k] for k in rows))
    return digest([probe, reg["probes"][probe], rows, list(blobs(files, relevant))])


def reviews(reg, paths, files):
    result = {}
    for key, row in reg["contracts"].items():
        if "review" not in row:
            continue
        review = row["review"]
        record = review.get("verified")
        # A reviewed record must link a versioned note for this exact scope.
        source = digest([key, row["outcome"], review["drivers"], list(blobs(files, paths[key]))])
        state = "review"
        if record:
            note = record["evidence"]
            if (not record["reviewer"].strip() or not note.startswith(("docs/", "issues/"))
                    or not note.endswith(".md") or note not in files
                    or not re.fullmatch("[0-9a-f]{64}", record["source"])):
                raise ValueError(f"{key}: incomplete review record")
            state = "passed" if record["source"] == source else "stale"
        result[key] = dict(state=state, source=source)
    return result


def extras(name):
    flags = ["--lab-exclusive-runtime"]
    if name == "creative_repetition":
        flags.append("--chain")
    if name in ("player_action_hover", "drop_key_standard"):
        flags += ["--no-captures", "--gameplay-construction"]
    if name == "session_authority":
        flags.append("--experience-authority")
    if name == "session_original":
        flags.append("--player-view=original")
    return flags


def inspect_log(spec, log):
    lines = log.splitlines()
    missing = [token for token in [spec["marker"], *spec["expect"]]
               if not any(line.startswith(token) for line in lines)]
    bad = [line[:150] for line in lines if line.startswith(("FAIL ", "SCRIPT ERROR:", "ERROR:"))
           or re.search(r'\bfailures[" ]*[:=]\s*[1-9]', line)]
    count = sum(line.startswith("PASS ") for line in lines)
    if count < spec.get("min_assertions", 0):
        missing.append(f"at least {spec['min_assertions']} assertions (found {count})")
    return dict(assertions=count or None,
                missing=missing, errors=bad[:3])


def receipts(folder=REPORTS, limit=WINDOW):
    # Bound normal hook IO. No additional cache, report directory or save.
    dirs = sorted((p for p in folder.iterdir() if re.fullmatch(r"\d{8}T\d{12}Z", p.name)),
                  reverse=True)[:limit] if folder.is_dir() else []
    for path in dirs:
        try:
            data = json.loads((path / "run.json").read_bytes())
        except (OSError, ValueError):
            continue
        if data.get("utc") == path.name:
            yield data


def driver(data):
    cmd = data.get("command", [])
    if "--script" in cmd and cmd.index("--script")+1 < len(cmd):
        script = cmd[cmd.index("--script")+1]
        if script == "res://tests/game_session_controls.gd" and "--experience-authority" in cmd:
            return "session_authority"
        if script == "res://tests/game_session_controls.gd" and "--player-view=original" in cmd:
            return "session_original"
        if script.startswith("res://tests/"):
            return Path(script).stem
    return None


def audit_history(reg, history):
    """Historical observations include old variants and never qualify a candidate."""
    names = set(reg["probes"])
    for row in reg["contracts"].values():
        names.update(row.get("review", {}).get("drivers", []))
    audit = {name: {"counts": Counter()} for name in sorted(names)}
    for data in history:  # newest first
        name = driver(data)
        if name not in audit:
            continue
        result = data.get("result") or {}
        state = ("passed" if result.get("passed") is True
                 else "blocked" if result.get("launch_error") or result.get("exit_code") is None
                 else "failed")
        entry = audit[name]
        entry["counts"][state] += 1
        entry.setdefault("latest", state)
        entry.setdefault("last_" + state, data["utc"])
        if state != "blocked":
            entry.setdefault("completed", state)
    return audit


def verdict(data, name, spec, source, now, native, log):
    cmd = data["command"]
    result = data.get("result", {})
    if not result or result.get("launch_error") or result.get("cancelled"):
        return "blocked"
    if (result.get("timed_out") or result.get("exit_code") != 0 or result.get("diagnostics")
            or result.get("passed") is not True):
        return "failed"
    if os.name == "nt" and result.get("private_desktop") is not True:
        return "blocked"
    rendered = spec["mode"] == "isolated-render"
    if (driver(data) != name or data.get("isolated_render") != rendered
            or ("--isolated-render" in cmd) != rendered or ("--headless" in cmd) == rendered
            or data.get("headless") != (not rendered) or data.get("packaged") is not False
            or data.get("persistent") is not False or "--temporary" not in cmd
            or data.get("required_text") != spec["marker"] or not result.get("required_text_found")
            or not set(extras(name)) <= set(cmd)
            or (script(name) == "game_session_controls" and data.get("fixture_unchanged") is not True)):
        return "blocked"
    # Forbid an override or preview branch from satisfying the ordinary variant.
    flags = cmd[cmd.index("--")+1:] if "--" in cmd else []
    controls = ("--world-slot=", "--derived-cache=", "--check-evidence-dir=", TAG)
    expected = ["--temporary", *extras(name)]
    if rendered:
        expected.append("--isolated-render")
    if script(name) == "game_session_controls":
        expected.append("--snapshot-readonly")
    if sorted(a for a in flags if not a.startswith(controls)) != sorted(expected):
        return "blocked"
    if ([a for a in cmd if a.startswith(TAG)] != [TAG + source] or data.get("native_sha256") != native
            or not dt.timedelta(0) <= now - dt.datetime.strptime(data["utc"], STAMP) <= MAX_AGE):
        return "stale"
    if log is None:
        return "archived" if data.get("archive") else "blocked"
    if log["missing"] or log["errors"]:
        return "failed"
    return "passed"


def run_probe(name, spec, source, runtime=None):
    """Delegate all isolation, reservations, fixture checks and retention to the existing runner."""
    import run_godot_check as runner
    args = [script(name), "--" + spec["mode"], "--timeout", "240", "--require", spec["marker"],
            "--", *extras(name), TAG + source]
    print(f"Running {name} ({spec['mode']})", flush=True)
    stream = io.StringIO()
    with contextlib.redirect_stdout(stream):
        result = runner.main(args, runtime=runtime)
    output = stream.getvalue().strip().splitlines()
    print(output[-1], flush=True)
    folder = Path(output[-1].split(" ", 1)[1])
    if folder.parent != REPORTS:
        raise ValueError(f"{name}: no protected receipt")
    if result:
        return False
    manifest = folder / "run.json"
    data = json.loads(manifest.read_bytes())
    if driver(data) != name or TAG + source not in data["command"]:
        raise ValueError(f"{name}: mismatched runner receipt")
    log = (folder / "console.log").read_text(encoding="utf-8", errors="replace")
    checked = inspect_log(spec, log)
    live = read_registry("" if runtime else None)
    files, _ = snapshot(runtime is not None)
    after = signature(live, validate(live, files), files, name)
    if after != source:
        raise ValueError(f"{name}: relevant files changed during the run")
    if checked["missing"] or checked["errors"]:
        print(name, checked)
        return False
    return True


def native_hashes(staged=False):
    hashes = {str(p.relative_to(ROOT)): hashlib.sha256(p.read_bytes()).hexdigest()
              for p in (ROOT / "addons").glob("*/bin/*.dll")}
    if staged:
        # A concurrent local build must not qualify a different DLL in the commit.
        indexed = set(git("ls-files", "-z", "--", "addons/*/bin/*.dll").decode().split("\0")[:-1])
        dirty = set(git("diff", "--relative", "--name-only", "-z", "--", "addons/*/bin/*.dll").decode().split("\0"))
        for path in indexed & dirty:
            hashes[str(Path(path))] = hashlib.sha256(git("show", ":./"+path)).hexdigest()
        hashes = {str(Path(path)): hashes[str(Path(path))] for path in indexed}
    return hashes


def evidence(reg, wanted, history, native, now, folder=REPORTS):
    found = {name: [] for name in wanted}
    reasons = {}
    for data in history:
        name = driver(data)
        if name not in wanted:
            continue
        if not any(flag.startswith(TAG) for flag in data["command"]):
            continue
        spec = reg["probes"][name]
        run = folder / data["utc"]
        log = None
        try:
            log = inspect_log(spec, (run / "console.log").read_text(encoding="utf-8", errors="replace"))
        except OSError:
            data["archive"] = (run / "homestead.archive.json").is_file()
        current = verdict(data, name, spec, wanted[name], now, native, log)
        if not found[name]:
            if current == "stale":
                if TAG + wanted[name] not in data["command"]:
                    reasons[name] = "mapped inputs or probe changed"
                elif native != data.get("native_sha256"):
                    reasons[name] = "native libraries changed"
                else:
                    reasons[name] = "receipt outside the freshness window"
            elif current == "failed":
                reasons[name] = ("required assertions missing" if log and log["missing"]
                                 else "probe failed, inspect the runner diagnostics")
            elif current == "blocked":
                reasons[name] = "incomplete run or unverified execution conditions"
            elif current == "archived":
                reasons[name] = "archived console evidence"
        prior_success = (data.get("result", {}).get("passed") is True
                         and log is not None and not log["missing"] and not log["errors"]
                         and current in ("passed", "stale"))
        found[name].append((data["utc"], current, log["assertions"] if log else None, prior_success))
    results = {}
    for name, rows in found.items():
        stamp, state, count, _ = rows[0] if rows else (None, "missing", None, False)
        last_pass = next((t for t, _, _, success in rows if success), None)
        results[name] = dict(state=state, receipt=stamp, assertions=count, runs=len(rows),
                             reason=reasons.get(name, "" if stamp else "no tagged receipt in window"),
                             last_pass=last_pass, regressed=state == "failed" and bool(last_pass))
    return results


def dashboard(contracts, selected, results, review):
    statuses, totals, priorities = {}, {role: Counter() for role in ROLES}, {}
    for key in sorted(selected):
        row = contracts[key]
        states = {results[p]["state"] for p in row["probes"]}
        if "review" in row:
            states.add(review[key]["state"])
        status = next(s for s in ("failed", "blocked", "missing", "stale", "archived", "review", "passed") if s in states)
        statuses[key] = status
        totals[key.split(".")[0]][status] += 1
        priorities.setdefault(row["priority"], Counter())[status] += 1
    return dict(contracts=statuses, roles=totals, priorities=priorities, probes=results,
                reviews={k: review[k] for k in sorted(selected) if k in review})


def main(argv=None):
    parser = argparse.ArgumentParser(description=__doc__)
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="validate registry and parity only")
    mode.add_argument("--plan", action="store_true", help="show affected workflows and drivers")
    mode.add_argument("--status", action="store_true", help="measure every registered workflow")
    mode.add_argument("--history", action="store_true", help="audit all retained runner receipts, including old variants")
    mode.add_argument("--release", action="store_true", help="require all scopes including open reviews")
    mode.add_argument("--run", action="store_true", help="run selected protected probes serially")
    parser.add_argument("--staged", action="store_true", help="use only the index, enforce affected P0/P1 by default")
    parser.add_argument("--isolated-index", action="store_true",
                        help="mount staged runtime inputs for --run --staged without modifying unrelated edits")
    parser.add_argument("--all", action="store_true", help="select all workflows")
    parser.add_argument("--id", action="append", default=[], help="select a stable ID, repeatable")
    parser.add_argument("--base", default="HEAD", help="compare against a pre-replacement Git revision")
    parser.add_argument("--json", action="store_true", help="machine-readable report")
    args = parser.parse_args(argv)
    if args.run and args.json:
        parser.error("--run prints runner paths, use --status --json for structured output")
    base = git("rev-parse", "--verify", "--end-of-options", args.base+"^{commit}").decode().strip()
    reg = read_registry("" if args.staged else None)
    files, changed = snapshot(args.staged)
    paths = validate(reg, files)
    review = reviews(reg, paths, files)
    if args.history:
        audit = audit_history(reg, receipts(limit=None))
        if args.json:
            print(json.dumps(audit, indent=2))
        else:
            print("Historical observations only. Driver variants and revisions may differ.")
            for name, info in audit.items():
                state = info.get("latest", "missing")
                print(name, state, info.get("last_"+state, "-"), dict(info["counts"]))
        return 0
    old = git("ls-tree", "--name-only", base, "--", REGISTRY)
    previous = read_registry(base) if old else None
    altered = parity(previous, reg) if previous else set()
    if args.base != "HEAD":
        changed |= set(names("diff", "--relative", "--name-only", "--no-renames", base, "HEAD"))
    contracts = reg["contracts"]
    if set(args.id) - contracts.keys():
        parser.error("unknown ID")
    affected = altered | impact(reg, paths, changed)
    selected = (set(contracts) if args.all or args.status or args.release
                else set(args.id) if args.id else affected)
    if args.staged and not (args.run or args.check or args.plan):
        selected |= affected
    probes = sorted({p for key in selected for p in contracts[key]["probes"]})
    uncovered = sorted(p for p in changed - set.union(*paths.values()) if p in files and
                       p.startswith(("addons/", "demo/")) and p.endswith((".gd", ".tscn", ".cpp", ".hpp", ".gdextension")))
    unregistered = [p for p in uncovered if p.startswith(ROLE_PACKAGES)]
    gaps = multiplayer_gaps(reg, paths, changed, changed - files.keys(), previous)
    if gaps and not args.json:
        print("Add automated P0/P1 multiplayer coverage for:", ", ".join(gaps[:12]))
    if args.check or args.plan:
        summary = dict(registered=len(contracts), probes=probes, affected=sorted(selected),
                       review={k: review[k] for k in sorted(selected) if k in review}, unmapped=uncovered,
                       unregistered=unregistered, multiplayer_gaps=gaps)
        print(json.dumps(summary, indent=2) if args.json else
              f"{len(contracts)} contracts, {len(reg['probes'])} probes. Affected: {', '.join(sorted(selected)) or 'none'}\n"
              f"Run: {', '.join(probes) or 'none'}. Review: {', '.join(summary['review']) or 'none'}")
        if uncovered and not args.json:
            print("Unmapped, assess for new experience contracts:", ", ".join(uncovered[:12]))
        return int(bool(gaps) and args.check)
    wanted = {p: signature(reg, paths, files, p) for p in probes}
    unsuccessful = bool((gaps and (not args.id or args.staged or args.release or args.all))
                        or (unregistered and (args.staged or args.release)))
    if args.isolated_index and not (args.run and args.staged):
        parser.error("--isolated-index requires --run --staged")
    if args.run:
        with contextlib.ExitStack() as stack:
            runtime = None
            if args.isolated_index and wanted:
                from staged_runtime import staged_runtime
                runtime = stack.enter_context(staged_runtime())
            if args.staged and wanted and native_hashes(True) != (runtime.native() if runtime else native_hashes()):
                raise ValueError("working native libraries differ from the staged candidate")
            for name, source in wanted.items():
                live = read_registry("" if runtime else None)
                work, _ = snapshot(runtime is not None)
                if signature(live, validate(live, work), work, name) != source:
                    raise ValueError(f"{name}: inputs changed or differ from the index")
                if not run_probe(name, reg["probes"][name], source, runtime):
                    unsuccessful = True
        # A long run can outlive a parallel edit to an already tested file.
        current = read_registry("" if args.staged else None)
        refreshed, _ = snapshot(args.staged)
        updated = validate(current, refreshed)
        if any(signature(current, updated, refreshed, p) != wanted[p] for p in wanted):
            raise ValueError("mapped inputs changed during the suite, recheck affected workflows")
    now = dt.datetime.now(dt.timezone.utc).replace(tzinfo=None)
    results = evidence(reg, wanted, receipts(), native_hashes(args.staged), now) if wanted else {}
    report = dashboard(contracts, selected, results, review)
    report["unmapped"] = uncovered
    report["unregistered"] = unregistered
    report["multiplayer_gaps"] = gaps
    if args.json:
        print(json.dumps(report, indent=2))
    else:
        for role, counts in report["roles"].items():
            if counts:
                print(f"{role}: {counts['passed']}/{sum(counts.values())} verified", dict(counts))
        for key, state in report["contracts"].items():
            row = contracts[key]
            print(row["priority"], key, state, row.get("review", {}).get("reason", "") if state != "passed" else "")
        for name, info in results.items():
            print(name, info["state"], info["receipt"] or "-", info["reason"],
                  "REGRESSION" if info["regressed"] else "")
        if uncovered:
            print("Unmapped, assess for new experience contracts:", ", ".join(uncovered[:12]))
        if unregistered:
            print("Register role package changes:", ", ".join(unregistered[:12]))
        if not selected:
            print("No registered experience affected.")
    if args.status:
        return 0
    if args.release or args.all:
        return int(unsuccessful or any(s != "passed" for s in report["contracts"].values()))
    required = {p for k in selected if args.run or args.all or args.id or contracts[k]["priority"] in ("P0", "P1")
                for p in contracts[k]["probes"]}
    missing = sorted(p for p in required if results[p]["state"] != "passed")
    if missing and not args.json:
        print("Required evidence missing or unsuccessful. Run py -3 -B tools/check_experience.py --run"
              + (" --staged" if args.staged else "")
              + (" --base " + base if args.base != "HEAD" else "")
              + "".join(" --id " + key for key in args.id))
    # An unautomated path must not silently pass as a result of an empty suite.
    # Wider acceptance (e.g. two machines) remains a separate release decision.
    automated = set().union(*(paths[k] for k in selected if contracts[k]["probes"]))
    unresolved = [k for k in selected if k in review and review[k]["state"] != "passed"
                  and (k in args.id or (contracts[k]["priority"] in ("P0", "P1")
                       and bool((changed & paths[k]) - automated)))]
    if unresolved and not args.json:
        print("Review evidence required:", ", ".join(sorted(unresolved)))
    return int(unsuccessful or bool(missing or unresolved))


if __name__ == "__main__":
    try:
        sys.exit(main())
    except (OSError, ValueError, KeyError, TypeError, subprocess.CalledProcessError) as error:
        print(f"Experience check blocked: {error}", file=sys.stderr)
        sys.exit(2)
