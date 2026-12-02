# SPDX-License-Identifier: 0BSD
extends SceneTree
var folder := "res://reports/px9_grip_review/gameplay_formation02"
var poses_path := "res://reports/px9_grip_review/gameplay_formation02/poses.json"
var game: Node
var candidate_only := false
var use_runtime_toggle := false
func _initialize() -> void:
	run.call_deferred()
func matrix(rows: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(rows[0][0],rows[1][0],rows[2][0]),Vector3(rows[0][1],rows[1][1],rows[2][1]),Vector3(rows[0][2],rows[1][2],rows[2][2])),Vector3(rows[0][3],rows[1][3],rows[2][3]))
func photo(name: String) -> void:
	if candidate_only and name=="baseline":return
	for i in 3: await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image.get_width() > 1280:
		image.resize(1280,roundi(image.get_height()*1280.0/image.get_width()),Image.INTERPOLATE_LANCZOS)
	var bytes := image.save_jpg_to_buffer(.90)
	if candidate_only:
		for quality in [.80,.70,.60,.50]:
			if bytes.size()<=128*1024:break
			bytes=image.save_jpg_to_buffer(quality)
		if bytes.size()>128*1024:
			image.resize(1024,roundi(image.get_height()*1024.0/image.get_width()),Image.INTERPOLATE_LANCZOS)
			bytes=image.save_jpg_to_buffer(.60)
		assert(bytes.size()<=128*1024)
	if bytes.size() > 300*1024: bytes = image.save_jpg_to_buffer(.80)
	if bytes.size() > 300*1024: bytes = image.save_jpg_to_buffer(.70)
	assert(bytes.size() <= 300*1024)
	FileAccess.open(folder.path_join(name+".jpg"),FileAccess.WRITE).store_buffer(bytes)
func finish(code: int) -> void:
	if game != null:
		game.process_mode = Node.PROCESS_MODE_INHERIT
		game.shutdown_requested = true
		await game.terrain.shutdown_after_edits()
		game.free()
	await process_frame
	quit(code)
func run() -> void:
	for argument in OS.get_cmdline_user_args():
		if argument=="--grip-candidate-only":candidate_only=true
		if argument=="--grip-runtime-toggle":use_runtime_toggle=true
		if argument.begins_with("--grip-output="): folder = argument.trim_prefix("--grip-output=")
		if argument.begins_with("--grip-poses="): poses_path = argument.trim_prefix("--grip-poses=")
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	ProjectSettings.set_setting("terraforest/px9_audio_settings_path","")
	game = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.background_fps = 60
	game.player_view.settings_path = ""
	game.first_person_view.settings_path = ""
	game.terrain.backend.disk_cache.enabled = false
	root.add_child(game)
	current_scene = game
	var deadline := Time.get_ticks_msec()+120000
	while (game.loading_active or game.needs_floor_spawn) and Time.get_ticks_msec()<deadline:
		await process_frame
	if game.loading_active or game.needs_floor_spawn:
		push_error("Game world did not become playable")
		await finish(1)
		return
	game.player_view.entry.finish()
	game._clear_motion()
	game.zombies.population_enabled = false
	game.zombies.clear()
	if game.session_menu.developer:
		game.session_menu.toggle_developer()
	game.session_menu.set_open(false)
	if candidate_only:game.player_hud.hide()
	game.app_focused = true
	game.player_view.set_feel_enabled(false,false)
	var inventory: RefCounted = game.player_hud.inventory
	assert(inventory.grant_items(PackedInt64Array([9,1,228,15]),inventory.snapshot().revision).ok)
	assert(game.player_hud.equip_item(9))
	var human: Node3D = game.tool_view.human
	human.handgun_empty = false
	human.px9.request("idle")
	human.px9.motion.seek_seconds(0.0)
	human.px9.motion.pause()
	game.first_person_view.update()
	game.process_mode = Node.PROCESS_MODE_DISABLED
	var skeleton: Skeleton3D = human.model.find_children("*","Skeleton3D",true,false)[0]
	skeleton.force_update_all_bone_transforms()
	var poses: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(poses_path))
	var right := skeleton.find_bone("RightHand")
	var alignment := skeleton.get_bone_global_pose(right)*matrix(poses.baseline.RightHand).affine_inverse()
	var maximum_error := 0.0
	for name: String in poses.baseline:
		var index := skeleton.find_bone(name)
		maximum_error = maxf(maximum_error,skeleton.get_bone_global_pose(index).origin.distance_to((alignment*matrix(poses.baseline[name])).origin))
	print("BASELINE_TRANSFER_MAX_MM ",maximum_error*1000)
	if maximum_error > .005:
		push_error("Baseline transfer differs; refusing a misleading preview")
		await finish(2)
		return
	await photo("baseline")
	var weapon: Node3D = human.px9.item
	var weapon_world := weapon.global_transform
	if use_runtime_toggle:
		human.set_new_eclipse_grip(true)
	else:
		weapon.reparent(human.model,true)
		for name: String in poses.candidate:
			skeleton.set_bone_global_pose_override(skeleton.find_bone(name),alignment*matrix(poses.candidate[name]),1.0,true)
		skeleton.force_update_all_bone_transforms()
		weapon.global_transform = weapon_world
	game.first_person_view.meshes.sync()
	await photo("candidate")
	if (not candidate_only and not FileAccess.file_exists(folder.path_join("baseline.jpg"))) or not FileAccess.file_exists(folder.path_join("candidate.jpg")):
		await finish(3)
		return
	FileAccess.open(folder.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"baseline_transfer_max_mm":maximum_error*1000,"pose":"support_contact08" if use_runtime_toggle else "sections_formation02","runtime_toggle":use_runtime_toggle,"hud_hidden":candidate_only,"camera_fov":game.camera.fov,"runtime_mesh":"Existing game hand mesh; studio-only seam smoothing excluded","world":"Actual temporary gameplay scene; no save"},"  "))
	print("GAME_GRIP_PREVIEW complete")
	await finish(0)
