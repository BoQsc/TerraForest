# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. Section centres and radii in wrist-local millimetres.
# Same 16 sectors and 15 rings per digit as the study survivor's GripR.
extends RefCounted

const Hand=preload("hand_rest.gd")
const RING:=16
# In the closed hand the shaft crosses the palm closer to the heel
# on the little-finger side. The fingers and the actual tool share
# this frame. CURL and THUMB are authored around the old straight jig.
const JIG:=Vector3(0,.086,-.023)
const SOCKET:=Vector3(0,.071,-.030)
const CUP:=-.16
const RAKE:=-.15

static func seat()->Basis:
	return Basis(Vector3.BACK,RAKE)*Basis(Vector3.RIGHT,CUP)

# Trace the curved oval handle from the web across the far knuckle,
# down the near side and back toward the palm. Stagger the fingertips.
const CURL:=[
	Vector2(99,-1),Vector2(105,-8),Vector2(108.4,-19),Vector2(108.5,-24),
	Vector2(107.3,-29),Vector2(103.3,-34.4),Vector2(96,-39.4),Vector2(90,-41),
	Vector2(84,-40.5),Vector2(78,-39),Vector2(71.8,-36),Vector2(66.1,-30.7),
	Vector2(64.3,-25.1),Vector2(64,-21.2),Vector2(64.2,-18.9),Vector2(64.5,-17.9)]
const ROOT_X:=[-30.5,-8.5,13.,32.]
const TIP_X:=[-27.4,-10.1,7.2,22.9]
const LENGTH_BIAS:=[0.,-1.,.6,2.1]
const WIDTH:=[10.45,10.65,9.95,8.49]
const SECTION:=[.96,.89,.85,.923,.93,.827,.78,.799,.777,.737,.74,.732,.67,.493,.263]
# The thumb passes outside the index pad. The distal joint turns the
# thumbnail toward the eye and the fleshy pad toward the middle finger.
const THUMB:=[
	Vector3(-38.7,45.4,-5.1),Vector3(-43.4,47.5,-16.2),Vector3(-45.2,50.9,-28),
	Vector3(-44.5,52.7,-33.6),Vector3(-42.5,54.4,-38),Vector3(-38.2,56.9,-43.8),
	Vector3(-32.8,60.9,-50.2),Vector3(-28.3,64.7,-53.4),Vector3(-25.1,66.6,-54.3),
	Vector3(-22.1,68.6,-54.9),Vector3(-18.2,71.2,-55.2),Vector3(-13.1,74.9,-55.3),
	Vector3(-9.6,77.4,-55.1),Vector3(-7.3,79.1,-54.8),Vector3(-6,80,-54.5),
	Vector3(-5.4,80.5,-54.3)]
const RADII:=[
	Vector2(13,13),Vector2(14.4,13.4),Vector2(13.7,12.6),Vector2(12.7,11.9),
	Vector2(11.9,11.1),Vector2(11.4,10.4),Vector2(11.8,10.4),Vector2(11.6,10.3),
	Vector2(11,9.7),Vector2(10.7,9.4),Vector2(10.5,9.2),Vector2(10.2,9.3),
	Vector2(9.1,8.1),Vector2(6.7,6),Vector2(3.6,3.2)]

static func _finger(points:PackedVector3Array,first:int,digit:int,frame:Transform3D)->void:
	var path:=PackedVector3Array()
	for k in CURL.size():
		var curl:Vector2=CURL[k]
		var t:float=Hand.SECTIONS[k]
		var bias:float=LENGTH_BIAS[digit]*smoothstep(.65,1.,t)
		var x:=lerpf(ROOT_X[digit],TIP_X[digit],smoothstep(.1,.94,t))
		var taper:=smoothstep(.2,.8,t)*maxf(0.,digit-1.)*1.33
		path.append(Vector3(x,curl.x+bias,curl.y-bias*1.6+taper))
	for j in RING:points[first+j]=frame*points[first+j]
	for k in range(1,15):
		var axis:Vector3=(path[k+1]-path[k-1]).normalized()
		var width:=Vector3.RIGHT.slide(axis).normalized()
		var radius:float=WIDTH[digit]*SECTION[k]*.001
		var top:=frame.basis*width.cross(axis)*radius
		# Soft pads broaden sideways where the grip compresses them.
		var spread:=1.+.085*smoothstep(.15,.55,Hand.SECTIONS[k])*(1.-smoothstep(.75,.95,Hand.SECTIONS[k]))
		width=frame.basis*width*(radius*spread)
		var centre:=frame*(path[k]*.001)
		var plate:=smoothstep(.74,.84,Hand.SECTIONS[k])
		for j in RING:
			var a:=(j-10)*TAU/RING
			var h:=cos(a)
			var lateral:=-sin(a)
			var depth:=h*(1.01 if h<0. else 1.)
			if h>0.:depth=lerpf(h,1.-.33*lateral*lateral,plate*smoothstep(.15,.7,h))
			points[first+k*RING+j]=centre+width*lateral+top*depth
	points[first+Hand.DIGIT-1]=frame*(.001*path[-1])

# Pose only. Skin, seam and nail come from the same thumb as 05B.
static func _thumb(points:PackedVector3Array,first:int,frame:Transform3D)->void:
	for k in 15:
		var t:float=Hand.SECTIONS[k]
		var axis:Vector3=(THUMB[k+1]-THUMB[maxi(k-1,0)]).normalized()
		var dorsal:=Vector3(-.85,-.55,-.57).lerp(Vector3(-.15,-.31,-1),smoothstep(.25,.78,t))
		dorsal=dorsal.slide(axis).normalized()
		var width:=dorsal.cross(axis)
		var radius:Vector2=RADII[k]
		var plate:=smoothstep(.74,.805,t)*(1.-smoothstep(.925,.976,t))
		var crease:=exp(-pow((t-.702)/.036,2.))
		# Oppose the thumb around the shaft. The corrected nail lies
		# between sectors 9 and 16, centred halfway between 12 and 13.
		var turn:=1.5*smoothstep(.22,.74,t)
		var saddle:=smoothstep(0.,7.,float(k))
		var blend:=smoothstep(.064,.35,t)
		for j in RING:
			var i:=first+k*RING+j
			var a:=(j-14+turn)*TAU/RING
			var side:=sin(a)
			var h:=cos(a)
			var depth:=h*(1.06 if h<0. else 1.)
			if h>0.:
				depth=lerpf(h,1.-.30*side*side,plate*smoothstep(.2,.7,h))
				depth-=.04*crease*h
				if j==10 or j==15:depth-=.055*plate
			var goal:Vector3=THUMB[k]+width*(radius.x*side)+dorsal*(radius.y*depth)
			var p:=points[i].lerp(.001*goal,blend)
			var weight:=lerpf(smoothstep(.024,.084,p.y),1.,saddle)
			points[i]=p.lerp(frame*p,weight)
	var tip:=first+Hand.DIGIT-1
	points[tip]=frame*(THUMB[-1]*.001)

static func fit(arrays:Array)->void:
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var start:=points.size()-5*Hand.DIGIT
	if start!=921 or points[-1].distance_to(Vector3(-.0123,.08886,-.05389))>.0002:
		push_error("Unexpected study grip layout")
		return
	var rotation:=seat()
	var shift:=SOCKET-rotation*JIG
	var frame:=Transform3D(rotation,shift)
	# Continue the wrist over the heel of the palm without doubling
	# back across the hairy forearm. Keep the dorsal face untouched.
	for i in range(520,start):
		var p:=points[i]*1000.
		if p.z<0. and p.y<=88.:
			var amount:=smoothstep(0.,12.,-p.z)*smoothstep(0.,19.,p.y)
			uv[i]=uv[i].lerp(Vector2(530.+4.4*p.x,1136.-4.25*p.y)/Hand.ATLAS,amount)
		# Bend the metacarpals into the grip, keeping the wrist and the
		# base of the thumb free. Use the same gradient for the normals.
		if p.y<=24.:continue
		var t:=minf((p.y-24.)/60.,1.)
		var weight:=t*t*(3.-2.*t)
		var delta:=rotation*points[i]+shift-points[i]
		points[i]+=weight*delta
		# Flatten the pad below the little finger against the oval.
		points[i]+=rotation.z*(.0013*weight*smoothstep(12.,32.,p.x)*smoothstep(0.,10.,-p.z))
		var jacobian:=Basis(Vector3.RIGHT.lerp(rotation.x,weight),
			Vector3.UP.lerp(rotation.y,weight)+delta*(100.*t*(1.-t)),
			Vector3.BACK.lerp(rotation.z,weight))
		normals[i]=(jacobian.inverse().transposed()*normals[i]).normalized()
	for digit in 5:
		var first:=start+digit*Hand.DIGIT
		if digit==4:_thumb(points,first,frame)
		else:_finger(points,first,digit,frame)
		# The rings retain their winding and share the existing web.
		var tip:=first+Hand.DIGIT-1
		for i in range(first,first+RING):
			var weight:=smoothstep(.024,.084,points[i].y) if digit==4 else 1.
			normals[i]=normals[i].lerp(rotation*normals[i],weight).normalized()
		for k in range(1,15):
			var row:=first+k*RING
			for j in RING:
				var i:=row+j
				var around:=points[row+(j+1)%RING]-points[row+(j+RING-1)%RING]
				var along:=points[mini(i+RING,tip)]-points[i-RING]
				normals[i]=along.cross(around).normalized()
		normals[tip]=(points[tip]-0.5*(points[tip-16]+points[tip-8])).normalized()
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_TEX_UV]=uv
