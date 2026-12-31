# SPDX-License-Identifier: 0BSD
# A stable socket cannot guarantee a good fit. Report fingers and palms
# crossed by visible item triangles. Do not waive inherited prop conflicts.
extends RefCounted
const C=preload("controller.gd")
const H=preload("holds.gd")
const Separate=preload("../hand_rig/finger_clearance.gd")
const Guard=preload("../hand_rig/pose_guard.gd")
var file:FileAccess
var geometry:={}
var failures:=0
var rows:=0

func setup(directory:String)->void:
	file=FileAccess.open(directory.path_join("contact.csv"),FileAccess.WRITE)
	file.store_csv_line(["item","phase","side","hand","crossing_groups","inherited_hand_guard"])

func mesh_for(reader,name:String)->Array:
	if geometry.has(name):return geometry[name]
	var sections:=[]
	for src in reader.performance.props[name]:
		var points:PackedVector3Array=reader.bytes(src.v).to_vector3_array()
		var index:=PackedInt32Array()
		if src.has("i"):index=reader.bytes(src.i).to_int32_array()
		else:
			index.resize(points.size())
			for i in points.size():index[i]=i
		sections.append([points,index])
	geometry[name]=sections
	return sections

func hits(sections:Array,arm:Dictionary,mount:Transform3D)->String:
	var guard:Guard=arm.shape.guard
	var local:Transform3D=arm.wrist.affine_inverse()
	var hand:PackedVector3Array=Guard.MM*(local*C.surface(arm))
	var groups:=guard.palm+guard.patches
	var bounds:Array[AABB]=[]
	for ids in groups:bounds.append(Guard.bounds(hand,ids))
	var reach:=Guard.bounds(hand,guard.index)
	var hit:={}
	for section in sections:
		var obj:PackedVector3Array=Guard.MM*local*mount*section[0]
		var all:=hand+obj
		var ix:PackedInt32Array=section[1]
		var subsets:Array[PackedInt32Array]=[]
		for g in groups.size():subsets.append(PackedInt32Array())
		for j in range(0,ix.size(),3):
			var a:=obj[ix[j]]
			var b:=obj[ix[j+1]]
			var c:=obj[ix[j+2]]
			var box:=AABB(a,Vector3.ZERO).expand(b).expand(c).grow(.001)
			if not reach.intersects(box):continue
			for i in groups.size():
				if not bounds[i].intersects(box):continue
				for e in 3:subsets[i].append(ix[j+e]+hand.size())
		for i in groups.size():
			if subsets[i].is_empty():continue
			var label:String="Palm or cuff" if i<guard.palm.size() else H.R.Hand.DIGITS[guard.owner[i-guard.palm.size()]]
			if hit.has(label):continue
			if Separate.crosses(all,groups[i],subsets[i]) or Separate.crosses(all,subsets[i],groups[i]):hit[label]=true
	return " + ".join(hit.keys())

func inspect(holds:H,f:Dictionary,id:int,k:int)->void:
	var m:Dictionary=holds.props[id]
	var sections:=mesh_for(holds.player.rig.reader,m.name)
	for side in 2:
		var description:=hits(sections,f.arms[side],f.mount)
		if description:failures+=1
		rows+=1
		file.store_csv_line(PackedStringArray([H.NAMES[id],H.TITLES[id][k],H.R.SOCKET[side],
			m.shape if side or id<3 else "Relaxed",description,f.arms[side].shape.get("source_note","")]))
