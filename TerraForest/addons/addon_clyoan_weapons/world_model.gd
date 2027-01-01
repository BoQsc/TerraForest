# SPDX-License-Identifier: 0BSD
## Apply a published kit to an existing action clock. No shot or ammo events.
extends RefCounted

const Library=preload("res://addons/tf_content/asset_library.gd")
var original:Array[Node3D]=[]
var replacement:Array[MeshInstance3D]=[]
var body:Node3D
var item:int
var magazine:Node3D
var skeleton:Skeleton3D

func prepare(id:int,root:Node3D,mag:Node3D,rig:Skeleton3D) -> void:
	item=id
	body=root
	magazine=mag
	skeleton=rig
	Library.preferences.changed.connect(refresh)
	refresh()

func attach(target:Node3D,mesh:Mesh,label:String) -> MeshInstance3D:
	var part:=MeshInstance3D.new()
	part.name="Published_"+label
	part.mesh=mesh
	target.add_child(part)
	replacement.append(part)
	return part

func mount(kit:Resource) -> bool:
	if not kit:return false
	if skeleton:
		if not kit.has_meta("joints") or not kit.has_meta("skinned"):return false
		var bones:=Skin.new()
		var rest:Transform3D=body.global_transform.affine_inverse()*skeleton.global_transform
		for name:String in kit.get_meta("joints"):
			var joint:=skeleton.find_bone(name)
			if joint<0:
				push_error("Missing published action socket "+name)
				return false
			bones.add_bind(joint,(rest*skeleton.get_bone_global_rest(joint)).affine_inverse())
		var part:=attach(skeleton,kit.get_meta("skinned"),"action")
		part.skin=bones
		part.skeleton=NodePath("..")
	else:
		var parts:Dictionary=kit.get_meta("parts")
		attach(body,parts.body,"body")
		attach(magazine,parts.magazine,"magazine")
	return true

# Instantiate compatibility geometry only when a viewer requests it.
# Both appearances follow the same per-owner animation player, also when a
# saved preference is switched in the middle of a draw or reload.
func mount_original() -> void:
	if skeleton:
		var source:Node3D=load("res://addons/characters/runtime/px9/PX9_Eclipse_FP.glb").instantiate()
		for part:MeshInstance3D in source.find_children("*","MeshInstance3D",true,false):
			part.owner=null
			part.get_parent().remove_child(part)
			skeleton.add_child(part)
			part.skeleton=NodePath("..")
			original.append(part)
		source.free()
	else:
		var model:Node3D=load("res://addons/characters/runtime/assets/Ranger.body.glb").instantiate()
		body.add_child(model)
		original.append(model)
		var mag:Node3D=load("res://addons/characters/runtime/assets/Ranger.magazine.glb").instantiate()
		magazine.add_child(mag)
		original.append(mag)

func refresh() -> void:
	if not is_instance_valid(body):return
	var key:=Library.key_for(item)
	if key!="" and replacement.is_empty() and not mount(Library.art(item)):key=""
	if key=="" and original.is_empty():mount_original()
	if key!="":body.set_meta("asset_id",key)
	elif body.has_meta("asset_id"):body.remove_meta("asset_id")
	for node in original:node.visible=key==""
	for node in replacement:node.visible=key!=""
