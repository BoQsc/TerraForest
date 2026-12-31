# SPDX-License-Identifier: 0BSD
"""Inspect native grip inputs without generating another hand asset."""
import os
from pathlib import Path
import sys
import argparse

os.environ["OPENBLAS_NUM_THREADS"] = "1"
os.environ["OMP_NUM_THREADS"] = "1"
import numpy as np

from handoff import BACKUP, BEFORE, SOURCE, STAGE, digest
from publish import record, fitted
from hand_source import block, PALM


def strips(h, shaft):
    """Match the two fitted layouts and their section centres in fitted_layout.gd."""
    length = 16*(len(h["sections"])-1)+1
    cursor = h["original"]-5*length
    for d in range(5):
        if not shaft and d == 0:
            start = cursor+16+4*length+17
            yield [slice(cursor, cursor+16)] + [
                slice(start+33*j, start+33*j+32) for j in range(len(h["profile"])-1)
            ] + [slice(start+33*(len(h["profile"])-1), start+33*(len(h["profile"])-1)+1)]
            cursor += 16
        else:
            yield [slice(j, j+16) for j in range(cursor, cursor+length-1, 16)] + [
                slice(cursor+length-1, cursor+length)]
            cursor += length


def welded(h, shaft, v, indices):
    """Weld the specified seam copies only. Never merge physical contacts."""
    rings = list(strips(h, shaft))
    finger = np.full(len(v), -1, dtype=int)
    lengths = []
    for d, group in enumerate(rings):
        centres = []
        for r in group:
            finger[r] = d
            centres.append(v[r].mean(axis=0))
        lengths.append(np.linalg.norm(np.diff(centres, axis=0), axis=1).sum())
    master = np.arange(len(v))
    split = (finger < 0) & (master >= rings[0][0].start)
    unique = {tuple(v[i]): i for i in master[~split]}
    if len(unique) != np.count_nonzero(~split):
        raise ValueError("Ambiguous physical section")
    for i in master[split]:
        master[i] = unique[tuple(v[i])]
    return np.array(lengths), master[indices], finger


def pierce(a, b):
    """Strict open segment / triangle tests. Input is millimetres, double precision."""
    def dot(u, v):
        return np.einsum("ij,ij->i", u, v)
    u, v = b[:, 1]-b[:, 0], b[:, 2]-b[:, 0]
    hit = np.zeros(len(a), dtype=bool)
    eps = 1.e-6
    for j in range(3):
        origin = a[:, j]-b[:, 0]
        ray = a[:, (j+1)%3]-a[:, j]
        p = np.cross(ray, v)
        q = np.cross(origin, u)
        det = dot(u, p)
        scale = np.divide(1., det, out=np.zeros_like(det), where=np.abs(det)>1.e-9)
        x, y = dot(origin, p)*scale, dot(ray, q)*scale
        dist = dot(v, q)*scale
        hit |= (x>eps) & (y>eps) & (x+y<1-eps) & (dist>eps) & (dist<1-eps)
    return hit


def crossings(v, faces):
    """Sweep by lower Y. Ignore adjacent triangles, tangencies and coplanar contact."""
    triangles = v[faces]
    lo, hi = triangles.min(axis=1), triangles.max(axis=1)
    order = np.argsort(lo[:, 1], kind="stable")
    stop = np.searchsorted(lo[order, 1], hi[order, 1], side="right")
    start = np.arange(len(faces))+1
    # Tile the broad phase so even a densely folded palm stays bounded.
    pairs = []
    for ids in np.array_split(np.arange(len(order)), 32):
        n = stop[ids]-start[ids]
        x = np.repeat(order[ids], n)
        y = order[np.arange(len(x))+np.repeat(stop[ids]-n.cumsum(), n)]
        keep = (lo[x, 0]<=hi[y, 0]) & (lo[y, 0]<=hi[x, 0])
        keep &= (lo[x, 2]<=hi[y, 2]) & (lo[y, 2]<=hi[x, 2])
        x, y = x[keep], y[keep]
        separate = ~(faces[x, :, None]==faces[y, None, :]).any(axis=(1, 2))
        x, y = x[separate], y[separate]
        a, b = triangles[x], triangles[y]
        hit = pierce(a, b) | pierce(b, a)
        pairs.append(np.column_stack((x[hit], y[hit])))
    return np.sort(np.concatenate(pairs), axis=1)


def audit(path, show):
    data, blob = fitted(path.read_bytes())
    h = data["hands"]
    result = {}
    bases = {}
    if show:
        print("Pose | five digit section lengths (mm) | disjoint face pairs | with thumb | in outer strip | max length delta from layout (mm)")
    for name, pose in [("Relaxed", h["base"]), ("PowerGrip", h["closed"]),
                       ("Feed", h["feed"]), *sorted(h["poses"].items())]:
        shaft = name in ("PowerGrip", "Feed")
        source = h["closed" if shaft else "base"]
        v = np.frombuffer(block(blob, pose["v"]), "<f4").reshape(-1, 3).astype(float)*1000.
        index = np.frombuffer(block(blob, source["i"]), "<i4").reshape(-1, 3)
        lengths, faces, finger = welded(h, shaft, v, index)
        pairs = crossings(v, faces)
        affected = faces[pairs]
        thumb = (finger[affected]==4).any(axis=(1, 2))
        strip = np.isin(affected, list(PALM)).any(axis=(1, 2)) if not shaft else np.zeros(len(pairs), bool)
        baseline = bases.setdefault(shaft, lengths)
        drift = float(np.abs(lengths-baseline).max())
        if show:
            print(name, np.round(lengths, 3), len(pairs), int(thumb.sum()), int(strip.sum()), round(drift, 5))
        centres = np.array([v[ring].mean(axis=0) for digit in strips(h,shaft) for ring in digit])
        result[name] = (lengths, frozenset(map(tuple, pairs)), int(thumb.sum()), drift, centres)
    return result


def check(source, recovery, checker):
    target, former = (STAGE, SOURCE) if args.candidate else (SOURCE, BACKUP)
    if digest(target)!=source or digest(Path(__file__))!=checker:
        raise ValueError("Changed inputs")
    final = audit(target, True)
    if recovery:
        if digest(former)!=BEFORE or recovery!=BEFORE:
            raise ValueError("Recovery file does not match the previous source")
        old = audit(former, False)
        if final.keys()!=old.keys():
            raise ValueError("Pose set changed")
        peak = 0.
        for name, (lengths, hits, _, _, centres) in final.items():
            previous, pairs, _, _, reference = old[name]
            drift = max(np.abs(lengths-previous).max(), np.linalg.norm(centres-reference,axis=1).max())
            if not np.isfinite(drift) or drift>.0001 or hits-pairs:
                raise ValueError("Digit length, centre or new crossing in "+name)
            peak = max(peak,drift)
        if digest(former)!=BEFORE:
            raise ValueError("Changed reference")
        print(f"Maximum drift across section centres and lengths {peak:.9f} mm. No new disjoint face pairs.")
    if source!=digest(target) or checker!=digest(Path(__file__)):
        raise ValueError("Source changed during audit")
    # These are comparative diagnostics, not acceptance of an inherited pose.
    print("Native inputs with unchanged centre lengths (<0.01 mm) and no strict crossings:")
    print(", ".join(name for name, (_, pairs, _, change, _) in final.items()
                    if not pairs and change<.01) or "None")
    print("Inspected", len(final), "native endpoints. Recheck the actual posed hand and its prop.")


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--compare-recovery", action="store_true")
    parser.add_argument("--candidate", action="store_true")
    args = parser.parse_args()
    file = STAGE if args.candidate else SOURCE
    compare = args.candidate or args.compare_recovery
    sys.exit(record("binds", [digest(file), BEFORE if compare else "", digest(Path(__file__))], check))
