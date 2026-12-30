# SPDX-License-Identifier: 0BSD
extends "../tools/planting.gd"
## Offline woodland edges. All offsets are metres in the same frame as the prefab.
## The native scatterer owns every live contact, mask and foliage batch.
var clearings:Array[Rect2]=[]
var canopy_gaps:Array[Rect2]=[]

func keep_open(x0:float,z0:float,x1:float,z1:float,shrubs_only:bool=false)->void:
	assert(x0<x1 and z0<z1)
	var area:=Rect2(x0,z0,x1-x0,z1-z0)
	if shrubs_only:canopy_gaps.append(area)
	else:clearings.append(area)

func _band(x:float,z:float)->int:
	for area in clearings:
		if area.has_point(Vector2(x,z)):return 0
	return 3

func _shrub(x:float,z:float,height:float)->void:
	for area in canopy_gaps:
		if area.has_point(Vector2(x,z)):return
	# Keep woody branches back from working space even when a root fits.
	for area in clearings:
		if area.grow(.34*height).has_point(Vector2(x,z)):return
	_plant(HAZEL if height>1.8 else BUSH,x,z,height)

func copse(x:float,z:float,radius:float,stems:int,height:float)->void:
	# A broken silhouette with a denser core and a lower fern skirt.
	for i in stems:
		var r:=sqrt(rng.randf()) if i else 0.0
		var point:=Vector2(x,z)+Vector2.from_angle(2.4*i+rng.randf_range(-.7,.7))*radius*r
		_shrub(point.x,point.y,height*(1.0-.45*r)*rng.randf_range(.8,1.08))
		_drift(point.x,point.y,rng.randf_range(.8,1.65),6,FERNS,rng.randf_range(1.0,1.6))
	_drift(x,z,radius+1.1,10,FERNS,1.46)

func seam(a:Vector2,b:Vector2,width:float,groups:int,height:float)->void:
	# Short patches parallel to a wall, verge or fence. Split a seam at
	# doors. The clearing mask still applies to every individual plant.
	var normal:=(b-a).orthogonal().normalized()
	for i in groups:
		var p:=a.lerp(b,(i+rng.randf())/groups)+normal*rng.randf_range(-width,width)
		var accent:=FERNS if i%4 else GRASS
		_drift(p.x,p.y,rng.randf_range(.42,1.16),6,accent,height*rng.randf_range(.75,1.25))
