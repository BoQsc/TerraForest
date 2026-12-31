# SPDX-License-Identifier: 0BSD
"""Select checks by what changed. This is a review plan, never an admission."""
import hashlib
import json

import admission
import recipes

# The generated index and per-site scripts belong to the content side.
# Keep the groups explicit so an unrelated tool or UI change does not
# invalidate successful reader tests for every building.
NATIVE = ("world_runtime", "structures", "volumetric_terrain", "player_runtime", "vegetation_runtime")
SHARED = {
    "generation": ("world_runtime/custom_world_plan.gd", "world_runtime/world_generation_plan.gd",
                   "world_runtime/generate_world_task.gd", "world_runtime/world_recipe.gd",
                   "world_runtime/survey_cache.gd", "addon_places/runtime/registry.gd",
                   "world_ecosystem/world_ecosystem.gd"),
    "models": ("world_runtime/world_services.gd", "structures/structures_world.gd",
               "structures/shape_catalog.gd", "house_lights/catalog.gd", "addon_places/runtime/recipe.gd"),
    "materials": ("structures/textures/arrays/terraforest.res", "structures/textures/arrays/original.res",
                  "structures/textures/arrays/expansion_v2.res", "structures/textures/town_and_yard/surfaces.res",
                  "structures/textures/town_and_yard/catalog.gd", "structures/construction_palette.gd"),
    "saves": ("tf_runtime/engine/save_store.gd", "world_runtime/world_persistence.gd"),
    "landscape": ("world_ecosystem/ground_cover.gd", "world_ecosystem/woodland_mesh.gd",
                  "volumetric_terrain/terrain.gdshader", "volumetric_terrain/runtime_assets.gd",
                  "addon_places/runtime/landscape.gd", "addon_places/runtime/roadside.gdshaderinc",
                  "addon_places/runtime/driveway.gdshaderinc"),
}
AFFECTED = {
    "generation": "Compare the changed planner and resulting world data.",
    "vegetation_runtime": "Check saved grove packets, tree identity, clearance and native vegetation work.",
    "models": "Compare object registration, placement and light selection.",
    "materials": "Verify palette IDs, appearance on existing buildings and affected rendering.",
    "saves": "Check old-world round trips and the changed save path.",
    "landscape": "Compare terrain contacts, visible cover and the affected gameplay route.",
}


def digest(root, files):
    result = hashlib.sha256()
    for path in sorted(files):
        if not path.is_file() or path.resolve() != path or not path.is_relative_to(root):
            raise ValueError(f"Missing or redirected runtime dependency {path}")
        data = path.read_bytes()
        if path.suffix not in (".dll", ".res"):
            data = data.replace(b"\r\n", b"\n")
        result.update(path.relative_to(root).as_posix().encode() + b"\0")
        result.update(hashlib.sha256(data).digest())
    return result.hexdigest()


def engine(root):
    base = root / "addons"
    hashes = {key: digest(root, [base / f for f in names]) for key, names in SHARED.items()}
    for name in NATIVE:
        folder = base / name
        files = [p for p in (folder / "native").rglob("*") if p.suffix in (".h", ".hpp", ".cpp")]
        libraries = list((folder / "bin").glob("*.dll"))
        if not files or not libraries:
            raise ValueError(f"Missing source or installed libraries for {name}")
        hashes[name] = digest(root, files + libraries + list(folder.glob("*.gdextension")))
    hashes["shared_headers"] = digest(root, [root / "native_toolchain.lock.json",
        base / "tf_runtime/api/thread_work.hpp", base / "tf_runtime/api/replication_records.hpp"])
    return hashes


def assess(prior, current, identity, fingerprint, spec):
    previous = prior.get("engine", {})
    changed = sorted(name for name in set(previous) | set(current)
                     if previous.get(name) != current.get(name))
    old = prior.get("sites", {}).get(identity)
    status = "new" if not old else "unchanged" if old == fingerprint else "edited"
    steps = []
    if not previous:
        steps.append("No shared baseline. Establish reader compatibility before world admission.")
    elif changed:
        for name in changed:
            steps.append(AFFECTED.get(name, f"Check changed native dependencies for {name} and their consumers."))
    if status != "unchanged" or changed:
        steps += ["Check the recipe, capacity, terrain fit, access and placement on the declared seeds.",
                  "Verify the map and ordinary gameplay, save and reload, and inspect this site's appearance."]
        if spec.get("models") or spec.get("paired_doors"):
            steps.append("Exercise the site's props, doors, lights and persistent interactions.")
        if spec.get("landscape") or "cover" in spec["terrain"]:
            steps.append("Inspect the ground, support, roof and clearance wherever applicable.")
        steps.append("Measure changed work and downstream impact. Compare affected rendering or travel if it changes.")
    return {"id": identity, "design": status, "changed_systems": changed, "checks": steps}


def describe(items, identity):
    if not recipes.has_runtime():
        raise ValueError("This checkout has authoring tools only. Use check and capacity before runtime review.")
    path = recipes.LIB / "review_baseline.json"
    baseline = json.loads(path.read_bytes()) if path.is_file() else {}
    if baseline and (baseline.get("schema") != 1 or not baseline.get("engine")):
        raise ValueError("Invalid shared review baseline")
    compiled = recipes.outputs(items)
    sites = {s["id"]: admission.fingerprint(s, recipes.LIB / f, compiled) for s, _, f in items}
    for spec, _, folder in items:
        if spec["id"] != identity:
            continue
        result = assess(baseline, engine(recipes.ROOT), identity, sites[identity], spec)
        result["road_connection"] = recipes.connection_notice(spec)
        plan = recipes.encounters.sheet(recipes.LIB / folder)
        result["encounters"] = recipes.encounters.notice(plan)
        if plan is None:
            result["checks"].append(result["encounters"])
        elif plan.get("residents") and (result["design"] != "unchanged" or result["changed_systems"]):
            result["checks"].append("Check every resident's support, wake space, population capacity and persistence.")
        previous = baseline.get("sites", {})
        siblings = sorted(k for k in set(sites) | set(previous)
                          if k != identity and sites.get(k) != previous.get(k))
        result["other_changed_sites"] = siblings
        if siblings:
            result["checks"].append("Check combined capacity, marker uniqueness and overlapping lots with those sites.")
        result["baseline"] = baseline.get("site_references", {}).get(identity, baseline.get("reference"))
        result["scope"] = "Known Places dependencies only. Confirm changes outside these groups separately."
        result["normal_generation"] = b"const ENABLED = true" in (recipes.LIB / folder / "site.gd").read_bytes()
        if result["design"] == "unchanged" and not result["normal_generation"]:
            result["checks"].append("Review the disabled binding and admission before expecting normal placement.")
        return result
    raise ValueError(f"No world recipe for {identity}")
