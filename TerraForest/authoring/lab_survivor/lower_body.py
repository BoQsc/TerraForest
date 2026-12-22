# SPDX-License-Identifier: 0BSD
"""Survivor work trousers and boots. All lengths in joint-local millimetres."""
from math import cos, exp, pi, sin
import numpy as np


def material_tile(leather):
    """Tileable, seeded undyed grain. Dye and wear are carried by the mesh."""
    rng=np.random.default_rng(108 if leather else 29)
    y,x=np.indices((128,128))
    def low_pass(radius):
        t=rng.standard_normal(x.shape)
        for _ in range(radius):
            t=(2*t+np.roll(t,1,0)+np.roll(t,-1,0)+np.roll(t,1,1)+np.roll(t,-1,1))/6
        return t/t.std()
    dye=2.4*low_pass(13)+2.5*low_pass(3)+rng.normal(0,3.8,x.shape)
    if leather:
        dye+=3.8*np.tanh(2*low_pass(1))
        base=[111,94,81]
    else:
        dye+=2.6*np.where((x+2*y)%4<2,1,-1)
        dye+=rng.normal(0,1.35,(1,128))+rng.normal(0,1.35,(128,1))
        base=[74,68,61]
    return np.clip(np.array(base)*1.13+dye[:,:,None]*[1,.93,.87],0,255).astype('u1')


def vertex(p,u,v,tone=1):
    if np.isscalar(tone):tone=(tone,)*3
    return (p,(u,v,*(np.array(tone)*.76)))


def patch(part,rows,flip=False,close=False,caps=False):
    first=len(part.faces)
    part.grid(rows,close=close,caps=caps)
    if flip:
        part.faces[first:]=[face[::-1] for face in part.faces[first:]]


def cord(part,path,radius,tone,n=5):
    """Joined rings along a seam, piping or lace."""
    points=np.array(path,dtype=float)
    rings=[]
    for j,p in enumerate(points):
        tangent=points[min(j+1,len(path)-1)]-points[max(0,j-1)]
        tangent/=np.linalg.norm(tangent)
        if j==0:
            a=np.eye(3)[np.argmin(abs(tangent))]
        a=a-tangent*(tangent@a)
        a/=np.linalg.norm(a)
        b=np.cross(a,tangent)
        rings.append([vertex(p+radius*(a*cos(i*2*pi/n)+b*sin(i*2*pi/n)),i*23,j*61,tone)
                      for i in range(n)])
    patch(part,rings,close=True,caps=True)


def stud(part,p,axis,r,tone):
    axis=np.asarray(axis,dtype=float)
    axis/=np.linalg.norm(axis)
    along=np.cross(axis,[0.,1.,0.])
    along/=np.linalg.norm(along)
    up=np.cross(along,axis)
    rings=[]
    for radius,h,v in [(1.08,-1,.19),(1,.6,.51),(.77,1.7,1),(.41,2.1,.75),(.29,1.1,.15)]:
        row=[]
        for i in range(8):
            phi=2*pi*i/8
            offset=(along*cos(phi)+up*sin(phi))*radius*r
            row.append(vertex(np.array(p)+axis*h+offset,i*83,h*170,np.array(tone)*v))
        rings.append(row)
    patch(part,rings,close=True,caps=True)


def leg_rows(side):
    # The upper panels meet on the fly, the seat seam and the inseam.
    # Between those seams each half has a continuous 24-point section.
    rows=[]
    for y,rx,depth,offset in [(47,151,108,5),(21,161,118,6),(0,170,125,7),
                              (-17,178,129,8),(-34,181,130,9)]:
        row=[]
        for j in range(17):
            t=j*pi/16
            x=rx*sin(t)**.88
            z=offset-depth*np.sign(cos(t))*abs(cos(t))**.87
            z-=exp(-(x/22)**2)*(6 if j>8 else 1)
            row.append([x,y,z])
        rows.append(row)
    # Slope the centre seam down between two separate seat volumes.
    # The last seven points close the saddle under the body.
    saddle=np.array([
        [0,-88,-99],[22,-86,-106],[48,-83,-111],[75,-78,-113],
        [106,-77,-108],[137,-76,-96],[162,-75,-75],[179,-74,-40],
        [184,-75,4],[178,-77,49],[161,-80,91],[136,-83,119],
        [106,-86,134],[74,-89,139],[45,-91,136],[22,-93,126],
        [0,-94,113],[0,-123,91],[0,-143,66],[0,-154,37],
        [0,-158,6],[0,-156,-24],[0,-145,-55],[0,-121,-80]],float)
    rows.append(.51*saddle[:17]+.49*np.array(rows[-1]))
    rows.append(saddle)
    # Front and rear volumes, the lower edge of the kneecap, calf
    # taper and stacked folds sitting over the boot collar.
    profile=[
        (171,88,103,2),(213,86,95,0),(271,81,88,1),(319,77,80,0),
        (359,73,75,-2),(383,73,74,-2),(399,70,72,-3),(415,73,72,-2),
        (436,70,73,-3),(455,70,72,-4),(473,67,69,-4),(486,69,67,0),
        (498,65,66,3),(520,66,68,7),(558,69,73,10),(602,70,74,10),
        (653,66,70,9),(692,61,65,7),(718,59,61,4),(732,62,64,3),
        (745,58,60,2),(759,61,63,2),(773,58,61,1),(788,63,65,0),
        (797,65,66,0),(803,63,65,0),(806,57,58,0),(813,55,56,0)]
    for k,(length,rx,rz,offset) in enumerate(profile):
        ring=[]
        for j in range(24):
            t=(j-2)*pi/12
            a,b=sin(t),-cos(t)
            # Pull the grain across the knee. Varying the phase front
            # to back keeps the gathers from becoming horizontal rings.
            fold=sin(.125*length+3.1*a+2.6*b+.44*side)
            wrinkle=sin(.21*length-4*a+.66*side+2*b)
            knee=exp(-((length-445)/70)**2)
            hem=exp(-((length-762)/44)**2)
            pressure=knee*(1.9+2.7*max(0,b))+3.4*hem
            delta=pressure*(.74*fold+.36*wrinkle)
            skew=(5.4*a+4.8*sin(2*t+length/20))*knee
            skew+=hem*(6.5*sin(2*t+.097*length)-3.5*side*a)
            x=98+(rx+delta)*a
            z=offset+(rz+delta)*b
            z-=5.8*max(0,-b)**4*exp(-((length-438)/36)**2)
            ring.append([x,-length+skew,z])
        if k==0:
            for amount in [.27,.58]:
                middle=(1-amount)*saddle+amount*np.array(ring)
                middle[:,1]-=np.array([6*amount if j in range(17) else 0 for j in range(24)])
                middle[11:16,2]+=5
                middle[18:23,0]+=.8
                rows.append(middle)
        rows.append(ring)
    return [np.asarray(row,dtype=float) for row in rows]


def trouser_shell(part,side):
    rows=leg_rows(side)
    # One shared outline per hemisphere. The first six rows stop at
    # the centre seams. From the fork down they close around each leg.
    start=len(part.points)
    previous=[]
    for k,row in enumerate(rows):
        current=[]
        for j,(x,y,z) in enumerate(row):
            # The two mirror panels must meet bit-for-bit on the fold.
            if (k<=6 and j in (0,16)) or (k==6 and j>16):x=0
            tone=1.-.20*exp(-((y+1)/17)**2)
            tone-=.18*exp(-((y+135)/60)**2)*exp(-((x/49)**2))
            tone-=.16*exp(-((y+245)/93)**2)*max(0,1-abs(j-8)/4)
            tone+=.055*sin(1.7*j-y*.052+side*.37)
            if j in (0,16) and k<=6:tone*=.74
            if j==20:tone*=.81
            if k in (len(rows)-3,len(rows)-5):tone*=.72
            if k==len(rows)-4:tone=1.12
            current.append(len(part.points))
            part.points.append((x*side,y,z))
            part.paint.append((j*209,-y*10.4,tone*.76,tone*.76,tone*.76))
        if previous:
            n=24 if len(previous)==24 else 16
            for j in range(n):
                b=(j+1)%24
                a,c=previous[j],current[j]
                for f in [(a,c,previous[b]),(previous[b],c,current[b])]:
                    part.faces.append(f[::-1] if side>0 else f)
        previous=current
    # Close around the shaft inside the boot, hidden under the hem.
    for j in range(1,23):
        f=(previous[0],previous[j],previous[j+1])
        part.faces.append(f if side>0 else f[::-1])
    return rows,start


def cargo(part,side,rows):
    # Fit the pocket to the actual cloth at each end. A folded centre
    # pleat and a separate bevel on the flap catch the light in profile.
    def base(u,v):
        j=8+u*3.1
        a=int(j)
        p=np.array([row[a]*(1-j+a)+row[a+1]*(j-a) for row in rows[6:14]])
        return side*np.interp(v,-p[:,1],p[:,0]),np.interp(v,-p[:,1],p[:,2])
    def at(u,v,h):
        x,z=base(u,v)
        return (x+side*h,-v,z)
    for flap in [False,True]:
        levels=([(156,-4,.64),(156,13,.83),(161,16,1.1),(182,17,1.04),
                 (191,18,1.10),(194,14,.91),(194,6,.47)] if flap else
                [(167,-6,.62),(170,9,.72),(189,10,.78),(208,11,.99),
                 (271,12,1.02),(296,10,1.04),(300,8,.93),(301,-5,.56)])
        grid=[]
        for v,h,tone in levels:
            line=[]
            for u in [-1.04,-1,-.95,-.64,-.25,-.2,-.12,.12,.20,.25,.64,.95,1,1.04]:
                val=h
                shade=tone
                if abs(u)>1:val=-5+.1*h
                elif abs(u)==1:val-=4;shade*=.74
                if not flap and abs(u)<.20:
                    val-=4
                    shade*=.64
                d=v+(1-abs(u))*max(0,(v-165)/29)*8 if flap else v-abs(u)*2
                line.append(vertex(at(u,d,val),u*670,d*10,shade))
            grid.append(line)
        patch(part,grid,flip=side>0)
    for sign in (-1,1):
        cord(part,[at(sign*.94,v,h) for v,h in [(201,11),(244,12),(292,11)]],.95,1.29)
        stud(part,at(sign*.58,178,17.4),[side,0,.4*sign],4.6,[1.66,1.56,1.28])


def trousers(part):
    # Weld the centreline before computing normals, including the crotch
    # saddle. The twill is mirrored at the centre seams.
    right,first=trouser_shell(part,1)
    left,last=trouser_shell(part,-1)
    seam=[i for i in range(first,last) if part.points[i][0]==0]
    for i in seam:assert part.points[i]==part.points[i+last]
    joined={last+i:i for i in seam}
    part.faces=[tuple(joined.get(i,i) for i in f) for f in part.faces]
    edges=[(a,b) for f in part.faces for a,b in zip(f,(f[1],f[2],f[0]))]
    directed=set(edges)
    assert len(directed)==len(edges)
    assert sum((b,a) not in directed for a,b in edges)==32  # waistband only
    # Remove only the mirrored seam vertices no longer used.
    used,indices=np.unique(part.faces,return_inverse=True)
    part.faces=list(map(tuple,indices.reshape(-1,3)))
    part.points=[part.points[i] for i in used]
    part.paint=[part.paint[i] for i in used]
    for side,rows in [(1,right),(-1,left)]:
        cargo(part,side,rows)
        # Double welt down the outer leg and slanted front pocket mouth.
        for j in (7.94,8.06):
            line=[]
            for row in rows[3:-3]:
                p=row[7:10]
                x,y,z=p[1]+abs(j-8)*(p[2 if j>8 else 0]-p[1])
                line.append([(x+.45)*side,y,z])
            cord(part,line,.98,.71 if j<8 else 1.24,4)
        # A slanted front pocket. Sample one point on each intervening
        # ring so the welt cannot cut straight through the hip.
        line=[]
        for k,depth in enumerate([-97,-87,-75,-60,-43,-24],3):
            j=np.interp(depth,rows[k][3:9,2],np.arange(3,9))
            i=int(j)
            x,y,z=rows[k][i]*(1-j+i)+rows[k][i+1]*(j-i)
            line.append((side*(x+1.55),y,z-1.6))
        cord(part,line,2.1,.48)
        cord(part,[(x,y-3,z-1) for x,y,z in line],.96,1.26)
        # Interpolate along the *same* seat meridians as the cloth so
        # both ends of each rear pocket remain flush during flexion.
        def welt(k,u,h):
            i=int(u)
            x,y,z=rows[k][i]*(1-u+i)+rows[k][i+1]*(u-i)
            return side*(x+h*(15-u)*.13),y,z+h
        lip=[]
        columns=[11.18,11.3,11.45,12,13,14,14.55,14.7,14.82]
        for k,h,tone in [(4,-3,.5),(4,4,1.14),(5,5,1.08),(5,-1,.49)]:
            points=[]
            for j in columns:
                height=h if 11.28<j<14.72 else h-6
                x,y,z=welt(k,j,height)
                points.append(vertex((x,y,z),x*10,y*10,tone))
            lip.append(points)
        patch(part,lip,flip=side>0)
        cord(part,[welt(5,j,4.8) for j in columns[1:-1]],1.3,.55)
        stud(part,welt(5,13,5),[.25*side,0,1],4,[1.32,1.19,.94])
    cord(part,[(15,-12,-122),(15,-34,-124),(15,-61,-118),(13,-77,-109),(3,-87,-101)],1.35,.55)


def boot(part,side):
    # Height, half-width, depth, centre, dye. A rockered toe, inset
    # arch, split rubber outsole and a double lip at the sewn welt.
    profile=[
        (-90,57,132,-55,.15),(-87,61,136,-55,.23),(-79,62,136,-55,.21),
        (-78,60,134,-55,.11),(-76,62,137,-55,.22),(-69,63,137,-55,.25),
        (-67,62,136,-55,.16),(-66,63,137,-55,.36),(-63,63,137,-55,.42),
        (-61,60,134,-55,.25),(-59,58,132,-55,.44),(-54,58,132,-55,.66),
        (-43,57,130,-55,.75),(-33,55,124,-52,.8),(-27,54,112,-44,.85),
        (-24,54,101,-36,.72),(-21,53,92,-29,.58),(-12,52,84,-20,.67),
        (-1,51,78,-13,.75),(11,50,73,-8,.77),(26,50,70,-5,.74),
        (43,51,69,-4,.71),(59,52,68,-3,.74),(65,53,69,-3,.53),
        (67,55,70,-3,.42),(71,56,70,-3,.59),(80,56,68,-2,.68),
        (87,51,62,-1,.49),(94,45,56,0,.52),(110,40,47,0,.34)]
    def last(i,t):
        y,rx,rz,cz,tone=profile[i]
        a=np.sign(sin(t))*abs(sin(t))**.81
        b=np.sign(cos(t))*abs(cos(t))**.79
        z=cz-rz*b
        vamp=min(1,max(0,(-y+2)/48))
        # The widest point lies across the ball. Shape the instep on
        # the inside of each foot and leave room over the big toe.
        waist=exp(-((z+23)/45)**2)
        x=rx*a*(1-vamp*(.13*max(0,-b)+(.14-.05*side*a)*waist))
        x-=side*6*max(0,b)**3*vamp
        y+=max(0,(b-.67)/.33)**2*8*vamp
        y+=max(0,1-abs(z+15)/44)*12*min(1,max(0,(-y-71)/18))
        if i in (0,1) and int(round(t*48/pi))%4==0:y+=2.1
        return np.array([x,y,z])
    rows=[]
    for i,(_,_,_,_,tone) in enumerate(profile):
        n=48 if i<4 else 24
        line=[]
        for j in range(n):
            t=2*pi*j/n
            p=last(i,t)
            value=tone*.76 if i<7 else tone
            if i<3 and j%2==0:value*=.58
            if i>=10:
                value*=1+.09*sin(t*4+i*.39)
                if p[2]>35:value*=.78
                if p[2]<-132:value*=1.08
            line.append(vertex(p,j*3762/n,-p[1]*12,value))
        rows.append(line)
    # Butt the tread into the midsole with a shared outline.
    patch(part,rows[:4],close=True)
    for j in range(1,47):
        part.faces.append((0,j,j+1))
    start=len(part.points)
    patch(part,rows[4:],close=True)
    for j in range(24):
        a=start-48+2*j
        b=start-48+2*((j+1)%24)
        c,d=start+j,start+(j+1)%24
        part.faces.extend([(a,c,a+1),(a+1,c,d),(a+1,d,b)])
    end=len(part.points)-24
    for j in range(1,23):
        part.faces.append((end,end+j+1,end+j))
    for s in (-1,1):
        # Eyestays, quarter seam and heel counter.
        cord(part,[last(i,s*t)+[s,0,-1] for i,t in
                   [(15,.94),(16,.95),(18,.87),(20,.84),(23,.84)]],1.6,.48)
        cord(part,[last(i,s*t)+[s,0,.7] for i,t in
                   [(10,1.48),(13,1.60),(16,1.90),(18,2.1),(21,2.35),(24,2.37)]],1.45,.43)
        cord(part,[last(15,s*t)+[s*.7,1,-1.2] for t in (0,.26,.52,.78,1.04,1.30,1.57)],1.2,.48)
    cord(part,[last(18,t*pi/12)+[0,0,1] for t in range(8,17)],1.7,.52)
    # Lace across the sloping tongue. Use the same sections as the
    # leather so that the eyelets follow both the vamp and shaft.
    for i in range(17,23):
        for s in (-1,1):
            p=last(i,s*.44)+[0,.8,-.4]
            stud(part,p,[s*.44,.65 if i<20 else .22,-1],4.3,[1.34,1.23,.87])
            if i==22:continue
            q=last(i+1,-s*.44)
            mid=(last(i,0)+last(i+1,0))*.5
            cord(part,[p+[0,1,-2],mid+[0,1.4,-5.7-1.6*s],q+[0,1,-2]],2.05,.31,6)
    cord(part,[last(17,t)+[0,1,-2.5] for t in (-.44,-.22,0,.22,.44)],2.1,.36)
