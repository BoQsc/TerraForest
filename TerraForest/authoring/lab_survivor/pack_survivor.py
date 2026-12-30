# SPDX-License-Identifier: 0BSD
"""Encode the isolated lab's fitted meshes as a self-contained glTF 2.0 scene.

No filesystem output. The protected Godot caller owns validation and staging.
All authored geometry, grip data and animation are TerraForest CC0-1.0.
"""
import json
import math
import struct
import sys
import traceback
import zlib
from hashlib import sha256
from pathlib import Path

from check_hands import construction, validate

SOURCE = Path(__file__).with_name("survivor.glb")
WIDTH = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}


def document(data):
    size, = struct.unpack_from("<I", data, 12)
    return json.loads(data[20:20+size]), 28+size


def fitted(packet):
    doc, start = document(packet)
    info = doc["extras"]["terraForest"]
    view = doc["bufferViews"][info["fittedZlib"]]
    at = start+view["byteOffset"]
    stream = zlib.decompressobj()
    raw = stream.decompress(packet[at:at+view["byteLength"]], 32*1024**2)
    if not stream.eof or sha256(raw).hexdigest() != info["fittedSHA256"]:
        raise ValueError("Invalid fitted packet")
    size, = struct.unpack_from("<I", raw)
    return json.loads(raw[4:4+size]), raw[4+size:]


def xyz(a, b, scale=1):
    return tuple(x+scale*y for x, y in zip(a, b, strict=True))


def unit(v):
    size = math.hypot(*v)
    if size < 1e-8:
        return (0., 1., 0.)
    return tuple(c/size for c in v)


def padded(data, pad=b"\x00"):
    return data+pad*(-len(data) % 4)


def hand_map(hand):
    """Map the 05B split index to the original 16-sided grip and bone rings.

    Old and new thumb and nail UV islands must follow their source vertices,
    even between the two extremes of the sliding grip.
    """
    palm = hand["original"] - 5*241
    end = palm+241
    rows = [[(i, 1.)] for i in [*range(palm+16), *range(end, hand["original"])]]
    sections = hand["sections"]
    for k, t in enumerate(hand["profile"]):
        high = next(i for i, s in enumerate(sections) if s >= t)
        low = max(0, high-1)
        u = (t-sections[low])/(sections[high]-sections[low]) if high else 0
        for j in range(0, 33, 1 if k else 2):
            ring = []
            for index, factor in [(low, 1-u), (high, u)]:
                if not factor:
                    continue
                for dj in range(1+j % 2):
                    vertex = palm+index*16+(6+j//2+dj) % 16
                    ring.append((min(vertex, end-1), factor/(1+j % 2)))
            rows.append(ring)
    rows.append([(end-1, 1.)])
    rows.extend(rows[i] for i in hand["nail"])
    rows.extend([(i, 1.)] for i in hand["thumb"])
    return rows


def remap(values, row):
    if len(row) == 1:
        return values[row[0][0]]
    return tuple(sum(values[i][k]*w for i, w in row) for k in range(3))


def weights(bones, amounts, row):
    result = {}
    for vertex, factor in row:
        for i, w in zip(bones[vertex], amounts[vertex], strict=True):
            if w > 0:
                result[i] = result.get(i, 0.)+w*factor
    total = sum(result.values())
    if not (0 < len(result) <= 4 and abs(total-1) < .0002):
        raise ValueError(f"Bad skin coefficients {row} {result}")
    pad = (0,)*(4-len(result))
    return tuple(result)+pad, tuple(x/total for x in result.values())+pad


class Survivor:
    def __init__(self, data, blob):
        self.data = data
        self.blob = blob
        source = construction(SOURCE.read_bytes())
        validate(source)
        base, offset = document(source)
        self.binary = bytearray()
        self.doc = {k: base[k] for k in ["materials", "textures", "images", "asset"]}
        if "samplers" in base:
            self.doc["samplers"] = base["samplers"]
        self.doc["asset"]["generator"] = "TerraForest Survivor / Humanoid57 / 05B"
        self.doc.update(scene=0, scenes=[dict(name="Survivor", nodes=[0])], meshes=[], nodes=[],
                        animations=[], accessors=[], bufferViews=[])
        self.material = {m["name"]: [p["material"] for p in m["primitives"]] for m in base["meshes"]}
        # Keep the original .glb byte-for-byte, sharing its PNG data with
        # the visible asset. Legacy meshes never become scene nodes.
        archive = self.view(source)
        for image in self.doc["images"]:
            if "uri" in image:
                name = image.pop("uri")
                if name not in ("detail.png", "face.png"):
                    raise ValueError(name)
                image["bufferView"] = self.view(SOURCE.with_name(name).read_bytes())
            else:
                view = base["bufferViews"][image["bufferView"]].copy()
                view["byteOffset"] += offset
                image["bufferView"] = self.add("bufferViews", view)
        # Exact pre-conversion buffers retain original signed shader coordinates,
        # fitted shaft topology, pressure masks, contact poses and wrist space.
        raw = json.dumps(data, sort_keys=True, separators=(",", ":")).encode()
        raw = struct.pack("<I", len(raw))+raw+blob
        self.doc["extras"] = {"terraForest": dict(
            version=1, profile="TerraForest.Humanoid57.v1", construction=archive,
            constructionSHA256=sha256(source).hexdigest(),
            fittedZlib=self.view(zlib.compress(raw, 6)), fittedSHA256=sha256(raw).hexdigest(),
            inventory=data["hands"]["inventory"], tools={name: {k: spec[k] for k in ("contact", "fps", "item")}
                                                          for name, spec in data["tools"].items()})}
        self.hand_nodes = []
        self.labels = ["PowerGrip", "Feed", *sorted(data["hands"]["poses"])]
        self.origins = []

    def add(self, table, entry):
        entries = self.doc[table]
        entries.append(entry)
        return len(entries)-1

    def read(self, ref):
        offset, size = ref
        if not 0 <= offset < offset+size <= len(self.blob):
            raise ValueError(f"Invalid source range {ref}")
        return self.blob[offset:offset+size]

    def rows(self, block, key, fmt="3f"):
        return list(struct.iter_unpack("<"+fmt, self.read(block[key])))

    def view(self, data, target=None):
        view = dict(buffer=0, byteLength=len(data), byteOffset=len(self.binary))
        if target:
            view["target"] = target
        self.binary.extend(padded(data))
        return self.add("bufferViews", view)

    def attr(self, rows, kind="VEC3", code=5126, target=34962, bounds=False):
        fmt = struct.Struct("<"+str(WIDTH[kind])+{5126: "f", 5123: "H"}[code])
        values = b"".join(fmt.pack(*v) for v in rows)
        desc = dict(bufferView=self.view(values, target), count=len(rows), componentType=code, type=kind)
        if bounds:
            columns = list(zip(*struct.iter_unpack(fmt.format, values)))
            desc.update(min=list(map(min, columns)), max=list(map(max, columns)))
        return self.add("accessors", desc)

    def skin(self):
        inverse = []
        nodes = self.doc["nodes"]
        for i, (name, parent, *local) in enumerate(self.data["bones"]):
            if parent >= 0:
                nodes[parent].setdefault("children", []).append(i)
            nodes.append(dict(name=name, translation=local))
            pos = xyz(local, self.origins[parent]) if parent >= 0 else local
            self.origins.append(pos)
            inverse.append((1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1, 0, *(-v for v in pos), 1))
        if len(inverse) != 57:
            raise ValueError("Humanoid profile changed")
        self.ids = {node["name"]: i for i, node in enumerate(nodes)}
        self.doc["skins"] = [dict(name="TerraForest.Humanoid57.v1", skeleton=0,
                                  joints=list(range(57)), inverseBindMatrices=self.attr(inverse, "MAT4", target=None))]

    def primitive(self, label, slot, surface):
        fitted = label in ("HandL", "HandR")
        hand = self.data["hands"]
        src = hand["base"] if fitted else surface
        points = self.rows(src, "v")
        normals = list(map(unit, self.rows(src, "n")))
        colors = self.rows(src, "c", "4f") if "c" in src else None
        faces = self.rows(src, "i", "3i")
        if "b" in surface:
            bones, amounts = self.rows(surface, "b", "4i"), self.rows(surface, "w", "4f")
        else:
            bones = [(self.ids["Head"], 0, 0, 0)]*len(points)
            amounts = [(1., 0., 0., 0.)]*len(points)
        prim = dict(material=self.material[label][slot])
        if fitted:
            mapping = hand_map(hand)
            if len(mapping) != len(points) or len(bones) != hand["original"]:
                raise ValueError((label, len(mapping), len(points), len(bones)))
            side = 1 if label == "HandR" else -1
            rest = self.origins[self.ids["Hand_"+label[-1]]]

            def wrist(v):
                return side*v[1], v[2], v[0]

            prim["targets"] = []
            for key in self.labels:
                grip = key in ("PowerGrip", "Feed")
                pose = hand["closed" if key == "PowerGrip" else "feed"] if grip else hand["poses"][key]
                v, n = self.rows(pose, "v"), self.rows(pose, "n")
                if pose.get("left"):
                    v = [(-x, y, z) for x, y, z in v]
                    n = [(-x, y, z) for x, y, z in n]
                if grip:
                    v = [remap(v, row) for row in mapping]
                    n = [remap(n, row) for row in mapping]
                delta = [wrist(xyz(a, b, -1)) for a, b in zip(v, points, strict=True)]
                normal = [wrist(xyz(unit(a), b, -1)) for a, b in zip(n, normals, strict=True)]
                prim["targets"].append(dict(POSITION=self.attr(delta, bounds=True), NORMAL=self.attr(normal)))
            points = [xyz(rest, wrist(p)) for p in points]
            normals = list(map(wrist, normals))
            if side < 0:
                faces = [(a, c, b) for a, b, c in faces]
        else:
            mapping = [[(i, 1.)] for i in range(len(points))]
        js, ws = zip(*(weights(bones, amounts, row) for row in mapping))
        prim["attributes"] = attrs = dict(POSITION=self.attr(points, bounds=True), NORMAL=self.attr(normals),
                                          JOINTS_0=self.attr(js, "VEC4", 5123), WEIGHTS_0=self.attr(ws, "VEC4"))
        if "uv" in src:
            attrs["TEXCOORD_0"] = self.attr(self.rows(src, "uv", "2f"), "VEC2")
        if colors:
            attrs["COLOR_0"] = self.attr([tuple(min(1., max(0., v)) for v in c[:3]) for c in colors])
        indices = [(v,) for a, b, c in faces for v in (a, c, b)]
        prim["indices"] = self.attr(indices, "SCALAR", 5123, 34963)
        return prim

    def animate(self, name, times, tracks):
        animation = dict(name=name, channels=[], samplers=[])
        clock = self.attr([(t,) for t in times], "SCALAR", target=None, bounds=True)
        for node, key, kind, values in tracks:
            output = self.attr(values, kind, target=None)
            animation["channels"].append(dict(sampler=len(animation["samplers"]), target=dict(node=node, path=key)))
            animation["samplers"].append(dict(input=clock, output=output))
        self.add("animations", animation)

    def tool_tracks(self, name):
        action = self.data["tools"][name]
        body = self.rows(action, "body", "86f")
        view = self.rows(action, "view", "86f")
        for frames in (body, view):
            if len(frames) != len(body) or not 1 < action["contact"] < len(frames):
                raise ValueError(f"{name} incomplete grip")
            for wrist in (33, 69):
                travel = max(math.dist(frame[wrist:wrist+3], frames[0][wrist:wrist+3]) for frame in frames)
                if travel < .05 or not all(math.isfinite(x) for frame in frames for x in frame):
                    raise ValueError(f"{name} frozen or non-finite wrist {wrist}: {travel}")
        tracks = []
        for hand, channel in zip(self.hand_nodes, (-2, -1), strict=True):
            rows = []
            for frame in body:
                feed = frame[channel]
                rows.extend([(1-feed,), (feed,)]+[(0.,)]*(len(self.labels)-2))
            tracks.append((hand, "weights", "SCALAR", rows))
        # The prop stays a separate inventory asset. Convert its attachment
        # from the right wrist's local +Y finger axis to the rig's +X.
        offsets, scales, rotations = [], [], []
        for frame in body:
            x, y, z = frame[81:84]
            offsets.append((y, z, x))
            basis = [frame[j:j+3] for j in (72, 75, 78)]
            scales.append(tuple(map(lambda axis: math.hypot(*axis), basis)))
            cols = [(y, z, x) for x, y, z in map(unit, basis)]
            # Convert the orthonormal columns using the largest quaternion component.
            (a, d, g), (b, e, h), (c, f, i) = cols
            choices = [(1+a-e-i, b+d, c+g, h-f), (b+d, 1-a+e-i, f+h, c-g),
                       (c+g, f+h, 1-a-e+i, d-b), (h-f, c-g, d-b, 1+a+e+i)]
            q = unit(max(choices, key=lambda row: math.hypot(*row)))
            if rotations and sum(a*b for a, b in zip(q, rotations[-1])) < 0:
                q = tuple(-n for n in q)
            rotations.append(q)
        tracks.extend((self.socket, key, kind, values) for key, kind, values in [
            ("translation", "VEC3", offsets), ("scale", "VEC3", scales), ("rotation", "VEC4", rotations)])
        return tracks

    def actions(self):
        for name, ref in self.data["clips"].items():
            values = list(struct.iter_unpack("<7f", self.read(ref)))
            tracks = []
            for bone, (joint, parent, *local) in enumerate(self.data["bones"]):
                if joint.startswith(("Thumb", "Index", "Middle", "Ring", "Little")):
                    continue
                frames = values[bone::57]
                positions = [f[:3] for f in frames]
                rotations = []
                for f in frames:
                    q = unit(f[3:])
                    if rotations and sum(a*b for a, b in zip(q, rotations[-1])) < 0:
                        q = tuple(-n for n in q)
                    rotations.append(q)
                tracks.extend([(bone, "translation", "VEC3", positions), (bone, "rotation", "VEC4", rotations)])
            fps = 30
            if name in self.data["tools"]:
                tracks.extend(self.tool_tracks(name))
                fps = self.data["tools"][name]["fps"]
            self.animate(name, [i/fps for i in range(len(values)//57)], tracks)
        for name in ("Fist", "Point", "Support", "Pinch", "Cradle", "PowerGrip", "Slide"):
            a, b = ("PowerGrip", "Feed") if name == "Slide" else ("", name)
            rows = [(int(label == step),) for step in (a, a, b, b, a) for label in self.labels]
            left = rows
            if name == "Point":
                left = [(int(label == step),) for step in ("", "", "LeftPoint", "LeftPoint", "") for label in self.labels]
            self.animate(name, [0., .1, .41, .66, 1.], [(self.hand_nodes[0], "weights", "SCALAR", left),
                                                         (self.hand_nodes[1], "weights", "SCALAR", rows)])

    def build(self):
        self.skin()
        meshes = {}
        for name, surface in sorted(self.data["surfaces"].items()):
            label, slot = name.split("_")
            mesh = meshes.setdefault(label, dict(name=label, primitives=[]))
            mesh["primitives"].append(self.primitive(label, int(slot), surface))
        for label, mesh in meshes.items():
            idx = self.add("nodes", dict(name="Skin"+label, mesh=self.add("meshes", mesh), skin=0))
            if label in ("HandL", "HandR"):
                mesh.update(weights=[0.]*len(self.labels), extras={"targetNames": self.labels})
                self.hand_nodes.append(idx)
            self.doc["scenes"][0]["nodes"].append(idx)
        self.socket = self.add("nodes", dict(name="ToolSocket"))
        self.doc["nodes"][self.ids["Hand_R"]]["children"].append(self.socket)
        self.actions()
        self.doc["buffers"] = [dict(byteLength=len(self.binary))]
        header = padded(json.dumps(self.doc, separators=(",", ":"), allow_nan=False).encode(), b" ")
        packet = (struct.pack("<4sIII4s", b"glTF", 2, 28+len(header)+len(self.binary), len(header), b"JSON")
                  +header+struct.pack("<I4s", len(self.binary), b"BIN\0")+self.binary)
        if construction(packet) != construction(SOURCE.read_bytes()):
            raise ValueError("Source recovery failed")
        return packet


def block():
    size, = struct.unpack("<I", sys.stdin.buffer.read(4))
    if size > 96*1024**2:
        raise ValueError("Unexpected capture size")
    return sys.stdin.buffer.read(size)


if __name__ == "__main__":
    try:
        data, blob = json.loads(block()), block()
        if "performance" in data:
            from expand import bake
            packet = bake(data, blob)
        else:
            packet = Survivor(data, blob).build()
    except Exception:
        packet = traceback.format_exc().encode()
    sys.stdout.buffer.write(struct.pack("<I", len(packet))+packet)
