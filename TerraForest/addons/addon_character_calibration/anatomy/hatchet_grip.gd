# SPDX-License-Identifier: 0BSD
# Pose data CC0-1.0. Section centres and radii in wrist-local millimetres.
# Same 16 sectors and 15 rings per digit as the study survivor's GripR.
extends RefCounted

const Hand=preload("hand_rest.gd")
const RING:=16
# Trace the curved oval handle from the web across the far knuckle,
# down the near side and back toward the palm. Stagger the fingertips.
const CURL:=[
	Vector2(99,-1),Vector2(105,-8),Vector2(108.4,-19),Vector2(108.5,-24),
	Vector2(107.3,-29),Vector2(103.3,-34.4),Vector2(96,-39.4),Vector2(90,-41),
	Vector2(86,-41),Vector2(82,-40),Vector2(78,-38.7),Vector2(73,-36.8),
	Vector2(70,-34.9),Vector2(68.7,-32.8),Vector2(68.2,-31.6),Vector2(68,-31)]
const ROOT_X:=[-30.5,-8.5,13.,32.]
const TIP_X:=[-27.4,-10.1,7.2,22.9]
const LENGTH_BIAS:=[0.,-2.,1.4,6.8]
const WIDTH:=[10.45,10.65,9.95,8.49]
const SECTION:=[.96,.89,.85,.923,.93,.827,.78,.799,.777,.737,.74,.732,.67,.493,.263]
# The thumb passes outside the index pad. The distal joint turns the
# thumbnail toward the eye and the fleshy pad toward the middle finger.
const THUMB:=[
	Vector3(-38.7,45.4,-5.1),Vector3(-42.4,47.5,-16.2),Vector3(-43.1,50.9,-28),
	Vector3(-42,52.7,-33.6),Vector3(-40.2,54.4,-38),Vector3(-37.1,56.9,-43.8),
	Vector3(-32.8,60.9,-50.2),Vector3(-28.3,64.7,-53.4),Vector3(-25.1,66.6,-54.3),
	Vector3(-22.1,68,-54.9),Vector3(-18.2,69.6,-55.6),Vector3(-13.1,71.5,-56.1),
	Vector3(-9.6,72.7,-56.2),Vector3(-7.3,73.4,-56.2),Vector3(-6,73.8,-56.1),
	Vector3(-5.4,74,-56.)]
const RADII:=[
	Vector2(13,13),Vector2(14.4,13.4),Vector2(13.7,12.6),Vector2(12.7,11.9),
	Vector2(11.9,11.1),Vector2(11.4,10.4),Vector2(11.8,10.4),Vector2(11.6,10.3),
	Vector2(11,9.7),Vector2(10.7,9.4),Vector2(10.5,9.2),Vector2(10.2,9.3),
	Vector2(9.1,8.1),Vector2(6.7,6),Vector2(3.6,3.2)]
# The centre of the actual thumbnail in the survivor's Bare hands atlas.
# Follow its oblique long axis. Keep the texture turn under the finger.
const CHART:=[
	Vector3(307,938,78),Vector3(257,885,74),Vector3(225,815,62),
	Vector3(207,782,61),Vector3(191,754,59),Vector3(174,719,58),
	Vector3(152,677,58),Vector3(132,647,56),Vector3(116,630,56),
	Vector3(105,615,56),Vector3(92,595,57),Vector3(81,572,54),
	Vector3(75,557,40),Vector3(75,550,24),Vector3(77,548,11),Vector3(77,548,0)]

static func _finger(points:PackedVector3Array,first:int,digit:int)->void:
	var path:=PackedVector3Array()
	for k in CURL.size():
		var curl:Vector2=CURL[k]
		var t:float=Hand.SECTIONS[k]
		var bias:float=LENGTH_BIAS[digit]*smoothstep(.65,1.,t)
		var x:=lerpf(ROOT_X[digit],TIP_X[digit],smoothstep(.1,.94,t))
		var taper:=smoothstep(.2,.8,t)*maxf(0.,digit-1.)*.95
		path.append(Vector3(x,curl.x+bias,curl.y-bias*.31+taper))
	for k in range(1,15):
		var axis:Vector3=(path[k+1]-path[k-1]).normalized()
		var width:=Vector3.RIGHT.slide(axis).normalized()
		var top:=width.cross(axis)
		var radius:float=WIDTH[digit]*SECTION[k]
		var plate:=smoothstep(.74,.84,Hand.SECTIONS[k])
		for j in RING:
			var a:=(j-10)*TAU/RING
			var h:=cos(a)
			var lateral:=-sin(a)
			var depth:=h*(1.01 if h<0. else 1.)
			if h>0.:depth=lerpf(h,1.-.33*lateral*lateral,plate*smoothstep(.15,.7,h))
			points[first+k*RING+j]=.001*(path[k]+radius*(width*lateral+top*depth))
	points[first+Hand.DIGIT-1]=.001*path[-1]

static func _thumb(points:PackedVector3Array,uv:PackedVector2Array,colors:PackedColorArray,first:int)->void:
	for k in 15:
		var t:float=Hand.SECTIONS[k]
		var axis:Vector3=(THUMB[k+1]-THUMB[maxi(k-1,0)]).normalized()
		var dorsal:=Vector3(-.85,-.55,-.57).lerp(Vector3(-.15,-.31,-1),smoothstep(.25,.78,t))
		dorsal=dorsal.slide(axis).normalized()
		var width:=dorsal.cross(axis)
		var chart:Vector3=CHART[k]
		var radius:Vector2=RADII[k]
		var plate:=smoothstep(.74,.805,t)*(1.-smoothstep(.925,.976,t))
		var crease:=exp(-pow((t-.702)/.036,2.))
		for j in RING:
			var i:=first+k*RING+j
			var a:=(j-14)*TAU/RING
			var side:=sin(a)
			var h:=cos(a)
			var depth:=h*(1.06 if h<0. else 1.)
			if h>0.:
				depth=lerpf(h,1.-.30*side*side,plate*smoothstep(.2,.7,h))
				depth-=.04*crease*h
				if j==0 or j==12:depth-=.055*plate
			var goal:Vector3=THUMB[k]+width*(radius.x*side)+dorsal*(radius.y*depth)
			points[i]=points[i].lerp(.001*goal,smoothstep(.064,.35,t))
			var pixel:=Vector2(chart.x,chart.y)+Vector2(-.89,.45)*(chart.z*side)
			# Narrow each edge separately where the atlas outline turns at
			# the web and rolls over the thumbnail. Leave room for filtering.
			if side<0. and k>=2 and k<=5:
				pixel.x-=22.*side*side
			if side<0. and k>=11:pixel.y+=14.*side*side
			if side>0. and k>=8 and k<=12:pixel.x+=10.*side*side*side
			if h<0.:pixel+=Vector2(.52,.85)*(-h*100.*t)
			uv[i]=pixel/Hand.ATLAS
			var light:=.8-.13*maxf(0.,-h)-.055*crease+.2*plate*smoothstep(.46,.93,h)
			colors[i]=Color(light,light*.98,light)
	var tip:=first+Hand.DIGIT-1
	points[tip]=THUMB[-1]*.001
	uv[tip]=Vector2(CHART[-1].x,CHART[-1].y)/Hand.ATLAS

static func fit(arrays:Array)->void:
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var start:=points.size()-5*Hand.DIGIT
	if start!=921 or points[-1].distance_to(Vector3(-.0123,.08886,-.05389))>.0002:
		push_error("Unexpected study grip layout")
		return
	# Continue the wrist over the heel of the palm without doubling
	# back across the hairy forearm. Keep the dorsal face untouched.
	for i in range(520,start):
		var p:=points[i]*1000.
		if p.z>=0. or p.y>88.:continue
		var amount:=smoothstep(0.,12.,-p.z)*smoothstep(0.,19.,p.y)
		uv[i]=uv[i].lerp(Vector2(530.+4.4*p.x,1136.-4.25*p.y)/Hand.ATLAS,amount)
	# Separate the coincident UVs on the four columns inside the thumb web.
	for j in 4:
		uv[787+j]=Vector2(308.+8.*j,758.+27.*j)/Hand.ATLAS
	for digit in 5:
		var first:=start+digit*Hand.DIGIT
		if digit==4:_thumb(points,uv,colors,first)
		else:_finger(points,first,digit)
		# The rings retain their winding and share the existing web.
		var tip:=first+Hand.DIGIT-1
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
	arrays[Mesh.ARRAY_COLOR]=colors
	arrays[Mesh.ARRAY_TEX_UV]=uv
