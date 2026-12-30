# SPDX-License-Identifier: 0BSD
"""Count bundled source collections before creating a map or publishing a site.

The actual host can also enable third-party providers. Its catalogue audit
remains authoritative. A parked design consumes no shared slots.
"""
import json
import math

# NativeResidentLights::configure, with four active lights per camera.
SOURCE_LIMIT = 64
PAD_HALF_WIDTH = 48
STRIP_HALF_WIDTH = 16
SURVEY_LIMIT = 8192


def bundled(root):
    manifest = root / "addons/house_lights/house_lights.module.json"
    baseline = [entry["id"] for entry in json.loads(manifest.read_bytes())["providers"]
                if entry["capability"] == "world_light"]
    for file in sorted((root / "addons/structures/packs").glob("*/pack.json")):
        for obj in json.loads(file.read_bytes())["objects"]:
            if "light" in obj:
                baseline.append("packs/" + file.parent.name + "/" + obj["id"] + "/v1")
    return baseline


def plan(items, library, files, baseline, include=()):
    request = set(include)
    if len(request) != len(include):
        raise ValueError("Select each Place at most once")
    result = {"bundled":list(baseline), "sites":{}, "limit":SOURCE_LIMIT}
    names = list(baseline)
    for spec, row, folder in items:
        identity = spec["id"]
        site = library / folder / "site.gd"
        text = files[site] if files is not None else site.read_bytes()
        if identity not in request and b"const ENABLED = true" not in text:
            continue
        request.discard(identity)
        fixtures = [row["key"] + "/" + light[0] + "/v1" for light in spec.get("lights",())]
        result["sites"][identity] = fixtures
        names.extend(fixtures)
    if request:
        raise ValueError("Unknown world recipes " + ", ".join(sorted(request)))
    if len(names) != len(set(names)):
        raise ValueError("Duplicate light source collection")
    result.update(used=len(names), remaining=SOURCE_LIMIT-len(names))
    return result


def survey_points(pad, approach):
    """Count inclusive 1 m pad and 0.5 m approach samples using the compiler's input strips."""
    def count(strip, scale):
        lo, hi, _, half = strip[:4]
        return (math.floor((hi-lo)*scale)+1)*(math.floor(2*half*scale)+1)
    return count(pad, 1) + count(approach, 2)


def preview(result, items):
    """Compare draft requirements to the two known limits without claiming a deployed reader."""
    new_pads = {}
    for spec, _, _ in items:
        if spec["id"] not in result["sites"]:
            continue
        terrain = spec["terrain"]
        pad, walk = terrain["pad"], terrain["approach"]
        used = survey_points(pad, walk)
        new_pads[spec["id"]] = dict(width_m=2*pad[3], depth_m=pad[1]-pad[0],
                                    survey_points=used, survey_remaining=SURVEY_LIMIT-used,
                                    requires_wide_pad=pad[3] > STRIP_HALF_WIDTH)
    return dict(result, target="draft", pads=new_pads, max_pad_width_m=2*PAD_HALF_WIDTH,
                max_approach_width_m=2*STRIP_HALF_WIDTH, active_light_limit=4,
                original_source_limit=8, requires_more_sources=result["used"] > 8)


def require_fit(result):
    if result["remaining"] < 0:
        details = ", ".join(f"{key} ({len(lights)})" for key, lights in result["sites"].items() if lights)
        raise ValueError(f"Light sources {result['used']}/{result['limit']} including "
                         f"{len(result['bundled'])} bundled and {details}. A source is a model type, "
                         "regardless of how many copies are placed. Review fixture types before activation.")
