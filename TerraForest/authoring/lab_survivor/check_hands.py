# SPDX-License-Identifier: 0BSD
"""Check the lab survivor's encoded open hands before publication."""
import hashlib
import json
import math
from pathlib import Path
import struct

# The yard's HandRest and IndexFit address these sections directly.
PALM = 921
DIGIT = 241
NAMES = ("index", "middle", "ring", "little", "thumb")


def construction(data):
    """The procedural baker addresses the untouched, wrist-local construction mesh."""
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])
    info = doc.get("extras", {}).get("terraForest")
    if info is None:
        return data
    view = doc["bufferViews"][info["construction"]]
    start = 28 + size + view["byteOffset"]
    source = data[start:start + view["byteLength"]]
    if hashlib.sha256(source).hexdigest() != info["constructionSHA256"]:
        raise ValueError("Corrupt survivor construction data")
    return source


def read_hands(data):
    data = construction(data)
    size = struct.unpack_from("<I", data, 12)[0]
    doc = json.loads(data[20:20 + size])

    def unpack(index, layout, fmt):
        attr = doc["accessors"][index]
        view = doc["bufferViews"][attr["bufferView"]]
        start = 28 + size + view["byteOffset"]
        if (attr["componentType"], attr["type"], attr["count"]) != layout or (
            attr.get("byteOffset", 0) or view.get("byteStride") or view.get("buffer", 0)
        ):
            raise ValueError(f"Unexpected survivor accessor {index}")
        if view["byteLength"] != layout[2] * (2 if fmt == "<3H" else struct.calcsize(fmt)):
            raise ValueError(f"Unexpected buffer length for {index}")
        return list(struct.iter_unpack(fmt, data[start:start + view["byteLength"]]))

    hands = []
    for side in ("HandL", "HandR"):
        mesh, = [m for m in doc["meshes"] if m["name"] == side]
        surface, = mesh["primitives"]
        attrs = surface["attributes"]
        vertices = PALM + 5 * DIGIT
        hand = {key: unpack(attrs[key], (5126, f"VEC{width}", vertices), f"<{width}f")
                for key, width in (("POSITION", 3), ("NORMAL", 3), ("TEXCOORD_0", 2), ("COLOR_0", 4))}
        hand["faces"] = unpack(surface["indices"], (5123, "SCALAR", 6 * (vertices - 2)), "<3H")
        hands.append(hand)
    return hands


def profile(points):
    for digit in range(5):
        start = PALM + digit * DIGIT
        centres = []
        for k in range(15):
            i = start + 16 * k
            centres.append(tuple(sum(axis) / 16 for axis in zip(*points[i:i + 16])))
        centres.append(points[start + DIGIT - 1])
        length = sum(map(math.dist, centres, centres[1:]))
        # Narrowest opposite chord perpendicular to the local finger axis.
        axis = [a - b for a, b in zip(centres[12], centres[10])]
        axis = [v / math.hypot(*axis) for v in axis]
        pad = points[start + 176:start + 192]
        widths = []
        for a, b in zip(pad, pad[8:]):
            chord = [x - y for x, y in zip(a, b)]
            along = sum(x * y for x, y in zip(chord, axis))
            widths.append(math.dist(chord, [along * v for v in axis]))
        yield length * 1000, min(widths) * 1000


# Source-specific reference in mm, not population anatomy or posed joint limits.
REFERENCE = ((76.86, 15.30), (80.64, 15.59), (74.96, 14.57), (61.19, 12.43), (61.97, 19.50))


def validate(data):
    left, right = read_hands(data)
    for key in ("POSITION", "NORMAL", "TEXCOORD_0", "COLOR_0", "faces"):
        for i, (actual, expected) in enumerate(zip(left[key], right[key])):
            if key in ("POSITION", "NORMAL"):
                expected = (-expected[0], *expected[1:])
            elif key == "faces":
                expected = expected[::-1]
            if actual != expected or not all(map(math.isfinite, actual)):
                raise ValueError(f"HandL/HandR {key} mismatch at {i}")
    for side, hand in zip(("HandL", "HandR"), (left, right)):
        for name, pair, target in zip(NAMES, profile(hand["POSITION"]), REFERENCE):
            if any(abs(a - b) > 0.30 for a, b in zip(pair, target)):
                raise ValueError(f"{side} {name} length/pad mm {pair}, expected {target} ±0.30")


if __name__ == "__main__":
    validate(Path(__file__).with_name("survivor.glb").read_bytes())
    print("HandL/HandR mirror, winding, normals, atlas, weights and ten digit profiles passed")
