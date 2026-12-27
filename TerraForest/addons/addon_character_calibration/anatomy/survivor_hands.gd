# SPDX-License-Identifier: 0BSD
# One fitted pair for the survivor and all first-person actions.
extends RefCounted

const Rest=preload("hand_rest.gd")
const IndexFit=preload("index_fit.gd")
const Hatchet=preload("hatchet.gd")
const HandStandard=preload("hand_standard.gd")
var rest:=Rest.new()
var current:Mesh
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
	var open:=Rest.fit(body.open_right_hand())
	var fit:=IndexFit.new()
	current=fit.build(open,hatchet.grip_mesh(open,null))
	_layout=fit.grip_skin
	rest.pair(current,_layout)
	body.grip_skin=_layout
	body.empty_pose=rest

func equip(body:Node3D,item:int,tool:MeshInstance3D)->void:
	if body.human and (item==2 or (shared_carry and Hatchet.HANDLES.has(item))):
		hatchet.reset(item,shared_carry and body.local_view and body.reach>=.999)
		body.carry_pose=hatchet
		tool.transform=Hatchet.rack_attachment(item,tool.mesh.get_aabb().get_longest_axis_size())
		# The square assembly handle has a wider corner than the hatchet.
		if item==4 and HandStandard.fitted:tool.position+=Vector3(0,.004,.0005)
	else:
		body.carry_pose=null
