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
var _arm := -1
var _joint_turn := Vector3.ZERO
var _aim := Vector3.ZERO
var _sweep := Vector3.ZERO
var _close_punch := false
# Keep the residual local pose, never an old skeleton transform. Repeated
# blows can overlap without replacing the walk, strike or limb injury pose.
const HANDOFF := .16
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
	_carry_arms.clear()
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
	_carry_turn=_pose_turn if elapsed<.72 else Vector3.ZERO
	_carry_snap=_pose_snap if elapsed<.72 else Vector3.ZERO
	_carry_arms.clear()
	if elapsed<.72:
		for joint in _arms:_carry_arms[joint]=_arms[joint]
	_arms.clear()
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
	var push := local.basis*impulse
	lever = hit-rig.get_bone_global_pose(j.Pelvis).origin
	var head:bool = bone==j.Head
	var low:bool = bone==j.Pelvis
	_arm = -1
	for l in motion.legs:
		if id==l.hip or id==l.knee or id==l.ankle: low = true
		if id==l.upper or id==l.elbow or id==l.hand:
			_arm = l.upper if id==l.upper else l.elbow
			var base := rig.get_bone_global_pose(_arm).origin
			_joint_turn = ((hit-base).cross(push)*.091).limit_length(.69)
	var wrench := lever.cross(push)
	_turn = (wrench*Vector3(.022,.056,.026)).limit_length(.68)
	if low: _turn = (_turn*.68+Vector3(-.14,0.,signf(lever.x)*.14)).limit_length(.49)
	_snap = Vector3.UP.cross(push)*(.026 if head else .006)
	if head:
		_snap += (hit-rig.get_bone_global_pose(j.Neck).origin).cross(push)*.043
	_snap = _snap.limit_length(.72)
	if motion.resistant:
		_turn = (_turn*.39).limit_length(.21)
		_snap = (_snap*.31).limit_length(.18)
		_joint_turn *= .51

# An unarmed contact checks the struck joint quickly. Limit the turn
# so the hips and the heavy opponent's footing still carry the attack.
func check_punch(side:float,head:bool) -> void:
	_close_punch = true
	if head:_snap = (_snap+Vector3(.0,side*.17,.045*side)).limit_length(.29)
	else:_turn = (_turn+Vector3(0.,side*.1,0.)).limit_length(.22)

# Damped angular pulses about the actual local joint axes. Pose is
# rebuilt from the live gait each tick so no impulses accumulate as drift.
func apply(motion:Gait,dt:float) -> void:
	if elapsed>=.72: return
	elapsed += dt
	var t := elapsed
	var body_wave := sin(13.*t)*exp(-5.3*t)*1.61
	var head_wave := sin(19.*t)*exp(-6.9*t)*1.58
	if motion.resistant:
		body_wave = Gait.pulse(t,.068,.102,.41) if _close_punch else Gait.pulse(t,.14,.16,.55)
		head_wave = Gait.pulse(t,.041,.078,.32) if _close_punch else Gait.pulse(t,.095,.125,.43)
	var rig:Skeleton3D = motion.rig
	var j:Dictionary = motion.joints
	var tail:=1.-smoothstep(0.,HANDOFF,t)
	_pose_turn=(_carry_turn*tail+_turn*body_wave).limit_length(.68)
	_pose_snap=(_carry_snap*tail+_snap*head_wave).limit_length(.72)
	_rotate(rig,j.Lumbar,_pose_turn*.33)
	_rotate(rig,j.Spine,_pose_turn*.42)
	_rotate(rig,j.Chest,_pose_turn*.25)
	_rotate(rig,j.Neck,_pose_snap*.41)
	_rotate(rig,j.Head,_pose_snap*.59)
	_arms.clear()
	if tail>0.:
		for joint in _carry_arms:_arms[joint]=_carry_arms[joint]*tail
	if _arm>=0:
		var residual:Vector3=_arms.get(_arm,Vector3.ZERO)
		_arms[_arm]=(residual+_joint_turn*head_wave).limit_length(.69)
	for joint in _arms:_rotate(rig,joint,_arms[joint])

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
