# SPDX-License-Identifier: 0BSD
"""Derive two normally shut, oppositely hinged leaves from an authored open pair.

The design stays immutable. No pose inference, per-placement pairing, new
door controller or motion state is needed at runtime. Both handed profiles
use the original mesh and the game's existing swing and persistence model.
"""
import math
import re


def descriptors(spec):
    models = spec.get("models", {})
    pairs = spec.get("paired_doors", {})
    if not isinstance(pairs, dict):
        raise ValueError("Expected a mapping from a door mesh to its hinge distance in metres")
    aliases, hinges = {}, {}
    for kind, distance in pairs.items():
        opposite = kind + "_right"
        if (kind not in models or opposite in models or len(opposite) > 40 or
                type(distance) not in (int, float) or not .1 <= distance <= 4 or
                kind in spec.get("no_shadow", []) or any(row[0] == kind for row in spec.get("lights", []))):
            raise ValueError("Invalid paired door binding: "+kind)
        aliases[opposite] = kind
        hinges[kind] = [-distance, 90]
        hinges[opposite] = [-distance, -90]
    if len(aliases)+len(models) > 64:
        raise ValueError("Door bindings exceed the model budget")
    return aliases, hinges


def key_row(kind, row):
    values = ", ".join(format(round(x, 6) or 0, ".9g") for x in row)
    return '{"model": "'+kind+'/v1", "transform": Transform3D('+values+')}'


def pose(match):
    m = [float(v) for v in match.group(1).split(",")]
    if (len(m) != 12 or not all(math.isfinite(v) and abs(v) <= 128 for v in m) or
            not all(math.isclose(a,b,abs_tol=1e-6) for a,b in
                    ((m[1],0), (m[3],0), (m[4],1), (m[5],0), (m[7],0),
                     (m[8],m[0]), (m[2],-m[6]), (m[0]**2+m[6]**2,1)))):
        raise ValueError("Door leaves must be upright rigid poses")
    return m


def close_pair(qualified, distance, first, second):
    # Both leaves extend towards the interior when open. A centre line
    # perpendicular to the opening gives a shared, rotation-independent basis.
    x, z = second[9]-first[9], second[11]-first[11]
    span = math.hypot(x, z)
    if abs(span-4*distance) > .18 or abs(first[10]-second[10]) > 1e-5:
        raise ValueError("Unpaired or uneven door, check the hinge spacing for "+qualified)
    x, z = x/span, z/span
    if (abs(first[0]+z)+abs(first[6]-x)+abs(second[0]-z)+abs(second[6]+x)) > .0001:
        raise ValueError("Author open left and right leaves, in order, at right angles to the opening")
    def closed(m, hand):
        dx, dz = x*hand, z*hand
        return [dx, 0, -dz, 0, 1, 0, dz, 0, dx, m[9]+(dx-z)*distance, m[10], m[11]+(dz+x)*distance]
    return (key_row(qualified, closed(first, 1)), key_row(qualified+"_right", closed(second, -1)))


def compile_pairs(data, spec):
    descriptors(spec)
    text = data.decode("utf8")
    for kind, distance in spec.get("paired_doors", {}).items():
        name = spec["id"].split(".")[-1]+"/"+kind
        rx = re.compile(r'\{\s*"model"\s*:\s*"'+re.escape(name)+r'/v1"\s*,\s*"transform"\s*:\s*Transform3D\(([^)]+)\)\s*\}')
        matches = list(rx.finditer(text))
        if not matches or len(matches)%2 or len(matches) != text.count('"'+name+'/v1"'):
            raise ValueError("Missing or incomplete paired door "+name)
        values = []
        for left, right in zip(matches[::2], matches[1::2]):
            values.extend(close_pair(name, distance, pose(left), pose(right)))
        rows = iter(values)
        text = rx.sub(lambda m: next(rows), text)
    return text.encode("utf8")
