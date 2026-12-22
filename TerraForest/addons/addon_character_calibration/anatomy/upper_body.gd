# SPDX-License-Identifier: 0BSD
# Original CC0-1.0 anatomical control cage, in millimetres. Facing -Z.
# One surface from sternum to wrists. The two sides share the midline.
extends RefCounted

var open:=PackedVector4Array()
var down:=PackedVector4Array()
var quads:=PackedInt32Array()
var midline:={}
var triangles:=PackedInt32Array()
var bones:=PackedInt32Array()
var weights:=PackedFloat32Array()
var inset:=0.

# Rows around the rib cage. Height, outer radius, chest and back depth,
# lateral ends of the front and back panels, and rise to the flank.
# The ring just below the chest and the one on the clavicles bound
# the armholes. There is no wall closing the socket.
const RIBS:=[
	[966,142,96,110,117,57,65,0],
	[968,146,101,114,120,59,68,0],
	[986,147,103,116,121,59,70,0],
	[1026,143,109,113,117,59,70,0],
	[1056,136,111,106,109,58,66,2],
	[1070,134,112,104,108,58,66,2],
	[1084,133,111,102,108,58,66,2],
	[1112,133,109,100,107,58,65,4],
	[1145,137,108,102,111,58,69,6],
	[1180,144,110,108,118,61,73,6],
	[1218,150,114,117,122,65,80,5],
	[1252,154,118,123,126,69,86,4],
	[1279,158,121,127,129,71,91,3],
	[1302,160,119,130,131,69,93,4],
	[1320,161,117,130,132,68,94,6],
	[1339,160,118,129,133,70,92,12],
	[1355,0,121,128,134,81,92,0],
	[1393,0,119,123,132,90,90,0],
	[1433,0,108,114,128,84,86,0],
	[1469,131,90,104,121,73,82,55],
	[1486,102,79,98,98,61,74,50],
	[1499,76,68,89,70,51,68,46],
	[1522,61,60,78,56,41,62,35],
	[1542,55,55,73,50,37,57,24],
	[1569,53,53,72,48,35,55,10],
	[1586,52,52,71,47,34,54,0],
	[1588,50,50,69,45,33,52,0]]
const PIT:=15
const CLAVICLE:=PIT+4

# Paired landmarks on the deltoid, front and rear folds, and floor of
# the axilla. Each row runs from acromion to chest along a curved path.
# Top XY, arm centre XY, medial XY, anterior and posterior depth.
const RAISED:=[
	[145,1521,149,1412,169,1373,88,91],
	[166,1515,166,1423,177,1393,84,86],
	[184,1511,181,1436,188,1403,75,79],
	[205,1510,199,1443,203,1409,70,71],
	[226,1510,221,1448,222,1410,67,65],
	[248,1507,244,1450,243,1408,63,59],
	[271,1504,267,1450,265,1405,57,55],
	[291,1498,290,1450,287,1403,52,53],
	[312,1494,312,1450,310,1402,50,52],
	[332,1492,332,1450,331,1401,50,52]]
const LOWERED:=[
	[150,1513,142,1407,145,1358,95,96],
	[171,1507,155,1416,150,1363,87,87],
	[194,1502,170,1422,156,1364,81,81],
	[216,1495,186,1424,162,1361,76,74],
	[236,1483,201,1418,167,1355,71,68],
	[251,1465,210,1407,169,1345,65,63],
	[261,1442,215,1391,172,1333,59,58],
	[267,1416,218,1372,173,1318,56,55],
	[270,1387,222,1350,175,1303,53,53],
	[268,1358,225,1322,176,1286,50,52]]

# The new cap is defined on the same station grid before bringing the
# humerus inboard. The short shelf at the end of the clavicle rolls
# onto a sloping side plane. The front fold stays below the pec.
const HIGH_CAP:=[
	[145,1521,149,1412,169,1373,87,91],
	[166,1518,166,1423,177,1393,82,85],
	[184,1516,181,1436,188,1403,75,78],
	[205,1514,199,1443,203,1409,70,70],
	[226,1512,221,1448,222,1410,66,63],
	[248,1506,244,1450,243,1408,61,58],
	[271,1501,267,1450,265,1405,56,55],
	[291,1497,290,1450,287,1403,52,53],
	[312,1494,312,1450,310,1402,50,52],
	[332,1492,332,1450,331,1401,50,52]]
const REST_CAP:=[
	[147,1508,142,1407,145,1358,94,96],
	[169,1501,155,1416,150,1363,87,87],
	[189,1496,170,1422,156,1364,80,81],
	[208,1489,186,1424,162,1361,74,73],
	[229,1479,201,1418,167,1355,69,67],
	[246,1458,210,1407,169,1345,64,62],
	[258,1434,215,1391,173,1333,59,58],
	[263,1411,218,1372,175,1318,56,55],
	[265,1386,222,1350,176,1303,53,53],
	[265,1358,225,1322,176,1286,50,52]]

# Humerus, epicondyles, ulna and radius. Distance from midline, outer
# and inner radii, flexor and extensor depths, and sweep in depth.
const ARM:=[
	[354,41,47,53,54,-1],[377,41,47,54,51,-2],
	[399,40,46,53,47,-2],[423,39,44,48,44,-1],
	[447,38,40,41,40,1],[469,36,36,37,38,3],
	[486,35,34,35,37,4],[498,34,35,34,38,5],
	[506,34,34,35,38,5],[517,34,33,37,36,4],
	[532,36,35,40,36,2],[550,39,37,42,38,0],
	[572,40,38,44,38,-2],[595,38,36,43,37,-3],
	[616,34,34,41,37,-3],[644,30,31,37,35,-2],
	[670,26,28,34,34,-1],[691,24,25,32,32,0],
	[709,22,23,31,31,0],[723,21,22,30,30,0]]

static func bell(t:float,centre:float,radius:float)->float:
	var x:=(t-centre)/radius
	return exp(-x*x)

func _point(p:Vector3,q:Vector3,side:float,station:=0.) -> int:
	open.append(Vector4(p.x*side,p.y,p.z,station))
	down.append(Vector4(q.x*side,q.y,q.z,station))
	return open.size()-1

func _quad(a:int,b:int,c:int,d:int,side:float)->void:
	quads.append(a)
	quads.append(b if side>0. else d)
	quads.append(c)
	quads.append(d if side>0. else b)

func _chest(r:int,k:int)->Vector3:
	var h:Array=RIBS[r]
	var back:=k>11
	var sign_z:=1. if back else -1.
	var j:=mini(k,22-k)
	var y:=float(h[0])
	var edge:=float(h[4])
	var border:=float(h[6] if back else h[5])
	var height:=smoothstep(1340.,1470.,y)
	var taper:=smoothstep(1469.,1586.,y)
	var x:float
	var z:float
	if j<=8:
		var u:float=[0.,.093,.218,.36,.535,.70,.83,.93,1.][j]
		x=edge*u
		var depth:=float(h[3] if back else h[2])
		var arc:=lerpf(2.7,1.7,taper)
		z=depth-(depth-border)*pow(u,arc)
		# Sternum, lower pectoral border, scapular plane and spinal furrow.
		if back:
			z+=bell(y,1380.,91.)*(9.*bell(x,87.,40.)-6.*bell(x,27.,19.))
			z-=bell(x,0.,15.)*(6.-4.*taper)
		else:
			var pec:=bell(x,85.,66.)*smoothstep(4.,38.,x)
			z+=pec*(14.*bell(y,1379.,64.)-3.*bell(y,1330.,15.))
			y-=pec*7.*bell(y,1345.,30.)
			z-=bell(x,0.,13.)*bell(y,1380.,107.)*6.
			y+=height*(1.-taper)*u*9.
		y+=float(h[7])*(.47 if back else .20)*u*u
	else:
		var f:=float(j-8)/3.
		x=lerpf(edge,float(h[1]),sin(f*PI*.5))
		z=border*cos(f*PI*.5)
		y+=float(h[7])*lerpf(.47 if back else .20,1.,sin(f*PI*.5))
		if not back:y+=height*(1.-taper)*(1.-f)*9.
		if r==PIT:y+=9.*sin(f*PI*.5)+7.*bell(z,0.,30.)
		if k==11:z=0.
	return Vector3(x,y,z*sign_z+smoothstep(1470.,1550.,y)*5.)

func _rim(r:int,k:int,side:float)->int:
	var key:=r*23+k
	if midline.has(key):return midline[key]
	var p:=_chest(r,k)
	var q:=p
	var lateral:=smoothstep(62.,147.,p.x)*smoothstep(1200.,1365.,p.y)
	q.x-=lateral*(13.-10.*smoothstep(1400.,1500.,p.y))
	# Let the rib wall turn into the floor of the socket before the
	# first arm ring. A return lip here trapped a pocket of shadow.
	q.x-=4.6*lateral*bell(p.y,1365.,42.)*bell(p.z,3.,53.)
	q.y-=lateral*(5.+7.*bell(p.y,1365.,54.))
	q.z+=lateral*(1.5+4.*smoothstep(0.,80.,-p.z))
	if inset>0.:
		# Sloping trapezius with a shallow hollow behind the collarbone.
		var trap:=bell(p.x,124.,46.)*smoothstep(1450.,1520.,p.y)
		q.y-=trap*(9.+3.*bell(p.z,-27.,27.))
		q.z+=trap*2.5
	var id:=_point(p,q,side)
	if k==0 or k==22:midline[key]=id
	return id

static func _shoulder(row:Array,t:float,i:int,raised:float)->Vector3:
	var c:=cos(t)
	var s:=sin(t)
	var high:=maxf(c,0.)
	var low:=maxf(-c,0.)
	var x:float=row[2]+(row[0]-row[2])*high+(row[4]-row[2])*low
	var y:float=row[3]+(row[1]-row[3])*high+(row[5]-row[3])*low
	var depth:=float(row[6] if s>0. else row[7])
	# The two axillary folds bracket a hollow. The deltoid narrows to a
	# V as it inserts, with separate anterior and posterior borders.
	# The pectoral fold climbs to the humerus in front. The latissimus
	# comes from lower down the flank, extending farther along the arm.
	var anterior:=s>0.
	var fold:=bell(i,1.6 if anterior else 1.65,2.4)
	var lip:=bell(c,-.62+i*(.108 if anterior else .12),.26)
	depth+=fold*((24. if anterior else 15.)*lip-14.*low*low)
	# Keep the short lower border here. The narrowing outer surface
	# is fitted across the arm rings after subdivision.
	var split:=bell(c,-.48+.108*i,.25)*bell(i,4.,2.8)
	depth-=split*(6. if s>0. else 5.)
	depth+=bell(i,5.,2.9)*bell(c,.41,.47)*6.
	depth+=bell(i,7.,2.9)*bell(c,-.36,.46)*6.
	# The apex lies above and between the folds when the arm is out.
	# Adduction compresses that hollow towards the chest wall.
	y-=fold*(3.+8.*raised)*bell(c,-.72,lerpf(.23,.19,raised))
	y+=fold*(3.+11.*raised)*bell(c,-1.,lerpf(.12,.086,raised))
	if not anterior:
		# The back fold runs up from the flank across the teres major.
		# Let the inner triceps descend without pinching it against
		# the ribs. Leave the front attachment and shared centre fixed.
		var back:=smoothstep(.02,.59,-s)
		var root:=bell(i,1.,1.55)
		var arm:=bell(i,5.6,2.15)
		var inside:=bell(c,-.67,.43)
		var close:=1.-raised
		x+=back*inside*close*1.2*root
		y+=back*inside*(5.2*bell(i,3.55,1.85)-4.5*root-1.6*arm)
		# The long head nestles into the back fold at rest. Its raised
		# profile otherwise projects a second lip across the inner arm.
		depth+=back*((7.-4.5*close)*arm*bell(c,-.47,.36)+4.*root*lip)
	y+=high*3.*bell(i,5.,2.8)*bell(s,.22,.52)
	var z:=-s*depth+2.*high-2.*low
	return Vector3(x,y,z)

static func _limb(h:Array,t:float)->Vector3:
	var x:=float(h[0])
	var c:=cos(t)
	var s:=sin(t)
	var y:=c*float(h[1] if c>0. else h[2])
	var z:=float(h[5])-s*float(h[3] if s>0. else h[4])
	# The bellies and tendons peak at different positions along the arm.
	var biceps:=bell(x,391.,66.)*bell(c,-.23,.57)
	var triceps:=bell(x,360.,70.)*bell(c,-.15,.66)
	var tendon:=bell(x,472.,44.)*bell(c,-.19,.25)
	var olecranon:=bell(x,508.,18.)*bell(c,.05,.43)
	var radial:=bell(x,554.,61.)*bell(c,.57-.003*(x-540.),.35)
	var extensor:=bell(x,581.,68.)*bell(c,.43,.48)
	var groove:=bell(x,595.,91.)*bell(c,-.28,.16)
	var peak:=11.*biceps+6.*tendon+9.*radial-3.*groove
	if s<0.:
		peak=8.*triceps+7.5*olecranon+5.*extensor-3.*groove
	z-=s*peak
	y+=c*(3.*bell(x,560.,49.)+2.*bell(x,708.,12.)*maxf(0.,-s))
	y+=3.*s*bell(x,557.,79.)
	return Vector3(x,1450.+y,z)

func _half(side:float)->void:
	var rows:=[]
	for r in RIBS.size():
		var row:=PackedInt32Array()
		for k in 23:
			row.append(-1 if r>PIT and r<CLAVICLE and k>8 and k<14 else _rim(r,k,side))
			if r>0 and k>0 and not (r>PIT and r<=CLAVICLE and k>8 and k<=14):
				_quad(rows[-1][k-1],rows[-1][k],row[k],row[k-1],side)
		rows.append(row)
	# Walk the opening in the rib cage, starting at its highest point.
	var edge:=PackedInt32Array()
	for k in range(11,7,-1):edge.append(rows[CLAVICLE][k])
	for r in range(CLAVICLE-1,PIT-1,-1):edge.append(rows[r][8])
	for k in range(9,15):edge.append(rows[PIT][k])
	for r in range(PIT+1,CLAVICLE+1):edge.append(rows[r][14])
	for k in range(13,11,-1):edge.append(rows[CLAVICLE][k])
	assert(edge.size()==20)
	var up:=HIGH_CAP if inset>0. else RAISED
	var rest:=REST_CAP if inset>0. else LOWERED
	for i in RAISED.size()+ARM.size():
		var ring:=PackedInt32Array()
		for j in 20:
			var t:=TAU*j/20.
			if i<RAISED.size():
				ring.append(_point(_shoulder(up[i],t,i,1.),_shoulder(rest[i],t,i,0.),side,i+1.))
			else:
				var p:=_limb(ARM[i-RAISED.size()],t)
				# Continue the lowered control tangents beyond the last
				# corrective row so subdivision cannot pull it towards T.
				var q:=Vector3(204.,1440.,0.)+Basis(Vector3.BACK,-1.405)*(p-Vector3(204.,1450.,0.))
				ring.append(_point(p,q,side,i+1.))
		for j in 20:_quad(edge[j],edge[(j+1)%20],ring[(j+1)%20],ring[j],side)
		edge=ring

# Subdivide the same cage in both poses. Face and edge points are shared
# across the chest, arm and back, including the four armhole corners.
var borders:={}
func _refine(src:PackedVector4Array,faces:PackedInt32Array,out:PackedInt32Array,emit:bool)->PackedVector4Array:
	var pts:=PackedVector4Array()
	var counts:=PackedInt32Array()
	pts.resize(src.size())
	counts.resize(src.size())
	var edges:={}
	var outer:={}
	for i in range(0,faces.size(),4):
		var center:=(src[faces[i]]+src[faces[i+1]]+src[faces[i+2]]+src[faces[i+3]])*.25
		var f:=pts.size()
		pts.append(center)
		var prev:=-1
		var initial:=-1
		for j in 4:
			var a:=faces[i+j]
			var b:=faces[i+((j+1)%4)]
			var key:=Vector2i(mini(a,b),maxi(a,b))
			var e:int=edges.get(key,-1)
			if e<0:
				e=pts.size()
				pts.append((src[a]+src[b]+center)*.25)
				edges[key]=e
				outer[key]=Vector2i(a,b)
			else:
				pts[e]+=center*.25
				outer.erase(key)
			pts[a]+=center+src[a]+src[b]
			counts[a]+=1
			if emit:
				if j==0:initial=e
				else:out.append_array(PackedInt32Array([a,e,f,prev]))
				prev=e
		if emit:out.append_array(PackedInt32Array([faces[i],initial,f,prev]))
	for i in src.size():
		var n:=float(counts[i])
		assert(n>=1.)
		pts[i]=(pts[i]/n+src[i]*(n-3.))/n
	var rim:={}
	for key in outer:
		var pair:Vector2i=outer[key]
		var a:=pair.x
		var b:=pair.y
		var mid:int=edges[key]
		pts[mid]=(src[a]+src[b])*.5
		rim[a]=rim.get(a,Vector4.ZERO)+src[b]
		rim[b]=rim.get(b,Vector4.ZERO)+src[a]
		if emit:
			borders[a]=mid
			borders[mid]=b
	for i in rim:pts[i]=src[i]*.75+rim[i]*.125
	return pts

# Relief on the subdivided surface. Keep the clavicle a distinct ridge,
# leave space below it, and let the pectoral border run into the front fold.
func _relief(p:Vector3,raised:bool)->Vector3:
	var x:=absf(p.x)
	var y:=p.y
	var z:=p.z
	if inset>0. and y>1290.:return _girdle(p,x,raised)
	if x>196.:return p
	var side:=1.-smoothstep(122.,182.,x)
	var mask:=side*smoothstep(29.,74.,absf(z))
	if mask==0.:return p
	if z<0.:
		if y<1355.:p.z-=mask*_abdomen(p.x,y)
		if y<1290.:return p
		var notch:=bell(x,0.,20.)*bell(y,1487.,16.)
		var collar:=1476.+x*.17+4.*sin(x*.047)
		var clavicle:=bell(y,collar,10.)*smoothstep(1.,16.,x)*(1.-smoothstep(87.,123.,x))
		var throat:=bell(x,12.+.31*(y-1482.),7.)*smoothstep(1474.,1532.,y)
		var hollow:=bell(y,collar-13.,15.)*bell(x,92.,43.)
		var channel:=bell(x,144.-.57*(y-1422.),14.)*bell(y,1430.,47.)
		var lower:=bell(y,1329.+.002*(x-65.)*(x-65.),9.)*bell(x,78.,59.)
		p.z+=mask*(5.*notch-6.*clavicle-4.*throat+3.*hollow+4.*channel+3.*lower)
	else:
		var spine:=bell(x,0.,11.)
		var scapula:=bell(y,1417.+.34*x,12.)*bell(x,95.,55.)
		var lower:=bell(y,1350.+.48*(x-84.),22.)*bell(x,84.,30.)
		var trap:=bell(x,52.+.30*(y-1380.),19.)*bell(y,1430.,73.)
		var lat:=bell(x,131.-.27*(1340.-y),30.)*bell(y,1260.,98.)
		p.z+=mask*(5.*scapula+5.*lower+4.*trap-2.5*spine+5.*lat)
	return p

# Fit the palpable landmarks before adjusting the width. The collarbone
# meets the shoulder blade over the humeral head. Its outer end rotates
# higher in abduction, while its sternal end stays close to the notch.
func _girdle(p:Vector3,x:float,raised:bool)->Vector3:
	if x>=233.:return p
	var y:=p.y
	var z:=p.z
	var lift:=(18. if raised else 0.)*smoothstep(20.,172.,x)
	# Keep the acromion in the change of slope, without putting a knob
	# on the silhouette. Its front edge catches the light below the crest.
	var tip:=bell(x,186.,24.)*bell(z,-29.,22.)*smoothstep(1464.,1492.,y)
	p.z-=1.4*tip
	var mask:=(1.-smoothstep(160.,224.,x))*smoothstep(8.,63.,absf(z))
	if z<0.:
		if y<1355.:p.z-=mask*_abdomen(p.x,y)
		var collar:=1476.+.063*x+3.*sin(x*.048)+lift
		var shaft:=smoothstep(4.,24.,x)*(1.-smoothstep(149.,192.,x))
		var notch:=bell(x,0.,20.)*bell(y,1487.,16.)
		var throat:=bell(x,14.+.30*(y-1482.),8.)*smoothstep(1474.,1532.,y)
		var hollow:=bell(x,106.,58.)*bell(y,collar-16.,18.)
		var bone:=shaft*bell(y,collar,13.)
		# Sweep the outer edge of the pectoral towards its insertion.
		var channel:=bell(x,151.-.43*(y-1422.),16.)*bell(y,1434.,47.)
		var pec:=bell(x,109.,55.)*bell(y,1391.+.32*(x-90.),44.)
		var lower:=bell(y,1330.+.006*(x-66.)*(x-66.),11.)*bell(x,78.,59.)
		p.z+=mask*(5.*notch-5.3*bone-4.*throat+2.6*hollow+3.1*channel+2.6*lower-4.*pec)
		p.y+=mask*(.85*bone-.7*hollow)
	else:
		# The spine of the scapula leads out of the flat medial blade
		# towards the acromion, with the trapezius crossing its root.
		var blade:=1413.+.41*x+lift
		var crest:=bell(y,blade,15.)*bell(x,116.,66.)
		var plane:=bell(x,91.,51.)*bell(y,blade-29.,27.)
		var edge:=bell(x,61.-.24*(y-1383.),13.)*bell(y,1398.,54.)
		var trap:=bell(x,44.+.37*(y-1380.),24.)*bell(y,1424.,80.)
		var lat:=bell(x,131.-.27*(1340.-y),30.)*bell(y,1260.,98.)
		p.z+=mask*(5.2*crest+3.7*plane-2.8*edge+5.*trap-2.5*bell(x,0.,11.)+5.*lat)
	return p

# Depth in front of the rib cage and abdominal wall. The two sides of the
# rectus have independent tendinous intersections, tapering into the flank.
static func _abdomen(signed_x:float,y:float)->float:
	var x:=absf(signed_x)
	var offset:=clampf(signed_x/25.,-1.,1.)
	var width:=61.+11.*bell(y,1210.,114.)-14.*bell(y,995.,81.)
	var wall:=bell(y,1162.,154.)
	var rectus:=bell(x,.5*width,.51*width)
	var arch:=1289.-.54*x-.002*x*x
	var top:=1.-smoothstep(1300.,1346.,y)
	var depth:=wall*(5.6*rectus-2.2*bell(x,width,15.)-1.6*bell(x,0.,10.))
	# Round the ends of each belly into a short oblique interruption.
	var cut1:=bell(y,1223.+5.*offset+.17*x,10.)*bell(x,29.,30.)
	var cut2:=bell(y,1162.-4.*offset-.19*x,10.)*bell(x,40.,28.)
	var cut3:=bell(y,1080.+3.*offset+.17*x,12.)*bell(x,25.,32.)
	depth+=rectus*(2.5*bell(y,1260.-.27*x,33.)+2.*bell(y,1190.,30.)+2.3*bell(y,1119.,44.))
	depth-=smoothstep(1.,13.,x)*(3.1*cut1+3.*cut2+1.9*cut3)
	var oblique:=bell(x,100.+.12*(y-1164.),26.)
	depth+=4.4*oblique*bell(y,1134.+.55*(x-86.),92.)
	depth+=bell(x,93.,42.)*(2.5*bell(y,arch+30.,28.)-1.8*bell(y,arch,19.))
	var rib:=y-.60*(x-114.)
	depth+=bell(x,119.,21.)*(1.9*bell(rib,1296.,14.)+1.6*bell(rib,1265.,15.))
	depth-=2.2*bell(y,994.+.77*x,14.)*bell(x,98.,42.)
	depth+=1.3*bell(x,3.,9.)*bell(y,1061.,7.)-5.8*bell(x,0.,7.8)*bell(y,1072.,10.)
	return depth*top*smoothstep(968.,997.,y)

# Shape the hollow between the folds on the two cages independently.
# d travels along the arm even when it has rotated down beside the ribs.
static func _axilla(p:Vector3,d:float,raised:bool)->Vector3:
	if d<=0. or d>=7. or p.y>1505.:return p
	var front:=p.z<0.
	var centre:=2.7 if front else 2.1
	var fold:=bell(d,centre,2.1)*smoothstep(0.,1.4,d)*(1.-smoothstep(5.,7.,d))
	var height:=1393.+7.*(d-3.) if raised else 1361.-4.*(d-3.)
	var mask:=fold*(1.-smoothstep(height+16.,height+38.,p.y))
	var depth:=absf(p.z)
	var lip:=bell(depth,(43. if front else 48.)-3.*(d-3.),16.)
	# Blend the floor into each fold with one continuous tangent. Leave
	# a shallower arch between the folds when the arm is at the side.
	if raised:
		p.y+=mask*(7.*bell(p.z,-3.,23.)-(5. if front else 3.)*lip)
		p.z+=signf(p.z)*mask*(3.5*lip-2.*bell(depth,22.,13.))
	else:
		p.y-=mask*(1.9*bell(p.z,-3.,28.)+(2. if front else 1.)*lip)
		p.z+=p.z*mask*(.055*lip+.12*bell(depth,23.,18.))
	if p.z>0.:
		# Sweep the crease up and out towards the deltoid. The fold
		# flattens under tension and closes against the arm at rest.
		var along:=d-3.5-.024*(p.y-height)
		var back:=smoothstep(12.,47.,p.z)*(1.-smoothstep(height+40.,height+84.,p.y))
		back*=smoothstep(0.,1.5,d)*(1.-smoothstep(5.,7.,d))
		var line:=bell(along,0.,1.04 if raised else 1.38)
		var ridge:=bell(along,-1.45,1.4)
		p.z+=back*(3.6*ridge-(3.5 if raised else 4.5)*line)
		p.y+=back*bell(depth,46.,23.)*(1.5*line-2.*ridge)
		if not raised:
			# Fill the pinched corner where the back fold joins the
			# inner arm. Fade to zero at the centre of the socket.
			# Ease the fill back to the arm before the last corrected
			# ring. A hard cut here kinks the surface across the triceps.
			var bridge:=bell(d,3.8,2.3)*bell(p.y,1354.,29.)
			bridge*=smoothstep(0.,2.,d)*(1.-smoothstep(4.5,7.,d))
			p.z+=bridge*13.5*smoothstep(0.,35.,depth)
			p.y-=bridge*2.*bell(depth,31.,22.)
	return p

# Around the outside of the humerus, angle zero faces away from the torso.
# Use the same coordinates on both cages so the attachment follows the
# humerus as the clavicle turns. Keep the relief clear of the axillary folds.
func _deltoid(p:Vector3,d:float,h:float)->Vector3:
	if d<=3. or d>=14. or h<=-16.:return p
	var angle:=atan2(p.z,h)
	var mask:=smoothstep(3.,5.8,d)*(1.-smoothstep(12.,14.,d))*smoothstep(-16.,16.,h)
	# The front fibres stop sooner than the rear ones. Both converge
	# on a narrow attachment just anterior to the lateral midline.
	var axis:=-.12+.043*(d-8.)
	var arc:=sqrt((angle-axis)*(angle-axis)+.046)
	var edge:=d-11.+arc*(2.36 if angle<axis else 2.02)
	var centre:=bell(angle,axis,.5)*bell(d,7.3,2.65)
	var anterior:=bell(angle,-1.02+.094*(d-7.),.48)*bell(d,6.5,2.6)
	var posterior:=bell(angle,1.12-.146*(d-7.),.48)*bell(d,7.06,2.7)
	var bulk:=(6.*centre+4.9*anterior+6.6*posterior)*(1.-smoothstep(-1.85,.68,edge))
	# Round off the end of the deltoid. The borders fade out separately
	# into the biceps and triceps, avoiding a continuous groove.
	var border:=bell(edge,0.,.97)*smoothstep(.24,.74,arc)
	var insertion:=bell(angle,axis,.46)*bell(d,9.94,1.66)
	var plane:=bell(angle,-.05,.91)*bell(d,11.54,1.29)
	var depth:=mask*(bulk-2.6*border+1.9*insertion-2.65*plane)
	if inset>0.:
		# Anterior and posterior fibres fan out from a flatter lateral
		# face. The anterior head starts higher and ends sooner.
		var front:=bell(angle,-.94+.10*(d-6.),.38)*bell(d,5.4,2.1)
		var rear:=bell(angle,1.08-.12*(d-6.),.41)*bell(d,6.35,2.2)
		var side:=bell(angle,-.04,.64)*bell(d,6.6,1.52)
		depth+=mask*(3.4*front+2.1*rear-1.5*side+.65*insertion)
	# The rear deltoid crosses the lateral head obliquely. The two
	# volumes overlap near the outer arm and separate towards the back.
	# End the shallow hollow before the inner arm and the rear fold.
	if angle>.2:
		var back:=smoothstep(.2,.82,angle)*(1.-smoothstep(1.43,1.84,angle))
		var seam:=d-10.9+1.82*angle
		depth+=mask*back*(1.45*bell(seam,-1.52,1.52)-1.35*bell(seam,.24,1.12))
	p.y+=cos(angle)*depth
	p.z+=sin(angle)*depth
	return p

# Key the anterior deltoid into the biceps and carry a separate, longer
# posterior plane into the triceps. Coordinates follow the arm across poses.
func _arm_planes(p:Vector3,d:float)->Vector3:
	if d<2. or d>26.:return p
	var h:=p.y-1450.
	var a:=absf(p.x)
	var front:=smoothstep(4.,48.,-p.z)
	var rear:=smoothstep(4.,48.,p.z)
	if d<19.:
		var extent:=smoothstep(2.,5.,d)*(1.-smoothstep(16.,19.,d))
		p=_deltoid(p,d,h)
		var belly:=bell(h,-10.+.07*(a-385.),23.)*bell(a,384.,64.)
		var groove:=bell(h,16.-.17*(a-360.),10.)*bell(a,387.,66.)
		var brachialis:=bell(h,26.-.1*(a-400.),13.)*bell(a,420.,53.)
		# The long head rises beside the back fold. The shorter outer
		# belly emerges lower and sweeps towards the common tendon.
		var head:=bell(h,19.-.22*(a-364.),20.)*bell(a,371.,56.)
		var long_head:=bell(h,-17.+.065*(a-346.),21.)*bell(a,343.,73.)
		var split:=bell(h,1.-.26*(a-365.),14.)*bell(a,362.,57.)
		p.z+=extent*(front*(-5.*belly+3.9*groove-3.7*brachialis)
			+rear*(6.8*head+5.4*long_head-2.85*split))
		# The lateral septum separates the upper arm from the extensors.
		var furrow:=bell(p.z,4.+.19*(a-407.),14.)*bell(a,406.,69.)
		var lateral:=4.3*bell(a,388.,51.)-4.*furrow
		var medial:=3.*bell(a,380.,53.)-1.6*bell(a,307.,32.)
		var outer_head:=bell(p.z,29.+.125*(a-354.),17.)*bell(a,368.,54.)
		lateral+=4.4*outer_head
		medial+=bell(a,372.,62.)*(1.9*bell(p.z,-24.,16.)-2.1*bell(p.z,0.,12.))
		p.y+=extent*(smoothstep(18.,40.,h)*lateral-smoothstep(18.,42.,-h)*medial)
		if p.z>0.:
			# Reinforce the sloping plane across the back and side, without
			# carrying a circumferential groove around the entire arm.
			var flare:=bell(a,365.,50.)*bell(h,30.-.18*(a-360.),14.)
			p.z+=extent*rear*2.7*flare
			var tendon:=bell(h,2.,14.)*bell(a,435.,36.)
			var inside:=bell(h,-20.+.16*(a-398.),13.)*bell(a,404.,56.)
			p.z+=extent*rear*(2.5*inside-2.2*tendon)
		else:
			var sweep:=h+.23*(a-382.)
			var curl:=bell(sweep,-12.,14.)*bell(a,397.,51.)
			var seam:=bell(sweep,9.,8.)*bell(a,356.,52.)
			p.z+=extent*front*(1.4*seam-1.8*curl)
	if d>12.:p=_elbow(p,a,h)
	return p

static func _elbow(p:Vector3,a:float,h:float)->Vector3:
	var z:=p.z
	var outer:=smoothstep(9.,34.,h)
	var inner:=smoothstep(9.,34.,-h)
	var front:=smoothstep(4.,29.,-z)
	var rear:=smoothstep(5.,34.,z)
	# Staggered epicondyles. Leave a depression behind the radial head.
	p.y+=outer*(3.7*bell(a,499.,16.)*bell(z,12.,17.)-2.*bell(a,521.,15.)*bell(z,15.,13.))
	p.y-=inner*(4.7*bell(a,494.,16.)*bell(z,10.,14.)-1.4*bell(a,511.,14.)*bell(z,17.,14.))
	# The crease crosses the inner elbow just distal to the biceps tendon.
	var crease:=bell(a,502.+h*.34,8.)*bell(h,-3.,25.)
	var cord:=bell(a,477.,33.)*bell(h,-8.+.15*(a-480.),8.)
	var radial:=bell(a,523.,57.)*bell(h,23.-.18*(a-510.),12.)
	var pit:=bell(a,492.,26.)*bell(h,7.-.12*(a-493.),9.)
	p.z+=front*(2.6*crease+3.1*pit-2.3*cord-4.*radial)
	# Broad, flat tendon leading to the tip, then the subcutaneous ulna.
	var tip:=bell(a,508.,13.)*bell(h,1.,13.)
	var flat:=bell(a,467.,37.)*bell(h,1.,17.)
	var edges:=bell(absf(h),15.,9.)*bell(a,503.,24.)
	var ulna:=bell(a,552.,41.)*bell(h,-.29*(a-510.),10.)
	p.z+=rear*(2.*tip-2.6*flat-1.7*edges+2.7*ulna)
	if a>474.:
		# A shallow change of plane between the extensor mass and ulna.
		var sweep:=h+.22*(a-550.)
		var taper:=bell(a,559.,47.)*smoothstep(474.,512.,a)*(1.-smoothstep(580.,644.,a))
		p.z+=taper*rear*(2.1*bell(sweep,16.,13.)-1.65*bell(sweep,1.,8.))
		p.y+=taper*outer*(1.6*bell(z,-16.,14.)-1.4*bell(z,1.,10.))
	return p

func _bind(id:int,a:int,b:int,mix:float)->void:
	bones[4*id]=a
	bones[4*id+1]=b
	weights[4*id]=1.-mix
	weights[4*id+1]=mix

func _weight(i:int,p:Vector3,d:float,j:Dictionary)->void:
	var tag:="_L" if p.x<0. else "_R"
	var x:=absf(p.x)
	if d<.01:
		if p.y<1125.:_bind(i,j.Pelvis,j.Lumbar,smoothstep(970.,1100.,p.y))
		elif p.y<1240.:_bind(i,j.Lumbar,j.Spine,smoothstep(1125.,1240.,p.y))
		elif p.y>1495.:_bind(i,j.Chest,j.Neck,smoothstep(1495.,1600.,p.y)* (1.-smoothstep(45.,115.,x)))
		else:_bind(i,j.Spine,j.Chest,smoothstep(1240.,1340.,p.y))
	elif d<3.:_bind(i,j.Chest,j["Clavicle"+tag],smoothstep(.0,3.,d))
	elif d<4.5:_bind(i,j["Clavicle"+tag],j["Deltoid"+tag],smoothstep(3.,4.5,d))
	elif d<9.:_bind(i,j["Deltoid"+tag],j["UpperArm"+tag],smoothstep(4.5,9.,d))
	elif x<539.:_bind(i,j["UpperArm"+tag],j["Forearm"+tag],smoothstep(462.,539.,x))
	elif x<695.:_bind(i,j["Forearm"+tag],j["Twist"+tag],smoothstep(584.,695.,x))
	else:_bind(i,j["Twist"+tag],j["Hand"+tag],smoothstep(703.,778.,x))

func _cap(y:float,indices:Dictionary)->void:
	var center:=open.size()
	open.append(Vector4(0.,y,0.,0.))
	down.append(open[center])
	for a in indices:
		if absf(open[a].y-y)<5.:
			triangles.append_array(PackedInt32Array([indices[a],a,center]))

# Weld the retained articulated hands at a complete wrist loop. Only the
# hand and a short wrist margin survive, no old sleeve or forearm.
func _hand(source:Array,side:float)->void:
	var vertices:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var tris:PackedInt32Array=source[Mesh.ARRAY_INDEX]
	var joint_ids:PackedInt32Array=source[Mesh.ARRAY_BONES]
	var blend:PackedFloat32Array=source[Mesh.ARRAY_WEIGHTS]
	var ids:={}
	var hand:=[]
	var wrist:=[]
	for i in borders:
		if side*open[i].x>700.:wrist.append(i)
	for i in vertices.size():
		var p:=vertices[i]*1000.
		if side*p.x<729.:continue
		var at:=open.size()
		ids[i]=at
		if side*p.x<744.:hand.append(at)
		open.append(Vector4(p.x,p.y,p.z,31.))
		down.append(open[at])
		for k in 4:
			bones.append(joint_ids[4*i+k])
			weights.append(blend[4*i+k])
	for j in range(0,tris.size(),3):
		if ids.has(tris[j]) and ids.has(tris[j+1]) and ids.has(tris[j+2]):
			for k in 3:triangles.append(ids[tris[j+k]])
	assert(wrist.size()==80 and hand.size()==40)
	var order:=func(a:int,b:int)->bool:return _azimuth(a)<_azimuth(b)
	wrist.sort_custom(order)
	hand.sort_custom(order)
	var u:=0
	var v:=0
	while u<wrist.size() or v<hand.size():
		var a:int=wrist[u%wrist.size()]
		var b:int=hand[v%hand.size()]
		var c:int=wrist[(u+1)%wrist.size()]
		var d:int=hand[(v+1)%hand.size()]
		var advance:bool=v==hand.size() or (u<wrist.size() and _azimuth(c)+(TAU if u+1==wrist.size() else 0.)<_azimuth(d)+(TAU if v+1==hand.size() else 0.))
		var next:=c if advance else d
		triangles.append_array(PackedInt32Array([a,next,b] if side>0. else [a,b,next]))
		if advance:u+=1
		else:v+=1

func _azimuth(i:int)->float:
	return fposmod(atan2(-open[i].z,open[i].y-1450.)+.04,TAU)

func _fair_wrist()->void:
	# Match slopes across the change in sampling density. Fit only the
	# narrow bridge, leaving the wrist bones and the hand pose untouched.
	var neighbors:={}
	for i in triangles.size():
		var id:=triangles[i]
		if absf(absf(open[id].x)-731.)>21.:continue
		if not neighbors.has(id):neighbors[id]=[]
		neighbors[id].append(triangles[i-2 if i%3==2 else i+1])
	for step in 4:
		var before:=open.duplicate()
		for i in neighbors:
			var total:=Vector4.ZERO
			for j in neighbors[i]:total+=before[j]
			var mean:Vector4=total/neighbors[i].size()
			mean.w=before[i].w
			open[i]=before[i].lerp(mean,.37)

func _normals(v:PackedVector3Array)->PackedVector3Array:
	var result:=PackedVector3Array()
	result.resize(v.size())
	for i in range(0,triangles.size(),3):
		var a:=triangles[i]
		var b:=triangles[i+1]
		var c:=triangles[i+2]
		var n:=(v[c]-v[a]).cross(v[b]-v[a])
		result[a]+=n
		result[b]+=n
		result[c]+=n
	for i in result.size():result[i]=result[i].normalized()
	return result

# The two inner contours wrap around the same tapered medial surface.
# Fit in chest space so the handover from the armpit to the biceps does
# not leave a corner at the last ring controlled by the shoulder.
static func _medial_arm(p:Vector3,d:float)->Vector3:
	var z:=p.z*1000.
	var y:=p.y*1000.
	if absf(z)>37. or y>1359.:return p
	var influence:=smoothstep(4.,6.,d)*(1.-smoothstep(9.,11.,d))
	influence*=1.-smoothstep(1333.,1359.,y)
	influence*=(1.-smoothstep(14.,37.,absf(z)))*(1.-smoothstep(.172,.201,absf(p.x)))
	var along:=y-1293.+.16*z
	var contour:=155.8+.00205*along*along+.0064*(z+3.)*(z+3.)
	p.x=lerpf(p.x,signf(p.x)*contour*.001,.88*influence)
	return p

# Fit a local shoulder corrective against the actual lowered bone pose.
# Runtime work is native Godot skinning and a single blend weight.
func build(rig:Skeleton3D)->ArrayMesh:
	inset=rig.INSET*1000. if rig.narrow_girdle else 0.
	_half(1.)
	_half(-1.)
	for step in 2:
		var refined:=PackedInt32Array()
		borders.clear()
		open=_refine(open,quads,refined,true)
		down=_refine(down,quads,refined,false)
		quads=refined
	triangles.resize(quads.size()/4*6)
	var offset:=0
	for i in range(0,quads.size(),4):
		triangles[offset]=quads[i]
		triangles[offset+1]=quads[i+1]
		triangles[offset+2]=quads[i+2]
		triangles[offset+3]=quads[i]
		triangles[offset+4]=quads[i+2]
		triangles[offset+5]=quads[i+3]
		offset+=6
	_cap(966.,borders)
	_cap(1588.,borders)
	bones.resize(4*open.size())
	weights.resize(4*open.size())
	var dressed:ArrayMesh=rig.geometry
	for i in dressed.get_surface_count():
		var label:=dressed.surface_get_name(i)
		if label.begins_with("Hand"):_hand(dressed.surface_get_arrays(i),-1. if label.begins_with("HandL") else 1.)
	_fair_wrist()
	rig.set_stance(1.)
	rig.force_update_all_bone_transforms()
	var pose:Array[Transform3D]=[]
	for i in rig.get_bone_count():
		pose.append(rig.get_bone_global_pose(i)*rig.body.skin.get_bind_pose(i))
	var chest:Transform3D=pose[rig.joints.Chest]
	var chest_space:=chest.affine_inverse()
	var bind:=PackedVector3Array()
	var relaxed:=PackedVector3Array()
	var correction:=PackedVector3Array()
	for i in open.size():
		var a:=open[i]
		var b:=down[i]
		var raw:=_axilla(_relief(Vector3(a.x,a.y,a.z),true),a.w,true)
		var p:=_arm_planes(raw,a.w)
		if a.w<31.:_weight(i,p,a.w,rig.joints)
		# Translate the entire distal chain, including the welded hands.
		# Only the socket and overlying tissue change their width.
		if inset>0.:
			var shift:=signf(a.x)*inset*smoothstep(82.,234.,absf(a.x))*smoothstep(1240.,1350.,a.y)
			if a.w>12.:shift=signf(a.x)*inset
			p.x-=shift
			raw.x-=shift
		p*=.001
		bind.append(p)
		var m:=_matrix(i,pose)
		var strength:=smoothstep(1220.,1340.,a.y)*(1.-smoothstep(7.,11.,a.w))
		if a.w==0.:strength*=1.-smoothstep(1510.,1580.,a.y)
		var goal:=m*p
		if strength>0.:
			var q:=_axilla(_relief(Vector3(b.x,b.y,b.z),false),a.w,false)
			if inset>0.:
				# Distribute the change across the ribs and deltoid.
				# Keep the rear axillary crease close to its original width.
				var x:=absf(b.x)
				var blend:=.4*smoothstep(80.,172.,x)+.6*smoothstep(166.,228.,x)
				# Leave room between the biceps and ribs. Spread the inside
				# turn down the arm and bias the muscle belly forward.
				var medial:=1.-smoothstep(1320.,1370.,b.y)
				blend=lerpf(blend,1.,smoothstep(5.85,10.75,a.w)*medial)
				var belly:=medial*bell(a.w,8.,2.15)*bell(x,179.,29.)
				q.z-=3.5*belly*bell(b.z,-25.,27.)
				q.x-=signf(b.x)*inset*blend*smoothstep(1240.,1350.,a.y)
			q*=.001
			var target:=chest*q
			if a.w>2.:
				var humerus:Transform3D=pose[rig.joints.UpperArm_R if a.x>0. else rig.joints.UpperArm_L]
				target+=humerus.basis*(p-raw*.001)
				goal=(humerus*p).lerp(target,strength)
				if inset>0. and a.w>4. and a.w<11.:
					goal=chest*_medial_arm(chest_space*goal,a.w)
			else:goal=goal.lerp(target,strength)
		relaxed.append(goal)
		correction.append(m.affine_inverse()*goal if strength>0. else p)
	var normals:=_normals(relaxed)
	for i in normals.size():
		normals[i]=(_matrix(i,pose).basis.inverse()*normals[i]).normalized()
	var source:=[]
	source.resize(Mesh.ARRAY_MAX)
	source[Mesh.ARRAY_VERTEX]=bind
	source[Mesh.ARRAY_INDEX]=triangles
	source[Mesh.ARRAY_BONES]=bones
	source[Mesh.ARRAY_WEIGHTS]=weights
	source[Mesh.ARRAY_NORMAL]=_normals(bind)
	var shape:=[]
	shape.resize(Mesh.ARRAY_MAX)
	shape[Mesh.ARRAY_VERTEX]=correction
	shape[Mesh.ARRAY_NORMAL]=normals
	var study:=ArrayMesh.new()
	study.add_blend_shape("LowerArm")
	study.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	study.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source,[shape])
	var clay:=StandardMaterial3D.new()
	clay.albedo_color=Color("adadad")
	clay.roughness=.74
	clay.metallic_specular=.28
	study.surface_set_material(0,clay)
	study.surface_set_name(0,"UpperBody")
	return study

func _matrix(i:int,pose:Array[Transform3D])->Transform3D:
	var base:=i*4
	var a:=pose[bones[base]]*weights[base]
	for k in range(base+1,base+4):
		if weights[k]>0.:
			var b:=pose[bones[k]]
			a=Transform3D(Basis(a.basis.x+b.basis.x*weights[k],a.basis.y+b.basis.y*weights[k],
				a.basis.z+b.basis.z*weights[k]),a.origin+b.origin*weights[k])
	return a
