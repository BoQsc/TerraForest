# SPDX-License-Identifier: 0BSD
extends RefCounted
## Trusted local script paths only. Neither player saves nor downloaded
## packages can supply a path. ResourceLoader also sees exported remaps.
const Provider = preload("res://addons/player_runtime/view_provider.gd")
const PATHS := {
	"lab": "res://addons/addon_character_calibration/player_view.tscn",
	"original": "res://addons/tf_player_view_old/player_view.gd",
}
const LABELS := {"original": "Original (legacy)", "lab": "Survivor"}
const DEFAULT := "lab"
const DISPLAY := "res://addons/addon_character_calibration/anatomy/survivor_display.gd"
signal changed(provider:String)

static func display_script(id:=DEFAULT) -> Script:
	if id!="lab" or not ResourceLoader.exists(DISPLAY): return null
	var script:=load(DISPLAY) as Script
	return script if script and script.can_instantiate() and script.available() else null

static func world_display(id:=DEFAULT) -> Node3D:
	if id=="original":
		var legacy:Node3D=load("res://addons/characters/runtime/human_view.gd").new()
		legacy.prewarm_handgun=false
		return legacy
	var display:=display_script(id)
	return display.new() if display else null

static func world_layers(node:Node) -> void:
	# Other people remain visible through the observer's first-person mask.
	if node is GeometryInstance3D:node.layers=(node.layers&~(1<<19))|1
	for child:Node in node.get_children():world_layers(child)

const FLAG := "--player-view="
const DEFAULT_FIXED_FOV := 61
const MIN_FOV := 55
const MAX_FOV := 95
var fov_locked := false
var fixed_fov := DEFAULT_FIXED_FOV
var installed: Array[String] = []
var active := "":
	set(value):
		if value==active:return
		active=value
		if not active.is_empty():changed.emit(active)
var message := ""
var settings_path := ""

func open(args: PackedStringArray, path: String) -> Provider:
	installed.clear()
	active = ""
	message = ""
	fov_locked = false
	fixed_fov = DEFAULT_FIXED_FOV
	for id: String in PATHS:
		if ResourceLoader.exists(PATHS[id]): installed.append(id)
	for arg in args:
		if arg.begins_with(FLAG):
			settings_path = ""
			var requested := arg.trim_prefix(FLAG)
			if requested == "calibrated": requested = "lab"
			var explicit := create(requested)
			if explicit == null:
				message = "Requested player view '%s' is unavailable." % requested
			else:
				active = requested
			return explicit
	settings_path = path
	var config := ConfigFile.new()
	var preferred := DEFAULT
	if not path.is_empty() and config.load(path) == OK:
		var locked: Variant = config.get_value("camera", "lock_fov", false)
		var degrees: Variant = config.get_value("camera", "fixed_fov", DEFAULT_FIXED_FOV)
		if locked is bool: fov_locked = locked
		if degrees is int: fixed_fov = clampi(degrees, MIN_FOV, MAX_FOV)
		preferred = str(config.get_value("camera", "player_view", preferred))
		if preferred == "calibrated": preferred = "lab"
	# Original is opt-in. A missing package may never change the art silently.
	var choices := [DEFAULT]
	if preferred=="original":choices.push_front(preferred)
	for id: String in choices:
		var provider := create(id)
		if provider == null: continue
		active = id
		if preferred != active:
			message = "Saved view unavailable. Using %s." % LABELS[id]
		return provider
	message = "Survivor is unavailable. Install it or explicitly select Original (legacy)."
	return null

func create(id: String) -> Provider:
	if id not in installed or not ResourceLoader.exists(PATHS[id]): return null
	if id==DEFAULT and display_script(id)==null:return null
	var source := ResourceLoader.load(PATHS[id])
	if source is PackedScene:
		if not source.can_instantiate(): return null
		var provider := Provider.new()
		provider.character_scene = source
		return provider
	var script := source as Script
	if script == null or not script.can_instantiate() or script.get_base_script() != Provider:
		return null
	return script.new() as Provider

func save(id: String) -> Error:
	if id not in installed: return ERR_UNAVAILABLE
	return _save_camera({"player_view": id})

func set_fov_lock(locked: bool, degrees: int) -> Error:
	degrees = clampi(degrees, MIN_FOV, MAX_FOV)
	var error := _save_camera({"lock_fov": locked, "fixed_fov": degrees})
	if error == OK:
		fov_locked = locked
		fixed_fov = degrees
	return error

func _save_camera(values: Dictionary) -> Error:
	if settings_path.is_empty(): return OK
	var config := ConfigFile.new()
	var error := config.load(settings_path)
	if error != OK and error != ERR_FILE_NOT_FOUND: return error
	for key in values: config.set_value("camera", key, values[key])
	return config.save(settings_path)
