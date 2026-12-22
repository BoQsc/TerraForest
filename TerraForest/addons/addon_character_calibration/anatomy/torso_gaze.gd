# SPDX-License-Identifier: 0BSD
# Studio-only gaze study. Original fixation and timing data CC0-1.0.
extends RefCounted

const Portrait=preload("survivor_portrait.gd")
const DURATION:=7.2
const DISTANCE:=2.45
const HEIGHT:=1.00
const ANGLES:=[0.,42.,-78.]
# Time in seconds, then horizontal and vertical fixation in radians.
# Small corrections within a hold are made by the eyes alone.
const FIXATIONS:=[
	Vector3(.39,.075,.026),Vector3(.61,.645,.132),Vector3(1.49,.602,.16),
	Vector3(2.18,-.055,-.104),Vector3(2.63,-.69,-.225),Vector3(3.64,-.62,-.13),
	Vector3(4.49,.042,.062),Vector3(4.97,.398,.018),Vector3(5.77,.302,-.105),
	Vector3(6.23,0.,0.)
]
const BLINKS:=[2.14,4.46]
var _rig:Skeleton3D
var _bones:=PackedInt32Array()
var _rest:Array[Quaternion]=[]
var _lumbar:Quaternion
var _centre:Vector3
var _eye_offset:Vector3
var direction:=Vector2.ZERO
var closure:=0.

func _init(rig:Skeleton3D)->void:
	_rig=rig
	_lumbar=rig.get_bone_global_pose(rig.joints.Lumbar).basis.get_rotation_quaternion()
	for part in ["Spine","Chest","Neck","Head"]:
		var id:int=rig.joints[part]
		_bones.append(id)
		_rest.append(rig.get_bone_global_pose(id).basis.get_rotation_quaternion())
	_eye_offset=Vector3(0.,1.679,-.0755)-rig.origins.Head
	_centre=rig.get_bone_global_pose(rig.joints.Head)*_eye_offset

# Integrate the lab's critically damped response to a step analytically.
# Sampling at arbitrary times keeps every camera and the live loop in sync.
static func _response(age:float,rate:float)->float:
	var x:=maxf(0.,age)*rate
	return 1.-(1.+x)*exp(-x)

func pose(seconds:float)->void:
	var t:=fposmod(seconds,DURATION)
	var target:=Vector2.ZERO
	var previous:=Vector2.ZERO
	var turn:=Vector2.ZERO
	var shoulders:=Vector2.ZERO
	for key in FIXATIONS:
		var age:float=t-key.x
		if age<0.:break
		var goal:=Vector2(key.y,key.z)
		var step:=goal-previous
		target+=step*smoothstep(0.,.052+.22*step.length(),age)
		var change:=goal.move_toward(Vector2.ZERO,.065)-previous.move_toward(Vector2.ZERO,.065)
		turn+=change*_response(age-.052,11.)
		shoulders+=change*_response(age-.14,7.8)
		previous=goal
	# Relax into the same standing pose at the seam.
	var settle:=1.-smoothstep(DURATION-.28,DURATION,t)
	turn*=Vector2(.80,.69)*settle
	shoulders*=Vector2(.154,.085)*settle
	var phase:=TAU*t/DURATION
	var breath:=.012*(1.-cos(phase*2.))*.5
	var sway:=.006*sin(phase)
	var parent:=_lumbar
	for i in 4:
		var angles:Vector3
		match i:
			0:angles=Vector3(breath*.44+shoulders.y*.35,-shoulders.x*.36,sway*.48)
			1:angles=Vector3(breath+shoulders.y,-shoulders.x,sway-.028*shoulders.x)
			2:angles=Vector3(lerpf(shoulders.y,turn.y,.32)+breath*.45,-lerpf(shoulders.x,turn.x,.38),sway-.038*turn.x)
			3:angles=Vector3(turn.y,-turn.x,-.075*turn.x+sway*.5)
		var absolute:=Quaternion.from_euler(angles)*_rest[i]
		_rig.set_bone_pose_rotation(_bones[i],parent.inverse()*absolute)
		parent=absolute
	# Recompute the eye direction from the moving sockets to a fixed
	# point in front of the chest as the head catches up to the gaze.
	var ray:=_rest[3]*(Basis.from_euler(Vector3(target.y,-target.x,0.))*Vector3.FORWARD)
	var head:=_rig.get_bone_global_pose(_bones[3])
	var local:=head.affine_inverse()*(_centre+2.42*ray)-_eye_offset
	direction=Vector2(atan2(local.x,-local.z),atan2(local.y,Vector2(local.x,local.z).length()))
	direction=direction.clamp(Vector2(-.42,-.32),Vector2(.42,.25))
	closure=0.
	for start in BLINKS:
		var age:float=t-start
		closure+=smoothstep(0.,.077,age)*(1.-smoothstep(.111,.241,age))
	Portrait.look(_rig,direction,closure)

static func frame(lens:Camera3D,angle:float)->void:
	var centre:=Vector3(0.,1.35,-.02)
	var offset:=Vector3(0.,.155,-DISTANCE).rotated(Vector3.UP,-deg_to_rad(angle))
	lens.keep_aspect=Camera3D.KEEP_HEIGHT
	lens.look_at_from_position(centre+offset,centre)
	lens.set_perspective(rad_to_deg(2.*atan(.5*HEIGHT/offset.length())),.03,9.)
