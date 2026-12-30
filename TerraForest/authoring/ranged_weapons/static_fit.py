# SPDX-License-Identifier: 0BSD
"""Read-only numerical model of the static rigid-thumb trial.

All distances are mm. Use an existing Python with NumPy and -B. The
protected Godot checks, not these double precision estimates, decide
acceptance. Restart the interpreter when source assets change.
"""
from contextlib import contextmanager
from contextvars import ContextVar
from functools import lru_cache
import hashlib
import json
from pathlib import Path
import struct
import zlib

import numpy as np

HERE = Path(__file__).resolve().parent
CURRENT = HERE.parent / 'lab_survivor/survivor.glb'
_stage = ContextVar('static_fitted_hands', default=None)
X, Y, Z = np.eye(3)
FLIP = np.diag([-1., 1., 1.])
REST = np.array([0,0,0,0, 20,28,12,0, 30,46,19,0, 37,47,24,0, 42,51,25,0, 0,0,0,0])
CUP = np.array([0,0,0,0, 48,55,26,0, 49,59,25,0, 53,56,25,0, 52,61,36,0, 0,0,0,0])
IP = [0.]*6 + [.30,.58,.80] + [1.]*7
WEIGHTS = [[.34,.83]+[1.]*14, [0.,.04,.41,.53,.57,.75]+[1.]*10, IP]


def _glb(stream):
    magic, version, _, size, kind = struct.unpack('<4sIII4s', stream.read(20))
    if (magic, version, kind) != (b'glTF', 2, b'JSON'):
        raise ValueError(stream.name)
    document = json.loads(stream.read(size))
    _, kind = struct.unpack('<I4s', stream.read(8))
    if kind != b'BIN\0':
        raise ValueError(stream.name)
    return document, stream.tell()


def _read_fit(path, expected=None):
    # Read only the fitted packet. The Godot reader validates the complete
    # checkpoint, including performance data, on the installed GLB.
    with path.open('rb') as stream:
        if expected is not None:
            digest = hashlib.file_digest(stream, 'sha256').hexdigest()
            if digest != expected:
                raise ValueError(f'Staged GLB SHA-256 mismatch: {digest}')
            stream.seek(0)
        doc, start = _glb(stream)
        spec = doc['extras']['terraForest']
        view = doc['bufferViews'][spec['fittedZlib']]
        stream.seek(start+view['byteOffset'])
        blob = zlib.decompress(stream.read(view['byteLength']))
    if spec['version']!=1 or hashlib.sha256(blob).hexdigest()!=spec['fittedSHA256']:
        raise ValueError('Invalid fitted GLB packet')
    off = 4+struct.unpack_from('<I', blob)[0]
    meta = json.loads(blob[4:off])['hands']
    if [meta[k]['v'][1] for k in ('base','closed','feed')] != [3087*12,2170*12,2170*12]:
        raise ValueError('Unexpected fitted hand layout')
    return meta, memoryview(blob)[off:]


@lru_cache(1)
def _installed():
    return _read_fit(CURRENT)


def _hands():
    current = _stage.get()
    return current[1] if current else _installed()


def _key():
    current = _stage.get()
    return current[0] if current else None


@contextmanager
def staged_glb(path, sha256):
    """Temporarily use an explicitly verified GLB for CPU estimates only."""
    digest = str(sha256).lower()
    if len(digest)!=64 or any(ch not in '0123456789abcdef' for ch in digest):
        raise ValueError('Provide the full expected GLB SHA-256')
    packet = _read_fit(Path(path).resolve(strict=True), digest)
    token = _stage.set((digest, packet))
    try:
        yield
    finally:
        _stage.reset(token)


def chart(name):
    """Canonical right bind, welded triangle indices, rings and centres."""
    return _chart(name, _key())


@lru_cache(48)
def _chart(name, source):
    meta, data = _hands()
    base = meta['base']
    record = base if name == 'Relaxed' else meta['poses'][name]
    off, size = record['v']
    p = np.frombuffer(data, '<f4', size//4, off).reshape(-1, 3).astype(float)*1000
    if record.get('left'):
        p[:, 0] *= -1
    if len(p) != 3087:
        raise ValueError('The rigid trial requires the fitted open chart.')
    off, size = base['i']
    faces = np.frombuffer(data, '<i4', size//4, off).reshape(-1, 3)
    canon = {}
    ids = np.array([canon.setdefault(tuple(v), i) for i, v in enumerate(p)])
    cursor = int(meta['original']) - 5*241
    dense = cursor+16+4*241+17
    rings = [[np.arange(cursor, cursor+16)]]
    for _ in meta['profile'][1:]:
        rings[0].append(np.arange(dense, dense+32))
        dense += 33
    rings[0].append(np.array([dense]))
    for i in range(4):
        a = cursor+16+241*i
        rings.append([np.arange(j, j+16) for j in range(a, a+240, 16)]+[np.array([a+240])])
    return p, ids[faces], rings, _centers(p, rings)


def _centers(points, rings):
    return [np.stack([points[node].mean(0) for node in chain]) for chain in rings]


@lru_cache(None)
def weapon(name):
    """Visible mesh triangles in the registered static assembly, by part."""
    path = HERE / 'clyoan' / (name+'.glb')
    with path.open('rb') as stream:
        doc, _ = _glb(stream)
        data = stream.read()
    def values(i):
        a = doc['accessors'][i]
        view = doc['bufferViews'][a['bufferView']]
        if 'byteStride' in view or 'sparse' in a:
            raise ValueError('Unexpected interleaved or sparse weapon.')
        count = a['count']*{'VEC3':3, 'SCALAR':1}[a['type']]
        return np.frombuffer(data, {5126:'<f4',5123:'<u2',5125:'<u4'}[a['componentType']],
                             count, view.get('byteOffset', 0)+a.get('byteOffset', 0))
    result = {}
    def visit(i, parent):
        node = doc['nodes'][i]
        if 'matrix' in node:
            raise ValueError('Expected Clyoan TRS node')
        t = np.eye(4)
        t[:3,3] = node.get('translation', [0,0,0])
        x,y,z,w = node.get('rotation', [0,0,0,1])
        t[:3,:3] = [[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],
                     [2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],
                     [2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]]
        t[:3,:3] *= node.get('scale', [1,1,1])
        t = parent @ t
        if abs(np.linalg.det(t[:3,:3])) < .01:
            return
        if 'mesh' in node:
            for primitive in doc['meshes'][node['mesh']]['primitives']:
                p = values(primitive['attributes']['POSITION']).reshape(-1,3)
                q = (p@t[:3,:3].T+t[:3,3])*1000
                result.setdefault(node['name'], []).append(q[values(primitive['indices']).reshape(-1,3)])
        for child in node.get('children', []):
            visit(child, t)
    root = np.eye(4)
    if name != 'voran':
        root[:3,:3] = [Z,Y,-X]
    for i in doc['scenes'][0]['nodes']:
        visit(i, root)
    return {name:np.vstack(groups) for name,groups in result.items()}


def unit(v):
    return v / np.linalg.norm(v)


def rotation(axis, degrees):
    x,y,z = unit(np.asarray(axis))
    k = np.array([[0,-z,y],[z,0,-x],[-y,x,0]])
    t = np.deg2rad(degrees)[...,None,None]
    return np.eye(3)+np.sin(t)*k+(1-np.cos(t))*(k@k)


def project(camera, points, view='V'):
    """Aligned crop coordinates x, y and positive camera depth, near=55."""
    eye, aim, fov, roll = camera
    z = unit(np.subtract(aim, eye))
    x = unit(np.cross(z, Y))
    y = np.cross(z, x)
    basis = rotation(Z, -roll)@np.array([x,y,z])
    height, offset = {'V':(941,[836,470.5]), 'F':(864,[768,277]),
                      'P':(466,[383,233]), 'S':(466,[383,233])}[view]
    width = {'V':1672,'F':1536,'P':828,'S':828}[view]
    f = height*.5/np.tan(np.deg2rad(.5*fov))
    q = np.subtract(points, eye)@basis.T
    with np.errstate(divide='ignore',invalid='ignore'):
        q[..., :2] = q[..., :2]*[f*width/height*720/1280,f]/q[...,2:3]+offset
    return q


def _smooth(a,b,x):
    t = np.clip((x-a)/(b-a), 0., 1.)
    return t*t*(3.-2.*t)


def _bind(name):
    return _bind_data(name, _key())


@lru_cache(48)
def _bind_data(name, source):
    """Source-only data shared by all controls on this chart."""
    p, mesh, rings, centers = chart(name)
    roots = np.stack([r[0] for r in centers])
    edges = np.vstack([mesh[:, [i, (i+1)%3]] for i in range(3)])
    web = edges[(edges[:,0]<921) & (edges[:,1]>=921)]
    thumb = np.isin(web[:,1], rings[4][0])
    t, f = [np.unique(web[keep,0]) for keep in (thumb, ~thumb)]
    if len(t)!=16 or len(f)!=49:
        raise ValueError('Unknown attachment')
    local = p[:921]
    dt, df = [np.linalg.norm(local[:,None]-p[ix], axis=2).min(axis=1) for ix in (t,f)]
    u = local.copy()
    u[:,0] = np.maximum(0.,6.-u[:,0])
    u[:,1] -= 2.
    h = np.maximum(0., np.minimum(local[:,1]+48., np.linalg.norm(u,axis=1)-12.))
    weights = np.c_[h*df,h*dt,dt*df]**1.5
    weights /= weights.sum(axis=1)[:,None]
    heel = np.array([0., .18*roots[:4,1].mean(), 0.])
    pivot = heel+[.56*roots[0,0], 0., .2*roots[4,2]]
    meta = _hands()[0]
    knots = np.interp(meta['profile']+[1.], meta['sections'], np.arange(16))
    fields = []
    for d, r in enumerate(rings):
        x = knots if d==0 else np.arange(16)
        loc = np.r_[x, (x[:-1]+x[1:])*.5]
        curves = WEIGHTS if d==4 else WEIGHTS[:2]+[[0.]*6+[.18,.42,.52,.70]+[1.]*6]
        fields.append((np.stack([np.interp(loc,np.arange(16),w) for w in curves]),
                       np.concatenate(r), np.repeat(np.arange(len(r)), list(map(len,r)))))
    links = np.diff(centers[4][[0,3,7,15]], axis=0)
    hinges = [(unit(np.cross(a,b)), np.degrees(np.arccos(unit(a)@unit(b)))) for a,b in zip(links, links[1:])]
    canon = {}
    ids = np.array([canon.setdefault(tuple(v),i) for i,v in enumerate(p)])
    return heel,pivot,weights,fields,hinges,ids


def _turn(axis, x):
    """Slerp from identity to one compound knuckle rotation."""
    theta = np.arccos(np.clip((axis.trace()-1)*.5,-1.,1.))
    if theta < 1.e-10:
        return np.eye(3)
    direction = np.array([axis[2,1]-axis[1,2],axis[0,2]-axis[2,0],axis[1,0]-axis[0,1]])
    return rotation(direction, np.degrees(theta)*x)


def _apply(matrix,vectors):
    return np.einsum('...ij,...j->...i', matrix, vectors)


def _cup(angle):
    return rotation(X,-.64*angle)@rotation(Y,angle)


def wrist(side,orientation,arm,roll):
    """Return pose basis and signed *local* wrist flex, deviation, roll."""
    x,y,z = orientation
    basis = rotation(Z,z)@rotation(Y,y)@rotation(X,x)@np.array([Z,-X,-Y])
    if not side:
        basis = FLIP@basis@FLIP
    x,y,z = basis.T@unit(np.asarray(arm))
    pitch = np.clip(-np.degrees(np.arctan2(z,-y)),-50.,55.)
    lateral = np.clip((-1 if side else 1)*np.degrees(np.arcsin(x)),-22.,25.)
    return basis, np.array([pitch,lateral,roll])


def _bend(points,side,angles):
    pitch, lateral, roll = angles
    start, finish = (20.,-56.) if roll else (28.,-76.)
    down = -Y
    arm = (rotation(Z,lateral if side else -lateral)@rotation(X,-pitch)).T@down
    angle = np.arccos(np.clip(-arm[1],-1.,1.))
    active = points[:,1]<start
    v = points[active]
    # Keep heights independent when v becomes a radial vector below.
    y = v[:,1].copy()
    arc = np.zeros_like(y)
    center = y[:,None]*Y
    axis = X
    if angle >= .0001:
        axis = unit(np.cross(down,arm))
        radius = (start-finish)/angle
        arc = np.minimum((start-y)/radius, angle)
        center = (start-radius*np.sin(arc))[:,None]*Y
        center += np.cross(axis,down)*radius*(1.-np.cos(arc))[:,None]
        center += np.maximum(0.,finish-y)[:,None]*arm
    v[:,1] = 0.
    twist = rotation(down, roll*_smooth(start,finish,y))
    points[active] = center+_apply(rotation(axis,np.degrees(arc))@twist,v)


def pose(name,side,angles,origin,orientation,palm,arm,roll,saddle=0.):
    """Estimate world mesh and centres for one registered open bind.

    Side 0 is left. Faces are seam-welded and left triangle order is
    reversed locally to retain corresponding face IDs. Controls must
    be validated separately, including contact, strain and wrist load.
    """
    src, faces, rings, centers = chart(name)
    heel,pivot,weights,fields,hinges,canonical = _bind(name)
    a = np.asarray(angles)-(CUP if name=='Cup' else REST)
    if np.any(a[:3]) or side not in (0,1):
        raise ValueError('Expected wrist-neutral controls and a valid hand')
    q = src.copy()
    p = src[:921]
    anchor = np.array([0.,26.,0.])
    bend = _cup(a[3]*_smooth(28.,90.,p[:,1])*_smooth(-12.,41.,p[:,0]))
    q[:921] = anchor+_apply(bend,p-anchor)
    for d,c in enumerate(centers):
        i = 4+4*d
        (w0,w1,w2), ids, row = fields[d]
        if d<4:
            base = _cup(a[3]*_smooth(-12.,41.,c[0,0]))
            first = rotation(Z,a[i+3])@rotation(X,-a[i])
            hinge = rotation(X,-a[i+1]*w1)@rotation(X,-a[i+2]*w2)
        else:
            base = np.eye(3)
            first = rotation(X,-a[20])@rotation(Y,-a[21])
            (mcp,rest1),(ip,rest2) = hinges
            hinge = rotation(mcp,(a[22]-rest1)*w1)@rotation(ip,(a[23]-rest2)*w2)
        frames = base@_turn(first,w0)@hinge
        start = anchor+base@(c[0]-anchor)
        displacement = _apply(frames[len(c):],np.diff(c,axis=0))
        center = np.vstack([start,start+np.cumsum(displacement,axis=0)])
        q[ids] = center[row]+_apply(frames[row],src[ids]-c[row])
    if saddle:
        axis = np.array([9.,32.,-13.])
        influence = 1.-_smooth(25.,70.,np.linalg.norm(p-centers[4][0],axis=1))
        q[:921] = axis+_apply(rotation(Z,-saddle*influence),q[:921]-axis)
        thumb = fields[4][1]
        q[thumb] = axis+(q[thumb]-axis)@rotation(Z,-saddle).T
    opposition, pronation, cup = palm
    turn = rotation(Y,-opposition)@rotation(q[rings[4][3]].mean(0)-pivot,pronation)
    curl = rotation(X,-cup)
    before = q[:921].copy()
    q[:921] = (weights[:,:1]*(pivot+(before-pivot)@turn.T)
               +weights[:,1:2]*(heel+(before-heel)@curl.T)+weights[:,2:]*before)
    for d, (_,ids,_) in enumerate(fields):
        center,matrix = (pivot,turn) if d==4 else (heel,curl)
        q[ids] = center+(q[ids]-center)@matrix.T
    basis, actual = wrist(side,orientation,arm,roll)
    anchor = np.array([0.,60.,-13.])
    start = np.asarray(origin,dtype=float).copy()
    if not side:
        start[0] *= -1
        q[:,0] *= -1
        faces = faces[:,::-1]
    _bend(q[:921], side, actual)
    world = (q[canonical]-anchor)@basis.T+start
    return world,faces,rings,_centers(world,rings)
