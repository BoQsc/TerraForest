# SPDX-License-Identifier: 0BSD
"""Offline B2 furniture, architectural fittings and planting. Run ../atrium.py --detail."""
from math import cos, sin, pi
from random import Random

from kit import surfaces, shapes, at, part, box, tube, rod, steel, lamp, lights

rand = Random(5012)
drift, pick = rand.uniform, rand.choice
ink, soft, ivory, warm, steel_bright = "292b2e", "464747", "fcf7ed", "c0b9a9", "e6e2d9"
white = "ffffff"


def prepare():
    # Keep the original kit and first study reproducible in a separate invocation.
    surfaces.update({
        "fibre": ("limestone", 0, .74, .003, 0),
        "top": ("fibre", .035, .31, .004, 0),
        "steel": ("brushed", .66, .293, .002, 0),
        "trim": ("brushed", .51, .38, .001, 0),
        "floor": ("epoxy", 0, .192, 0, 0),
        "rubber": ("resin", .07, .526, .012, 0),
        "fabric": ("weave", 0, .81, .058, 0),
        "enamel": ("patina", .127, .449, .006, 0),
        "leaf": ("rubberleaf", 0, .555, 0, 0),
        "tree": ("branch", 0, .76, 0, 0),
        "print": ("stationery", 0, .74, 0, 0),
        "photo": ("postcard", .1, .35, 0, 0),
        "oak": ("oak", 0, .51, .004, 0),
        "front": ("", .09, .11, 0, 0)
    })
    shapes.update({
        "blade": ("QuadMesh", "subdivide_width = 1\nsubdivide_depth = 3"),
        "twig": ("QuadMesh", ""),
        "loop": ("TorusMesh", "inner_radius = 0.365\nouter_radius = 0.5\nrings = 24\nring_segments = 8"),
        "crock": ("CylinderMesh", "height = 1.0\nradial_segments = 32\ntop_radius = 0.5\nbottom_radius = 0.43\nrings = 0")
    })


def rim(rgb, x, y, z, w, h, d, **kw):
    part("trim", rgb, x, y, z, w, h, d, **kw)


def molded(rgb, *args, **kw):
    part("rubber", rgb, *args, **kw)


def tray(x, y, z):
    with at(x, y, z, .045):
        for i in range(3):
            h = i*.076
            molded(ink, 0, h+.006, 0, .369, .012, .273)
            for u in (-.18, .18):
                rim(ink, u, h+.026, 0, .008, .041, .275)
                rim(soft, u, h+.046, 0, .008, .004, .277)
                rod(soft, (u,h+.009,.135),(u,h+.047,.096),.007)
            for j in range((5, 3, 2)[i]):
                with at(drift(-.007,.007), h+.012+j*.006, drift(-.009,.008), drift(-.045,.045)):
                    box(pick(("e6e2d9","d5cebf","d5d4cb","fcf7ed")),0,.002,0,.309,.005,.223,shape="flat")
                    box("638990" if j % 3 == 2 else "ddc390", .113,.005,.021,.063,.001,.192, shape="flat")
            part("print",white,0,h+.014+(5,3,2)[i]*.006,0,.305,.217,1,
                 tilt=-pi/2,turn=.031*i,shape="twig")
            box(ink,0,h+.016,-.129,.358,.023,.013)
        for u in (-.171,.171):
            for v in (-.097,.064):
                tube("565454", u,.084,v,.011,.168)


def monitor(x, y, z, turn):
    with at(x, y, z, turn):
        molded(ink,0,.009,.012,.235,.018,.165)
        molded("535657",0,.022,.012,.199,.011,.122)
        molded(soft,0,.146,.046,.078,.256,.052,tilt=.075)
        box("1d2224",0,.134,.072,.054,.093,.003,tilt=.075)
        tube("737476",0,.237,.038,.057,.127,roll=pi/2)
        with at(0,.274,0):
            molded(ink,0,0,0,.53,.315,.029,tilt=-.102)
            box("1f2425",0,.001,-.017,.513,.295,.004,tilt=-.102)
            molded("353739",0,0,.017,.441,.241,.029,tilt=-.102)
            molded("424344",0,-.013,.032,.222,.145,.026,tilt=-.102)
            for i in range(25):
                box("101517",i*.014-.168,.081,.025,.006,.034,.003,tilt=-.102,shape="flat")
            for u in (-.093,.093):
                for v in (-.068,.042):
                    tube(ink,u,v,.047-.102*v,.008,.003,tilt=pi/2)
            box("242528",.076,-.045,.053,.048,.021,.004)
            box("8b8c81",-.124,-.064,.029,.067,.028,.002,tilt=-.102)
            for i in range(10):
                box(ink,-.15+i*.0057,-.064,.031,.002,.018,.002,tilt=-.102,shape="flat")
            for i in range(5):
                box(warm,.061+i*.006,-.045,.056,.002,.013,.002,shape="flat")
        for u in (-.046,.043):
            points = [(u,.174,.059), (u,.111,.084), (u,.049,.09), (u*2,.021,.05), (u*2,.023,-.159)]
            for a,b in zip(points,points[1:]):
                rod("1c1c1c",a,b,.005,"rubber")
        molded(ink,0,.01,-.245,.424,.02,.146)
        for k in range(4):
            for j in range(14):
                box(soft,j*.028-.182,.023,-.291+.03*k,.024,.009,.026,shape="flat")


def desk_phone(x,y,z):
    # Profiled base seats the tilted handset and keypad on the counter.
    with at(x,y,z,-.387):
        molded("232728",0,.012,0,.253,.024,.206)
        molded("35373a",0,.043,.036,.235,.06,.133)
        molded("252829",0,.066,.002,.259,.041,.242,tilt=-.365)
        molded("444849",.037,.091,.001,.156,.016,.208,tilt=-.365)
        molded("171b1b",.036,.123,.068,.134,.014,.064,tilt=-.365)
        box("657c76",.036,.132,.065,.109,.005,.044,tilt=-.365)
        for i in range(4):
            for j in range(4):
                t = -.078+.029*i
                molded("222527" if j<3 else "6f7976",-.012+.033*j,.105+.38*t,t,.027,.014,.022,tilt=-.365)
                box("dfdbcb",-.013+.033*j,.112+.38*t,t-.002,.008,.002,.005,tilt=-.365)
        molded(ink,-.086,.127,.005,.053,.042,.212,tilt=-.365)
        for sign in (-1,1):
            molded("333638",-.086,.125+sign*.032,sign*.09,.067,.067,.071,tilt=-.365)
            molded(ink,-.086,.117+sign*.032,sign*.095,.071,.016,.076,tilt=-.365)
        prev = (-.092,.106,.133)
        for i in range(1,25):
            a = i/24
            p = (-.092-.078*sin(a*pi),.106-.088*a,.133-.175*a)
            rod(ink,prev,p,.005,"rubber")
            prev = p


def task_seat(x,y,z,turn):
    with at(x,y,z,turn):
        tube(soft,0,.256,0,.062,.357)
        tube(steel_bright,0,.355,0,.046,.148)
        for i in range(5):
            with at(0,0,0,2*pi*i/5):
                molded(ink,0,.111,.149,.046,.042,.294,tilt=.196)
                for u in (-.013,.013):
                    tube(ink,u,.039,.266,.078,.02,"rubber",roll=pi/2)
        molded(ink,0,.419,0,.496,.057,.51)
        part("fabric","958f90",0,.488,0,.501,.103,.524)
        molded(ink,0,.81,-.239,.494,.666,.085,tilt=-.119)
        part("fabric","b5abac",0,.818,-.203,.447,.604,.095,tilt=-.119)
        molded(soft,0,.648,-.29,.341,.074,.061,tilt=-.119)
        for sign in (-1,1):
            rim(soft,sign*.268,.54,0,.031,.24,.051)
            molded(ink,sign*.268,.667,0,.069,.042,.238)


def waiting_seats():
    # Continuous beam, upholstered shells with piping, bent arms and rubber feet.
    z0 = -4.715
    steel(soft,2.38,.352,z0-.617,.091,.084,1.82)
    for i in range(3):
        z = z0-i*.617
        with at(2.36,0,z):
            molded(ink,0,.409,0,.535,.061,.551)
            part("fabric","fffffa",0,.463,0,.555,.108,.566)
            molded(ink,.233,.697,0,.061,.534,.542,roll=-.164)
            part("fabric","fffef9",.192,.718,0,.115,.516,.571,roll=-.164)
            for u in (-.191,.191):
                for v in (-.23,.23):
                    tube(steel_bright,u,.22,v,.027,.416)
                    tube(ink,u,.013,v,.032,.026,"rubber")
            for v in (-.266,.266):
                rod("869290",(-.242,.496,v),(.145,.496,v),.006,"paint")
                rod("869290",(.105,.529,v),(.177,.931,v),.006,"paint")
            for side in (-.278,.278):
                box(soft,.213,.554,side,.067,.113,.012)
    for i in range(4):
        z = z0+.3085-.617*i
        points = [(2.132,.384,z),(2.132,.612,z),(2.145,.642,z),(2.173,.653,z),
                  (2.49,.653,z),(2.514,.642,z),(2.526,.619,z),(2.526,.37,z)]
        for a,b in zip(points,points[1:]):
            rod(steel_bright,a,b,.023)
        molded(soft,2.331,.665,z,.294,.022,.04)
    ficus(2.48,0,-4.05,.432)


def ficus(x,y,z,w):
    with at(x,y,z):
        h = w*1.17
        part("stone","f4f3ea",0,h*.5,0,w,h,w)
        box("524337",0,h+.002,0,.929*w,.008,.929*w)
        for sign in (-1,1):
            rim("b6ac98",sign*.481*w,h,0,.039*w,.024*w,w)
            rim("b6ac98",0,h,sign*.48*w,w,.024*w,.039*w)
        for i in range(7):
            a = i*2.39
            r = (.183+.046*i)*w
            tall = w*(2.14-.189*i)
            rod("726437",(.12*w*cos(a),h,.12*w*sin(a)),(r*cos(a),h+tall,r*sin(a)),.021*w,"paint")
            for j in range(9):
                f = 1.-.103*j
                angle = a+j*2.39
                length = w*drift(.711,1.123)
                pitch = drift(.447,1.62)
                with at(r*f*cos(a),h+tall*f,r*f*sin(a),angle):
                    part("leaf",pick(("c4d2a4","c2ce9f","a2b17b","d0d39d")),0,
                         length*.479*cos(pitch),length*.479*sin(pitch),length*.76,length,.284*length,
                         tilt=pitch,roll=drift(-.191,.191),shape="blade")


def front_desk():
    with at(-3.602,0,-5.021):
        for i in range(4):
            h = 1.078 if i < 3 else .763
            x = i+.5
            rim("494644",x,.056,-.373,.999,.112,.634)
            box("847970",x,.051+h*.5,-.38,.998,h-.103,.693)
            part("enamel",pick(("fffbf6","f8f6f1")),x,.053+h*.5,-.019,.994,h-.107,.042)
            rim(soft,x,h-.007,-.327,1,.014,.709)
            part("top",ivory,x,h+.021,-.345,.999,.042,.784)
            for side in (-1,1):
                for v in (.146,h-.047):
                    tube("aaa99e",x+side*.451,v,.003,.009,.004,tilt=pi/2)
            rim("766e65",x,.095,-.051,.998,.012,.027)
        part("top",ivory,3.5,.784,-.949,.999,.042,.427)
        part("enamel","fdfdfa",3.977,.431,-.596,.058,.665,1.127)
        part("top",ivory,1.63,.784,-.9,2.732,.042,.406)
        for u,turn in ((1.392,-.096),(1.982,.147)):
            monitor(u,1.12,-.368,turn)
        task_seat(2.984,0,-1.367,-.463)
        ficus(.306,1.12,-.168,.211)
        for j in range(4):
            px = .158+j*.055
            rod("7e8742",(.28,1.367,-.169),(px,1.373,-.045),.005,"paint")
            rod("7e8742",(px,1.373,-.045),(px,1.143,.067),.005,"paint")
            for i in range(4):
                part("leaf","d3e2ac",px+.051*sin(j+i),1.351-.056*i,-.028+.03*i,.134,.152,.05,
                     tilt=.154+.99*sin(i*1.76+j),roll=2.6*sin(i*2.176+j),shape="blade")
            for k in range(10-j*2):
                v = 1.143-.052*k
                rod("7e8742",(px,v,.067),(px,v-.052,.067),.004,"paint")
                part("leaf","d8ddac",px+.038*sin(2.09*k+j),v-.024,.09+.015*sin(k+j),.125,.129,.054,
                     turn=drift(-.612,.612),roll=2.683*sin(2.09*k+j),shape="blade")
        # Photo frame, glazing, dusk silhouette and folding support.
        with at(.648,1.12,-.191,-.268):
            box("6e5842",0,.094,0,.243,.188,.021,tilt=-.188)
            rim("ccaf86",0,.094,.009,.234,.179,.01,tilt=-.188)
            box(ivory,0,.094,.015,.218,.16,.005,tilt=-.188)
            part("photo",white,0,.094,.021,.182,.123,1,tilt=-.188,shape="twig")
            box(warm,0,.056,-.045,.067,.127,.013,tilt=.61)
        # Insulated flask with rolled base, shoulder, neck and screw cap.
        for h,diameter,length,col in ((.013,.091,.026,soft),(.134,.094,.228,"afafa8"),
                                      (.253,.089,.02,warm),(.268,.077,.014,steel_bright),
                                      (.281,.064,.014,soft),(.297,.072,.026,ink),(.315,.071,.009,steel_bright)):
            tube(col,.935,1.12+h,-.282,diameter,length)
        tube(ink,2.244,1.184,-.137,.083,.128,"rubber")
        tube("918b80",2.244,1.247,-.137,.087,.007)
        for k in range(5):
            a = (k-2)*.116
            tube(pick(("b69c76","283540","36363b")),2.224+.01*k,1.254,-.137,.008,.179,roll=-a*.55)
        tray(2.584,1.12,-.367)
        desk_phone(3.233,.805,-.45)
        with at(3.321,.805,-.125,-.063):
            molded("384444",0,.005,0,.331,.01,.229)
            box("d8d1c1",0,.012,0,.303,.005,.208,shape="flat")
            part("print","e8e7e2",0,.015,0,.303,.208,1,tilt=-pi/2,shape="twig")
            rim("b6b5ad",-.151,.018,0,.017,.007,.077)
        # Mug rim, dark liquid and porcelain handle. A closed notebook with pen.
        part("paint",ivory,3.568,.865,-.268,.115,.12,.115,shape="crock")
        tube("d6c7ad",3.568,.926,-.268,.117,.006,"paint")
        tube("49352b",3.568,.93,-.268,.098,.003,"paint")
        part("paint",ivory,3.629,.867,-.268,.073,.087,.089,tilt=pi/2,shape="loop")
        with at(3.783,.805,-.277,-.174):
            for h,col,w,d in ((.005,ink,.225,.161),(.016,"d1c7b1",.217,.156),(.027,soft,.225,.161)):
                molded(col,0,h,0,w,.011,d)
            box(ink,.071,.034,0,.011,.003,.161)
            tube("4a4b4d",-.018,.039,-.033,.013,.154,roll=pi/2)

def tree(x,z,h):
    with at(x,0,z):
        tube("675844",0,h*.309,0,h*.026,h*.618,"paint")
        for i in range(24):
            a = i*2.39
            r = h*drift(.176,.319)*(1-i*.029)
            end = (cos(a)*r,h*(.394+.021*i),sin(a)*r)
            rod("675540",(0,h*(.284+.013*i),0),end,.042,"paint")
            for j in range(3):
                w = h*drift(.175,.304)
                part("tree",pick(("afac90","ded3ad","dbdcba","939974")),
                     end[0]+drift(-.34,.34),end[1],end[2]+drift(-.321,.321),
                     w,w*.883,1,turn=a+j*2.1,tilt=drift(-.57,.79),roll=drift(-.907,.907),shape="twig")


def architecture(joinery=False):
    # Keep bright pools in the lobby. Limit shadow casters to neighbouring fixtures.
    for i,(p,e,r,c) in enumerate(lights):
        lights[i] = p, min(e*.52,1.31), r, c
    lamp(-.85,2.38,-5.743,1.52,3.43,"ffe1ba")
    lamp(2.74,3.84,-6.016,1.54,4.96,"ffddb4")
    # Meeting rails at the landing, wall brackets, stair nosings and inset anti-slip bands.
    for x in (1.114,2.585):
        for i in (0,4,9,13,17):
            h = (i+1)/6
            z = -8.652-i*.286
            tube(soft,x,h+.013,z,.105,.026)
            tube(steel_bright,x,h+.032,z,.081,.017)
            rod(soft,(x,h+.901,z),(x,h+.994,z),.033)
        rod("867869",(x,.106,-8.495),(x,3.091,-13.619),.085)
        rod(warm,(x,1.076,-8.347),(x,1.076,-8.129),.054)
        rod(warm,(x,1.076,-8.129),(x,.87,-8.129),.053)
        rod(warm,(x,4.076,-13.495),(x,4.076,-14.53),.054)
    for i in range(18):
        z = -8.652-i*.286
        h = (i+1)/6
        box("4a4b47",1.853,h+.001,z+.081,1.413,.003,.026,shape="flat")
        rim("857f78",1.853,h-.079,z+.147,1.563,.093,.009)
    # Turned handrail returns. Tie the snub ends back into the posts.
    for x in (1.114,2.585):
        rod(steel_bright,(x,.87,-8.129),(x,.87,-8.652),.037)
        rod(soft,(x,3.,-14.53),(x,4.076,-14.53),.046)
    # Continuous return to the upper glazed gallery and framed service door.
    for j in range(4):
        x = -4.14+j
        rim("484644",x-.5,2.894,-5.299,.009,.447,.016)
    for i in range(3):
        x = .47+.177*i
        rim("7b786f",x,4.34,-7.611,.046,3.23,.171)
    rim(soft,-.111,2.669,-5.296,1.04,.019,.027)
    for z in (() if joinery else (-6.77,-9.405,-11.88,-14.33)):
        with at(4.385,0,z,-pi/2):
            box(soft,0,.131,.078,.987,.217,.015)
            rim(warm,0,.114,.09,.928,.17,.009)
            rim(soft,0,2.106,.108,1.141,.053,.048)
    for i in range(24):
        rim("837567",-.03+i*.109,5.955,-5.404,.034,.064,6.818)
    for z in (-5.984,-8.672):
        tube(soft,3.43,5.969,z,.18,.064)
        tube("ffddae",3.43,5.934,z,.15,.016,"light")
    # Heavier sill and intermediate bars, recessed door seals and canopy shadow gaps.
    for x in (-2.,2.):
        rim(ink,x,.055,.012,1.999,.102,.136)
        rim("868780",x,.112,.01,1.993,.014,.144)
    for y in (2.,3.,5.):
        rim("35383b",0,y,.07,6.02,.067,.039)
    for x in (-2.5,-1.5,-.5,.5,1.5,2.5):
        rim(ink,x+.496,6.002,1.51,.01,.011,2.985)
    for x in (-2.5,2.5):
        tube("444444",x,.043,2.5,.316,.044)
        tube("aeaca7",x,.087,2.5,.273,.022)
        tube("414347",x,5.94,2.5,.304,.032)
        for k in range(6):
            a = k*pi/3
            tube(warm,x+.144*cos(a),.067,2.5+.144*sin(a),.019,.011)
    for y in (.735,2.59,3.735,5.59):
        rim("383738",-6.5,y,.711,5.085,.06,.098)
        rim("979494",-6.5,y+.019,.766,5.123,.013,.024)
    for i in range(6):
        if i in (0,5):
            rim("343635",-9+i,3.174,.653,.062,4.872,.055)
        for y in (1.655,4.655):
            rim("363737",-9+i,y,.636,.033,1.827,.051)
    for y in (.501,2.981):
        rim("6c6962",-7,y,.716,7.99,.012,.018)
    # Back wall and ceiling recede under the bridge, with a second row of wall lights.
    for i in range(10):
        z = -3.64-i
        box("817c75",7.44,2.771,z,4.83,.237,.998)
        rim("454846",5.104,1.29,z,.068,2.58,.033)
        if i%2==0:
            with at(5.117,2.193,z,pi/2):
                rim(ink,0,0,0,.78,.109,.099)
                part("light","ffddad",0,0,.053,.663,.049,.021)
                lamp(0,-.121,.315,.561,1.976)
    for x in (4.856,8.305):
        for j in range(7):
            box("737066",x,1.306,-13.02-j, .168,2.629,.992)
            rim("363c40",x,1.271,-12.52-j,.176,2.547,.022)
    for z in (-13.82,-16.3,-18.54):
        box("797464",6.552,2.787,z,3.713,.313,2.513)
        part("light","ffdda4",6.551,2.612,z,.782,.033,.081)
        lamp(6.56,2.32,z,.61,2.933)
    # Deeper shadow line at the lab wing and flue collars.
    for i in range(18):
        rim("384754",3.148+i*.322,5.672,-.821,.026,.81,.05)
    for i in range(6):
        part("blue","e8eefa",3.5+i,6.014,-.522,.997,.243,.291)
        rim("343638",3.5+i,6.159,-.508,.998,.043,.363)
    for u in (-8.421,-6.234,-4.592):
        with at(u,.788,-.084):
            tube(soft,0,.022,0,.138,.04)
            rod(warm,(0,.022,0),(.085,.232,0),.014)
            rod(warm,(.085,.232,0),(-.079,.383,.012),.015)
            tube(soft,-.079,.373,.012,.098,.137,roll=.41)
            tube("ffe9b7",-.053,.312,.012,.096,.018,"light",roll=.41)
    for h in (5.298,6.091):
        rim(soft,5.911,h,-.856,5.932,.057,.178)
    for x in (3.53,3.98):
        for y in (8.359,8.925):
            tube(ink,x,y,-1.95,.258,.047)
    # Cabinets and distinct service equipment silhouettes behind the upper glazing.
    for x in (3.72,4.74,5.76):
        box("b1af9e",x,3.432,-1.922,.982,.859,.66)
        box(ivory,x,3.891,-1.922,1,.056,.727)
        for j in range(3):
            u = x-.308+j*.132
            tube("a87037",u,4.013,-1.71,.078,.188,"paint")
            tube("e2d9be",u,4.012,-1.71,.08,.102,"paint")
            tube(soft,u,4.119,-1.71,.061,.031,"rubber")
    for x,z,h in ((-13.28,-2.14,7.46),(-14.34,1.44,5.233),(3.23,-21.05,8.253),
                  (7.692,-17.07,6.368),(-9.929,15.731,8.17),(-3.64,16.91,8.753),
                  (1.281,18.653,8.231),(6.341,9.211,8.54),(9.556,12.787,7.413)):
        tree(x,z,h)
    # Return glazing opens onto a planted light well.
    box("636457",-4.01,.188,-3.572,1.423,.376,1.701)
    for i in range(8):
        part("tree","ccd5a6",-3.92,.804,-4.203+i*.16,.847,1.03,1,
             turn=pi/2+drift(-.61,.61),roll=drift(-.3,.3),shape="twig")
    lamp(-3.64,2.171,-3.529,1.384,2.791,"d3e2f1")
    for i in range(163):
        x = drift(-11.893,4.617)
        z = .811+rand.random()**3*.914 if x < -3 else drift(3.434,5.381)
        part("leaf",pick(("b36d25","d99f59","eaad74")),x,.005,z,.091,.092,.032,
             turn=drift(-3,3),tilt=-pi/2,shape="blade")
