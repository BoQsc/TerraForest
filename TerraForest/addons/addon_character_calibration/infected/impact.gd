# SPDX-License-Identifier: 0BSD
# Local angular response and handoff data. Original motion CC0-1.0.
extends RefCounted

const Gait = preload("struggle.gd")
var bone := -1
var on_body := false
var point := Vector3.ZERO
var impulse := Vector3.ZERO
var lever := Vector3.ZERO
var elapsed := 1.
var count := 0
var _turn := Vector3.ZERO
var _snap := Vector3.ZERO
var _head_hit := false
var _arm_turns:Dictionary = {}
var _knees := Vector2.ZERO
var _pose_knees := Vector2.ZERO
var _carry_knees := Vector2.ZERO
var _aim := Vector3.ZERO
var _sweep := Vector3.ZERO
var _close_punch := false
# Keep the residual local pose, never an old skeleton transform. Repeated
# blows can overlap without replacing the walk, strike or limb injury pose.
const HANDOFF := .16
const DURATION := .46
var _carry_turn:=Vector3.ZERO
var _carry_snap:=Vector3.ZERO
var _pose_turn:=Vector3.ZERO
var _pose_snap:=Vector3.ZERO
var _arms:Dictionary={}
var _carry_arms:Dictionary={}

func reset() -> void:
	on_body = false
	elapsed = 1.
	count = 0
	_arms.clear()
	_arm_turns.clear()
	_carry_arms.clear()
	_pose_knees = Vector2.ZERO
	_pose_turn=Vector3.ZERO
	_pose_snap=Vector3.ZERO
	bone = -1
	_aim = Vector3.ZERO
	_sweep = Vector3.ZERO

# Sample aim through the wind-up only. A change of viewing angle between
# separate swings should never add momentum to the next blow.
func windup(player:CharacterBody3D,pitch:float,active:bool,dt:float) -> void:
	if not active:
		_aim = Vector3.ZERO
		_sweep = Vector3.ZERO
		return
	var current := -(player.global_basis*Basis(Vector3.RIGHT,pitch)).z
	if _aim!=Vector3.ZERO:
		_sweep = _sweep.lerp(((current-_aim)/dt).limit_length(3.),.46)
	_aim = current

func strike(player:CharacterBody3D,aim:Vector3,axe:bool) -> Vector3:
	# Punch follows the aim line. The overhand tool travels down and
	# across it at the contact mark. Include approach and lateral sweep.
	var right := player.global_basis.x
	var down := right.cross(aim).normalized()*-1.
	var axis := (aim*.83+down*.73-right*.34).normalized() if axe else (aim-right*.085).normalized()
	var approach := player.velocity.slide(Vector3.UP).limit_length(4.)
	var velocity := axis*(7.6 if axe else 5.2)+approach*.57+_sweep*.64
	return velocity.limit_length(10.)*(5.6 if axe else 3.65)

func begin(body:CharacterBody3D,id:int,where:Vector3,force:Vector3) -> void:
	on_body = false
	_close_punch = false
	_head_hit = false
	var overlap := elapsed < DURATION
	_carry_turn = _pose_turn if overlap else Vector3.ZERO
	_carry_snap = _pose_snap if overlap else Vector3.ZERO
	_carry_knees = _pose_knees if overlap else Vector2.ZERO
	_carry_arms.clear()
	if overlap:
		for joint in _arms: _carry_arms[joint] = _arms[joint]
	_knees = Vector2.ZERO
	_arm_turns.clear()
	bone = id
	point = where
	impulse = force
	elapsed = 0.
	count += 1
	var motion:Gait = body.gait
	var rig:Skeleton3D = motion.rig
	var j:Dictionary = motion.joints
	var local := rig.global_transform.affine_inverse()
	var hit := local*point
	var push := (local.basis*impulse).limit_length(30.)
	var pelvis := rig.get_bone_global_pose(j.Pelvis).origin
	var spine := rig.get_bone_global_pose(j.Chest).origin-pelvis
	lever = hit-pelvis
	# Measure height along the posed spine. A hunched back by itself
	# shouldn't turn a centered blow into a hit on one side of the ribs.
	var up := spine.normalized()
	var height := lever.dot(up)
	var offset := lever-up*height
	var twist := offset.cross(push).dot(up)
	var bend := up.cross(push)
	var drive := .84 if motion.resistant else 1.
	_head_hit = id==j.Head
	if _head_hit:
		var neck := rig.get_bone_global_pose(j.Neck).origin
		_snap = bend*.016+(hit-neck).cross(push)*.062+Vector3.RIGHT*push.dot(up)*.009
		_turn = bend*.006+up*twist*.022
	else:
		# Low blows fold the waist. Chest hits carry the shoulders back.
		var high := smoothstep(.08,.33,height)
		_turn = bend*lerpf(-.009,.014,high)+up*twist*.088
		_turn += offset.cross(up*push.dot(up))*.056
		_snap = bend*.004
		for l in motion.legs:
			if id==l.upper or id==l.elbow or id==l.hand:
				_turn = bend*.005+up*twist*.031
				_arm_response(rig,l,hit,push*drive)
				break
			if id==l.hip or id==l.knee or id==l.ankle:
				_turn = -bend*.007+up*twist*.041
				_snap = -bend*.003
				# Check the struck knee inward or outward around its support
				# line. A longitudinal blow also changes how it bears weight.
				var side := int(l.s>0.)
				_knees[side] = clampf((push.x*.022+l.s*(push.z*.011-push.y*.009))*drive,-.34,.34)
				break
	_turn = (_turn*drive).limit_length(.36)
	_snap = (_snap*drive).limit_length(.43)

func _arm_response(rig:Skeleton3D,l:Gait.Leg,hit:Vector3,push:Vector3)->void:
	var shoulder := rig.get_bone_global_pose(l.upper).origin
	var elbow := rig.get_bone_global_pose(l.elbow).origin
	# Include the segment's center of mass so hitting a joint directly
	# still moves the arm. The shoulder cap follows the upper arm.
	if bone==l.upper:
		var collar := rig.get_bone_global_pose(l.clavicle).origin
		_arm_turns[l.clavicle] = ((shoulder-collar).cross(push)*.074).limit_length(.18)
	var lever_arm := (hit-shoulder).lerp((elbow-shoulder)*.5,.4)
	var lift := (lever_arm.cross(push)*.083).limit_length(.31)
	_arm_turns[l.upper] = lift
	_arm_turns[l.cap] = lift*.55
	if bone!=l.upper:
		var wrist := rig.get_bone_global_pose(l.hand).origin
		var forearm := (hit-elbow).lerp((wrist-elbow)*.5,.43)
		_arm_turns[l.elbow] = (forearm.cross(push)*.125).limit_length(.40)

# An unarmed contact checks the struck joint quickly. Limit the turn
# so the hips and the heavy opponent's footing still carry the attack.
func check_punch(side:float,head:bool) -> void:
	_close_punch = true
	if head:_snap = (_snap+Vector3(.0,side*.17,.045*side)).limit_length(.29)
	else:_turn = (_turn+Vector3(0.,side*.1,0.)).limit_length(.22)

# Always layer onto the freshly sampled pose. A committed swing absorbs
# some of the impulse through the shoulders and keeps its contact clock.
func apply(motion:Gait,dt:float,commitment:=0.) -> void:
	if elapsed>=DURATION: return
	elapsed += dt
	var t := elapsed
	var tail := 1.-smoothstep(0.,HANDOFF,t)
	var body_wave := Gait.pulse(t,.105,.122,.355)-.115*Gait.pulse(t,.335,.35,DURATION)
	var head_wave := Gait.pulse(t,.058,.082,.255)-.14*Gait.pulse(t,.245,.27,.39)
	if not _head_hit:
		head_wave = Gait.pulse(t-.046,.08,.096,.33)
	if _close_punch: body_wave = Gait.pulse(t,.068,.102,.32)
	var rig:Skeleton3D = motion.rig
	var j:Dictionary = motion.joints
	_pose_turn = (_carry_turn*tail+_turn*body_wave*(1.-.52*commitment)).limit_length(.39)
	_pose_snap = (_carry_snap*tail+_snap*head_wave*(1.-.28*commitment)).limit_length(.46)
	_rotate(rig,j.Lumbar,_pose_turn*.33)
	_rotate(rig,j.Spine,_pose_turn*.42)
	_rotate(rig,j.Chest,_pose_turn*.25)
	_rotate(rig,j.Neck,_pose_snap*.41)
	_rotate(rig,j.Head,_pose_snap*.59)
	_pose_knees = _carry_knees*tail+_knees*body_wave
	for i in 2:
		if absf(_pose_knees[i])>.0001:
			_knee_response(rig,motion.legs[i],clampf(_pose_knees[i],-.34,.34))
	_arms.clear()
	if tail>0.:
		for joint in _carry_arms: _arms[joint] = _carry_arms[joint]*tail
	if not _arm_turns.is_empty():
		var wave := Gait.pulse(t,.072,.089,.32)*(1.-.61*commitment)
		for joint in _arm_turns:
			var residual:Vector3 = _arms.get(joint,Vector3.ZERO)
			_arms[joint] = (residual+_arm_turns[joint]*wave).limit_length(.43)
	for joint in _arms: _rotate(rig,joint,_arms[joint])
	if elapsed>=DURATION: elapsed = 1.

# Spin the two leg segments together about the current hip-to-ankle
# line, then undo the rotation on the boot. Both endpoints stay put.
static func _knee_response(rig:Skeleton3D,l:Gait.Leg,angle:float)->void:
	var hip := rig.get_bone_global_pose(l.hip).origin
	var axis := (rig.get_bone_global_pose(l.ankle).origin-hip).normalized()*angle
	_rotate(rig,l.hip,axis)
	_rotate(rig,l.ankle,-axis)

static func _rotate(rig:Skeleton3D,id:int,axis:Vector3) -> void:
	var angle := axis.length()
	if angle<.0001: return
	var parent := rig.get_bone_global_pose(rig.get_bone_parent(id)).basis
	var local := parent.transposed()*axis
	rig.set_bone_pose_rotation(id,Quaternion(local.normalized(),angle)*rig.get_bone_pose_rotation(id))

# Fold a reaching arm against the player instead of starting the
# ragdoll with a wrist buried in the player capsule. Keep the elbow
# outside and preserve both segment lengths and the wrist attitude.
func fit_reach(body:CharacterBody3D) -> void:
	var rig:Skeleton3D = body.actor
	var capsule:CapsuleShape3D = body.player.capsule.shape
	var target:Vector3 = rig.to_local(body.player.global_position)
	var motion:Gait = body.gait
	for l in motion.legs:
		var hand := rig.get_bone_global_pose(l.hand)
		var knuckles := hand*Vector3(l.s*.103,0.,0.)
		var contact := target
		contact.y += clampf(knuckles.y-target.y,capsule.radius,capsule.height-capsule.radius)
		var clearance := capsule.radius+.106
		if knuckles.distance_squared_to(contact)>=clearance*clearance: continue
		var upper := rig.get_bone_global_pose(l.upper)
		var lower := rig.get_bone_global_pose(l.elbow)
		var out := (upper.origin-contact).normalized()
		var radial := knuckles-contact
		var along := radial.dot(out)
		var room := sqrt(maxf(0.,clearance*clearance-radial.slide(out).length_squared()))
		var reach := hand.origin+out*(room-along)-upper.origin
		var length := clampf(reach.length(),.119,.5599)
		var axis := reach.normalized()
		var pole := (lower.origin-upper.origin).slide(axis)
		var weight := smoothstep(0.,.20,room-along)
		pole = (pole+Vector3(l.s*.19,-.16,0.).slide(axis)*weight).normalized()
		var x := (.3*.3-.26*.26+length*length)/(2.*length)
		var elbow := x*axis+pole*sqrt(maxf(0.,.09-x*x))
		var arm := Basis(Quaternion((lower.origin-upper.origin).normalized(),elbow.normalized()))*upper.basis
		var fore := Basis(Quaternion((hand.origin-lower.origin).normalized(),(axis*length-elbow).normalized()))*lower.basis
		var shoulder := rig.get_bone_global_pose(l.clavicle).basis.transposed()*arm
		motion._joint(l.upper,shoulder)
		motion._joint(l.cap,Basis.IDENTITY.slerp(shoulder,.55))
		motion._joint(l.elbow,arm.transposed()*fore)
		motion._joint(l.hand,rig.get_bone_global_pose(l.twist).basis.transposed()*hand.basis)
