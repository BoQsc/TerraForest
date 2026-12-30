# SPDX-License-Identifier: 0BSD
"""Check the two saved VORAN hand surfaces in the registered F267 frame.

Units are mm and native reference pixels. No images or meshes are written.
The portable checks only need the OBJ files, pistol and pose definitions.
"""
import argparse
from pathlib import Path

import numpy as np

import static_clearance as clearance
import static_fit as fit
import voran_guide as guide
from voran_guide import HERE, require

SIDES = ("left", "right")
SUPPORT = "b95c903423935d7c67964a0752133ba83b05512aa5488a62d1d055bb5a3cfaee"
SIDE_CONTROL = "7735d502af2f42eddbf82b1a3dd1699f218be4b8c1545da07f0345ea41b5f803"
INDEX_CONTROL = "850f6565d5ee210ca6f0f442a36a19f45295a5188d1aedeefd7c5bd2fbcee338"
SHAPE_CONTROL = "3dbfd3d6e4da6d5207b34d37370f0934755f20db16ef650cfc128d64fcdbfc3b"
BACK_CONTROL = "a9b7828745b548272f3f5f04c2468372c06f9faac0d48cec7a0ba219a9c9f4c0"
LEVEL_CONTROL = "feed85fc91f12c95428a27f6a42e6dd1159a6fe300bc6907eb07062c84f27b09"
SKIN_CONTROL = "422aecd006412c7ce48ee061dcbf8cc23a37ae02721c7e0425cc04ddcbac6fba"
REAR_CONTROL = "a884574e64b9379aa6d88d13bb1ce882af3da0a271fb96d952a4216d406d4233"
CONTACT_CONTROL = "b185677f5ae1cc2b8de9bbbe4782ebaedc6cbf94e65f13db35ddbcbe93de7324"
WEB_CONTROL = "a00aa15c649a2e0075fb04627d4945d78475ffbfbd3a51f2058aeb2db815c3cf"
KNUCKLE_CONTROL = "f83d38bb67c654f83518510d727a0e13a3bc2806a3fcdb8408a654cc129769b5"


def read_hand(side, path=None, shading=False, chart=False):
    name = SIDES[side]
    if path is None:
        path = HERE / ("voran_" + name + "_fit.obj")
    lines = path.read_text(encoding="ascii").splitlines()
    require(lines[0] == "# SPDX-License-Identifier: CC0-1.0", "license")
    require("# survivor.glb " + guide.GLB in lines, "survivor identity")
    require("# voran_guide.obj " + guide.digest(HERE / guide.ASSEMBLY) in lines, "stale guide")
    require("o VORAN_" + name.title() in lines, "wrong hand")
    xyz, normals, faces = [], [], []
    coords = []
    slots = {}
    for line in lines:
        if line.startswith(("#", "o ")):
            continue
        kind, *data = line.split()
        if kind == "v":
            xyz.append(list(map(float, data)))
        elif kind == "vn":
            normals.append(list(map(float, data)))
        elif kind == "vt":
            require(len(data) == 2, "web coordinate")
            coords.append(list(map(float, data)))
        else:
            require(kind == "f" and len(data) == 3, "unexpected OBJ record")
            corners = [pair.split("/") for pair in data]
            for i, t, j in corners:
                require(i == j, "split normal")
                if coords:
                    vertex, slot = int(i) - 1, int(t) - 1
                    require(0 <= slot < len(coords) and slots.setdefault(vertex, slot) == slot,
                            "missing or split web coordinate")
                else:
                    require(not t, "missing chart")
            faces.append([int(i) - 1 for i, _, _ in corners])
    xyz, normals, faces = map(np.array, (xyz, normals, faces))
    require(xyz.shape == (2926, 6) and np.isfinite(xyz).all(), "welded positions")
    require(normals.shape == (2926, 3) and
            np.max(abs(np.linalg.norm(normals, axis=1) - 1.)) < 1e-6, "normals")
    require(np.all(xyz[:, 3:4] == xyz[:, 4:]) and
            .29 <= xyz[:, 3].min() <= xyz[:, 3].max() <= 1., "accessibility")
    require(faces.shape == (5848, 3) and
            np.array_equal(np.unique(faces), np.arange(len(xyz))), "face chart")
    # Each edge must be shared, with opposite winding on the two adjacent faces.
    edges = np.stack((faces, np.roll(faces, -1, 1)), axis=2).reshape(-1, 2)
    require(len(np.unique(edges, axis=0)) == len(edges), "duplicate directed edge")
    keys, counts = np.unique(np.sort(edges, axis=1), axis=0, return_counts=True)
    require(len(keys) == 8772 and (counts == 2).all(), "open or non-manifold edge")
    basis, origin = guide.mount(side)
    points = xyz[:, :3] * 1000. @ basis.T + origin
    a, b, c = points[faces].transpose(1, 0, 2)
    area = np.cross(b - a, c - a)
    require(np.min(np.linalg.norm(area, axis=1)) > .01, "collapsed triangle")
    require(np.sum(a * area) > 0., "inward winding")
    triangles = points[faces]
    require(not clearance.crossings(triangles, triangles).size, name + " self-intersection")
    print(name, len(points), "positions,", len(faces), "triangles, closed and outward")
    if chart:
        require(len(slots) == len(points) and np.isfinite(coords).all(), "incomplete web chart")
        return points, faces, np.array([coords[slots[i]] for i in range(len(points))])
    if shading:
        return points, faces, normals, xyz[:, 3]
    return points, faces


def compare_skin(control, result=None):
    """Require the complete level surface, including faces hidden by the slide."""
    require(guide.digest(control) == SKIN_CONTROL, "wrong level mesh")
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    old, indices, before, occlusion = read_hand(1, control, True)
    points, faces, current, updated = read_hand(1, result, shading=True)
    require(np.array_equal(indices, faces) and np.array_equal(old, points), "level grip moved")
    require(np.min(np.sum(before * current, axis=1)) > .85, "excessive normal rotation")
    edges = np.stack((faces, np.roll(faces, -1, 1)), axis=2).reshape(-1, 2)
    a, b = edges[edges[:, 0] < edges[:, 1]].T
    x, y, z = points.T
    for label, region in (
            ("slide", (z > -4.) & (z < 57.) & (y > 8.) & (x > 12.) & (x < 34.)),
            ("thumb heel", (z > 65.) & (z < 102.) & (y > 7.) & (x < 6.))):
        use = region[a] & region[b]
        i, j = a[use], b[use]
        def turns(n):
            cosine = np.sum(n[i] * n[j], axis=1)
            return np.percentile(np.degrees(np.arccos(np.clip(cosine, -1., 1.))), [95, 100])
        first, last = turns(before), turns(current)
        print(label, len(i), "edges, normal turn p95 / max degrees", first.round(2), last.round(2))
        require((last < first).all(), "rough transition at " + label)
        require(np.percentile(abs(updated[i] - updated[j]), 95) <
                np.percentile(abs(occlusion[i] - occlusion[j]), 95), "abrupt shadow at " + label)
    print("Level grip preserved at all", len(points), "welded positions")


def index_shape(points, finger):
    """Same .409 and .704 joint stations as the F267 hand chart."""
    joints = np.stack([points[finger[k]].mean(0) for k in (0, 6, 14, -1)])
    links = np.diff(joints, axis=0)
    lengths = np.linalg.norm(links, axis=1)
    directions = links / lengths[:, None]
    bend = np.degrees(np.arccos(np.clip(clearance.dot(directions[1:], directions[:-1]), -1., 1.)))
    return lengths, bend


def straight_index(points, original, finger):
    lengths, bend = index_shape(points, finger)
    print("Right index lengths mm", lengths.round(3), "bends in degrees", bend.round(3))
    require(np.max(bend) < 1., "right index still curled")
    # The complete distal section, including the nail, moves as one piece.
    pad = np.concatenate(finger[14:])
    def distances(p):
        return np.linalg.norm(p[pad, None] - p[pad], axis=2)
    require(np.max(abs(distances(points) - distances(original))) < .00001, "index tip strain")
    parts = fit.weapon("voran")
    require(points[pad, 0].min() > parts["Body"][:, :, 0].max(), "pad crosses frame plane")
    _, _, gap, _, _ = clearance.nearest(points[pad], parts["Body"], 1.)
    require(gap.size and .05 < gap.min() < .5, "index pad off the frame")
    print("Index pad to body, nearest vertex in mm", round(float(gap.min()), 3))


def anatomy(side, hand, guides):
    points, faces = hand
    source = guide.data(side)
    rings = source["r"]
    original = source["p"]
    index = np.unique(source["f"])
    require(np.array_equal(index[faces[:, ::-1]], source["f"]), "changed triangle layout")
    current = original.copy()
    current[index] = points
    motion = np.linalg.norm(current - original, axis=1)
    for digit, first in enumerate((0, 2, 0, 0) if side else (0, 0, 0, 0)):
        if side and digit == 0:
            straight_index(current, original, rings[0])
            continue
        require(motion[np.concatenate(rings[digit][first:])].max() < .00001, "moved finger")
    if side:
        require(motion[np.concatenate(rings[1][:2])].max() <= 2., "middle knuckle")
    # Compare every distance in the rigid terminal pad, including the nail.
    tip = np.concatenate(rings[4][9:])
    def distances(p):
        return np.linalg.norm(p[tip, None] - p[tip], axis=2)
    require(np.max(abs(distances(current) - distances(original))) < .00001, "distal strain")
    axis = fit._centers(current, rings)[4][[0, 3, 7, 15]]
    lengths = np.linalg.norm(np.diff(axis, axis=0), axis=1)
    target = guides["Axis_Thumb"][0]
    require(np.max(abs(lengths - np.linalg.norm(np.diff(target, axis=0), axis=1))) < .00001,
            "thumb link lengths")
    error = np.linalg.norm(axis - target, axis=1)
    require(max(error) < 4.5 and error[-1] < 3.5, "thumb stations")
    # Compare signed area along each original face normal.
    def normals(p):
        a, b, c = p[source["f"]].transpose(1, 0, 2)
        return np.cross(b - a, c - a)
    require((clearance.dot(normals(current), normals(original)) > 0.).all(), "inverted face")
    print(SIDES[side], "thumb lengths mm", lengths.round(3), "guide offsets mm", error.round(3))
    return np.isin(index[faces], np.concatenate([
        rings[4][9][[11, 12, 13]], rings[4][10][[11, 12, 13]], rings[4][11][[12, 13]]]))


def project(points):
    return fit.project(guide.CAL, points)


def measure_web(curve, triangles, label):
    indices, _, gaps, _, _ = clearance.nearest(curve, triangles, 25.)
    require(len(indices) == len(curve) == 97, "missing web guide sample")
    stats = np.percentile(gaps, [50, 95, 100])
    print(label, "right web median / p95 / max mm", stats.round(3))
    return stats


def compare_web(hands, control, curve, full_check):
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT,
            "web comparison requires the original fitted support hand")
    require(guide.digest(control) == WEB_CONTROL, "wrong right web control")
    original, indices = read_hand(1, control)
    points, faces = hands[1]
    require(np.array_equal(indices, faces), "web topology changed")
    if full_check:
        src = guide.data(1)
        delta = np.zeros_like(src["p"])
        delta[np.unique(src["f"])] = points - original
        rings = src["r"]
        fixed = [*rings[4][3:], *rings[0][14:], *rings[1], *rings[2], *rings[3]]
        require(not delta[np.concatenate(fixed)].any(), "web edit moved fingers or thumb pad")
        require(np.linalg.norm(delta[rings[4][0]].mean(0)) < .00001, "thumb root moved")
    old = original[indices]
    previous = measure_web(curve, old, "Previous")
    current = measure_web(curve, points[faces], "Current")
    require(np.all(current[1:] < previous[1:]), "right web guide regression")
    return old


def outer_turn(triangles):
    """Maximum change between adjacent 3 px chords on the visible outer edge."""
    # Pistol and support hand are to the left of this contour. The forearm
    # near the lens cannot contribute to this strip. Exclude it before
    # finding the rightmost intersection at each quarter-pixel height.
    points = project(triangles)
    a = points.reshape(-1, 3)
    b = np.roll(points, -1, axis=1).reshape(-1, 3)
    keep = ((a[:, 2] > 55.) & (b[:, 2] > 55.) &
            (np.maximum(a[:, 0], b[:, 0]) >= 1190.) &
            (np.maximum(a[:, 1], b[:, 1]) > 600.) &
            (np.minimum(a[:, 1], b[:, 1]) < 746.) & (a[:, 1] != b[:, 1]))
    a, b = a[keep], b[keep]
    rows = np.arange(600., 746., .25)
    t = (rows[:, None] - a[:, 1]) / (b[:, 1] - a[:, 1])
    u = a[:, 0] + t * (b[:, 0] - a[:, 0])
    edge = np.where((t >= 0.) & (t <= 1.), u, -np.inf).max(axis=1)
    require(np.isfinite(edge).all(), "missing outer knuckle")
    slope = np.arctan((edge[12:] - edge[:-12]) / 3.)
    return np.degrees(abs(slope[12:] - slope[:-12])).max()


def compare_knuckle(hands, control, full_check):
    require(guide.digest(control) == KNUCKLE_CONTROL, "wrong knuckle control")
    original, indices = read_hand(1, control)
    points, faces = hands[1]
    require(np.array_equal(indices, faces), "knuckle topology changed")
    if full_check:
        src = guide.data(1)
        delta = np.zeros_like(src["p"])
        delta[np.unique(src["f"])] = points - original
        rings = src["r"]
        fixed = [*rings[0][2:], *rings[1], *rings[2], *rings[3], *rings[4]]
        require(not delta[np.concatenate(fixed)].any(), "grip or thumb changed")
    old, new = original[indices], points[faces]
    before, after = outer_turn(old), outer_turn(new)
    print("Outer knuckle maximum turn in degrees, previous / current", round(before, 2), round(after, 2))
    require(after < before, "angular knuckle contour")
    return old


def upper_profile(triangles, low, high, width):
    """Right orthographic upper contour in pistol mm, sampled at 1/8 mm."""
    a = triangles.reshape(-1, 3)
    b = np.roll(triangles, -1, axis=1).reshape(-1, 3)
    # Use one copy of each non-transverse edge. At the index, exclude
    # the far thumb behind the slide. The wrist is visible at full width.
    use = (a[:, 2] < b[:, 2]) & (np.maximum(a[:, 1], b[:, 1]) > 8.)
    a, b = a[use], b[use]
    z = np.arange(low, high, .125)
    t = (z[:, None] - a[:, 2]) / (b[:, 2] - a[:, 2])
    x = a[:, 0] + t * (b[:, 0] - a[:, 0])
    y = a[:, 1] + t * (b[:, 1] - a[:, 1])
    edge = np.where((t >= 0.) & (t <= 1.) & (x >= width), y, -np.inf).max(axis=1)
    require(np.isfinite(edge).all(), "missing upper right silhouette")
    return edge


def side_turns(triangles):
    turns = []
    for low, high, width in ((-11., 27., 12.), (48., 106., -np.inf)):
        edge = upper_profile(triangles, low, high, width)
        # Turn between consecutive two-millimetre chords.
        slope = np.arctan((edge[16:] - edge[:-16]) / 2.)
        turns.append(np.degrees(abs(slope[16:] - slope[:-16])).max())
    return np.array(turns)


def compare_side(hands, control, full_check):
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    require(guide.digest(control) == SIDE_CONTROL, "wrong right profile control")
    original, indices = read_hand(1, control)
    points, faces = hands[1]
    require(np.array_equal(indices, faces), "profile topology changed")
    if full_check:
        src = guide.data(1)
        ids = np.unique(src["f"])
        delta = np.zeros_like(src["p"])
        delta[ids] = points - original
        rings = src["r"]
        finger = rings[0]
        fixed = [finger[2], *finger[8:], *rings[1], *rings[2], *rings[3], *rings[4]]
        require(not delta[np.concatenate(fixed)].any(), "grip or thumb changed")
        # Only the back of the proximal index may round into the knuckle.
        # Preserve its cross-section centres and the underside at the prop.
        previous = src["p"].copy()
        previous[ids] = original
        for row in finger[3:8]:
            require(np.linalg.norm(delta[row].mean(0)) < .00001, "moved index centre")
            require(np.linalg.norm(delta[row], axis=1).max() < 2.25, "index drift")
            require(not delta[row[previous[row, 1] <= 12.]].any(), "moved lower index")
        for row in finger[:2]:
            require(np.linalg.norm(delta[row].mean(0)) < .4, "moved knuckle centre")
    before, after = side_turns(original[indices]), side_turns(points[faces])
    print("Side turns in degrees (index, wrist), previous / current", before.round(2), after.round(2))
    require((after < before).all() and (after < 12.).all(), "angular right profile")
    return original, indices


def compare_index(hands, control, full_check):
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    require(guide.digest(control) == INDEX_CONTROL, "wrong bent index control")
    old, indices = read_hand(1, control)
    now, faces = hands[1]
    require(np.array_equal(indices, faces), "index topology changed")
    before, after = side_turns(old[indices]), side_turns(now[faces])
    require((after <= before + .01).all(), "knuckle or wrist step returned")
    if full_check:
        src = guide.data(1)
        ids = np.unique(src["f"])
        finger = [np.searchsorted(ids, row) for row in src["r"][0]]
        keep = np.ones(len(now), bool)
        keep[np.concatenate(finger[3:])] = False
        require(np.array_equal(old[keep], now[keep]), "changed hand outside right index")
        previous, bend = index_shape(old, finger)
        current, _ = index_shape(now, finger)
        print("Previous index bends in degrees", bend.round(3))
        require(np.max(abs(previous - current)) < .00001, "index link length changed")
    return old, indices


def compare_shape(hands, control, full_check):
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    require(guide.digest(control) == SHAPE_CONTROL, "wrong straight index control")
    old, indices = read_hand(1, control)
    now, faces = hands[1]
    require(np.array_equal(indices, faces), "index topology changed")

    def rises(p):
        # Walk from wrist to tip. Measure how far each crest rises from
        # the lowest preceding point in that part of the silhouette.
        result = []
        for lo, hi in ((-10., 36.), (-52., -16.)):
            edge = upper_profile(p[faces], lo, hi, 12.)[::-1]
            result.append((edge - np.minimum.accumulate(edge)).max())
        return np.array(result)

    before, after = rises(old), rises(now)
    print("Index profile rises in mm (root, distal), previous / current", before.round(3), after.round(3))
    require((after < before).all() and (after < .20).all(), "raised index contour")
    # A level but oversized knuckle also passes the rise test. Measure the
    # entire top edge in the marked region, relative to the pistol frame.
    high = upper_profile(old[indices], -12., 15., 12.)
    low = upper_profile(now[faces], -12., 15., 12.)
    print("Index base height mm, previous / current", round(high.max(), 3), round(low.max(), 3))
    require(low.max() < 18. and (high - low).max() > 10., "excess volume above index")
    require((side_turns(now[faces]) <= side_turns(old[faces]) + .01).all(), "knuckle or wrist step")
    if full_check:
        src = guide.data(1)
        ids = np.unique(src["f"])
        finger = [np.searchsorted(ids, row) for row in src["r"][0]]
        keep = np.ones(len(now), bool)
        keep[np.concatenate(finger)] = False
        # Include the dorsal transition to the slide, excluding the thumb.
        keep[np.searchsorted(ids, [827, 828, 829, 866, 867, 868, 869, 906, 907, 908, 909, 910])] = False
        require(np.array_equal(old[keep], now[keep]), "changed hand outside index and root")
        previous, _ = index_shape(old, finger)
        current, _ = index_shape(now, finger)
        require(np.max(abs(previous - current)) < .00001, "index link length changed")
        drop = np.array([(old[row, 1] - now[row, 1]).mean() for row in
                         (finger[0], finger[6], finger[14], finger[-1])])
        print("Index drop in mm (base, PIP, DIP, tip)", drop.round(3))
        require((drop > 0.).all() and (np.diff(drop) > 0.).all() and 3. < drop[-1] < 5.,
                "expected a lower index with a slight downward rotation")
    return old, indices


def compare_back(hands, control, full_check, level):
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    require(guide.digest(control) == (LEVEL_CONTROL if level else BACK_CONTROL), "wrong hand control")
    old, indices = read_hand(1, control)
    now, faces = hands[1]
    require(np.array_equal(indices, faces), "back of hand topology changed")
    # The thumb is visible beyond the rear of the slide. Include the
    # full width of the hand there, and only the near side at the index.
    before = upper_profile(old[faces], 37., 87., -np.inf)
    after = upper_profile(now[faces], 37., 87., -np.inf)
    base = upper_profile(now[faces], -12., 15., 12.).max()
    print("Hand height mm, previous / current / index", np.round([before.max(), after.max(), base], 3))
    require(after.max() < before.max() - 4. and base < 18., "raised hand profile")
    require((side_turns(now[faces]) <= side_turns(old[faces]) + .01).all(), "knuckle or wrist step")
    if level:
        require(abs(after - base).max() < 1., "back of hand not level with index")
    if full_check:
        src = guide.data(1)
        ids = np.unique(src["f"])
        rings = src["r"]
        allowed = np.concatenate(rings[4][:9])
        if level:
            allowed = np.r_[allowed, 520:911]
        else:
            allowed = np.r_[allowed, np.concatenate(rings[0][1:6]), 636, 676, 712, 713, 749,
                            750, 786, 787, 788, 826, 827, 828, 866, 867, 868, 906, 907, 908]
        moved = ids[np.any(old != now, axis=1)]
        require(np.isin(moved, allowed).all(), "moved a vertex outside the web and back of hand")
        if level:
            require(not np.isin(moved, np.concatenate(rings[0])).any(), "moved the index")
        print("Changed welded positions", len(moved))
    return old, indices


def measure(pair, pistol, guides, nail_masks=None, reference=None, control=None, knuckle=None,
            profile=None, lowered=False):
    n = len(pair[0])
    view = project(np.vstack([*pair, pistol]))
    face, _ = clearance.raster(view)
    left = (face >= 0) & (face < n)
    right = (face >= n) & (face < 2 * n)
    if profile is not None:
        points, indices = profile
        prior, _ = clearance.raster(project(np.vstack([pair[0], points[indices], pistol])))
        changed_left = np.count_nonzero(((prior >= 0) & (prior < n)) != left)
        changed_right = np.count_nonzero(((prior >= n) & (prior < 2 * n)) != right)
        print("First-person mask changes in pixels, left / right", changed_left, changed_right)
        if lowered:
            # Removing the raised section exposes the edge of the slide.
            diff = ((prior >= n) & (prior < 2 * n)) != right
            require(changed_left == 0 and changed_right == diff[575:676, 1180:1260].sum()
                    and changed_right < 500, "change outside index base")
        else:
            require(changed_left == changed_right == 0, "side edit changed first-person grip")
    for side, label, name, first, reverse in (
            (0, "support", "Edge_Profile", 580, False),
            (1, "overlap", "Seam_Overlap", 600, False),
            (1, "primary", "Edge_Profile", 610, True)):
        mask = right if side else left
        path = project(guides[side][name][0])
        path = path[path[:, 1].argmin():]
        rows = np.arange(first, len(face))
        goal = np.interp(rows + .5, path[:, 1], path[:, 0])
        require(mask[rows].any(axis=1).all(), "missing " + label + " edge")
        edge = mask.shape[1] - mask[rows, ::-1].argmax(1) if reverse else mask[rows].argmax(1)
        error = np.percentile(abs(edge - goal), [50, 95, 100])
        print(label, "median / p95 / max px", error.round(2))
        require(error[1] < 4., "outline drift on " + label)
    if nail_masks is not None:
        for i, mask in enumerate(nail_masks):
            pixels, center = clearance.nail_pixels(view[i*n:(i+1)*n], mask, face - i*n)
            require(pixels > 375, "obscured " + SIDES[i] + " thumbnail")
            print(SIDES[i], "visible nail chart pixels", pixels, "center", center.round(2))
    if reference:
        require(guide.digest(reference) == guide.REF, "wrong reference")
        target = clearance.voran_mask(reference)
        def iou(mask):
            return 100 * (mask & target).sum() / (mask | target).sum()
        if nail_masks is not None:
            base = [d["p"][d["f"]] for d in map(guide.data, (0, 1))]
            old, _ = clearance.raster(project(np.vstack([*base, pistol])))
            print("F267 source hand mask IoU %.3f%%" % iou((old >= 0) & (old < 2*n)))
        print("Fitted hand mask IoU %.3f%%" % iou(left | right))
        require(iou(left | right) >= 98., "hand silhouette regression")
        if knuckle is not None:
            prior, _ = clearance.raster(project(np.vstack([pair[0], knuckle, pistol])))
            previous = (prior >= n) & (prior < 2 * n)
            # Keep the inside edge and the web beside the slide in place.
            area = np.s_[600:746, 1200:1290]
            changes = previous != right
            require(changes.sum() == changes[area].sum(), "knuckle edit changed another edge")
            before = np.count_nonzero(previous[area] != target[area])
            after = np.count_nonzero(right[area] != target[area])
            print("Outer knuckle mask error in pixels, previous / current", before, after)
            require(after < before, "knuckle silhouette regression")
        if control is not None:
            old, _ = clearance.raster(project(np.vstack([pair[0], control, pistol])))
            old_right = (old >= n) & (old < 2 * n)
            require(np.array_equal(old_right[600:].argmax(1), right[600:].argmax(1)),
                    "web change shifted the palm overlap")
            # Fixed native-pixel region around the web and the rear of the slide.
            area = np.s_[567:661, 1124:1232]
            def web_error(ids, label):
                mask = (ids[area] >= n) & (ids[area] < 2 * n)
                goal = target[area]
                mismatch = np.count_nonzero(mask != goal)
                ratio = 100 * (mask & goal).sum() / (mask | goal).sum()
                print(label, "web mask error", mismatch, "px, IoU %.3f%%" % ratio)
                return mismatch
            previous = web_error(old, "Previous")
            current = web_error(face, "Current")
            require(current < previous, "web silhouette regression")
            require(iou(left | right) >= iou((old >= 0) & (old < 2*n)), "pair regression")


def check_web_chart(points, faces, uv, result=None):
    """Compare equal surface steps in two perpendicular directions on each triangle."""
    x, y, z = points.T
    edge = x + .435 * (z - 64.) + .87 * (16. - y)
    turn = fit._smooth(-9., 20., edge)
    # Previous shader evaluated locally at the same vertices as the unfolded chart.
    prior = np.column_stack((x + .19 * (z - 64.) - 1.22 * turn * (y - 16.),
                             .88 * (z - 64.) - .41 * x - (1.24 - 1.09 * turn) * (y - 16.)))
    p = points[faces]
    u, v = (p[:, 1:] - p[:, :1]).transpose(1, 0, 2)
    def directions(rows):
        return rows / np.linalg.norm(rows, axis=1, keepdims=True)
    normal = directions(np.cross(u, v))
    view = directions(np.array(guide.CAL[0]) - p.mean(1))
    # Fix the test region in pistol space, independent of texture coordinates.
    cx, cy, cz = p.mean(1).T
    region = ((cx > -31.) & (cx < 14.) & (cz > 40.) & (cz < 92.) & (cy > 7.)
              & (normal[:, 1] > .1) & (clearance.dot(normal, view) > .07))
    require(region.sum() > 40, "missing web surface")
    basis = np.stack((directions(u), np.cross(directions(u), normal)), axis=1)
    to_local = (p[:, 1:] - p[:, :1]) @ basis.transpose(0, 2, 1)
    def distortion(coords):
        patch = coords[faces[region]]
        grad = np.linalg.inv(to_local[region]) @ (patch[:, 1:] - patch[:, :1])
        scale = np.linalg.svd(grad, compute_uv=False)
        return np.percentile(scale[:, 0] / np.maximum(scale[:, 1], 1e-8), [50, 95, 100]), grad
    before, _ = distortion(prior)
    after, gradient = distortion(uv)
    print("Web directional scale ratio on", region.sum(), "faces, median / p95 / max",
          before.round(3), "to", after.round(3))
    require((np.linalg.det(gradient) > 0.).all(), "folded web chart")
    require(after[1] < 1.4 and after[1] < before[1], "stretched web chart")
    result = result or HERE / "voran_right_fit.obj"
    file = result.with_name("voran_web_guide.obj")
    require(guide.digest(result) in file.read_text("ascii"), "stale web guides")
    left, right = guide.parse(file)
    require(not left and len(right) == 10, "web guide count")
    # Isolines of the fitted chart, in millimetres. Validate even the middle
    # of each segment so a straight shortcut through the web cannot pass.
    grid = {"Web_Thumb": (0, -22.), "Web_Root": (0, -9.), "Web_Bridge": (0, 4.),
            "Web_Shoulder": (0, 16.), "Web_Rear": (1, -14.), "Web_Palm": (1, -2.),
            "Web_Heel": (1, 10.), "Web_Wrist": (1, 22.)}
    require(set(right) == set(grid) | {"Web_Slide", "Web_Contact"}, "web guide names")
    rotation, origin = guide.mount(1)
    for name, (path, loop) in right.items():
        require(name.startswith("Web_") and not loop, "invalid surface curve")
        path = path @ rotation.T + origin
        if name != "Web_Slide":
            path = np.vstack((path, .5 * (path[:-1] + path[1:])))
        mapped, triangle, gap, _, weights = clearance.nearest(path, p, .1)
        require(len(mapped) == len(path) and gap.max() < .001, name + " off surface")
        if name in grid:
            axis, goal = grid[name]
            coord = np.sum(weights * uv[faces[triangle], axis], axis=1)
            require(abs(coord - goal).max() < .001, name + " no longer follows the skin chart")


def visible_patch(points, faces, camera_ids):
    """Sample the visible web, including the underside of the thumb fold."""
    # Use the same spatial falloff as the shader. Ignore slivers below four native pixels.
    x, y, z = points.T
    edge = x + .435 * (z - 64.) + .87 * (16. - y)
    side = fit._smooth(-16., 4., x)
    thumb = fit._smooth(24., 38., z) * fit._smooth(-42., -30., x)
    weight = (fit._smooth(-2., 12., y + .15 * (z - 52.))
              * (1. - fit._smooth(89., 120., z)) * (1. - fit._smooth(11., 21., edge))
              * (thumb * (1. - side) + fit._smooth(-15., 2., z) * side))
    visible = camera_ids[(camera_ids >= 0) & (camera_ids < len(faces))]
    counts = np.bincount(visible, minlength=len(faces))
    return (weight[faces].mean(1) > .10) & (counts >= 4)


def web_stretch(points, uv, faces):
    """Singular values of the map from the tangent plane to the local skin coordinates."""
    a, b, c = points[faces].transpose(1, 0, 2)
    u, v = b - a, c - a
    length = np.linalg.norm(u, axis=1)
    local = np.zeros((len(a), 2, 2))
    local[:, 0, 0] = length
    local[:, 1, 0] = clearance.dot(u, v) / length
    local[:, 1, 1] = -np.linalg.norm(np.cross(u, v), axis=1) / length
    tex = uv[faces]
    grad = np.linalg.inv(local) @ (tex[:, 1:] - tex[:, :1])
    s = np.linalg.svd(grad, compute_uv=False)
    return (np.percentile(s[:, 0] / np.maximum(s[:, 1], 1e-8), [50, 95, 100]),
            int(np.count_nonzero(np.linalg.det(grad) <= 0.)))


def compare_contact(control, pistol, support, reference):
    require(guide.digest(control) == CONTACT_CONTROL, "wrong rear frame control")
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    old, indices, last = read_hand(1, control, chart=True)
    points, faces, uv = read_hand(1, chart=True)
    require(np.array_equal(indices, faces), "contact topology changed")
    for low, high, width in ((-60., 35., 12.), (35., 106., -np.inf)):
        difference = abs(upper_profile(points[faces], low, high, width)
                         - upper_profile(old[faces], low, high, width))
        require(difference.max() < .001, "changed upper contour at the contact")
    check_web_chart(points, faces, uv)
    layouts = [np.vstack([p[faces], support, pistol]) for p in (old, points)]
    # Orthographic crop of the rear lip in 1/8 mm cells, viewed from the right.
    sides = []
    for p in layouts:
        view = np.stack([390. - p[:, :, 2] * 8., 305. - p[:, :, 1] * 8., 600. - p[:, :, 0]], axis=-1)
        with np.errstate(invalid="ignore"):
            image = clearance.raster(view, 340, 270)[0]
        sides.append((image >= 0) & (image < len(faces)))
    require(np.array_equal(*sides), "right side contact silhouette changed")
    prior, current = [clearance.raster(project(p))[0] for p in layouts]
    shared = visible_patch(old, faces, prior) & visible_patch(points, faces, current)
    require(shared.sum() >= 250, "missing visible web samples")
    before, flipped = web_stretch(old, last, faces[shared])
    after, inverted = web_stretch(points, uv, faces[shared])
    print("Matched visible web triangles", shared.sum(), "median / p95 / max",
          before.round(3), after.round(3), "folded", flipped, inverted)
    require((after < before).all() and after[2] < 1.6 and inverted == 0, "web distortion regression")
    if reference:
        require(guide.digest(reference) == guide.REF, "wrong reference")
        target = clearance.voran_mask(reference)
        right, now = [(a >= 0) & (a < len(faces)) for a in (prior, current)]
        require(np.array_equal(right[600:].argmax(1), now[600:].argmax(1)), "changed palm overlap")
        rear = np.s_[620:655, 1090:1198]
        error = [np.count_nonzero(m[rear] != target[rear]) for m in (right, now)]
        filled = (prior >= 2 * len(faces)) & now & target
        print("Rear error in pixels", *error, "previously exposed prop covered", filled.sum(),
              "inside rear window", filled[rear].sum())
        require(error[1] < error[0] and filled[rear].any(), "no additional rear coverage")
    return old, indices


def compare_rear(control, pistol, support, reference, result=None):
    require(guide.digest(control) == REAR_CONTROL, "wrong thumb skin control")
    require(guide.digest(HERE / "voran_left_fit.obj") == SUPPORT, "changed support surface")
    old, indices = read_hand(1, control)
    points, faces, uv = read_hand(1, result, chart=True)
    require(np.array_equal(indices, faces), "web topology changed")
    for low, high, width in ((-60., 35., 12.), (35., 106., -np.inf)):
        before = upper_profile(old[faces], low, high, width)
        after = upper_profile(points[faces], low, high, width)
        require(abs(after - before).max() < .001, "changed upper right profile")
    check_web_chart(points, faces, uv, result)
    if reference:
        require(guide.digest(reference) == guide.REF, "wrong reference")
        target = clearance.voran_mask(reference)
        prior, current = [clearance.raster(project(np.vstack([p[faces], support, pistol])))[0]
                          for p in (old, points)]
        right, now = [(a >= 0) & (a < len(faces)) for a in (prior, current)]
        require(np.array_equal(right[600:].argmax(1), now[600:].argmax(1)), "changed overlap")
        for label, area in (("Slide", np.s_[575:636, 1180:1250]), ("Rear", np.s_[620:655, 1090:1198])):
            errors = [np.count_nonzero(m[area] != target[area]) for m in (right, now)]
            print(label, "mismatched pixels", *errors)
            require(errors[1] < errors[0], label + " silhouette regression")
        covered = (prior >= 2 * len(faces)) & now & target
        print("Previously exposed prop pixels now covered", covered.sum())
        require(covered.sum() > 0, "no additional frame coverage")
    return old, indices


def check(geometry_only, reference, web_control=None, knuckle_control=None, side_control=None,
          index_control=None, shape_control=None, dorsum_control=None, level_control=None, rear_control=None,
          contact_control=None):
    require(guide.digest(HERE / "clyoan/voran.glb") == guide.PISTOL, "wrong pistol")
    if not geometry_only:
        require(guide.digest(guide.CURRENT) == guide.GLB, "wrong fitted survivor")
    guides = guide.parse(guide.ASSEMBLY)
    pistol = np.concatenate(list(fit.weapon("voran").values()))
    hands = list(map(read_hand, (0, 1)))
    pair = [p[f] for p, f in hands]
    require(not clearance.crossings(*pair).size, "hands cross")
    for side, triangles in enumerate(pair):
        require(not clearance.crossings(triangles, pistol).size, SIDES[side] + " crosses pistol")
        wall = guides[side]["Nail_Thumb"][0]
        ids, _, gap, _, _ = clearance.nearest(wall, triangles, 3.)
        require(len(ids) == len(wall), "thumbnail guide misses pad")
        print(SIDES[side], "max nail guide to surface mm", round(float(gap.max()), 3))
    masks = None if geometry_only else [
        anatomy(i, hand, guides[i]) for i, hand in enumerate(hands)]
    if contact_control:
        previous = compare_contact(contact_control, pistol, pair[0], reference)
        measure(pair, pistol, guides, masks, reference)
        hands = [hands[0], previous]
        pair = [pair[0], previous[0][previous[1]]]
        masks = None
    if rear_control:
        previous = compare_rear(rear_control, pistol, pair[0], reference, contact_control)
        measure(pair, pistol, guides, masks, reference)
        hands = [hands[0], previous]
        pair = [pair[0], previous[0][previous[1]]]
        masks = None
    for path, level in ((level_control, True), (dorsum_control, False)):
        if path is None:
            continue
        print("Level grip" if level else "Back of hand")
        previous = compare_back(hands, path, not geometry_only, level)
        measure(pair, pistol, guides, masks, reference)
        hands = [hands[0], previous]
        pair = [pair[0], previous[0][previous[1]]]
        masks = None
    straight = compare_shape(hands, shape_control, not geometry_only) if shape_control is not None else None
    prior = hands if straight is None else [hands[0], straight]
    bent = None
    if index_control is not None:
        bent = compare_index(prior, index_control, not geometry_only)
        prior = [hands[0], bent]
    control = None
    if web_control is not None:
        control = compare_web(prior, web_control, guides[1]["Edge_Web"][0], not geometry_only)
    profile = None
    if side_control is not None:
        profile = compare_side(prior, side_control, not geometry_only)
    knuckle = None
    if knuckle_control is not None:
        # Check each edit against its own input. The first knuckle pass
        # kept every index vertex from section 2 onward fixed.
        rounded = prior if profile is None else [hands[0], profile]
        knuckle = compare_knuckle(rounded, knuckle_control, not geometry_only)
    if straight is not None:
        if any(c is not None for c in (control, knuckle, bent, profile)):
            print("Earlier passes through straight index")
            measure([pair[0], straight[0][straight[1]]], pistol, guides, None, reference,
                    control, knuckle, bent or profile)
        print("Lowered index")
        measure(pair, pistol, guides, masks, reference, profile=straight, lowered=True)
    else:
        measure(pair, pistol, guides, masks, reference, control, knuckle, bent or profile)
    print("VORAN static pair passed")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--geometry-only", action="store_true", help="Run without the survivor.")
    parser.add_argument("--reference", type=Path, help="Original 1672 by 941 pistol reference.")
    parser.add_argument("--web-control", type=Path, help="Original fitted right OBJ from the timing receipt.")
    parser.add_argument("--knuckle-control", type=Path, help="Right OBJ after the web pass and before rounding.")
    parser.add_argument("--side-control", type=Path, help="Rounded right OBJ before smoothing the profile.")
    parser.add_argument("--index-control", type=Path, help="Smooth right OBJ before extending the index.")
    parser.add_argument("--shape-control", type=Path, help="Straight index OBJ before lowering and tapering.")
    parser.add_argument("--dorsum-control", type=Path, help="Lowered index before adjusting the web.")
    parser.add_argument("--level-control", type=Path, help="Right hand before matching the index height.")
    parser.add_argument("--skin-control", type=Path, help="Level right OBJ before the thumb skin correction.")
    parser.add_argument("--rear-control", type=Path, help="Thumb skin OBJ before fitting the rear frame.")
    parser.add_argument("--contact-control", type=Path, help="First fitted web with its matching guide OBJ.")
    args = parser.parse_args()
    if args.skin_control:
        compare_skin(args.skin_control, args.rear_control)
    check(args.geometry_only, args.reference, args.web_control, args.knuckle_control, args.side_control,
          args.index_control, args.shape_control, args.dorsum_control, args.level_control, args.rear_control,
          args.contact_control)
