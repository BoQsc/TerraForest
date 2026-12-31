# SPDX-License-Identifier: 0BSD
"""Offline hand study in the survivor's fitted space. Shape data CC0-1.0.

The source is read-only. Work from the physical vertices once, carry each
welded copy with its master, and leave all grip centres and nail plates in
place. The bounded review can apply a transient difference to its own reader
before fitting any prop. There are no weapon, camera or player inputs.
"""
from hashlib import sha256
import struct
import sys
import zlib

from bind_audit import np, strips, welded, crossings, block, fitted
from handoff import SOURCE

ORIGIN = "b3006ed3a996f7e9e1a38b34abccda53514496e91e519fe7416644be8ab4939c"


def ease(a,b,x):
    t = np.clip((x-a)/(b-a),0.,1.)
    return t*t*(3.-2.*t)


def hill(x,centre,radius):
    return np.exp(-((x-centre)/radius)**2)


def length(v):
    return np.linalg.norm(v,axis=-1)


def unit(v):
    return v / np.maximum(length(v)[...,None],1.e-15)


def dot(a,b):
    return np.einsum("...i,...i->...",a,b)


def palm_shape(v, shaft, sockets):
    """Wrist millimetres. Positive X is the thumb, negative Z faces the palm."""
    x,y,z = v.T
    pad = ease(3.,-17.,z)
    elbow = ease(-245.,-190.,y)
    arm = elbow*ease(-6.,-38.,y)
    # Offset the radial and ulnar muscle bellies. Flatten the shaft approaching
    # the wrist and bring out the two longitudinal tendons on the palm side.
    muscle = hill(y,-162.,64.)
    taper = hill(y,-44.,39.)
    radial = ease(-20.,27.,x)
    u = arm * ((.04-.057*radial)*muscle-.016*taper)*x
    w = arm * ((.056-.043*pad)*muscle-.025*taper)*z
    u += arm*(.85*muscle-.50*taper)
    w -= arm*(.35*muscle-.40*taper)
    # Carry the flexor ridge toward the wrist. The fuller ulnar bank ends
    # before the heel. Its crest is separate from the proximal extensor.
    ulnar = ease(6.,-20.,x) * hill(y,-90.,54.) * arm
    w += 3.75*ulnar*ease(-8.,19.,z)
    u -= 2.45*ulnar
    w -= 2.40*arm*hill(x,8.5-.066*y,10.)*hill(y,-50.,51.)*pad
    front = pad*elbow*ease(9.,-16.,y)*ease(-31.,-21.,x)*hill(y,-50.,81.)
    w -= front*(1.05*hill(x,9.5-.077*y,5.) + 1.35*hill(x,-4.+.071*y,4.2)
                - .73*hill(x,1.3,5.) + 2.30*hill(x,-16.5+.058*y,5.1))
    # Radial and ulnar styloids are offset, away from the little-side heel.
    u += .89*hill(y,-17.,18.)*ease(15.,29.,x)*ease(8.,0.,y)
    u -= 1.30*hill(y,-22.,17.)*ease(-13.,-29.,x)*ease(-6.,-15.,y)
    if not shaft:
        # Keep the outer heel, web and flat metacarpal contact bed intact.
        thumb = (ease(-10.,16.,x)*ease(40.,22.,x)*ease(-22.,21.,y)
                 * ease(61.,24.,y)*ease(4.,-17.,z))
        crown = hill(x,17.+.12*y,18.)*hill(y,22.,27.)
        w -= 4.65*thumb*crown
        u += 1.85*thumb
        # The thenar mass continues onto the radial side before the socket.
        # Taper it across the central palm instead of adding a circular lump.
        side = ease(4.,25.,x)*ease(9.,-16.,z)*hill(y,4.,28.)
        w -= 3.65*side
        u += 1.90*side
    # Leave every thumb and finger attachment edge where its grip expects it.
    distance = np.min(length(v[:,None]-v[None,sockets]), axis=1)
    fade = ease(0.,18.,distance)
    if not shaft:
        fade *= 1.-ease(-16.,-27.,x)*ease(-22.,-6.,y)
    return v+np.stack((u,np.zeros_like(u),w),axis=1)*fade[:,None]


def thumb_shape(rings):
    """Keep the original web, joint centres, distal pad and nail dimensions."""
    centre = rings.mean(1)
    v = rings-centre[:,None]
    # Subtle transverse knuckle, narrower proximal neck, full IP.
    width = np.array([1.,1.,.98,.986,.932,.889,.951,1.01,.977,1.,1.,1.,1.,1.,1.])
    # Make the dorsal and palmar outlines distinct. Centre the displacement
    # per section so the solver still sees all the same bone intervals.
    dorsal = unit(v[:,12]-v[:,4])
    score = dot(unit(v),dorsal[:,None,:])
    ridge = (hill(np.arange(15),3.,1.)+.83*hill(np.arange(15),7.,.85))
    offset = (np.maximum(score,0.)**3*ridge[:,None]*1.04)[...,None]*dorsal[:,None,:]
    delta = v*(width[:,None,None]-1.)+offset
    # The short edges under the MCP must fold around handles without
    # crossing. Keep the compressed flexion surface and its pad anchored.
    spokes = np.cos((np.arange(16)-4)*np.pi/8.)
    # Protect the flexor and index-facing contact sectors across all grips,
    # including the short closure of the final phalanx against the index.
    free = np.ones((15,16,1))
    free[:,2:10]=0.
    free[6:9,10:12]=0.
    delta *= free
    balance = (1.-.6*abs(spokes)**3)[None,:,None]*free
    delta -= balance*(delta.sum(1,keepdims=True)/balance.sum(axis=1,keepdims=True))
    delta[:2]=0.
    delta[9:]=0.
    return rings+delta


def forearm_chart(uv, physical):
    """Match texture density to the uneven wrist rings on each side.

    Keep both longitudinal seam columns and both ends of the strip. Use the
    anatomical loop length along each half so that a broad side does not
    magnify individual hairs. Leave all y coordinates and hand UVs alone.
    """
    new = uv.copy()
    for k in range(4,13):
        row = np.arange(40)+40*k
        for half in [np.arange(-2,19)%40, np.arange(38,17,-1)]:
            j = row[half]
            xyz = physical[j]
            dist = np.r_[0.,np.cumsum(length(np.diff(xyz,axis=0)))]
            low,high = uv[j[[0,-1]],0]
            target = low+(high-low)*dist/dist[-1]
            y = xyz[:,1].mean()
            fade = ease(-252.,-196.,y)*ease(1.,-33.,y)
            new[j,0] += .93*fade*(target-uv[j,0])
    return new


def colour(uv2, palm, shaft, h, chart, thumb):
    """Feather the wrist's palm blend. Keep its pigment, texture coordinates
    and skin atlas. Use the shaft chart's own nail roughness on the open thumb.
    """
    new = uv2.copy()
    y = palm[:,1]
    row = uv2[:len(y),1]
    amount = np.floor(abs(row))
    scale = .27+.73*ease(1.,22.,y)
    dst = np.rint(amount*scale)-amount
    new[:len(y),1] += np.sign(row)*dst
    if not shaft:
        # The right and left thumbs have the same topology on both charts.
        # Use the existing nail and skin island, stripping the shaft pressure
        # tint, which otherwise darkens the tip of a free, uncompressed hand.
        start = h["original"]-241
        source = chart[start:start+241]
        flag = source[:,1]<0.
        if flag.sum()!=8:
            raise ValueError("Unrecognised thumb plate")
        strip = new[thumb:thumb+241]
        detail = source[80:]
        mix = np.floor(abs(detail[:,1]))/255.
        gain = np.rint(255.+mix*76.)
        strip[80:,0] = np.where(mix>.14,-1.,1.)*(gain+abs(detail[:,0])%1.)
        strip[80:,1] = detail[:,1]
        for j, i in enumerate(h["thumb"]):
            if i>=start+80:new[j-len(h["thumb"])] = strip[i-start]
    return new


def normals(p, f):
    a,b,c = np.moveaxis(p[f],1,0)
    return np.cross(b-a,c-a)


def transport(p,q,n,f,changed):
    """Carry the fitted skin normals by the local change in area normal."""
    src,dst = normals(p,f),normals(q,f)
    metrics = [np.min(length(dst)/length(src)), np.min(dot(unit(src),unit(dst)))]
    for a,b in [(0,1),(1,2),(2,0)]:
        ratio = length(q[f[:,a]]-q[f[:,b]])/length(p[f[:,a]]-p[f[:,b]])
        metrics += [ratio.min(),ratio.max()]
    def surface(norm):
        s = np.zeros_like(p)
        for i in range(3):
            np.add.at(s,f[:,i],norm)
        return unit(s[changed])
    a,b = surface(src),surface(dst)
    axis = np.cross(a,b)
    r = np.cross(axis,n[changed])
    out = n.copy()
    out[changed] = unit(n[changed]+r+np.cross(axis,r)/(1.+dot(a,b))[:,None])
    return out, np.array([min(metrics[2::2]),max(metrics[3::2]),*metrics[:2]])


def floats(buf,ref,d=3):
    return np.frombuffer(block(buf,ref),"<f4").astype(float).reshape(-1,d)


def rewrite(h,raw,strict=True,collision=False):
    """Rebuild only authored skin channels, leaving topology, skeleton,
    contacts, body and motions byte-exact. Validate each stored pose."""
    result = bytearray(raw)
    def write(ref, data):
        start,size = ref
        encoded = data.astype("<f4").tobytes()
        if len(encoded)!=size:
            raise ValueError("Unexpected chart length")
        result[start:start+size] = encoded
    metrics={}
    for name,s in [("Relaxed",h["base"]),("PowerGrip",h["closed"]),("Slide",h["feed"]),*h["poses"].items()]:
        shaft = name in ("PowerGrip","Slide")
        root = h["closed" if shaft else "base"]
        axis = np.array([1. if s.get("left") else -1.,1.,1.])
        p = 1000.*floats(raw,s["v"])*axis
        n = floats(raw,s["n"])*axis
        index = np.frombuffer(block(raw,root["i"]),"<i4").reshape(-1,3)
        sizes,faces,digits = welded(h,shaft,p,index)
        _,masters,inv = np.unique(p,axis=0,return_index=True,return_inverse=True)
        master = masters[inv]
        rings = list(strips(h,shaft))
        first = rings[0][0].start
        thumb = rings[4][0].start
        q = p.copy()
        seats = faces[(faces.min(axis=1)<first)&(faces.max(axis=1)>=first)]
        sockets = np.unique(seats[seats<first])
        q[:first] = palm_shape(p[:first],shaft,sockets)
        if not shaft:
            r = slice(thumb,thumb+240)
            q[r] = thumb_shape(p[r].reshape(15,16,3)).reshape(240,3)
        q = q[master]
        q = (q*.001).astype("<f4").astype(float)*1000.
        changed = (p!=q).any(1)&(master==np.arange(len(p)))
        m, limits = transport(p,q,n,faces,changed)
        m = m[master]
        check_sizes,check_faces,_ = welded(h,shaft,q,index)
        drift = max(abs(sizes-check_sizes))
        if (drift>.0001 or not np.array_equal(faces,check_faces)
                or not np.array_equal(q[thumb+144:thumb+241],p[thumb+144:thumb+241])):
            raise ValueError("Unexpected length, topology or nail change "+name)
        if not np.all(np.isfinite(m)) or not np.all(np.isfinite(q)):
            raise ValueError("Nonfinite form "+name)
        if collision:
            extra = set(map(tuple,crossings(q,faces))) - set(map(tuple,crossings(p,faces)))
            if extra:
                raise ValueError(f"{name} new intersections {len(extra)} {sorted(extra)[:3]}")
        if strict and (limits[0]<.65 or limits[1]>1.40 or limits[2]<.50 or limits[3]<=0.):
            raise ValueError(f"{name} strain {limits}")
        metrics[name]=(limits,drift,length(q-p).max(),int(changed.sum()))
        write(s["v"],q*axis*.001)
        write(s["n"],m*axis)
        if name in ("Relaxed","PowerGrip"):
            uv2 = floats(raw,root["uv2"],2)
            shaft_chart = floats(raw,h["closed"]["uv2"],2)
            c = colour(uv2,p[:first],shaft,h,shaft_chart,thumb)
            write(root["uv2"],c)
            write(root["uv"],forearm_chart(floats(raw,root["uv"],2),p[:first]))
            if not shaft:write(h["chart"],c)
    return bytes(result),metrics

def preview(path):
    """Emit a bounded, XOR-compressed review input. No alternative GLB."""
    source = SOURCE.read_bytes()
    if sha256(source).hexdigest()!=ORIGIN:
        raise ValueError("Recheck the installed hand identity")
    spec, blob = fitted(source)
    end = sum(spec["palm"])
    raw = blob[:end]
    new, metrics = rewrite(spec["hands"],raw,True,True)
    diff = np.bitwise_xor(np.frombuffer(raw,"u1"),np.frombuffer(new,"u1"))
    packed = (struct.pack("<I",end)+sha256(raw).digest()+sha256(new).digest()+
              zlib.compress(diff,6))
    if len(packed)>395*1024:
        raise ValueError("Review input exceeds its allowance")
    with path.open("xb") as f:
        f.write(packed)
    for name in ("Relaxed","Round","PowerGrip"):
        scale,length_error,offset,count = metrics[name]
        print("ITEM",name,"edited",count,"edge/area/dot",scale.round(4),"drift_mm",round(length_error,6),
              "max_mm",round(offset,3))
    print("ITEM",len(metrics),"poses, no new disjoint face pair. Authored bytes",sha256(new).hexdigest())


if __name__=="__main__":
    from pathlib import Path
    from handoff import REPORTS
    path = Path(sys.argv[1]).resolve()
    if (path.parent.parent!=REPORTS.resolve() or path.name!="form.bin"
            or not (path.parent/"run.json").is_file() or path.exists()):
        raise SystemExit("Use the admitted form review")
    preview(path)
