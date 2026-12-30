# SPDX-License-Identifier: 0BSD
"""Author standard glTF actions from the isolated survivor performance."""
import json
import math
import struct
import zlib
from hashlib import sha256

from finishes import bake_finishes
from pack_survivor import SOURCE, Survivor, document, fitted, padded, unit, xyz
from hand_source import authored_hands, replace_surfaces, validate_change

CHECKPOINT = "d388041b7dc577c6f1374db6aa3e10e26cee3ad11239bbb1a4a865e349040af7"
# Give inactive keys a distinct value from the bind pose. Importers
# commonly strip tracks identical to rest, breaking sequential playback.
REST = (0.00008,)*3
OFF = (0.000001,)*3
ON = (1.,)*3
EYE = (0., 1.65, -1.8)


def previous(packet):
    doc, offset = document(packet)
    meta = doc["extras"]["terraForest"]
    if "previous" in meta:
        entry = doc["bufferViews"][meta["previous"]]
        start = offset+entry["byteOffset"]
        packet = packet[start:start+entry["byteLength"]]
    if sha256(packet).hexdigest() != CHECKPOINT:
        raise ValueError("Unexpected survivor checkpoint")
    return packet


PERFORMANCE = "16e795cfb51193131b6c1766c999bb310ce1de6f22592e076f445bb36a9d3bf0"


def prior_performance(packet):
    """The first performance contains the entire fitted GLB. Keep it only once."""
    doc, offset = document(packet)
    meta = doc["extras"]["terraForest"]
    if "performanceArchive" in meta:
        view = doc["bufferViews"][meta["performanceArchive"]]
        start = offset+view["byteOffset"]
        decoder = zlib.decompressobj()
        packed = decoder.decompress(packet[start:start+view["byteLength"]], 72*1024**2)
        if not decoder.eof or meta["performanceArchiveSHA256"] != PERFORMANCE:
            raise ValueError("Invalid performance archive")
        cut, = struct.unpack_from("<I", packed)
        packet = packed[4:4+cut]+previous(packet)+packed[4+cut:]
    if sha256(packet).hexdigest() != PERFORMANCE:
        raise ValueError("Unexpected performance checkpoint")
    return packet


PROFILE = "4c893a4d9ac30d324a0bb9c6754377c4bb470dc2f702104f6eb0db3d451ff190"


def prior_profile(packet):
    """Restore the optical checkpoint, sharing its exact fitted and performance prefixes."""
    doc, offset = document(packet)
    meta = doc["extras"]["terraForest"]
    if "profileArchive" in meta:
        view = doc["bufferViews"][meta["profileArchive"]]
        start = offset+view["byteOffset"]
        decoder = zlib.decompressobj()
        packed = decoder.decompress(packet[start:start+view["byteLength"]], 128*1024**2)
        if not decoder.eof or meta["profileArchiveSHA256"] != PROFILE:
            raise ValueError("Invalid optical archive")
        cut, prefix = struct.unpack_from("<II", packed)
        packet = packed[8:8+cut]+packet[offset:offset+prefix]+packed[8+cut:]
    if sha256(packet).hexdigest() != PROFILE:
        raise ValueError("Unexpected optical checkpoint")
    return packet


def continuous(quats):
    values = []
    for q in quats:
        q = unit(q)
        if values and sum(v*w for v, w in zip(q, values[-1])) < 0:
            q = tuple(-n for n in q)
        values.append(q)
    return values


def rotation(columns):
    (a, d, g), (b, e, h), (c, f, i) = map(unit, columns)
    choices = [(1+a-e-i, b+d, c+g, h-f), (b+d, 1-a+e-i, f+h, c-g),
               (c+g, f+h, 1-a-e+i, d-b), (h-f, c-g, d-b, 1+a+e+i)]
    return max(choices, key=lambda row: math.hypot(*row))


def transforms(node, frames, at, socket=False):
    pos, scales, rotations = [], [], []
    for f in frames:
        vectors = [f[j:j+3] for j in range(at, at+12, 3)]
        if socket:
            vectors = [(y, z, x) for x, y, z in vectors]
        pos.append(vectors.pop())
        scales.append(tuple(math.hypot(*v) for v in vectors))
        rotations.append(rotation(vectors))
    return [(node, "translation", "VEC3", pos), (node, "scale", "VEC3", scales),
            (node, "rotation", "VEC4", continuous(rotations))]


def fingers(label, amount):
    if label == "Slide":
        return {"PowerGrip": 1.-amount, "Feed": amount}
    if label in ("Fist", "Point", "Cradle", "Support", "Pinch"):
        return {label: amount}
    return {label: 1.}


class Performance(Survivor):
    def __init__(self, data, blob, packet, prior, profile):
        super().__init__(data, blob)
        self.extra = data["performance"]
        self.doc, offset = document(packet)
        self.binary = bytearray(packet)
        for entry in self.doc["bufferViews"]:
            entry["byteOffset"] = entry.get("byteOffset", 0)+offset
        meta = self.doc["extras"]["terraForest"]
        meta["previous"] = self.add("bufferViews", dict(buffer=0, byteLength=len(packet), byteOffset=0))
        meta["previousSHA256"] = CHECKPOINT
        header = json.dumps(self.extra, sort_keys=True, separators=(",", ":")).encode()
        raw = struct.pack("<I", len(header))+header+blob[self.extra["cut"]:]
        _, pos = document(prior)
        if prior[pos:pos+len(packet)] != packet:
            raise ValueError("Missing embedded fitted GLB")
        archive = struct.pack("<I", pos)+prior[:pos]+prior[pos+len(packet):]
        meta.update(performanceVersion=4, performanceArchive=self.view(zlib.compress(archive, 6)),
                    performanceArchiveSHA256=PERFORMANCE, performanceZlib=self.view(zlib.compress(raw, 6)),
                    performanceSHA256=sha256(raw).hexdigest())
        self.index = {n["name"]: i for i, n in enumerate(self.doc["nodes"])}
        self.socket = self.index["ToolSocket"]
        self.hand_nodes = [self.index["SkinHand"+side] for side in "LR"]
        self.doc["cameras"] = [dict(name="FirstPerson", type="perspective",
                                    perspective=dict(yfov=math.radians(self.extra["fov"]), znear=.023, zfar=8.))]
        self.camera = self.node("FirstPerson", camera=0, translation=EYE)
        _, start = document(profile)
        prefix = self.doc["bufferViews"][meta["performanceZlib"]]["byteOffset"]
        if profile[start:start+prefix] != self.binary[:prefix]:
            raise ValueError("Optical archive prefix mismatch")
        remainder = struct.pack("<II", start, prefix)+profile[:start]+profile[start+prefix:]
        meta.update(profileArchive=self.view(zlib.compress(remainder, 6)), profileArchiveSHA256=PROFILE)
        self.fp = self.node("Viewmodel", translation=EYE, scale=REST)
        self.wrists = [self.node("Wrist"+side, self.fp) for side in "LR"]
        self.mount = self.node("Equipment", self.wrists[1])
        self.dimensions = self.node("ItemDimensions", self.mount)
        self.body_dimensions = self.node("BodyDimensions", self.socket)
        self.models = {}
        self.optical = {}
        self.contacts = {}
        self.legs = {}
        self.doc["asset"]["generator"] = "TerraForest Survivor / Humanoid57 / 05B performance"

    def node(self, name, parent=None, **options):
        nodes = self.doc["scenes"][0]["nodes"] if parent is None else self.doc["nodes"][parent].setdefault("children", [])
        idx = self.add("nodes", dict(name=name, **options))
        nodes.append(idx)
        return idx

    def triangles(self, source, count, mirror=False):
        faces = self.rows(source, "i", "3i") if "i" in source else zip(*[iter(range(count))]*3, strict=True)
        idx = [(j,) for a, b, c in faces for j in ((a, b, c) if mirror else (a, c, b))]
        return self.attr(idx, "SCALAR", 5123, 34963)

    def geometry(self, src, mirror=False):
        attrs = {}
        for key, label in (("v", "POSITION"), ("n", "NORMAL")):
            points = self.rows(src, key)
            if mirror:
                points = [(-x, y, z) for x, y, z in points]
            attrs[label] = self.attr(points if key == "v" else list(map(unit, points)), bounds=key == "v")
        if "uv" in src:
            attrs["TEXCOORD_0"] = self.attr(self.rows(src, "uv", "2f"), "VEC2")
        if "c" in src:
            colors = [tuple(max(0., min(1., v)) for v in c[:3]) for c in self.rows(src, "c", "4f")]
            attrs["COLOR_0"] = self.attr(colors)
        return dict(attributes=attrs, indices=self.triangles(src, len(points), mirror))

    def equipment(self):
        wood = {}
        self.parts = {}
        for name, surfaces in sorted({**self.extra["props"], **self.extra["details"]}.items()):
            prims = []
            for src in surfaces:
                prim = self.geometry(src)
                if "wood" in src:
                    # current_tool.gdshader uses a flat wood flag, roughness
                    # and metalness per triangle. Split by those attributes.
                    ref = tuple(src["wood"])
                    if ref not in wood:
                        image = self.add("images", dict(bufferView=self.view(self.read(ref)), mimeType="image/png"))
                        wood[ref] = self.add("textures", dict(source=image))
                    groups = {}
                    uv2 = self.rows(src, "uv2", "2f")
                    colors = self.rows(src, "c", "4f")
                    faces = self.rows(src, "i", "3i") if "i" in src else zip(*[iter(range(len(colors)))]*3, strict=True)
                    for a, b, c in faces:
                        key = (uv2[a][1] > .5, uv2[a][0], colors[a][3])
                        groups.setdefault(key, []).extend([(a,), (c,), (b,)])
                    for (handle, rough, metallic), indices in groups.items():
                        pbr = dict(metallicFactor=metallic, roughnessFactor=rough)
                        if handle:
                            pbr["baseColorTexture"] = dict(index=wood[ref])
                        mat = self.add("materials", dict(name=name, pbrMetallicRoughness=pbr, doubleSided=True))
                        prims.append(dict(attributes=prim["attributes"], material=mat,
                                          indices=self.attr(indices, "SCALAR", 5123, 34963)))
                    continue
                material = dict(baseColorFactor=src.get("color", [1.]*4), metallicFactor=src.get("metal", 0.),
                                roughnessFactor=src.get("rough", .76))
                if "palette" in src:
                    prim["attributes"].pop("COLOR_0")
                    image = self.add("images", dict(bufferView=self.view(self.read(src["palette"])), mimeType="image/png"))
                    self.doc.setdefault("samplers", [])
                    nearest = self.add("samplers", dict(minFilter=9728, magFilter=9728))
                    material["baseColorTexture"] = dict(index=self.add("textures", dict(source=image, sampler=nearest)))
                if "png" in src:
                    image = self.add("images", dict(bufferView=self.view(self.read(src["png"])), mimeType="image/png"))
                    material["baseColorTexture"] = dict(index=self.add("textures", dict(source=image)))
                prim["material"] = self.add("materials", dict(name=name, pbrMetallicRoughness=material, doubleSided=True))
                prims.append(prim)
            mesh = self.add("meshes", dict(name=name, primitives=prims))
            for fp in (False, True):
                parent = self.dimensions if fp else self.body_dimensions
                if name.endswith("Morsel"):
                    parent = self.wrists[0] if fp else self.index["Hand_L"]
                label = ("View" if fp else "Body")+name
                if name in self.extra["details"]:
                    parent = self.node(label+"Pivot", parent)
                    self.parts[fp, name] = parent
                self.models[fp, name] = self.node(label, parent, mesh=mesh, scale=REST)

    def details(self, fp, take):
        for name, ref in take.get("children", {}).items():
            node = self.parts[fp, name]
            frames = self.rows(take["children"], name, "13f")
            movement = transforms(node, frames, 0)
            yield movement[0]
            yield movement[2]
            # Bake nonuniform scale on the child after rotating its pivot.
            yield self.models[fp, name], "scale", "VEC3", [
                scale if f[12] else OFF for f, scale in zip(frames, movement[1][-1], strict=True)]

    def portrait(self):
        # Keep the optional jaw, neck, portrait and eyelids editable without
        # changing the character that opens in bind. The studio meshes and
        # the exact gaze controls are also retained in the source packet.
        studio = {s["name"]: s for s in self.extra["studies"]["body"]}
        head = self.doc["meshes"][self.doc["nodes"][self.index["SkinHead"]]["mesh"]]
        for slot, prim in enumerate(head["primitives"]):
            key = "Head_"+str(slot)
            src, dst = self.data["surfaces"][key], studio[key]
            if self.read(src["i"]) != self.read(dst["i"]):
                raise ValueError("Portrait topology changed")
            points = self.rows(src, "v")
            delta = [xyz(a, b, -1) for a, b in zip(self.rows(dst, "v"), points, strict=True)]
            normals = [xyz(unit(a), unit(b), -1) for a, b in zip(self.rows(dst, "n"), self.rows(src, "n"), strict=True)]
            prim["targets"] = [dict(POSITION=self.attr(delta, bounds=True), NORMAL=self.attr(normals))]
            for blink, pitch in [(1., 0.), (0., .3), (0., -.3)]:
                lids = [(0., 0., 0.)]*len(points)
                if slot == 0:
                    rest = self.rows(dst, "custom", "4f")
                    for i, (u, v) in enumerate(self.rows(dst, "uv2", "2f")):
                        if u <= 1.5:
                            continue
                        follow = u-3.
                        d = v*blink+abs(follow)*(1. if follow > 0 else .4)*pitch*6.5
                        x, y = abs(rest[i][0])*1000.-31.5, rest[i][1]*1000.+1.
                        r = 196.-x*x
                        z = math.sqrt(max(0., r-y*y))-math.sqrt(max(0., r-(y+d)**2))
                        lids[i] = (0., d*.001, z*.001)
                prim["targets"].append(dict(POSITION=self.attr(lids, bounds=True)))
        head.update(weights=[0.]*4, extras=dict(targetNames=["Restored", "Blink", "LookUp", "LookDown"]))
        # Rotate the two eyes about their own centres. A matrix basis avoids
        # a second rig or an eye controller in the viewing application.
        for eye in ["EyeL", "EyeR"]:
            node = self.index["Skin"+eye]
            mesh = self.doc["meshes"][self.doc["nodes"][node]["mesh"]]
            prim = mesh["primitives"][0]
            points = self.rows(self.data["surfaces"][eye+"_0"], "v")
            centre = (.0315 if eye == "EyeL" else -.0315, 1.679, -.0755)
            offsets = [xyz(p, centre, -1) for p in points]
            names, prim["targets"] = [], []
            for row in range(3):
                for col in range(3):
                    delta = [tuple(p[col] if j == row else 0. for j in range(3)) for p in offsets]
                    prim["targets"].append(dict(POSITION=self.attr(delta, bounds=True)))
                    names.append("Eye%d%d" % (row, col))
            mesh.update(weights=[0.]*9, extras=dict(targetNames=names))

    def facial_tracks(self, name, count):
        study = name in ("StudioGaze", "StudioWalk")
        eyes = self.rows(self.extra["takes"]["StudioGaze"], "eyes") if name == "StudioGaze" else [(0., 0., 0.)]*count
        lids, turn = [], [[], []]
        for yaw, pitch, blink in eyes:
            t = (.095+.905*blink) if study else 0.
            p = pitch*(1-t)/.3
            lids.extend([(float(study),), (t,), (max(0., p),), (max(0., -p),)])
            a, b = math.cos(yaw), math.sin(-yaw)
            c, d = math.cos(pitch), math.sin(pitch)
            weights = [(v,) for v in (a-1, b*d, b*c, 0., c-1, -d, -b, a*d, a*c-1)]
            for values in turn:
                values.extend(weights)
        return [(self.index["SkinHead"], "weights", "SCALAR", lids),
                (self.index["SkinEyeL"], "weights", "SCALAR", turn[0]),
                (self.index["SkinEyeR"], "weights", "SCALAR", turn[1])]

    def correctives(self):
        # The packet encoder retains its original Python and zlib version.
        # The numerical worker needs NumPy and Pillow only at export time.
        import os
        import subprocess
        import sys
        image = self.doc["bufferViews"][self.doc["images"][1]["bufferView"]]
        start = image["byteOffset"]
        chunks = [json.dumps(self.data, sort_keys=True).encode(), self.blob,
                  self.binary[start:start+image["byteLength"]]]
        raw = b"".join(struct.pack("<I", len(chunk))+chunk for chunk in chunks)
        result = subprocess.run([os.environ.get("TERRAFOREST_SURVIVOR_PYTHON", sys.executable), "-B",
                                 SOURCE.with_name("correctives.py")], input=raw, capture_output=True, timeout=220)
        if result.returncode:
            raise ValueError(result.stderr.decode(errors="replace")[-1200:])
        size, = struct.unpack_from("<I", result.stdout)
        self.fit = json.loads(result.stdout[4:4+size])
        self.bank = result.stdout[4+size:]
        self.take_names = {t["frames"][0]:k for k,t in self.extra["takes"].items() if "frames" in t}
        meta = self.doc["extras"]["terraForest"]
        meta["fit"] = {k:v["metrics"] for k,v in self.fit.items() if "metrics" in v}
        meta["hands"] = dict(rest="SkinHand", open="Open", grip="Shaft", feed="Feed",
                             fitted="fittedZlib", joints="performanceZlib", space="wrist",
                             description="Use fitted.hands.base / closed / feed and poses for new item work. "
                                         "Use the fitted chart indices, not the construction hand indices.")
        self.sleeves, self.garments = [], {}
        self.shared = {}

    def block(self, ref):
        offset, size = ref
        return self.bank[offset:offset+size]

    def modes(self, key):
        data = self.fit[key]
        rank = data["metrics"]["modes"]
        raw = self.block(data["shapes"])
        size = len(raw)//rank
        for i in range(rank):
            rows = list(struct.iter_unpack("<6f", raw[i*size:i*size+size]))
            yield dict(POSITION=self.attr([v[:3] for v in rows], bounds=True),
                       NORMAL=self.attr([v[3:] for v in rows]))

    def coefficients(self, key, take, n):
        ref = self.fit[key]
        width = ref["metrics"]["modes"]
        name = self.take_names[take["frames"][0]] if "frames" in take else ""
        if name not in ref["weights"]:
            return [(0.,)*width]*n
        weights = list(struct.iter_unpack("<%df"%width, self.block(ref["weights"][name])))
        if len(weights) != n:
            raise ValueError("Mismatched corrective count "+name)
        return weights

    def dress(self):
        for tag in "LR":
            key = "ViewSleeve"+tag
            prim = self.geometry(self.extra["sleeves"][tag])
            prim["material"] = self.material["UpperArm"+tag][0]
            prim["targets"] = list(self.modes(key))
            names = ["Drape%02d"%i for i in range(len(prim["targets"]))]
            mesh = self.add("meshes", dict(name=key, primitives=[prim], weights=[0.]*len(names),
                                           extras=dict(targetNames=names)))
            self.sleeves.append(self.node(key, self.fp, mesh=mesh, scale=REST))
        for label in ["UpperArmL", "UpperArmR", "Torso"]:
            node = self.index["Skin"+label]
            mesh = self.doc["meshes"][self.doc["nodes"][node]["mesh"]]
            keys = [label+"_"+str(i) for i in range(len(mesh["primitives"]))]
            self.garments[node] = keys
            names = [f"Drape{j}_{i:02}" for j,k in enumerate(keys) for i in range(self.fit[k]["metrics"]["modes"])]
            mesh.update(weights=[0.]*len(names), extras=dict(targetNames=names))
            for key, prim in zip(keys, mesh["primitives"]):
                n = self.doc["accessors"][prim["attributes"]["POSITION"]]["count"]
                zero = dict(POSITION=self.attr([(0.,)*3]*n, bounds=True))
                prim["targets"] = []
                for group in keys:
                    prim["targets"].extend(self.modes(key) if group == key else [zero]*self.fit[group]["metrics"]["modes"])

    def drape(self, take, frames, fp):
        n = len(frames)
        for side, node in enumerate(self.sleeves):
            if fp:
                yield from transforms(node, frames, side*36)
                key = "ViewSleeve"+"LR"[side]
                w = self.coefficients(key, take, n)
                yield node, "weights", "SCALAR", [(v,) for row in w for v in row]
            else:
                yield node, "scale", "VEC3", [OFF]*n
        for node, keys in self.garments.items():
            blocks = [self.coefficients(key, take, n) for key in keys]
            yield node, "weights", "SCALAR", [(v,) for row in zip(*blocks) for block in row for v in block]

    def skin_atlas(self, kind, meshes):
        atlas = self.fit[kind]
        sampler = self.add("samplers", dict(minFilter=9729, magFilter=9729, wrapS=33071, wrapT=33071))
        def texture(key):
            png = self.block(atlas[key])
            image = self.add("images", dict(name=kind+"_"+key, mimeType="image/png", bufferView=self.view(png)))
            return self.add("textures", dict(source=image, sampler=sampler))
        mat = self.add("materials", dict(name="Fitted skin "+kind,
            pbrMetallicRoughness=dict(baseColorTexture=dict(index=texture("colour")), metallicFactor=0.,
                                      metallicRoughnessTexture=dict(index=texture("surface")))))
        uv = self.attr(list(struct.iter_unpack("<2f", self.block(atlas["uv"]))), "VEC2")
        faces = self.rows(self.data["hands"][kind], "i", "3i")
        order = [v for face in faces for v in face]
        indices = [self.attr([(3*i+j,) for i in range(len(faces)) for j in seq],
                             "SCALAR", 5123, 34963) for seq in ((0,1,2), (0,2,1))]

        def remap(index):
            if index in self.shared:
                return self.shared[index]
            entry = self.doc["accessors"][index]
            view = self.doc["bufferViews"][entry["bufferView"]]
            width = view["byteLength"]//entry["count"]
            start = view["byteOffset"]
            values = [self.binary[i:i+width] for i in range(start, start+view["byteLength"], width)]
            data = b"".join(values[i] for i in order)
            # Many shapes are identical for the left and right hands.
            key = (entry["type"], entry["componentType"], sha256(data).digest())
            if key not in self.shared:
                self.shared[key] = self.add("accessors", dict(entry, bufferView=self.view(data, 34962), count=len(order)))
            self.shared[index] = self.shared[key]
            return self.shared[key]

        for name in meshes:
            prim = next(m for m in self.doc["meshes"] if m["name"]==name)["primitives"][0]
            attrs = prim["attributes"]
            attrs.pop("COLOR_0", None)
            del attrs["TEXCOORD_0"]
            for block in [attrs, *prim["targets"]]:
                for label in block:
                    block[label] = remap(block[label])
            attrs["TEXCOORD_0"] = uv
            prim.update(indices=indices[int(name.endswith("R"))], material=mat)

    def hand(self, side, closed):
        hand = self.data["hands"]
        src = hand["closed" if closed else "base"]
        pos = self.rows(src, "v")
        normals = list(map(unit, self.rows(src, "n")))
        mirror = side == 0
        prim = self.geometry(src, mirror)
        prim["material"] = self.material["HandR"][0]
        prim["attributes"]["COLOR_0"] = self.attr(self.rows(self.extra["tints"], "closed" if closed else "base"))
        prim["targets"] = []
        names = []

        def target(name, points, directions):
            def reflect(values):
                return [(-x, y, z) for x, y, z in values] if mirror else values
            names.append(name)
            prim["targets"].append(dict(POSITION=self.attr(reflect(points), bounds=True),
                                        NORMAL=self.attr(reflect(directions))))

        poses = {t["poses"][side] for k, t in self.extra["takes"].items() if k.startswith("FP_")}
        for name in (["Feed"] if closed else sorted(poses-{"", "PowerGrip", "Slide"})):
            shape = hand["feed"] if closed else hand["poses"][name]

            def difference(key, base):
                result = []
                for v, b in zip(self.rows(shape, key), base, strict=True):
                    if shape.get("left"):
                        v = (-v[0], *v[1:])
                    result.append(xyz(unit(v) if key == "n" else v, b, -1))
                return result
            target(name, difference("v", pos), difference("n", normals))

        name = ("Shaft" if closed else "Open")+"LR"[side]
        gestures = names.copy()
        for i, shape in enumerate(self.modes(name)):
            names.append("Flex%02d"%i)
            prim["targets"].append(shape)
        mesh = self.add("meshes", dict(name=name, primitives=[prim], weights=[0.]*len(names),
                                       extras=dict(targetNames=names)))
        node = self.node(name, self.wrists[side], mesh=mesh, scale=REST)
        self.optical[side, closed] = node, gestures
        sign = 1 if side else -1
        socket = unit(rotation([(0, 0, sign), (sign, 0, 0), (0, 1, 0)]))
        parent = self.index["Hand_"+"LR"[side]]
        self.contacts[side, closed] = self.node("Fit"+name, parent, mesh=mesh, scale=REST, rotation=socket)

    def optical_tracks(self, take, frames):
        tracks = transforms(self.mount, frames, 72)
        tracks[1] = (self.dimensions, *tracks[1][1:])
        camera = [(EYE[0]+f[86], EYE[1]+f[87], EYE[2]) for f in frames]
        tracks.append((self.camera, "translation", "VEC3", camera))
        if "stance" in take:
            lens = self.rows(take, "lens", "12f")
            if len(lens) != len(frames):
                raise ValueError("Incomplete optical reference")
            for node in self.legs.values():
                move = transforms(node, lens, 0)
                tracks.extend((move[0], move[2]))
        for side in range(2):
            tracks.extend(transforms(self.wrists[side], frames, 24+36*side))
        tracks.extend(self.finger_tracks(take, frames, True))
        return tracks

    def prepare_vest(self):
        # The fitted torso spans the real belt and eye-relative collar.
        # Its basis includes shear. Translation + rotation + scale loses
        # that fit, so key the basis and its normal matrix independently.
        names = [f"{kind}{i}{j}" for kind in ("Rise", "Normal") for i in range(3) for j in range(3)]
        parts = []
        for slot, src in enumerate(self.extra["vest"]):
            prim = self.geometry(src)
            prim["material"] = self.material["Torso"][slot]
            prim["targets"] = []
            for key, semantic in (("v", "POSITION"), ("n", "NORMAL")):
                values = self.rows(src, key)
                for i in range(3):
                    for j in range(3):
                        rows = [tuple(2*v[j] if k == i else 0. for k in range(3)) for v in values]
                        prim["targets"].append({semantic: self.attr(rows, bounds=key == "v")})
            parts.append(prim)
        mesh = self.add("meshes", dict(name="FittedVest", primitives=parts, weights=[0.]*18,
                                       extras=dict(targetNames=names)))
        self.vest = self.node("ViewVest", self.fp, mesh=mesh, scale=REST)

    def vest_tracks(self, take, frames):
        active = "vest" in take
        yield self.vest, "scale", "VEC3", [ON if active else OFF]*len(frames)
        if not active:
            return
        values = self.rows(take, "vest", "12f")
        if len(values) != len(frames):
            raise ValueError("Incomplete fitted vest")
        yield self.vest, "translation", "VEC3", [v[9:12] for v in values]
        weights = []
        for v in values:
            columns = v[:3], v[3:6], v[6:9]
            normal = []
            for i in range(3):
                a, b = columns[i-2], columns[i-1]
                normal.append(tuple(a[j-2]*b[j-1]-a[j-1]*b[j-2] for j in range(3)))
            det = sum(p*q for p, q in zip(columns[0], normal[0]))
            if det < .05:
                raise ValueError("Degenerate vest basis")
            for matrix, factor in ((columns, 1.), (normal, 1./det)):
                weights.extend(((matrix[j][i]*factor-int(i == j))*.5,) for i in range(3) for j in range(3))
        yield self.vest, "weights", "SCALAR", weights

    def prepare_fit(self):
        self.prepare_vest()
        for stance, surfaces in sorted(self.extra["stances"].items()):
            parts = []
            for name, src in sorted(surfaces.items()):
                prim = self.geometry(src)
                prim["material"] = self.material[name][0]
                parts.append(prim)
            mesh = self.add("meshes", dict(name="Legs"+stance, primitives=parts))
            self.legs[stance] = self.node("Footing"+stance, self.fp, mesh=mesh, scale=REST)
        # Keep the editable 05B skin and its original joint weights for
        # authoring. During equipped takes the fitted mesh owns the wrist.
        # Collapse each ring to its joint centre, including all split seams.
        for side, node in enumerate(self.hand_nodes):
            mesh = self.doc["meshes"][self.doc["nodes"][node]["mesh"]]
            mesh["weights"].append(0.)
            mesh["extras"]["targetNames"].append("Fitted")
            prim = mesh["primitives"][0]
            p = self.doc["accessors"][prim["attributes"]["POSITION"]]
            at = self.doc["bufferViews"][p["bufferView"]]["byteOffset"]
            points = struct.iter_unpack("<3f", self.binary[at:at+p["count"]*12])
            def origin(joint):
                i = self.index[joint+"_"+"LR"[side]]
                pos = (0., 0., 0.)
                while i >= 0:
                    _, i, *local = self.data["bones"][i]
                    pos = xyz(pos, local)
                return pos
            wrist, elbow = origin("Hand"), origin("Forearm")
            delta = [xyz(elbow if abs(v[0]) < abs(elbow[0])+.065 else wrist, v, -1) for v in points]
            prim["targets"].append(dict(POSITION=self.attr(delta, bounds=True)))

    def finger_tracks(self, take, frames, fp):
        for side in range(2):
            label = take["poses"][side]
            for closed in [False, True]:
                key = side, closed
                node, names = self.optical[key]
                if not fp:
                    node = self.contacts[key]
                active = closed == (label in ("PowerGrip", "Slide"))
                yield node, "scale", "VEC3", [ON if active else OFF]*len(frames)
                if active:
                    weights = []
                    key = ("Shaft" if closed else "Open")+"LR"[side]
                    for f, values in zip(frames, self.coefficients(key, take, len(frames)), strict=True):
                        pose = fingers(label, f[84+side])
                        weights.extend((pose.get(k, 0.),) for k in names)
                        weights.extend((v,) for v in values)
                    yield node, "weights", "SCALAR", weights

    def fit_tracks(self, take, frames, fp=False):
        yield from self.drape(take, frames, fp)
        yield from self.vest_tracks(take, frames)
        for stance, node in self.legs.items():
            active = fp and take.get("stance") == stance
            yield node, "scale", "VEC3", [ON if active else OFF]*len(frames)
        equipped = not fp and bool(take.get("frames"))
        if equipped:
            yield from self.finger_tracks(take, frames, False)
        else:
            for node in self.contacts.values():
                yield node, "scale", "VEC3", [OFF]*len(frames)
        for node in self.hand_nodes:
            yield node, "weights", "SCALAR", ([(0.,)]*len(self.labels)+[(float(equipped),)])*len(frames)

    def body_tracks(self, take, frames):
        values = self.rows(take, "keys", "7f")
        if len(values) != len(frames)*57:
            raise ValueError("Body sample count")
        tracks = []
        for bone, (joint, *_) in enumerate(self.data["bones"]):
            if joint.startswith(("Thumb", "Index", "Middle", "Ring", "Little")):
                continue
            rows = values[bone::57]
            tracks.append((bone, "translation", "VEC3", [p[:3] for p in rows]))
            tracks.append((bone, "rotation", "VEC4", continuous(p[3:] for p in rows)))
        if take.get("prop"):
            mount = transforms(self.socket, frames, 72, True)
            mount[1] = (self.body_dimensions, *mount[1][1:])
            tracks.extend(mount)
        return tracks

    def selection_tracks(self, fp, prop, frames, children=()):
        # Key every selection so seeking and switching actions in an editor
        # cannot carry the previous weapon across to the next take.
        yield self.fp, "scale", "VEC3", [ON if fp else OFF]*len(frames)
        for key, node in self.models.items():
            if key[0] == fp and key[1] in children:
                continue
            active = (fp, prop) == key
            visible = [ON if active and (not f or f[88]) else OFF for f in frames]
            yield node, "scale", "VEC3", visible

    def compact(self):
        # Remove intermediate, unsplit attributes once all final triangle
        # charts exist. Never rewrite the embedded archives or source views.
        refs = [(self.doc["skins"][0], "inverseBindMatrices")]
        for mesh in self.doc["meshes"]:
            for prim in mesh["primitives"]:
                refs.append((prim, "indices"))
                for block in [prim["attributes"], *prim.get("targets", [])]:
                    refs.extend((block, key) for key in block)
        for clip in self.doc["animations"]:
            for sampler in clip["samplers"]:
                refs.extend((sampler, k) for k in ("input", "output"))
        used = sorted({block[key] for block,key in refs})
        ids = {old:i for i,old in enumerate(used)}
        accessors = self.doc["accessors"]
        discard = {a["bufferView"] for i,a in enumerate(accessors) if i not in ids}
        self.doc["accessors"] = [accessors[i] for i in used]
        # Multiple primitives may reuse the same target dictionary.
        for block, key, old in [(obj,k,obj[k]) for obj,k in refs]:
            block[key] = ids[old]
        discard.difference_update(a["bufferView"] for a in self.doc["accessors"])
        views = self.doc["bufferViews"]
        meta = self.doc["extras"]["terraForest"]
        prefix = views[meta["profileArchive"]]["byteOffset"]+views[meta["profileArchive"]]["byteLength"]
        # Recovery and construction views precede the new geometry.
        # Their indices stay fixed, including nested GLBs in the prefix.
        keep = {}
        cursor = 0
        for idx, view in enumerate(views):
            start = view["byteOffset"]
            if start>=prefix:
                if not cursor:
                    cursor = start
                if idx in discard:
                    continue
                length = (view["byteLength"]+3)&~3
                self.binary[cursor:cursor+length] = self.binary[start:start+length]
                view["byteOffset"] = cursor
                cursor += length
            keep[idx] = len(keep)
        if cursor:
            del self.binary[cursor:]
        for item in self.doc["accessors"]+self.doc["images"]:
            item["bufferView"] = keep[item["bufferView"]]
        self.doc["bufferViews"] = [views[i] for i in keep]

    def build(self):
        self.correctives()
        self.equipment()
        self.dress()
        self.portrait()
        for side in range(2):
            for closed in (False, True):
                self.hand(side, closed)
        self.prepare_fit()
        takes = self.extra["takes"]
        # Reuse the original standard body keys for the reviewed contact
        # clips. New keys get their own channels, never a second correction.
        for clip in self.doc["animations"]:
            name = clip["name"]
            take = takes.get(name, {})
            if name in self.data["tools"] and not take.get("prop"):
                raise ValueError(f"{name} missing item")
            for channel in clip["channels"]:
                if channel["target"] == {"node": self.socket, "path": "scale"}:
                    channel["target"]["node"] = self.body_dimensions
            time = clip["samplers"][0]["input"]
            n = self.doc["accessors"][time]["count"]
            reset = list(self.selection_tracks(False, take.get("prop"), [None]*n))
            reset.extend(self.facial_tracks(name, n))
            # The old joint and socket tracks are unchanged. Only the hand
            # weights switch to the exact wrist-local action geometry.
            if name in self.data["tools"]:
                clip["channels"] = [c for c in clip["channels"] if c["target"]["node"] not in self.hand_nodes]
                frames = self.rows(take, "frames", "89f")
                if len(frames) != n:
                    raise ValueError("Contact sample length")
                reset.extend(self.fit_tracks(take, frames))
            else:
                existing = set()
                for ch in clip["channels"]:
                    node = ch["target"]["node"]
                    if node not in self.hand_nodes:
                        continue
                    existing.add(node)
                    sampler = clip["samplers"][ch["sampler"]]
                    acc = self.doc["accessors"][sampler["output"]]
                    start = self.doc["bufferViews"][acc["bufferView"]]["byteOffset"]
                    old = struct.unpack_from("<%df" % acc["count"], self.binary, start)
                    width = len(self.labels)
                    values = [(v,) for i in range(n) for v in (*old[i*width:(i+1)*width], 0.)]
                    sampler["output"] = self.attr(values, "SCALAR", target=None)
                reset.extend(t for t in self.fit_tracks({}, [None]*n) if t[0] not in existing)
            for node, key, kind, rows in reset:
                output = self.attr(rows, kind, target=None)
                clip["channels"].append(dict(sampler=len(clip["samplers"]), target=dict(node=node, path=key)))
                clip["samplers"].append(dict(input=time, output=output, interpolation="LINEAR" if key=="weights" else "STEP"))
        for name, take in sorted(takes.items()):
            if name in self.data["tools"]:
                continue
            fp = name.startswith("FP_")
            frames = self.rows(take, "frames", "89f") if "frames" in take else [None]*(take["keys"][1]//(57*28))
            tracks = self.optical_tracks(take, frames) if fp else self.body_tracks(take, frames)
            tracks.extend(self.selection_tracks(fp, take.get("prop"), frames, take.get("children", {})))
            tracks.extend(self.fit_tracks(take, frames, fp))
            tracks.extend(self.details(fp, take))
            if not fp:
                tracks.extend(self.facial_tracks(name, len(frames)))
            self.animate(name, [i/take["fps"] for i in range(len(frames))], tracks)
            clip = self.doc["animations"][-1]
            clip["extras"] = {k: v for k, v in take.items() if k in ("contact", "fps", "prop", "poses")}
            for sampler, channel in zip(clip["samplers"], clip["channels"]):
                if channel["target"]["node"] in self.models.values():
                    sampler["interpolation"] = "STEP"
        self.skin_atlas("base", ("OpenL","OpenR","HandL","HandR"))
        self.skin_atlas("closed", ("ShaftL","ShaftR"))
        bake_finishes(self)
        self.compact()
        self.doc["buffers"] = [dict(byteLength=len(self.binary))]
        header = padded(json.dumps(self.doc, separators=(",", ":"), allow_nan=False).encode(), b" ")
        return (struct.pack("<4sIII4s", b"glTF", 2, 28+len(header)+len(self.binary), len(header), b"JSON")
                +header+struct.pack("<I4s", len(self.binary), b"BIN\0")+self.binary)


def resolve_hands(capture, current, approved):
    """Accept an exact hand packet from a fresh rig take without JSON rounding."""
    shape, palm, prefix = authored_hands(*approved)
    fingerprint = capture.pop("hand_source")
    if ("hands" in capture or "palm" in capture or fingerprint != sha256(prefix).hexdigest()
            or not current.startswith(prefix)):
        raise ValueError("Motion capture referenced another hand source")
    return dict(capture, hands=shape, palm=palm)


def bake(data, blob, base=None):
    source = SOURCE.read_bytes() if base is None else base
    profile = prior_profile(source)
    prior = prior_performance(profile)
    packet = previous(prior)
    capture = {k: v for k, v in data.items() if k != "performance"}
    original, raw = fitted(packet)
    current = blob[:data["performance"]["cut"]]
    if base is None:
        approved = fitted(source)
        if "hand_source" in capture:
            capture = resolve_hands(capture, current, approved)
        if (capture, current) != approved:
            diff = [k for k in set(capture)|set(approved[0]) if capture.get(k) != approved[0].get(k)]
            if current != approved[1]:
                i = next((i for i,(a,b) in enumerate(zip(current,approved[1])) if a != b),min(len(current),len(approved[1])))
                diff.append("binary byte "+str(i))
            raise ValueError(f"Unapproved capture changes in {diff}")
    if capture != original or Survivor(original, raw).build() != packet:
        raise ValueError("The approved rig, chart layout or body capture changed")
    validate_change(original, raw, current)
    builder = Performance(dict(original,performance=data["performance"]), blob, packet, prior, profile)
    if current != raw:
        header = json.dumps(original, sort_keys=True, separators=(",", ":")).encode()
        replace_surfaces(builder, struct.pack("<I", len(header))+header+current)
    return builder.build()
