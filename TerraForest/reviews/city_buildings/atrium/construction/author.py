# SPDX-License-Identifier: 0BSD
"""Offline mesh authoring. Export rigid, vertex-tinted GLBs for the object importer.
Texture IDs correspond to the shared surface table in office_catalog.gd.
"""
from collections import defaultdict
import json
from math import cos, sin, pi
from pathlib import Path
from struct import pack
import sys

HERE = Path(__file__).parent
sys.path.insert(0,str(HERE.parent))
import kit
from detail import products
from joinery import fittings as art
from joinery.mesh import MODELS, Model, linear

MODELDIR = HERE / 'office' / 'models'
MODELDIR.mkdir(parents=True,exist_ok=True)
objects=[]
door_key="architecture/office_door/v1"


def write(path,data):
    if not path.exists() or path.read_bytes()!=data:
        path.write_bytes(data)


def json_asset(filename, value):
    write(HERE/"office"/filename,(json.dumps(value,indent=2)+"\n").encode())


class Asset:
    def __init__(self,name):
        self.name=name
        self.surfaces=defaultdict(lambda: [bytearray(),bytearray()])

    def append(self,model,origin=(0,0,0),dye=(1,1,1),label=0,remap=None,matrix=None,include=None):
        for source,s in MODELS[model].parts.items():
            dest=(remap or {}).get(source,source)
            raw,ids=self.surfaces[dest]
            vert={}
            pos,normal,uv,col=s.data
            for i in range(0,len(s.index),3):
                tri=s.index[i:i+3]
                if include and not include(source,[tuple(pos[j*3:j*3+3]) for j in tri]): continue
                # GLTF winding, reversed from Godot's internal surface table.
                for j in reversed(tri):
                    if j not in vert:
                        p=pos[j*3:j*3+3]
                        n=normal[j*3:j*3+3]
                        if matrix:
                            p=[sum(p[b]*matrix[4*a+b] for b in range(3)) for a in range(3)]
                            n=[sum(n[b]*matrix[4*a+b]/sum(matrix[r*4+b]**2 for r in range(3)) for b in range(3)) for a in range(3)]
                            length=sum(x*x for x in n)**.5
                            n=[x/length for x in n]
                        p=[a+b for a,b in zip(p,origin)]
                        tint=dye if model not in ("OfficeFiles","LeverArch") or source=="bookcloth" else (1,1,1)
                        c=[min(1.,a*b*col[4*j+3]) for a,b in zip(col[4*j:4*j+3],tint)]
                        u,v=uv[j*2:j*2+2]
                        if source=='indexes': u,v=(u+label%4)/4,(v+label//4)/2
                        if source=='signs': v=(v+label)/5
                        vert[j]=len(raw)//44
                        raw.extend(pack('<11f',*p,*n,u,v,*c))
                    ids.extend(pack('<H',vert[j]))

    def export(self,boxes=(),cost=104,slots=0,mount="floor"):
        from struct import iter_unpack
        parts=[]
        desc={"asset":{"version":"2.0","generator":"TerraForest 05 offline author","copyright":"CC0-1.0"},
              "scene":0,"scenes":[{"nodes":[0]}],"nodes":[{"mesh":0}],"meshes":[{"primitives":parts}],
              "accessors":[],"bufferViews":[],"materials":[]}
        data=bytearray()
        def view(raw,stride=0):
            row=dict(buffer=0,byteOffset=len(data),byteLength=len(raw))
            if stride: row.update(byteStride=stride)
            desc["bufferViews"].append(row)
            data.extend(raw)
            data.extend(bytes(-len(data)%4))
            return len(desc["bufferViews"])-1
        def add(v,offset,kind,size,**extra):
            desc["accessors"].append(dict(bufferView=v,byteOffset=offset,componentType=5123 if kind=="SCALAR" else 5126,
                                         count=size,type=kind,**extra))
            return len(desc["accessors"])-1
        count=0
        for mat,(raw,indices) in self.surfaces.items():
            if not indices: continue
            v=view(raw,44)
            n=len(raw)//44
            count+=n
            xyz=list(zip(*iter_unpack("<3f32x",raw)))
            a={"POSITION":add(v,0,"VEC3",n,min=list(map(min,xyz)),max=list(map(max,xyz))),
               "NORMAL":add(v,12,"VEC3",n),"TEXCOORD_0":add(v,24,"VEC2",n),"COLOR_0":add(v,32,"VEC3",n)}
            parts.append(dict(attributes=a,indices=add(view(indices),0,"SCALAR",len(indices)//2),material=len(parts)))
            desc["materials"].append({"name":mat,"pbrMetallicRoughness":{"metallicFactor":0,"roughnessFactor":.5}})
        desc["buffers"]=[dict(byteLength=len(data))]
        header=json.dumps(desc,separators=(',',':')).encode()
        header+=b' '*(-len(header)%4)
        blob=pack('<4sIII4s',b'glTF',2,28+len(header)+len(data),len(header),b'JSON')+header+pack('<I4s',len(data),b'BIN\0')+data
        assert 0<len(parts)<=8 and count<=32768 and len(blob)<16*2**20,(self.name,count,list(self.surfaces))
        write(MODELDIR/(self.name+".glb"),blob)
        if boxes:
            amount=max(1,len(boxes)+2)
            row=dict(id=self.name,item=9680+len(objects),name=self.name.replace('_',' ').title(),recipe=[cost,amount],
                     salvage=[cost,1],health=110,material="wood" if cost==102 else "other",mount=mount,boxes=boxes)
            if slots: row["container"]=slots
            objects.append(row)


def doors():
    art.make_doors()
    leaf=Asset("office_leaf")
    frame=Asset("surround")
    # Assign the vision lite and its trim to the swinging leaf. Keep the
    # transom, threshold, jambs and reader in the fixed surround.
    def moving(mat,tri):
        x,y,z=map(lambda c:sum(c)/3,zip(*tri))
        if mat in ("glass","powder"): return y<2
        if mat=="veneer": return True
        if mat=="nickel": return max(q[2] for q in tri)>.025 and abs(x)<.51 and y>.023
        return mat=="seal" and abs(x)<.45 and .78<y<2
    for name in ("Joinery","Glazing"):
        leaf.append(name,include=moving)
        frame.append(name,include=lambda m,t:not moving(m,t))
    leaf.append("Latch",(-.376,1.048,.036))
    leaf.append("DoorCloser",(.298,2.019,.039))
    for h in (.258,1.041,1.875): frame.append("Hinge",(.498,h,.054))
    frame.append("BadgeReader",(-.704,1.326,-.031))
    m=Model("Head")
    m.panel("trim",0,2.713,-.047,1,.572,.124,"495460")
    for j in range(10):
        m.panel("nickel",0,2.479+.052*j,.021,.926,.023,.032,"899495")
    frame.append("Head")
    leaf.export()
    frame.export([[-.57,0,-.029,.07,2.43,.083],[.50,0,-.029,.07,2.43,.083],[-.50,2.09,-.116,1,.91,.17]],mount="wall")
    for j in range(5):
        plate=Asset("room_plate_"+str(j+1))
        plate.append("Wayfinding",label=j)
        plate.export([[-.176,-.045,0,.352,.09,.017]],mount="wall")
    json_asset("office.object.json",dict(schema=1,id=door_key,name="Glazed office door",
        visual=dict(source="models/office_leaf.glb"),collision=dict(position=[-.497,.019,-.012],size=[.994,2.064,.061]),
        behavior=dict(type="hinged_door",pivot=[.498,0,.054],opening_degrees=90,zombie_breakable=True),
        recipe=dict(wood=5,metal=3),salvage=dict(wood=2,metal=1),durability=dict(health=120,material="wood")))


def records():
    art.make_shelves()
    art.make_cabinet()
    for i,name in enumerate(("bookcase","files")):
        case=Asset(name)
        case.append("BirchBookcase",remap={"trim":"seal"})
        for j in range(5):
            h=.087+.4*j
            box=(j+i)%3==0
            if box:
                case.append("ArchiveCarton",(.389,h,.153),remap={"trim":"powder"})
            for k in range(9 if box else (13+((j+i)%4))):
                tint=art.BOOKS[(k//3+j*2+i)%6 if k%4 else (j+k+i)%9]
                col=tuple(min(1.,10.6*c) for c in linear(tint))
                x=-.537+k*.068+(.025 if k>6 else 0)
                case.append("LeverArch" if j==3 and k<12 else "OfficeFiles",
                            (x,h,.161+.009*sin(k*5+j)),col,(k+3*j+i)%8)
        case.export([[-.641,0,-.194,1.282,2.092,.39]],102,12)
    cabinet=Asset("filing_cabinet")
    cabinet.append("RecordsCabinet")
    cabinet.append("ArchiveCarton",(-.26,1.895,-.084))
    cabinet.append("ArchiveCarton",(.12,1.895,-.062))
    cabinet.export([[-.549,0,-.55,1.098,1.895,.56],[-.426,1.895,-.366,.712,.264,.321]],104,16)

def furniture():
    products.prepare()
    cube=Model("Box")
    cube.panel("base",0,0,0,1,1,1)
    rod=Model("Round")
    rod.tube("base",[(0,-.5,0),(0,.5,0)],.5,sides=10)
    quad=Model("Card")
    quad.plane("base",0,0,0,1,1)
    def bake(name,offset,boxes):
        group=Asset(name)
        for (shape,material),values in kit.batches.items():
            dest={"trim":"nickel","steel":"nickel","stone":"top","rubber":"paint",
                  "fabric":"weave","print":"paint","photo":"postcard"}.get(material,material)
            for i in range(0,len(values),16):
                row=values[i:i+16]
                point=[row[4*a+3]-offset[a] for a in range(3)]
                src={"round":"Round","crock":"Round","loop":"Round","blade":"Card","twig":"Card"}.get(shape,"Box")
                group.append(src,point,row[12:15],matrix=row,remap={"base":dest})
        group.export(boxes)
        kit.batches.clear()
    # Export free-standing pieces separately. Preserve the counter's original local coordinates.
    seat,monitor,plant=products.task_seat,products.monitor,products.ficus
    products.task_seat=products.monitor=products.ficus=lambda *a:None
    try:
        products.front_desk()
        bake("reception",(-1.602,0,-5.021),[[-2,0,-1.105,3,1.12,1.124],[1,0,-1.16,1,.805,1.18]])
        products.waiting_seats()
        bake("waiting",(2.36,0,-5.332),[[-.284,0,-.927,.58,.54,1.854],[.097,.53,-.92,.214,.49,1.84]])
    finally:
        products.task_seat,products.monitor,products.ficus=seat,monitor,plant
    seat(0,0,0,0)
    bake("task_chair",(0,0,0),[[-.294,0,-.304,.588,.54,.608],[-.26,.52,-.324,.52,.52,.098]])
    monitor(0,0,0,0)
    bake("display",(0,0,0),[[-.138,0,-.134,.276,.23,.268],[-.31,.15,-.094,.62,.374,.108]])
    plant(0,0,0,.423)
    bake("ficus",(0,0,0),[[-.212,0,-.212,.424,.496,.424]])


def accessories():
    for name,height in (("lobby_glass",3),("office_glass",3),("back_glass",2)):
        m=Model(name)
        for x in (-.488,.488): m.panel("trim",x,height/2,0,.024,height,.09,"36404a")
        for y in (.026,height-.026): m.panel("trim",0,y,0,.972,.052,.09,"303a40")
        m.plane("glass",0,height/2,0,.958,height-.08)
        if name=="office_glass":
            m.plane("frost",0,1.564,.004,.954,.162)
            for k in range(11):
                m.panel("nickel",0,2.185+.048*k,-.045,.952,.009,.054,"bbb9b3")
        a=Asset(name)
        a.append(name)
        a.export([[-.5,0,-.045,1,height,.09]],mount="wall")
    m=Model("Rail")
    for t in (0,.5):
        m.tube("nickel",[(0,.25+t,-t),(0,1.183+t,-t)],.027)
        m.tube("trim",[(0,.242+t,-t),(0,.267+t,-t)],.065,"686866")
    for k in range(5):
        y=.435+.19*k
        m.tube("nickel",[(0,y,0),(0,y+1,-1)],.029 if k==4 else .012)
    a=Asset("rail")
    a.append("Rail")
    a.export([[-.047,1.08+i/4,-.25-i/4,.094,.21,.25] for i in range(4)])
    m=Model("worktop")
    m.panel("shelftimber",0,.776,0,1.66,.048,.686)
    for x in (-.77,.77): m.panel("trim",x,.376,0,.045,.752,.647,"495053")
    a=Asset("worktop")
    a.append("worktop")
    a.export([[-.83,0,-.343,1.66,.8,.686]],102)
    m=Model("LandingRail")
    for x in (-.478,.478):
        m.tube("nickel",[(x,0,0),(x,1.176,0)],.023)
    for i in range(5):
        h=.394+i*.2
        m.tube("nickel",[(-.5,h,0),(.5,h,0)],.029 if i==4 else .012)
    a=Asset("landing_rail")
    a.append("LandingRail")
    a.export([[-.5,0,-.038,1,1.2,.076]])
    m=Model("Light")
    m.panel("nickel",0,0,0,1.691,.048,.118,"a3a29f")
    m.panel("light",0,-.025,0,1.647,.015,.103,"fff1d9")
    for x in (-.713,.713): m.tube("nickel",[(x,0,0),(x,.345,0)],.005)
    a=Asset("luminaire")
    a.append("Light")
    a.export([[-.846,-.032,-.059,1.692,.056,.118]],mount="wall")


def validate(cells,placements):
    """Report authored overlaps by name before submitting to NativePrefabPlacement."""
    from math import floor
    bounds = {row["id"]:row["boxes"] for row in objects}
    door=json.loads((HERE/"office/office.object.json").read_text())["collision"]
    bounds["office_door"]=[door["position"]+door["size"]]
    occupied=[]
    errors=set()
    for i,(key,t) in enumerate(placements):
        name=key.split('/')[1 if key==door_key else 2]
        for b in bounds[name]:
            mid=[sum(t[j*3+k]*(b[k]+b[k+3]*.5) for k in range(3))+t[9+j] for j in range(3)]
            ext=[sum(abs(t[j*3+k])*b[k+3]*.5 for k in range(3))-.0001 for j in range(3)]
            lo=[a-b for a,b in zip(mid,ext)]
            hi=[a+b for a,b in zip(mid,ext)]
            xs,ys,zs=(range(floor(a),floor(b)+1) for a,b in zip(lo,hi))
            for x in xs:
                for y in ys:
                    for z in zs:
                        if (x,y,z) in cells:errors.add(f"{name} {i} hits cell {x,y,z}")
            for j,label,l,h in occupied:
                if i!=j and all(lo[k]<h[k] and l[k]<hi[k] for k in range(3)):
                    errors.add(f"{name} {i} hits {label} {j}")
            occupied.append((i,name,lo,hi))
    assert not errors,sorted(errors)


def prefab():
    cells={}
    items=[]
    placements=[]
    def rect(x,y,z,w,h,d,shape=1,material=0,turn=0):
        # Canonical legacy words in native/block_word.hpp. Verify at load with encode_block.
        assert shape in (1,3,5,8,9)
        word=(32768 | turn) if shape==9 else ((128 if shape==8 else shape) | (turn<<3))
        word |= material<<5
        for u in range(x,x+w):
            for v in range(y,y+h):
                for t in range(z,z+d):
                    assert (u,v,t) not in cells,(u,v,t)
                    cells[u,v,t]=word
    def add(key,x,y,z,angle=0,scale=1):
        key=door_key if key=="leaf" else "packs/office/"+key+"/v1"
        c,s=cos(angle)*scale,sin(angle)*scale
        tr=[c,0,s,0,scale,0,-s,0,c,x,y,z]
        placements.append((key,tr))
        items.append('{"model": "'+key+'", "transform": Transform3D('+', '.join("%.7g"%(v if abs(v)>1e-7 else 0) for v in tr)+')}')
    # Native 1 m cells, front at z=0. The floor surface is y=0.
    rect(-6,-1,-17,15,1,20,8,2)
    rect(-6,7,-17,15,1,18,9,0)
    rect(-6,0,-17,1,7,12)
    rect(-5,3,1,10,1,2,9,3)
    for z in range(-5,0):
        for y in (0,2): add("back_glass",-5.11,y,z+.5,pi/2)
        add("lobby_glass",-5.11,4,z+.5,pi/2)
    for z in (-4.365,-2.085,-.617):
        add("ficus",-4.63,0,z,0,1.36)
    rect(-5,0,-17,5,7,1)
    rect(-5,0,-12,5,3,1)
    rect(-5,3,-16,5,1,8,8,2)
    rect(-5,3,-8,5,1,1)
    rect(-5,3,-7,5,1,1,8,2)
    rect(-5,3,-6,5,1,1,1,3)
    rect(-1,0,-9,1,3,1)
    rect(-1,4,-9,1,3,4)
    rect(0,3,-12,1,4,7)
    rect(0,0,-16,1,3,5)
    rect(5,3,-17,1,4,18)
    rect(8,0,-17,1,7,18)
    rect(6,0,-17,2,3,1)
    rect(6,2,-16,2,1,16,8,2)
    for z in (-8,-11,-14):
        rect(6,0,z,2,2,1)
    for z in (-6.06,-9,-12,-15):
        add("worktop",6.979,0,z,-pi/2)
        add("display",6.966,.8,z+.11,-pi/2)
    for z in range(-16,1):
        if z not in (-7,-10,-13,-15): rect(5,0,z,1,3,1)
    rect(5,0,-17,1,3,1)
    # Four native stair cells per lane, each with four collidable treads.
    for i in range(4):
        rect(1,i,-9-i,2,1,1,3,2,2)
        for x in (1.052,2.95): add("rail",x,i,-8-i)
    rect(0,3,-16,5,1,4,8,2)
    rect(3,3,-12,2,1,4,8,2)
    for x in (3.5,4.5): add("landing_rail",x,4,-8.085)
    for z in (-15,-12):
        rect(3,0,z,1,3,1,5,3)
    # Glazing and doors are model attachments, never substitutes for opaque walls.
    for x in range(-5,5):
        if x==-2:
            add("surround",x+.5,0,.49)
            add("leaf",x+.5,0,.49)
            rect(x,3,0,1,1,1,1,3)
        else:
            for y in (0,2): add("back_glass",x+.5,y,.31)
        add("lobby_glass",x+.5,4,.31)
    for x in range(5):
        for y in (0,2): add("back_glass",x+.5,y,-16.11)
        add("lobby_glass",x+.5,4,-16.11)
    for x in range(-5,-1):
        add("office_glass",x+.5,0,-7.411)
        add("office_glass",x+.5,4,-5.223)
    for j,(x,z,yaw) in enumerate([(.5,-7.969,0)]+[(4.969,z,-pi/2) for z in (-6.5,-9.5,-12.5,-14.5)]):
        add("surround",x,0,z,yaw)
        add("leaf",x,0,z,yaw)
        add("room_plate_"+str(j+1),x-.786*cos(yaw)-.029*sin(yaw),1.571,z+.786*sin(yaw)-.029*cos(yaw),yaw)
    for i,x in enumerate((-2.69,-4.105,-1.28,.136)):
        add("bookcase" if i%2==0 else "files",x,0,-10.25)
        if i<3: add("files" if i%2==0 else "bookcase",(-2.976,-4.268,-1.676)[i],4,-8.44)
    add("filing_cabinet",-1.67,0,-7.98)
    add("ficus",-4.01,0,-8.28)
    add("reception",-1.602,0,-5.021)
    for x,angle in ((-2.26,-.096),(-1.57,.147)):
        add("display",x,1.12,-5.389,angle)
    add("task_chair",-.618,0,-6.647,-.463)
    add("ficus",-3.296,1.12,-5.189,0,.50)
    add("waiting",2.69,0,-5.332)
    add("ficus",2.82,0,-4.01)
    for x in (-4.65,-1.28): add("ficus",x,4,-5.74)
    for x in (-3.8,-1.92):
        add("worktop",x,4,-6.34)
        add("display",x,4.8,-6.32)
        add("task_chair",x,4,-7.12)
    for x,y,z in [(-3.55,2.655,-5.61),(-1.85,2.655,-5.61),(-2.31,2.655,-9.1),
                  (2.04,6.655,-5.45),(2.04,6.655,-8.48),(2.04,6.655,-11.6),(-2.6,6.655,-6.32)]:
        add("luminaire",x,y,z)
    validate(cells,placements)
    words=', '.join(str(v) for pos,w in sorted(cells.items()) for v in (*pos,w))
    text='[gd_resource type="NativeBlockPrefab" format=3]\n\n; SPDX-License-Identifier: CC0-1.0\n[resource]\n'
    text+='records = PackedInt32Array('+words+')\nmodel_attachments = ['+',\n'.join(items)+']\nmetadata/review_only = true\n'
    write(HERE/"atrium.tres",text.encode())
    print(len(cells),"native cells,",len(items),"attachments,",len(objects),"pack objects plus hinged door")


if __name__=="__main__":
    write(MODELDIR/".gdignore",b"")
    doors()
    records()
    furniture()
    accessories()
    json_asset("pack.json",dict(schema=1,id="terraforest.office",name="Office",asset_license="CC0-1.0",code_license="0BSD",objects=objects))
    prefab()
