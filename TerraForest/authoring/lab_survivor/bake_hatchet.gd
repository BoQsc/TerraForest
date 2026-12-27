# SPDX-License-Identifier: 0BSD
# CC0-1.0 pose data. Offline, right-handed power grip. All fit coordinates
# are in millimetres. +X runs down the shaft, +Y toward the cutting edge.
extends SceneTree

const Grip=preload("res://addons/addon_character_calibration/anatomy/hatchet_grip.gd")
const Rest=preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
const Index=preload("res://addons/addon_character_calibration/anatomy/index_fit.gd")
const GripSkin=preload("res://authoring/lab_survivor/grip_light.gd")
const PATCH:=GripSkin.CROP
const ROOT:=921 # Start of the five digit grids on the unsplit survivor hand.
const N:=16
const OFFSET:=Grip.SOCKET*1000.
const DIR:="res://authoring/lab_survivor/"
var axes:=Grip.seat()
var points:PackedVector3Array
var rest:PackedVector3Array
var normals:PackedVector3Array
var palm_uv:PackedVector2Array
var colors:PackedColorArray
var paths:Array[PackedVector3Array]=[]
var neighbours:Array[PackedInt32Array]=[]

# Unit directions between successive joint landmarks in shaft space.
# The same direction serves every section of a phalanx. Additional
# directions roll the skin only through the knuckles between them.
const FINGER_SEGMENTS:=[0,0,1,2,3,3,3,4,5,6,7,7,7,7,7]
const THUMB_SEGMENTS:=[0,0,1,2,2,3,4,5,5,6,6,6,6,6,6]
const BONES:=[
	[Vector3(.071,-.125,-.995),Vector3(.015,-.693,-.72),Vector3(.066,-.955,-.32),
		Vector3(.15,-.995,-.04),Vector3(.187,-.938,.34),Vector3(.11,-.75,.66),
		Vector3(.08,-.547,.864),Vector3(.080,-.203,.995)],
	[Vector3(-.044,-.112,-.992),Vector3(-.027,-.698,-.726),Vector3(.028,-.954,-.302),
		Vector3(.019,-.998,-.025),Vector3(-.053,-.946,.349),Vector3(-.085,-.748,.669),
		Vector3(-.124,-.604,.86),Vector3(-.153,-.29,.987)],
	[Vector3(-.166,-.164,-.974),Vector3(.025,-.751,-.65),Vector3(-.02,-.947,-.317),
		Vector3(-.073,-.987,.081),Vector3(-.23,-.937,.305),Vector3(-.264,-.774,.611),
		Vector3(-.302,-.673,.79),Vector3(-.268,-.336,.978)],
	[Vector3(-.204,-.441,-.9),Vector3(-.188,-.849,-.56),Vector3(-.23,-.946,-.256),
		Vector3(-.24,-.97,.10),Vector3(-.38,-.8,.534),Vector3(-.37,-.643,.729),
		Vector3(-.349,-.517,.825),Vector3(-.254,-.502,.938)],
	# Thumb. The last link turns in towards the middle finger pad.
	[Vector3(-.343186,.42246,-.838899),Vector3(.015918,.697921,-.715998),Vector3(.034744,.953095,-.300671),
		Vector3(.023942,.999637,-.012385),Vector3(.120948,.990919,.05875),
		Vector3(.429705,.848746,.308193),Vector3(.802434,.479339,.355434)]]
const SEAT:=[Vector3(-28.74,-3.49,-15.88),Vector3(-11.78,-3.81,-17.06),Vector3(4.05,-4.94,-16.25),Vector3(17.41,-5.62,-14.56),Vector3(-28.3353,-22.3941,-32.831)]
const ROLL:=[
	[-10.,-9.,-8.],[-4.,-3.,6.],[1.,8.,14.],[7.,14.,18.]]

func centre(first:int,k:int)->Vector3:
	if k==15:return rest[first+240]*1000.
	var p:=Vector3.ZERO
	for j in N:p+=rest[first+N*k+j]
	return p*(1000./N)

# Bind each middle pad to its own seat, then oppose the thumb across
# the first two fingers. Segment lengths come from the actual 05B hand.
func digit_path(d:int)->PackedVector3Array:
	var path:=PackedVector3Array([Vector3.ZERO])
	var first:=ROOT+d*Rest.DIGIT
	var segments:=THUMB_SEGMENTS if d==4 else FINGER_SEGMENTS
	for k in range(1,16):
		var length:=centre(first,k).distance_to(centre(first,k-1))
		var direction:Vector3=BONES[d][segments[k-1]]
		path.append(path[-1]+direction.normalized()*length)
	var delta:Vector3=SEAT[d]-path[5 if d==4 else 6]
	for k in path.size():path[k]+=delta
	return path

func place(i:int,p:Vector3)->void:
	points[i]=(OFFSET+axes*p)*.001

func palm()->void:
	# Cup the inside of the open hand toward the far face of the shaft.
	for i in range(400,ROOT):
		var p:=rest[i]*1000.
		var q:=axes.transposed()*(p-OFFSET)
		var inner:=smoothstep(-2.,14.,-p.z)
		var pad:=exp(-pow((p.x+21.)/18.,2.)-pow((p.y-36.)/23.,2.))
		var thumb_edge:=smoothstep(24.,41.,-p.x)*smoothstep(8.,30.,p.y)*(1.-smoothstep(51.,76.,p.y))
		q.z-=inner*(22.*pad+13.*exp(-pow((p.x-17.)/20.,2.)-pow((p.y-41.)/17.,2.)))
		q.z-=thumb_edge*8.
		q.x+=thumb_edge*3.
		q.z-=inner*.5*exp(-pow((p.y-54.)/7.,2.)-pow((p.x+27.)/7.,2.))
		q.x-=smoothstep(29.,41.,-p.x)*exp(-pow((p.y-64.)/12.,2.))*3.
		q.x-=inner*pad*2.5
		q.y-=inner*3.1*exp(-pow((p.y-29.)/14.,2.)-pow((p.x+20.)/19.,2.))
		# Fill the thenar surface to meet the opposed thumb, avoiding a
		# pinched ridge where the radial edge of the palm turns inward.
		q.z-=inner*smoothstep(22.,36.,-p.x)*8.*exp(-pow((p.y-36.)/19.,2.))
		# A shallow crease for the fingertips across the cupped palm.
		q.z+=inner*exp(-pow((p.y-48.)/10.,2.))*(6.*exp(-pow((p.x+21.)/17.,2.))+3.5*exp(-pow((p.x-22.)/8.,2.)))
		q.z+=inner*exp(-pow((p.y-54.)/10.,2.))*(2.1*exp(-pow((p.x+28.)/13.,2.))+.25*exp(-pow((p.x+11.)/10.,2.)))
		q.z-=inner*exp(-pow((p.y-45.)/8.,2.))*.95*smoothstep(-5.,18.,p.x)
		var u:=clampf((p.x+30.5)/21.,0.,3.)
		var d:=mini(2,int(u))
		var a:=paths[d][0].lerp(paths[d+1][0],u-d)
		var end:=smoothstep(51.,96.-6.*smoothstep(14.,36.,p.x),p.y)
		# Bring each web to its own knuckle. Leave depth for the web crease.
		var v:=clampf(p.z/12.,-1.,1.)
		q.y=lerpf(q.y,a.y-5.+v*6.+(p.y-96.)*.28,end)
		q.z=lerpf(q.z,a.z+6.+v*6.,end)
		if q.z>0. and q.y>0.:q.z=maxf(q.z,9.3-.042*q.y*q.y)
		q.y-=smoothstep(8.,54.,p.y)*(1.-end)*6.
		place(i,q)
		# Planar chart taken from the palm panel of hand_reference.png.
		# Its thumb lies on the viewer's right. Keep all samples inside skin.
		var x:=clampf(279.-p.x*3.86,121.,437.)
		var y:=clampf(784.-p.y*4.18,406.,897.)
		palm_uv[i]=(Vector2(x,y)-Vector2(PATCH.position))/Vector2(PATCH.size)
		colors[i].a=1.-inner*smoothstep(-33.,4.,p.y)

# Opposed palm in the same frame as the digit tracks. Row keys are
# shared vertices of the survivor's continuous thumb hole and palm.
# This is the cupped rest surface, before blending across the shared web.
# CUP adds the pressure profile after the thumb rotates into place.
const THENAR:={
	560: [Vector3(-22,-64,1),Vector3(-19,-62,-3),Vector3(-15,-61,-6.59),Vector3(-11,-60,-8.84),
		Vector3(-7,-59,-8.84),Vector3(-4,-57,-7.42),Vector3(0,-55,-4),Vector3(3,-54,-1),
		Vector3(7,-53,1)],
	600: [Vector3(-18,-59,-11.67),Vector3(-14,-58,-15.6),Vector3(-10,-57,-19.19),Vector3(-6,-56,-20.62),
		Vector3(-2,-54,-19.62),Vector3(1,-53,-16.53),Vector3(4,-51,-10.76),Vector3(7,-49,-6.01),
		Vector3(9,-48,-1.42)],
	636: [Vector3(-27,-55,37),Vector3(-30,-58,28),Vector3(-30,-61,16),Vector3(-26,-62,3)],
	640: [Vector3(-15,-52,-23.18),Vector3(-11,-51,-25.94),Vector3(-7,-50,-29.71),Vector3(-4,-49,-30.56),
		Vector3(-1,-48,-28.56),Vector3(2,-46,-25.72),Vector3(4,-44,-22.3),Vector3(7,-42,-16.2),
		Vector3(9,-41,-11.19),Vector3(11,-40,-5.18)],
	677: [Vector3(-15,-39,-31.34),Vector3(-11,-38,-32.52),Vector3(-7,-38,-34.04),Vector3(-3,-38,-32.04),
		Vector3(0,-37,-29.88),Vector3(3,-36,-27.72),Vector3(5,-34,-21.88),Vector3(8,-33,-16.04),
		Vector3(10,-32,-10.36),Vector3(12,-31,-5.68),Vector3(14,-29,-3.84)],
	687: [Vector3(13,-29,-3),Vector3(16,-26,-5),Vector3(20,-24,-6),Vector3(25,-23,-5),
		Vector3(29,-22,-2)],
	714: [Vector3(-18,-30,-24),Vector3(-15,-30,-23.42),Vector3(-12,-30,-23.26),Vector3(-9,-29,-20.68),
		Vector3(-6,-28,-16.1),Vector3(-3,-27,-11.68),Vector3(0,-26,-6.84),Vector3(2,-24,-2.42),
		Vector3(4,-22,0.6),Vector3(8,-20,0.4),Vector3(12,-17,1.35),Vector3(16,-14,2.1),
		Vector3(20,-14,2.4),Vector3(24,-13,3.15),Vector3(28,-11,6.1),Vector3(33,-10,9)],
	751: [Vector3(-32,-27,-3),Vector3(-28,-24,0),Vector3(-23,-24,-1),Vector3(-16,-25,-4),
		Vector3(-12,-24,-3),Vector3(-8,-24,0),Vector3(-4,-20,1),Vector3(0,-17,2),
		Vector3(4,-15,4),Vector3(9,-12,6),Vector3(14,-9,9)],
	787: [Vector3(-41,-12,28),Vector3(-43,-15,21),Vector3(-43,-17,12)],
	790: [Vector3(-38.8,-19,4),Vector3(-31,-11,8),Vector3(-27,-10,8),Vector3(-24,-9,9),
		Vector3(-21,-8,10),Vector3(-18,-7,11),Vector3(-14,-5,11),Vector3(-11,-2,11),
		Vector3(-7,1,11)],
	827: [Vector3(-42,2,27),Vector3(-44,0,19),Vector3(-42,-5,11),Vector3(-36.5,-12,5),
		Vector3(-38,-1,10),Vector3(-34,0,11)],
}

func pad_profile()->void:
	for first:int in THENAR:
		var row:Array=THENAR[first]
		for k in row.size():place(first+k,row[k])

# The sixteen anchors border the thumb opening, from wrist to crease,
# around the web and back over the radial edge of the palm.
const SADDLE:=[Vector3(-17,-62,-22),Vector3(-14,-54,-30),Vector3(-14,-42,-34),
	Vector3(-16,-35,-29),Vector3(-22,-29,-21),Vector3(-30,-23,-10),
	Vector3(-37,-20,-3),Vector3(-41,-19,5),Vector3(-43,-23,14),
	Vector3(-46,-32,17),Vector3(-45,-41,16),Vector3(-41,-50,13),
	Vector3(-36,-58,9),Vector3(-33,-62,3),Vector3(-30,-65,-6),
	Vector3(-23,-65,-15)]

# Use the actual 05B skin as the bind shape. The corrected index has twice
# the circumference samples and extra joint bands. Sample it at the same
# landmarks as the other fingers so the unsplit web and 75 links stay intact.
var index_fit:Index

func section(d:int,k:int)->PackedVector3Array:
	var ring:=PackedVector3Array()
	var first:=ROOT+d*Rest.DIGIT+k*N
	if d!=0 or k==0:
		ring=rest.slice(first,first+N)
	else:
		var row:=1
		while row+1<Index.PROFILE.size() and Index.PROFILE[row].x<Rest.SECTIONS[k]:row+=1
		var weight:=inverse_lerp(Index.PROFILE[row-1].x,Index.PROFILE[row].x,Rest.SECTIONS[k])
		for j in N:
			var sector:=((j+N-6)%N)*2
			var i:=index_fit.start+row*Index.STRIDE+sector
			ring.append(index_fit.points[i-Index.STRIDE].lerp(index_fit.points[i],weight))
	var mid:=Vector3.ZERO
	for v in ring:mid+=v/N
	# Recover an orthonormal frame from the sides of each section.
	# This preserves the flatter nail, asymmetric pulp and dorsal tendons.
	var side:=ring[14].direction_to(ring[6])
	var back:=(ring[10]-ring[2]).slide(side).normalized()
	for j in N:
		var off:=(ring[j]-mid)*1000.
		ring[j]=Vector3(off.dot(side),off.dot(back),0.)
	return ring

func shape_digit(d:int)->void:
	var path:=paths[d]
	var first:=ROOT+d*Rest.DIGIT
	for k in 15:
		var t:float=Rest.SECTIONS[k]
		var span:=3 if d==4 and k<4 else 2
		var along:=path[maxi(k-span,0)].direction_to(path[mini(k+span,15)])
		var width:=Vector3.RIGHT.slide(along).normalized()
		var dorsal:=width.cross(along)
		if d==4:
			dorsal=Vector3(-1.,-.51,0.).lerp(Vector3(-.38,-.55,-1.),smoothstep(.10,.65,t)).slide(along).normalized()
			width=dorsal.cross(along)
		else:
			var twist:=lerpf(ROLL[d][0],ROLL[d][1],smoothstep(.05,.46,t))
			twist=lerpf(twist,ROLL[d][2],smoothstep(.48,.92,t))
			width=width.rotated(along,deg_to_rad(twist))
			dorsal=width.cross(along)
		var ring:=section(d,k)
		var mean:=Vector3.ZERO
		for j in N:
			var local:=ring[j]
			var p:=path[k]
			if d==4:
				# Rotate the pad to oppose the index. The sixteen shared
				# vertices at the base stay attached to the thumb saddle.
				var a:=(4.-lerpf(3.,.31,smoothstep(.17,.715,t)))*TAU/N
				var uv:=Vector2(local.x,local.y).rotated(-a)
				# Counter the width lost when the two sides of the web
				# close. The section settles against the palm below.
				var support:=1.+.17*exp(-pow((k-3.9)/1.20,2.))
				p+=(width*(-uv.x)+dorsal*uv.y)*support
				if k<4:p=p.lerp(SADDLE[j]+path[k]-path[0],1.-smoothstep(0.,3.9,k))
			else:
				# The sides flatten slightly where neighbouring pads press
				# together. Fold the skin over each hinge without inflating
				# whole segments of the digit.
				var u:=local.x
				var v:=local.y
				var ridge:=exp(-pow((k-2.85+.034*u)/1.21,2.))
				var end:=exp(-pow((k-7.52-.031*u)/1.12,2.))
				var extensor:=smoothstep(.9,7.,v)
				var high:=smoothstep(.05,.7,t)
				var relief:=1.86*ridge+1.11*end-.28*exp(-pow((k-5.)/1.21,2.))
				var shift:=extensor*(1.52*ridge-.88*end)
				p+=width*u*(1.+.066*(1.-high))+dorsal*(v+extensor*relief)+along*shift
			mean+=p/N
			place(first+k*N+j,p)
		for j in N:points[first+k*N+j]+=axes*(path[k]-mean)*.001
	place(first+240,path[-1])

# Cross sections over the ball and heel of the thumb. In hand space
# X runs towards the little finger, U across the palm to the wrist
# and D through the pad. Sections turn back beneath the fingertips.
# These anchors share the web loop with the thumb. Preserve the soft
# ramp across the palm and the space between the two muscle pads.
const CUP:={
	520:[[-18,54,41],[-14,50.99,43.01],[-10,45.98,45.04],[-6,45.97,46.05],[-2,45.97,46.1],
		[2,45.96,45.77],[6,45.96,44.21],[10,45.97,42.18],[13,45.98,40.17],[16,46.98,39.19],
		[19,46.98,38.81],[22,47,38.5],[25,46.99,37.74],[28,46.99,37.21],[31,46.99,36.73],
		[34,48,34.69]],
	560:[[-18,42.94,47.06],[-14,39.86,49.21],[-10,37.72,50.55],[-6,36.54,51.99],[-2,36.42,52.35],
		[2,36.35,51.87],[6,36.38,50.57],[10,37.53,47.88],[13,38.16,43.96],[15.5,38.74,41.33],
		[17,38.78,38.75],[19,39.23,37.55],[22,39.87,37.25],[25,39.89,37.12],[28.5,39.9,36.86],
		[32,40.93,34.84],[35,42.97,32.22]],
	600:[[-18,33.57,49.51],[-14,32.12,52.14],[-10,30.46,53.34],[-6,28.66,54.85],[-2,28.05,55.6],
		[2,27.73,55.51],[6,27.82,53.72],[10,28.32,50.41],[13,28.86,46],[15,29.22,41.46],
		[16.8,29.54,38.12],[18,29.71,35.97],[21,30.01,34.98],[24.5,30.19,35.27],[28.5,30.37,35.07],
		[33,32.68,31.98],[36,34.84,29.04]],
	640:[[-15,21.66,50.26],[-12,22.53,51.01],[-8,20.63,52.57],[-4,18.75,53.77],[0,17.44,54.77],
		[4,17.14,54.63],[7.5,17.84,52.91],[10.5,19.08,49.49],[13,20.39,45.8],[15,21.47,41.48],
		[16,21.97,38.15],[17,22.43,36.17],[20,23.45,34.76],[24,23.97,33.94],[28,24.3,32.51],
		[33,25.06,28.89],[37,26.63,25.15]],
	677:[[-14,12.74,46.64],[-11,13.25,47.44],[-7,11.36,49.03],[-3,9.75,50.28],[1,8.27,50.81],
		[5,8.92,49.78],[8.5,10.63,47.13],[11,12.42,44.05],[13,13.68,40.77],[14.5,14.43,37.88],
		[16.8,16.23,34.61],[19.1,18.03,32.75],[20,18.38,31.68],[24,18.3,30.04],[29,17.82,27.92],
		[34,18.9,23.44],[38,19.6,18.53]],
	714:[[-15.5,10.53,37.59],[-12.5,11,36.73],[-9,10.81,36.57],[-5,9.32,36.78],[-1,8.01,36.67],
		[3,7.55,35.58],[6,8.35,33.54],[9,9.1,30.47],[12,10.04,27.69],[14,10.46,24.69],
		[16,10.83,21.65],[18,10.41,17.92],[21,9.71,15.18],[24,9.25,13.99],[28,9.38,12.09],
		[33,10.93,7.72],[38,12.67,2.97]],
	751:[[-25,14.41,23.08],[-21,14.1,21.19],[-17,14,21.43],[-12,13.24,20.9],[-8,12.85,20.22],
		[-4,12.44,18.92],[0,12.13,17.73],[4,12.39,16.42],[7.5,11.82,13.44],[10.5,10.62,10.8],
		[13,9.1,7.82],[16,9.27,5.75],[19.5,9.47,3.75],[24,9.66,2.78],[28,9.28,-0.25],
		[32,8.88,-2.41]],
	1885:[[-19,26,51],[-17,19,50],[-16,13,45],[-18,10,37],[-23,9,28]],
	1901:[[-20,20,53],[-18,11,50],[-18,6,46],[-19,5,39],[-22,6,32]],
	1917:[[-22,13,52],[-20,8,50],[-19,4,46],[-20,2,40],[-24,4,33]],
	1933:[[-22,8,51],[-20,4,48],[-20,1,44],[-22,-1,38]],
}

func thenar()->void:
	var across:=Vector3(0,-.768,.64).normalized()
	var relief:=Vector3.RIGHT.cross(across)
	for origin:int in CUP:
		var row:Array=CUP[origin]
		for j in row.size():
			var q:Array=row[j]
			var p:Vector3=Vector3.RIGHT*q[0]+across*q[1]+relief*q[2]
			# Roll the thumb pad forward into the returning fingertips.
			# The heel follows the wrist. The distal row wraps the wood.
			var heel:=smoothstep(15.,56.,-p.y)
			var ball:=smoothstep(-11.,12.,-p.x)*smoothstep(5.,24.,-p.z)
			p.y+=6.*heel+1.6*ball
			p.z-=2.2*heel+2.7*ball
			points[origin+j]=p

# Bring the crease behind the finger pads towards the arch. Fade
# towards the heel and spare the shared edge of the thumb web.
func cushion()->void:
	for j in 10:
		var s:=1.-smoothstep(4.,10.,j)
		points[751+j]+=Vector3(0.,3.,6.)*s*smoothstep(-1.,3.,j)
		points[714+j]+=Vector3(0.,3.2,11.27)*s*smoothstep(0.,3.,j)

# Seat two continuous rows of skin across the palm arch. The first
# rolls out of the web between thumb and index. The second runs along
# the finger bases. Compute both on the real tapered oval in shaft space.
func palm_support(planes:Array[Plane])->Dictionary[int,Vector3]:
	var goals:Dictionary[int,Vector3]={}
	for span:Vector2i in [Vector2i(791,807),Vector2i(831,846)]:
		for i in range(span.x,span.y+1):
			var x:=points[i].x
			if i>=831 and i<=834:x=lerpf(-38.,-30.,float(i-831)/3.)
			var slope:=smoothstep(-34.,32.,x)
			var angle:=lerpf(40.,96.,slope) if i<831 else lerpf(89.,119.,slope)
			var ray:=Vector3(0.,-cos(deg_to_rad(angle)),sin(deg_to_rad(angle)))
			var start:=Vector3.RIGHT*x
			var t:=INF
			for plane in planes:
				var projection:=ray.dot(plane.normal)
				if projection>0.:t=minf(t,(GAP-plane.distance_to(start))/projection)
			goals[i]=start+t*ray
	return goals

func seat_palm(goals:Dictionary[int,Vector3],amount:float)->void:
	for i:int in goals:points[i]=points[i].lerp(goals[i],amount)

# Follow the open metacarpals into the grasp. Carry the original wrist
# around the curve of the hand. Allow more motion in the thumb pad than
# along the little-finger edge, and leave the contact patch to the solver.
func flex_palm()->void:
	for i in range(440,787):
		var raw:=rest[i]*1000.
		var bent:=OFFSET+axes*points[i]
		var flex:=smoothstep(-7.,42.,raw.y)
		var pad:=smoothstep(-4.,19.,-raw.z)
		var thumb:=smoothstep(-17.,23.,-raw.x)
		var end:=1.-smoothstep(28.,70.,raw.y)
		var begin:=smoothstep(-16.,2.,raw.y)
		var anchor:=raw
		anchor.y+=raw.z*.156*flex
		anchor.z-=flex*(16.-10.*pad)
		var influence:=lerpf(.87,.41-.25*thumb,pad)
		influence=lerpf(influence,.74,1.-smoothstep(-4.,20.,raw.y))
		influence*=1.-thumb*smoothstep(12.,32.,raw.y)*(1.-smoothstep(.0,12.,raw.z))*.64
		bent=bent.lerp(anchor,begin*end*influence)
		points[i]=axes.transposed()*(bent-OFFSET)

# Fill the first web into the inside of the opposition fold. Let
# the central rows carry most of the compressed tissue so it joins
# the heel progressively and thins towards the fingertip.
func opposed_web()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	const FILL:=[4.1,6.3,8.15,8.6,7.8,5.4,2.,.65]
	for k in FILL.size():
		for j in range(0,7):
			var elevation:float=FILL[k]*exp(-pow((j-2.85+k*.10)/1.53,2.))
			points[thumb+k*N+j]+=Vector3(1.,-.12,-.19)*elevation

# Round the radial edge where the first metacarpal emerges. The
# inner pad is pressure-fitted separately, so only relax the free rim.
func round_thumb()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	const ARCH:=[Vector2i(516,521),Vector2i(556,561),Vector2i(595,601),
		Vector2i(634,643),Vector2i(674,677),Vector2i(711,714),Vector2i(748,751)]
	var sides:=PackedInt32Array()
	for span in ARCH:
		for i in range(span.x,span.y):sides.append(i)
	for k in range(5):
		for j in range(10,16):sides.append(thumb+N*k+j)
	var original:=points.duplicate()
	for step in 8:
		var old:=points.duplicate()
		for i in sides:
			var delta:=Vector3.ZERO
			var total:=0.
			for j in neighbours[i]:
				var direction:=old[j]-old[i]
				var weight:=1./maxf(1.7,direction.length())
				delta+=direction*weight
				total+=weight
			var strength:=.34
			if i>=thumb:
				var k:=(i-thumb)/N
				strength=.44 if k==0 else .30 if k<=2 else .19
			points[i]+=(delta/total*strength).limit_length(1.)+(original[i]-old[i])*.058
		restore_centres()

# Redistribute the long outside of each bend over the adjoining bands.
# Bias relaxation by distance so the short creases and long phalanges
# can carry the same radius continuously. Leave the cuticle in place.
func roll_joints()->void:
	var initial:=points.duplicate()
	for d in 5:
		var first:=ROOT+d*Rest.DIGIT
		var amount:=.264 if d!=4 else .18
		for k in range(4 if d==4 else 1,13):
			for j in N:
				var i:=first+k*N+j
				var a:=initial[i-N]
				var b:=initial[i]
				var c:=initial[i+N]
				var before:=a.distance_to(b)
				var after:=b.distance_to(c)
				var t:=lerpf(.5,before/maxf(.001,before+after),.7)
				var free:=1.-smoothstep(8.,13.,k)
				var centre:=13.7 if d==4 else 10.
				var arc:=absf(wrapf(j-centre,-8.,8.))
				var exposed:=1.-smoothstep(2.,6.,arc)
				var f:=amount*lerpf(.54,1.,exposed)*lerpf(.3,1.,free)
				points[i]=b.lerp(a.lerp(c,t),f)

# Smooth the palm and its junction with the thumb in the uncut mesh.
# Shared positions limit the relaxation so the opposed links stay fixed.
func blend_heel()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	var sites:=PackedInt32Array()
	for i in range(519,791):
		if points[i].z<10. and points[i].x<32.:sites.append(i)
	for i in range(thumb,thumb+5*N):sites.append(i)
	for iteration in 3:
		var old:=points.duplicate()
		for a in sites:
			var mean:=Vector3.ZERO
			var w:=0.
			for b in neighbours[a]:
				var f:=1./maxf(2.,old[b].distance_to(old[a]))
				mean+=old[b]*f
				w+=f
			var bias:=1.-smoothstep(11.,23.,old[a].x) if a<thumb else 1.-smoothstep(2.,5.,(a-thumb)/N)
			points[a]=old[a].lerp(mean/w,.17*bias)
		restore_centres()

# A near tip can still end in a single point against the hand. Pair the
# pad and palm surfaces before compressing the softer palm. Each anchor
# stores where the pressure acts on a triangle, in barycentric coordinates.
class Seat:
	var tri:Vector3i
	var weights:Vector3
	var n:Vector3
	var goal:float

func nearest_weights(x:Vector3,a:Vector3,b:Vector3,c:Vector3)->Vector3:
	var u:=b-a
	var v:=c-a
	var w:=x-a
	var n:=u.cross(v)
	var size:=n.length_squared()
	if size<.0000001:return Vector3.RIGHT
	var t:=w.cross(v).dot(n)/size
	var s:=u.cross(w).dot(n)/size
	if t>=0. and s>=0. and s+t<=1.:return Vector3(1.-t-s,t,s)
	var p:=clampf(w.dot(u)/u.length_squared(),0.,1.)
	var q:=clampf(w.dot(v)/v.length_squared(),0.,1.)
	var r:=clampf((x-b).dot(c-b)/b.distance_squared_to(c),0.,1.)
	var e:=x.distance_squared_to(a+u*p)
	var f:=x.distance_squared_to(a+v*q)
	if x.distance_squared_to(b.lerp(c,r))<minf(e,f):return Vector3(0.,1.-r,r)
	if f<e:return Vector3(1.-q,0.,q)
	return Vector3(1.-p,p,0.)

# Only palm faces within 4 mm can support a sample. Bin their expanded
# bounds once while the hand is still, preserving face order in each cell.
const SUPPORT_CELL:=10.
func fit_sample(x:Vector3,bins:Dictionary[Vector3i,Array],targets:Array[Seat])->void:
	var cell:=Vector3i((x/SUPPORT_CELL).floor())
	if not bins.has(cell):return
	var best:=16.
	var at:=Vector3.ZERO
	var support:=Vector3i.ZERO
	var delta:=Vector3.ZERO
	for tri:Vector3i in bins[cell]:
		var a:=points[tri.x]
		if x.distance_squared_to(a)>32.*32.:continue
		var b:=points[tri.y]
		var c:=points[tri.z]
		var w:=nearest_weights(x,a,b,c)
		var d:=a*w.x+b*w.y+c*w.z-x
		if d.length_squared()<best:
			best=d.length_squared()
			delta=d
			support=tri
			at=w
	if best>=16. or best<.00001:return
	var seat:=Seat.new()
	seat.n=delta.normalized()
	seat.tri=support
	seat.weights=at
	seat.goal=seat.n.dot(x)+.173+.028*best
	targets.append(seat)

func shape_seats(faces:PackedInt32Array,finish:bool=false)->void:
	var bins:Dictionary[Vector3i,Array]={}
	var targets:Array[Seat]=[]
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if mini(a,mini(b,c))>=560 and maxi(a,maxi(b,c))<ROOT:
			var radius:=Vector3.ONE*4.01
			var lo:=Vector3i(((points[a].min(points[b]).min(points[c])-radius)/SUPPORT_CELL).floor())
			var hi:=Vector3i(((points[a].max(points[b]).max(points[c])+radius)/SUPPORT_CELL).floor())
			for x in range(lo.x,hi.x+1):
				for y in range(lo.y,hi.y+1):
					for z in range(lo.z,hi.z+1):
						var cell:=Vector3i(x,y,z)
						if not bins.has(cell):bins[cell]=[]
						bins[cell].append(Vector3i(a,b,c))
	# Sample the pad, the sides and both edges of each triangle.
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if mini(a,mini(b,c))<ROOT or maxi(a,maxi(b,c))>=ROOT+4*Rest.DIGIT:continue
		if (a-ROOT)%Rest.DIGIT<10*N:continue
		fit_sample(points[a],bins,targets)
		fit_sample((points[a]+points[b]+points[c])/3.,bins,targets)
		fit_sample((points[a]+points[b])*.5,bins,targets)
	var relaxed:=points.duplicate()
	for j in 12:
		var delta:=PackedVector3Array()
		var weight:=PackedFloat32Array()
		delta.resize(ROOT)
		weight.resize(ROOT)
		for seat in targets:
			var current:=0.
			for k in 3:current+=seat.weights[k]*seat.n.dot(points[seat.tri[k]])
			var gap:=seat.goal-current
			var w:=12. if gap>.015 else 1.
			for k in 3:
				var idx:=seat.tri[k]
				var influence:float=seat.weights[k]*w
				delta[idx]+=seat.n*(gap*influence)
				weight[idx]+=influence
		for i in range(632,812):
			if finish and not ((i>=677 and i<693) or (i>=714 and i<730) or (i>=751 and i<767) or (i>=790 and i<800)):continue
			var carry:=Vector3.ZERO
			for b in neighbours[i]:carry+=points[b]-relaxed[b]
			carry/=neighbours[i].size()
			var offset:=points[i]-relaxed[i]
			var move:=(delta[i]+(carry-offset)*4.0-offset*.95)/(weight[i]+4.95)
			points[i]+=move.limit_length(.43)*.74

# Give the compressed thumb pad a single curved flank and blend the
# heel of the hand into the little finger side of the grip.
func palm_flank()->void:
	const ROWS:=[520,560,600,640,677,714]
	const CUPPING:=[0.,1.2,2.2,5.45,3.86,0.]
	const RISE:=[1.,1.0,-2.67,7.3,10.8,2.4]
	for k in ROWS.size():
		var start:int=ROWS[k]
		for i in range(start,start+16):
			var p:=points[i]
			var h:=exp(-pow((p.x+2.1)/16.5,2.))
			var roll:=exp(-pow((p.x+3.)/10.,2.))*smoothstep(-16.,-5.,p.x)
			points[i]+=Vector3(.1,1.,-.27)*float(CUPPING[k])*roll
			var taper:=smoothstep(-1.,3.,i-start) if k==5 else 1.
			points[i]+=Vector3(0.,-.11,-1.)*float(RISE[k])*h*taper
	# Continue the radial contour into the wrist, below the base of the thumb.
	for row:int in [518,558,598,638]:
		for i in range(row-4,row+4):
			var w:=exp(-pow((i-row+.5)/3.2,2.))
			var lift:=1.4 if row<558 else 3.2
			points[i]+=Vector3(-1.,-.36,-1.)*lift*w
	for j in range(9,17):
		var side:=exp(-pow((j-12.4)/2.1,2.))
		points[714+j]+=Vector3(0.,-8.8,-.4)*side
		points[677+j]+=Vector3(0.,-1.6,-2.5)*side

# Round the compressed tissue back into the muscle above the contact.
# Smooth the palm and its junction with the thumb in the uncut mesh.
func ease_palm(faces:PackedInt32Array,planes:Array[Plane])->void:
	var thumb:=ROOT+4*Rest.DIGIT
	const ROWS:=[Vector2i(559,578),Vector2i(600,616),Vector2i(639,657),
		Vector2i(677,694),Vector2i(714,730),Vector2i(751,768)]
	var sites:=PackedInt32Array()
	for span in ROWS:
		for i in range(span.x,span.y):sites.append(i)
	for k in range(4):
		for j in range(-2,5):sites.append(thumb+k*N+posmod(j,N))
	var start:=points.duplicate()
	for j in 10:
		var old:=points.duplicate()
		for a in sites:
			var mean:=Vector3.ZERO
			var total:=0.
			for b in neighbours[a]:
				var w:=1./maxf(1.5,old[a].distance_to(old[b]))
				mean+=(old[b]-old[a])*w
				total+=w
			var amount:=.39*lerpf(1.,.26,smoothstep(12.,20.,start[a].x))
			if a>=thumb:amount=.25
			elif a>=751:amount=minf(.17,amount)
			elif a<600:amount=.17
			points[a]+=(mean*amount/total).limit_length(.8)+(start[a]-old[a])*.068
		restore_centres()
		if j in [3,6,9]:
			spread_palm(faces)
			seat_fingers()
			seat_wood(faces,planes)

# Rings 5..14 run from the knuckle to the terminal pad. Give the
# compressed pulp and the shallow nail bed separate profiles. U and V
# trace the 16 sectors of a ring starting beside the nail. The pressure
# fit below still has the last word on contact with the two fingers.
# Cross sections of the opposed thumb, from the proximal shaft to the
# pad. Each row gives half width, height above and depth below the bone
# and the lengthwise sweep of the nail edge. All distances are in mm.
const THUMB_SHAPE:=[
	Vector4(11.45,10.48,11.85,-.35), Vector4(10.98,10.33,11.19,-.25),
	Vector4(10.72,10.17,10.83,-.16), Vector4(10.05,8.48,10.26,.14),
	Vector4(9.84,7.88,9.72,.28), Vector4(9.57,7.82,9.29,.32),
	Vector4(9.06,7.75,9.43,.29), Vector4(7.37,7.12,7.69,.06),
	Vector4(5.18,5.04,5.65,-.04), Vector4(2.91,2.63,3.24,0.)]

func thumb_profile()->void:
	var path:=paths[4]
	const FIRST:=ROOT+4*Rest.DIGIT
	var terminal:=path[9].direction_to(path[15])
	# Smooth the ridge where the web passes over the metacarpal.
	for pass_index in 3:
		var old:=points.duplicate()
		for k in range(1,6):
			for j in range(7,15):
				var i:=FIRST+k*N+j
				var along:=(old[i-N]+old[i+N])*.5
				var span:=(old[i-1]+old[i+1])*.5
				var weight:=(1.-smoothstep(2.,6.,k))*(1.-smoothstep(1.,4.,absf(j-10.)))
				points[i]+=((along-old[i])*.32+(span-old[i])*.29).limit_length(.74)*weight
		restore_centres()
	# The nail and the pad turn as one unit. Let the joint carry the
	# change of direction, keeping the skin across the nail bed level.
	for k in range(5,15):
		var cross_section:Vector4=THUMB_SHAPE[k-5]
		var turn:=smoothstep(5.,8.5,k)
		var tangent:=path[k-1].direction_to(path[k+1]).lerp(terminal,turn).normalized()
		var up:=Vector3(-.41,-.66,-1).lerp(Vector3(-.39,-.1625,-1),turn).slide(tangent).normalized()
		var across:=up.cross(tangent)
		var row:=FIRST+k*N
		var bed:=smoothstep(6.,8.5,k)*(1.-smoothstep(11.,13.,k))
		var end:=smoothstep(8.,13.,k)
		var knuckle:=exp(-pow((k-6.64)/.85,2.))
		var mean:=Vector3.ZERO
		for j in N:
			var phi:=(j-GripSkin.THUMB_X)*TAU/N
			var u:=sin(phi)
			var v:=cos(phi)
			var side:=absf(u)
			# Flat dorsal table with lateral nail folds and a rounder,
			# deeper pad. The tip rolls off beyond the free edge.
			var x:=cross_section.x*u*(1.+.055*v+.03*u*(1.-end))
			var y:=cross_section.z*v
			var z:=cross_section.w*v
			if v>0.:
				var plate:=1.-.24*u*u
				var crown:=lerpf(v,plate,bed*smoothstep(.35,.8,v))
				var rim:=exp(-pow((side-.69)/.13,2.))
				y=cross_section.y*crown+v*(.47*rim*bed+knuckle*(.85*rim+.42))
				z+=v*bed*(.32-.72*side*side)
			else:
				x*=1.-.06*v
				y*=1.+.085*u*u
			var target:=path[k]+across*x+up*y+tangent*z
			points[row+j]=points[row+j].lerp(target,smoothstep(4.,7.75,k))
			mean+=points[row+j]/N
		for j in N:points[row+j]+=path[k]-mean
	straighten_folds()
	restore_centres()

# Redistribute the skin across the flexed thumb joint. Lengths along
# the outside of the bend vary more than the centre line. Slide along
# that surface and keep the pad off the neighbouring fingers.
func thumb_arc()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	for pass_index in 5:
		var old:=points.duplicate()
		for k in range(3,12):
			for j in N:
				var arc:=absf(wrapf(j-13.68,-8.,8.))
				if arc>=4.5:continue
				var i:=thumb+k*N+j
				var axis:=old[i-N].direction_to(old[i+N])
				var mid:=(old[i-N]+old[i+N])*.5
				var back:=1.-smoothstep(2.,4.5,arc)
				var amount:=back*(1.-smoothstep(9.,12.,k))
				points[i]+=axis*clampf((mid-old[i]).dot(axis),-1.6,1.6)*amount*.67
		restore_centres()

# Follow the four metacarpals over the back of the hand. The index
# and long finger stand proud, the last two turn toward the shaft.
func knuckles()->void:
	for i in range(580,911):
		var p:=points[i]
		if p.z<12.:continue
		var m:=smoothstep(12.,24.,p.z)
		var y:=smoothstep(-52.,-11.,p.y)
		var ridge:=0.
		var peak:=0.
		for d in 4:
			var root:=paths[d][0]
			var x:=lerpf(root.x*.8,root.x,y)
			var local:=p.x-x
			ridge+=exp(-pow(local/3.2,2.))
			var h:float=[3.8,5.1,3.8,2.95][d]
			peak+=h*exp(-pow(local/7.35,2.))
		p.z+=m*(ridge*.95*y*(1.-smoothstep(6.,20.,p.y))+(peak-2.55)*smoothstep(-7.,21.,p.y))
		p.y+=m*(peak-1.6)*smoothstep(8.,23.,p.y)
		points[i]=p
	# Depress the webs and lift the knuckles instead of building a hard,
	# straight dorsal ridge continuing across all four fingers.
	for d in 3:
		var v:=903-4*d
		var mid:=(points[v-1]+points[v+1])*.5
		points[v].y=mid.y-.8
		points[v].z=mid.z-2.7
	for d in 4:
		var first:=ROOT+d*Rest.DIGIT
		for k in range(6):
			for j in range(7,14):
				var i:=first+k*N+j
				var weight:=exp(-pow((j-10.)/2.5,2.))
				var bulge:=exp(-pow((k-2.65)/1.01,2.))
				var offset:float=[.77,1.14,.91,.62][d]*weight
				var n:=points[i]-paths[d][k]
				points[i]+=offset*n.normalized()*(bulge+.91*exp(-pow(k/.75,2.)))
	# Continue the fifth metacarpal over the ulnar edge. The tendon
	# passes across a sloping knuckle before the finger turns inward.
	for i in range(848,856):
		var pad:=exp(-pow((i-850.8)/2.95,2.))
		points[i]+=Vector3(1.7,1.15,.35)*pad
	for i in range(887,896):
		var turn:=exp(-pow((i-891.6)/2.56,2.))
		points[i]+=Vector3(2.16,3.54,-1.47)*turn
	var root:=ROOT+3*Rest.DIGIT
	for k in range(2):
		for j in range(5,15):
			var extent:=exp(-pow((j-9.)/2.57,2.))
			var bend:=Vector3(-1.72,-1.05,1.49) if k==0 else Vector3(-.69,.86,.51)
			points[root+k*N+j]+=bend*extent

# Resolve contact on whole bands. A separating plane must clear BOTH
# ends of an interval, including the triangles between cross-sections.
# Work in the wood frame in millimetres until restoring the wrist basis.
const GAP:=.13
const Hatchet=preload("res://addons/addon_character_calibration/anatomy/hatchet.gd")
const Models=preload("res://addons/player_runtime/item_models.gd")

# Use the actual indexed surface. Mesh.get_faces() snaps positions when
# constructing the collision mesh, enough to affect submillimetre gaps.
func triangles(mesh:Mesh)->PackedVector3Array:
	var p:=PackedVector3Array()
	for surface in mesh.get_surface_count():
		var arrays:=mesh.surface_get_arrays(surface)
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		var ids=arrays[Mesh.ARRAY_INDEX]
		if ids==null or ids.is_empty():p.append_array(vertices)
		else:
			for i in ids:p.append(vertices[i])
	return p

func shaft_planes()->Array[Plane]:
	# Use the actual tapered faces either side of the socket.
	var tool:Mesh=Models.model(2)
	var xf:=Hatchet.attachment(tool.get_aabb().get_longest_axis_size())
	var verts:=triangles(tool)
	for i in verts.size():verts[i]=axes.transposed()*(xf*verts[i]*1000.-OFFSET)
	var planes:Array[Plane]=[]
	for i in range(0,verts.size(),3):
		var a:=verts[i]
		var b:=verts[i+1]
		var c:=verts[i+2]
		if minf(a.x,minf(b.x,c.x))>-50. or maxf(a.x,maxf(b.x,c.x))<30.:continue
		var face:=Plane(a,b,c)
		planes.append(face if face.d>0. else -face)
	assert(planes.size()==20)
	return planes

# If the previous pass's separating plane still clears a triangle
# there is nothing to push. Fall back to the full ordered search otherwise.
var separating:PackedInt32Array
func seat_wood(faces:PackedInt32Array,planes:Array[Plane])->void:
	for f in range(0,faces.size(),3):
		var a:=points[faces[f]]
		var b:=points[faces[f+1]]
		var c:=points[faces[f+2]]
		if absf(a.x)>55. or absf(a.y)>36. or absf(a.z)>35.:continue
		var cached:=planes[separating[f/3]]
		if cached.distance_to(a)>=GAP and cached.distance_to(b)>=GAP and cached.distance_to(c)>=GAP:continue
		var best:=-INF
		var edge:Plane
		var nearest:=0
		for i in planes.size():
			var plane:=planes[i]
			var gap:=minf(plane.distance_to(a),minf(plane.distance_to(b),plane.distance_to(c)))
			if gap>best:
				best=gap
				edge=plane
				nearest=i
				if best>=GAP:break
		separating[f/3]=nearest
		if best>=GAP:continue
		for j in 3:
			var v:=faces[f+j]
			points[v]+=edge.normal*maxf(0.,GAP-edge.distance_to(points[v]))

func separate_bands(a:int,b:int,na:int,nb:int,n:Vector3)->void:
	var high:=-INF
	var low:=INF
	for i in range(a,a+na):high=maxf(high,points[i].dot(n))
	for i in range(b,b+nb):low=minf(low,points[i].dot(n))
	if high+GAP<=low:return
	var plane:=(high+low)*.5
	for i in range(a,a+na):points[i]-=n*maxf(0.,points[i].dot(n)-plane+GAP*.5)
	for i in range(b,b+nb):points[i]+=n*maxf(0.,plane+GAP*.5-points[i].dot(n))

# The two fingers crossing at an angle have a narrow, skewed contact
# patch. The bone normal is a good starting axis, but a poor tangent
# to the surfaces. Fit a shared plane across both segments before
# applying pressure. A separate test still guards each centre line.
func separate_oblique(a:int,b:int,na:int,nb:int,n:Vector3)->void:
	var across:=Vector3.RIGHT.slide(n)
	if across.length_squared()<.04:across=Vector3.UP.slide(n)
	across=across.normalized()
	var along:=n.cross(across)
	var axis:=n
	var best:=-INF
	for step:float in [.22,.10,.045,.02]:
		for offset:Vector3 in [across,along]:
			var mid:=axis
			for i in range(-1,2):
				if i==0 and best>-INF:continue
				var normal:=(mid+offset*(step*i)).normalized()
				var high:=-INF
				var low:=INF
				for j in range(a,a+na):high=maxf(high,points[j].dot(normal))
				for j in range(b,b+nb):low=minf(low,points[j].dot(normal))
				var gap:=low-high
				if high+GAP<=low:return
				if gap>best:
					best=gap
					axis=normal
	separate_bands(a,b,na,nb,axis)

func settle_pads(thumb_only:bool=false)->void:
	for pair:Vector2i in [Vector2i(0,1),Vector2i(1,2),Vector2i(2,3),Vector2i(0,4),Vector2i(1,4)]:
		if thumb_only and pair.y!=4:continue
		var x:=paths[pair.x]
		var y:=paths[pair.y]
		for k in 15:
			for l in 15:
				if x[k].distance_squared_to(y[l])>39.*39.:continue
				var a:=ROOT+pair.x*Rest.DIGIT+k*N
				var b:=ROOT+pair.y*Rest.DIGIT+l*N
				separate_bands(a,b,N,N,x[k].direction_to(y[l]))
				var closest:=Geometry3D.get_closest_points_between_segments(x[k],x[k+1],y[l],y[l+1])
				if closest[0].distance_squared_to(closest[1])>29.*29.:continue
				var na:=17 if k==14 else 32
				var nb:=17 if l==14 else 32
				var axis:=closest[0].direction_to(closest[1])
				if pair.y==4:
					separate_oblique(a,b,na,nb,axis)
				else:separate_bands(a,b,na,nb,axis)

# Closest skin offset within a small support patch. Both the thumb
# pad and the finger webs are fitted to triangles between the rings.
func support_offset(p:Vector3,surface:Array[Vector3i])->Vector3:
	var closest:=Vector3(4.,0.,0.)
	for tri in surface:
		var a:=points[tri.x]
		if p.distance_squared_to(a)>20.*20.:continue
		var b:=points[tri.y]
		var c:=points[tri.z]
		var at:=nearest_weights(p,a,b,c)
		var delta:=a*at.x+b*at.y+c*at.z-p
		if delta.length_squared()<closest.length_squared():closest=delta
	return closest

# Redistribute soft tissue onto the oblique contact between the thumb
# pad and the first two fingers. The narrow end sits on the middle
# finger, the crease behind it rests across the index. Only move skin
# facing the support. Reapply the separating planes and bone centres.
func oppose_thumb(faces:PackedInt32Array,planes:Array[Plane])->void:
	var support:Array[Vector3i]=[]
	var thumb:=ROOT+4*Rest.DIGIT
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if mini(a,mini(b,c))>=ROOT and maxi(a,maxi(b,c))<ROOT+2*Rest.DIGIT:
			support.append(Vector3i(a,b,c))
	for pass_index in 10:
		if pass_index<5:
			for k in range(6,15):
				for j in range(2,9):
					var i:=thumb+k*N+j
					var p:=points[i]
					var closest:=support_offset(p,support)
					var gap:=closest.length()
					if gap<=.23 or gap>2.65:continue
					var outward:=(p-paths[4][k]).normalized()
					var amount:=smoothstep(.2,.8,outward.dot(closest)/gap)
					points[i]+=closest.normalized()*amount*minf(gap-.23,.48)*(1.-smoothstep(.8,2.65,gap))*.65
		settle_pads()
		seat_wood(faces,planes)
		restore_centres()

# Maintain fore-to-aft order on the compression side of both knuckles.
# Allow compression while keeping each inner section ahead of its predecessor.
func straighten_folds()->void:
	for d in 5:
		for k in 14:
			var a:=ROOT+d*Rest.DIGIT+k*N
			var delta:=paths[d][k+1]-paths[d][k]
			var n:=delta.normalized()
			for i in range(a,a+N):
				var slack:=(points[i+N]-points[i]).dot(n)-delta.length()*(.30 if d==4 else .20)
				if slack<0.:
					points[i]+=n*slack*.5
					points[i+N]-=n*slack*.5

func restore_centres()->void:
	for d in 5:
		for k in 15:
			var a:=ROOT+d*Rest.DIGIT+k*N
			var mean:=Vector3.ZERO
			for i in range(a,a+N):mean+=points[i]/N
			for i in range(a,a+N):points[i]+=paths[d][k]-mean
		points[ROOT+d*Rest.DIGIT+240]=paths[d][15]

# Pass the underside and back of each interdigital web between the
# actual sides of the two knuckles. The outer knuckle angles forward.
func seat_webs()->void:
	for d in 3:
		var a:=ROOT+d*Rest.DIGIT
		var b:=a+Rest.DIGIT
		var bridge:=912+3*d
		for j in 3:
			var u:=(points[a+4+j]+points[a+5+j])*.5
			var v:=(points[b+15-j]+points[b+14-j])*.5
			points[bridge+j]=Vector3((u.x+v.x)*.5,(u.y+v.y)*.5,maxf(u.z,v.z)+1.2)
		if d==2:
			points[887]=Vector3(37.,8.,10.4)
			points[888]=Vector3(37.,11.4,9.3)
			points[889]=Vector3(41.,14.,8.6)
			points[890]=Vector3(41.8,18.,8.6)
			points[891]=Vector3(40.,22.,9.)
			points[892]=Vector3(36.,24.5,9.)
			points[893]=Vector3(32.,26.,10.)
			points[894]=Vector3(27.,25.7,12.)
			points[896]=Vector3(16.,25.,16.2)
		points[875+d*4]=points[bridge]+Vector3(0,-4,1.)
		points[903-d*4]=points[bridge+2]+Vector3(0,4.6,2.1 if d<2 else 4.)

# Give the curled fingertips shallow seats in the palm. Each distal pad
# forms a small convex support surface. Preserve the phalanx lengths and
# displace only the skin on the inner hand, not the fingers or the tool.
var seat_faces:Array[Vector3i]=[]
var support_axes:Array[Basis]=[]
func prepare_seats(faces:PackedInt32Array)->void:
	# The candidate faces and the tangent directions stay fixed through
	# all passes. Three adjacent angles share one basis-vector multiply.
	for k in range(0,faces.size(),3):
		var tri:=Vector3i(faces[k],faces[k+1],faces[k+2])
		var lo:=tri[tri.min_axis_index()]
		var hi:=tri[tri.max_axis_index()]
		if lo<560 or lo>=ROOT or (hi>=ROOT and hi<ROOT+4*Rest.DIGIT):continue
		seat_faces.append(tri)
	for tilt in range(-75,76,15):
		var a:=deg_to_rad(tilt)
		for angle in range(-24,135,18):
			var rows:=Basis.IDENTITY
			for j in 3:
				var t:=deg_to_rad(angle+6*j)
				rows[j]=Vector3(sin(a),-cos(t)*cos(a),sin(t)*cos(a))
			support_axes.append(rows.transposed())

func seat_fingers()->void:
	for d in 4:
		var first:=ROOT+d*Rest.DIGIT
		var tip:=points[first+240]
		var planes:Array[Plane]=[]
		for directions in support_axes:
			var heights:=-Vector3.INF
			for i in range(first+8*N,first+Rest.DIGIT):heights=heights.max(directions*points[i])
			var rows:=directions.transposed()
			for j in 3:planes.append(Plane(rows[j],heights[j]))
		for tri in seat_faces:
			var i:=tri.x
			var j:=tri.y
			var l:=tri.z
			var a:=points[i]
			var b:=points[j]
			var c:=points[l]
			if ((a+b+c)/3.).distance_squared_to(tip)>24.*24.:continue
			var margin:=-INF
			var side:Plane
			for test in planes:
				var dist:=minf(test.distance_to(a),minf(test.distance_to(b),test.distance_to(c)))
				if dist>margin:
					margin=dist
					side=test
					if margin>GAP:break
			if margin>=GAP:continue
			for v in [i,j,l]:points[v]+=side.normal*maxf(0.,GAP-side.distance_to(points[v]))

# Avoid a knife edge where the rolled skin changes direction abruptly.
# Pair the two triangles across each edge on the uncut surface.
func hinges(faces:PackedInt32Array)->Array[Vector4i]:
	var opposite:Dictionary={}
	var shared:Array[Vector4i]=[]
	for i in range(0,faces.size(),3):
		for j in 3:
			var a:=faces[i+j]
			var b:=faces[i+(j+1)%3]
			if mini(a,b)<520:continue
			var c:=faces[i+(j+2)%3]
			var key:=Vector2i(mini(a,b),maxi(a,b))
			if opposite.has(key):shared.append(Vector4i(a,b,c,opposite[key]))
			else:opposite[key]=c
	return shared

# Relax only the short bridge edges. A narrow web caught between two
# metacarpals must not pull the outer edge of the hand into a notch.
func shape_webs()->void:
	# Smoothing groups on the shared palm and thumb saddle. Anchors are
	# half-open runs of the same rings as the landmark tables above.
	const PALM:=[Vector2i(676,686),Vector2i(713,724),Vector2i(752,758),Vector2i(1886,1890)]
	const WEB:=[Vector2i(789,791),Vector2i(829,830)]
	const KNUCKLES:=[Vector2i(883,884),Vector2i(887,897),Vector2i(912,921)]
	for rep in 5:
		var old:=points.duplicate()
		smooth_bands(old,PALM,.21)
		smooth_bands(old,WEB,.176)
		smooth_bands(old,KNUCKLES,.27)

func smooth_bands(old:PackedVector3Array,bands:Array,amount:float)->void:
	for interval:Vector2i in bands:
		for a in range(interval.x,interval.y):
			var mean:=Vector3.ZERO
			for b in neighbours[a]:mean+=old[b]
			points[a]=old[a].lerp(mean/neighbours[a].size(),amount)

func roll_folds(edges:Array[Vector4i])->void:
	var old:=points.duplicate()
	for e in edges:
		var mid:=(old[e.x]+old[e.y])*.5
		var axis:=old[e.x].direction_to(old[e.y])
		var u:=(old[e.z]-mid).slide(axis)
		var v:=(old[e.w]-mid).slide(axis)
		var facing:=u.normalized().dot(v.normalized())
		if facing<-.65:continue
		var amount:=.24*smoothstep(-.65,.4,facing)
		var offset:=amount*(u+v).limit_length(6.)
		points[e.x]+=offset
		points[e.y]+=offset

# Small distributed compression steps avoid hollowing out both sides
# of a joint on the very first pass. Return a fraction of the pad's
# original width before projecting against its neighbours.
func pad_pressure(resting:PackedVector3Array)->void:
	for d in 4:
		for k in range(3,11):
			for j:int in [5,6,7,13,14,15]:
				if (d==0 and j>8) or (d==3 and j<9):continue
				var i:=ROOT+d*Rest.DIGIT+k*N+j
				points[i].x=lerpf(points[i].x,resting[i].x,.09 if d!=3 else .05)

	for k in range(7,15):
		for j in range(2,10):
			var i:=ROOT+4*Rest.DIGIT+k*N+j
			points[i]=points[i].lerp(resting[i],.21)

# Round the condyles and pads across the digit as well as along it.
# Retain a flatter plane along the nail and a small lip at the cuticle.
func contour()->void:
	var old:=points.duplicate()
	for d in 5:
		for k in range(1,15):
			var base:=ROOT+d*Rest.DIGIT+k*N
			for j in N:
				var i:=base+j
				var a:=old[base+(j+15)%N]-old[i]
				var b:=old[base+(j+1)%N]-old[i]
				var corner:=a.normalized().dot(b.normalized())
				var bend:=smoothstep(-.94,-.55,corner)
				var radial:=(old[i]-paths[d][k]).normalized()
				var factor:=.24 if d!=4 and k<6 else .205
				points[i]+=(a+b).limit_length(2.6)*bend*factor
				if d==4 and k<9:
					# Bony ends of the first metacarpal and proximal phalanx.
					var rise:float=[0.,1.05,1.06,.04,-.72,-.34,.66,.97,.20][k]
					var ridge:=exp(-pow((j-10.)/2.14,2.))
					points[i]+=radial*rise*ridge

# A web can fold back against itself without a triangle crossing.
# Measure the dihedral before splitting the UV seam. The two opposite
# vertices project onto different sides of a flat shared edge.
func check_folds(edges:Array[Vector4i])->bool:
	var worst:=0.
	for e in edges:
		var axis:=points[e.x].direction_to(points[e.y])
		var u:=(points[e.z]-points[e.x]).slide(axis)
		var v:=(points[e.w]-points[e.x]).slide(axis)
		if u.is_zero_approx() or v.is_zero_approx():return false
		worst=maxf(worst,rad_to_deg(PI-u.angle_to(v)))
	print("AUDIT worst fold degrees=",worst)
	# Match the closed-skin limit in character_calibration.gd.
	return worst<80.

# Continue the folded webs along the proximal phalanges. Skin flattens
# against the next digit long before the extensor knuckles meet.
func close_webs()->void:
	const FILL:=[[.24,1.68,.64],[.29,1.38,.70],[.35,3.39,1.38],[1.36,3.85,1.29]]
	for d in 4:
		for k in range(3):
			var base:=ROOT+d*Rest.DIGIT+k*N
			var amount:float=FILL[d][k]
			for j in N:
				var side:=wrapf(j-10.,-8.,8.)
				if (d==0 and side>0.) or (d==3 and side<0.):continue
				var breadth:=exp(-pow((absf(side)-3.4)/1.77,2.))
				points[base+j].x-=signf(side)*amount*breadth
	restore_centres()
	for step in 4:
		for d in 3:
			for k in 4:
				var a:=ROOT+d*Rest.DIGIT+k*N
				for l in range(maxi(0,k-1),mini(k+2,4)):
					var b:=ROOT+(d+1)*Rest.DIGIT+l*N
					var n:=paths[d][k].direction_to(paths[d+1][l])
					separate_bands(a,b,N,N,n)
		restore_centres()

# Even narrow triangles around the folded web. Limit travel by the
# shortest adjacent edge so a neighbouring pad cannot invert a face.
func soften_webs()->void:
	var old:=points.duplicate()
	for i in range(550,points.size()):
		if i<765 and points[i].x>8.:continue
		var amount:=.181 if i<720 or i>870 else .04
		if i>=ROOT:
			var k:=((i-ROOT)%Rest.DIGIT)/N
			if k>2:continue
			amount=.15 if i<ROOT+4*Rest.DIGIT else .097
		var mean:=Vector3.ZERO
		var total:=0.
		var nearest:=9.
		for j in neighbours[i]:
			var edge:=old[j]-old[i]
			var length:=edge.length()
			nearest=minf(nearest,length)
			var weight:=1./maxf(1.,length)
			mean+=edge*weight
			total+=weight
		points[i]+=(mean*(amount/total)).limit_length(.20*nearest)
	restore_centres()

# Spread the web over the thumb root as the palm closes. Preserve
# distance between the mapped rows even where the fingertip seats and
# the handle push the skin in different directions.
func spread_palm(faces:PackedInt32Array)->void:
	var thumb:=ROOT+4*Rest.DIGIT
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		var lo:=mini(a,mini(b,c))
		var hi:=maxi(a,maxi(b,c))
		if lo<520 or lo>=ROOT or (hi>=ROOT and (hi<thumb or hi>=thumb+N)):continue
		var ab:=points[a].distance_squared_to(points[b])
		var bc:=points[b].distance_squared_to(points[c])
		var ca:=points[c].distance_squared_to(points[a])
		if bc>ab and bc>ca:
			var tmp:=a
			a=b
			b=c
			c=tmp
		elif ca>ab:
			var tmp:=c
			c=b
			b=a
			a=tmp
		var length:=points[a].distance_to(points[b])
		if length<.001:continue
		var t:=clampf((points[c]-points[a]).dot(points[b]-points[a])/(length*length),0.,1.)
		var h:=points[c]-points[a].lerp(points[b],t)
		var short:=clampf(length*.101,1.64,3.6)-h.length()
		if short<=0.:continue
		var move:=h.normalized()*minf(.37,short*.34)
		points[c]+=move
		points[a]-=move*(1.-t)
		points[b]-=move*t

# Resolve steep triangles at the short edges of the web and the
# compressed face of a joint. Project onto a dihedral limit, sharing
# displacement according to how much each of the four vertices
# contributes to the fold. A large neighbour cannot invert a small one.
func round_webs(edges:Array[Vector4i],faces:PackedInt32Array,planes:Array[Plane],passes:int=17,with_seats:=false)->void:
	var support:Dictionary[int,Vector3]={}
	if with_seats:support=palm_support(planes)
	for repeat in passes:
		for e in edges:
			var edge:=points[e.y]-points[e.x]
			var length2:=edge.length_squared()
			if length2<.000001:continue
			var a:=points[e.z]-points[e.x]
			var b:=points[e.w]-points[e.x]
			var x:=a.dot(edge)/length2
			var y:=b.dot(edge)/length2
			var u:=a-x*edge
			var v:=b-y*edge
			var left:=u.normalized()
			var right:=v.normalized()
			var facing:=left.dot(right)
			if facing<-.84:continue
			var web:=false
			for i in [e.x,e.y,e.z,e.w]:
				if (i>=912 and i<ROOT) or (i>=ROOT and i<ROOT+4*Rest.DIGIT and (i-ROOT)%Rest.DIGIT<2*N):
					web=true
					break
			var limit:=-.45 if web else (-.81 if maxi(e.x,e.y)<790 else -.787)
			# The outer side of the little finger is exposed.
			const LITTLE:=ROOT+3*Rest.DIGIT
			if e.x>=LITTLE+5 and e.x<=LITTLE+11:limit=-.729
			if facing<limit:continue
			var ga:=(right-left*facing)/maxf(.001,u.length())
			var gb:=(left-right*facing)/maxf(.001,v.length())
			var gy:=-(ga*x+gb*y)
			var gx:=-ga-gb-gy
			var denom:=gx.length_squared()+gy.length_squared()+ga.length_squared()+gb.length_squared()
			var step:=minf(.6*(facing-limit)/maxf(denom,.0001),.2/sqrt(maxf(denom,.0001)))
			points[e.x]-=gx*step
			points[e.y]-=gy*step
			points[e.z]-=ga*step
			points[e.w]-=gb*step
		# The web lies between two splayed knuckles. The two sides can
		# pass between adjacent sample rings even with no overlap at a
		# ring. Check each swept pair as well as each section.
		for d in 3:
			for k in 3:
				var a:=ROOT+d*Rest.DIGIT+k*N
				for l in range(maxi(0,k-1),mini(k+2,4)):
					var b:=ROOT+(d+1)*Rest.DIGIT+l*N
					separate_bands(a,b,N,N,paths[d][k].direction_to(paths[d+1][l]))
					var near:=Geometry3D.get_closest_points_between_segments(
						paths[d][k],paths[d][k+1],paths[d+1][l],paths[d+1][l+1])
					separate_oblique(a,b,32,32,near[0].direction_to(near[1]))
		settle_pads(true)
		if with_seats:
			if repeat<passes-11:
				smooth_bands(points.duplicate(),[Vector2i(787,791),Vector2i(1889,1894),Vector2i(1905,1910)],.0145)
				smooth_bands(points.duplicate(),[Vector2i(639,646),Vector2i(677,682)],.05)
				smooth_bands(points.duplicate(),[Vector2i(717,721),Vector2i(754,758)],.078)
				spread_palm(faces)
			seat_fingers()
			seat_palm(support,.32)
		seat_wood(faces,planes)
		restore_centres()

# Pad centres are staggered along adjacent fingers. Share contact
# between the leading and trailing edges of the web so neither pair
# is supported by a single vertex of the opposite finger.
func touch_webs(faces:PackedInt32Array)->void:
	for d in 3:
		var first:=ROOT+d*Rest.DIGIT
		var second:=first+Rest.DIGIT
		var covered:Array[Vector3i]=[]
		for i in range(0,faces.size(),3):
			var a:=faces[i]
			var b:=faces[i+1]
			var c:=faces[i+2]
			if mini(a,mini(b,c))>=second and maxi(a,maxi(b,c))<second+4*N:
				covered.append(Vector3i(a,b,c))
		for k in range(1,3):
			for j in range(4,9):
				var i:=first+k*N+j
				var p:=points[i]
				var closest:=support_offset(p,covered)
				var dist:=closest.length()
				if dist<=.34 or dist>1.6:continue
				points[i]+=closest.normalized()*minf(.62,dist-.20)*(1.-smoothstep(.85,1.6,dist))
	restore_centres()

# Let the width of the palm roll over the fifth knuckle and the
# thumb saddle. Fair only exposed regions, keeping the compressed web
# and the bone centres fixed when the fingers fold around the wood.
func fair_rim()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	var little:=ROOT+3*Rest.DIGIT
	var skin:=PackedInt32Array()
	for span in [Vector2i(516,521),Vector2i(555,561),Vector2i(594,603),
			Vector2i(634,643),Vector2i(887,895)]:
		for i in range(span.x,span.y):skin.append(i)
	for k in 3:
		for i in range(-6,2):skin.append(thumb+k*N+posmod(i,N))
		for i in range(5,15):skin.append(little+k*N+i)
	# Lower the free edge into the web where the skin doubles back
	# around the fifth knuckle. The palm side stays in contact.
	for k in 3:
		for j in range(8,16):
			var weight:=exp(-pow((j-11.98)/1.5,2.))*exp(-pow(k/1.04,2.))
			points[little+k*N+j]+=axes.transposed()*Vector3(1.35,-3.15,-.38)*weight
	# Roll the outside of the first metacarpal into the forearm.
	for k in 3:
		for j in range(10,16):
			var weight:=exp(-pow((j-13.)/1.7,2.))*exp(-pow(k/1.06,2.))
			points[thumb+k*N+j]+=axes.transposed()*Vector3(4.35,1.56,-.28)*weight
	restore_centres()
	var start:=points.duplicate()
	for it in 5:
		var old:=points.duplicate()
		for i in skin:
			var change:=Vector3.ZERO
			for b in neighbours[i]:change+=old[b]-old[i]
			change/=neighbours[i].size()
			var f:=.31 if i>=thumb or i<887 else .14
			points[i]+=(change*f+(start[i]-old[i])*.14).limit_length(.8)
		restore_centres()

# Continue the muscle at the base of the thumb into the heel. Only move
# the free surface. The two rows resting against the wood start at 791.
func thumb_saddle()->void:
	var thumb:=ROOT+4*Rest.DIGIT
	const ROWS:=[600,640,677,714]
	const RISE:=[1.65,4.75,4.9,1.9]
	for k in ROWS.size():
		var a:int=ROWS[k]
		for i in range(a,a+5):
			var pressure:=exp(-pow((i-a-.72)/2.14,2.))
			points[i]+=Vector3(.32,.08,-1.)*float(RISE[k])*pressure
	# Carry the web round the metacarpal instead of folding it over a
	# single edge. Share the curvature with the thumb and the heel.
	var sites:=PackedInt32Array()
	for band in [Vector2i(599,604),Vector2i(638,645),Vector2i(676,682),
			Vector2i(713,718)]:
		for i in range(band.x,band.y):sites.append(i)
	for k in 6:
		for j in range(-2,4):sites.append(thumb+k*N+posmod(j,N))
	var start:=points.duplicate()
	for step in 4:
		var old:=points.duplicate()
		for a in sites:
			var delta:=Vector3.ZERO
			var weight:=0.
			for b in neighbours[a]:
				var direction:=old[b]-old[a]
				var w:=1./maxf(1.7,direction.length())
				delta+=direction*w
				weight+=w
			var f:=.26
			if a>=thumb:
				var k:=(a-thumb)/N
				f=.18-.02*k
			points[a]+=(delta/weight*f+(start[a]-old[a])*.077).limit_length(.88)
		restore_centres()

# The two rings in the thumb web are almost tangent to the index.
# Work with their triangle normals after the contact solve so the
# joint can round off without translating the neighbouring fingers.
func finish_web(edges:Array[Vector4i])->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	var rim:Array[Vector4i]=[]
	for e in edges:
		if mini(e.x,e.y)<560 or maxi(e.x,e.y)>=FIRST+N*4:continue
		if maxi(e.x,e.y)<FIRST and maxi(e.z,e.w)<FIRST:continue
		rim.append(e)
	for it in 91:
		for e in rim:
			var edge:=points[e.y]-points[e.x]
			var a:=points[e.z]-points[e.x]
			var b:=points[e.w]-points[e.x]
			var x:=a.dot(edge)/edge.length_squared()
			var y:=b.dot(edge)/edge.length_squared()
			var u:=a-x*edge
			var v:=b-y*edge
			var left:=u.normalized()
			var right:=v.normalized()
			var facing:=left.dot(right)
			if facing<-.79:continue
			var ga:=(right-left*facing)/maxf(.001,u.length())
			var gb:=(left-right*facing)/maxf(.001,v.length())
			var gy:=-(ga*x+gb*y)
			var gx:=-ga-gb-gy
			var denom:=gx.length_squared()+gy.length_squared()+ga.length_squared()+gb.length_squared()
			var step:=minf(.52*(facing+.79)/maxf(denom,.0001),.16/sqrt(maxf(denom,.0001)))
			points[e.x]-=gx*step
			points[e.y]-=gy*step
			points[e.z]-=ga*step
			points[e.w]-=gb*step
		# The inner bridge has one long diagonal from palm to web.
		# Open its altitude as the fold relaxes so it cannot collapse.
		var a:=points[789]
		var b:=points[FIRST+5]
		var lift:=(points[790]-a).slide(a.direction_to(b))
		var short:=a.distance_to(b)*.040-lift.length()
		if short>0.:
			var change:=lift.normalized()*minf(.20,short*.46)
			points[789]-=change
		# Recenter only the five thumb sections touched above.
		for k in 5:
			var i:=FIRST+k*N
			var mean:=Vector3.ZERO
			for j in N:mean+=points[i+j]/N
			for j in N:points[i+j]+=paths[4][k]-mean

# Shape both sides of the thumb base in the same space. Widen the
# thenar pad into the heel, taper the back of the joint, and return
# any shift of a bone centre through the unloaded side of the web.
func thumb_base()->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	const SIZE:=[3.41,1.6,1.18,1.5,.26,2.85]
	var free:=PackedFloat32Array()
	var shift:=Vector3.ZERO
	var total:=0.
	for i in range(440,FIRST+5*N):
		if i>=760 and i<FIRST:continue
		var p:=-points[i]
		var mass:=smoothstep(34.,47.,p.y)*(1.-smoothstep(62.,75.,p.y))*smoothstep(-3.,7.,p.x)*(1.-smoothstep(22.,30.,p.x))
		var wrist:=smoothstep(46.,55.,p.y)*(1.-smoothstep(60.,73.,p.y))*smoothstep(0.,13.,p.x)*(1.-smoothstep(23.,28.,p.x))
		var ball:=smoothstep(-8.,11.,p.z)
		var flank:=1.-smoothstep(3.,27.,p.z)
		var move:Vector3=Vector3(-.12,-1.,-.12)*SIZE[0]*wrist+Vector3(0.,-.19,-1.)*SIZE[1]*mass*ball
		move+=Vector3(-1.,0.,-.4)*SIZE[2]*wrist*flank+Vector3(0.,-1.,-.2)*SIZE[3]*mass*flank
		move+=Vector3(0.,1.,.2)*SIZE[4]*mass*smoothstep(10.,22.,p.x)+Vector3(0.,1.,.1)*SIZE[5]*wrist*smoothstep(12.,22.,p.x)
		points[i]+=move
		if i<FIRST:continue
		var weight:=smoothstep(32.,46.,p.y)
		shift+=move
		total+=weight
		free.append(weight)
		if free.size()==N:
			for j in N:points[i+1-N+j]-=shift*(free[j]/maxf(total,.001))
			shift=Vector3.ZERO
			total=0.
			free.clear()

# Continue the radial contour into the wrist across the shared ring.
# Short edges have a stronger pull than the long web diagonals. Only
# the uncompressed arc gives up volume to round off the heel.
func round_heel()->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	var surface:=PackedInt32Array()
	var weights:=PackedFloat32Array()
	var swell:=PackedFloat32Array()
	var free:=PackedFloat32Array()
	var start:=points.duplicate()
	for i in range(440,FIRST+5*N):
		if i>=760 and i<FIRST:continue
		var p:=-start[i]
		var radial:=1.-smoothstep(16.,32.,p.z)
		var weight:=smoothstep(9.,17.,p.x)*(1.-smoothstep(26.,37.,p.x))*radial
		weight*=smoothstep(40.,52.,p.y)*(1.-smoothstep(63.,74.,p.y))
		if i>=FIRST:free.append(smoothstep(36.,49.,p.y)*(1.-smoothstep(16.,33.,p.z)))
		if weight<=.001:continue
		surface.append(i)
		weights.append(weight)
		swell.append((1.-smoothstep(8.,27.,p.z))*smoothstep(46.,57.,p.y)*smoothstep(10.,19.,p.x)*(1.-smoothstep(19.,27.,p.x)))
	for repeat in 4:
		var old:=points.duplicate()
		for q in surface.size():
			var i:=surface[q]
			var delta:=Vector3.ZERO
			var total:=0.
			for j in neighbours[i]:
				var direction:=old[j]-old[i]
				var w:=1./maxf(2.,direction.length())
				delta+=direction*w
				total+=w
			var offset:=delta*(.4/total)+(start[i]-old[i])*.057
			points[i]+=weights[q]*(offset+Vector3(-.55,-.37,-.11)*swell[q])
		for k in 5:
			var change:=Vector3.ZERO
			var sum:=0.
			var first:=FIRST+k*N
			for j in N:
				change+=points[first+j]-start[first+j]
				sum+=free[k*N+j]
			if sum>.001:
				for j in N:points[first+j]-=change*(free[k*N+j]/sum)

# Refine the exterior after fitting the palm and knuckles. The first
# phalanx grows out of a broad knuckle. The palm rounds away toward
# the fifth digit. Keep both the wood and the compressed sides fixed.
func sculpt_hand()->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	const FORM:=[4,2,0.25,2,2,1.4]
	var start:=points.duplicate()
	for i in range(440,ROOT):
		var p:=start[i]
		var radial:=smoothstep(15.,29.,-p.z)*smoothstep(28.,38.,-p.y)
		var lower:=bump(p.x,p.y,-7.,-36.,14.,10.)*smoothstep(20.,27.,-p.z)
		var heel:=bump(p.x,p.y,13.,-36.,14.,14.)
		var edge:=bump(p.x,p.y,-16.,-51.,16.,14.)
		points[i]+=Vector3(.32,.08,-1.)*FORM[0]*lower*radial
		points[i]+=Vector3(.05,-.56,-1.)*FORM[1]*heel*smoothstep(8.,19.,-p.z)*smoothstep(25.,34.,-p.y)
		points[i]+=Vector3(-.14,-.27,-.32)*FORM[2]*edge
		# The metacarpal ends form a shallow arch. The outside two
		# fall progressively away toward the short finger.
		var spine:=smoothstep(12.,23.,p.z)*smoothstep(-2.,12.,p.y)
		var joint:=bump(p.x,p.y,-12.,16.,8.,12.)
		var outer:=smoothstep(-3.,31.,p.x)
		points[i].z-=(2.65*joint+outer*4.85)*spine
		# Preserve the depth of the open palm below the web.
		points[i].z-=2.4*smoothstep(29.,42.,p.z)*smoothstep(21.,40.,-p.y)
		points[i].y+=outer*spine*.82
	var shaped:=points.duplicate()
	for count in 7:
		var old:=points.duplicate()
		for i in range(440,ROOT):
			var p:=start[i]
			var inner:=smoothstep(14.,25.,-p.z)*smoothstep(42.,54.,-p.y)
			var dorsal:=smoothstep(11.,23.,p.z)*smoothstep(0.,15.,p.y)
			var edge:=smoothstep(27.,35.,-p.x)*smoothstep(8.,19.,p.z)*smoothstep(0.,10.,p.y)
			var weight:=maxf(maxf(inner,dorsal),edge)
			if weight<.001:continue
			var delta:=Vector3.ZERO
			var total:=0.
			for n in neighbours[i]:
				var v:=old[n]-old[i]
				var w:=1./maxf(1.7,v.length())
				delta+=v*w
				total+=w
			points[i]+=weight*(delta*.39/total+(shaped[i]-old[i])*.058)
	# Roll the pad over the root. Preserve the row centres, balancing
	# outward movement only through the free side, clear of the index.
	for k in range(10):
		var change:=Vector3.ZERO
		var sum:=0.
		var first:=FIRST+k*N
		var weights:=PackedFloat32Array()
		for j in N:
			var u:=wrapf(j-1.,-8.,8.)
			var i:=first+j
			var p:=start[i]
			var lower:=bump(u,k,1.,2.8,1.58,2.4)
			var crown:=bump(u,k,-6.4,4.52,2.4,1.88)
			var rim:=bump(u,k,-5.27,6.52,1.69,1.16)
			var lift:Vector3=Vector3(1.,-.24,-.26)*FORM[3]*lower
			lift+=Vector3(1.,.04,-.15)*FORM[4]*crown
			lift+=Vector3(-.85,.31,-.42)*FORM[5]*rim
			lift+=Vector3(.32,.08,-1.)*FORM[0]*bump(p.x,p.y,-7.,-36.,14.,10.)*smoothstep(15.,29.,-p.z)*smoothstep(28.,38.,-p.y)
			var free:=smoothstep(2.25,4.2,absf(wrapf(j-5.8,-8.,8.)))
			points[i]+=lift*free
			change+=lift*free
			var w:=bump(u,k,-4.76,3.,2.35,100.)*free
			weights.append(w)
			sum+=w
		for j in N:points[first+j]-=change*weights[j]/sum

# Round the crest between the two exposed palm rows. Constrain only
# the outside of the heel and its shared boundary with the thumb. All
# four finger seats and the triangles touching the shaft remain fixed.
func ease_crest(edges:Array[Vector4i])->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	var rim:Array[Vector4i]=[]
	for e in edges:
		if e.x<FIRST and e.x>=750:continue
		if e.y<FIRST and e.y>=750:continue
		if e.x>FIRST+N*4 or e.y>FIRST+N*4:continue
		if maxf(points[e.x].z,points[e.y].z)>-15.:continue
		if maxf(points[e.x].y,points[e.y].y)>-25.:continue
		rim.append(e)
	for it in 12:
		for e in rim:
			var edge:=points[e.y]-points[e.x]
			var a:=points[e.z]-points[e.x]
			var b:=points[e.w]-points[e.x]
			var x:=a.dot(edge)/edge.length_squared()
			var y:=b.dot(edge)/edge.length_squared()
			var u:=a-x*edge
			var v:=b-y*edge
			var left:=u.normalized()
			var right:=v.normalized()
			var facing:=left.dot(right)
			if facing<-.835:continue
			var ga:=(right-left*facing)/maxf(.001,u.length())
			var gb:=(left-right*facing)/maxf(.001,v.length())
			var gy:=-(ga*x+gb*y)
			var gx:=-ga-gb-gy
			var denom:=gx.length_squared()+gy.length_squared()+ga.length_squared()+gb.length_squared()
			var step:=minf(.59*(facing+.835)/maxf(denom,.0001),.16/sqrt(maxf(denom,.0001)))
			points[e.x]-=gx*step
			points[e.y]-=gy*step
			points[e.z]-=ga*step
			points[e.w]-=gb*step
		for k in 5:
			var i:=FIRST+k*N
			var mean:=Vector3.ZERO
			for j in N:mean+=points[i+j]/N
			for j in N:points[i+j]+=paths[4][k]-mean

# Open the stack down the handle from the index. The index and thumb
# remain the anchor. Carry the motion into the heel and finger webs
# so the palm stays behind the tips. All distances are in shaft mm.
func lower_fingers(faces:PackedInt32Array,planes:Array[Plane],edges:Array[Vector4i])->void:
	const spread:=.326
	const start:=-19.
	var old:=points.duplicate()
	for i in range(560,THUMB_ROOT):
		var p:=old[i]
		var offset:=maxf(0.,p.x-start)*spread
		if i<ROOT:
			var reach:=p.y+9.*(1.-smoothstep(12.,43.,p.x))
			offset=minf(offset,47.*spread)*smoothstep(-41.,-4.,reach)*smoothstep(-32.,-9.,p.z)
		elif i<ROOT+Rest.DIGIT:
			continue
		elif i<ROOT+2*Rest.DIGIT:
			var under:=(1.-smoothstep(-19.,-11.,p.z))*(1.-smoothstep(-13.,-9.,p.x))
			offset*=1.-under*smoothstep(-16.,-8.,p.y)*(1.-smoothstep(8.,17.,p.y))
		points[i].x+=offset
	# Seat each middle phalanx independently, with the original 05B
	# link lengths on either side of the seat.
	for d in range(1,4):
		var old_path:=paths[d]
		var guide:=PackedVector3Array([Vector3.ZERO])
		for j in 15:
			var span:=old_path[j+1]-old_path[j]
			var axis:=Vector3(span.x*1.24,span.y,span.z)
			guide.append(guide[j]+axis.normalized()*span.length())
		var step:=(old_path[6].x-start)*spread
		var anchor:=old_path[6]+Vector3.RIGHT*step-guide[6]
		for j in 16:guide[j]+=anchor
		paths[d]=guide
	restore_centres()
	# The three web vertices between each pair follow both root rings.
	for pair in 3:
		for j in 3:
			var seam:=ROOT-9+3*pair+j
			var motion:=Vector3.ZERO
			var total:=0.
			for d in [pair,pair+1]:
				for side in N:
					var v:int=ROOT+d*Rest.DIGIT+side
					var weight:=1./pow(1.+old[v].distance_to(old[seam]),3.)
					motion+=(points[v]-old[v])*weight
					total+=weight
			points[seam]=old[seam]+motion/total
	# Transfer contact to the new seats. The opposing thumb and index
	# stay fixed while the middle finger settles underneath them.
	# The palm occupies slot 0. Only the ring finger, little finger
	# and thumb are used as opposing digit surfaces.
	var skin:Array[Array]=[]
	for d in 5:
		var surface:Array[Vector3i]=[]
		skin.append(surface)
	for i in range(0,faces.size(),3):
		var tri:=Vector3i(faces[i],faces[i+1],faces[i+2])
		var lo:=tri[tri.min_axis_index()]
		var hi:=tri[tri.max_axis_index()]
		if lo>=520 and hi<ROOT:skin[0].append(tri)
		elif lo>=ROOT+2*Rest.DIGIT and (lo-ROOT)/Rest.DIGIT==(hi-ROOT)/Rest.DIGIT:
			skin[(lo-ROOT)/Rest.DIGIT].append(tri)
	var bends:Array[Vector4i]=[]
	for e in edges:
		if maxi(e.x,e.y)<770:bends.append(e)
	for pass_index in 10:
		if pass_index<7:roll_folds(bends)
		if pass_index<4:seat_fingers()
		if pass_index>=3 and pass_index<8:
			for d in range(1,4):
				var a:=ROOT+d*Rest.DIGIT
				if d==1:close_seat(a+4*N,a+9*N,skin[4],2.)
				if d<3 and pass_index<6:
					var band:=1 if d==1 and pass_index==3 else 4
					close_seat(a+band*N,a+10*N,skin[d+1],1.45)
				if d>=2 and pass_index<6:close_seat(a+9*N,a+14*N,skin[0],1.7)
		settle_pads()
		seat_wood(faces,planes)
		restore_centres()
		for j in range(THUMB_ROOT,points.size()):points[j]=old[j]
		for j in range(ROOT,ROOT+Rest.DIGIT):points[j]=old[j]
		for j in range(560,ROOT):
			if old[j].x<start:points[j]=old[j]
	# Bring the outside of the heel back to its resting contour.
	# The finger bases can move down without widening the wrist.
	for j in range(560,912):
		var heel:=smoothstep(16.,51.,old[j].x)*(1.-smoothstep(-12.,12.,old[j].y))
		points[j].x=lerpf(points[j].x,old[j].x,.90*heel)
	# Continue the palm surface beneath the middle fingertip.
	points[756].z=lerpf(points[756].z,points[755].z,.75)

func close_seat(begin:int,end:int,surface:Array[Vector3i],limit:float)->void:
	for i in range(begin,end):
		var offset:=support_offset(points[i],surface)
		var dist:=offset.length()
		if dist<=.18 or dist>=limit:continue
		points[i]+=offset.normalized()*minf(.55,dist-.18)*.7*(1.-smoothstep(.73,limit,dist))

# Contact-shaped sections in the hatchet frame, mm. Follow the heel
# over the thenar pad and into the thumb knuckle. Leave the fingertips,
# shaft contact row and straight end of the thumb in place.
const THUMB_ROOT:=ROOT+4*Rest.DIGIT
const PALM_PAD:={
	516:[Vector3(-11.059,-66.087,29.254),Vector3(-14.113,-66.897,22.775),Vector3(-14.852,-66.946,15.791),Vector3(-13.16,-66.037,7.957),
		Vector3(-11.108,-62.094,1.231),Vector3(-8.723,-59.502,-3.347),Vector3(-5.921,-57.426,-5.908),Vector3(-2.753,-55.89,-6.971),
		Vector3(0.591,-54.912,-7.203),Vector3(3.944,-54.25,-7.032),Vector3(7.271,-53.669,-6.677),Vector3(10.58,-53.048,-6.237),
		Vector3(13.842,-52.332,-5.722),Vector3(16.992,-51.463,-5.046),Vector3(19.968,-50.427,-4.121),Vector3(22.812,-49.333,-2.92),
		Vector3(25.614,-48.333,-1.453)],
	552:[Vector3(1.422,-51.778,35.83),Vector3(-1.808,-53.22,35.011),Vector3(-6.087,-55.704,33.479),Vector3(-10.845,-58.04,30.639),
		Vector3(-15.257,-59.973,25.328),Vector3(-17.681,-61.712,18.033),Vector3(-17.275,-62.895,10.197),Vector3(-15.72,-60.862,1.541),
		Vector3(-12.861,-58.014,-8.824),Vector3(-9.569,-55.207,-14.635),Vector3(-6.693,-53.133,-17.097),Vector3(-3.622,-52.023,-17.892),
		Vector3(-0.166,-51.288,-17.936),Vector3(3.513,-50.483,-17.658),Vector3(7.3,-49.509,-17.181),Vector3(11.201,-48.495,-16.401),
		Vector3(14.801,-47.442,-15.259),Vector3(17.808,-46.201,-13.542),Vector3(20.154,-44.909,-11.458),Vector3(22.537,-43.707,-9.009),
		Vector3(24.963,-42.719,-6.376),Vector3(27.561,-42.18,-4.141)],
	593:[Vector3(-5.158,-45.728,33.329),Vector3(-9.565,-47.401,31.517),Vector3(-14.269,-49.39,28.021),Vector3(-18.088,-53.242,21.383),
		Vector3(-19.169,-58.442,13.069),Vector3(-18.362,-59.997,5.401),Vector3(-15.695,-57.809,-8.39),Vector3(-10.831,-51.73,-22.022),
		Vector3(-6.212,-48.462,-23.828),Vector3(-2.962,-46.812,-23.975),Vector3(1.238,-45.782,-24.127),Vector3(6.25,-44.249,-23.483),
		Vector3(10.462,-42.12,-23.27),Vector3(14.657,-39.402,-23.474),Vector3(17.509,-37.097,-22.915),Vector3(18.778,-36.471,-21.926),
		Vector3(19.701,-35.869,-20.424),Vector3(20.671,-35.401,-18.03),Vector3(22.046,-35.198,-14.768),Vector3(23.788,-35.46,-11.286),
		Vector3(26.421,-35.783,-8.441)],
	633:[Vector3(-8.893,-37.021,31.553),Vector3(-13.395,-38.06,29.238),Vector3(-17.405,-41.525,24.909),Vector3(-19.575,-52.347,15.75),
		Vector3(-19.182,-58.421,5.248),Vector3(-17.879,-57.902,-2.776),Vector3(-15.774,-57.159,-11.133),Vector3(-6.812,-34.938,-35.76),
		Vector3(-1.829,-29.985,-33.885),Vector3(0.245,-29.36,-33.873),Vector3(1.611,-29.228,-34.244),Vector3(2.534,-29.028,-32.831),
		Vector3(3.907,-28.358,-31.241),Vector3(10.47,-26.664,-26.776),Vector3(12.444,-26.245,-24.793),Vector3(13.465,-26.691,-23.498),
		Vector3(15.244,-27.306,-21.336),Vector3(17.005,-27.798,-18.954),Vector3(18.679,-28.05,-16.454),Vector3(20.644,-28.139,-13.646),
		Vector3(24.16,-28.843,-10.555)],
	674:[Vector3(-17.362,-28.113,27.685),Vector3(-19.592,-33.557,24.314),Vector3(-20.631,-43.809,18.024),Vector3(-7.741,-28.472,-35.891),
		Vector3(-5.323,-27.039,-33.153),Vector3(-3.231,-26.522,-31.885),Vector3(2.574,-24.77,-27.7),Vector3(4.506,-23.499,-26.242),
		Vector3(5.791,-22.654,-25.616),Vector3(7.245,-23.538,-24.113),Vector3(11.939,-25.336,-19.817),Vector3(13.205,-25.22,-18.254),
		Vector3(14.17,-24.835,-16.416),Vector3(16.659,-24.989,-13.918),Vector3(19.047,-24.919,-11.758),Vector3(20.971,-24.265,-10.092)],
	711:[Vector3(-21.531,-18.269,28.345),Vector3(-23.57,-23.554,25.064),Vector3(-23.664,-33.687,20.043),Vector3(-10.5,-26.382,-27.946),
		Vector3(-13.459,-27.394,-16.112),Vector3(-13.944,-27.58,-12.901),Vector3(-7.585,-29.384,-9.323),Vector3(-5.515,-27.873,-8.716),
		Vector3(-3.703,-27.87,-8.956),Vector3(2.081,-30.524,-8.312),Vector3(8.797,-28.533,-10.079)],
	THUMB_ROOT+0:[Vector3(-12.333,-44.701,-30.638),Vector3(-11.352,-34.541,-37.992),Vector3(-10.124,-29.039,-35.764),Vector3(-11.813,-26.958,-30.314),
		Vector3(-21.597,-28.959,-15.443),Vector3(-25.302,-29.009,-16.497),Vector3(-35.261,-28.264,-8.415),Vector3(-35.809,-29.322,-5.971),
		Vector3(-33.525,-31.498,2.595),Vector3(-28.253,-34.993,12.222),Vector3(-23.807,-42.487,14.907),Vector3(-21.468,-49.445,13.046),
		Vector3(-20.435,-54.679,8.296),Vector3(-19.132,-57.342,-0.403),Vector3(-17.492,-57.07,-9.358),Vector3(-15.268,-53.923,-18.36)],
	THUMB_ROOT+16:[Vector3(-16.522,-40.368,-36.476),Vector3(-14.761,-32.689,-39.421),Vector3(-13.139,-27.492,-36.449),Vector3(-14.469,-23.457,-32.363),
		Vector3(-19.18,-25.096,-24.007),Vector3(-29.853,-28.998,-16.553),Vector3(-36.264,-27.21,-15.219),Vector3(-37.766,-29.12,-11.454),
		Vector3(-36.552,-33.459,-3.144),Vector3(-31.818,-39.506,1.772),Vector3(-28.621,-43.724,2.783),Vector3(-26.895,-47.345,0.832),
		Vector3(-26.073,-50.451,-3.627),Vector3(-24.208,-52.129,-10.858),Vector3(-21.15,-52.207,-18.509),Vector3(-18.922,-49.149,-26.778)],
	THUMB_ROOT+32:[Vector3(-21.024,-38.697,-39.792),Vector3(-17.439,-32.569,-40.52),Vector3(-15.063,-25.877,-37.733),Vector3(-15.271,-21.777,-33.209),
		Vector3(-19.555,-22.082,-25.891),Vector3(-30.051,-24.756,-19.974),Vector3(-36.059,-26.217,-17.607),Vector3(-39.102,-28.115,-15.458),
		Vector3(-39.354,-34.759,-12.947),Vector3(-36.958,-40.621,-12.323),Vector3(-35.342,-43.28,-12.738),Vector3(-33.779,-45.115,-14.452),
		Vector3(-31.94,-46.673,-17.718),Vector3(-29.498,-47.627,-23.52),Vector3(-27.034,-47.589,-29.207),Vector3(-25.565,-44.789,-35.354)],
	THUMB_ROOT+48:[Vector3(-20.01,-32.931,-41.608),Vector3(-16.779,-28.343,-39.993),Vector3(-15.181,-24.147,-37.612),Vector3(-15.556,-20.446,-33.088),
		Vector3(-19.405,-20.448,-26.237),Vector3(-24.793,-21.905,-23.382),Vector3(-33.505,-24.635,-20.463),Vector3(-36.661,-27.833,-20.475),
		Vector3(-37.659,-32.355,-22.059),Vector3(-36.831,-35.883,-23.863),Vector3(-35.738,-37.735,-25.552),Vector3(-34.195,-39.045,-28.03),
		Vector3(-32.211,-40.414,-31.357),Vector3(-30.098,-41.507,-35.035),Vector3(-27.324,-41.5,-38.3),Vector3(-24.176,-38.778,-40.843)],
	THUMB_ROOT+64:[Vector3(-18.415,-27.323,-41.516),Vector3(-16.091,-23.183,-39.137),Vector3(-15.372,-20.667,-35.562),Vector3(-16.28,-18.522,-31.783),
		Vector3(-19.5,-19.18,-26.73),Vector3(-25.626,-21.654,-23.639),Vector3(-31.438,-23.651,-22.367),Vector3(-35.267,-26.621,-22.415),
		Vector3(-37.369,-31.194,-23.383),Vector3(-37.758,-31.372,-25.177),Vector3(-37.831,-31.527,-27.199),Vector3(-37.048,-32.134,-30.248),
		Vector3(-35.315,-33.171,-33.912),Vector3(-32.481,-34.423,-37.73),Vector3(-27.703,-34.875,-41.154),Vector3(-22.45,-32.624,-42.388)],
	THUMB_ROOT+80:[Vector3(-18.711,-22.578,-41.552),Vector3(-16.373,-19.99,-38.623),Vector3(-15.759,-17.951,-35.382),Vector3(-16.624,-16.877,-31.63),
		Vector3(-19.425,-17.873,-27.62),Vector3(-24.664,-20.482,-24.55),Vector3(-30.758,-22.515,-22.898),Vector3(-35.228,-24.729,-23.158),
		Vector3(-37.221,-25.597,-24.772),Vector3(-38.415,-25.222,-27.2),Vector3(-38.906,-23.938,-30.247),Vector3(-38.567,-22.782,-33.734),
		Vector3(-37.113,-23.071,-37.356),Vector3(-33.78,-24.401,-40.59),Vector3(-28.732,-25.387,-42.793),Vector3(-23.089,-24.915,-43.188)],
	THUMB_ROOT+96:[Vector3(-18.822,-16.681,-40.668),Vector3(-16.535,-15.913,-37.359),Vector3(-16.28,-15.3,-33.811),Vector3(-17.652,-15.017,-30.332),
		Vector3(-20.656,-15.295,-26.704),Vector3(-25.097,-16.524,-23.532),Vector3(-30.181,-16.983,-22.049),Vector3(-34.198,-16.497,-22.83),
		Vector3(-36.726,-15.464,-25.061),Vector3(-38.172,-14.018,-28.297),Vector3(-38.616,-12.652,-32.307),Vector3(-37.981,-11.997,-36.331),
		Vector3(-36.089,-12.295,-39.638),Vector3(-32.676,-13.577,-41.977),Vector3(-27.946,-15.403,-43.092),Vector3(-22.91,-16.682,-42.77)],
	THUMB_ROOT+112:[Vector3(-18.518,-13.177,-39.231),Vector3(-16.863,-13.593,-35.636),Vector3(-17.319,-13.821,-31.614),Vector3(-19.627,-13.906,-27.908),
		Vector3(-22.244,-14.124,-24.998),Vector3(-26.861,-13.366,-22.522),Vector3(-31.1,-11.476,-22.167),Vector3(-33.995,-9.221,-23.471),
		Vector3(-35.995,-6.983,-26.158),Vector3(-36.935,-5.166,-29.881),Vector3(-36.65,-4.143,-34.065),Vector3(-35.188,-4.092,-37.902),
		Vector3(-32.683,-4.992,-40.518),Vector3(-29.272,-6.935,-41.878),Vector3(-25.446,-9.612,-42.2),Vector3(-21.632,-12.031,-41.65)]
}

const OPPOSITION:=[Vector3(-0.419057,0.2348688,-0.8770564),Vector3(0.1091991,0.5297409,-0.8411005),Vector3(-0.0855668,0.9665894,-0.2416263)]
func shape_thumb_pad()->void:
	# Keep the point of contact fixed. Rotate the first links around
	# that seat using their original lengths, without stretching them.
	for k in range(4,-1,-1):
		var bone:=centre(THUMB_ROOT,k).distance_to(centre(THUMB_ROOT,k+1))
		paths[4][k]=paths[4][k+1]-(OPPOSITION[THUMB_SEGMENTS[k]] as Vector3).normalized()*bone
	for origin:int in PALM_PAD:
		var row:Array=PALM_PAD[origin]
		for j in row.size():points[origin+j]=row[j]
	for k in 8:
		var start:=THUMB_ROOT+k*N
		var mean:=Vector3.ZERO
		for j in N:mean+=points[start+j]/N
		for j in N:points[start+j]+=paths[4][k]-mean

# Average over the soft part of the pad before splitting the UV seam.
# Respect the inner crease and the long edges over the finger contact.
func pad_normals()->void:
	for step in 2:
		var old:=normals.duplicate()
		for start:int in PALM_PAD:
			for a in range(start,start+PALM_PAD[start].size()):
				var mean:=Vector3.ZERO
				for b in neighbours[a]:
					var radius:=points[a].distance_to(points[b])
					var weight:=(1.-smoothstep(.004,.016,radius))*smoothstep(-.1,.72,old[a].dot(old[b]))
					mean+=old[b]*weight
				if mean.is_zero_approx():continue
				var fade:=1.-smoothstep(4.,7.,float(a-THUMB_ROOT)/N) if a>=THUMB_ROOT else 1.
				normals[a]=old[a].lerp(mean.normalized(),.66*fade).normalized()

# Temporary thumb contact surface in shaft mm. Solve the position of
# the middle finger against this surface before closing the thumb.
const SEAT_AXIS:=Vector3(0.4567727,0.7911536,0.4067366)
const SEAT_SECTIONS:=[
	[Vector3(8.5206,-4.7138,-4.6611),Vector3(8.5296,-5.3498,-1.6141),Vector3(7.1706,-5.8548,2.0109),Vector3(5.0706,-5.7758,5.4979),
		Vector3(2.4046,-5.2958,7.7489),Vector3(-1.1344,-3.5318,9.1319),Vector3(-4.4884,-0.9678,8.9979),Vector3(-6.6504,1.8592,7.5079),
		Vector3(-8.1614,4.5302,4.7439),Vector3(-8.6534,6.1932,0.9469),Vector3(-7.8374,6.6272,-3.0821),Vector3(-5.4784,6.3762,-6.3431),
		Vector3(-2.2404,5.2742,-7.9101),Vector3(1.2296,3.2382,-8.0951),Vector3(4.4586,0.3822,-7.8921),Vector3(7.2606,-2.9918,-6.9881)],
	[Vector3(7.178,-4.305,-3.744),Vector3(6.295,-5.723,-1.466),Vector3(5.739,-6.553,1.961),Vector3(4.289,-6.853,5.154),
		Vector3(1.503,-5.567,7.472),Vector3(-1.622,-3.491,8.15),Vector3(-4.532,-0.542,7.757),Vector3(-6.532,2.255,6.545),
		Vector3(-7.897,5.079,3.658),Vector3(-8.105,6.392,-0.019),Vector3(-7.513,5.942,-4.06),Vector3(-4.016,6.08,-6.347),
		Vector3(-0.629,4.605,-6.829),Vector3(2.746,3.198,-6.599),Vector3(5.813,1.373,-6.353),Vector3(7.282,-1.892,-5.279)],
	[Vector3(6.182,-3.405,-3.365),Vector3(6.68,-6.04,0.304),Vector3(6.105,-8.024,4.586),Vector3(4.842,-7.454,5.626),
		Vector3(2.63,-5.242,7.948),Vector3(-1.504,-2.674,7.315),Vector3(-4.371,-0.303,6.16),Vector3(-6.601,2.183,4.754),
		Vector3(-7.987,4.373,2.338),Vector3(-8.829,5.481,-0.829),Vector3(-7.271,5.513,-3.86),Vector3(-3.724,5.216,-5.802),
		Vector3(-0.878,4.507,-6.625),Vector3(2.566,3.836,-6.724),Vector3(5.498,2.57,-6.478),Vector3(6.662,-0.536,-5.348)],
	[Vector3(6.731,-3.692,-2.631),Vector3(6.477,-5.031,1.422),Vector3(5.187,-4.189,4.799),Vector3(2.357,-4.607,7.679),
		Vector3(1.96,-4.123,7.809),Vector3(-1.146,-3.537,7.075),Vector3(-3.726,-1.458,5.614),Vector3(-6.263,0.244,4.219),
		Vector3(-8.532,2.938,2.059),Vector3(-8.416,4.164,-1.155),Vector3(-6.558,4.888,-3.59),Vector3(-3.429,5.107,-6.184),
		Vector3(-0.826,4.399,-7.688),Vector3(3.059,3.574,-8.049),Vector3(5.954,2.154,-6.524),Vector3(7.169,-0.831,-4.855)],
	[Vector3(6.105,-2.43,-1.842),Vector3(5.559,-4.874,1.587),Vector3(3.639,-6.186,3.949),Vector3(1.448,-6.076,6.195),
		Vector3(0.62,-5.716,6.366),Vector3(-1.323,-2.698,6.019),Vector3(-2.909,-0.702,5.573),Vector3(-4.78,1.172,4.315),
		Vector3(-6.69,2.535,1.907),Vector3(-6.702,3.724,-0.774),Vector3(-5.211,4.828,-3.104),Vector3(-2.669,4.825,-5.583),
		Vector3(-0.34,4.647,-7.127),Vector3(2.246,4.098,-7.275),Vector3(4.825,2.933,-5.989),Vector3(6.182,-0.08,-4.218)],
	[Vector3(4.757,-2.883,-0.816),Vector3(4.135,-2.839,0.671),Vector3(2.569,-1.296,2.259),Vector3(0.913,-1.044,3.65),
		Vector3(-0.402,-2.276,4.666),Vector3(-1.346,-2.585,4.835),Vector3(-2.522,-1.716,4.822),Vector3(-3.622,-0.459,4.04),
		Vector3(-4.672,0.622,2.41),Vector3(-4.972,2.066,0.435),Vector3(-3.976,3.386,-2.32),Vector3(-1.983,3.71,-4.783),
		Vector3(0.009,3.401,-6.404),Vector3(2.331,2.511,-6.339),Vector3(3.972,0.908,-4.521),Vector3(4.811,-1.507,-2.605)],
	[Vector3(2.863,-1.545,-0.728),Vector3(2.682,-1.727,0.437),Vector3(1.826,-1.405,1.673),Vector3(0.652,-1.132,2.587),
		Vector3(-0.072,-1.376,2.946),Vector3(-0.755,-1.282,3.105),Vector3(-1.565,-0.685,3.036),Vector3(-2.216,0.047,2.501),
		Vector3(-2.759,0.566,1.118),Vector3(-2.999,1.252,-0.127),Vector3(-2.42,2.146,-1.484),Vector3(-1.091,2.41,-2.799),
		Vector3(-0.134,2.118,-3.776),Vector3(1.162,1.202,-3.809),Vector3(2.156,0.3,-2.931),Vector3(2.67,-0.889,-1.75)]
]

# Final opposed thumb for the 05B grip. The vectors run from band 2
# to band 8. The nail and the tip continue along the last direction.
# Both links across bands 3 to 5 have the same direction.
const CARRY_AXES:=[
	Vector3(-0.04732038,0.71222162,-0.70035787),Vector3(-0.21851351,0.95019774,-0.22220734),Vector3(-0.21851351,0.95019774,-0.22220734),
	Vector3(-0.13294665,0.98629173,-0.09774364),Vector3(0.14942323,0.98873121,-0.00912692),Vector3(0.73787865,0.53225736,0.4150147)
]
# CC0-1.0. Skin offsets from each band centre in the shaft frame, mm.
# Each row follows the sixteen vertices in the original 05B thumb.
const CARRY_SECTIONS:=[
	[Vector3(8.7099,-0.9378,-12.0191),Vector3(11.4807,3.7023,-11.0467),Vector3(12.4852,7.9376,-7.699),Vector3(11.4269,9.9504,-3.3675),
		Vector3(7.8565,10.5832,1.9973),Vector3(1.4839,8.616,6.5359),Vector3(-7.1121,5.2838,9.1585),Vector3(-9.4373,2.3993,9.7281),
		Vector3(-10.0106,-0.8563,9.59),Vector3(-9.4981,-3.2824,8.6131),Vector3(-8.3823,-5.4846,6.8357),Vector3(-6.6993,-6.8134,4.1552),
		Vector3(-4.5922,-7.853,0.5913),Vector3(-1.9554,-8.4341,-3.6555),Vector3(-0.6314,-9.2416,-8.1103),Vector3(4.8756,-5.5695,-11.3069)],
	[Vector3(8.5476,-0.3536,-10.171),Vector3(11.1823,3.5184,-8.6416),Vector3(11.5415,6.191,-5.054),Vector3(10.1769,7.8904,-0.932),
		Vector3(6.7236,7.926,3.511),Vector3(1.5517,6.1515,6.4602),Vector3(-4.7539,4.4731,8.4054),Vector3(-8.1283,0.2204,8.6392),
		Vector3(-8.6042,-1.3456,8.4709),Vector3(-8.9828,-3.0827,7.2451),Vector3(-8.8933,-4.4008,5.1228),Vector3(-7.8151,-5.3455,2.0149),
		Vector3(-5.7368,-5.9988,-1.5463),Vector3(-2.6391,-6.3028,-5.0932),Vector3(0.886,-5.798,-8.3583),Vector3(4.944,-3.743,-10.073)],
	[Vector3(8.5983,-0.5964,-8.991),Vector3(10.7881,1.5752,-6.6519),Vector3(11.1179,3.3175,-3.1442),Vector3(9.4245,4.0713,0.8115),
		Vector3(6.3375,4.4177,4.7426),Vector3(1.7163,3.5263,7.9593),Vector3(-2.872,2.0244,8.9117),Vector3(-6.6376,0.8196,9.4198),
		Vector3(-8.862,-0.4893,8.3347),Vector3(-9.5193,-1.4773,5.9699),Vector3(-9.4495,-2.1756,2.9713),Vector3(-8.1984,-2.6523,-0.476),
		Vector3(-5.9669,-3.1026,-3.9417),Vector3(-2.7727,-3.4669,-6.983),Vector3(1.1329,-3.3751,-9.095),Vector3(5.1629,-2.4166,-9.8382)],
	[Vector3(8.3168,-2.4545,-7.6428),Vector3(10.3631,-2.2626,-4.7364),Vector3(10.634,-2.1381,-0.7048),Vector3(8.9906,-2.0237,3.3309),
		Vector3(5.7985,-1.5221,6.8792),Vector3(1.2102,-0.6315,8.9881),Vector3(-3.1188,0.2214,9.7814),Vector3(-6.5389,1.1797,9.176),
		Vector3(-8.684,2.1074,7.0784),Vector3(-9.2156,2.7948,4.1189),Vector3(-8.9,3.0566,0.7106),Vector3(-8.1717,2.7383,-3.0786),
		Vector3(-5.5741,1.7626,-6.3001),Vector3(-2.1419,0.348,-8.6),Vector3(1.6924,-1.0912,-9.6433),Vector3(5.3394,-2.0851,-9.3574)],
	[Vector3(7.7477,-4.0962,-6.7548),Vector3(9.4102,-5.5819,-3.4944),Vector3(9.5345,-6.4055,0.4932),Vector3(7.518,-6.2747,4.809),
		Vector3(4.0886,-5.2431,8.1056),Vector3(-0.0872,-2.794,9.9746),Vector3(-3.7547,-0.2981,9.6092),Vector3(-6.7116,2.4236,8.5161),
		Vector3(-8.3662,4.5849,6.0321),Vector3(-8.0061,5.8086,2.6462),Vector3(-7.7913,6.2395,-0.6643),Vector3(-6.529,5.9147,-4.1309),
		Vector3(-4.1484,4.9038,-7.2671),Vector3(-0.8514,2.7762,-9.1748),Vector3(2.5049,0.2081,-9.7812),Vector3(5.4421,-2.1658,-8.9185)],
	[Vector3(7.2115,-5.449,-5.4725),Vector3(7.5231,-6.8546,-2.2788),Vector3(6.9123,-7.3704,1.0023),Vector3(5.0444,-7.1552,4.5477),
		Vector3(2.4597,-6.0519,7.5038),Vector3(-0.702,-3.5829,8.9108),Vector3(-3.6706,-0.523,8.8355),Vector3(-6.136,2.8066,7.993),
		Vector3(-7.4975,5.5603,5.4141),Vector3(-7.745,7.3883,2.1828),Vector3(-6.9409,8.1548,-1.3564),Vector3(-4.9359,7.5298,-4.7227),
		Vector3(-2.1592,5.7802,-7.3626),Vector3(0.9176,2.9944,-8.6745),Vector3(3.7534,-0.1257,-8.8056),Vector3(5.9651,-3.1017,-7.7168)],
	[Vector3(6.4092,-5.7482,-4.6916),Vector3(6.1555,-7.5034,-1.7791),Vector3(5.1633,-8.231,1.5863),Vector3(3.529,-7.8838,4.825),
		Vector3(1.1298,-6.1553,7.5884),Vector3(-1.2899,-3.5714,7.7805),Vector3(-3.6521,-0.2784,7.4829),Vector3(-5.5688,3.048,6.9725),
		Vector3(-6.7892,5.9846,4.7772),Vector3(-6.8777,7.9409,1.7287),Vector3(-5.7191,8.5811,-1.7451),Vector3(-3.5659,7.8599,-4.8279),
		Vector3(-0.8497,5.9462,-6.9753),Vector3(1.9118,3.1733,-8),Vector3(4.2357,-0.0187,-7.9262),Vector3(5.7783,-3.1438,-6.7962)],
	[Vector3(5.6982,-5.8047,-3.738),Vector3(5.0907,-7.7731,-0.6994),Vector3(4.0503,-8.628,2.5934),Vector3(2.495,-8.1563,5.3052),
		Vector3(0.7465,-6.3234,6.9727),Vector3(-1.2793,-3.4101,6.6576),Vector3(-3.4779,-0.1424,6.3758),Vector3(-5.3227,3.1367,5.74),
		Vector3(-6.4855,5.9579,4.4347),Vector3(-6.4721,8.0039,1.384),Vector3(-5.0219,8.6501,-2.1),Vector3(-2.6796,7.9432,-5.0572),
		Vector3(0.0073,6.0691,-6.9264),Vector3(2.5568,3.3452,-7.636),Vector3(4.5276,0.1645,-7.3228),Vector3(5.5665,-3.0326,-5.9837)],
	[Vector3(5.7005,-5.6466,-3.2964),Vector3(4.89,-7.2642,0.0352),Vector3(3.7375,-7.5591,3.6292),Vector3(1.6123,-7.1584,6.5067),
		Vector3(-0.3264,-5.7601,6.8729),Vector3(-1.4244,-3.644,6.6442),Vector3(-3.3212,-0.6738,5.9643),Vector3(-5.2017,2.4865,4.9275),
		Vector3(-6.4962,5.4592,3.899),Vector3(-6.2237,7.3986,0.8061),Vector3(-4.4363,8.0627,-2.5113),Vector3(-2.1741,7.7249,-5.3467),
		Vector3(0.3888,6.0847,-7.2304),Vector3(2.84,3.3524,-7.8208),Vector3(4.7754,0.1411,-7.3449),Vector3(5.6595,-3.0041,-5.7347)],
	[Vector3(5.093,-4.422,-2.8961),Vector3(4.0503,-6.578,-0.0423),Vector3(1.604,-7.5727,2.599),Vector3(-0.333,-6.8777,5.0616),
		Vector3(-0.6516,-6.0626,5.6678),Vector3(-1.2482,-2.8663,6.2503),Vector3(-3.2036,-0.5028,6.2324),Vector3(-4.2144,2.2288,5.4876),
		Vector3(-5.3482,4.6763,3.9614),Vector3(-4.3373,6.3618,0.601),Vector3(-2.9933,7.1146,-2.3541),Vector3(-1.1723,6.609,-4.9812),
		Vector3(0.8578,5.4315,-6.5438),Vector3(2.6378,3.4156,-7.137),Vector3(4.2173,0.8934,-6.7731),Vector3(5.0416,-1.8488,-5.1336)],
	[Vector3(3.5539,-3.8038,-2.0229),Vector3(3.0759,-3.9035,-0.0286),Vector3(2.0415,-2.4402,2.3498),Vector3(0.6146,-1.8784,2.9953),
		Vector3(-1.0457,-2.6977,4.3426),Vector3(-1.6939,-2.5199,4.894),Vector3(-2.1799,-1.3542,5.3073),Vector3(-3.4058,0.2431,4.6506),
		Vector3(-3.8597,2.0546,3.3078),Vector3(-3.5833,3.6726,1.1779),Vector3(-2.5045,4.7474,-1.5209),Vector3(-0.9211,4.8608,-4.0883),
		Vector3(0.6115,3.7833,-5.7485),Vector3(2.1643,2.0038,-6.2132),Vector3(3.292,-0.2894,-5.4828),Vector3(3.84,-2.4785,-3.92)],
	[Vector3(2.2268,-2.2174,-1.2805),Vector3(1.9322,-2.4848,-0.0321),Vector3(1.3617,-2.0546,1.5739),Vector3(0.1502,-1.6542,2.2235),
		Vector3(-0.4072,-1.6979,2.4948),Vector3(-1.0328,-1.4028,2.9752),Vector3(-1.4258,-0.5477,3.2336),Vector3(-1.7453,0.2736,2.8713),
		Vector3(-2.2803,1.4287,1.829),Vector3(-2.1543,2.3073,0.5253),Vector3(-1.5411,2.9114,-0.9734),Vector3(-0.6311,2.9387,-2.4218),
		Vector3(0.3464,2.3855,-3.4284),Vector3(1.1913,1.2696,-3.7613),Vector3(1.8334,-0.0908,-3.3719),Vector3(2.1759,-1.3646,-2.4573)]
]

func fit_thumb_rows(start:int,directions:Array,sections:Array)->void:
	const FIRST:=ROOT+4*Rest.DIGIT
	var path:=paths[4]
	for k in range(start,16):
		var axis:Vector3=directions[mini(k-start,directions.size()-1)]
		var length:=centre(FIRST,k).distance_to(centre(FIRST,k-1))
		path[k]=path[k-1]+axis.normalized()*length
		var first:=FIRST+k*N
		if k==15:
			points[first]=path[k]
			continue
		var mean:=Vector3.ZERO
		for j in N:
			var offset:Vector3=sections[k-start][j]
			points[first+j]=path[k]+offset
			mean+=offset/N
		for j in N:points[first+j]-=mean

func bump(u:float,v:float,x:float,y:float,w:float,h:float)->float:
	return exp(-pow((u-x)/w,2.)-pow((v-y)/h,2.))

# Alternating projection keeps wood clearance and pad compression in balance.
# Work from the largest changes to the smallest, restoring joint lengths
# after each pass. The loop counts apply to the study mesh only.
func fit_contact(faces:PackedInt32Array)->bool:
	var planes:=shaft_planes()
	prepare_seats(faces)
	separating.resize(faces.size()/3)
	for i in points.size():points[i]=axes.transposed()*(points[i]*1000.-OFFSET)
	# Leave room for the web on each side of the main knuckles. The
	# fourth and fifth metacarpals also rotate into the palm.
	for d in 4:
		for j in N:
			var i:=ROOT+d*Rest.DIGIT+j
			var side:=points[i].x-paths[d][0].x
			points[i].x-=side*(.21 if d>=2 else .12)
			if d>=2:points[i].z-=side*(0.45 if d==2 else 0.31)
	thenar()
	flex_palm()
	cushion()
	var support:=palm_support(planes)
	seat_palm(support,1.)
	opposed_web()
	restore_centres()
	blend_heel()
	for j in 3:
		roll_joints()
		restore_centres()
	var resting:=points.duplicate()
	for _pass_index in 32:
		straighten_folds()
		settle_pads()
		seat_wood(faces,planes)
		restore_centres()
	for j in 3:
		seat_fingers()
		seat_wood(faces,planes)
	seat_webs()
	knuckles()
	shape_webs()
	restore_centres()
	var edges:=hinges(faces)
	for j in 6:
		roll_folds(edges)
		straighten_folds()
		settle_pads()
		seat_wood(faces,planes)
		restore_centres()
	for j in 28:
		if j in [0,5,12]:roll_joints()
		if j in [17,20]:roll_folds(edges)
		if j in [15,18]:contour()
		if j<12 or j in [17,19]:pad_pressure(resting)
		if j in [0,6,14,21]:
			seat_palm(support,.65)
			seat_fingers()
		straighten_folds()
		settle_pads()
		seat_wood(faces,planes)
		restore_centres()
	round_thumb()
	thumb_arc()
	thumb_profile()
	oppose_thumb(faces,planes)
	for _turn in 3:
		soften_webs()
		seat_wood(faces,planes)
		seat_fingers()
		restore_centres()
	seat_fingers()
	seat_wood(faces,planes)
	restore_centres()
	fair_rim()
	close_webs()
	round_webs(edges,faces,planes)
	shape_seats(faces)
	seat_fingers()
	seat_wood(faces,planes)
	restore_centres()
	palm_flank()
	ease_palm(faces,planes)
	seat_palm(support,.8)
	# Continue the fingertip seats into a broad pad. Blend the heel
	# across the intermediate row to soften the crease at the ring finger.
	for pass_index in 5:
		var old:=points.duplicate()
		for i in range(681,693):
			var across:=(old[i-1]+old[i+1])*.5
			var longitudinal:=(old[i-37]+old[i+37])*.5
			points[i]=old[i].lerp(across.lerp(longitudinal,.215),.75)
	shape_seats(faces,true)
	seat_fingers()
	seat_wood(faces,planes)
	restore_centres()
	# Bring the web to the top of the handle before the final pass.
	seat_palm(support,.98)
	touch_webs(faces)
	round_webs(edges,faces,planes)
	touch_webs(faces)
	thumb_saddle()
	sculpt_hand()
	round_webs(edges,faces,planes,40,true)
	seat_fingers()
	seat_wood(faces,planes)
	restore_centres()
	finish_web(edges)
	thumb_base()
	round_heel()
	ease_crest(edges)
	shape_thumb_pad()
	fit_thumb_rows(8,[SEAT_AXIS],SEAT_SECTIONS)
	lower_fingers(faces,planes,edges)
	# Lock the four seated fingers. Only the free thumb rows follow.
	fit_thumb_rows(3,CARRY_AXES,CARRY_SECTIONS)
	separating.clear()
	seat_faces.clear()
	support_axes.clear()
	for i in points.size():place(i,points[i])
	return check_folds(edges)

# Round the skin over the knuckles before solving contact. Use the
# unsplit surface so both sides of the texture seam share a normal.
func blend_web(faces:PackedInt32Array)->void:
	for i in points.size():neighbours.append(PackedInt32Array())
	for i in range(0,faces.size(),3):
		for j in 3:neighbours[faces[i+j]].append(faces[i+(j+1)%3])
	var thumb:=ROOT+4*Rest.DIGIT
	for iteration in 5:
		var old:=points.duplicate()
		for a in range(520,points.size()):
			var f:=.36
			if a>=ROOT:
				var k:=((a-ROOT)%Rest.DIGIT)/N
				if k>=(6 if a>=thumb else 1):continue
				f=.58 if a>=thumb else .36
			elif a>=871 and a<ROOT:f=.14
			elif a>=640 and a<=790:
				var d:=(a-640)%37
				var mask:=1.-smoothstep(2.,6.,d)
				if d<22:f*=mask
			elif a>790:f*=.34
			var mean:=Vector3.ZERO
			for b in neighbours[a]:mean+=old[b]
			points[a]=old[a].lerp(mean/neighbours[a].size(),f)
		for d in 5:
			for k in (6 if d==4 else 1):
				var i:=ROOT+d*Rest.DIGIT+k*N
				var mean:=Vector3.ZERO
				for j in N:mean+=points[i+j]/N
				var shift:=(OFFSET+axes*paths[d][k])*.001-mean
				for j in N:points[i+j]+=shift

# Compute texture coordinates before the lighting bake.
# Reserve the radial side of the palm panel for the opposed thumb.
# The same thumb boundary is used on both sides of the 05B seam.
func palm_chart()->void:
	var size:=Vector2(PATCH.size)
	var origin:=Vector2(PATCH.position)
	for i in range(400,ROOT):
		var pixel:=palm_uv[i]*size+origin
		pixel.x-=55.*smoothstep(269.,434.,pixel.x)*(1.-smoothstep(686.,768.,pixel.y))
		palm_uv[i]=(pixel-origin)/size
	# Continue the web for four bands. The last carries zero palm weight
	# but valid coordinates so no transition triangle reads a dummy UV.
	const ROWS:=[683.,648.,607.,562.,515.,494.,477.,459.,458.,463.,467.,720.,718.,715.,709.,699.]
	const MASK:=[1.,1.,1.,.98,.75,.30,.05,0.,0.,0.,0.,0.,.12,.47,.86,1.]
	const EDGE:=[379.,398.,416.,430.,437.]
	const PRESSURE:=[.98,.88,.57,.17,0.]
	for k in 5:
		for j in N:
			var i:=ROOT+4*Rest.DIGIT+k*N+j
			# Carry the crease from wrist to thumb in one direction. The
			# radial side of the web already occupies x=375 on the palm.
			var radial:=1.-smoothstep(0.,3.8,absf(wrapf(j-13.,-8.,8.)))
			var y:float=lerpf(ROWS[j],597.,k*.062)-k*3.
			var x:float=EDGE[k]+radial*(10.-2.5*k)
			palm_uv[i]=(Vector2(x,y)-origin)/size
			colors[i].a=1.-PRESSURE[k]*MASK[j]

# Verify the entire baked surface before publishing. Neighbouring
# triangles share positions even across the split thumb UV seam.
func cuts_face(p:PackedVector3Array,a:int,b:int)->bool:
	for j in 3:
		if Geometry3D.segment_intersects_triangle(p[a+j],p[a+(j+1)%3],
				p[b],p[b+1],p[b+2])!=null:return true
	return false

func validate_contact(mesh:ArrayMesh)->bool:
	var p:=triangles(mesh)
	var start:=p.size()
	var tool:Mesh=Models.model(2)
	p.append_array(Hatchet.attachment(tool.get_aabb().get_longest_axis_size())*triangles(tool))
	# Sweep in millimetres. Reject disjoint bounding boxes before
	# checking all six edges of a candidate pair.
	var boxes:Array[AABB]=[]
	var order:Array[int]=[]
	for i in range(0,p.size(),3):
		for j in 3:p[i+j]*=1000.
		order.append(i/3)
		boxes.append(AABB(p[i],Vector3.ZERO).expand(p[i+1]).expand(p[i+2]))
	order.sort_custom(func(a:int,b:int)->bool:return boxes[a].position.y<boxes[b].position.y)
	var folds:=0
	var wood:=0
	for i in order.size():
		var a:=order[i]*3
		var box:=boxes[order[i]]
		for j in range(i+1,order.size()):
			var other:=boxes[order[j]]
			if other.position.y>box.end.y:break
			var b:=order[j]*3
			if (a>=start and b>=start) or not box.intersects(other):continue
			var shared:=false
			for u in 3:
				for v in 3:
					if p[a+u]==p[b+v]:shared=true
			if shared:continue
			if cuts_face(p,a,b) or cuts_face(p,b,a):
				if a>=start or b>=start:wood+=1
				else:folds+=1
	print("AUDIT crossing pairs within hand=",folds," with hatchet=",wood)
	return folds==0 and wood==0

func material()->ShaderMaterial:
	var shader:=Shader.new()
	shader.code=FileAccess.get_file_as_string(DIR+"grip.gdshader")
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	var ref:=Image.load_from_file(DIR+"hand_reference.png")
	assert(ref.get_size()==Vector2i(1536,1024))
	var patch:=GripSkin.skin_panel(ref,ref.get_region(PATCH))
	patch.generate_mipmaps()
	if patch.compress(Image.COMPRESS_S3TC,Image.COMPRESS_SOURCE_SRGB)!=OK:
		push_warning("Using uncompressed inner palm")
	mat.set_shader_parameter("palm",ImageTexture.create_from_image(patch))
	return mat

# Skip a byte-changing rewrite when only Godot's internal resource IDs
# would differ. The mesh contains a single surface and one palm sampler.
func matches_existing(mesh:ArrayMesh)->bool:
	if not FileAccess.file_exists(Grip.MESH):return false
	var prior:=ResourceLoader.load(Grip.MESH,"ArrayMesh",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as ArrayMesh
	if not prior or prior.get_surface_count()!=1:return false
	if prior.surface_get_arrays(0)!=mesh.surface_get_arrays(0):return false
	var a:=prior.surface_get_material(0) as ShaderMaterial
	var b:=mesh.surface_get_material(0) as ShaderMaterial
	if not a or not a.shader or a.shader.code!=b.shader.code:return false
	var left:=a.get_shader_parameter("palm") as Texture2D
	var right:=b.get_shader_parameter("palm") as Texture2D
	return left and left.get_size()==right.get_size() and left.get_image().get_data()==right.get_image().get_data()

# The fixed shaft solver measures its links on the original palm grid.
# Its little finger wraps the cylinder with the other weight-bearing
# fingers. Keep these coordinates local to the offline bake and its test.
static func shaft_bind(raw:Mesh)->Mesh:
	var a:=raw.surface_get_arrays(0)
	var xyz:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	if xyz.size()!=ROOT+5*Rest.DIGIT:
		push_error("Unexpected shaft grip topology")
		return raw
	Rest.fit_digits(xyz,normals,uv,colors)
	Rest.curl_grid(xyz,normals,colors,ROOT+3*Rest.DIGIT)
	a[Mesh.ARRAY_VERTEX]=xyz
	a[Mesh.ARRAY_NORMAL]=normals
	a[Mesh.ARRAY_TEX_UV]=uv
	a[Mesh.ARRAY_COLOR]=colors
	var grid:=ArrayMesh.new()
	grid.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	grid.surface_set_material(0,raw.surface_get_material(0))
	return grid

func _initialize()->void:
	var lib:=load("res://.build/survivor-study.res") as MeshLibrary
	if not lib or lib.find_item_by_name("HandR")<0:
		push_error("Build the study survivor and its open right hand first.")
		quit(1)
		return
	var open:=shaft_bind(lib.get_item_mesh(lib.find_item_by_name("HandR")))
	index_fit=Index.new()
	index_fit.thumb_skin(index_fit.build(open))
	var arrays:=open.surface_get_arrays(0)
	rest=arrays[Mesh.ARRAY_VERTEX]
	if rest.size()!=ROOT+5*Rest.DIGIT:
		push_error("The 05B hand topology has changed. Check the palm landmarks before baking.")
		quit(1)
		return
	# Match the direction expected by the contact solver and the shared
	# thumb seam. Winding is restored before creating the final mesh.
	var skin:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	for i in range(0,skin.size(),3):
		var a:=skin[i]
		skin[i]=skin[i+1]
		skin[i+1]=a
	arrays[Mesh.ARRAY_INDEX]=skin
	points=rest.duplicate()
	normals=arrays[Mesh.ARRAY_NORMAL]
	colors=arrays[Mesh.ARRAY_COLOR]
	for i in range(ROOT,colors.size()):colors[i].a=1.
	palm_uv.resize(points.size())
	palm_uv.fill(Vector2(.5,.5))
	for d in 5:paths.append(digit_path(d))
	palm()
	pad_profile()
	for d in 5:shape_digit(d)
	var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	blend_web(faces)
	if not fit_contact(faces):
		push_error("Grip has a collapsed fold. Previous bake kept.")
		quit(1)
		return
	# Weight by corner angle. A long palm triangle must not dominate
	# all of the shorter facets on the opposite side of the same fold.
	for i in range(440,normals.size()):normals[i]=Vector3.ZERO
	for f in range(0,faces.size(),3):
		for j in 3:
			var a:=faces[f+j]
			if a<440:continue
			var u:=points[faces[f+(j+1)%3]]-points[a]
			var v:=points[faces[f+(j+2)%3]]-points[a]
			normals[a]+=u.cross(v).normalized()*u.angle_to(v)
	for i in range(440,normals.size()):normals[i]=normals[i].normalized()
	pad_normals()
	palm_chart()
	var tool:=Models.model(2) as Mesh
	var wood:=Hatchet.attachment(tool.get_aabb().get_longest_axis_size())*triangles(tool)
	GripSkin.finger_skin(arrays[Mesh.ARRAY_TEX_UV],ROOT)
	GripSkin.shade(points,normals,faces,wood,colors,palm_uv)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_COLOR]=colors
	# The open skin has separate exposure corrections on each side of
	# the cut. Where the palm covers that seam, both copies must use
	# the same light and tint, as on the thumbnail.
	for i in index_fit.grip_skin.web:
		if floorf(palm_uv[i].y)>114.:
			var exposure:=palm_uv[i].x
			palm_uv[i].x=-(roundf(floorf(exposure)*.946)+fposmod(exposure,1.))
	index_fit.grip_skin.apply(arrays)
	for i in index_fit.grip_skin.duplicates:palm_uv.append(palm_uv[i])
	arrays[Mesh.ARRAY_TEX_UV2]=palm_uv
	faces=arrays[Mesh.ARRAY_INDEX]
	faces.reverse()
	arrays[Mesh.ARRAY_INDEX]=faces
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	mesh.surface_set_material(0,material())
	print("AUDIT bake ",mesh.surface_get_array_len(0)," vertices, ",mesh.surface_get_array_index_len(0)," indices")
	if not validate_contact(mesh):
		push_error("Grip intersects itself or the shaft. Previous bake kept.")
		quit(1)
		return
	if matches_existing(mesh):
		print("AUDIT existing bake matches")
		quit()
	else:
		quit(ResourceSaver.save(mesh,Grip.MESH))
