# SPDX-License-Identifier: 0BSD
extends "res://addons/world_runtime/sound_observer.gd"
## Local playback for the listener and nearby replicated characters.
const Runtime = preload("res://addons/audio_runtime/audio_runtime.gd")
const KainoMap = preload("res://addons/audio_runtime/kaino_audition_map.gd")
const EVENT_LOG := "user://audio_events.log"
const LOG_LIMIT := 262144
const RELOAD_SECONDS := 1.0
var bed := 0
var bed_gain := -60.0
var mapping_path := KainoMap.DEFAULT_SELECTION
var mapping_stamp := -1
var base_files: Dictionary = {}
var reload_seconds := 0.0
## The generic event has no sound of its own: it stays silent until assigned,
## instead of borrowing a footstep from another material.
const REQUIRES_ASSIGNMENT := ["world.break.block"]
const REPEAT_MS := 90
var assigned: Dictionary = {}
var last_event_ms: Dictionary = {}

func initialize() -> void:
	initialized = true
	audio = Runtime.new(); audio.name = "Playback"; add_child(audio)
	if not audio.prepare(Runtime.Catalog.enabled_paths("user://mods/enabled.cfg", game.get("package_registry"))):
		# Reject the external set atomically, then retain the bundled default.
		push_warning("Audio packs rejected: " + str(audio.catalog.diagnostics))
		var builtin := "res://addons/audio_runtime/packs/nox/pack.audio.module.json"
		audio.prepare(PackedStringArray([builtin]) if FileAccess.file_exists(builtin) else PackedStringArray())
	for id: String in audio.catalog.sounds:
		base_files[id] = (audio.catalog.sounds[id] as Dictionary).get("files", []).duplicate()
	reload_mapping(true)
	_attach_world()

func _audio_label() -> String:
	return "Environment and footsteps"

func reset_world() -> void:
	bed = 0
	bed_gain = -60
	super.reset_world()

func tick() -> void:
	if not is_instance_valid(game): return
	if not initialized:
		if game.get("startup_complete") == true and game.session_menu.built: initialize()
		return
	if epoch != game.terrain.epoch: reset_world()
	audio.listener = game.camera.global_position
	reload_seconds += timer.wait_time
	if reload_seconds >= RELOAD_SECONDS:
		reload_seconds = 0.0
		reload_mapping()
	if not active() or not audio.enabled:
		if not suspended: reset_world()
		suspended = true; return
	if suspended: last_position = game.player.global_position; cadence.reset()
	suspended = false
	if not pending.is_empty() and Time.get_ticks_msec() - pending.started > 100: pending.clear()
	var position: Vector3 = game.player.global_position
	var travelled := Vector2(position.x - last_position.x, position.z - last_position.z).length()
	last_position = position
	var speed := Vector2(game.player.velocity.x, game.player.velocity.z).length()
	if cadence.advance(travelled, speed, not game.fly and not game.world_vehicle.driving and not game.player.has_meta("_tf_session_carrier") and game.player.is_on_floor()):
		footstep(position, "run" if speed > 7 else "walk")
	if not _avatars.is_empty(): _remote_steps()
	soundscape_seconds += timer.wait_time
	if soundscape_seconds >= .25:
		soundscape_seconds = fmod(soundscape_seconds, .25); soundscape()

func _contact(surface: String, point: Vector3, gait: String, _local: bool) -> void:
	audio.emit_event("movement.footstep", {"position": point, "surface": surface, "gait": gait})

## One event at one position, played through the audition-mapped catalog. Every
## emit is logged with the file it resolved to, so a silent event is visible.
## local events belong to the player's own action: they play at the listener so
## the volume never depends on how far the hit was. Events caused elsewhere
## pass local = false and keep their world position for distance falloff.
func play_event(id: String, point: Vector3, local: bool = true) -> void:
	if audio == null or not point.is_finite(): return
	if id in REQUIRES_ASSIGNMENT and not assigned.has(id):
		note("event %s skipped: no assigned sound" % id)
		return
	var now := Time.get_ticks_msec()
	if now - int(last_event_ms.get(id, -1000000)) < REPEAT_MS: return
	last_event_ms[id] = now
	var row: Dictionary = audio.catalog.sounds.get(id, {})
	var files: Array = row.get("files", [])
	note("event %s -> %s%s%s" % [id, str(files[0]) if not files.is_empty() else "unresolved", "" if audio.enabled else " (audio disabled)", " (local)" if local else " (positional)"])
	if not audio.enabled: return
	audio.emit_event(id, {"position": audio.listener if local else point})

func stop_sound(id: String) -> void:
	if audio != null: audio.stop_sound(id)

func note(text: String) -> void:
	var path := ProjectSettings.globalize_path(EVENT_LOG)
	if FileAccess.file_exists(path) and FileAccess.get_file_as_string(path).length() > LOG_LIMIT:
		DirAccess.remove_absolute(path)
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	if file == null: file = FileAccess.open(path, FileAccess.WRITE)
	if file == null: return
	file.seek_end()
	file.store_line("%s  %s" % [Time.get_time_string_from_system(), text])
	file.close()

## The audition selection is re-read while the world runs, so an assignment
## takes effect without restarting anything.
func reload_mapping(force: bool = false) -> int:
	if audio == null: return 0
	var stamp := FileAccess.get_modified_time(mapping_path)
	if not force and stamp == mapping_stamp: return 0
	mapping_stamp = stamp
	for id: String in base_files:
		var row: Dictionary = audio.catalog.sounds.get(id, {})
		if row.is_empty(): continue
		row["files"] = (base_files[id] as Array).duplicate()
		audio.catalog.sounds[id] = row
	var applied: int = KainoMap.apply(audio.catalog, mapping_path)
	assigned = {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(mapping_path)) if FileAccess.file_exists(mapping_path) else null
	if parsed is Dictionary and parsed.get("selection", {}) is Dictionary:
		for key: Variant in parsed["selection"]: assigned[str(key)] = true
	note("mapping %d entries from %s (stamp %d)" % [applied, mapping_path, stamp])
	return applied

func _flame(point: Vector3) -> int:
	return audio.start_loop("fire.burn", {"position":point})

func _environment(point: Vector3, occupied: bool, sheltered: bool) -> void:
	var target := 0.0 if occupied and not sheltered else -60.0
	bed_gain = move_toward(bed_gain, target, 5.0)
	if bed == 0 and bed_gain > -60: bed = audio.start_loop("ambience.forest", {}, true)
	if bed > 0 and not audio.update_loop(bed, point, bed_gain): bed = 0
	if bed_gain <= -60 and bed > 0: audio.stop(bed); bed = 0
