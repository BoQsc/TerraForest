# SPDX-License-Identifier: 0BSD
extends RefCounted
## Deterministic local planting sheet for a Place. Subclass in its own folder.
## Override _plan and optionally _band to keep paths and masonry clear.
const FERNS=1
const GRASS=2
const WHITE=3
const GOLD=4
const VIOLET=5
const BUSH=6
const HAZEL=8
var places:=PackedVector3Array()
var banks:=PackedByteArray()
var kinds:=PackedInt32Array()
var sizes:=PackedFloat32Array()
var rotations:=PackedFloat32Array()
var rng:=RandomNumberGenerator.new()

func bake(verge:bool=false)->Resource:
	# Editor previews can bake several variants from one instance.
	places=PackedVector3Array()
	banks=PackedByteArray()
	kinds=PackedInt32Array()
	sizes=PackedFloat32Array()
	rotations=PackedFloat32Array()
	_plan()
	if verge:fan_entrance()
	var sheet:=Resource.new()
	sheet.set_meta("schema",1)
	sheet.set_meta("license","CC0-1.0")
	sheet.set_meta("positions",places)
	sheet.set_meta("radius",banks)
	sheet.set_meta("species",kinds)
	sheet.set_meta("size",sizes)
	sheet.set_meta("yaw",rotations)
	return sheet

func _plan()->void:
	pass

func fan_entrance()->void:
	pass

func _band(_x:float,_z:float)->int:
	return 1

func _plant(kind:int,x:float,z:float,height:float)->void:
	var radius:=_band(x,z)
	if radius==0:return
	places.append(Vector3(x,0,z))
	banks.append(radius)
	kinds.append(kind)
	sizes.append(height)
	rotations.append(rng.randf()*TAU)

func _drift(x:float,z:float,radius:float,count:int,accent:int,size:float)->void:
	for i in count:
		var offset:=Vector2.from_angle(rng.randf()*TAU)*radius*sqrt(rng.randf())
		var kind:=accent if i%3==0 else GRASS
		_plant(kind,x+offset.x,z+offset.y,size*rng.randf_range(0.61,1.16))
