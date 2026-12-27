# SPDX-License-Identifier: 0BSD
# The study survivor owns one set of fitted hands. Only the comparison
# yard knows about key bindings. Mounts and item changes need no input.
extends RefCounted

const Rest=preload("hand_rest.gd")
const IndexFit=preload("index_fit.gd")
const Hatchet=preload("hatchet.gd")
const HandStandard=preload("hand_standard.gd")
enum Pose { LEGACY, FIRST_05B, INDEX, CURRENT }

var rest:Rest
var original:Mesh
var index:Mesh
var current:Mesh
var selected:=Pose.CURRENT
var hatchet:=Hatchet.new()
var shared_carry:=true
var _layout:IndexFit.GripSkin
var _standard:HandStandard

# Both the shaft grip and intermediate poses use this survivor's originals.
# Defer the fit until a presenter actually needs to pose an object.
func right_hand()->HandStandard:
	if not _standard:
		_standard=HandStandard.new(current,hatchet.grip_mesh(current,null),_layout)
	return _standard

func _init(body:Node3D)->void:
	rest=Rest.new(body.parts.HandL.mesh,body.open_right_hand(),Rest.paired_review(),Rest.mirror_trial)
	original=rest.right
	var fit:=IndexFit.new()
	index=fit.build(original)
	current=fit.thumb_skin(index)
	if Rest.mirror_trial:rest.use_reflected_skin(current,fit.grip_skin)
	_layout=fit.grip_skin
	body.grip_skin=_layout
	select(body,Pose.CURRENT)

func select(body:Node3D,pose:Pose)->void:
	selected=pose
	match pose:
		Pose.FIRST_05B:rest.right=original
		Pose.INDEX:rest.right=index
		Pose.CURRENT:rest.right=current
	body.empty_pose=null if pose==Pose.LEGACY else rest

func equip(body:Node3D,item:int,tool:MeshInstance3D)->void:
	if body.human and (item==2 or (shared_carry and Hatchet.HANDLES.has(item))):
		hatchet.reset(item,shared_carry and body.local_view and body.reach>=.999)
		body.carry_pose=hatchet
		tool.transform=Hatchet.rack_attachment(item,tool.mesh.get_aabb().get_longest_axis_size())
		# The square assembly handle has a wider corner than the hatchet.
		if item==4 and HandStandard.fitted:tool.position+=Vector3(0,.004,.0005)
	else:
		body.carry_pose=null
