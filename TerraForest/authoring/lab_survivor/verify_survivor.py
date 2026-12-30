# SPDX-License-Identifier: 0BSD
"""Check or publish one reviewed survivor GLB without touching Godot or its cache."""
import argparse
from hashlib import sha256
import json
import math
import struct
import zlib

from check_hands import construction, validate
from pack_survivor import SOURCE, Survivor, document, fitted
from hand_source import authored_hands, verify_visible

PART = SOURCE.parents[2]/".build"/"survivor-profile.glb.part"


def performance(packet):
    doc, start = document(packet)
    info = doc["extras"]["terraForest"]
    view = doc["bufferViews"][info["performanceZlib"]]
    at = start+view["byteOffset"]
    stream = zlib.decompressobj()
    raw = stream.decompress(packet[at:at+view["byteLength"]], 96*1024**2)
    if not stream.eof or sha256(raw).hexdigest() != info["performanceSHA256"]:
        raise ValueError("Invalid performance packet")
    size, = struct.unpack_from("<I", raw)
    return json.loads(raw[4:4+size]), raw[4+size:]


def verify_contacts(packet, doc, builder):
    """Match the actual drawn triangles, even across material partitions."""
    from collections import Counter
    _, start = document(packet)

    def array(index, fmt):
        acc = doc["accessors"][index]
        view = doc["bufferViews"][acc["bufferView"]]
        at = start+view["byteOffset"]
        return list(struct.iter_unpack("<"+fmt, packet[at:at+view["byteLength"]]))

    def point(v, sign=1):
        return round(sign*v[0], 7), round(v[1], 7), round(v[2], 7)

    hand = builder.data["hands"]
    base = builder.rows(hand["closed"], "v")
    feed = builder.rows(hand["feed"], "v")
    faces = builder.rows(hand["closed"], "i", "3i")
    for side, sign in (("L", -1), ("R", 1)):
        mesh = next(m for m in doc["meshes"] if m["name"] == "Shaft"+side)
        idx = mesh["extras"]["targetNames"].index("Feed")
        expected = Counter()
        actual = Counter()
        for a, b, c in faces:
            order = (a, c, b) if sign == 1 else (a, b, c)
            expected[tuple((point(base[i], sign), point(feed[i], sign)) for i in order)] += 1
        for prim in mesh["primitives"]:
            p = array(prim["attributes"]["POSITION"], "3f")
            delta = array(prim["targets"][idx]["POSITION"], "3f")
            for tri in array(prim["indices"], "3H"):
                actual[tuple((point(p[i]), point(tuple(a+b for a, b in zip(p[i], delta[i])))) for i in tri)] += 1
        if actual != expected:
            raise ValueError(f"{side} changed grip or feed triangles")
    print(f"{2*len(faces)} fitted grip triangles checked at both slide endpoints")


def verify_actions(packet, doc, data, blob):
    from expand import bake, prior_profile
    extra, payload = performance(packet)
    if extra["cut"] != len(blob):
        raise ValueError("Wrong baseline for animation data")
    source = dict(data, performance=extra)
    full = blob+payload
    old, old_tail = performance(prior_profile(packet))
    # Pose and feedback channels common to the approved version must survive
    # untouched. Only the new contact takes and surface fits are additive.
    previous = blob+old_tail
    for name, take in old["takes"].items():
        for key in ("frames", "keys", "lens", "vest", "capsule"):
            if key not in take:
                continue
            start, size = take[key]
            offset, length = extra["takes"][name][key]
            if previous[start:start+size] != full[offset:offset+length]:
                raise ValueError(f"Changed reference performance {name} {key}")
    del old_tail, previous
    if bake(source, full, packet) != packet:
        raise ValueError("Cannot reproduce animation or skin")
    clips = {a["name"] for a in doc["animations"]}
    if len(clips) != len(doc["animations"]) or not clips.issuperset(extra["takes"]):
        raise ValueError("Lost or duplicate actions")
    required = {"FP_Ready", "FP_Punch", "FP_Shove", "FP_Hatchet", "FP_Torch", "FP_Scoop", "FP_Pour",
                "CrouchWalk", "Sprint", "Stairs", "Jump", "Ladder", "Swim", "StudioGaze", "StudioWalk"}
    if not clips.issuperset(required) or len(doc["cameras"]) != 1 or len(extra["props"]) != 16:
        raise ValueError("Incomplete performance")
    if len(clips) != 133 or sum(name.startswith("FP_") for name in clips) != 61:
        raise ValueError("Unexpected action inventory")
    builder = Survivor(data, blob)
    verify_contacts(packet, doc, builder)
    verify_visible(packet, doc, builder)
    nodes = {n["name"]: n for n in doc["nodes"]}
    for side in "LR":
        for form in ("Open", "Shaft"):
            name = form+side
            if nodes[name]["mesh"] != nodes["Fit"+name]["mesh"]:
                raise ValueError("Unshared contact geometry "+name)
        hand = doc["meshes"][nodes["SkinHand"+side]["mesh"]]
        if hand["extras"]["targetNames"] != builder.labels+["Fitted"]:
            raise ValueError("Incomplete editable hand")
    for group in ("Hand", "Open", "Shaft"):
        pair = [next(m for m in doc["meshes"] if m["name"]==group+side) for side in "LR"]
        left, right = [m["primitives"][0] for m in pair]
        if left["material"] != right["material"] or left["attributes"]["TEXCOORD_0"] != right["attributes"]["TEXCOORD_0"]:
            raise ValueError("Mismatched hand charts "+group)
        pbr = doc["materials"][left["material"]]["pbrMetallicRoughness"]
        if not {"baseColorTexture", "metallicRoughnessTexture"} <= pbr.keys():
            raise ValueError("Missing palm or nail finish "+group)
    for mesh in doc["meshes"]:
        for p in mesh["primitives"]:
            attrs = p["attributes"]
            count = doc["accessors"][attrs["POSITION"]]["count"]
            if len(p.get("targets", [])) != len(mesh.get("weights", [])):
                raise ValueError("Incomplete morph bank "+mesh["name"])
            for part in [attrs, *p.get("targets", [])]:
                if any(doc["accessors"][a]["count"] != count for a in part.values()):
                    raise ValueError("Unmatched chart seam "+mesh["name"])
    for item in ("Supply214", "Supply216"):
        mesh = doc["meshes"][nodes["View"+item]["mesh"]]
        if not any("baseColorTexture" in doc["materials"][p["material"]]["pbrMetallicRoughness"]
                   for p in mesh["primitives"]):
            raise ValueError("Missing cover palette "+item)
    for stance in ("Low", "Stand"):
        if set(extra["stances"][stance]) != {"BootL", "BootR", "Pelvis"}:
            raise ValueError("Incomplete legs "+stance)
    for name, take in extra["takes"].items():
        if "frames" not in take:
            continue
        offset, size = take["frames"]
        frames = list(struct.iter_unpack("<89f", full[offset:offset+size]))
        if take["joints"][1] != len(frames)*136:
            raise ValueError("Missing fitted joint inputs "+name)
        if name.startswith("FP_") and take["prop"] in ("Pickaxe", "Axe", "Shovel"):
            if take["vest"][1] != len(frames)*48 or "ViewVest" not in nodes:
                raise ValueError("Missing vest "+name)
            if take["stance"] != ("Low" if "Low" in name else "Stand") or take["lens"][1] != len(frames)*48:
                raise ValueError("Missing stance "+name)
        if len(frames) < 2 or not all(math.isfinite(v) for f in frames for v in f):
            raise ValueError("Invalid arm sample "+name)
        if name != "FP_Ready" and all(f[24:72] == frames[0][24:72] for f in frames):
            raise ValueError("Frozen wrists "+name)
        if take["prop"] and not any(f[88] for f in frames):
            raise ValueError("Missing prop "+name)
        for part, (_, width) in take.get("children", {}).items():
            if width != len(frames)*52 or part not in extra["details"]:
                raise ValueError("Missing attachment "+part)
    for action in ("PickWide", "PickDiagonal", "AxeChop", "ShovelDig", "ShovelThrust"):
        for prefix, stance in (("", ""), ("FP_", ""), ("", "Low"), ("FP_", "Low")):
            key = prefix+action+stance
            hit, miss = [extra["takes"][k] for k in (key, key+"Miss")]
            def poses(take):
                start, size = take["frames"]
                return [frame[24:72] for frame in struct.iter_unpack("<89f", full[start:start+size])]
            a, b = poses(hit), poses(miss)
            contact = hit["contact"]
            if a[:contact] != b[:contact] or a[contact:] == b[contact:]:
                raise ValueError("Unexpected follow-through "+key)
            variants = ["Stone" if action=="ShovelThrust" else "Flesh"]
            if action.startswith(("Axe", "Shovel")):
                variants.append("Soil" if action=="ShovelThrust" else "Stone")
            for suffix in variants:
                alternate = poses(extra["takes"][key+suffix])
                # The yard body shaft shares one resisted pick stop. Only
                # the optical pick response separates stone and flesh.
                shared = not prefix and action.startswith("Pick") and suffix=="Flesh"
                if alternate[:contact] != a[:contact] or (alternate[contact:] == a[contact:]) != shared:
                    raise ValueError("Unexpected material response "+key+suffix)
    for clip in doc["animations"]:
        seen = set()
        for channel in clip["channels"]:
            key = tuple(channel["target"][k] for k in ("node", "path"))
            if key in seen:
                raise ValueError("Repeated channel "+clip["name"])
            seen.add(key)
            sampler = clip["samplers"][channel["sampler"]]
            n, m = (doc["accessors"][sampler[k]]["count"] for k in ("input", "output"))
            if key[1] == "weights":
                n *= len(doc["meshes"][doc["nodes"][key[0]]["mesh"]]["weights"])
            if n != m:
                raise ValueError("Truncated animation "+clip["name"])
    print(f'{len(extra["takes"])} takes, {len(extra["props"])} items, previous GLB and construction recoverable')


def verify(packet):
    validate(packet)
    data, blob = fitted(packet)
    doc, _ = document(packet)
    if len(doc["skins"]) != 1 or len(doc["skins"][0]["joints"]) != 57:
        raise ValueError("Expected one 57-joint skin")
    if any("uri" in entry for key in ("images", "buffers") for entry in doc[key]):
        raise ValueError("External dependencies")
    expanded = "performanceZlib" in doc["extras"]["terraForest"]
    if len(doc["scenes"]) != 1 or len(doc["scenes"][0]["nodes"]) != (15 if expanded else 13):
        raise ValueError("Expected only the fitted survivor and its root joint")
    builder = Survivor(data, blob)
    if expanded:
        verify_actions(packet, doc, data, blob)
    elif builder.build() != packet:
        raise ValueError("Saved source and displayed skin have diverged")
    # 05B replaces 225 free index vertices with a denser set of rings. A shared split must not tear at any animated weight.
    hand = data["hands"]
    start = hand["original"]-225
    split = start+17+33*(len(hand["profile"])-1)+1
    copies = hand["nail"]+[v-225 if v >= hand["original"]-241 else v for v in hand["thumb"]]
    for name, pose in [("rest", hand["base"]), *hand["poses"].items()]:
        p = builder.rows(pose, "v")
        if len(p) != split+len(copies) or any(p[split+j] != p[v] for j, v in enumerate(copies)):
            raise ValueError("Broken UV seam in "+name)
    for name in ("closed", "feed"):
        p = builder.rows(hand[name], "v")
        if any(p[hand["original"]+j] != p[v] for j, v in enumerate(hand["thumb"])):
            raise ValueError("Broken grip split in "+name)
    for name in ("PickWide", "PickDiagonal", "AxeChop", "ShovelDig", "ShovelThrust"):
        standing, low = (builder.rows(data["tools"][key], "body", "86f") for key in (name, name+"Low"))
        if standing[0][10]-low[0][10] < .15:
            raise ValueError("Check crouch height "+name)
    print(f'{len(builder.labels)} pose targets per hand plus the fitted switch, {len(data["tools"])} tool actions, '
          f'{len(doc["animations"])} clips, {len(packet)} bytes, SHA256 {sha256(packet).hexdigest()}')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--publish", nargs=2, metavar=("CURRENT_SHA256", "REVIEWED_SHA256"),
                        help="atomically replace the source after validating both digests")
    args = parser.parse_args()
    if not args.publish:
        verify(SOURCE.read_bytes())
        return
    expected, reviewed = args.publish
    if PART.is_symlink() or SOURCE.is_symlink():
        raise ValueError("Refusing to replace a symlink")
    candidate = PART.read_bytes()
    if sha256(candidate).hexdigest() != reviewed:
        raise ValueError("Wrong candidate")
    verify(candidate)
    old = SOURCE.read_bytes()
    if sha256(old).hexdigest() != expected or construction(old) != construction(candidate):
        raise ValueError("The construction source or previous checkpoint changed")
    if authored_hands(*fitted(candidate)) != authored_hands(*fitted(old)):
        raise ValueError("Use the hand review and retained swap for a change to the fitted source")
    if sha256(PART.read_bytes()).hexdigest() != reviewed:
        raise ValueError("Stage changed")
    PART.replace(SOURCE)


if __name__ == "__main__":
    main()
