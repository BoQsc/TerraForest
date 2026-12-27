# SPDX-License-Identifier: 0BSD
extends RefCounted
# Immutable for the lifetime of a world/worker; reset only after its teardown.
const KEY="terraforest/session_arguments"
const OFFSCREEN="terraforest/offscreen_session"
const STILLWOOD := "res://addons/stillwood/world.gd"
const LEGACY_AUDIO := "res://addons/audio_runtime/world_audio.gd"
static func arguments()->PackedStringArray:
	return ProjectSettings.get_setting(KEY,OS.get_cmdline_user_args())
static func set_arguments(value:PackedStringArray,offscreen:bool=false)->void:
	ProjectSettings.set_setting(KEY,value.duplicate());ProjectSettings.set_setting(OFFSCREEN,offscreen)
# Resolve the same choice for startup, weapons and the world adapter.
static func audio_path() -> String:
	var args := arguments()
	var raw := OS.get_cmdline_user_args()
	if "--no-audio" in args or "--no-audio" in raw or not ProjectSettings.get_setting("terraforest/audio",true):
		return ""
	if "--legacy-audio" in args or "--legacy-audio" in raw: return LEGACY_AUDIO
	return STILLWOOD

static func reset()->void:
	ProjectSettings.set_setting(KEY,null);ProjectSettings.set_setting(OFFSCREEN,null)
static func user_arguments(command:PackedStringArray)->PackedStringArray:
	var separator:=command.find("--")
	return command.slice(separator+1) if separator>=0 else PackedStringArray()
