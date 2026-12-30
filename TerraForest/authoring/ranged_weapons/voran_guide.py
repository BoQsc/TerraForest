# SPDX-License-Identifier: 0BSD
"""Build and check the isolated F267 hand construction guides, in mm.

Original 3D guide data CC0-1.0. See NOTICE.md for source identities.
The registered camera is independent of the saved F267 player camera.
Only --write replaces the three authored OBJ sets. No runtime inputs change.
"""
import argparse
import hashlib
import json
from pathlib import Path
import re
from functools import lru_cache

import numpy as np
from static_fit import pose, project, rotation, weapon, chart, unit, wrist, HERE, CURRENT, Y, Z
import static_clearance as clearance


CAL=[[-100.487675,124.002568,389.229489],[-91.440780,36.126351,-215.763611],42.672945,0.828363]


# Control triples are reference pixel centres and estimated camera depth in
# millimetres. They mark visible arcs, not a tracing of the far hand.
# A separate 3D section set provides the hidden grip and joint landmarks.
OUTER = [
    [(1029,585,416),(1022,576,418),(1014,571,417),(1007,570,414.5),
     (997,572,413),(989,578,411),(984,586,409),(981,599,405),
     (981,613,400),(982,629,402),(983,645,399),(977,657,399),
     (970,673,402),(963,686,409),(955,707,414),(952,724,415),
     (955,751,407),(958,778,393),(961,803,374),(959,821,365),
     (953,840,356),(944,857,349),(934,876,342),(922,901,334),
     (909,923,328),(896,941,322)],
    [(1029,585,393.6),(1037,585,393),(1047,588,392),(1057,594,389),
     (1067,604,384),(1077,615,378),(1085,630,368),(1095,640,358),
     (1110,645,351),(1125,648,349),(1144,645,348),(1165,640,348),
     (1176,635,351),(1179,626,355),(1186.7,614,361),(1186.5,594,375),
     (1184,579,395)],
]
# Behind the slide the edge above returns around the hidden side.
KNUCKLE = [
    (1184,579,395),(1191,585,397),(1206,604,397),(1216,613,394),
    (1231,620,390),(1239,631,386),(1244,646,382),(1245,661,380),
    (1253,671,379),(1260,680,378),(1263,694,377),(1261,711,376),
    (1260,727,373),(1260,750,361),(1261,770,344),(1264,787,318),
    (1271,804,292),(1279,815,278),(1299,830,264),(1324,850,249),
    (1354,870,237),(1384,891,226),(1420,915,215),(1457,941,205)
]
# The right thumb passes in front. The support-side border is behind it.
SEAM = [
    (1029,585,393.6),(1021,586,391),(1015,592,388),(1011,598,386),
    (1008.5,607,382),(1009,619,377),(1011,631,369),(1015,644,360),
    (1020,653,372),(1029,664,363),(1036,676,354),(1040,694,346),
    (1045,709,337),(1052,722,334),(1055,735,331),(1057,748,327),
    (1060,762,324),(1064,776,320),(1069,790,316),(1075,804,311),
    (1080,814,307),(1087,826,302),(1096,838,296),(1103,850,290),
    (1106,863,284),(1107,877,277),(1111,893,271),(1115,910,264),
    (1124,925,258),(1142,941,253)
]
# The near and far lips have independent depths at the shared boundary.
LIP = [
    (1029,585,416),(1020,588,411),(1012,599,405),(1009,612,399),
    (1011,631,393),(1019,652,387),(1034,672,380),(1040,694,374),
    (1052,722,369),(1058,751,366),(1065,780,362),(1074,802,360),
    (1087,826,357),(1099,849,355),(1104,872,351),(1100,897,344),
    (1099,922,334),(1093,941,329)
]
# Only the exposed portions of the nail walls and lunulae can be placed
# optically. Depth follows a curved distal pad, with a different roll per side.
NAIL = [
    [(985,606),(983.8,599),(985.5,588),(991,580),(999,576),
     (1009,575),(1015,578),(1019,585),(1019,589),(1014,592),
     (1006,596),(997,601),(990,607)],
    [(1011,620),(1009,611),(1011,600),(1016,593),(1024,589),
     (1034,588),(1041,591),(1044,598),(1042,602),(1035,604),
     (1028,608),(1023,614),(1019,620),(1015,623)]
]
FOLDS = [
    [[(983,635,400),(988,630,398),(996,627,397),(1003,625,397),(1010,625,397)],
     [(982,652,399),(990,647,395),(1003,644,392),(1015,644,391)],
     [(968,680,404),(974,691,392),(983,710,379),(996,736,367),
      (1004,758,360),(1008,785,356),(1008,811,352),(1004,831,349)],
     [(959,802,375),(973,798,361),(995,796,354),(1018,797,351),
      (1042,802,352),(1062,810,356),(1087,827,357)],
     [(951,842,355),(970,836,344),(1001,832,339),(1033,834,337),
      (1064,839,341),(1084,846,348),(1100,854,354)]],
    [[(1013,635,378),(1019,628,375),(1031,620,373),(1042,614,373),(1055,611,374),(1072,614,376)],
     [(1022,656,368),(1031,648,363),(1044,641,362),(1060,636,362),(1074,634,364),(1088,636,365)],
     [(1079,618,373),(1089,648,347),(1105,663,335),(1130,679,322),
      (1150,699,313),(1162,727,303),(1166,753,292),(1165,778,282)],
     [(1060,761,324),(1086,754,302),(1125,749,289),(1168,747,295),
      (1201,750,310),(1239,759,334),(1262,777,337)],
     [(1075,805,311),(1095,796,289),(1124,789,276),(1160,784,273),
      (1200,786,278),(1242,796,283),(1271,807,289)]]
]
# These are projected joint axes, independent of the nail curves. The
# depth seeds are adjusted to preserve all three measured F267 link lengths.
AXES = [
    [[1001,751,382],[1011,682,388],[1011.17,623.03,403],[1003.84,571.70,416]],
    [[1115,694,340],[1068,662,356],[1046.94,631.73,376],[1023.08,592.06,390]]
]


def control(key):
    source=(HERE/'weapon_poses.gd').read_text(encoding="utf-8")
    chunk=source.split("const VORAN_"+key+":=",1)[1].split("\nconst ",1)[0].split('#')[0].strip()
    chunk=re.sub(r'Vector3\((.*?)\)',r'[\1]',chunk)
    return json.loads(chunk)

@lru_cache(maxsize=2)
def data(side):
    name,origin,orientation,angles=control("RIGID")[side]
    suffix='RIGID_'+('PRIMARY_' if side else 'SUPPORT_')
    palm,arm,roll=[control(suffix+k) for k in ('PALM','ARM','ROLL')]
    points,faces,rings,c=pose(name,side,angles,origin,orientation,palm,arm,roll)
    return dict(p=points,f=faces,r=rings,c=c,name=name)


def basis(camera):
    eye,aim,fov,roll = camera
    z=unit(np.subtract(aim,eye))
    x=unit(np.cross(z,Y))
    return rotation(Z,-roll)@np.array([x,np.cross(z,x),z])

def ray(camera,uvd):
    f=470.5/np.tan(np.deg2rad(camera[2]*.5))
    uvd=np.asarray(uvd)
    x=uvd.copy().astype(float)
    x[...,:2]=(uvd[...,:2]-[836.,470.5])/[f*(1672/941)*(720/1280),f]
    x[...,2]=1.
    return camera[0]+x@basis(camera)*uvd[...,2:3]


def thumb_axes(side,centers):
    target=data(side)['c'][4][[0,3,7,-1]]
    length=np.linalg.norm(np.diff(target,axis=0),axis=-1)
    screen=np.array(centers[side],float)
    def constrain(depth):
        p=screen.copy();p[:,2]=depth
        return np.linalg.norm(np.diff(ray(CAL,p),axis=0),axis=-1)-length
    d=screen[:,2].copy()
    for _ in range(10):
        res=constrain(d)
        j=np.column_stack([(constrain(d+x)-res)*1e3 for x in np.eye(4)*1e-3])
        d+=np.linalg.lstsq(j,-res,rcond=None)[0]
    screen[:,2]=d
    return ray(CAL,screen)


def path(knots, closed=False, steps=6):
    """Centripetal Catmull-Rom in XYZ. Keep every knot, even around the nail."""
    p=np.asarray(knots,float)
    if closed:
        p=np.vstack([p[-1:],p,p[:2]])
    else:
        p=np.vstack([2*p[0]-p[1],p,2*p[-1]-p[-2]])
    t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(p,axis=0),axis=1)**.5)]
    out=[]
    for i in range(1,len(p)-2):
        a,b,c,d=t[i-1:i+3]
        q,r,s,v=p[i-1:i+3]
        u=np.linspace(b,c,steps,endpoint=False)[:,None]
        f=((b-u)*q+(u-a)*r)/(b-a)
        g=((c-u)*r+(u-b)*s)/(c-b)
        h=((d-u)*s+(u-c)*v)/(d-c)
        m=((c-u)*f+(u-a)*g)/(c-a)
        n=((d-u)*g+(u-b)*h)/(d-b)
        out.append(((c-u)*m+(u-b)*n)/(c-b))
    if not closed:out.append(p[-2:-1])
    return np.vstack(out)


def thumb_form(a,r):
    b=a[3]-a[2]
    n=unit(b)
    Q=np.eye(3)/r**2+np.outer(n,n)*(1/(b@b)-1/r**2)
    return Q

def shell(a,r,uv,tangent=False):
    # Intersect the reference rays with a half ellipsoid on the distal link.
    Q=thumb_form(a,r)
    eye=np.asarray(CAL[0])
    x=eye-a[2]
    d=ray(CAL,np.c_[uv,np.ones(len(uv))])-eye
    qa=np.sum(d@Q*d,1)
    qb=d@(Q@x)
    z=-qb/qa
    if tangent:return z
    p=eye+z[:,None]*d
    sq=np.sum((p-a[2])@Q*(p-a[2]),1)
    z0=z-np.sqrt(np.maximum(0,(1.-sq)/qa))
    return eye+z0[:,None]*d,sq

def nail_path(side,a,r):
    # The nail follows the near surface, including its lateral curvature.
    p,sq=shell(a,r,path(NAIL[side],True))
    if sq.max()>=1. or ((p-a[2])@unit(a[3]-a[2])).min()<=0.:
        raise ValueError('Nail off distal pad')
    return p


def band(center,normal,width,thickness):
    a=unit(np.cross(unit(normal),basis(CAL)[2]))
    b=unit(np.cross(unit(normal),a))
    phi=np.arange(48)[:,None]*np.pi/24
    return center+a*width*np.cos(phi)+b*thickness*np.sin(phi)


def guides(side):
    hand=data(side)
    result={}
    def add(key,p,closed=False):
        result[key]=(p,closed)
    def curve(key,marks):
        add(key,path(ray(CAL,marks)))
    axis=thumb_axes(side,AXES)
    radius=(10.23,10.43)[side]
    outer=np.array(OUTER[side],float)
    seam=np.array(SEAM if side else LIP,float)
    for marks,n in [(outer,6 if side else 9),(seam,8 if side else 1)]:
        # Use the silhouette tangent depth, not the closest intercept.
        marks[:n,2]=shell(axis,radius,marks[:n,:2],tangent=True)
    curve('Edge_Web' if side else 'Edge_Profile',outer)
    if side:curve('Edge_Profile',KNUCKLE)
    curve('Seam_Overlap' if side else 'Behind_Overlap',seam)
    add('Nail_Thumb',nail_path(side,axis,radius),True)
    for label,pts in zip(['Fold_IP','Fold_Proximal','Pad_Ridge','Palm_Arch','Palm_Heel'],FOLDS[side]):
        curve(label,pts)
    add('Axis_Thumb',axis)
    for j,(label,w,h) in enumerate([('Base',15.8,14.4),('MCP',11.9,11.4)]):
        direction=axis[j+1]-axis[max(0,j-1)]
        add('Ring_Thumb_'+label,band(axis[j],direction,w,h),True)
    vec=axis[3]-axis[2]
    for label,u in [('IP',0.),('Pulp',.52),('Tip',.84)]:
        rad=radius*np.sqrt(1.-u*u)
        add('Ring_Thumb_'+label,band(axis[2]+vec*u,vec,rad,rad),True)
    for i,k in enumerate((0,12,24,36)):
        stations=[result['Ring_Thumb_'+s][0][k] for s in ('Base','MCP','IP')]
        alpha=np.linspace(0,np.pi/2,24)[1:,None]
        tip=axis[2]+np.sin(alpha)*vec+np.cos(alpha)*(stations[-1]-axis[2])
        add('Rail_Thumb_'+str(i+1),np.vstack([path(stations,steps=12),tip]))
    p=hand['p']
    source=chart(hand['name'])[0]
    for label,y in [('Wrist',-5.),('Cuff',-27.)]:
        idx=np.where(abs(source[:921,1]-y)<.1)[0]
        add('Base_'+label,path(p[idx],True,3),True)
    roots=[]
    for finger,name in enumerate(('Index','Middle','Ring','Little')):
        c=hand['c'][finger]
        roots.append(c[0])
        add('Wrap_'+name,path(c,steps=3))
        for label,j in [('PIP',3),('DIP',7)]:
            if finger==0:
                # The denser index has its .409 and .704 stations at 6 and 14.
                j={'PIP':6, 'DIP':14}[label]
            sec=p[hand['r'][finger][j]]
            add('Joint_'+name+'_'+label,path(.94*sec+.06*c[j],True,3),True)
    add('Base_Knuckles',path(roots))
    return result


def crosses(point,closed,t):
    v=np.vstack([point,point[0]]) if closed else point
    a,b=v[:-1],v[1:]
    i,j=clearance.candidates(np.stack([np.minimum(a,b),np.maximum(a,b)],axis=1),np.stack([t.min(1),t.max(1)],axis=1))
    e=np.stack([a[i],b[i],a[i]],axis=1)
    return np.unique(i[clearance._pierces(e,t[j])])


GLB = 'aa1b99408b9987e8efe1ff7dc8c86a004b2f7bb024ad51be5ec76d4cbba87b2f'
PISTOL = 'c9961008b9d254f1da5b524410b3b57d0d19148e0d76e3ecb6085dd47b4be866'
REF = 'd255f8c1030bcd97de3afe097e2a3802a7ca5ce18da7693ace70b9f23c7759ea'
LOCAL = ('voran_left_guide.obj', 'voran_right_guide.obj')
ASSEMBLY = 'voran_guide.obj'

def require(ok, label):
    if not ok:
        raise ValueError(label)


def digest(f):
    return hashlib.sha256(f.read_bytes()).hexdigest()


def mount(side):
    name,origin,orientation,_=control('RIGID')[side]
    suffix='RIGID_'+('PRIMARY_' if side else 'SUPPORT_')
    arm,roll=[control(suffix+k) for k in ('ARM','ROLL')]
    b,_=wrist(side,orientation,arm,roll)
    o=np.array(origin)*([1,1,1] if side else [-1,1,1])-b@np.array([0.,60.,-13.])
    return b,o


def obj_text(pair,local=None):
    mounted=local is None
    frame='VORAN model' if mounted else ('left' if local==0 else 'right')+' wrist'
    result=['# SPDX-License-Identifier: CC0-1.0',
            '# TerraForest contributors with Codex. F267 pistol reference guides.',
            '# '+frame+' coordinates, metres. Godot +Y up, sight toward -Z.',
            '# survivor.glb '+GLB,
            '# Edge, Seam and Nail are targets. Hidden finger stations are F267.']
    n=1
    for side in ([0,1] if mounted else [local]):
        tag=('L','R')[side]
        result.append('o VORAN_'+('Support' if not side else 'Primary'))
        b,o=mount(side)
        for label,(pts,loop) in pair[side].items():
            result.append('g '+tag+'_'+label)
            v=pts if mounted else (pts-o)@b
            result.extend('v %.9f %.9f %.9f'%tuple(row/1000) for row in v)
            ids=list(range(n,n+len(v)))
            if loop:ids.append(ids[0])
            result.append('l '+' '.join(str(i) for i in ids))
            n+=len(v)
    return '\n'.join(result)+'\n'


def parse(filename):
    data=(HERE/filename).read_text(encoding='ascii')
    require(GLB in data and data.startswith('# SPDX-License-Identifier: CC0-1.0'),'provenance')
    pair=[{},{}]
    verts=[]
    at=0
    key=None
    for line in data.splitlines():
        bits=line.split()
        if not bits or bits[0] in ('#','o'): continue
        if bits[0]=='v':
            require(len(bits)==4,'point')
            verts.append([1000*float(x) for x in bits[1:]])
        elif bits[0]=='g':
            require(key is None,'group')
            side=('L','R').index(bits[1][0])
            key=bits[1][2:]
            require(key not in pair[side],'duplicate curve')
        elif bits[0]=='l':
            indexes=list(map(int,bits[1:]))
            loop=indexes[-1]==indexes[0]
            if loop:indexes.pop()
            require(key and len(indexes)>=3 and indexes==list(range(at+1,len(verts)+1)),'polyline')
            pair[side][key]=(np.asarray(verts[at:]),loop)
            key=None
            at=len(verts)
        else:
            raise ValueError('Unexpected OBJ record')
    require(key is None and at==len(verts),'unreferenced vertex')
    return pair


def sample_error(uv,lines):
    """Distance from each pixel landmark to the projected segments."""
    v=uv[:,None]-lines[None,:-1]
    d=np.diff(lines,axis=0)
    t=np.clip((v*d).sum(-1)/np.maximum((d*d).sum(-1),1.e-10),0.,1.)
    return np.linalg.norm(v-d*t[:,:,None],axis=-1).min(1)


def check_images(pair,ref):
    # Independent row scan. Never write the private comparison source.
    from PIL import Image
    require(digest(ref)==REF,'Only the registered 1672 by 941 pistol reference is supported.')
    pixels=np.asarray(Image.open(ref).convert('RGB')).astype(float)
    require(pixels.shape==(941,1672,3),'reference size')
    r,g,b=pixels.transpose(2,0,1)
    mask=(r>b+17)&(r>g+4)&(r>53)
    for side in (0,1):
        p=pair[side]['Edge_Profile'][0]
        line=project(CAL,p)[:,:2]
        rows=np.arange(581 if side else 571,941)
        x=mask[rows].shape[1]-mask[rows,::-1].argmax(1) if side else mask[rows].argmax(1)
        err=sample_error(np.c_[x,rows+.5],line)
        print('Outer edge',side,'rows',len(err),'median, p95, worst px',np.round(np.percentile(err,[50,95,100]),3))
        require(np.percentile(err,95)<2. and err.max()<4.,'edge mismatch')
    p=pair[1]['Seam_Overlap'][0]
    line=project(CAL,p)[:,:2]
    rows=np.arange(600,881)
    center=np.interp(rows+.5,line[:,1],line[:,0])
    x=np.arange(-7,8)+np.rint(center[:,None]).astype(int)
    dark=x[np.arange(len(x)),r[rows[:,None],x].argmin(1)]
    err=sample_error(np.c_[dark+.5,rows+.5],line)
    print('Visible overlap valley median and p95 px',np.round(np.percentile(err,[50,95]),3))
    require(np.median(err)<2 and np.percentile(err,95)<4.5,'overlap mismatch')


def check(pair,source=None):
    require(digest(HERE/'clyoan/voran.glb')==PISTOL,'wrong pistol')
    t=np.concatenate(list(weapon('voran').values()))
    # Survey the front and rear dots in the unaltered F267 frame at their
    # local sight depths. These are independent of all hand controls.
    marks=ray(control('ALTERNATE_CAMERA'),np.array([[1052.81,477.15,525.4],
              [1120.52,534.62,382.45],[1149.32,533.67,382.45]]))
    errors=np.linalg.norm(project(CAL,marks)[:,:2]-[[1051.5,474],[1127.,538.65],[1154.8,538.62]],axis=1)
    require(errors.max()<1.25,'camera registration')
    print('Sight residuals in reference pixels',errors.round(3))
    for side in (0,1):
        b,o=mount(side)
        group=pair[side]
        loc=parse(LOCAL[side])[side]
        require(len(group)==33+side and list(group)==list(loc),'curve inventory')
        if source:require(list(source[side])==list(group),'source inventory')
        mismatch=0.
        for key,(p,closed) in group.items():
            local,loop=loc[key]
            require(loop==closed and p.shape==local.shape and np.isfinite(p).all(),key)
            mismatch=max(mismatch,float(np.linalg.norm(local@b.T+o-p,axis=-1).max()))
            require(np.linalg.norm(np.diff(p,axis=0),axis=-1).min()>.0001,'collapsed '+key)
            if source:
                authored,is_loop=source[side][key]
                require(closed==is_loop and np.max(np.abs(p-authored))<.000003,'stale '+key)
            require(not crosses(p,closed,t).size,'pistol crossing '+key)
        require(mismatch<.000003,'mount mismatch')
        axis=group['Axis_Thumb'][0]
        lens=np.linalg.norm(np.diff(axis,axis=0),axis=1)
        if source:
            orig=data(side)['c'][4][[0,3,7,-1]]
            require(np.max(np.abs(lens-np.linalg.norm(np.diff(orig,axis=0),axis=1)))<.00001,'link lengths')
        nails=group['Nail_Thumb'][0]
        q=nails-axis[2]
        form=thumb_form(axis,(10.23,10.43)[side])
        require(np.max(abs(np.sum((q@form)*q,axis=1)-1))<.00001,'nail on pad')
        require(np.min(q@unit(axis[3]-axis[2]))>0,'nail direction')
        for name,targets in [('Edge_Profile',KNUCKLE if side else OUTER[0]),('Nail_Thumb',NAIL[side]),
                             ('Seam_Overlap' if side else 'Behind_Overlap',SEAM if side else LIP)]:
            v=project(CAL,group[name][0])[:,:2]
            err=sample_error(np.asarray(targets)[:,:2],v)
            require(err.max()<.05,'registration '+name)
        print(('Left','Right')[side],len(group),'curves, length mm',lens.round(3),'mount mm',round(mismatch,7))
    print('No guide segments pierce the pistol')


if __name__=='__main__':
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--write',action='store_true',help='Rebuild the editable OBJ sources from the control points.')
    parser.add_argument('--geometry-only',action='store_true',help='Validate the delivered files without a fitted survivor.')
    parser.add_argument('--reference',type=Path,help='Optional supplied image for an independent edge check with Pillow.')
    a=parser.parse_args()
    if a.write and a.geometry_only:parser.error('Rebuilding requires the fitted source.')
    source=None
    if not a.geometry_only:
        require(digest(CURRENT)==GLB,'wrong fitted survivor')
        source=list(map(guides,[0,1]))
    if a.write:
        for i,k in enumerate(LOCAL):
            (HERE/k).write_bytes(obj_text(source,i).encode('ascii'))
        (HERE/ASSEMBLY).write_bytes(obj_text(source).encode('ascii'))
    pair=parse(ASSEMBLY)
    check(pair,source)
    if a.reference:check_images(pair,a.reference)
