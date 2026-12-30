# SPDX-License-Identifier: 0BSD
"""Keep surface shading independent of the importer's vertex-colour switch."""
from copy import deepcopy
import struct


def partitions(rows, limit):
    # Split the widest remaining channel first. Identical face swatches
    # (boot sole, laces, tool head, nails) stay together. The underlying
    # fabric/leather/skin atlas and its original UV density remain intact.
    def span(bucket):
        return max((max(values)-min(values), i) for i, values in enumerate(zip(*(r[0] for r in bucket))))
    pending = [(span(rows), rows)]
    while len(pending) < limit:
        i = max(range(len(pending)), key=lambda k: pending[k][0])
        (width, axis), batch = pending[i]
        if width < .045:
            break
        pending.pop(i)
        centre = min(c[axis] for c, _ in batch)+width*.5
        a, b = [], []
        for record in batch:
            (a if record[0][axis] < centre else b).append(record)
        pending.extend([(span(a), a), (span(b), b)])
    return [batch for _, batch in pending]


def bake_finishes(model):
    doc = model.doc
    materials = {}
    slices = {}

    def array(index):
        a = doc["accessors"][index]
        view = doc["bufferViews"][a["bufferView"]]
        start = view["byteOffset"]
        width = {"SCALAR": "1", "VEC2": "2", "VEC3": "3", "VEC4": "4"}[a["type"]]
        fmt = "<"+width+{5123: "H", 5126: "f"}[a["componentType"]]
        return list(struct.iter_unpack(fmt, model.binary[start:start+view["byteLength"]]))

    def subset(index, order):
        key = index, order
        if key not in slices:
            a = doc["accessors"][index]
            values = array(index)
            slices[key] = model.attr([values[i] for i in order], a["type"], a["componentType"], bounds="min" in a)
        return slices[key]

    def shade(prim, name):
        prim = dict(prim, attributes=dict(prim["attributes"]))
        color = prim["attributes"].pop("COLOR_0", None)
        if color is None:
            yield prim
            return
        colors = array(color)
        triangles = array(prim["indices"])
        faces = []
        for i in range(0, len(triangles), 3):
            face = tuple(t[0] for t in triangles[i:i+3])
            tint = tuple(sum(colors[t][k] for t in face)/3 for k in range(3))
            faces.append((tint, face))
        # The editable skin keeps its original topology for every morph.
        # Both views use the same fitted meshes for the performed actions.
        limit = 1 if name in ("HandL", "HandR") else 12
        groups = partitions(faces, limit)
        for group in groups:
            tint = tuple(round(sum(c[k] for c, _ in group)/len(group), 5) for k in range(3))
            key = prim["material"], tint
            if key not in materials:
                mat = deepcopy(doc["materials"][key[0]])
                pbr = mat["pbrMetallicRoughness"]
                old = pbr.get("baseColorFactor", [1.]*4)
                pbr["baseColorFactor"] = [old[k]*tint[k] for k in range(3)]+[old[3]]
                materials[key] = model.add("materials", mat)
            out = dict(prim, material=materials[key])
            if len(groups) > 1:
                ids = {}
                indices = [(ids.setdefault(i, len(ids)),) for _, face in group for i in face]
                order = tuple(ids)
                out["indices"] = model.attr(indices, "SCALAR", 5123, 34963)
                def keep(attrs):
                    return {k: subset(idx, order) for k, idx in attrs.items()}
                out["attributes"] = keep(prim["attributes"])
                if "targets" in prim:
                    out["targets"] = [keep(attrs) for attrs in prim["targets"]]
            yield out

    for mesh in doc["meshes"]:
        mesh["primitives"] = [part for prim in mesh["primitives"] for part in shade(prim, mesh["name"])]
