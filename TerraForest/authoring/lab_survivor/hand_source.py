# SPDX-License-Identifier: 0BSD
"""Keep the fitted hand packet, editable hands and action surfaces in agreement."""
import math
import struct
from hashlib import sha256

from pack_survivor import document, unit, xyz

# The external surfaces have different index layouts. Author one canonical
# right-hand strip and transfer only identical points in the open chart.
ROWS = (538, 578, 618, 658, 695, 732, 769, 809, 849, 889)
PALM = {i+j for i in ROWS for j in range(-5, 6)}
OUTER = {i+j for i in ROWS for j in range(-2, 6)}
INSIDE = {i+j for i in ROWS for j in range(-8, 2)} | set(range(1419, 1427))
# One release fingerprint for the complete editable packet, including the
# arm, both layouts, every native shape, the palm texture and signed charts.
# The sculpting tool and temporary review input are never needed by a reader.
REVIEWED_HANDS = "4f8097f294c990475b85b631f982bebd2a44920e5f703c5faeefd75df67f0c09"
FIELDS = (("v", 3), ("n", 3), ("uv", 2), ("uv2", 2))


def block(data, ref):
    start, size = ref
    if start < 0 or start+size > len(data):
        raise ValueError("Invalid hand range")
    return data[start:start+size]


def authored_hands(data, blob):
    """Match the exact block carried by snapshot.gd when capturing new motion."""
    end = sum(data["palm"])
    if end!=min(s["v"][0] for s in data["surfaces"].values()) or not 0<end<=len(blob):
        raise ValueError("Invalid hand payload boundary")
    return data["hands"], data["palm"], blob[:end]


def contour(data, blob):
    return b"".join(block(blob, data["hands"]["base"][key]) for key, _ in FIELDS)


def fit(data, blob, source):
    """Apply the sculpt once to the archived input. Reject drift outside its footprint."""
    hands = data["hands"]
    base, chart = hands["base"], hands["chart"]
    if block(blob, base["uv2"]) != block(blob, chart) or len(source) != 3087*40:
        raise ValueError("Changed source chart")
    updated = bytearray(blob)
    cursor = 0
    for key, dim in FIELDS:
        item = struct.Struct("<%df"%dim)
        pos, size = base[key]
        if size != item.size*3087:
            raise ValueError("Changed open topology")
        for i in range(3087):
            a = item.unpack_from(blob, pos+i*item.size)
            b = item.unpack_from(source, cursor)
            cursor += item.size
            if a == b:
                continue
            if not all(math.isfinite(x) for x in b):
                raise ValueError("Nonfinite hand fit")
            if key in ("uv", "uv2"):
                if key == "uv":
                    if i not in OUTER or not all(0 <= x <= 1 for x in b):
                        raise ValueError("Unexpected skin chart change")
                elif (i not in INSIDE or any(math.floor(x)!=math.floor(y) for x,y in zip(a,b))
                      or (i<921 and a[1]!=b[1])):
                    raise ValueError("Palm blend, pigment or signed seam changed")
                else:
                    item.pack_into(updated, chart[0]+i*item.size, *b)
                item.pack_into(updated, pos+i*item.size, *b)
                continue
            if i not in PALM:
                raise ValueError("Moved a digit, seam or inner palm")
            if key == "v" and (i in ROWS or math.dist(a,b)>.004):
                raise ValueError("Moved hand landmark or exceeded contour envelope")
            if key == "n" and (abs(math.hypot(*b)-1.)>.00002 or math.dist(a,b)>.7):
                raise ValueError("Invalid hand normal")
            for shape in [base, *hands["poses"].values()]:
                dest = shape[key][0]+i*item.size
                sign = -1 if shape.get("left") else 1
                expected = (sign*a[0], a[1], a[2])
                if math.dist(item.unpack_from(blob, dest), expected) > (.001 if key=="n" else 0):
                    raise ValueError("Pose no longer has the common palm")
                item.pack_into(updated, dest, sign*b[0], b[1], b[2])
    if contour(data, updated) != source:
        raise ValueError("Unapplied hand samples")
    return bytes(updated)


def validate_change(data, original, latest):
    """Validate from the archived source without using an external correction file."""
    if original == latest:
        return
    _, _, prefix = authored_hands(data, latest)
    if sha256(prefix).hexdigest() != REVIEWED_HANDS:
        raise ValueError("The complete hand source is not the reviewed sculpt")
    if len(original) != len(latest) or original[len(prefix):] != latest[len(prefix):]:
        raise ValueError("Changes outside the hand packet")
    if block(latest, data["hands"]["base"]["uv2"]) != block(latest, data["hands"]["chart"]):
        raise ValueError("The linked hand charts disagree")
    hand = data["hands"]
    base = hand["base"]
    def points(buf, ref):
        return list(struct.iter_unpack("<3f", block(buf, ref)))
    def face(p, a, b, c):
        x,y,z = xyz(p[b],p[a],-1)
        u,v,w = xyz(p[c],p[a],-1)
        return y*w-z*v, z*u-x*w, x*v-y*u
    index = [t for t in struct.iter_unpack("<3i", block(original, base["i"])) if PALM.intersection(t)]
    smallest, largest = 1., 0.
    for pose in [base, *hand["poses"].values()]:
        p, q = (points(buf, pose["v"]) for buf in (original,latest))
        for tri in index:
            a, b = face(p, *tri), face(q, *tri)
            if sum(u*v for u,v in zip(a,b)) <= 0:
                raise ValueError("Flipped hand triangle at "+str(tri))
            smallest = min(smallest, math.hypot(*b)/math.hypot(*a))
        for row in (658,695,732,769,809,849,889):
            i = row-2
            # The next row has fewer samples near the thumb. Inspect
            # actual adjacent triangles instead of inferring their stride.
            link = ROWS[ROWS.index(row)+1]-2 if row!=889 else 1423
            adjacent = [tri for tri in index if i in tri and link in tri]
            if len(adjacent)!=2:
                raise ValueError("Changed outer edge connectivity")
            x, y = (unit(face(q,*tri)) for tri in adjacent)
            largest = max(largest, math.degrees(math.acos(max(-1., min(1.,sum(u*v for u,v in zip(x,y)))))))
    if smallest < .5 or largest > 43.:
        raise ValueError(f"Outside contour limits {smallest=}, {largest=}")
    print(f"Shared palm: {len(index)} faces x {1+len(hand['poses'])} shapes, "
          f"minimum area ratio {smallest:.4f}, largest fold {largest:.3f} degrees")

def verify_visible(packet, doc, builder):
    """Check all four split display meshes against the saved wrist-local surfaces."""
    hand = builder.data["hands"]
    base = hand["base"]
    chart = block(builder.blob, base["uv2"])
    if block(builder.blob, hand["chart"]) != chart:
        raise ValueError("The item chart and empty chart differ")
    _, head = document(packet)
    mapping = [i[0] for i in struct.iter_unpack("<i", block(builder.blob, base["i"]))]
    # The split nail chart leaves ten original vertices unreferenced.
    # Require the original topology including every edited point.
    if len(mapping)!=17544 or len(set(mapping))!=3077 or (PALM | INSIDE | OUTER)-set(mapping):
        raise ValueError("Missing or changed open triangles")
    meshes = {m["name"]:m for m in doc["meshes"]}
    origins = {}
    local = []
    for name,parent,*v in builder.data["bones"]:
        origins[name] = xyz(local[parent],v) if parent >= 0 else v
        local.append(origins[name])

    def attribute(index):
        accessor = doc["accessors"][index]
        view = doc["bufferViews"][accessor["bufferView"]]
        start = head+view["byteOffset"]
        if accessor["count"] != len(mapping) or view["byteLength"] != len(mapping)*12:
            raise ValueError("Expanded chart has the wrong length")
        return list(struct.iter_unpack("<3f", memoryview(packet)[start:start+view["byteLength"]]))

    count = 0
    worst = 0.
    for side, sign in (("L",-1), ("R",1)):
        origin = origins["Hand_"+side]
        for group in ("Hand", "Open"):
            mesh = meshes[group+side]
            prim = mesh["primitives"][0]
            names = mesh["extras"]["targetNames"]
            for key, name in (("v","POSITION"),("n","NORMAL")):
                rest = attribute(prim["attributes"][name])
                for label in ["Relaxed", *[n for n in names if n in hand["poses"]]]:
                    shape = hand["poses"].get(label, base)
                    vals = builder.rows(shape, key)
                    if key=="n":
                        vals = list(map(unit, vals))
                    if shape.get("left"):
                        vals = [(-x,y,z) for x,y,z in vals]
                    if group=="Hand":
                        vals = [(sign*y,z,x) for x,y,z in vals]
                        if key=="v":
                            vals = [xyz(origin,x) for x in vals]
                    else:
                        vals = [(sign*x,y,z) for x,y,z in vals]
                    actual = rest
                    if label!="Relaxed":
                        target = attribute(prim["targets"][names.index(label)][name])
                        actual = [(x+u,y+v,z+w) for (x,y,z),(u,v,w) in zip(rest,target)]
                    error = max(math.dist(vals[j], a) for j,a in zip(mapping, actual, strict=True))
                    if error > .000001:
                        raise ValueError(f"{group}{side} {label} {key} error {error}")
                    worst = max(worst, error)
                    count += len(mapping)
    print(f"Editable and attached open hands: {count} split position/normal checks, max {worst:.9f}")

def replace_surfaces(builder, raw):
    """Refresh active views and editable primitives. Never write into a recovery view."""
    import zlib
    meta = builder.doc["extras"]["terraForest"]
    # Repoint the active record. The previous checkpoint is an immutable
    # subdocument with its own view table, used only for recovery.
    view = meta["fittedZlib"]
    payload = zlib.compress(raw, 6)
    builder.doc["bufferViews"][view] = dict(buffer=0, byteLength=len(payload),
                                             byteOffset=len(builder.binary))
    builder.binary.extend(payload)
    builder.binary.extend(bytes(-len(payload)%4))
    meta["fittedSHA256"] = sha256(raw).hexdigest()
    builder.ids = builder.index
    for _, parent, *local in builder.data["bones"]:
        builder.origins.append(xyz(local,builder.origins[parent]) if parent>=0 else local)
    for node in builder.hand_nodes:
        mesh = builder.doc["meshes"][builder.doc["nodes"][node]["mesh"]]
        label = mesh["name"]
        if label not in ("HandL", "HandR") or len(mesh["primitives"]) != 1:
            raise ValueError("Unexpected editable hand")
        mesh["primitives"][0] = builder.primitive(label, 0, builder.data["surfaces"][label+"_0"])
