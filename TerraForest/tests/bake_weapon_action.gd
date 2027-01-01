# SPDX-License-Identifier: 0BSD
# Extract only the existing Survivor action clock. This is a specialist
# motion bake, separate from the catalog's approved presentation inputs.
extends SceneTree

const SOURCE := "res://addons/characters/runtime/px9/PX9_Eclipse_FP.glb"
const OUTPUT := "res://addons/addon_character_calibration/anatomy/firearm_action.scn"
const Mount=preload("res://addons/characters/runtime/px9/item_mount.gd")
const Tracks=preload("res://addons/addon_character_calibration/anatomy/firearm_motion.res")

func _initialize()->void:
	var hash:=FileAccess.get_sha256(SOURCE)
	if not hash or hash!=Tracks.get_meta("PX9_Eclipse_FP_glb",""):
		printerr("Revalidate the Survivor movement tracks before rebuilding the mechanism")
		quit(1)
		return
	var rig:Node3D=load(SOURCE).instantiate()
	for mesh:MeshInstance3D in rig.find_children("*","MeshInstance3D",true,false):mesh.free()
	rig.scene_file_path=""
	var clips:=Mount.find_player(rig).get_animation_list()
	var scene:=PackedScene.new()
	var ok:=scene.pack(rig)==OK
	rig.free()
	scene.set_meta("motion_source",hash)
	var path:=OUTPUT
	var publish:="--publish" in OS.get_cmdline_user_args()
	if publish and ok:
		var uid:String=get_script().resource_path+".uid"
		if not FileAccess.file_exists(uid):FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
		path=OUTPUT+".pending.scn"
		ok=ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)==OK
	if ok and ResourceLoader.exists(path) and ResourceLoader.get_dependencies(path).is_empty():
		var saved:=load(path) as PackedScene
		var copy:=saved.instantiate()
		ok=saved.get_meta("motion_source","")==hash and Mount.find_player(copy).get_animation_list()==clips and Mount.find_skeleton(copy)!=null and copy.find_children("*","MeshInstance3D",true,false).is_empty()
		copy.free()
	else:ok=false
	if publish and path!=OUTPUT:
		if ok:ok=DirAccess.rename_absolute(ProjectSettings.globalize_path(path),ProjectSettings.globalize_path(OUTPUT))==OK
		if not ok:DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	if ok:print("ACTION CLOCK verified ",clips.size()," clips ",FileAccess.get_sha256(OUTPUT))
	else:printerr("Failed to verify self-contained motion clock")
	quit(0 if ok else 1)
