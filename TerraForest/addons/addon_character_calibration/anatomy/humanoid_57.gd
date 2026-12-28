# SPDX-License-Identifier: 0BSD
# TerraForest humanoid v1. Metres, +Y up, -Z forward, T-pose.
# Independent of survivor art, the locomotion solver and the player camera.
extends Skeleton3D

const PROFILE := &"TerraForest.Humanoid57.v1"
const BONE_COUNT := 57
const SIDES := ["_L", "_R"]
const DIGITS := ["Index", "Middle", "Ring", "Little"]
# The visible finger roots sit beyond the metacarpal heads. The fingers
# bend inside the hand, with the skin between two rays shared by both.
const ROOTS := [Vector3(-.029,.093,-.001), Vector3(-.008,.096,.0005),
	Vector3(.012,.092,-.002), Vector3(.030,.086,-.006)]
const MCP := [Vector3(-.028,.081,-.001), Vector3(-.008,.083,.0005),
	Vector3(.011,.079,-.0015), Vector3(.028,.075,-.005)]
const LENGTHS := [.083, .089, .084, .069]
const FAN := [-.004,-.001,.001,.0035]
const THUMB := [Vector3(-.032,.036,-.006), Vector3(-.056,.067,-.018), Vector3(-.068,.089,-.027)]
const SHOULDER := Vector3(.204,1.45,0.)
# In the second clay study the arm roots move inward. All offsets distal
# to the shoulder stay in local bone space, including the finger bases.
const INSET := .024
const ELBOW := Vector3(.504,1.45,0.)
const WRIST := Vector3(.764,1.45,0.)

var joints := {}
var origins := {}

func _joint(label:String, parent:String, point:Vector3) -> void:
	var id:=add_bone(label)
	joints[label]=id
	origins[label]=point
	var offset:=point
	if parent!="":
		set_bone_parent(id,joints[parent])
		offset-=origins[parent]
	set_bone_rest(id,Transform3D(Basis.IDENTITY,offset))

static func lateral(p:Vector3,s:float) -> Vector3:
	return Vector3(s*p.x,p.y,p.z)

# Use right-hand coordinates on both sides. Local +Y runs toward the
# fingers and +Z is dorsal. Both thumbs must point toward world -Z.
static func hand_point(p:Vector3,s:float) -> Vector3:
	return lateral(WRIST+Vector3(p.y,p.z,0.),s)+Vector3.BACK*p.x

static func _ray(digit:int,t:float) -> Vector3:
	# Subtle inward turn of the distal phalanges even at full extension.
	return ROOTS[digit]+Vector3(FAN[digit]*t*(1.4-.4*t),LENGTHS[digit]*t,
		-.0015*t-.002*t*t-.0008*digit*t)

func build_profile() -> void:
	assert(get_bone_count() == 0)
	set_meta("rig_profile", PROFILE)
	_joint("Root","",Vector3.ZERO)
	_joint("Pelvis","Root",Vector3(0,.98,0))
	_joint("Lumbar","Pelvis",Vector3(0,1.064,.014))
	_joint("Spine","Lumbar",Vector3(0,1.205,.014))
	_joint("Chest","Spine",Vector3(0,1.335,.020))
	_joint("Neck","Chest",Vector3(0,1.495,.014))
	_joint("Head","Neck",Vector3(0,1.593,.006))
	for s in [-1.,1.]:
		var tag:="_L" if s<0 else "_R"
		_joint("Clavicle"+tag,"Chest",Vector3(.034*s,1.449,-.064))
		_joint("UpperArm"+tag,"Clavicle"+tag,lateral(SHOULDER,s))
		_joint("Deltoid"+tag,"Clavicle"+tag,lateral(SHOULDER,s))
		_joint("Forearm"+tag,"UpperArm"+tag,lateral(ELBOW,s))
		_joint("Twist"+tag,"Forearm"+tag,lateral(ELBOW.lerp(WRIST,.46),s))
		_joint("Hand"+tag,"Twist"+tag,lateral(WRIST,s))
		for digit in 5:
			var base:String=DIGITS[digit] if digit<4 else "Thumb"
			var parent:="Hand"+tag
			for i in 3:
				var p:Vector3=THUMB[i]
				if digit<4:
					p=MCP[digit] if i==0 else _ray(digit,[0.,.421,.718][i])
				var label:=base+str(i+1)+tag
				_joint(label,parent,hand_point(p,s))
				parent=label
		_joint("Thigh"+tag,"Pelvis",Vector3(s*.098,.98,0))
		_joint("Shin"+tag,"Thigh"+tag,Vector3(s*.103,.53,-.014))
		_joint("Foot"+tag,"Shin"+tag,Vector3(s*.108,.09,0))
		_joint("Toe"+tag,"Foot"+tag,Vector3(s*.108,.031,-.108))
	reset_bone_poses()
	assert(get_bone_count() == BONE_COUNT)

# Input to this socket is the same wrist-local frame as a fitted prop.
# Skeleton bind axes are identity. Mesh +Y points along the fingers.
static func wrist_socket(right:bool) -> Basis:
	return Basis(Vector3.BACK, Vector3.RIGHT, Vector3.UP) if right else Basis(Vector3.FORWARD, Vector3.LEFT, Vector3.UP)

func socket(bone:String) -> Transform3D:
	var frame := get_bone_global_pose(joints[bone])
	if bone == "Hand_L" or bone == "Hand_R":
		frame.basis *= wrist_socket(bone == "Hand_R")
	return frame

# Accept a different performer with the same named hierarchy and a skin
# bound to its own rest transforms. Use names at public attachment points.
func validate_skin(target:Skeleton3D, skin:Skin) -> String:
	if get_bone_count() != BONE_COUNT or target.get_bone_count() != BONE_COUNT:
		return "Expected 57 bones"
	if not skin or skin.get_bind_count() != BONE_COUNT:
		return "Expected 57 inverse binds"
	for i in BONE_COUNT:
		var label := get_bone_name(i)
		var parent := get_bone_parent(i)
		var rest := target.get_bone_global_rest(i)
		if target.get_bone_name(i) != label or target.get_bone_parent(i) != parent:
			return "Wrong bone or parent at " + label
		if not rest.is_finite() or not rest.basis.is_equal_approx(Basis.IDENTITY):
			return "Invalid bind axes at " + label
		if skin.get_bind_bone(i) != i or not skin.get_bind_pose(i).is_equal_approx(rest.affine_inverse()):
			return "Wrong inverse bind at " + label
	return ""
