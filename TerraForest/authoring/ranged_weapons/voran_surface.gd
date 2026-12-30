# SPDX-License-Identifier: 0BSD
# The OBJ is welded in wrist space. Retain the UV, signed nail tags,
# vertex colours and complete split triangle chart of the original hand.
extends RefCounted

const DIR:="res://authoring/ranged_weapons/"
const SKIN:=preload("voran_skin.gdshader")
const FIRST_FIT:="a00aa15c649a2e0075fb04627d4945d78475ffbfbd3a51f2058aeb2db815c3cf"
const WEB_FIT:="f83d38bb67c654f83518510d727a0e13a3bc2806a3fcdb8408a654cc129769b5"

static func install(hand,side:int,control:String="") -> bool:
	var path:=DIR+("voran_right_fit.obj" if side else "voran_left_fit.obj")
	var source_hash:=""
	if control:
		source_hash=FileAccess.get_sha256(control)
		if side!=1 or source_hash not in [FIRST_FIT,WEB_FIT]:return false
		path=control
	var file:=FileAccess.open(path,FileAccess.READ)
	if not file or hand.layout.shaft or (hand.handed>0.)!=(side==1):return false
	var src:Array=hand.skin.mesh.surface_get_arrays(0)
	var before:PackedVector3Array=src[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=src[Mesh.ARRAY_INDEX]
	if before.size()!=3087 or ids.size()!=17544:return false
	var lookup:=PackedInt32Array()
	var count:=0
	for i in before.size():
		lookup.append(-1 if hand.layout.seams.has(i) else count)
		if lookup[i]>=0:count+=1
	if count!=2926:return false
	for i in hand.layout.seams:lookup[i]=lookup[hand.layout.seams[i]]
	var p:=PackedVector3Array()
	var n:=PackedVector3Array()
	var ao:=PackedFloat32Array()
	var web:=PackedVector2Array()
	var chart:=PackedInt32Array()
	chart.resize(count)
	chart.fill(-1)
	var use_chart:=side==1 and control.is_empty()
	var corners:=0
	var guide_hash:=FileAccess.get_sha256(DIR+"voran_guide.obj")
	var provenance:=false
	while not file.eof_reached():
		var line:=file.get_line()
		if line=="# voran_guide.obj "+guide_hash:provenance=true
		if line.is_empty() or line.begins_with("#") or line.begins_with("o "):continue
		var s:=line.split(" ",false)
		if s[0]=="vt":
			if not use_chart or s.size()!=3:return false
			var q:=Vector2(s[1].to_float(),s[2].to_float())
			if not q.is_finite():return false
			web.append(q)
			continue
		if s.size()!=(7 if s[0]=="v" else 4):return false
		if s[0]=="f":
			for j in 3:
				var k:=s[j+1].split("/")
				var face:=corners/3
				var entry:=face*3+2-j if side else ids.size()-3-face*3+2-j
				if k.size()!=3 or k[0]!=k[2] or entry<0 or entry>=ids.size() or k[0].to_int()-1!=lookup[ids[entry]]:
					print("VORAN chart mismatch ",side," face=",face," entry=",entry)
					return false
				if use_chart:
					var vertex:=lookup[ids[entry]]
					var patch:=k[1].to_int()-1
					if patch<0 or patch>=web.size() or (chart[vertex]>=0 and chart[vertex]!=patch):return false
					chart[vertex]=patch
				elif not k[1].is_empty():return false
				corners+=1
			continue
		var v:=Vector3(s[1].to_float(),s[2].to_float(),s[3].to_float())
		if not v.is_finite():return false
		if s[0]=="v":
			var gain:=s[4].to_float()
			if gain<.29 or gain>1. or not is_finite(gain) or s[4]!=s[5] or s[5]!=s[6]:return false
			ao.append(gain)
			p.append(v)
		elif s[0]=="vn" and v.is_normalized():n.append(v)
		else:return false
	if not provenance or p.size()!=count or n.size()!=count or corners!=ids.size():return false
	var shape:=PackedVector3Array()
	var normal:=PackedVector3Array()
	var material_points:=PackedFloat32Array()
	var web_uv:=PackedFloat32Array()
	var change:=0.
	for j in before.size():
		var i:=lookup[j]
		shape.append(p[i])
		normal.append(n[i])
		if use_chart:
			if chart[i]<0:return false
			var uv:=web[chart[i]]
			web_uv.append(uv.x)
			web_uv.append(uv.y)
		var bind:Vector3=hand.guard.bind[j]*1000.
		material_points.append(bind.x*hand.handed)
		material_points.append(bind.y)
		material_points.append(bind.z)
		material_points.append(-ao[i] if hand.layout.digit[j]==4 else ao[i])
		var delta:=before[j].distance_to(p[i])
		change=maxf(change,delta)
		if hand.layout.digit[j] in [1,2,3] and delta>.000002:
			if not side or hand.layout.digit[j]!=1 or hand.layout.row[j]>1 or delta>.002:return false
	if change>.032:return false
	src[Mesh.ARRAY_VERTEX]=shape
	src[Mesh.ARRAY_NORMAL]=normal
	src[Mesh.ARRAY_CUSTOM0]=material_points
	if not hand.layout.sealed(src):return false
	var mesh:=ArrayMesh.new()
	var flags:=Mesh.ARRAY_CUSTOM_RGBA_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
	if use_chart:
		src[Mesh.ARRAY_CUSTOM1]=web_uv
		flags|=Mesh.ARRAY_CUSTOM_RG_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,src,[],{},flags)
	mesh.surface_set_material(0,hand.source.surface_get_material(0))
	hand.skin.mesh=mesh
	var mat:=ShaderMaterial.new()
	mat.shader=SKIN
	for slot in ["cloth_or_skin","palm"]:
		mat.set_shader_parameter(slot,hand.frozen.get_shader_parameter(slot))
	mat.set_shader_parameter("primary",side==1)
	mat.set_shader_parameter("web_finish",side==1 and source_hash!=FIRST_FIT)
	mat.set_shader_parameter("knuckle_finish",side==1 and control.is_empty())
	# A spatial mat4 must stay a Projection during PackedScene serialization.
	mat.set_shader_parameter("fitted_frame",Projection(hand.transform))
	hand.skin.material_override=mat
	print("VORAN installed side=",side," welded=",count," corners=",corners," max_mm=",change*1000.)
	return mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]==shape
