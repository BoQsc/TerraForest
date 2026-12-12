# SPDX-License-Identifier: 0BSD
extends RefCounted
## Hub preferences in user://hub/settings.json. The tray icon is experimental,
## so it is OFF unless a player opts in.
const PATH:="user://hub/settings.json"
const DEFAULTS:={"tray_enabled":false,"public_host":true,"host_upnp":true,"player_name":""}
static func clean_player_name(value:String)->String:
	var pattern:=RegEx.create_from_string("[^\\p{L}\\p{M}\\p{N} _-]")
	return " ".join(pattern.sub(value.left(22),"",true).split(" ",false))
static func player_name()->String:return clean_player_name(str(read().player_name))
static func player_field()->LineEdit:
	var field:=LineEdit.new()
	field.name="Username"
	field.placeholder_text="Username"
	field.tooltip_text="Name shown to players on this server"
	field.max_length=22
	field.custom_minimum_size=Vector2(230,40)
	field.text=player_name()
	field.text_submitted.connect(func(_value:String)->void:field.release_focus())
	field.focus_exited.connect(func()->void:
		field.text=clean_player_name(field.text)
		var values:=read()
		if field.text!=values.player_name:
			values.player_name=field.text
			write(values))
	field.visibility_changed.connect(func()->void:
		if field.is_visible_in_tree() and not field.has_focus():field.text=player_name())
	return field
static func read()->Dictionary:
	var out:=DEFAULTS.duplicate()
	if not FileAccess.file_exists(PATH):return out
	var parsed:Variant=JSON.parse_string(FileAccess.get_file_as_string(PATH))
	if parsed is Dictionary:
		for key:Variant in parsed:
			if DEFAULTS.has(key):out[key]=parsed[key]
	return out
static func write(values:Dictionary)->void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()))
	var file:=FileAccess.open(PATH,FileAccess.WRITE)
	if file==null:return
	file.store_string(JSON.stringify(values,"\t"))
	file.close()
static func tray_enabled()->bool:
	return bool(read().get("tray_enabled",false))
static func set_tray_enabled(value:bool)->void:
	var values:=read()
	values["tray_enabled"]=value
	write(values)
