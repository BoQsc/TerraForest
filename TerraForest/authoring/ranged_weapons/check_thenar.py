# SPDX-License-Identifier: 0BSD
"""Check the two static left surfaces and the six narrower 3D curves.

No render, write or reference image. All calculations are in millimetres.
Use -B and a Python with NumPy. Godot checks the actual uploaded mesh.
"""
import argparse
import ast
import csv
import hashlib

import numpy as np

from guide_distance import read_obj
from static_clearance import _constant, crossings, nearest
from static_fit import CURRENT, HERE, project, weapon, wrist


def require(condition, reason):
    if not condition:
        raise ValueError(reason)


def surface():
    path = HERE / 'korven_palm.obj'
    data = path.read_bytes()
    rows = data.decode('ascii').splitlines()
    points = 1000 * np.array([s.split()[1:4] for s in rows if s.startswith('v ')], float)
    triangles = np.array([[int(v.partition('/')[0])-1 for v in s.split()[1:]]
                          for s in rows if s.startswith('f ')], dtype=int)
    require(points.shape == (10771, 3) and np.isfinite(points).all(), 'vertex count or coordinates')
    require(triangles.shape == (21538, 3) and triangles.min() == 0
            and triangles.max() < len(points), 'welded face indices')
    directed = np.stack((triangles, np.roll(triangles, -1, 1)), 2).reshape(-1, 2)
    edges, counts = np.unique(np.sort(directed, 1), axis=0, return_counts=True)
    require(np.all(counts == 2) and len(np.unique(directed, axis=0)) == len(directed),
            'open edge, doubled face or winding mismatch')
    require(len(points) - len(edges) + len(triangles) == 2, 'unexpected welded topology')
    return points, triangles, hashlib.sha256(data).hexdigest()


def coordinates():
    # Read the same metric frame as the preview. No camera or image
    # coordinates are used to measure a cross-section.
    code = (HERE / 'thenar_width.gd').read_text(encoding='utf-8')
    def item(key):
        value = next(s.partition(':=')[2] for s in code.splitlines()
                     if s.startswith('const ' + key + ' :='))
        return ast.literal_eval(value.strip().replace('Vector3(', '('))
    axes = np.array([item(k) for k in ('ACROSS', 'LENGTH', 'DEPTH')])
    require(np.allclose(axes @ axes.T, np.eye(3), atol=1e-6), 'non-orthogonal guide frame')
    return np.array(item('PIVOT')), axes, item('RATE')


def taper(local, rate):
    def ease(start, end, samples):
        a = np.clip((samples-start)/(end-start), 0., 1.)
        return a*a*(3.-2.*a)
    x, y, z = local.T
    mask = ease(-21, -7, y)*ease(33, 14, y)*ease(28, 19, z)
    mask *= ease(-32, -24, x)*ease(26, 20, x)*ease(30, 22, y-.31*x)
    delta = rate*(3.-x)*mask
    return np.where(abs(delta) < .00001, 0., delta)


def width(points, faces, height):
    # Intersect the actual triangles. Each crossing edge is visited
    # in the ascending direction once. Exclude the far side of the grip.
    a, b = faces.ravel(), np.roll(faces, -1, 1).ravel()
    take = (points[a, 1] < height) & (points[b, 1] >= height)
    p, q = points[a[take]], points[b[take]]
    section = p + (q-p) * ((height-p[:, 1:2]) / (q[:, 1:2]-p[:, 1:2]))
    x, _, z = section.T
    return np.ptp(x[(z <= 20.5) & (x >= -30.) & (x <= 25.)])


def placed(mesh, narrowed, changed):
    table = (HERE / 'weapon_poses.gd').read_text(encoding='utf-8')
    def profile(key):
        return _constant(table, 'KORVEN_' + key)
    left = table.split('const KORVEN_WRAP:=[', 1)[1].split('KORVEN_RIGID[1]', 1)[0]
    _, origin, angles, _ = ast.literal_eval(left.replace('Vector3(', '(').strip().rstrip(','))
    basis, _ = wrist(0, angles, profile('WRAP_SUPPORT_ARM'), profile('WRAP_SUPPORT_ROLL'))
    def world(points):
        return (points - [0., 60., -13.]) @ basis.T + np.array(origin)*[-1, 1, 1]
    # The marked crop was registered to the unchanged sight and receiver.
    # Check containment only after the wrist-space deformation.
    for sample in (mesh, narrowed):
        xy = project(profile('ALTERNATE_CAMERA'), world(sample[changed]), 'F')[:, :2]
        require(np.all((xy >= [664.78, 205.27]) & (xy <= [818., 345.43])),
                'a moved point is outside the marked section')
    return world(mesh), world(narrowed)


def check(*, geometry_only=False):
    if not geometry_only:
        require(hashlib.sha256(CURRENT.read_bytes()).hexdigest() ==
                'aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f',
                'changed fitted survivor')
    else:
        print('Standalone geometry only. Fitted survivor and rendered assembly are outside this check.')
    source = HERE / 'clyoan'
    with (source / 'MANIFEST.csv').open(encoding='utf-8-sig', newline='') as stream:
        manifest = list(csv.DictReader(stream))
    require(len(manifest) == 3, 'expected three Clyoan models')
    for model, record in zip(('voran', 'korven', 'korven_holo'), manifest):
        data = (source / (model + '.glb')).read_bytes()
        require(len(data) == int(record['Bytes']) and
                hashlib.sha256(data).hexdigest() == record['SHA-256'], 'changed model ' + model)
    base, faces, digest = surface()
    path = HERE / 'korven_thenar.obj'
    require(('# Parent korven_palm.obj ' + digest) in path.read_text().splitlines(),
            'the guide belongs to another parent')
    samples, extra, lines, _ = read_obj(path)
    require(not len(extra) and set(lines) ==
            {'Span_Neck', 'Span_Pad', 'Span_Heel', 'Rail_Outer', 'Rail_Crown', 'Rail_Inner'}
            and len(samples) == 258, 'incomplete 3D guide')
    cage, _, _, _ = read_obj(HERE / 'korven_left.obj')
    fixed = np.r_[0:520, 921:1660, 1901:2926, 1815:1818, 1831:1834, 1848:1850]
    require(np.allclose(cage[fixed], base[fixed], rtol=0., atol=1e-5), 'anchors moved in parent')
    pivot, axes, rate = coordinates()
    before = (base-pivot) @ axes.T
    delta = taper(before, rate)
    revised = base + delta[:, None] * axes[0]
    after = (revised-pivot) @ axes.T
    changed = delta != 0.
    require(abs(delta).max() < 1.8 and not changed[fixed].any(), 'anchor or displacement limit')
    require(abs(after[:, 1:]-before[:, 1:]).max() < 1e-6, 'changed length or depth')
    for height in (-9., 2., 12.):
        a, b = (width(p, faces, height) for p in (before, after))
        reduction = 1.-b/a
        require(.055 < reduction < .07, 'unexpected local width')
        print(f'Section {height:+.0f} mm, width {a:.3f} to {b:.3f} mm, inset {reduction:.2%}')
    ids, _, gap, _, _ = nearest(samples, revised[faces], 1.)
    require(len(ids) == len(samples) and gap.max() < .30, 'curves miss the narrower surface')
    print(f'{changed.sum()} displaced welded vertices, peak {abs(delta).max():.3f} mm, '
          f'longest guide sample distance {gap.max():.3f} mm')
    models = {k:np.concatenate(list(weapon(k).values())) for k in ('korven', 'korven_holo')}
    for pose in placed(base, revised, changed):
        triangles = pose[faces]
        require(not len(crossings(triangles, triangles)), 'self-crossing')
        for label, model in models.items():
            require(not len(crossings(triangles, model)), 'crossing with ' + label)
    print('PASS  Closed surfaces, fixed anchors, unchanged depth, six curves and both rifles')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--geometry-only', action='store_true',
                        help='Check the saved OBJ geometry and Clyoan models without the fitted survivor.')
    check(geometry_only=parser.parse_args().geometry_only)
