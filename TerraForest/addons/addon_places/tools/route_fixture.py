# SPDX-License-Identifier: 0BSD
"""Read-only adapter for retained pre-library route pairs.

The main travel driver also accepts ordinary creation receipts. The adapter
below only interprets the previous generation format. Never load a supplied
binary or an arbitrary script from an evidence folder.
"""
import json
import zipfile

from bootstrap_native import digest
from retained_artifacts import ordinary_ancestors
from recipes import ROOT, require

# The previous publication experiment had no cross-Place manifest.
# Pin both its complete archive and the original source overlay by digest.
EXPEDITION = {
    "20261229T153120901400Z": ("A", "20261229T121121538083Z",
       "e3a7a59bdb0d0f31147b2f0a7325f732a454eb74750238dfbb5307900bd91f40",
       "9cee8862173d3b7d9e76a95d14ca17774c203e1fbc4908251892a38e4e008f58"),
    "20261229T152905101951Z": ("B", "20261229T132111497479Z",
       "a2eeab570c78e87335dee8c8555f678f2ee4287ed2971223c7c26b1accfe1808",
       "99f2ea6803a002f1588e7a2a4498ad2ef32bf74c7b1576ff5b878511a39dbaf1"),
}


def open_legacy(args, home):
    require(args.checkpoint in EXPEDITION and args.identity == "place.next.hollow_yew"
            and args.recipe == "expedition" and args.generator == 35 and args.seed == 1703,
            "Unrecognised pre-library replay")
    phase, key, bundle_hash, region_hash = EXPEDITION[args.checkpoint]
    family = "yew_banks"
    region = ROOT/".build"/family/key
    data = region/"region.trw"
    index = region/"region.trw.regions/catalog.tfrc"
    packed = region.parent/args.checkpoint/"bindings.zip"
    proof = ROOT/"reports"/family
    creation = proof/key/"run.json"
    values = proof/key/"results.json"
    historical = proof/args.checkpoint/"run.json"
    files = [data,index,packed,creation,values,historical]
    for path in files:
        ordinary_ancestors(path)
    original = json.loads(historical.read_bytes())
    source = json.loads(creation.read_bytes())
    summary = json.loads(values.read_bytes())
    require(original["result"]["passed"] and source["result"]["passed"] and not summary["failures"]
            and original["world"] == key and digest(packed) == original["bindings"] == bundle_hash
            and digest(data) == summary["file_sha256"] == source["archive"] == region_hash
            and digest(index) == summary["region_index"], "Invalid retained route or world")
    overlays = {}
    if phase == "A":
        with zipfile.ZipFile(packed) as archive:
            for path in [home/"landscape.gd", home/"ground.gdshaderinc",
                         ROOT/"addons/volumetric_terrain/terrain.gdshader"]:
                name = path.relative_to(ROOT).as_posix()
                overlays[name] = archive.read(name)
        # In A the landscape script inserts its own surface after startup.
        # Prevent duplicate insertion by today's multi-Place terrain loader.
        path = "addons/addon_places/runtime/registry.gd"
        text = (ROOT/path).read_bytes()
        first = b"if row.site.ENABLED and row.finish:"
        require(text.count(first)==1, "Changed terrain finish binding")
        overlays[path] = text.replace(first, b"if row.site.ENABLED and row.finish and row.marker!=7200:")
    position = [float(v) for v in summary["marker"].strip("()").split(",")]
    require(len(position)==3 and position==[1784.,50.,1011.], "Changed fixture entrance")
    meta = dict(phase=phase, region=region.relative_to(ROOT).as_posix(), marker=position,
                archive=region_hash, groups=summary["sections"], props=summary["props"],
                source=args.checkpoint, index=summary["region_index"])
    return meta, overlays, files
