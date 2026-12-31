# SPDX-License-Identifier: 0BSD
# One skinned performer. The motor supplies contacts and movement. First
# person retains the existing foreground correction and camera space arms.
extends "human.gd"

const Figure = preload("../mannequin.gd")
const Fit = preload("index_fit.gd")
const Rest = preload("hand_rest.gd")
const Locomotion = preload("survivor_locomotion.gd")
var locomotion:Locomotion
const GROUPS := ["Head", "UpperArmL", "UpperArmR", "HandL", "HandR"]
const CORE := ["Torso", "Pelvis", "BootL", "BootR"]
var _groups := {}
var _draw := {}
var _source:Figure
var _head:MeshInstance3D
var _eyes:Array[MeshInstance3D]
var _targets:Array[MeshInstance3D]
var _active := false
var _limbs:Array[Limb]
var _old_visibility := {}
var _debug:MeshInstance3D
var _lines:ImmediateMesh

# Resolve names at binding. Each solve computes global frames directly and
# commits parent-relative poses without recursively flushing the skeleton.
class Limb:
	var right:bool
	var side:float
	var axis:Vector3
	var socket_inverse:Basis
	var clavicle:int
	var arm:int
	var deltoid:int
	var forearm:int
	var twist:int
	var hand:int
	var thigh:int
	var shin:int
	var foot:int
	var toe:int
	var thigh_rest:Vector3
	var shin_rest:Vector3
	var upper:Node3D
	var lower:Node3D
	var wrist:MeshInstance3D
	var leg:Node3D
	var knee:Node3D
	var boot:MeshInstance3D
	var bare:ArrayMesh
	var grip:MeshInstance3D
	var layers:int
	var arm_skin:MeshInstance3D
	var hand_skin:MeshInstance3D
	var fingers:PackedInt32Array
	var relaxed:Array[Quaternion]
	var contacts := {}
	var last_mesh:Mesh
	var last_flex := -1.
	var visibility_mode := -1

	func _init(rig:Skeleton3D, figure:Figure, tag:String) -> void:
		right = tag == "_R"
		side = 1. if right else -1.
		axis = Vector3.RIGHT * side
		socket_inverse = rig.wrist_socket(right).transposed()
		var j:Dictionary = rig.joints
		clavicle = j["Clavicle"+tag]
		arm = j["UpperArm"+tag]
		deltoid = j["Deltoid"+tag]
		forearm = j["Forearm"+tag]
		twist = j["Twist"+tag]
		hand = j["Hand"+tag]
		thigh = j["Thigh"+tag]
		shin = j["Shin"+tag]
		foot = j["Foot"+tag]
		toe = j["Toe"+tag]
		thigh_rest = rig.get_bone_rest(shin).origin.normalized()
		shin_rest = rig.get_bone_rest(foot).origin.normalized()
		var p := figure.parts
		var suffix := tag.right(1)
		upper = p["UpperArm"+suffix]
		lower = p["Forearm"+suffix]
		wrist = p["Hand"+suffix]
		leg = p["Thigh"+suffix]
		knee = p["Shin"+suffix]
		boot = p["Boot"+suffix]
		# The construction skin defines the skeleton's original ring order.
		# Every GLB slot, including Relaxed, is a fitted wrist attachment.
		var library:=load(figure.survivor_library) as MeshLibrary
		bare = library.get_item_mesh(library.find_item_by_name("Hand"+suffix)) as ArrayMesh
		layers = wrist.layers
		# Alternate contact sculpts keep the original wrist-local shader.
		var anchor := BoneAttachment3D.new()
		anchor.name = "Grip"+suffix
		rig.add_child(anchor)
		anchor.bone_idx = hand
		grip = MeshInstance3D.new()
		grip.basis = socket_inverse.transposed()
		anchor.add_child(grip)
		arm_skin = rig._draw["UpperArm"+suffix]
		hand_skin = rig._draw["Hand"+suffix]
		for digit in ["Index", "Middle", "Ring", "Little", "Thumb"]:
			for k in 3:
				var id:int = j[digit+str(k+1)+tag]
				fingers.append(id)
				relaxed.append(rig.get_bone_pose_rotation(id))

	# The fitted axe retains the original 16-point rings. 05B supplies
	# replace the free index sections with the denser split index. Read
	# the two layouts once on equip, never per frame or from a render.
	func _contact(points:PackedVector3Array) -> Array[Transform3D]:
		var frames:Array[Transform3D]
		var end := bare.surface_get_array_len(0)
		var fine := points.size() >= end-Fit.FREE+Fit.ROOT+2+Fit.STRIDE*(Fit.PROFILE.size()-1)
		if fine: end -= Fit.FREE
		var to_bind := socket_inverse.transposed()
		for i in 5:
			var split := fine and i==0
			var start := end+Fit.ROOT+1 if split else end-(5-i)*Rest.DIGIT
			var width := Fit.SIDES if split else Fit.ROOT
			var stride := Fit.STRIDE if split else Fit.ROOT
			var rings := [0,6,15,Fit.PROFILE.size()-1] if split else [0,3,7,15]
			var path := PackedVector3Array()
			for j in 4:
				var centre := Vector3.ZERO
				var count := 1 if j==3 else width
				for v in count:centre += points[start+rings[j]*stride+v]
				path.append(to_bind*(centre/count))
			# The knuckle is embedded in the palm before the first free section.
			path[0] += (path[0]-path[1]).normalized()*(.012 if i<4 else .017)
			var parent := Transform3D.IDENTITY
			for k in 3:
				var rot := Basis(Quaternion(axis,path[k].direction_to(path[k+1])))
				var link := Transform3D(rot,path[k])
				frames.append(parent.inverse()*link)
				parent = link
		return frames

	func fingers_at(rig:Skeleton3D, fitted:bool, reach:float) -> void:
		var mesh := wrist.mesh as ArrayMesh
		var weight := wrist.get_blend_shape_value(0) if fitted and wrist.get_blend_shape_count()>0 else 0. if fitted else reach
		if mesh==last_mesh and weight==last_flex:return
		last_mesh = mesh
		last_flex = weight
		if not fitted:
			for i in fingers.size():
				var pose := rig.get_bone_rest(fingers[i])
				pose.basis = Basis(relaxed[i].slerp(Quaternion.IDENTITY,reach*.35))
				rig.set_bone_pose(fingers[i],pose)
			return
		if not contacts.has(mesh):
			var bind := _contact(mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX])
			var shape := bind
			if wrist.get_blend_shape_count():
				shape = _contact(mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX])
			contacts[mesh] = [bind,shape]
		var rows:Array = contacts[mesh]
		for i in fingers.size():
			var pose:Transform3D = rows[0][i]
			if weight>0.:pose = pose.interpolate_with(rows[1][i],weight)
			rig.set_bone_pose(fingers[i],pose)

func _skin_group(label:String) -> ArrayMesh:
	if label not in GROUPS: return geometry
	if not _groups.has(label): _groups[label] = ArrayMesh.new()
	return _groups[label]

func _surface_count() -> int:
	var count := geometry.get_surface_count()
	for group in _groups.values(): count += group.get_surface_count()
	return count

func bind(figure:Figure) -> bool:
	_source = figure
	LIBRARY = figure.survivor_library
	if not build(): return false
	var problem := validate_skin(self, body.skin)
	if not problem.is_empty():
		push_error(problem)
		return false
	for label in GROUPS:
		var part := MeshInstance3D.new()
		part.name = label
		part.mesh = _groups[label]
		part.skeleton = NodePath("..")
		part.skin = body.skin
		part.custom_aabb = body.custom_aabb
		add_child(part)
		_draw[label] = part
	_head = _draw.Head
	# The anatomy studio deliberately omits the cap. Keep the equipped
	# one rigid at its original eye-relative offset on the skull.
	var source:Mesh = figure.parts.Head.mesh
	for i in source.get_surface_count():
		if source.surface_get_name(i) != "Cap": continue
		var cap := MeshInstance3D.new()
		var cloth := ArrayMesh.new()
		cloth.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(i))
		cloth.surface_set_material(0,source.surface_get_material(i))
		cap.name = "Cap"
		cap.mesh = cloth
		cap.position = Vector3.UP*1.68-origins.Head
		$Eyes.add_child(cap)
	for tag:String in SIDES:
		_limbs.append(Limb.new(self, figure, tag))
		var eye := "Eye"+tag.right(1)
		_eyes.append(get_node("Eyes/"+eye))
		_targets.append(figure.parts.Head.get_node(eye))
	locomotion = Locomotion.new(self)
	return true

func enable(value:bool) -> void:
	if _active == value: return
	_active = value
	visible = value
	if value:
		for key in CORE + GROUPS:
			var part:MeshInstance3D = _source.parts[key]
			_old_visibility[part] = part.visible
			part.hide()
		follow()
	else:
		for part in _old_visibility: part.visible = _old_visibility[part]
		for limb in _limbs:
			limb.wrist.layers = limb.layers
			limb.visibility_mode = -1
		_old_visibility.clear()

func _put(id:int, parent:Transform3D, frame:Transform3D) -> void:
	set_bone_pose(id, parent.inverse() * frame)

func advance_motor(dt:float, travel:Vector3, player:CharacterBody3D, pitch:float, hands:bool, duck:float) -> void:
	var ground := Vector2(_source.foot_y[0],_source.foot_y[1])
	# Ignore millimetre-scale collision recovery on level ground.
	if absf(ground.x)<.01:ground.x = 0.
	if absf(ground.y)<.01:ground.y = 0.
	locomotion.ground_up = player.global_basis.transposed()*player.normal if player.normal.y<.999 else Vector3.UP
	locomotion.terrain(ground,_source._step_blend if _source.on_steps else 0.,_source._step_drop,
		_source._step_beat,_source._step_balance,_source._step_feet[0],_source._step_feet[1],_source._step_facing>0.)
	if player.climbing:locomotion.ladder_frame = _source.traversal.ladder
	locomotion.advance(dt,travel,pitch,hands,player.reset_id,duck,player.supported,
		player.velocity.y,player.swimming,player.climbing)
	_source.anchors.SoleL = locomotion.legs[0].sole
	_source.anchors.SoleR = locomotion.legs[1].sole
	_source.phase = fposmod(locomotion.phase+.25,1.)*TAU
	_source.stride = locomotion.amount
	_source.reach = locomotion.ready
	_source.advance_eyes(dt,Vector2(0,clampf(pitch,-.30,.23)))

func animate_actor(alpha:float, gesture:RefCounted, pitch:float) -> void:
	var face := locomotion.sample(alpha)
	if (gesture or _source.gripping) and not _source.swimming and not _source.climbing:
		face = _action_layer(gesture,pitch)
	else:
		for l in _limbs:
			_show_arm(l,false,locomotion.ready)
	_portrait_pose(false,face)
	if _debug:
		_debug.visible = true
		_trace_bones()

# Seed the existing gesture targets from the current skeleton sample. The
# original body solver stays idle. Only the spine and arm chains receive
# upper-body action offsets. Preserve the 05B grip and the prop as a pair.
func _action_layer(gesture:RefCounted, pitch:float) -> Basis:
	var p := _source.parts
	var chest := get_bone_global_pose(joints.Chest)
	var head := get_bone_global_pose(joints.Head)
	if gesture:
		var shoulders := (get_bone_global_pose(_limbs[0].arm).origin+get_bone_global_pose(_limbs[1].arm).origin)*.5
		p.Torso.transform = Transform3D(chest.basis,shoulders-chest.basis.y*.47)
		p.Neck.position = shoulders
		p.Head.transform = Transform3D(head.basis,head.origin+head.basis*(Vector3.UP*1.68-origins.Head))
	for limb in _limbs:
		if not gesture and not limb.right:continue
		var top := get_bone_global_pose(limb.arm).origin
		var elbow := get_bone_global_pose(limb.forearm).origin
		var hand := socket("Hand_R" if limb.right else "Hand_L")
		if _source.gripping and limb.right:
			var beat := locomotion.sample_beat
			var ready := locomotion.ready
			var low := locomotion.sample_low
			var carry = _source.carry_pose
			var bail:bool = carry!=null and carry.bail
			var back := .16-.37*ready+.16*beat
			var tilt := -.54+.91*ready+.30*clampf(pitch,-.64,.52)-.12*beat
			if bail:
				back = .12+.13*beat-.24*ready
				tilt = -.17+.21*ready-.055*beat
			var upper := Vector3(.32,-1.,back).lerp(Vector3(.46,-1.,.13+.14*beat),low).normalized()
			var fore := Vector3(.17 if bail else -.11,lerpf(tilt,.20-.10*beat,low),-1.).normalized()
			elbow = top+upper*.30
			hand.origin = elbow+fore*.26
			if bail:hand.basis = Figure.frame(fore.slide(Vector3.UP),fore.cross(Vector3.UP))
			elif carry and carry.palm_up:hand.basis = carry.frame(fore.slide(Vector3.UP))
			else:hand.basis = Basis(Vector3.RIGHT,-.144*low)*Figure.frame(fore,fore.cross(Vector3.RIGHT))
		limb.upper.transform = Transform3D(Figure.frame(elbow-top),top)
		limb.lower.transform = Transform3D(Figure.frame(hand.origin-elbow),elbow)
		limb.wrist.transform = hand
	if gesture:
		gesture.pose_third(_source,pitch)
		var basis:Basis = p.Torso.basis
		var spine := get_bone_global_pose(joints.Spine)
		chest.basis = basis
		_put(joints.Chest,spine,chest)
		var neck := get_bone_global_pose(joints.Neck)
		set_bone_pose_rotation(joints.Head,(neck.basis.transposed()*p.Head.basis).get_rotation_quaternion())
	for limb in _limbs:
		if gesture or limb.right:_arm_pose(limb,chest,false)
		else:_show_arm(limb,false,locomotion.ready)
	return p.Head.basis if gesture else head.basis

func follow() -> void:
	var p := _source.parts
	var local := _source.local_view
	var pelvis:Transform3D = p.Pelvis.transform
	var chest:Transform3D = p.Torso.transform
	var lumbar := Transform3D(pelvis.basis.slerp(chest.basis,.38),chest * (origins.Lumbar-origins.Pelvis))
	var spine := Transform3D(pelvis.basis.slerp(chest.basis,.77),chest * (origins.Spine-origins.Pelvis))
	chest.origin = chest * (origins.Chest-origins.Pelvis)
	set_bone_pose(joints.Pelvis,pelvis)
	_put(joints.Lumbar,pelvis,lumbar)
	_put(joints.Spine,lumbar,spine)
	_put(joints.Chest,spine,chest)
	# Include the gaze pivot that parents the actual skull.
	var skull:Transform3D = p.Head.transform
	if p.Head.get_parent()!=_source: skull = p.Head.get_parent().transform * skull
	skull.origin += skull.basis * (origins.Head-Vector3.UP*1.68)
	var neck := Transform3D(chest.basis.slerp(skull.basis,.5),chest * (origins.Neck-origins.Chest))
	_put(joints.Neck,chest,neck)
	_put(joints.Head,neck,skull)
	_portrait_pose(local,skull.basis)
	for limb in _limbs:
		_leg(limb,pelvis)
		_arm_pose(limb,chest,local)
	if _debug:
		_debug.visible = not local
		if not local: _trace_bones()

func _portrait_pose(local:bool, face:Basis) -> void:
	_head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if local else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	$Eyes.visible = not local
	if not local:
		_head.set_instance_shader_parameter(&"lid_pose",_source.parts.Head.get_instance_shader_parameter(&"lid_pose"))
		var q := face.get_rotation_quaternion()
		_head.set_instance_shader_parameter(&"head_turn",Vector4(q.x,q.y,q.z,q.w))
		for i in 2:
			_eyes[i].basis = _targets[i].basis
			_eyes[i].set_instance_shader_parameter(&"eye_pose",_targets[i].get_instance_shader_parameter(&"eye_pose"))

func _leg(l:Limb, pelvis:Transform3D) -> void:
	var thigh := Transform3D(Basis(Quaternion(l.thigh_rest,l.leg.basis.y)),l.leg.position)
	var shin := Transform3D(Basis(Quaternion(l.shin_rest,l.knee.basis.y)),l.knee.position)
	var foot := l.boot.transform
	var angles:Vector2 = l.boot.get_instance_shader_parameter(&"foot_angles")
	var pivot := Vector3(0.,-.09,-.14418 if angles.x < 0. else .0761)
	var rotation := Basis(Vector3.RIGHT, angles.x + angles.y)
	var offset := pivot - Basis(Vector3.RIGHT,angles.x) * pivot
	offset.y += maxf(0.,-.02076*sin(angles.x)-.00195*cos(angles.x))
	foot.origin += foot.basis * (Basis(Vector3.RIGHT,angles.y)*offset)
	foot.basis *= rotation
	_put(l.thigh,pelvis,thigh)
	_put(l.shin,thigh,shin)
	_put(l.foot,shin,foot)
	set_bone_pose_rotation(l.toe,Quaternion(Vector3.RIGHT,-minf(0.,angles.x)*.18))

func _arm_pose(l:Limb, chest:Transform3D, local:bool) -> void:
	var top := l.upper.position
	var joint := l.lower.position
	var hand := l.wrist.transform
	hand.basis *= l.socket_inverse
	var upper_axis := (joint-top).normalized()
	var fore_axis := (hand.origin-joint).normalized()
	var collar := chest * get_bone_rest(l.clavicle)
	var raise := clampf(upper_axis.dot(chest.basis.y),-1.,1.)
	collar.basis *= Basis(Vector3.BACK,l.side*(.18*maxf(raise,0.)+.05*minf(raise,0.)))
	var arm := Transform3D(Basis(Quaternion(chest.basis*l.axis,upper_axis))*chest.basis,top)
	var cap := Transform3D(collar.basis.slerp(arm.basis,.55),top)
	cap.origin += chest.basis * Vector3(-l.side*.013,-.005,0.) * maxf(-raise,0.)
	var fore := Transform3D(Basis(Quaternion(upper_axis,fore_axis))*arm.basis,joint)
	var roll := Basis(Quaternion(hand.basis*l.axis,fore_axis))*hand.basis
	var twist := Transform3D(fore.basis.slerp(roll,.72),joint.lerp(hand.origin,.46))
	_put(l.clavicle,chest,collar)
	_put(l.arm,collar,arm)
	_put(l.deltoid,collar,cap)
	_put(l.forearm,arm,fore)
	_put(l.twist,fore,twist)
	_put(l.hand,twist,hand)
	_show_arm(l,local,_source.reach)

func _show_arm(l:Limb, local:bool, reach:float) -> void:
	# A fitted grip, fist or supporting palm already contains its contact
	# shape. Keep that exact mesh and its prop on the common wrist target.
	var fitted := l.wrist.mesh != l.bare
	var foreground := local and not _source.climbing and not _source.swimming
	var mode := int(foreground)+2*int(fitted)
	if l.visibility_mode!=mode:
		l.visibility_mode=mode
		l.upper.visible = foreground
		l.arm_skin.visible = not foreground
		l.wrist.visible = foreground or fitted
		l.hand_skin.visible = not l.wrist.visible
		l.grip.visible = fitted and not foreground
		l.wrist.layers = 0 if l.grip.visible else l.layers
	# The gameplay item and its children remain at the solved wrist. Mask
	# only the original palm while the bone attachment draws its fitted
	# replacement. Never change the viewmodel's foreground materials.
	if l.grip.visible:
		if l.grip.mesh != l.wrist.mesh: l.grip.mesh = l.wrist.mesh
		for i in l.wrist.get_blend_shape_count():
			l.grip.set_blend_shape_value(i,l.wrist.get_blend_shape_value(i))
		# The fitted 05B mesh includes everything back to the sleeve. The
		# hidden player hand's shader parameters can be from a previous pose.
		# Express the current bone axes in the grip's wrist-local frame.
		# The twist bone rolls about the forearm, so both share the same axis.
		var roll := get_bone_pose_rotation(l.twist)*get_bone_pose_rotation(l.hand)
		var to_palm := l.socket_inverse*Basis(roll).transposed()
		var lower := to_palm*l.axis
		var upper := to_palm*(get_bone_pose_rotation(l.forearm).inverse()*l.axis)
		var turn := Quaternion(Vector3.UP,lower)
		var end := Quaternion(lower,upper)*turn
		l.grip.set_instance_shader_parameter(&"joint_turn",Vector4(turn.x,turn.y,turn.z,turn.w))
		l.grip.set_instance_shader_parameter(&"joint_end",Vector4(end.x,end.y,end.z,end.w))
	l.fingers_at(self,fitted,reach)

func toggle_bones() -> void:
	if _debug:
		_debug.free()
		_lines = null
		return
	_debug = MeshInstance3D.new()
	_lines = ImmediateMesh.new()
	var ink := StandardMaterial3D.new()
	ink.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ink.vertex_color_use_as_albedo = true
	ink.no_depth_test = true
	ink.render_priority = 10
	ink.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_debug.name = "JointOverlay"
	_debug.material_override = ink
	_debug.mesh = _lines
	_debug.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_debug)
	_trace_bones()

func _trace_bones() -> void:
	_lines.clear_surfaces()
	_lines.surface_begin(Mesh.PRIMITIVE_LINES)
	for id in range(1,BONE_COUNT):
		var parent := get_bone_parent(id)
		var point := get_bone_global_pose(id).origin
		var label := get_bone_name(id)
		var tint := Color("58f4ef") if label.ends_with("_L") else Color("ffd070") if label.ends_with("_R") else Color.WHITE
		_lines.surface_set_color(tint)
		if parent != joints.Root:
			_lines.surface_add_vertex(get_bone_global_pose(parent).origin)
			_lines.surface_add_vertex(point)
		var radius := .004 if get_bone_rest(id).origin.length()<.08 else .011
		for axis in [Vector3.RIGHT,Vector3.UP,Vector3.BACK]:
			_lines.surface_add_vertex(point-axis*radius)
			_lines.surface_add_vertex(point+axis*radius)
	_lines.surface_end()

# Keep the original lid atlas and blink deformation in head space. Godot
# skins vertices before vertex(), so only rotate the lid displacement.
func _portrait(source:ShaderMaterial) -> Material:
	var material := super._portrait(source) as ShaderMaterial
	var code := source.shader.code
	var lid := code.get_slice("void vertex() {",1).get_slice("float weight = UV2.x;",0)
	var prefix := code.get_slice("void vertex() {",0)
	material.shader.code = prefix + """
instance uniform vec4 head_turn = vec4(0.,0.,0.,1.);
vec3 rotate_head(vec4 q, vec3 v) {
    return v + 2. * cross(q.xyz,cross(q.xyz,v)+q.w*v);
}
void vertex() {
    vec3 skinned = VERTEX;
    VERTEX = CUSTOM0.xyz;
    NORMAL = rotate_head(vec4(-head_turn.xyz,head_turn.w),NORMAL);
""" + lid + """
    VERTEX = skinned + rotate_head(head_turn, VERTEX-CUSTOM0.xyz);
    NORMAL = rotate_head(head_turn,NORMAL);
}
void fragment()""" + code.get_slice("void fragment()",1)
	return material
