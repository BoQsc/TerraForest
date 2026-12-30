# SPDX-License-Identifier: 0BSD
"""Read only a KORVEN sweep receipt. Python + NumPy, no Godot launch.

Measurements in mm. Reconstruct the Skin from its uploaded vertex weights
and the actual joint palette at each tick. The rigid weapon transform is
common to both hands, so test all moving parts in the receiver frame.
"""
import argparse
import hashlib
import json
from pathlib import Path
import numpy as np
import static_clearance as clearance
from static_fit import HERE, weapon

BIND = '59fec4602c1b166a889abfe32d7e68b7b0d949f5755caebe7d90602b057c6468'
FRAMES = 301
COUNT = 18


def require(value, reason):
    if not value:
        raise ValueError(reason)


def read(folder):
    receipt = json.loads((folder/'run.json').read_bytes())
    require(receipt['result']['passed'] and receipt['mode']=='sweep', 'missing passed sweep')
    require(receipt['result']['private_desktop'], 'unprotected capture')
    source = folder/'hands.bin'
    require(hashlib.sha256(source.read_bytes()).hexdigest()==BIND, 'static grip differs from K20')
    for path in (HERE/'clyoan/korven.glb', HERE/'clyoan/korven_holo.glb', HERE/'korven_palm.obj'):
        require(hashlib.sha256(path.read_bytes()).hexdigest()==receipt['sources'][path.name], path.name)
    hands = []
    with source.open('rb') as f:
        def u32():
            return int.from_bytes(f.read(4), 'little')

        def values(dtype, length=None):
            return np.frombuffer(f.read(u32() if length is None else length), dtype)

        for count in (11070, 3087):
            mount = values('<f4',48).reshape(4,3).astype(float)
            mount[3] *= 1000
            points = values('<f4').reshape(count,3).astype(float)*1000
            faces = values('<i4').reshape(-1,3)
            reference = values('<f4').reshape(-1,3).astype(float)*1000
            digit, row = values('<i4'), values('<i4')
            sections = [values('<f4',4*u32()) for _ in range(5)]
            hands.append(dict(mount=mount,points=points,faces=faces,reference=reference,
                              digit=digit,row=row,sections=sections))
        require(not f.read(1),'bind packet size')
    with (folder/'movement.bin').open('rb') as f:
        require(u32()==FRAMES,'sweep length')
        for h in hands:
            n = len(h['points'])
            h['joints'] = values('<i4',n*16).reshape(-1,4)
            h['weights'] = values('<f4',n*16).reshape(-1,4)
        channels = np.frombuffer(f.read(),'<f4').reshape(FRAMES,2*COUNT+3,4,3).astype(float)
    require(np.isfinite(channels).all(), 'non-finite palette')
    channels[:,:,3] *= 1000
    return hands, channels


def norm(v):
    return np.sqrt(np.einsum('...i,...i->...',v,v))


def skin(h, matrices, side):
    joints, weights, xyz = h['joints'],h['weights'],h['points']
    require(abs(weights.sum(1)-1.).max()<.00001 and weights.min()>=0.,'weight sum')
    require(joints.min()>=0 and joints.max()<COUNT,'invalid bone')
    _, canonical, weld = np.unique(xyz,axis=0,return_index=True,return_inverse=True)
    require(len(xyz)-len(canonical)==[299,161][side], 'weld count')
    require(np.array_equal(joints[canonical[weld]],joints) and
            np.array_equal(weights[canonical[weld]],weights),'moving seam')
    pts = np.broadcast_to(xyz,(FRAMES,*xyz.shape)).copy()
    for b in range(COUNT):
        vertices, columns = np.where((joints==b)&(weights>0))
        if not len(vertices):
            continue
        x = xyz[vertices]
        transform = matrices[:,b]
        if np.max(abs(transform-np.eye(4,3)))<1e-8:
            continue
        dx = x @ (transform[:,:3]-np.eye(3)) + transform[:,None,3]
        pts[:,vertices] += dx * weights[vertices,columns][None,:,None]
    error = norm(pts[[0,-1]]-xyz).max()
    maximum = norm(pts-xyz).max(axis=0)
    require(error<.001,'return error')
    require(np.allclose(pts[0],pts[-1],rtol=0.,atol=.00003), 'cycle mismatch')
    di, row = h['digit'],h['row']
    # Thumb rows 0..3 include the weight-bearing pad. Its free outer
    # surface has a small pressure key, away from contact with the rifle.
    unchanged = ((di>=0)&((di!=4)|(row>3))) if not side else (di>=1)
    if side==0:
        require(maximum[:len(di)][di==4].max()<=.321, 'pad compression')
    require(maximum[:len(di)][unchanged].max()<.001,'moved grip anchor')
    face = h['faces']
    base = xyz[face]
    before = np.cross(base[:,1]-base[:,0],base[:,2]-base[:,0])
    sq = norm(before)
    require(sq.min()>1e-10,'collapsed bind')
    min_cos, min_area, max_area = 1.,1.,1.
    for block in np.array_split(pts,31):
        a,b,c = (block[:,face[:,j]] for j in range(3))
        normal = np.cross(b-a,c-a)
        area = norm(normal)
        min_cos = min(min_cos, float((np.einsum('fij,ij->fi',normal,before)/(area*sq)).min()))
        min_area = min(min_area, float((area/sq).min()))
        max_area = max(max_area, float((area/sq).max()))
    require(min_cos>0. and min_area>.25, 'reversed or collapsed face')
    worst = 0.
    for d, section in enumerate(h['sections']):
        groups = [np.where((di==d)&(row==i))[0][:(16 if i==0 or d!=0 else 32)]
                  for i in range(len(section))]
        centers = np.stack([pts[:,g].mean(1) for g in groups],axis=1)
        lengths = norm(np.diff(centers,axis=1)).sum(1)
        worst = max(worst, float(np.ptp(lengths)))
        rigid = np.concatenate([g for g,u in zip(groups,section) if u>=.785])
        distal = norm(pts[:,rigid]-pts[:,rigid[:1]])
        require(np.ptp(distal,axis=0).max()<.005, 'distal pad or nail deformed')
    require(worst<.30, 'digit length changed')
    print(('Support','Primary')[side], 'return %.7f mm, digit arc change %.4f, face dot %.3f, area %.3f..%.3f' %
          (error,worst,min_cos,min_area,max_area))
    mount = h['mount']
    h['xyz'] = pts@mount[:3]+mount[3]
    h['weld'] = weld
    h['moving'] = maximum[face].max(1)>.0005


def bounds(x,faces):
    return np.stack((x.min(0)[faces].min(1),x.max(0)[faces].max(1)),axis=1)


def rifle_parts(channels, model):
    parts = weapon(model).copy()
    # The Control pivot in receiver coordinates combines the GLB Housing
    # and Control origins. Slide and Control use their actual node keys.
    kind = ('Slide','Control')
    bolt, trigger = (parts.pop(k) for k in kind)
    pivot = np.array([0.,25.37,112.23])
    rotate = np.array([[0.,0.,1.],[0.,1.,0.],[-1.,0.,0.]])
    control = (trigger.reshape(-1,3)-pivot) @ (rotate@channels[:,-2,:3]@rotate.T) + pivot
    travel = channels[0,-1,3,0]-channels[:,-1,3,0]
    slide = bolt.reshape(-1,3)[None,:,:]+travel[:,None,None]*np.array([0.,0.,1.])
    require(np.count_nonzero(travel>42.)==4 and travel.min()>-.001,'bolt cycle count')
    require(np.max(np.abs(channels[[0,-1],-3]-np.eye(4,3)))<1e-5,'carrier return')
    return np.concatenate(list(parts.values())),control,slide


def intersects(a, b, label):
    """Prune fixed pairs and test both directions at all 60 Hz samples."""
    same = a is b
    x, y = a['xyz'], b['xyz']
    ai, bi = a['faces'], b['faces']
    i, j = clearance.candidates(a['bounds'],b['bounds'])
    if same:
        keep = i<j
        if 'weld' in a:
            w = a['weld'][ai]
            keep &= ~(w[i][:,:,None]==w[j][:,None,:]).any(axis=(1,2))
        i,j = i[keep], j[keep]
    checked = 0
    dynamic = a['moving'][i]|b['moving'][j]
    initial = set()
    hits = 0
    for frame in range(FRAMES):
        if frame==1:
            i,j = i[dynamic],j[dynamic]
        if not len(i):
            break
        xa = x[frame if len(x)>1 else 0]
        ya = y[frame if len(y)>1 else 0]
        # Vertex bounds for the whole sweep are conservative, particularly
        # on the rotating finger. Tighten before running edge/triangle tests.
        if len(i)>2000:
            at = xa[ai]
            bt = at if same else ya[bi]
            amin, amax = at.min(1), at.max(1)
            bmin, bmax = (amin, amax) if same else (bt.min(1),bt.max(1))
            keep = np.ones(len(i),bool)
            for k in (0,2,1):
                keep &= (amin[i,k]<=bmax[j,k]) & (bmin[j,k]<=amax[i,k])
            u,v = i[keep],j[keep]
        else:
            u,v = i,j
        if not len(u):
            continue
        tx,ty = xa[ai[u]], ya[bi[v]]
        checked += len(u)
        hit = clearance._pierces(tx,ty) | clearance._pierces(ty,tx)
        if not hit.any():
            continue
        pairs = set(zip(u[hit].tolist(),v[hit].tolist()))
        if frame==0 and same:
            initial = pairs
        new = pairs-initial
        if new and hits==0:
            print(label, 'first new crossing', frame, sorted(new)[:4])
        hits += len(new)
    print(label, 'tested',checked, 'inherited',len(initial), 'new',hits,flush=True)
    require(not hits, 'new crossing in '+label)


def mesh(xyz, moving):
    xyz = xyz.reshape(len(xyz),-1,3)
    ids = np.arange(xyz.shape[1]).reshape(-1,3)
    return dict(xyz=xyz,faces=ids,moving=np.full(len(ids),moving,dtype=bool),bounds=bounds(xyz,ids))


def check(folder):
    hands, channels = read(folder)
    for i,hand in enumerate(hands):
        skin(hand,channels[:,i*COUNT:(i+1)*COUNT],i)
        hand['bounds']=bounds(hand['xyz'],hand['faces'])
    fixed, control, bolt = rifle_parts(channels,'korven_holo')
    bare = weapon('korven')
    fitted = weapon('korven_holo')
    require(all(k in fitted and f.shape==fitted[k].shape and np.allclose(f,fitted[k],atol=1.e-4)
                for k,f in bare.items()),'iron-sight model differs')
    for tag,obj in [('rifle',mesh(fixed[None],False)), ('Control',mesh(control,True)), ('Slide',mesh(bolt,True))]:
        for side,h in enumerate(hands):
            intersects(h,obj,tag+' vs '+str(side))
    intersects(*hands,'between hands')
    for side,h in enumerate(hands):
        intersects(h,h,'self '+str(side))
    # Report the actual gap instead of claiming contact when the original
    # K20 knuckle cannot reach the trigger. Keep the primary grip fixed.
    right=hands[1]
    index=np.flatnonzero(right['digit']==0)
    root=right['xyz'][0,index[right['row'][index]==0][:16]].mean(0)
    nearest_control=control[0].reshape(-1,3,3)
    closest=clearance.closest(np.broadcast_to(root,(len(nearest_control),3)),nearest_control)[0]
    print('Knuckle to Control %.2f mm' % norm(closest-root).min())
    for frame in (0,120,132,150,300):
        fingertips=right['xyz'][frame,index[right['row'][index]>=14]]
        t=control[frame].reshape(-1,3,3)
        p=np.repeat(fingertips,len(t),axis=0)
        q=clearance.closest(p,np.tile(t,(len(fingertips),1,1)))[0]
        print('Index sample gap frame %d %.2f mm' % (frame,norm(p-q).min()))
    print('PASS  All 301 grip samples, both sights, no new intersections')


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('receipt',type=Path,help='The sweep report directory')
    check(parser.parse_args().receipt)
