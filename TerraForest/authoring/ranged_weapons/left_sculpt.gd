# SPDX-License-Identifier: 0BSD
# Static, editable left-hand surface. Read the positions directly so the
# OBJ importer cannot split the fitted atlas or reorder its vertex IDs.
extends RefCounted

const SOURCE="res://authoring/ranged_weapons/korven_left.obj"

static func build(hand,control:PackedVector3Array)->PackedVector3Array:
	var empty:=PackedVector3Array()
	var file:=FileAccess.open(SOURCE,FileAccess.READ)
	if not file or not hand.fore_end or hand.handed>=0. or hand.layout.shaft:return empty
	var layout=hand.layout
	var index:PackedInt32Array=hand.guard.index
	var bind:PackedVector3Array=hand.guard.bind
	var arrays:Array=hand.skin.mesh.surface_get_arrays(0)
	if control!=arrays[Mesh.ARRAY_VERTEX] or control.size()!=bind.size():return empty
	var verts:=PackedInt32Array()
	for i in control.size():
		if not layout.seams.has(i):verts.append(i)
	var p:=control.duplicate()
	var count:=0
	var face:=0
	var moved:=PackedInt32Array([0,0,0,0,0,0])
	var peak:=PackedFloat32Array([0,0,0,0,0,0])
	while not file.eof_reached():
		var line:=file.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#") or line.begins_with("o "):continue
		var row:=line.split(" ",false)
		if row.size()!=4:return empty
		if row[0]=="v":
			if count>=verts.size():return empty
			var i:=verts[count]
			count+=1
			var next:=Vector3(row[1].to_float(),row[2].to_float(),row[3].to_float())
			var delta:=control[i].distance_to(next)*1000.
			if not next.is_finite() or delta>32.:return empty
			var section:int=1+layout.digit[i]
			if section==0 and bind[i].y<=0.:
				# Pin the forearm to the original packet, even at float precision.
				if delta>.01:
					print("SCULPT forearm mismatch mm=",delta," vertex=",i)
					return empty
				continue
			p[i]=next
			if delta>.05:moved[section]+=1
			peak[section]=maxf(peak[section],delta)
		elif row[0]=="f":
			# The fitted left chart mirrors the right index buffer in reverse
			# order. Compare all three corners, including welded nail copies.
			for j in range(1,4):
				var id:=row[j].to_int()-1
				if id<0 or id>=verts.size() or face>=index.size():return empty
				var chart_id:=index[index.size()-1-face]
				if verts[id]!=layout.seams.get(chart_id,chart_id):
					print("SCULPT topology differs at corner ",face)
					return empty
				face+=1
		else:return empty
	file.close()
	if count!=verts.size() or face!=index.size() or moved.has(0):return empty
	var normal:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var sum:=PackedVector3Array()
	sum.resize(p.size())
	var low:=1.
	for j in range(0,index.size(),3):
		var a:int=layout.seams.get(index[j],index[j])
		var b:int=layout.seams.get(index[j+1],index[j+1])
		var c:int=layout.seams.get(index[j+2],index[j+2])
		var before:=(control[c]-control[a]).cross(control[b]-control[a])
		var after:=(p[c]-p[a]).cross(p[b]-p[a])
		if after.length_squared()<1.e-22 or before.dot(after)<=0.:
			print("SCULPT reversed or collapsed face ",j/3)
			return empty
		low=minf(low,before.normalized().dot(after.normalized()))
		# Angle weighting prevents the dense index and the tiny nail
		# triangles from producing a seam in the smooth skin normals.
		var unit_normal:=after.normalized()
		sum[a]+=unit_normal*(p[b]-p[a]).angle_to(p[c]-p[a])
		sum[b]+=unit_normal*(p[c]-p[b]).angle_to(p[a]-p[b])
		sum[c]+=unit_normal*(p[a]-p[c]).angle_to(p[b]-p[c])
	for i in verts:
		if layout.digit[i]<0 and bind[i].y<=0.:continue
		var axis:=sum[i].normalized()
		if not axis.is_normalized():return empty
		var w:=1. if layout.digit[i]>=0 else smoothstep(0.,.013,bind[i].y)
		normal[i]=normal[i].lerp(axis,w).normalized()
	for i in layout.seams:
		p[i]=p[layout.seams[i]]
		normal[i]=normal[layout.seams[i]]
	arrays[Mesh.ARRAY_VERTEX]=p
	arrays[Mesh.ARRAY_NORMAL]=normal
	if not layout.sealed(arrays):return empty
	var result:=ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	result.surface_set_material(0,hand.source.surface_get_material(0))
	hand.skin.mesh=result
	print("SCULPT left vertices=",count," faces=",face/3," moved=",moved," peak_mm=",peak," min_face_dot=",low)
	return p
