# SPDX-License-Identifier: 0BSD
"""Reconstruct the VORAN player's two skinned surfaces in pistol coordinates (mm)."""
import argparse
import hashlib
import json

import numpy as np

import static_clearance as clearance
import static_fit
import voran_guide
from verify_korven import FRAMES, HERE, bounds, intersects, mesh, norm, require


def read(stamp):
    folder = HERE.parents[1] / 'reports/voran_motion' / stamp
    r = json.loads((folder/'run.json').read_bytes())
    require(r['mode']=='sweep' and r['result']['passed'] and
            r['result']['private_desktop'], 'unverified sweep')
    scene = 'VORAN_Motion.scn'
    require(hashlib.sha256((HERE/scene).read_bytes()).hexdigest()==r['sources'][scene],
            'different baked animation')
    data = (folder/'poses.bin').read_bytes()
    require(hashlib.sha256(data).hexdigest()==r['result']['files']['poses.bin'], 'palette hash')
    header = np.frombuffer(data,'<f4',3087*16).reshape(2,2,3087,4)
    channels = np.frombuffer(data,'<f4',offset=header.nbytes).astype(float).reshape(FRAMES,98)
    require(np.isfinite(channels).all(), 'non-finite sample')
    return header, channels[:,2:].reshape(FRAMES,2,4,4,3), channels[:,:2]


def skin(side, header, matrices):
    name = ('left','right')[side]
    lines = (HERE/('voran_'+name+'_fit.obj')).read_text('ascii').splitlines()
    points = np.array([s.split()[1:4] for s in lines if s.startswith('v ')],float)
    data = voran_guide.data(side)
    faces = data['f']
    ids = np.unique(faces)
    require(points.shape==(2926,3) and len(ids)==len(points), 'welded layout')
    weights = header[1].astype(float)
    require(np.max(np.abs(weights.sum(1)-1.))<1e-6,'weight sum')
    joints = header[0].view('<i4')
    require(joints.min()==0 and joints.max()<18, 'bone range')
    rest = np.zeros((3087,3))
    rest[ids] = points
    poses = np.broadcast_to(rest, (FRAMES,3087,3)).copy()
    for bone in range(1,5):
        w = (weights*(joints==bone)).sum(1)
        subset = np.flatnonzero(w)
        mat = matrices[:,bone-1]
        local = rest[subset]
        delta = local @ mat[:,:3] + mat[:,3:4] - local
        poses[:,subset] += delta*w[subset,None]
    basis, origin = voran_guide.mount(side)
    xyz = (poses*1000.)@basis.T + origin
    displacement = norm((poses-rest)*1000.)
    require(displacement[[0,-1]][:,ids].max()<.001, 'return')
    rings = data['r']
    anchors = np.concatenate([np.concatenate(r) for r in rings[side:]])
    require(displacement[:,anchors].max()<.001, 'grip anchors moved')
    index = np.stack([xyz[:,g].mean(1) for g in rings[0]],axis=1)
    arc = np.ptp(norm(np.diff(index,axis=1)).sum(1))
    base = xyz[0,faces]
    before = np.cross(base[:,1]-base[:,0],base[:,2]-base[:,0])
    sq = norm(before)
    lo, hi, cosine = 1., 1., 1.
    for block in np.array_split(xyz,31):
        a,b,c = (block[:,faces[:,i]] for i in range(3))
        normal = np.cross(b-a,c-a)
        area = norm(normal)
        lo = min(lo, (area/sq).min())
        hi = max(hi, (area/sq).max())
        cosine = min(cosine, (np.einsum('fij,ij->fi',normal,before)/(area*sq)).min())
    print(name, 'index arc change %.4f mm, area %.3f..%.3f, min normal dot %.3f' %
          (arc,lo,hi,cosine),flush=True)
    require(cosine>0 and lo>.25 and arc<.30, 'digit or skin distortion')
    return dict(xyz=xyz, faces=faces, moving=displacement.max(0)[faces].max(1)>.0005,
                weld=np.arange(len(rest)), bounds=bounds(xyz,faces), index=np.concatenate(rings[0]))


def index_subframes(hand, header, matrices, angles, parts):
    """Check quarter frames from the start of reach through index extension."""
    faces = hand['faces'][np.isin(hand['faces'],hand['index']).any(1)]
    ids, f = np.unique(faces,return_inverse=True)
    f = f.reshape(faces.shape)
    basis, origin = voran_guide.mount(1)
    src = (hand['xyz'][0]-origin)@basis/1000.
    rings = voran_guide.data(1)['r'][0]
    pivots = [src[rings[k]].mean(0) for k in (0,6,14)]
    weights = np.stack([(header[1]*(header[0].view('<i4')==bone)).sum(1)
                        for bone in (2,3,4)],1)[ids]
    # Undo parent rotation before following the shortest angular path
    # of each bone. Reconstruct the bind offset about its own ring.
    world = matrices[:,1:,:3].transpose(0,1,3,2)
    local = world.copy()
    local[:,1:] = world[:,:-1].transpose(0,1,3,2)@world[:,1:]
    start = local[72:244]
    change = start.transpose(0,1,3,2)@local[73:245]
    theta = np.arccos(np.clip((np.trace(change,axis1=-2,axis2=-1)-1)/2,-1.,1.))[:,:,None,None]
    axis = .5*(change-change.transpose(0,1,3,2))/np.where(theta>1.e-7,np.sin(theta),1.)

    def poses(t):
        a = theta*t
        rotations = start@(np.eye(3)+np.sin(a)*axis+(1.-np.cos(a))*(axis@axis))
        p = np.broadcast_to(src[ids],(len(start),len(ids),3)).copy()
        parent = np.broadcast_to(np.eye(3),(len(start),3,3))
        offset = np.zeros((len(start),1,3))
        for i,pivot in enumerate(pivots):
            rotation = parent@rotations[:,i]
            offset += pivot[None,:]@(parent-rotation).transpose(0,2,1)
            p += (src[ids]@rotation.transpose(0,2,1)+offset-src[ids])*weights[:,i,None]
            parent = rotation
        return 1000*p@basis.T+origin

    require(np.max(np.abs(poses(0.)-hand['xyz'][72:244,ids]))<.001,'index palette reconstruction')
    for t in (.25,.5,.75):
        angle = (1.-t)*angles[72:244]+t*angles[73:245]
        trigger = trigger_faces(parts['Trigger'],angle)
        for frame, points in enumerate(poses(t)):
            tri = points[f]
            for label,obj in [('trigger',trigger[frame]),('guard',parts['Guard']),('body',parts['Body'])]:
                require(not len(clearance.crossings(tri,obj)),f'index vs {label} at {72+frame+t}')
    print('Right index cleared trigger, guard and body at',len(start)*3,'intermediate samples')


def trigger_faces(triangles,angles):
    pivot = np.array([0.,8.87249969,-40.12573138])
    turn = static_fit.rotation(static_fit.X, np.rad2deg(angles))
    control = (triangles.reshape(-1,3)-pivot)@turn.swapaxes(1,2)+pivot
    return control.reshape(len(angles),-1,3,3)


def check(stamp):
    header, matrices, channels = read(stamp)
    hands = [skin(i,header[i],matrices[:,i]) for i in range(2)]
    parts = static_fit.weapon('voran').copy()
    index_subframes(hands[1],header[1],matrices[:,1],channels[:,0],parts)
    trigger = trigger_faces(parts.pop('Trigger'),channels[:,0])
    travel = (channels[:,1]-channels[0,1])*1000.
    require(np.count_nonzero(travel>14.8)==3 and travel.min()>-.001, 'slide timing')
    slide = np.concatenate([parts.pop(k) for k in (
        'Slide','FrontFoot','FrontSight','RearFoot','RearSight','RearPlate')])
    rack = slide.reshape(-1,3)+travel[:,None,None]*static_fit.Z
    bridge = parts.pop('Bridge').reshape(-1,3)-travel[:,None,None]*.113*static_fit.Y
    fixed = np.concatenate(list(parts.values()))
    for label, obj in [('pistol',mesh(fixed[None],False)), ('trigger',mesh(trigger,True)),
                       ('slide',mesh(rack,True)), ('bridge',mesh(bridge,True))]:
        for side, h in enumerate(hands):
            intersects(h,obj,label+' vs '+str(side))
    intersects(*hands,'between hands')
    for i, h in enumerate(hands):
        intersects(h,h,'self '+str(i))
    h = hands[1]
    gaps = []
    for n in range(110,207):
        tri = trigger[n].reshape(-1,3,3)
        gap = clearance.nearest(h['xyz'][n,h['index']],tri,1.)[2]
        require(len(gap)>0,'index outside trigger reach')
        gaps.append(gap.min())
    print('Trigger nearest vertex %.4f..%.4f mm across 97 samples' % (min(gaps),max(gaps)))
    print('VORAN motion passed', FRAMES, 'samples')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('sweep', help='Timestamp of the protected sweep receipt')
    check(parser.parse_args().sweep)
