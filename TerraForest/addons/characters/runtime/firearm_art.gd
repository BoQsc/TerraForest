# SPDX-License-Identifier: 0BSD
# Weapon mechanisms are shared by both character providers.
extends RefCounted

const PX9_PATH="res://addons/characters/runtime/px9/item_px9.json"
const PX9_RELOAD_SPEED:=1.25

static func pistol_action(action:String,handgun_empty:bool)->String:
	return {"Reload":"reload_empty" if handgun_empty else "reload","Fire":"aim_fire_last" if handgun_empty else "aim_fire","HipFire":"fire_last" if handgun_empty else "fire"}.get(action,action)

static func empty_clips(weapon:Node3D,definition:Dictionary)->void:
	# Keep authored human locomotion and weapon-root motion while freezing the
	# mechanical parts in their authored locked-open pose. Source assets stay intact.
	var player:AnimationPlayer=weapon.find_children("*","AnimationPlayer",true,false)[0]
	var names:={}
	for name in player.get_animation_list():names[String(name).get_slice("/",String(name).get_slice_count("/")-1)]=name
	var empty:Animation=player.get_animation(names["FP_PX9_ECLIPSE_Idle_Empty"])
	var library:=AnimationLibrary.new()
	var additions:Array=[]
	for action:Dictionary in definition.actions:
		if action.id not in ["walk","run","jump"]:continue
		var animation:Animation=player.get_animation(names[action.item_clip]).duplicate(true)
		for track in range(animation.get_track_count()-1,-1,-1):
			var path:=animation.track_get_path(track)
			if path.get_subname_count()!=1 or String(path.get_subname(0))!="weapon_root":animation.remove_track(track)
		for track in empty.get_track_count():
			var path:=empty.track_get_path(track)
			if path.get_subname_count()==1 and String(path.get_subname(0))=="weapon_root":continue
			empty.copy_track(track,animation)
			var added:=animation.get_track_count()-1
			for key in range(animation.track_get_key_count(added)-1,0,-1):animation.track_remove_key(added,key)
			animation.track_set_key_time(added,0,0)
		var name:String=action.id+"_empty";library.add_animation(name,animation)
		var variant:Dictionary=action.duplicate(true);variant.id=name;variant.item_clip="px9_empty/"+name
		if not variant.return_action.is_empty():variant.return_action="idle_empty"
		additions.append(variant)
	player.add_animation_library("px9_empty",library);definition.actions.append_array(additions)

static func pistol_flash(weapon:Node3D)->Node3D:
	var skeleton:Skeleton3D=weapon.find_children("*","Skeleton3D",true,false)[0]
	var socket:=BoneAttachment3D.new();socket.name="PX9Muzzle";socket.bone_name="muzzle_socket"
	skeleton.add_child(socket)
	var handgun_flash:=preload("res://addons/characters/runtime/muzzle_flash.gd").new()
	# Supplied socket's -X follows the bore; the reusable effect points along +Z.
	handgun_flash.basis=Basis(Vector3(0,-1,0),Vector3(0,0,1),Vector3(-1,0,0))
	socket.add_child(handgun_flash)

	return handgun_flash

static func flash(handgun_flash:Node3D)->void:
	var socket:=handgun_flash.get_parent() as BoneAttachment3D
	socket.get_skeleton().force_update_all_bone_transforms();socket.on_skeleton_update()
	handgun_flash.fire()

static func ranger_flash(equipment:Node3D)->MeshInstance3D:
	var rifle_flash:=MeshInstance3D.new();rifle_flash.name="Equipment_Ranger_Flash"
	var flash:=SphereMesh.new();flash.radius=.022;flash.height=.10;flash.radial_segments=8;flash.rings=3
	var glow:=StandardMaterial3D.new();glow.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;glow.albedo_color=Color(1,.77,.24);flash.material=glow
	rifle_flash.mesh=flash;rifle_flash.position=Vector3(0,.127,.61);rifle_flash.rotation.x=PI/2;equipment.add_child(rifle_flash)
	return rifle_flash
