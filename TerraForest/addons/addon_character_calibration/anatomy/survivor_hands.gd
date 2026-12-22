# SPDX-License-Identifier: 0BSD
# The study survivor owns one set of fitted hands. Only the comparison
# yard knows about key bindings. Mounts and item changes need no input.
extends RefCounted

const Rest=preload("hand_rest.gd")
const IndexFit=preload("index_fit.gd")
const Hatchet=preload("hatchet.gd")
enum Pose { LEGACY, FIRST_05B, INDEX, CURRENT }

var rest:Rest
var original:Mesh
var index:Mesh
var current:Mesh
var selected:=Pose.CURRENT
var hatchet:=Hatchet.new()

func _init(body:Node3D)->void:
	rest=Rest.new(body.parts.HandL.mesh,body.open_right_hand())
	original=rest.right
	var fit:=IndexFit.new()
	index=fit.build(original)
	current=fit.thumb_skin(index)
	body.grip_skin=fit.grip_skin
	select(body,Pose.CURRENT)

func select(body:Node3D,pose:Pose)->void:
	selected=pose
	match pose:
		Pose.FIRST_05B:rest.right=original
		Pose.INDEX:rest.right=index
		Pose.CURRENT:rest.right=current
	body.empty_pose=null if pose==Pose.LEGACY else rest

func equip(body:Node3D,item:int,tool:MeshInstance3D)->void:
	if body.human and item==2:
		hatchet.reset()
		body.carry_pose=hatchet
		tool.transform=Hatchet.attachment(tool.mesh.get_aabb().get_longest_axis_size())
	else:
		body.carry_pose=null
