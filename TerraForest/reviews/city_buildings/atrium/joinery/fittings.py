# SPDX-License-Identifier: 0BSD
"""Build standalone models for the third atrium study. Local +Z faces the room."""
from math import cos, sin, pi, exp, hypot
from random import Random

import kit
from kit import batches, lamp, point, box
from .mesh import Model, place, save, METAL, WHITE

BLACK, SEAL, GRAPHITE = "16181a","282a2a","52585d"
IVORY, PAPER = "efede4","f7f6f2"
rng = Random(9505)
pick, jitter = rng.choice, rng.uniform
DOORS = [(0.193,-7.634,0)] + [(4.385,z,-pi/2) for z in (-6.77,-9.405,-11.88,-14.33)]
BOOKS = ("394450","434854","414d4c","3d4d52","566968","33414d","6e423e","cec5ab","a09888")


def reveal(p,n,mat):
    """Vertex contact weights around the jambs, internal glazing and hardware."""
    x,y,z = p
    if mat != "veneer":
        return .72 if z < .021 else 1.
    dist = min(.499-abs(x),y-.014,2.088-y)
    vision = hypot(max(0,abs(x-.252)-.126),max(0,abs(y-1.42)-.532))
    latch = hypot(max(0,abs(x+.376)-.029),max(0,abs(y-1.005)-.113))
    return (.52+.48*(1-exp(-max(0,dist)*39))) * (1.-.56*exp(-vision*54)) * (1.-.48*exp(-latch*39))


def screw(m,x,y,z,r=.003):
    m.lathe("nickel",x,y,[(r,z),(r*.85,z+.0008),(0,z+.0011)],"acacaa",10)
    m.panel("seal",x,y,z+.00125,r*1.25,r*.203,.00033,BLACK)


def hollow_frame(m,mat,x,y,w,h,section,z0,z1,tint):
    """Mitred surround with two bevels and recessed gasket seat."""
    levels = [(0,z0),(.002,z1-.002),(.004,z1),(section-.004,z1),
              (section,z1-.005),(section,z0)]
    def ring(u,z):
        return [(x+sx*(w*.5-u), y+sy*(h*.5-u),z) for sx,sy in ((-1,-1),(1,-1),(1,1),(-1,1))]
    for (a,z),(b,t) in zip(levels,levels[1:]):
        p,q=ring(a,z),ring(b,t)
        for i in range(4):
            j=(i+1)%4
            m.face(mat,[p[i],p[j],q[j],q[i]],tint,ao=.77 if t==z0 else 1.)


def hardware():
    m=Model("Latch")
    m.plate("seal",0,-.041,.001,.076,.257,.004,.014,SEAL)
    m.plate("nickel",0,-.041,.006,.071,.251,.009,.012,"bdbbb4",.0022,6)
    for y in (.064,-.147):
        screw(m,0,y,.0105,.0044)
    m.lathe("nickel",0,0,[(.028,.01),(.028,.014),(.026,.017),(.016,.017),(.014,.019),(.014,.029)],METAL,32)
    m.lathe("seal",0,0,[(.017,.018),(.017,.02),(.012,.021)],SEAL)
    # Continuous return handle with rounded elbow and flattened grip.
    path=[(0,0,.019),(0,0,.047)]
    path += [(.023-.023*cos(i*pi/16),0,.047+.023*sin(i*pi/16)) for i in range(1,9)]
    path += [(.069,.0005,.071),(.118,.002,.071)]
    path += [(.118+.016*sin(i*pi/16),.002,.055+.016*cos(i*pi/16)) for i in range(1,9)]
    path.append((.134,.002,.046))
    m.tube("nickel",path,.0115,"e4e3df",20,.841)
    # Euro cylinder, escutcheon and inset keyway.
    m.lathe("nickel",0,-.087,[(.022,.01),(.022,.014),(.02,.016),(.0,.016)],"ada79b",28)
    m.lathe("seal",0,-.087,[(.012,.016),(.012,.017),(0,.017)],BLACK)
    m.lathe("nickel",0,-.087,[(.0108,.017),(.0098,.019),(0,.019)],"cfb689")
    m.plate("seal",0,-.087,.0195,.0031,.013,.001,.001,BLACK)
    m.panel("seal",-.0018,-.088,.020,.002,.003,.001,BLACK)
    # Closer body, cylinder cap, pivot bosses and the two articulated links.
    m=Model("DoorCloser")
    m.plate("seal",0,0,.002,.273,.072,.006,.01,SEAL)
    m.plate("nickel",0,0,.026,.267,.068,.046,.01,"9d9f9e",.004)
    for side in (-1,1):
        m.plate("trim",side*.119,0,.049,.022,.059,.006,.004,GRAPHITE)
        screw(m,side*.119,0,.052,.0036)
    m.tube("nickel",[(.065,.024,.026),(.065,.062,.026)],.014)
    m.tube("nickel",[(.065,.056,.026),(-.116,.056,.119)],.009, "959899",10)
    m.tube("nickel",[(-.116,.061,.119),(-.279,.061,.014)],.008,"bbbdbb",10)
    m.tube("seal",[(-.116,.045,.119),(-.116,.076,.119)],.012,SEAL)
    m.panel("nickel",-.279,.061,.018,.055,.039,.037,METAL)
    m=Model("Hinge")
    for x in (-.016,.016):
        if x<0:
            m.panel("trim",x,0,-.009,.030,.102,.018,"797d7d")
        m.plate("nickel",x,0,.003,.031,.103,.005,.003,"b4b1a8")
        for y in (-.035,0,.035):
            screw(m,x,y,.0055)
    for i in range(5):
        h=-.054+i*.022
        m.tube("nickel",[(0,h,.009),(0,h+.021,.009)],.009,"a8a6a2" if i%2 else METAL)
    m=Model("BadgeReader")
    m.plate("seal",0,0,.017,.089,.177,.034,.013,SEAL,.004)
    m.plate("trim",0,0,.035,.077,.153,.008,.01,"303637")
    m.plate("seal",0,.033,.039,.058,.052,.003,.006,BLACK)
    m.plate("led",0,.044,.042,.034,.005,.003,.0015,"eb9d32")
    for i in range(3):
        m.panel("nickel",0,-.042-i*.008,.04,.034-i*.006,.002,.002,"acae9f")


def make_doors():
    hardware()
    m=Model("Joinery",reveal)
    # U-section jambs. Nothing closes off either the vision light or the transom.
    for side in (-1,1):
        x=side*.535
        m.panel("trim",x,1.214,-.036,.068,2.428,.181,GRAPHITE)
        m.panel("nickel",side*.556,1.214,.058,.013,2.428,.008,"73736d")
        m.panel("seal",side*.502,1.051,.032,.011,2.102,.021,SEAL)
        m.panel("trim",side*.508,1.211,-.108,.019,2.422,.144,"706c62")
    m.panel("trim",0,2.393,-.033,1.018,.068,.179,GRAPHITE)
    m.panel("trim",0,2.118,-.033,1.02,.067,.179,GRAPHITE)
    m.panel("seal",0,2.087,.033,1,.012,.018,SEAL)
    m.panel("nickel",0,.009,.006,1.004,.016,.19,"989692")
    for i in range(4):
        m.panel("seal",0,.017,.043+i*.012,.975,.002,.005,SEAL)
    # Four UV-continuous stiles and rails form a real opening in the leaf.
    def leaf(a,b,c,d):
        uv=(a+.5,(2.09-d)/2.09,c+.5,(2.09-b)/2.09)
        m.panel("veneer",(a+c)/2,(b+d)/2,.012,c-a,d-b,.048,WHITE,uv,
                segments=(max(2,round((c-a)*28)),max(2,round((d-b)*26))))
    leaf(-.497,.019,.125,2.083)
    leaf(.379,.019,.497,2.083)
    leaf(.125,.019,.379,.888)
    leaf(.125,1.952,.379,2.083)
    hollow_frame(m,"nickel",.252,1.42,.299,1.108,.031,-.009,.052,"8d8a82")
    hollow_frame(m,"seal",.252,1.42,.243,1.05,.011,-.008,.036,"262c2b")
    hollow_frame(m,"trim",0,2.237,1.007,.25,.021,-.084,.055,"686b6a")
    hollow_frame(m,"seal",0,2.237,.967,.213,.011,-.046,.028,SEAL)
    for x in (.12,.384):
        for y in (.882,1.42,1.958):
            screw(m,x,y,.052)
    m.plate("nickel",0,.139,.038,.972,.193,.003,.005,"b2afa7")
    for x in (-.465,-.24,0,.24,.465):
        for y in (.059,.22):
            screw(m,x,y,.04,.0036)
    m=Model("Glazing")
    m.plane("glass",.252,1.42,.005,.249,1.057)
    m.plane("glass",0,2.237,.003,.968,.22)
    for y in (1.294,1.309,1.324):
        m.plane("powder",.252,y,.007,.224,.005,"d6d7cd")
    m=Model("Wayfinding")
    m.plate("seal",0,0,.004,.352,.09,.01,.004,SEAL)
    m.plate("nickel",0,0,.011,.351,.089,.008,.004,METAL)
    m.plane("signs",0,0,.0155,.342,.081,WHITE,(.002,.01,.998,.99))
    for i,(x,z,turn) in enumerate(DOORS):
        def set_piece(key,u,v,w,**kw):
            place(key,x+u*cos(turn)+w*sin(turn),v,z-u*sin(turn)+w*cos(turn),turn,**kw)
        set_piece("Joinery",0,0,0,cell=i,tint=(WHITE,"d4d3d0","e4e7e6","e2d4c5","e5decf")[i])
        set_piece("Glazing",0,0,0)
        set_piece("Latch",-.376,1.048,.036)
        set_piece("DoorCloser",.298,2.019,.039)
        for y in (.258,1.041,1.875):
            set_piece("Hinge",.498,y,.054)
        # Signs face the viewer on the wood rather than floating over the wall.
        set_piece("Wayfinding",-.134,1.554,.036,cell=i)
        set_piece("BadgeReader",-.702,1.354,-.075 if i==0 else -.033)


def binder_shade(p,n,mat):
    x,y,z = p
    if mat in ("indexes","nickel"): return 1.
    d = abs(hypot(x,y-.05)-.014)
    return (.53+.47*(1-exp(-max(0.,y)*58)))*(.69+.31*(1-exp(-d*333)))


def make_binder():
    m = Model("LeverArch",binder_shade)
    # Segmented cloth wrap with a curved spine. Fan to a circular hole in
    # the spine so the turned ferrule has a dark recessed inner wall.
    def spine(x,y):
        return x,y,-.0046*(x/.032)**2
    def shell(points):
        m.face("bookcloth",points,WHITE,[(.5+x/.18,1.-y/.18) for x,y,z in points])
    rim=.017
    xs=[-.032,-.029,-.025,-rim,-.009,0,.009,rim,.025,.029,.032]
    ys=[0,.006,.02,.033,.067,.088,.149,.246,.292,.308,.314]
    for x,u in zip(xs,xs[1:]):
        for y,v in zip(ys,ys[1:]):
            if y==.033 and -.017<=x<.017: continue
            shell([spine(x,y),spine(u,y),spine(u,v),spine(x,v)])
    def ring(a,r):
        return spine(r*cos(a),.05+r*sin(a))
    def square(a):
        return ring(a,rim/max(abs(cos(a)),abs(sin(a))))
    for j in range(24):
        a,b=j*pi/12,(j+1)*pi/12
        shell([square(a),square(b),ring(b,.012),ring(a,.012)])
    m.lathe("nickel",0,.05,[(.015,-.004),(.015,.0004),(.014,.0014),(.0115,.0014),
                            (.0105,0),(.0105,-.009)],"dad4c3",24)
    m.lathe("seal",0,.05,[(.0106,-.009),(.0106,-.023),(0,-.023)],BLACK,20)
    # Two thin stiff boards, separate from the page stack.
    for sign in (-1,1):
        m.panel("bookcloth",sign*.0304,.157,-.134,.0032,.314,.26,WHITE,ao=.82)
        m.tube("bookcloth",[(sign*.0306,.003,-.005),(sign*.0306,.31,-.005)],.0019,WHITE,6)
        for y in (.006,.308):
            m.lathe("nickel",sign*.024,y,[(.0027,-.003),(.0023,-.001),(0,-.001)],"969387",8)
    m.panel("cutpaper",0,.155,-.139,.053,.296,.222,PAPER)
    for h in (.014,.300):
        m.panel("nickel",0,h,-.0011,.061,.003,.001,"ada792")
    # Raised label pocket with a printed insert.
    m.plate("seal",0,.203,.0008,.053,.138,.002,.003,"4b4f4e",.0004,2)
    m.plate("powder",0,.203,.0017,.051,.136,.002,.002,"d6d4c9",.0004,2)
    m.plane("indexes",0,.203,.0029,.048,.125,WHITE,(.011,.005,.989,.995))
    for sign in (-1,1):
        m.plane("nickel",sign*.025,.203,.003,.0009,.135,"999b98")
    for x in (-.009,.009):
        m.lathe("nickel",x,.094,[(.0026,-.001),(.0021,.0006),(0,.0007)],"979693",8)


def office_files():
    """Lighter spines for the six permanent background cases in this still study."""
    m=Model("OfficeFiles",binder_shade)
    m.panel("cutpaper",0,.155,-.139,.053,.296,.222,PAPER)
    for sign in (-1,1):
        m.panel("bookcloth",sign*.0304,.157,-.134,.0032,.314,.26,WHITE,ao=.82)
    for a,b in ((-.032,-.023),(-.023,.023),(.023,.032)):
        def edge(u,h):
            return (u,h,-.005 if abs(u)>.025 else 0)
        m.face("bookcloth",[edge(a,0),edge(b,0),edge(b,.314),edge(a,.314)])
    m.plane("indexes",0,.203,.0029,.048,.125,WHITE,(.011,.005,.989,.995))
    m.lathe("nickel",0,.05,[(.014,.0008),(.010,.001)],"dad4c3",10)
    m.lathe("seal",0,.05,[(.010,.0009),(0,.0009)],BLACK,10)


def storage_shade(p,n,mat):
    x,y,z=p
    depth=max(0.,.183-z)
    shelf_dist=abs((y-.086+.2)%.4-.2)
    edges=max(0.,.598-abs(x))
    return max(.27, 1.-min(.61,depth*1.72)-.22*exp(-edges*26)-.20*exp(-shelf_dist*59))


def make_shelves():
    m=Model("BirchBookcase",storage_shade)
    for side in (-1,1):
        u=side*.619
        m.panel("shelftimber",u,1.046,0,.044,2.092,.388,"f4f4f3",segments=(1,12),turn_grain=True)
        m.panel("shelftimber",u,1.046,.195,.04,2.087,.004,"cfcac2",turn_grain=True)
        for h in (.102,.859,1.676,2.044):
            screw(m,u,h,.197,.0046)
        for j in range(5):
            for z in (-.089,.09):
                m.panel("nickel",side*.589,.043+j*.4,z,.026,.015,.029,"aba99e")
    m.panel("shelftimber",0,1.045,-.181,1.202,2.087,.019,"bebab1",segments=(12,28))
    m.panel("trim",0,.027,.014,1.205,.054,.293,"525451")
    for j in range(6):
        h=.068+j*.4
        m.panel("shelftimber",0,h,0,1.201,.036,.375,PAPER,segments=(12,1))
        m.panel("shelftimber",0,h,.189,1.197,.032,.006,"e6d3bf",uv=(.02,.16+j*.123,.987,.217+j*.123))
        m.panel("trim",0,h-.016,.188,1.198,.002,.006,"847a6e")
    m=Model("ArchiveCarton")
    m.panel("cutpaper",0,.115,-.14,.316,.227,.28,"b7a688")
    m.panel("powder",0,.114,-.139,.314,.224,.281,"b9ab97",segments=(3,3))
    m.plate("trim",0,.239,-.138,.332,.049,.297,.005,"b4a18b",.002,2)
    m.panel("seal",0,.211,.001,.311,.003,.005,"56504b")
    m.plate("seal",0,.172,.003,.073,.021,.005,.009,SEAL)
    m.plane("archive",0,.089,.003,.213,.088)
    make_binder()
    office_files()


def bookcase(x,y,z,heading,sequence):
    """Reuse the detailed file mesh with independently selected spines."""
    def put(key,u,v,w,**kw):
        place(key,x+u*cos(heading)+w*sin(heading),y+v,z+w*cos(heading)-u*sin(heading),heading,**kw)
    put("BirchBookcase",0,0,0)
    archive = z < -9.
    for j in range(5):
        h=.087+.4*j
        carton=(j+sequence*2)%4==0
        count=pick((8,9,10)) if carton else pick((12,13,14,15,16))
        if carton: put("ArchiveCarton",.398,h,.151)
        offset=-.546+(.032 if j%2 else 0)
        if not carton and j==2: count=14
        for k in range(count):
            u=offset+k*.068+(.025 if k>6 else 0)
            last=k==count-1 and count<15
            lean=-.072 if last else jitter(-.003,.003)
            tint=BOOKS[(j+sequence+k//4)%6] if k%4 else pick(BOOKS)
            if (k+j*2+sequence)%7==0: tint=pick(BOOKS[-3:])
            if not archive and j%2==0 and k%5>1: tint=BOOKS[-2]
            put("LeverArch" if archive else "OfficeFiles",u,h+abs(lean)*.031,.163+jitter(-.012,.011),lean=lean,
                tint=tint,cell=(k+j*2+sequence)%8)


def cabinet_shade(p,n,mat):
    x,y,z=p
    d = max(0.,abs(x)-.073)
    shadow = .45*exp(-d*37-max(0.,abs(y-1.02)-.156)*26) if mat=="powder" else 0
    return max(.15,1-shadow-.38*exp(-abs(x)*82)-.57*exp(-max(0.,y)*6))


def make_cabinet():
    m=Model("RecordsCabinet",cabinet_shade)
    m.panel("seal",0,.049,-.269,1.021,.096,.477,"494944")
    m.panel("trim",0,.98,-.28,1.078,1.813,.508,"747e78")
    m.panel("powder",0,1.878,-.269,1.098,.032,.556,"e6e3d8")
    m.panel("nickel",0,1.855,-.011,1.08,.009,.038,"a5a7a4")
    for sign in (-1,1):
        x=sign*.264
        m.panel("powder",x,.97,-.011,.521,1.754,.032,"eeeae3",segments=(16,36))
        m.panel("trim",sign*.521,.97,.007,.008,1.751,.005,"aaa99e")
        m.panel("powder",sign*.538,.978,-.27,.019,1.787,.536,"dfddd7")
        # Formed slots with recessed openings, angled hood and folded lower edge.
        for j in range(4):
            h=1.752-j*.037
            m.plate("seal",x,h,.006,.274,.013,.002,.005,"333c38",.0003,3)
            m.face("powder",[(x-.139,h,.016),(x+.139,h,.016),
                              (x+.133,h+.014,.005),(x-.133,h+.014,.005)],"e5e3d6")
            m.panel("powder",x,h-.001,.015,.274,.003,.004,"c3c0b9")
        for h in (.226,.979,1.718):
            u=sign*.509
            m.tube("nickel",[(u,h-.049,.015),(u,h+.049,.015)],.011,"aaa9a1")
            for dh in (-.025,.025):
                m.tube("seal",[(u,h+dh,.015),(u,h+dh+.003,.015)],.0113,SEAL)
        # Recessed latch cups with U-shaped handles and bolted standoffs.
        u=.06*sign
        m.plate("trim",u,1.028,.008,.072,.288,.007,.016,"8a9089")
        m.plate("seal",u,1.028,.011,.061,.274,.006,.015,"484d4b")
        for h in (.92,1.136):
            m.lathe("nickel",u,h,[(.017,.014),(.017,.02),(.014,.023),(0,.023)],METAL)
        m.tube("nickel",[(u,.92,.022),(u,.92,.05),(u,.923,.057),(u,.93,.062),(u,.939,.064),
                          (u,1.117,.064),(u,1.126,.062),(u,1.134,.057),(u,1.136,.05),(u,1.136,.022)],.0087)
        m.plate("nickel",x,1.24,.009,.225,.098,.011,.005,"a9a69d")
        m.plate("seal",x,1.24,.015,.208,.087,.003,.002,"4d5051")
        m.plane("archive",x,1.24,.017,.19,.076)
        for dx in (-.106,.106): screw(m,x+dx,1.24,.014,.0027)
        m.panel("nickel",x,.162,.007,.496,.086,.004,"a8a798")
    m.lathe("nickel",.062,.835,[(.025,.005),(.023,.016),(0,.016)],"afac9e",28)
    m.lathe("seal",.062,.835,[(.013,.016),(.013,.017),(0,.018)],SEAL)
    m.lathe("nickel",.062,.835,[(.010,.018),(.01,.02),(0,.02)],"cbad73")
    m.panel("seal",.062,.835,.021,.003,.013,.002,SEAL)
    place("RecordsCabinet",-1.5385,0,-7.846)
    place("ArchiveCarton",-1.817,1.895,-7.921,turn=.082)
    place("ArchiveCarton",-1.433,1.895,-7.95,turn=-.042)


shelf_poses = []


def register_shelf(x,y,z):
    shelf_poses.append((*point(x,y,z),kit.origin[3]))


def subtract(record,opening):
    """Clip a wall, its finish and its skirting together. Preserve grain orientation."""
    widths=[]
    for i,(lo,hi) in enumerate(opening):
        row=record[4*i:4*i+3]
        center=record[4*i+3]
        w=max(map(abs,row))
        if sum(abs(v)>1e-8 for v in row)!=1 or center+w/2<=lo+1e-7 or center-w/2>=hi-1e-7:
            return [record]
        widths.append(w)
    result=[]
    core=record.copy()
    for i,(lo,hi) in enumerate(opening):
        offset=4*i
        w=widths[i]
        mid=record[offset+3]
        a,b=mid-w/2,mid+w/2
        def slab(start,end):
            part=core.copy()
            part[offset:offset+3]=[v*(end-start)/w for v in record[offset:offset+3]]
            part[offset+3]=(end+start)/2
            return part
        if lo>a+1e-6: result.append(slab(a,lo))
        if hi<b-1e-6: result.append(slab(hi,b))
        core=slab(max(lo,a),min(hi,b))
    return result


def openings():
    for x,z,turn in DOORS:
        region = ((x-.516,x+.516),(0,2.41),(-9.83,-7.659)) if turn==0 else (
            (4.397,5.23),(0,2.41),(z-.516,z+.516))
        for (shape,surface),buf in batches.items():
            if shape not in ("edge","flat"): continue
            result=[]
            for j in range(0,len(buf),16):
                for piece in subtract(buf[j:j+16],region):
                    result.extend(piece)
            kit.counts[surface]+=(len(result)-len(buf))//16
            buf[:]=result
    # Return of the archive and the backing beyond each corridor light.
    for j,h in enumerate((.84,1.26,1.68,2.1)):
        kit.part("oak","c9c4b8",.193,h,-9.538,1.03,.026,.458,shape="flat")
        place("ArchiveCarton",-.099,h+.013,-9.364)
        if j==1:
            place("ArchiveCarton",.433,h+.013,-9.348)
        else:
            for k in range(5+j):
                place("OfficeFiles",.148+k*.069,h+.013,-9.39,tint=BOOKS[(4+j+k//3)%9],cell=k)
    lamp(.17,2.246,-8.816,.451,1.618,"ffe8c8")
    for i,(_,z,_) in enumerate(DOORS[1:]):
        with kit.at(5.588,0,z,-pi/2):
            kit.part("fibre",("a4ada8","bfbaae","c8c0ab","aeb5b6")[i],0,1.295,-.58,2.41,2.59,.102)
            box("aba79e",0,2.452,0,2.41,.054,1.175,shape="flat")
            for side in (-1,1):
                box("95978d",side*1.14,1.232,0,.075,2.464,1.19,shape="flat")
            if i==2:
                for h in (.908,1.286,1.747):
                    kit.part("oak","dad7ce",0,h,-.343,1.934,.038,.339,shape="flat")
                    for u in (-.293,.172,.56):
                        place("ArchiveCarton",*point(u,h+.019,-.181),-pi/2)
            else:
                # Shallow office window returns with individually tilted slats.
                kit.part("steel","373e43",.226,1.466,-.5,1.568,1.336,.081)
                kit.part("enamel","bdc9ce",.226,1.466,-.452,1.499,1.242,.038)
                for k in range((10,7,0,14)[i]):
                    kit.part("enamel","ddd8d0",.226,2.054-k*.066,-.381,1.51,.009,.071,
                             tilt=.48+i*.104,shape="flat")
                for u in (-.381,.823):
                    kit.part("steel","aba691",u,1.466,-.343,.009,1.234,.007,shape="flat")
                kit.part("oak","b5ad9e",0,.853,-.187,2.173,.05,.694)
                if i==0:
                    for k in range(6):
                        place("OfficeFiles",*point(.433+k*.069,.88,.107),-pi/2,tint=BOOKS[k],cell=k)


def build():
    make_doors()
    make_shelves()
    for i,pose in enumerate(shelf_poses):
        bookcase(*pose,i)
    make_cabinet()
    openings()
    save()
