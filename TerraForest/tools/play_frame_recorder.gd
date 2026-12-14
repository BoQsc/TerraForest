# SPDX-License-Identifier: 0BSD
extends Node
## Installed only by tests/play_spikes.gd. Each row is a post-draw timestamp,
## including the initial anchor. See play_spikes.py for the interval decoder.

const WIDTH := 24
const PAGE := 128
const LIMIT := 524288
const MAX_PENDING := 8
const NO_WORLD := 1
const LOADING := 2
const ENTRY := 4
const MENU := 8
const INVENTORY := 16
const BACKGROUND := 32
const EXITING := 64
const DRIVING := 128
const MARK := 256
const EDIT := 512
const WRITER_PAGE := 1024

var folder: String
var limit := LIMIT
var rows := 0
var reason := ""
var game: Node
var probe: RefCounted
var viewport: RID
var physics_start := 0
var physics_us := 0
var steps := 0
var process_start := 0
var process_end := 0
var draw_start := 0
var last_time := 0
var last_cycles := -1
var last_observer := 0
var peak_us := 0
var peak_label := ""
var marked := false
var labels := {"": 0}
var new_labels := PackedStringArray([""])
var buffer := PackedInt32Array()
var used := 0
var writer := PageWriter.new()

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = 1000000
	process_physics_priority = 1000000
	var meta := {
		"format": 1, "words": WIDTH, "limit": limit, "pid": OS.get_process_id(),
		"engine": Engine.get_version_info().string, "screen_hz": DisplayServer.screen_get_refresh_rate(),
		"gpu": RenderingServer.get_video_adapter_name(), "size": str(get_window().size),
		"started_utc": Time.get_datetime_string_from_system(true)
	}
	if not _metadata("capture.json", meta) or writer.start(folder) != OK:
		reason = "could not start recorder"
		push_error(reason)
		return
	buffer.resize(WIDTH * PAGE)
	if ClassDB.class_exists("NativeResourceUsage"):
		probe = ClassDB.instantiate("NativeResourceUsage")
	viewport = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport, true)
	get_tree().physics_frame.connect(_physics_begin)
	get_tree().process_frame.connect(_process_begin)
	RenderingServer.frame_pre_draw.connect(_draw_begin)
	RenderingServer.frame_post_draw.connect(_draw_end)

func _metadata(file_name: String, data: Dictionary) -> bool:
	var file := FileAccess.open(folder.path_join(file_name), FileAccess.WRITE)
	if file == null: return false
	var ok := file.store_string(JSON.stringify(data))
	file.close()
	return ok

# Use the existing WorldSession/FrameTrace hook. No profiling switches on
# individual game systems and no new callbacks on normal game launches.
func attach(host: Node) -> void:
	if host.get_viewport() != get_tree().root or reason != "": return
	game = host
	game.terrain.stage_measured.connect(_stage)
	game.tree_exiting.connect(_detach, CONNECT_ONE_SHOT)

func _detach() -> void:
	game.terrain.stage_measured.disconnect(_stage)
	game = null

func _stage(label: String, ms: float) -> void:
	if ms * 1000.0 > peak_us:
		peak_us = roundi(ms * 1000.0)
		peak_label = label

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F12 and event.ctrl_pressed and event.shift_pressed:
		marked = true

func _physics_begin() -> void:
	physics_start = Time.get_ticks_usec()
	steps += 1

func _physics_process(_delta: float) -> void:
	if physics_start:
		physics_us += Time.get_ticks_usec() - physics_start
		physics_start = 0

func _process_begin() -> void:
	process_start = Time.get_ticks_usec()

func _process(_delta: float) -> void:
	process_end = Time.get_ticks_usec()

func _draw_begin() -> void:
	draw_start = Time.get_ticks_usec()

func _draw_end() -> void:
	var now := Time.get_ticks_usec()
	var cycles: int = probe.thread_work()[0] if probe != null else -1
	var flags := MARK if marked else 0
	var pos := Vector3.ZERO
	var residents := -1
	if not is_instance_valid(game):
		flags |= NO_WORLD
	elif game.shutdown_requested:
		flags |= EXITING
	elif not game.startup_complete:
		flags |= LOADING
	else:
		if game.loading_active: flags |= LOADING
		if game.player_view.entry.blocks_actions(): flags |= ENTRY
		if game.session_menu.visible_ui(): flags |= MENU
		if game.player_hud.inventory_open: flags |= INVENTORY
		if not game.app_focused: flags |= BACKGROUND
		if game.world_vehicle.driving: flags |= DRIVING
		if game.terrain.pending_edit: flags |= EDIT
		pos = game.player.position
		residents = game.zombies.residents.size()
	if not get_window().has_focus(): flags |= BACKGROUND
	if not labels.has(peak_label) and labels.size() < 512:
		labels[peak_label] = labels.size()
		new_labels.append(peak_label.left(96))
	var valid := last_time > 0 and last_time <= process_start and process_start <= process_end and process_end <= draw_start and draw_start <= now
	var i := used * WIDTH
	buffer[i] = Engine.get_frames_drawn()
	buffer[i+1] = Engine.get_process_frames()
	buffer[i+2] = now & 0xffffffff
	buffer[i+3] = now >> 32
	buffer[i+4] = flags | (WRITER_PAGE if used == 0 and rows > 0 else 0)
	buffer[i+5] = Engine.max_fps
	buffer[i+6] = DisplayServer.window_get_vsync_mode()
	buffer[i+7] = roundi(pos.x * 100)
	buffer[i+8] = roundi(pos.z * 100)
	buffer[i+9] = process_start - last_time if valid else -1
	buffer[i+10] = process_end - process_start if valid else -1
	buffer[i+11] = draw_start - process_end if valid else -1
	buffer[i+12] = now - draw_start if valid else -1
	buffer[i+13] = physics_us
	buffer[i+14] = steps
	buffer[i+15] = labels.get(peak_label, -1)
	buffer[i+16] = peak_us
	buffer[i+17] = roundi(RenderingServer.viewport_get_measured_render_time_gpu(viewport) * 1000)
	buffer[i+18] = roundi((cycles - last_cycles) / 1000.0) if last_cycles >= 0 and cycles >= last_cycles else -1
	buffer[i+19] = int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	buffer[i+20] = int(Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW) + Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION))
	buffer[i+21] = residents
	buffer[i+22] = last_observer
	buffer[i+23] = roundi(RenderingServer.get_frame_setup_time_cpu() * 1000)
	last_cycles = cycles
	last_time = now
	steps = 0
	physics_us = 0
	peak_us = 0
	peak_label = ""
	marked = false
	rows += 1
	used += 1
	if used == PAGE: _submit()
	if rows >= limit: reason = "row limit"
	if reason != "":
		push_warning("Play capture stopped: " + reason)
		queue_free()
	last_observer = Time.get_ticks_usec() - now

func _submit() -> void:
	if not used: return
	buffer.resize(used * WIDTH)
	if not writer.enqueue([buffer, new_labels]): reason = "writer backlog or failure"
	used = 0
	buffer = PackedInt32Array()
	buffer.resize(WIDTH * PAGE)
	new_labels = PackedStringArray()

func _exit_tree() -> void:
	if not writer.worker.is_started(): return
	RenderingServer.frame_post_draw.disconnect(_draw_end)
	RenderingServer.viewport_set_measure_render_time(viewport, false)
	_submit()
	var saved := writer.finish()
	if saved != rows and reason == "": reason = "write failure"
	if not _metadata("done.json", {"observed": rows, "saved": saved, "reason": reason}):
		push_error("Missing play capture completion")

# Keep the thread callable on a separate owner. The engine locks a callable's
# object for the lifetime of Thread.start, including during scene teardown.
class PageWriter extends RefCounted:
	var folder: String
	var worker := Thread.new()
	var wake := Semaphore.new()
	var mutex := Mutex.new()
	var queue: Array = []

	func start(directory: String) -> Error:
		folder = directory
		return worker.start(_write_pages, Thread.PRIORITY_LOW)

	func enqueue(page: Array) -> bool:
		if not worker.is_alive(): return false
		mutex.lock()
		var accepted := queue.size() < MAX_PENDING
		if accepted: queue.append(page)
		mutex.unlock()
		if accepted: wake.post()
		return accepted

	func finish() -> int:
		mutex.lock()
		queue.append([])
		mutex.unlock()
		wake.post()
		return worker.wait_to_finish()

	# The writer owns sealed pages. Never hold the queue lock during conversion
	# or I/O. Closing each batch makes it available for inspection during play.
	func _write_pages() -> int:
		var saved := 0
		while true:
			wake.wait()
			mutex.lock()
			var page: Array = queue.pop_front()
			mutex.unlock()
			if page.is_empty(): break
			var mode := FileAccess.READ_WRITE if saved else FileAccess.WRITE
			if not page[1].is_empty():
				var names := FileAccess.open(folder.path_join("stages.jsonl"), mode)
				if names == null: return -1
				names.seek_end()
				for label: String in page[1]:
					if not names.store_line(JSON.stringify(label)): return -1
				names.close()
			var file := FileAccess.open(folder.path_join("frames.bin"), mode)
			if file == null: return -1
			file.seek_end()
			if not file.store_buffer(page[0].to_byte_array()): return -1
			file.close()
			saved += page[0].size() / WIDTH
		return saved
