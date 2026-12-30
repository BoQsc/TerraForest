# SPDX-License-Identifier: 0BSD
"""Check an isolated reload trial using its real skin palettes. Requires NumPy."""
import argparse
import hashlib
import json
from pathlib import Path
import zlib

import numpy as np
import static_clearance as clearance
from static_fit import HERE, weapon


def require(ok, message):
    if not ok:
        raise ValueError(message)


def matrix(data, points):
    t = data.reshape(4,3)
    return points@t[:3]+1000*t[3]


def bind(stream):
    def array(dtype):
        size = int.from_bytes(stream.read(4),'little')
        chunk = stream.read(size)
        return np.frombuffer(zlib.decompress(chunk),dtype)

    mount = np.frombuffer(stream.read(48),'<f4').astype(float)
    xyz = array('<f4').reshape(-1,3).astype(float)*1000.
    faces = array('<i4').reshape(-1,3)
    joints = array('<i4').reshape(-1,4)
    weights = array('<f4').reshape(-1,4)
    require(np.max(np.abs(weights.sum(1)-1.))<1e-5,'weight error')
    _, weld = np.unique(xyz,axis=0,return_inverse=True)
    links = []
    for i in range(1,17):
        ids, cols = np.where((joints==i)&(weights>0))
        links.append((ids,weights[ids,cols,None]))
    return xyz, faces, mount, links, weld.reshape(-1)


def pose(hand,palette,mount):
    xyz, _, _, links, _ = hand
    points = xyz.copy()
    for (ids,w), bone in zip(links,palette.reshape(-1,12)):
        points[ids] += w*(matrix(bone,xyz[ids])-xyz[ids])
    return matrix(mount,points)


def cuts(a,b):
    # Reject triangles outside the overlap before the spatial grid.
    def inside(t):
        return t[((t.max(1)>=low)&(t.min(1)<=high)).all(1)]

    p,q = a.reshape(-1,3), b.reshape(-1,3)
    low = np.maximum(p.min(0),q.min(0))
    high = np.minimum(p.max(0),q.max(0))
    if (low>high).any():
        return 0
    x,y = inside(a),inside(b)
    if not len(x) or not len(y):
        return 0
    return len(clearance.crossings(x,y))


def self_test(hand,triangles):
    hits = clearance.crossings(triangles,triangles)
    if not len(hits):
        return 0
    # Ignore pairs sharing a welded vertex, including UV boundaries.
    ids = hand[4][hand[1]]
    a,b = ids[hits[:,0]], ids[hits[:,1]]
    return int((~(a[:,:,None]==b[:,None,:]).any(axis=(1,2))).sum())


def verify(stamp):
    root = HERE.parents[1]/'reports/weapon_reload'/stamp
    receipt = json.loads((root/'run.json').read_text('utf-8'))
    result = receipt['result']
    require(receipt['mode']=='trial' and result['passed'] and result['private_desktop'],
            'expected a completed protected trial')
    source = root/'poses.bin'
    require(hashlib.sha256(source.read_bytes()).hexdigest()==result['files'][source.name],
            'changed palettes')
    for name,digest in receipt['sources'].items():
        if name.endswith(('.scn','.glb','reload_action.gd')):
            require(hashlib.sha256((HERE/name).read_bytes()).hexdigest()==digest,name)
    with source.open('rb') as f:
        left, right = bind(f),bind(f)
        frames = np.frombuffer(f.read(),'<f4').reshape(241,242).astype(float)
    model = receipt['model']
    parts = weapon(model).copy()
    mag = np.concatenate([parts.pop('Magazine'),parts.pop('Floor' if model=='korven' else 'Heel')])
    body = np.concatenate(list(parts.values()))
    gaps, errors = [], {}
    checks = [0,36,45,56,66,74,85,110,133,140,146,153,163,180,197,216]
    for n,t in enumerate(frames):
        p = pose(left,t[12:204],t[:12])
        r = pose(right,t[204:216],right[2])
        a,b = p[left[1]],r[right[1]]
        tests = [('hand pair',a,b),('support vs weapon',a,body),('primary vs weapon',b,body)]
        require((t[228]>.5)==(n<80 or n==240) and (t[241]>.5)==(86<=n<240),'swap')
        if t[228]>.5 or t[241]>.5:
            m = matrix(t[216:228] if t[228]>.5 else t[229:241],mag)
            tests += [('support vs magazine',a,m),('primary vs magazine',b,m)]
            if 86<=n<=137:
                d = clearance.nearest(p,m,3.)[2]
                require(len(d)>0,f'magazine out of reach at {n}')
                gaps.append(float(d.min()))
            if n<=51 or n>=133:
                require(np.max(np.abs(m-mag))<.002,f'magazine alignment at {n}')
        if n==0 or n==240:
            for hand,points in [(left,p),(right,r)]:
                require(np.max(np.abs(points-matrix(hand[2],hand[0])))<.002,'rest pose')
        for label,x,y in tests:
            if cuts(x,y):
                errors.setdefault(label,[]).append(n)
        if n in checks:
            for label,hand,mesh in [('support',left,a),('primary',right,b)]:
                if self_test(hand,mesh):
                    errors.setdefault(label+' self',[]).append(n)
    print(model,'frames',len(frames),'self samples',len(checks),
          'carry nearest vertex mm %.4f..%.4f'%(min(gaps),max(gaps)))
    for label,frames in errors.items():
        print(label,len(frames),frames[:5],frames[-5:])
    require(not errors,'hand intersection')
    print('Reload geometry passed')


if __name__=='__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('stamp',help='Timestamp of the reload trial receipt')
    verify(parser.parse_args().stamp)
