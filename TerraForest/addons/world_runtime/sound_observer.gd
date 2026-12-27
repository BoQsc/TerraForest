# SPDX-License-Identifier: 0BSD
@abstract
extends Node3D
## World observations shared by the two playback implementations.
## No bank, decoder or mapping file is loaded here.
const BUSES := ["Effects","Weapons","Ambience","Voices","UI"]
const DEFAULT_WEAPONS_VOLUME := .37
const Cadence = preload("res://addons/audio_runtime/footstep_cadence.gd")
const HELD_TORCH_GAIN_DB := -6.0
var cadence := Cadence.new()
var _avatars: Dictionary = {}
var game: Node
var audio: Node3D
var timer: Timer
var initialized := false
var epoch := -1
var last_position := Vector3.ZERO
var soundscape_seconds := 0.0
var fire_handles: Dictionary = {}
var fire_collections: Array[Node3D] = []
var surfaces: Dictionary = {}
var settings := ConfigFile.new()
var persist_settings := false
var sample_token := 810000000
var pending: Dictionary = {}
var last_surface := ""
var surface_cache: Dictionary = {}
var suspended := false
var material_tokens: Dictionary = {}
var material_token := 820000000
## Sampled ground material per 2 m cell, so digging keeps remembering what the
## ground is made of as the player moves along a slope.
var surface_samples: Dictionary = {}

@abstract func tick() -> void
@abstract func _audio_label() -> String
@abstract func _contact(surface: String, point: Vector3, gait: String, local: bool) -> void
@abstract func _environment(point: Vector3, occupied: bool, sheltered: bool) -> void
@abstract func _flame(point: Vector3) -> int

func attach(host: Node) -> void:
	game = host; name = "WorldAudio"
	timer = Timer.new(); timer.wait_time = 1.0 / 60.0; timer.process_callback = Timer.TIMER_PROCESS_PHYSICS
	timer.timeout.connect(tick); add_child(timer); timer.start()

func _attach_world() -> void:
	persist_settings = not game.temporary_world and not ProjectSettings.get_setting("terraforest/offscreen_session", false)
	if persist_settings: settings.load("user://audio_preferences.cfg")
	audio.set_enabled(bool(settings.get_value("audio", "enabled", true)))
	for bus: String in BUSES: audio.set_volume(bus, bus_volume(bus))
	for key: String in game.structures._models:
		var collection: Node3D = game.structures._models[key]
		var material: String = game.structures.object_definitions.get(key, {}).get("durability", {}).get("material", "")
		surfaces[collection.get_instance_id()] = "metal" if "metal" in key or "iron" in key else ("wood" if material == "wood" or "wood" in key or "floor" in key else "rock")
		if ("fireplace" in key or "standing_torch" in key or "campfire" in key) and fire_collections.size() < 8: fire_collections.append(collection)
	game.terrain.density_ray_received.connect(receive_surface)
	add_controls()
	reset_world()

func bus_volume(bus: String) -> float:
	var fallback := DEFAULT_WEAPONS_VOLUME if bus == "Weapons" else .8
	return clampf(float(settings.get_value("audio", bus, fallback)), 0, 1)

func add_controls() -> void:
	var menu: CanvasLayer = game.session_menu
	if not menu.built: return
	menu.navigation["Audio"] = menu.button(menu.navigation["Graphics"].get_parent(), "Audio", menu.show_page.bind("Audio"))
	menu.navigation["Graphics"].get_parent().move_child(menu.navigation["Audio"], menu.navigation["Graphics"].get_index() + 1)
	var page: VBoxContainer = menu.page("Audio")
	menu.label(page, "Audio").add_theme_font_size_override("font_size", 22)
	var toggle := CheckButton.new(); toggle.text = _audio_label(); toggle.button_pressed = audio.enabled
	toggle.toggled.connect(func(value: bool): audio.set_enabled(value); preference("enabled", value)); page.add_child(toggle)
	for bus: String in BUSES:
		menu.label(page, bus)
		var slider := HSlider.new(); slider.name = bus + "Volume"; slider.min_value = 0; slider.max_value = 1; slider.step = .01
		slider.value = bus_volume(bus); slider.custom_minimum_size.x = 320
		slider.value_changed.connect(func(value: float): audio.set_volume(bus, value); preference(bus, value)); page.add_child(slider)

func preference(key: String, value: Variant) -> void:
	settings.set_value("audio", key, value)
	if persist_settings: settings.save("user://audio_preferences.cfg")

func reset_world() -> void:
	audio.clear(); fire_handles.clear(); pending.clear(); surface_cache.clear(); cadence.reset(); soundscape_seconds = 0
	for row: Dictionary in _avatars.values(): row.previous = Vector3.INF; row.cadence.reset()
	epoch = game.terrain.epoch; last_position = game.player.global_position

func track_avatar(avatar: Node3D) -> void:
	# Only remote visual rigs register. Their replicated positions already
	# include the host motor or the guest's interpolation, never local input.
	var id := avatar.get_instance_id()
	if _avatars.has(id): return
	_avatars[id] = {"node": avatar, "previous": Vector3.INF, "cadence": Cadence.new()}
	avatar.tree_exiting.connect(_forget_avatar.bind(id), CONNECT_ONE_SHOT)

func _forget_avatar(id: int) -> void:
	_avatars.erase(id)
	var key := "torch:" + str(id)
	if fire_handles.has(key):
		audio.stop(fire_handles[key]); fire_handles.erase(key)

func _remote_steps() -> void:
	for row: Dictionary in _avatars.values():
		var avatar: Node3D = row.node
		var point := avatar.global_position
		var previous: Vector3 = row.previous
		var speed := Vector2(avatar.human.motion_velocity.x, avatar.human.motion_velocity.z).length()
		if not avatar.is_visible_in_tree() or not avatar.human.motion_grounded or speed < .1 or point.distance_squared_to(audio.listener) > 24.0 * 24.0:
			row.previous = Vector3.INF; row.cadence.reset(); continue
		row.previous = point
		# Multiple physics frames may sample the same rendered pose.
		if not previous.is_finite() or previous == point: continue
		var distance := Vector2(point.x - previous.x, point.z - previous.z).length()
		if row.cadence.advance(distance, speed, true):
			footstep(point, "run" if speed > 7 else "walk", avatar)

func active() -> bool:
	return game.terrain.world_ready and not game.loading_active and not game.shutdown_requested and game.app_focused and not game.benchmark_enabled and not game.session_menu.pauses_world() and not game.player_view.entry.active and not game.player_life.dead

func footstep(position: Vector3, gait: String, avatar: Node3D = null) -> void:
	var excluded := [game.player.get_rid()]
	if avatar != null and avatar.get_parent() is CharacterBody3D: excluded.append(avatar.get_parent().get_rid())
	var hit: Dictionary = game.structures.blocks.raycast_scene(position + Vector3.UP * .35, position - Vector3.UP * .65, 7, excluded)
	if hit.is_empty(): return
	var surface := "grass" if hit.get("normal", Vector3.UP).y > .8 else "rock"
	var collider: Object = hit.get("collider")
	if collider != null and collider.has_meta("audio_surface"): surface = str(collider.get_meta("audio_surface"))
	elif collider == game.structures.blocks and hit.has("cell"):
		surface = ["rock", "wood", "rock", "metal"][clampi(int(game.structures.blocks.decode_block(game.structures.blocks.get_cell(hit.cell)).material), 0, 3)]
	elif collider != null and surfaces.has(collider.get_instance_id()): surface = surfaces[collider.get_instance_id()]
	var point: Vector3 = hit.position
	if avatar == null and game._player_water_depth() > .05: return
	if game.lakes.depth_at(point + Vector3.UP * .05) > .03: surface = "water"
	# Cached native material improves the next step; playback never waits for it.
	var natural: bool = surface in ["grass", "rock"] and (collider == null or not surfaces.has(collider.get_instance_id())) and collider != game.structures.blocks
	if natural:
		var fallback_surface := surface
		if not surface_cache.is_empty() and surface_cache.revision == game.terrain.native_revision and surface_cache.position.distance_squared_to(point) <= 9:
			surface = surface_cache.surface
		if avatar == null and pending.is_empty():
			sample_token += 1
			pending = {"position": point, "surface": fallback_surface, "started": Time.get_ticks_msec()}
			if not game.terrain.request_density_ray(point + Vector3.UP * .3, point - Vector3.UP * .5, sample_token, 32, true): pending.clear()
	if avatar == null: last_surface = surface
	_contact(surface,point,gait,avatar==null)

func receive_surface(reply: Dictionary) -> void:
	if material_tokens.has(reply.get("token", 0)):
		var asked: Vector3 = material_tokens[reply.get("token", 0)]
		material_tokens.erase(reply.get("token", 0))
		if reply.get("status", "") == "hit" and reply.has("surface_material"):
			var at: Vector3 = reply.get("position", asked)
			var sampled := surface_name(int(reply.surface_material), reply, "dirt")
			var revision := int(reply.get("revision", game.terrain.native_revision))
			surface_samples[sample_key(at)] = {"surface": sampled, "revision": revision}
			surface_cache = {"position": at, "surface": sampled, "revision": revision}
		return
	if pending.is_empty() or game.terrain.epoch != epoch or reply.get("token") != sample_token or reply.get("epoch") != epoch or reply.get("revision") != game.terrain.native_revision: return
	if reply.get("status") != "hit" or not reply.has("surface_material") or reply.position.distance_squared_to(pending.position) > .5: return
	var surface := surface_name(int(reply.surface_material), reply, pending.surface)
	surface_cache = {"position": reply.position, "surface": surface, "revision": reply.revision}
	pending.clear()

func surface_name(material: int, reply: Dictionary, fallback: String) -> String:
	var surface: String = {1: "rock", 2: "wood", 3: "metal", 4: "rock", 8: "metal", 9: "metal", 10: "dirt"}.get(material, fallback)
	if material == 0 and (reply.get("surface_depth", 0) > 1.5 or reply.get("normal", Vector3.UP).y < .65): surface = "rock"
	if material == 0 and float(reply.get("position", Vector3.ZERO).y) > 175 and reply.get("normal", Vector3.UP).y > .8: surface = "snow"
	return surface

## Ask the terrain what the ground is made of before it breaks; the answer lands
## a frame or two later and is reused by material_at().
func prime_material(point: Vector3) -> void:
	if audio == null or not point.is_finite(): return
	material_token += 1
	material_tokens[material_token] = point
	if not game.terrain.request_density_ray(point + Vector3.UP * .3, point - Vector3.UP * .5, material_token, 32, true):
		material_tokens.erase(material_token)

func sample_key(point: Vector3) -> Vector3i:
	return Vector3i((point / 2.0).floor())

## The sampled surface at (or near) a point, empty when nothing fresh is known.
func material_at(point: Vector3) -> String:
	if audio == null or not point.is_finite(): return ""
	var revision: int = game.terrain.native_revision
	var key := sample_key(point)
	for dx: int in [-1, 0, 1]:
		for dz: int in [-1, 0, 1]:
			for dy: int in [-1, 0, 1]:
				var sample: Dictionary = surface_samples.get(key + Vector3i(dx, dy, dz), {})
				if sample.is_empty() or int(sample.get("revision", -1)) != revision: continue
				return str(sample.get("surface", ""))
	if not surface_cache.is_empty() and int(surface_cache.get("revision", -1)) == revision:
		if (surface_cache.get("position", Vector3.ZERO) as Vector3).distance_squared_to(point) <= 9.0:
			return str(surface_cache.get("surface", ""))
	return ""

func soundscape() -> void:
	var point: Vector3 = game.player.global_position
	# Reuse the existing forest cell index: one O(1) occupancy lookup, no tree scan.
	var renderer: Node3D = game.vegetation.renderer
	var cell := Vector2i(floori(point.x / renderer.CELL), floori(point.z / renderer.CELL))
	var occupied: bool = renderer.cells.has(cell) and not renderer.cells[cell].rows.is_empty()
	var roof: Dictionary = game.structures.blocks.raycast_scene(point + Vector3.UP * 1.8, point + Vector3.UP * 14, 7, [game.player.get_rid()])
	_environment(point,occupied,not roof.is_empty())
	var wanted := {}
	# Only collision-resident fires, already selected by native world streaming.
	# Fixed maxima: eight collections, 128 total candidates, eight audible fires.
	var visited := 0
	for collection in fire_collections:
		if visited >= 128: break
		if not is_instance_valid(collection): continue
		var ids: PackedInt64Array = collection.collision_identities()
		for i in mini(ids.size(), 128):
			if visited >= 128: break
			visited += 1
			var transform: PackedFloat32Array = collection.get_instance(ids[i])
			if transform.size() != 12: continue
			var source: Vector3 = collection.to_global(Vector3(transform[9], transform[10], transform[11]) + Vector3.UP * .6)
			if source.distance_squared_to(audio.listener) > 16 * 16 or wanted.size() >= 8: continue
			wanted[str(collection.get_instance_id()) + ":" + str(ids[i])] = source
	var torch: Node3D = game.tool_view.human.torch_effects
	if is_instance_valid(torch) and torch.burning and torch.is_visible_in_tree(): wanted["held-torch"] = torch.global_position
	for id: int in _avatars:
		if wanted.size() >= 8: break
		var flame: Node3D = _avatars[id].node.human.torch_effects
		if is_instance_valid(flame) and flame.burning and flame.is_visible_in_tree() and flame.global_position.distance_squared_to(audio.listener) <= 16 * 16:
			wanted["torch:" + str(id)] = flame.global_position
	for key: String in fire_handles.keys():
		if not wanted.has(key): audio.stop(fire_handles[key]); fire_handles.erase(key)
	for key: String in wanted:
		var gain_db := HELD_TORCH_GAIN_DB if key == "held-torch" or key.begins_with("torch:") else 0.0
		if fire_handles.has(key) and not audio.update_loop(fire_handles[key], wanted[key], gain_db): fire_handles.erase(key)
		if not fire_handles.has(key):
			var handle := _flame(wanted[key])
			if handle > 0:
				fire_handles[key] = handle
				audio.update_loop(handle, wanted[key], gain_db)
