# SPDX-License-Identifier: 0BSD
extends SceneTree
## An opt-in main loop for the ordinary Last World browser path, with an
## isolated verification branch used only by run_godot_check.py.
const Recorder = preload("res://tools/play_frame_recorder.gd")
var trace := Recorder.new()

func _initialize() -> void:
	start.call_deferred()

func start() -> void:
	var args := OS.get_cmdline_user_args()
	var fixture := "--temporary" in args
	var location := ""
	for arg in args:
		if fixture and arg.begins_with("--check-evidence-dir="):
			location = arg.trim_prefix("--check-evidence-dir=")
		elif not fixture and arg.begins_with("--play-spikes-run="):
			var stamp := arg.trim_prefix("--play-spikes-run=")
			if stamp.length() == 22 and stamp.is_valid_filename() and stamp.ends_with("Z"):
				location = "res://reports/play_spikes/" + stamp
	if location.is_empty() or FileAccess.file_exists(location.path_join("capture.json")) or not FileAccess.file_exists(location.path_join("run.json")):
		push_error("Missing or reused play recorder receipt")
		trace.free()
		quit(2)
		return
	trace.name = "FrameTrace"
	trace.folder = location
	if fixture: trace.limit = 8192
	root.get_node("WorldSession").add_child(trace)
	if trace.reason != "":
		quit(2)
		return
	if fixture:
		verify(location)
	elif "--continue-last" not in args or change_scene_to_file("res://demo/worlds.tscn") != OK:
		quit(2)

func verify(location: String) -> void:
	var game: Node = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.terrain.backend.disk_cache.enabled = false
	root.add_child(game)
	var deadline := Time.get_ticks_msec() + 70000
	while game.loading_active and Time.get_ticks_msec() < deadline:
		await process_frame
	var ok: bool = not game.loading_active and trace.game == game
	if ok:
		game.player_view.entry.finish()
		if game.session_menu.developer: game.session_menu.toggle_developer()
		game.app_focused = true
		for i in 270:
			await process_frame
			if i in [180, 181]:
				trace.marked = true
				var start_us := Time.get_ticks_usec()
				OS.delay_msec(30 if i == 180 else 55)
				game.terrain.stage_measured.emit("injected fixture delay", (Time.get_ticks_usec() - start_us) / 1000.0)
		await RenderingServer.frame_post_draw
		ok = trace.rows >= 270 and FileAccess.file_exists(location.path_join("frames.bin"))
	game.shutdown_requested = true
	var clean: bool = await game.terrain.shutdown_after_edits()
	game.free()
	await process_frame
	await process_frame
	var count := trace.rows
	trace.free()
	var done: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(location.path_join("done.json")))
	ok = ok and clean and done.saved == count and done.reason == "" and check_frames(location, count)
	if ok: print("PLAY_SPIKES_VERIFIED rows=", count)
	quit(0 if ok else 1)

func check_frames(location: String, count: int) -> bool:
	var data := FileAccess.get_file_as_bytes(location.path_join("frames.bin"))
	var stride := Recorder.WIDTH * 4
	if data.size() != count * stride: return false
	var delays: Array[int] = []
	for i in range(1, count):
		var offset := i * stride
		if data.decode_u32(offset) != data.decode_u32(offset - stride) + 1: return false
		if not data.decode_u32(offset + 16) & Recorder.MARK: continue
		if delays.size() >= 2 or (delays.size() == 1 and delays[0] != i - 1): return false
		var dt := data.decode_u64(offset + 8) - data.decode_u64(offset - stride + 8)
		var injected := data.decode_u32(offset + 64)
		if injected < (29000 if delays.is_empty() else 54000) or dt < injected: return false
		delays.append(i)
	return delays.size() == 2
