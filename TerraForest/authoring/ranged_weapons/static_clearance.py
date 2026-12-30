# SPDX-License-Identifier: 0BSD
"""Offline triangle checks for static grip candidates, in millimetres.

Consumes the native mesh arrays from static_fit. No engine launch, output
files, pose writes or asset conversion. Always confirm candidates in Godot.
"""
import numpy as np


def dot(a, b):
    return np.einsum("...i,...i->...", a, b)


def _cells(lo, hi, cell):
    """Expand every box across its occupied grid cells, including boundaries."""
    start = np.floor(lo / cell).astype(np.int64)
    span = np.floor(hi / cell).astype(np.int64) - start + 1
    count = span.prod(axis=1)
    ids = np.repeat(np.arange(len(count)), count)
    j = np.arange(len(ids)) - (count.cumsum() - count)[ids]
    dx, dy, _ = span[ids].T
    x, y, z = (start[ids] + np.stack([j % dx, j // dx % dy, j // dx // dy], 1)).T
    return ids, x + (y << 20) + (z << 40)


def candidates(a, b, margin=0., cell=10.):
    """All index pairs with overlapping expanded boxes, for points or triangles."""
    lo, hi = a.min(axis=1) - margin, a.max(axis=1) + margin
    bl, bh = b.min(axis=1), b.max(axis=1)
    ai, ak = _cells(lo, hi, cell)
    bi, bk = _cells(bl, bh, cell)
    order = bk.argsort()
    lower = bk[order].searchsorted(ak)
    count = bk[order].searchsorted(ak, "right") - lower
    k = np.repeat(np.arange(len(ai)), count)
    i = ai[k]
    j = bi[order[lower[k] + np.arange(len(k)) - (count.cumsum() - count)[k]]]
    overlap = ((lo[i] <= bh[j]) & (hi[i] >= bl[j])).all(axis=1)
    return np.divmod(np.unique(i[overlap] * len(b) + j[overlap]), len(b))


def _pierces(a, b):
    # Strictly interior edge points exclude shared endpoints on a welded mesh.
    x, y, z = b.transpose(1, 0, 2)
    u, v = y - x, z - x
    n = np.cross(u, v)
    hit = np.zeros(len(a), dtype=bool)
    for k in range(3):
        q = a[:, k] - x
        d = a[:, (k + 1) % 3] - a[:, k]
        det = dot(n, d)
        scale = np.divide(1., det, out=np.zeros_like(det), where=np.abs(det) > 1e-9 * np.maximum(1., np.linalg.norm(d, axis=1)*np.linalg.norm(n, axis=1)))
        t = -dot(q, n) * scale
        w = np.cross(q, d) * scale[:, None]
        r, s = -dot(w, v), dot(w, u)
        hit |= ((t > 1e-6) & (t < 1.-1e-6) &
                (r >= -1e-8) & (s >= -1e-8) & (r + s <= 1.+1e-8))
    return hit


def crossings(a, b):
    """Pairs of intersecting non-coplanar faces, testing edges in both directions."""
    i, j = candidates(a, b)
    if a is b:
        keep = i < j
        i, j = i[keep], j[keep]
    x, y = a[i], b[j]
    hits = _pierces(x, y) | _pierces(y, x)
    return np.stack((i[hits], j[hits]), 1)


def closest(p, t):
    """Closest point and barycentric weights on corresponding triangles."""
    a, b, c = t.transpose(1, 0, 2)
    u, v, w = b-a, c-a, p-a
    n = np.cross(u, v)
    k = np.maximum(dot(n, n), 1e-18)
    r = dot(np.cross(w, v), n)/k
    s = dot(np.cross(u, w), n)/k
    weights = np.stack((1.-r-s, r, s), 1)
    outside = np.flatnonzero((weights < 0.).any(axis=1) | (k <= 1e-18))
    edges = t[outside]
    lengths = np.roll(edges, -1, axis=1) - edges
    offsets = p[outside, None, :] - edges
    q = np.clip(dot(offsets, lengths)/np.maximum(dot(lengths, lengths), 1e-18), 0., 1.)
    delta = offsets - lengths*q[..., None]
    col = dot(delta, delta).argmin(axis=1)
    z = q[np.arange(len(col)), col]
    weights[outside] = 0.
    weights[outside, col] = 1.-z
    weights[outside, (col+1) % 3] = z
    return np.einsum('ij,ijk->ik', weights, t), weights


def nearest(points, triangles, limit=4.):
    """Nearest face per point within limit. Return point IDs, face IDs, distance,
    unit vectors pointing to the sampled points, and barycentric coordinates.
    """
    i, j = candidates(points[:, None, :], triangles, margin=limit)
    p, w = closest(points[i], triangles[j])
    r = points[i] - p
    d = np.sqrt(dot(r, r))
    best = np.full(len(points), np.inf)
    np.minimum.at(best, i, d)
    z = np.flatnonzero((d <= limit) & (d == best[i]))
    z = z[np.unique(i[z], return_index=True)[1]]
    return i[z], j[z], d[z], r[z] / np.maximum(d[z, None], 1e-10), w[z]


def _near_clip(xyz, near):
    # Input is x_pixel, y_pixel, depth. Interpolate crossings in homogeneous space.
    ready = (xyz[..., 2] >= near).all(axis=1)
    ids = list(np.flatnonzero(ready))
    cut = []
    for k in np.flatnonzero(~ready & (xyz[..., 2] >= near).any(axis=1)):
        tri, points = xyz[k], []
        for i, b in enumerate(tri):
            a = tri[i-1]
            if (a[2] >= near) != (b[2] >= near):
                t = (near - a[2]) / (b[2] - a[2])
                p = (a[:2]*a[2]*(1.-t)+b[:2]*b[2]*t)/near
                points.append([*p, near])
            if b[2] >= near:
                points.append(b)
        for i in range(2, len(points)):
            cut.append([points[0], points[i-1], points[i]])
            ids.append(k)
    return np.asarray(ids, dtype=np.int64), np.concatenate((xyz[ready], np.reshape(cut, (-1,3,3))))


def raster(xyz, width=1672, height=941, near=55.):
    """Native pixel-centre depth test of all projected triangles, closest face IDs."""
    ids, t = _near_clip(xyz, near)
    lo = np.maximum(0, np.ceil(t[:, :, :2].min(axis=1)-.5)).astype(int)
    hi = np.minimum([width-1,height-1], np.floor(t[:, :, :2].max(axis=1)-.5)).astype(int)
    span = np.maximum(0, hi-lo+1)
    size = span.prod(axis=1)
    faces = np.full(height*width, -1, dtype=int)
    depth = np.zeros(height*width)
    cuts = size.cumsum()
    first = 0
    while first < len(t):
        last = max(first+1, cuts.searchsorted(cuts[first]+300_000))
        triangles = np.arange(first, last)
        k = np.repeat(triangles, size[triangles])
        flat = np.arange(len(k)) - cuts[k] + size[k] + cuts[first] - size[first]
        first = last
        y, x = np.divmod(flat, span[k, 0])
        x += lo[k, 0]
        y += lo[k, 1]
        a, b, c = t[k].transpose(1, 0, 2)
        u, v = b-a, c-a
        tx, ty = x+.5-a[:, 0], y+.5-a[:, 1]
        det = u[:,0]*v[:,1] - u[:,1]*v[:,0]
        with np.errstate(divide='ignore', invalid='ignore'):
            r = (tx*v[:,1]-ty*v[:,0])/det
            s = (u[:,0]*ty-u[:,1]*tx)/det
        inside = (r >= 0.) & (s >= 0.) & (r+s <= 1.)
        w = np.stack((1.-r[inside]-s[inside], r[inside], s[inside]), 1)
        z = (w/t[k[inside], :, 2]).sum(axis=1)
        i = (y*width+x)[inside]
        np.maximum.at(depth, i, z)
        visible = z == depth[i]
        faces[i[visible]] = ids[k[inside][visible]]
    return faces.reshape(height, width), depth.reshape(height, width)


def voran_mask(source):
    """Use the VORAN reference and seed locations from review_pair.gd."""
    from PIL import Image, ImageDraw
    with Image.open(source) as image:
        if image.size != (1672, 941):
            raise ValueError("Expected the full 1672 by 941 VORAN image")
        r,g,b = np.asarray(image.convert('RGB'), dtype=np.int16).transpose(2,0,1)
    skin = (r > 23) & (10*r > 11*g) & (r-g > 4) & (10*r > 11*b+23)
    image = Image.fromarray(skin.astype(np.uint8)).copy()
    for seed in ((1030,720), (1140,740)):
        if not image.getpixel(seed):
            raise ValueError('Missing reference region')
        ImageDraw.floodfill(image, seed, 2)
    return np.asarray(image) == 2


def nail_pixels(projected, masked, face_ids):
    """Count depth-tested pixels with majority nail UV coverage, centre and area."""
    hits = np.flatnonzero(masked.any(axis=1))
    y, x = np.where(np.isin(face_ids, hits))
    ids = face_ids[y,x]
    t = projected[ids]
    p = np.stack((x+.5, y+.5, np.zeros(len(x))), axis=1)
    t = t.copy()
    depth = t[...,2].copy()
    t[...,2] = 0.
    _, weights = closest(p, t)
    w = weights / depth
    visible = dot(w, masked[ids]) > .5*w.sum(axis=1)
    return int(visible.sum()), (p[visible,:2].mean(axis=0) if visible.any() else None)


def _constant(source, key):
    """Read literal profile data without executing GDScript."""
    import ast
    import re
    match = re.search(r"^const "+re.escape(key)+r":=(.*?)(?=\n(?:const |#)|\Z)",
                      source, flags=re.MULTILINE | re.DOTALL)
    if not match:
        raise ValueError(f"No static profile value for {key}")
    return ast.literal_eval(match[1].replace('Vector3(', '('))


def voran(reference, profile):
    """Report estimates only. Read a full VORAN rigid profile and the supplied PNG."""
    from static_fit import HERE, pose, project, weapon
    source = (HERE / 'weapon_poses.gd').read_text(encoding="utf-8")
    camera = _constant(source, "VORAN_ALTERNATE_CAMERA")
    records = _constant(source, profile)
    scene, flags = [], []
    for side, (name, origin, orientation, angles) in enumerate(records):
        key = profile + ('_SUPPORT_' if side == 0 else '_PRIMARY_')
        if _constant(source, key+'THUMB_ROLL') != 0.:
            raise ValueError("Expected rigid thumbs")
        palm, arm, roll = [_constant(source, key+suffix) for suffix in ('PALM','ARM','ROLL')]
        p, f, rings, _ = pose(name, side, angles, origin, orientation, palm, arm, roll)
        nail = np.concatenate([rings[4][k][idx] for k,idx in
                               ((9,[11,12,13]),(10,[11,12,13]),(11,[12,13]))])
        scene.append(p[f])
        flags.append(np.isin(f,nail))
    scene.append(np.vstack(list(weapon('voran').values())))
    target = voran_mask(reference)
    triangles = project(camera, np.vstack(scene))
    ids, _ = raster(triangles)
    first = 0
    for name, hand, mask in zip(('support','primary'),scene,flags):
        n = len(hand)
        count, center = nail_pixels(triangles[first:first+n], mask, ids-first)
        print(name, "nail_px", count, "center", center, "self_hits", len(crossings(hand,hand)),
              "weapon_hits", len(crossings(hand,scene[-1])))
        first += n
    visible = (ids >= 0) & (ids < first)
    missed, extra = (target & ~visible).sum(), (~target & visible).sum()
    print("hands_hits", len(crossings(*scene[:2])), "missed", missed, "extra", extra,
          "IoU %.3f%%" % (100.*(target & visible).sum() / (target | visible).sum()))


if __name__ == '__main__':
    import argparse
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('reference', help="Full 1672 by 941 VORAN reference PNG")
    parser.add_argument('--profile', default="VORAN_RIGID")
    args = parser.parse_args()
    voran(args.reference, args.profile)
