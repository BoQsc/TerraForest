# SPDX-License-Identifier: 0BSD
# A's transient 57-bone lab ragdoll. Godot integrates every link.
extends Node3D

const Gait = preload("struggle.gd")
const LAYER := 1<<18
const RIGID_MASK := 1|2|4|8|(1<<16)|LAYER
class Link extends RigidBody3D:
	var joint_id:int
	var offset:Vector3
	var parent_id:int
	var joint_local:Vector3
	var shoe := false
	var saved_v:Vector3
	var saved_w:Vector3

	func is_resting() -> bool:
		return sleeping and not freeze and get_parent().stopped

var links:Array[Link]
var rig:Skeleton3D
var motion:Gait
var stopped := false
var suspended := false
var strikes := 0
var build_us := 0
var updates := 0
var struck := ""
var _material := PhysicsMaterial.new()

# The frame on each rigid part matches the live joint at handoff.
# The centre is offset from the joint to keep the lever arm physical.
func _part(id:int,centre:Vector3,size:Vector3,mass:float,parent:int,limit:float,twist:float,
		capsule:=false,hinge_axis:=Vector3.ZERO,boot:=false) -> int:
	var frame := rig.global_transform*rig.get_bone_global_pose(id)
	var part := Link.new()
	part.name = rig.get_bone_name(id)
	part.joint_id = id
	part.offset = centre
	part.parent_id = parent
	part.mass = mass
	# All parts share a discrete 60 Hz solve. Sweeping individual links
	# to different fractions of a tick can pull a boot off its hinge.
	part.linear_damp = .24
	part.angular_damp = 1.65
	part.collision_layer = LAYER
	part.collision_mask = RIGID_MASK
	part.physics_material_override = _material
	part.transform = Transform3D(frame.basis,frame*centre)
	var hit := CollisionShape3D.new()
	if capsule:
		var shape := CapsuleShape3D.new()
		shape.radius = size.x*.5
		shape.height = size.y
		hit.shape = shape
		if boot:
			part.shoe = true
			hit.rotation.x = PI*.5
			part.angular_damp = 4.
		elif absf(centre.x)>absf(centre.y): hit.rotation.z = PI*.5
	else:
		var box := BoxShape3D.new()
		box.size = size
		hit.shape = box
	part.add_child(hit)
	add_child(part)
	links.append(part)
	if parent>=0:
		var other := links[parent]
		part.joint_local = other.to_local(frame.origin)
		var constraint:Joint3D
		if hinge_axis!=Vector3.ZERO:
			# The positive axis points along flexion for knees and elbows.
			# Both frames already include the bend at the instant of impact.
			var hinge := HingeJoint3D.new()
			var q := (other.global_basis.transposed()*frame.basis).get_rotation_quaternion()
			var bend := clampf(2.*atan2(Vector3(q.x,q.y,q.z).dot(hinge_axis),q.w),0.,2.34)
			# Godot's hinge limits measure A relative to B, whereas
			# bend measures the child's flexion relative to its parent.
			var flexion := 2.12 if hinge_axis==Vector3.LEFT else 2.32
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER,bend-flexion)
			hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER,bend+.015)
			hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT,true)
			constraint = hinge
			constraint.transform = Transform3D(other.global_basis*Basis(Quaternion(Vector3.BACK,hinge_axis)),frame.origin)
		else:
			var cone := ConeTwistJoint3D.new()
			cone.swing_span = deg_to_rad(limit)
			cone.twist_span = deg_to_rad(twist)
			constraint = cone
			var axes := frame.basis
			if absf(centre.x)<.06: axes *= Basis(Vector3.BACK,PI*.5)
			constraint.transform = Transform3D(axes,frame.origin)
		constraint.exclude_nodes_from_collision = true
		constraint.node_a = NodePath("../"+String(other.name))
		constraint.node_b = NodePath("../"+String(part.name))
		add_child(constraint)
	return links.size()-1

func begin(gait:Gait,carry:Vector3,bone:int,point:Vector3,impulse:Vector3) -> void:
	var start := Time.get_ticks_usec()
	top_level = true
	global_transform = Transform3D.IDENTITY
	motion = gait
	rig = gait.rig
	_material.friction = .76
	_material.bounce = .015
	var j:Dictionary = gait.joints
	var hips := _part(j.Pelvis,Vector3(0,.02,0),Vector3(.362,.226,.285),12.,-1,0.,0.)
	var ribs := _part(j.Spine,Vector3(0,.103,-.008),Vector3(.352,.387,.254),21.,hips,30.,22.)
	var neck := rig.get_bone_global_pose(j.Neck)
	var head := rig.get_bone_global_pose(j.Head)
	var centre := neck.affine_inverse()*(head*Vector3(0.,.079,-.027))
	var skull := _part(j.Neck,centre,Vector3(.227,.287,0.),5.4,ribs,37.,27.,true)
	var visor := CollisionShape3D.new()
	var brim := BoxShape3D.new()
	brim.size = Vector3(.173,.046,.15)
	visor.shape = brim
	visor.transform = neck.affine_inverse()*head
	visor.position += visor.basis*Vector3(0.,.157,-.102)-centre
	links[skull].add_child(visor)
	for l in gait.legs:
		var arm := _part(l.upper,Vector3(l.s*.145,0.,0.),Vector3(.143,.369,0.),2.55,ribs,72.,43.,true)
		var fore := _part(l.elbow,Vector3(l.s*.13,0.,0.),Vector3(.116,.30,0.),1.8,arm,0.,0.,true,Vector3.UP*l.s)
		_part(l.hand,Vector3(l.s*.076,-.014,0.),Vector3(.194,.113,.121),.81,fore,35.,21.)
		var thigh := _part(l.hip,Vector3(0.,-.222,-.006),Vector3(.189,.531,0.),7.45,hips,54.,23.,true)
		var shin := _part(l.knee,Vector3(0.,-.215,.006),Vector3(.143,.47,0.),3.75,thigh,0.,0.,true,Vector3.LEFT)
		# Let the boot roll over the toe as the knee folds under load.
		_part(l.ankle,Vector3(0.,-.019,-.044),Vector3(.157,.301,0.),1.48,shin,32.,15.,true,Vector3.ZERO,true)
	for link in links: link.linear_velocity = carry
	push(bone,point,impulse)
	build_us = Time.get_ticks_usec()-start

func part_for(bone:int) -> Link:
	var index := bone
	while index>=0:
		for link in links:
			if link.joint_id==index: return link
		index = rig.get_bone_parent(index)
	return links[0]

func push(bone:int,point:Vector3,impulse:Vector3) -> void:
	if suspended: return
	var target := part_for(bone)
	if motion.resistant: impulse *= .66
	struck = String(target.name)
	strikes += 1
	# Spread the transmitted load across the trunk. Keep most of
	# the torque at the contact and bound very light distal parts.
	var applied := impulse.limit_length(target.mass*(1.85 if motion.resistant else 3.1))
	var lever := (point-target.global_position).limit_length(.115 if motion.resistant else .16)
	target.apply_impulse(applied,lever)
	var transmitted := impulse-applied
	links[1].apply_central_impulse(transmitted*.72)
	links[0].apply_central_impulse(transmitted*.28)
	stopped = false

func follow() -> void:
	if suspended: return
	var asleep := true
	for link in links:
		if not link.sleeping:
			asleep = false
			break
	if stopped and asleep: return
	stopped = asleep
	updates += 1
	# Only the pelvis translates. Child rotations preserve bind
	# lengths and skin weights even under joint-solver tolerance.
	var local := rig.global_transform.affine_inverse()
	for part in links:
		var id := part.joint_id
		var frame := local*part.global_transform
		if part.parent_id<0:
			frame.origin -= frame.basis*part.offset
			rig.set_bone_pose(id,frame)
		else:
			if part.shoe: _fit_boot(id,part.global_basis)
			var parent := rig.get_bone_global_pose(rig.get_bone_parent(id))
			var rotation := parent.basis.transposed()*frame.basis
			rig.set_bone_pose_rotation(id,rotation.get_rotation_quaternion())
	for l in motion.legs:
		rig.set_bone_pose_rotation(l.cap,Quaternion.IDENTITY.slerp(rig.get_bone_pose_rotation(l.upper),.55))

# The shoe's toe, heel and cuff extend beyond its rounded proxy.
# On the level yard slab lift the ankle with a small rotation of
# the shin, retaining the segment length and physical boot attitude.
func _fit_boot(id:int,axes:Basis) -> void:
	var ankle := rig.get_bone_global_pose(id).origin
	var height := (rig.global_transform*ankle).y
	if height>.22: return
	var u := axes.transposed()*Vector3.UP
	var sole := absf(u.x)*.055+.09*u.y+maxf(.144*u.z,-.076*u.z)
	var cuff := absf(u.x)*.043-.11*u.y+.038*absf(u.z)
	var toe := absf(u.x)*.049+.04*u.y+.17*u.z
	var lift := maxf(maxf(sole,cuff),toe)-height
	if lift<=0.: return
	var knee := rig.get_bone_parent(id)
	var shin := rig.get_bone_global_pose(knee)
	var hinge := (ankle-shin.origin).cross(rig.global_basis.transposed().y)
	var radius := hinge.length()
	if radius<.001: return
	var thigh := rig.get_bone_global_pose(rig.get_bone_parent(knee))
	var turn := Basis(hinge/radius,minf(.115,lift/radius))
	rig.set_bone_pose_rotation(knee,(thigh.basis.transposed()*turn*shin.basis).get_rotation_quaternion())

func pause(value:bool) -> void:
	if suspended==value: return
	suspended = value
	for part in links:
		if value:
			part.saved_v = part.linear_velocity
			part.saved_w = part.angular_velocity
			part.freeze = true
		else:
			part.freeze = false
			part.linear_velocity = part.saved_v
			part.angular_velocity = part.saved_w
