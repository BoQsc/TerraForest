# SPDX-License-Identifier: 0BSD
extends HBoxContainer
## The stamp belongs to the gameplay HUD, including its visibility and layer.
const Presentation = preload("fullscreen_policy.gd")
const SETTING := "show_build_stamp"
var caption := Label.new()
var modified := Label.new()

func attach(hud: CanvasLayer, menu: Node) -> void:
	name = "BuildStamp"
	hud.add_child(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	alignment = BoxContainer.ALIGNMENT_END
	offset_left = -405
	offset_right = -25
	offset_top = 10
	offset_bottom = 32
	add_theme_constant_override("separation", 7)
	for label: Label in [caption, modified]:
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_font_size_override("font_size", 15)
		label.add_theme_constant_override("outline_size", 4)
		label.add_theme_color_override("font_outline_color", Color(0.01, 0.03, 0.04, 0.85))
		add_child(label)
	caption.add_theme_color_override("font_color", Color("e2eceb"))
	modified.add_theme_color_override("font_color", Color("ffbf55"))
	modified.text = "·  MODIFIED"
	var identity := get_node("/root/BuildIdentity")
	identity.resolved.connect(_refresh)
	_refresh(identity.revision)

	var settings := ConfigFile.new()
	var path := Presentation.settings_path()
	if not path.is_empty() and settings.load(path) == OK:
		visible = settings.get_value("graphics", SETTING, true) == true
	var toggle := CheckButton.new()
	toggle.name = "ShowBuildStamp"
	toggle.text = "Show commit date, time and revision on HUD"
	toggle.tooltip_text = "Time uses the committer's time zone. MODIFIED means the checkout had local changes at launch or export."
	toggle.set_pressed_no_signal(visible)
	toggle.toggled.connect(func(enabled: bool):
		var error := _save(enabled)
		if error == OK:
			visible = enabled
		else:
			toggle.set_pressed_no_signal(visible)
			menu.session_message.text = "Could not save the HUD setting. " + error_string(error))
	menu.pages["Graphics"].add_child(toggle)

func _refresh(revision: String) -> void:
	var fields := revision.split(" ")
	var date_time := fields[1].left(16).replace("T", " ") if fields.size() == 3 else "Build"
	var short_hash := fields[0].left(8) if fields.size() == 3 else "UNKNOWN"
	caption.text = "%s  ·  %s" % [date_time, short_hash]
	modified.visible = fields.size() == 3 and fields[2] == "modified"

func _save(enabled: bool) -> Error:
	var path := Presentation.settings_path()
	if path.is_empty():
		return OK
	var settings := ConfigFile.new()
	var error := settings.load(path)
	if error != OK and error != ERR_FILE_NOT_FOUND:
		return error
	settings.set_value("graphics", SETTING, enabled)
	return settings.save(path)
