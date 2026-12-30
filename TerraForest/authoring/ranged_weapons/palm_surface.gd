# SPDX-License-Identifier: 0BSD
# K20 static authoring only. The OBJ is welded. Each texture corner
# selects a GLB chart vertex or its recursively bisected chart edge.
extends RefCounted

const SOURCE := "res://authoring/ranged_weapons/korven_palm.obj"
const SKIN := preload("palm_skin.gdshader")
const GLB_COUNT := 3087
const WELDED := 10771
const CHART := 11070
const FACES := 21538

var guard := {"index":PackedInt32Array()}
var layout := {"digit":PackedInt32Array()}

func invalid(what:String) -> bool:
	print("PALM rejected ",what)
	return false

func install(hand) -> bool:
	var start:=Time.get_ticks_usec()
	var before:=OS.get_static_memory_usage()
	var file:=FileAccess.open(SOURCE,FileAccess.READ)
	if not file or not hand.fore_end or hand.handed>=0. or hand.layout.shaft:return invalid("wrong hand or source")
	var source:Array=hand.skin.mesh.surface_get_arrays(0)
	var cage:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var shade:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
	var tex:PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	var aux:PackedVector2Array=source[Mesh.ARRAY_TEX_UV2]
	var tint:PackedColorArray=source[Mesh.ARRAY_COLOR]
	if cage.size()!=GLB_COUNT:return invalid("GLB chart size")
	var plate:=PackedFloat32Array()
	var height:=PackedFloat32Array()
	var accessibility:=PackedFloat32Array()
	var digit:=PackedInt32Array()
	for j in GLB_COUNT:
		var packed:=aux[j]
		plate.append(float(packed.y<0.))
		digit.append(hand.layout.digit[j])
		height.append(hand.guard.bind[j].y if digit[j]<0 else 1.)
		var rgb:=Color(.85,.85,.85) if packed.x<0. else tint[j]
		var gain:=floorf(absf(packed.x))/255.
		tint[j]=Color(rgb.r*gain,rgb.g*gain,rgb.b*gain,floorf(absf(packed.y))/255.)
		aux[j]=packed.abs()-packed.abs().floor()
	var welded:=PackedVector3Array()
	var normal:=PackedVector3Array()
	var mapping:=PackedInt32Array()
	mapping.resize(CHART)
	mapping.fill(-1)
	# Ten GLB chart entries, including nail probes, have no face corners.
	# Establish *all* original bindings before validating the OBJ faces.
	var count:=0
	for j in GLB_COUNT:
		if not hand.layout.seams.has(j):
			mapping[j]=count
			count+=1
	for j in hand.layout.seams:mapping[j]=mapping[hand.layout.seams[j]]
	if count!=2926:return invalid("GLB weld count")
	var index:=PackedInt32Array()
	var vt:=0
	while not file.eof_reached():
		var line:=file.get_line()
		if line.is_empty() or line.begins_with("o "):continue
		if line.begins_with("# ") and not line.begins_with("# edge "):continue
		var row:=line.split(" ",false)
		if row.size()==3 and row[0]=="vt":
			if vt<GLB_COUNT and tex[vt].distance_to(Vector2(row[1].to_float(),row[2].to_float()))>.00001:return invalid("GLB UV mismatch")
			vt+=1
			continue
		if row.size()!=(7 if row[0]=="v" else 4):return invalid("malformed record")
		match row[0]:
			"v","vn":
				var point:=Vector3(row[1].to_float(),row[2].to_float(),row[3].to_float())
				if not point.is_finite():return invalid("nonfinite position")
				if row[0]=="v":
					var occlusion:=row[4].to_float()
					if row[4]!=row[5] or row[5]!=row[6] or not is_finite(occlusion) or occlusion<.33 or occlusion>1.:return invalid("accessibility")
					welded.append(point)
					accessibility.append(occlusion)
				elif point.is_normalized():normal.append(point)
				else:return invalid("normal length")
			"#":
				var a:=row[2].to_int()-1
				var b:=row[3].to_int()-1
				if a<0 or b<0 or a>=b or b>=tex.size() or tex.size()>=CHART:return invalid("invalid edge parents")
				tex.append(tex[a].lerp(tex[b],.5))
				aux.append(aux[a].lerp(aux[b],.5))
				tint.append(tint[a].lerp(tint[b],.5))
				plate.append(.5*(plate[a]+plate[b]))
				digit.append(mini(digit[a],digit[b]))
				height.append(.5*(height[a]+height[b]))
				cage.append(cage[a].lerp(cage[b],.5))
				shade.append(shade[a].lerp(shade[b],.5).normalized())
			"f":
				for k in range(1,4):
					var key:=row[k].split("/")
					if key.size()!=3 or key[0]!=key[2]:return invalid("corner syntax")
					var w:=key[0].to_int()-1
					var id:=key[1].to_int()-1
					if w<0 or w>=WELDED or id<0 or id>=CHART:return invalid("corner bounds")
					if mapping[id]!=-1 and mapping[id]!=w:return invalid("inconsistent chart seam")
					mapping[id]=w
					index.append(id)
			_:return invalid("unknown OBJ record")
	file.close()
	if vt!=CHART or tex.size()!=CHART or welded.size()!=WELDED or normal.size()!=WELDED:return invalid("incomplete vertex data")
	if index.size()!=3*FACES or mapping.has(-1):return invalid("incomplete face data")
	var points:=PackedVector3Array()
	var normals:=PackedVector3Array()
	var peak:=0.
	for j in CHART:
		var delta:=cage[j].distance_to(welded[mapping[j]])
		if delta>.025:return invalid("excess displacement")
		if j<GLB_COUNT:
			if digit[j] in [0,1,2,3] or (digit[j]<0 and hand.guard.bind[j].y<=0.) or plate[j]>0.:
				if delta>.00001:return invalid("anchor movement")
			if hand.layout.seams.has(j) and mapping[j]!=mapping[hand.layout.seams[j]]:return invalid("chart split")
		points.append(cage[j] if delta<.0000001 else welded[mapping[j]])
		var axis:=normal[mapping[j]]
		if delta<.0000001:
			var wrist:=smoothstep(-.014,-.003,height[j])*(1.-smoothstep(.008,.017,height[j]))
			axis=shade[j].lerp(axis,wrist).normalized()
		normals.append(axis)
		var gain:=accessibility[mapping[j]]
		tint[j]*=Color(gain,gain,gain,1.)
		peak=maxf(peak,delta)
	var low:=1.
	for k in range(0,index.size(),3):
		var a:=index[k]
		var b:=index[k+1]
		var c:=index[k+2]
		var first:=(cage[b]-cage[a]).cross(cage[c]-cage[a])
		var last:=(points[b]-points[a]).cross(points[c]-points[a])
		if last.length_squared()<1.e-22 or first.dot(last)<=0.:return invalid("folded or collapsed triangle")
		low=minf(low,first.normalized().dot(last.normalized()))
	index.reverse()
	guard.index=index
	layout.digit=digit
	var arrays:=[]
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=points
	arrays[Mesh.ARRAY_NORMAL]=normals
	arrays[Mesh.ARRAY_INDEX]=index
	arrays[Mesh.ARRAY_TEX_UV]=tex
	arrays[Mesh.ARRAY_TEX_UV2]=aux
	arrays[Mesh.ARRAY_COLOR]=tint
	arrays[Mesh.ARRAY_CUSTOM0]=plate
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{},Mesh.ARRAY_CUSTOM_R_FLOAT<<Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
	var material:=ShaderMaterial.new()
	material.shader=SKIN
	for param in ["cloth_or_skin","palm"]:
		material.set_shader_parameter(param,hand.frozen.get_shader_parameter(param))
	hand.skin.mesh=mesh
	hand.skin.material_override=material
	if mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]!=points:return invalid("mesh upload")
	print("PALM vertices=",points.size()," welded=",welded.size()," faces=",index.size()/3,
		" peak_mm=",peak*1000.," min_face_dot=",low," install_us=",Time.get_ticks_usec()-start,
		" working_bytes=",OS.get_static_memory_usage()-before)
	return true
