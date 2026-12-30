# SPDX-License-Identifier: 0BSD
extends "../../tools/planting.gd"
## CC0-1.0 Hollow Yew planting design. Runtime uses the compiled sheet.
const Site=preload("site.gd")

func fan_entrance()->void:
	# Spread only the outer drifts. The nearer leaves stay beside the
	# coping, while the others follow the bank through the meadow.
	for i in places.size():
		var p:=places[i]
		var side:=signf(p.x)
		var x:=absf(p.x)
		if banks[i]!=3 or p.z<=17.22 or x>15.9:continue
		var z:=p.z
		var swell:=.5+.5*sin(.91*x-.36*z+side*1.44)
		var wave:=.5+.5*sin(1.37*z+.64*x+side*2.08)
		if x<5.55 and z>18.35:
			# Allow more space on the uphill verge, leaving the central
			# walk and the sight line between the gate lamps open.
			var t:=smoothstep(2.45,5.75,x)
			var spread:=(1.34 if side>0 else .96)*t
			x=maxf(2.42,x-.31+spread*(.64+2.55*wave)+.49*sin(.72*z+side))
			z+=.93*sin(1.24*x+side)+.45*(wave-.5)
		else:
			var f:=smoothstep(17.25,20.72,z)
			z+=f*(.81+3.1*swell)+.38*wave
			x+=.67*sin(.95*z+.7*x+1.6*side)
		places[i]=Vector3(side*maxf(2.4,x),0,maxf(17.33,z))

func _band(x:float,z:float)->int:
	# Leave the stairs, paved apron, centre walk and through gate entirely free.
	var side:=absf(x)
	if (side<2.30 and z>0) or (side<6.18 and z>0.8 and z<4.2) or (side<5.24 and z>=-8.24 and z<1.2):return 0
	if (side>12.85 and side<14.15 and z>-14.1 and z<17.15) or (side<14.15 and ((z>-14.2 and z<-12.85) or (z>15.85 and z<17.2))):return 0
	return 3 if side>14.15 or z>17.2 or z< -14.2 else 1

func _plan()->void:
	rng.seed=1862
	# Small, intermittent drifts along the actual slabs, including their
	# individual yaw, position and scale. Leave empty grave sites empty.
	for row:Dictionary in Site.asset().get_model_attachments():
		if str(row.model).get_slice("/",1) not in ["round","stele","cross"]:continue
		var side:=1.0 if rng.randf()<0.5 else -1.0
		var marker:Transform3D=row.transform
		var accent:int=[FERNS,WHITE,WHITE,VIOLET,GOLD][rng.randi_range(0,4)]
		var at:=marker*Vector3(side*.85,0,rng.randf_range(-.16,1.36))
		_drift(at.x,at.z,.30,rng.randi_range(4,8),accent,.86)
		at=marker*Vector3(-side*.65,0,-.55)
		_drift(at.x,at.z,.32,4,GRASS,.84)
	for sign_x:float in [-1.0,1.0]:
		# Sheltered side beds, lower ferns near the lanterns and deeper
		# thickets behind the mausoleum. Keep the sight line to the cross.
		for point:Vector2 in [Vector2(5.82,-.1),Vector2(5.84,-5.7),Vector2(5.72,-8.3),Vector2(12.23,-11.8),Vector2(12.35,14.95),Vector2(4.05,15.46)]:
			_plant(BUSH,sign_x*point.x,point.y,rng.randf_range(1.34,1.95))
			_drift(sign_x*point.x,point.y,.81,12,FERNS,1.16)
		for j in 17:
			var z:=rng.randf_range(-12.4,15.2)
			_drift(sign_x*12.49,z,.55,6,FERNS if j%3 else WHITE,1.07)
		for j in 6:
			_drift(sign_x*rng.randf_range(6.6,11.87),rng.randf_range(1.28,3.54),.63,9,WHITE if j%2 else GRASS,.84)
		# Irregular groups outside the walls break up the graded shoulder.
		for j in 16:
			var x:=sign_x*rng.randf_range(14.55,17.4)
			var z:=rng.randf_range(-18,17.2)
			_plant(HAZEL,x,z,rng.randf_range(1.25,2.4))
			_drift(x,z,1.13,10,FERNS,1.42)
		for j in 6:
			var x:=sign_x*rng.randf_range(3.55,14.4)
			var z:=rng.randf_range(17.82,19.92)
			_plant(BUSH,x,z,rng.randf_range(1.24,2.25))
			_drift(x,z,.92,9,WHITE if j%3==0 else FERNS,1.21)
		for j in 7:
			_drift(sign_x*rng.randf_range(2.84,4.44),rng.randf_range(19.2,26.8),.54,8,GRASS,.98)
	for j in 25:
		var x:=rng.randf_range(-15,15)
		var z:=rng.randf_range(-24.4,-15.0)
		_plant(HAZEL,x,z,rng.randf_range(1.44,2.8))
		_drift(x,z,1.44,8,FERNS,1.55)
	for j in 11:
		_drift(rng.randf_range(-7,7),rng.randf_range(-12.32,-8.74),.68,7,FERNS,1.18)
	# Staggered groups across the cut shoulders beside the gate.
	for side:float in [-1.0,1.0]:
		for i in 9:
			var x:=side*rng.randf_range(3.2,5.25)
			var z:=rng.randf_range(19.6,26.75)
			_plant(BUSH,x,z,rng.randf_range(1.05,1.75))
			_drift(x,z,.83,7,FERNS,1.06)
		for i in 6:
			var z:=rng.randf_range(2.2,14.4)
			_plant(HAZEL,side*15.25,z,1.92)
			_drift(side*15.55,z,.86,6,FERNS,1.35)
