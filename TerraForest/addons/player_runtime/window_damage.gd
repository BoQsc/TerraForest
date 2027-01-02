# SPDX-License-Identifier: 0BSD
extends RefCounted
## Glazing damage belongs to the existing native window placement.
const Surface = preload("bullet_surface.gd")
const KEY = preload("res://addons/structures/window_catalog.gd").KEY
const CASEMENT := "packs/woodcraft/casement/v1"
const CASEMENT_Z := -.078
const CRACKED := 1
const BROKEN := 2
const LIMIT := 4096
# NativeStaticBatch permits at most 32 hidden placements at once.
const VISIBLE_LIMIT := 32
const RECORD := 17
const PAGE_BYTES := 224*RECORD # Allow for the envelope in the 4 KiB control limit.
var pending := PackedByteArray()
var newer := {}
const GLASS := Rect2(-.9,.1,1.8,1.8)
var batch: Node3D
var casements: Node3D
var casement_frame: ArrayMesh
var records := {}
var visuals := {}
var frame: ArrayMesh
var lines: StandardMaterial3D
var pattern: ImmediateMesh
var shared_cracks:=true
const CLIP_PATTERN:="""
shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;
instance uniform vec4 fracture;
instance uniform vec4 pane = vec4(-.9,.1,.9,1.9);
void vertex() {
	vec2 p = VERTEX.xy - vec2(0.,1.);
	vec2 point = mat2(fracture.zw,vec2(-fracture.w,fracture.z))*p + fracture.xy;
	VERTEX.xy = clamp(point,pane.xy,pane.zw);
	VERTEX.z = dot(MODELVIEW_MATRIX[2].xyz,MODELVIEW_MATRIX[3].xyz) < 0. ? .014 : -.014;
}
void fragment() {
	ALBEDO = COLOR.rgb;
	ALPHA = 1.;
}
"""
var focus := Vector3.INF

func attach(collection: Node3D, divided: Node3D = null) -> void:
	batch = collection
	casements = divided
	if batch != null: batch.changed.connect(refresh)
	if casements != null: casements.changed.connect(refresh)

static func supports(asset: Variant) -> bool:
	return asset==KEY or asset==CASEMENT

# Each native batch numbers placements independently, starting at one.
# Reserve negative snapshot keys for casements. Existing window saves and
# the positive placement IDs in scene queries and impact messages stay intact.
static func record_id(target: Dictionary) -> int:
	var id:int=target.get("id",0)
	if id<=0:return 0
	return -id if target.get("asset")==CASEMENT else id

func _owner(id:int) -> Node3D:
	return casements if id<0 else batch

# Openings between the stiles, muntins and rails in woodcraft/author.gd.
static func _light(at:Vector2) -> Rect2:
	var left:=.045 if absf(at.x)<.46 else .476
	var right:=.444 if absf(at.x)<.46 else .875
	var bottom:=.1225 if at.y<.693 else (.7085 if at.y<1.307 else 1.3225)
	var top:=.6775 if at.y<.693 else (1.2915 if at.y<1.307 else 1.8775)
	return Rect2(left if at.x>0 else -right,bottom,right-left,top-bottom)

func stage(id: int) -> int:
	return records[id].stage if records.has(id) else 0

# Test both faces of the actual wooden surround, including the centre bar.
# A grazing shot must not be able to skip a stile via the proxy's broad face.
func contact(target: Dictionary, direction: Vector3, allow_damage: bool = true) -> bool:
	var id := record_id(target)
	if not allow_damage and stage(id)!=BROKEN: return false
	var owner:=_owner(id)
	if id==0 or owner==null or owner.is_removal_protected(absi(id)): return false
	var pose := Surface.pose(owner,absi(id))
	if not pose.origin.is_finite(): return false
	var inverse := pose.affine_inverse()
	var start: Vector3 = inverse * target.position
	var ray := inverse.basis * direction
	var depth:=CASEMENT_Z if id<0 else 0.
	if absf(ray.z)<.001 or absf(start.z-depth)<.098 or (start.z-depth)*ray.z>=0: return false
	var mid := start + ray*((depth-start.z)/ray.z)
	var span := (ray*(.1/ray.z)).abs()
	var at:=Vector2(mid.x,mid.y)
	if id<0:
		var light:=_light(at)
		# The glass sits behind the bars. Both ends of the ray segment
		# through the woodwork must be in the same opening.
		var front:=mid+ray*((.043-depth)/ray.z)
		var handle:=mid+ray*((.078-depth)/ray.z)
		if not light.has_point(at) or not light.has_point(Vector2(front.x,front.y)):return false
		if absf(handle.x-.048)<.073 and absf(handle.y-1)<.017:return false
	elif absf(mid.x)+span.x>=.9 or absf(mid.y-1.0)+span.y>=.9 or absf(mid.x)-span.x<=.035:
		# The flat outer surround is flush with the collider. The central
		# rail is recessed by 2 cm on each side (tools/bake_window.gd).
		# Keep projection for corners, steep angles and scaled-down trim.
		var rail:=start+ray*((signf(start.z)*.08-start.z)/ray.z)
		if absf(start.z)>.099 and minf(pose.basis.x.length(),pose.basis.y.length())>=.98:
			if absf(rail.x)<=.012 and absf(rail.y-1)<.87:
				target.position=pose*rail
				target.flat_frame=true
			elif (absf(start.x)>.926 or absf(start.y-1)>.926) and absf(start.x)<.974 and absf(start.y-1)<.974:
				target.flat_frame=true
		return false
	if stage(id)==BROKEN:
		target.open = true
		return true
	if not records.has(id) and records.size()>=LIMIT: return false
	var next := stage(id)+1
	if not apply(id,next,at): return false
	target.position = pose * (mid + Vector3.BACK*signf(start.z-depth)*(.008 if id<0 else .0125))
	target.glass = at
	target.stage = next
	return true

static func valid(id: int, state: int, at: Vector2) -> bool:
	if state not in [CRACKED,BROKEN] or not at.is_finite():return false
	if id<0:return id>=-9223372036854775807 and _light(at).has_point(at)
	return id>0 and GLASS.has_point(at) and absf(at.x)>.035

func apply(id: int, state: int, at: Vector2) -> bool:
	if not valid(id,state,at) or stage(id)>=state or (not records.has(id) and records.size()>=LIMIT): return false
	var owner:=_owner(id)
	if owner==null or owner.is_removal_protected(absi(id)): return false
	records[id] = {"stage":state,"at":at}
	if not pending.is_empty():newer[id]=records[id]
	if records.size()>VISIBLE_LIMIT: refresh()
	else: _sync(id)
	return true

func _retire(id: int) -> void:
	if not visuals.has(id): return
	var node: MeshInstance3D = visuals[id]
	if is_instance_valid(node):
		node.hide()
		node.queue_free()
	visuals.erase(id)
	var owner:=_owner(id)
	if is_instance_valid(owner) and owner.is_instance_visual_hidden(absi(id)):owner.set_instance_visual_hidden(absi(id),false)

func update_focus(point: Vector3) -> void:
	if records.size()>VISIBLE_LIMIT and focus.distance_squared_to(point)>64:
		focus=point
		refresh()

func refresh() -> void:
	if records.is_empty(): return
	if records.size()<=VISIBLE_LIMIT:
		for id: int in records.keys(): _sync(id)
		return
	# Prioritize nearby windows without discarding the rest of the save.
	if not focus.is_finite():
		var source:=batch if is_instance_valid(batch) else casements
		if not is_instance_valid(source):return
		var camera := source.get_viewport().get_camera_3d()
		focus=camera.global_position if camera else Vector3.ZERO
	var distances := {}
	for id: int in records.keys():
		var owner:=_owner(id)
		if not is_instance_valid(owner):continue
		var origin := Surface.pose(owner,absi(id)).origin
		if origin.is_finite(): distances[id]=origin.distance_squared_to(focus)
		elif not owner.is_instance_paged_out(absi(id)): records.erase(id)
	var nearest := distances.keys()
	nearest.sort_custom(func(a,b): return distances[a]<distances[b])
	nearest.resize(mini(nearest.size(),VISIBLE_LIMIT))
	for id: int in visuals.keys():
		if id not in nearest: _retire(id)
	for id: int in nearest: _sync(id)

func _sync(id: int) -> void:
	var owner:=_owner(id)
	if not is_instance_valid(owner): return
	var pose := Surface.pose(owner,absi(id))
	if not pose.origin.is_finite():
		_retire(id)
		if not owner.is_instance_paged_out(absi(id)): records.erase(id)
		return
	var broken := stage(id)==BROKEN
	if broken and not owner.set_instance_visual_hidden(absi(id),true): return
	if id<0 and not broken:pose=pose.translated_local(Vector3(0,0,CASEMENT_Z))
	# A live break only changes the existing crack overlay into woodwork.
	# Do not leave a second instance queued for deletion on the impact frame.
	var node: MeshInstance3D = visuals.get(id)
	if node==null or (broken and node.mesh!=(casement_frame if id<0 else frame)):
		var fresh := node==null
		if fresh: node = MeshInstance3D.new()
		if broken:
			# The casement's first surface is glass. Keep all the timber,
			# iron and brass, including the handle and the internal bars.
			if id<0 and casement_frame==null:
				var sash:Mesh=load("res://addons/structures/packs/woodcraft/models/casement.tres")
				casement_frame=ArrayMesh.new()
				for i in range(1,sash.get_surface_count()):
					casement_frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,sash.surface_get_arrays(i))
					casement_frame.surface_set_material(i-1,sash.surface_get_material(i))
			elif id>0 and frame==null:
				var mesh: Mesh = load("res://addons/structures/prefabs/window_model.tres")
				frame = ArrayMesh.new()
				frame.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,mesh.surface_get_arrays(0))
				frame.surface_set_material(0,mesh.surface_get_material(0))
			if not fresh:
				node.custom_aabb=AABB()
				node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			node.mesh = casement_frame if id<0 else frame
		else:
			if shared_cracks:
				prepare_pattern()
				var at:Vector2=records[id].at
				var angle:=float(id%4096-1)*2.39996323
				node.mesh=pattern
				node.custom_aabb=AABB(Vector3(-.9,.1,-.015),Vector3(1.8,1.8,.03))
				node.set_instance_shader_parameter("fracture",Vector4(at.x,at.y,cos(angle),sin(angle)))
				if id<0:
					var light:=_light(at)
					node.set_instance_shader_parameter("pane",Vector4(light.position.x,light.position.y,light.end.x,light.end.y))
			else:
				node.mesh = _fracture(records[id].at, id)
			node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		node.visibility_range_end = 384 if broken else 96
		if fresh:
			owner.add_child(node)
			visuals[id] = node
	node.global_transform = pose

# Build the radial fan once. Rotate at each hit, clipping at the pane in the
# shader so a hit at the very edge still has the same fracture width.
func prepare_pattern() -> void:
	if not shared_cracks or pattern!=null:return
	var effect:=ShaderMaterial.new()
	effect.shader=Shader.new()
	effect.shader.code=CLIP_PATTERN
	# Draw after the transparent glass without submitting a duplicate depth
	# pass. The opaque timber still occludes the parts behind the rail.
	effect.render_priority=1
	pattern=_fracture(Vector2(0,1),1,effect)

# The local seed never advances weapon spread.
func _fracture(at: Vector2, id: int, effect:Material=null) -> ImmediateMesh:
	if effect==null and lines==null:
		lines = StandardMaterial3D.new()
		lines.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lines.vertex_color_use_as_albedo = true
		lines.cull_mode = BaseMaterial3D.CULL_DISABLED
	var result := ImmediateMesh.new()
	result.surface_begin(Mesh.PRIMITIVE_TRIANGLES,effect if effect!=null else lines)
	var bounds:=_light(at) if id<0 else GLASS
	var rng := RandomNumberGenerator.new()
	rng.seed = id
	var previous: Array[Vector2] = []
	for i in 13:
		var angle := (i+rng.randf_range(-.24,.24))*TAU/13
		var point := at
		for j in 6:
			var step := Vector2.from_angle(angle+rng.randf_range(-.32,.32))
			var tip := point+step*rng.randf_range(.017,.029)*(1+j*1.25)
			if not bounds.has_point(tip): break
			_line(result,point,tip,.004/(1+j*.35))
			if previous.size()>j and (j==0 or (j<4 and rng.randf()<.42)):
				_line(result,previous[j],tip,.0015)
			if previous.size()<=j: previous.append(tip)
			else: previous[j]=tip
			point=tip
	result.surface_end()
	return result

func _line(mesh: ImmediateMesh, a: Vector2, b: Vector2, width: float) -> void:
	var side := (b-a).orthogonal().normalized()*width
	# The shared material moves a single fan to the face toward the camera.
	for sign_z: int in ([1] if shared_cracks else [-1,1]):
		for sign_edge: int in [-1,1]:
			mesh.surface_set_color(Color("dcfbff") if sign_edge>0 else Color("273f4a"))
			var c := a+side*sign_edge
			var d := b+side*sign_edge
			for p: Vector2 in [a,b,c,b,d,c]:
				mesh.surface_add_vertex(Vector3(p.x,p.y,.014*sign_z))

func capture_snapshot() -> PackedByteArray:
	var bytes := PackedByteArray()
	bytes.resize(records.size()*RECORD)
	var offset := 0
	for id: int in records:
		bytes.encode_s64(offset,id)
		bytes[offset+8] = stage(id)
		bytes.encode_float(offset+9,records[id].at.x)
		bytes.encode_float(offset+13,records[id].at.y)
		offset+=RECORD
	return bytes

func validate_snapshot(bytes: PackedByteArray) -> bool:
	if bytes.size()%RECORD!=0 or bytes.size()>LIMIT*RECORD: return false
	var seen := {}
	for offset in range(0,bytes.size(),RECORD):
		var id := bytes.decode_s64(offset)
		var point := Vector2(bytes.decode_float(offset+9),bytes.decode_float(offset+13))
		if seen.has(id) or not valid(id,bytes[offset+8],point): return false
		seen[id]=true
	return true

func cancel_replay() -> void:
	pending.clear()
	newer.clear()

func receive_page(offset:int, last:bool, part:PackedByteArray) -> bool:
	if offset==0:cancel_replay()
	if offset!=pending.size() or part.size()>PAGE_BYTES or offset+part.size()>LIMIT*RECORD: return false
	if part.size()%RECORD!=0 or (not last and part.size()!=PAGE_BYTES):return false
	pending.append_array(part)
	if not last:return true
	# Live changes that arrived after the first page take precedence. Commit
	# only after the complete byte sequence passes the save validator.
	var bytes:=pending
	var live:=newer
	pending=PackedByteArray()
	newer={}
	return _restore(bytes,live)

func restore_snapshot(bytes: PackedByteArray) -> bool:
	cancel_replay()
	return _restore(bytes,{})

func _restore(bytes:PackedByteArray, live:Dictionary) -> bool:
	if not validate_snapshot(bytes): return false
	for id: int in visuals.keys(): _retire(id)
	focus=Vector3.INF
	records.clear()
	for offset in range(0,bytes.size(),RECORD):
		var point := Vector2(bytes.decode_float(offset+9),bytes.decode_float(offset+13))
		records[bytes.decode_s64(offset)]={"stage":bytes[offset+8],"at":point}
	for id:int in live:
		if stage(id)<live[id].stage and (records.has(id) or records.size()<LIMIT):records[id]=live[id]
	refresh()
	return true
