# SPDX-License-Identifier: 0BSD
"""Static KORVEN guide distances in wrist space. No screenshots or scene launch.

Use Python with NumPy and -B. Each unique control sample on each curve
contributes once. These unsigned distances do not check pose or contact.
"""
from pathlib import Path
import argparse
import hashlib

import numpy as np

from static_clearance import nearest
from static_fit import chart, HERE


def read_obj(path):
    vertices, faces, curves = [], [], {}
    group = None
    data = path.read_bytes()
    for line in data.decode('utf-8').splitlines():
        if not line.strip() or line.startswith(('#', 'o ')):
            continue
        kind, *items = line.split()
        if kind == 'v' and len(items) == 3:
            vertices.append([float(x) * 1000 for x in items])
        elif kind == 'f' and len(items) == 3:
            faces.append([int(x) - 1 for x in items])
        elif kind == 'g' and len(items) == 1:
            group = items[0]
        elif kind == 'l' and group and group not in curves and len(items) >= 2:
            samples = [int(x) - 1 for x in items]
            if samples[-1] == samples[0]:
                samples.pop()
            if min(samples) < 0 or max(samples) >= len(vertices):
                raise ValueError(f'Invalid indices for {group}')
            curves[group] = samples
        else:
            raise ValueError(f'Unexpected OBJ record in {path.name}: {line[:48]}')
    points = np.asarray(vertices)
    if not np.isfinite(points).all():
        raise ValueError('Non-finite vertices')
    return points, np.asarray(faces), curves, hashlib.sha256(data).hexdigest()


def measure(mesh, guide):
    points, faces, lines, mesh_id = read_obj(mesh)
    samples, extra, curves, guide_id = read_obj(guide)
    _, original, rings, _ = chart('Round')
    ids = np.unique(original)
    if lines or len(points) != len(ids) or not np.array_equal(faces, ids.searchsorted(original)):
        raise ValueError('Expected the welded Round left hand and original face order')
    digits = ('Index', 'Middle', 'Ring', 'Little')
    expected = {'Palm_Arch', 'Palm_Heel', 'Palm_Ridge', 'Palm_Thenar', 'Palm_Fold',
                'Palm_Knuckles', 'Palm_Cup', 'Thumb_Base', 'Thumb_Joint', 'Thumb_Nail',
                'Thumb_Volume', 'Thumb_Ridge', 'Thumb_Pad'}
    expected.update('Fingers_' + d + joint for d in digits for joint in ('', '_PIP', '_DIP'))
    if len(extra) or curves.keys() != expected:
        raise ValueError('Incomplete guide or unexpected faces')
    # A neighbouring finger can be closer than the one the curve belongs to.
    # Include the socket triangles on each digit. Allow the palm arches to
    # run across the web and thumb mound.
    surfaces = {}
    for d, key in enumerate((*digits, 'Thumb')):
        member = np.isin(original, np.concatenate(rings[d])).any(axis=1)
        surfaces[key] = points[faces[member]]
    surfaces['Palm'] = points[faces[(original < 921).any(axis=1)]]
    surfaces['Palm'] = np.concatenate((surfaces['Palm'], surfaces['Thumb']))
    result = {}
    for label, sample_ids in curves.items():
        key = label.split('_')[1] if label.startswith('Fingers_') else label.split('_')[0]
        marks = samples[sample_ids]
        for radius in (5., 12., 25., 50.):
            i, _, distances, _, _ = nearest(marks, surfaces[key], radius)
            if len(i) == len(marks):
                result[label] = distances
                break
        else:
            raise ValueError(f'{label} has samples more than 50 mm from its surface')
    return mesh_id, guide_id, result


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--mesh', type=Path, default=HERE / 'korven_left.obj')
    parser.add_argument('--guide', type=Path, default=HERE / 'korven_guide.obj')
    args = parser.parse_args()
    mesh_id, guide_id, rows = measure(args.mesh, args.guide)
    print('Mesh', mesh_id, '\nGuide', guide_id)
    print('Guide to surface (mm)     count    mean     max')
    for key, dist in rows.items():
        print(f'{key:25} {len(dist):5} {dist.mean():7.2f} {dist.max():7.2f}')
