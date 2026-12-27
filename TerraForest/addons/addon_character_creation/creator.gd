# SPDX-License-Identifier: 0BSD
extends Control

const Studio = preload("studio.gd")
const Settings = preload("../hub/settings.gd")
const PALETTES := {
    "Eyes": {"Hazel":"928257","Glacier":"9ec8ea","Moss":"93b475","Amber":"edac54","Brown":"985630"},
    "Cap": {"Canvas":"948263","Off":"343d39","Pine":"86ab84","Rust":"ee8964","Slate":"899ebc"},
    "Sleeves": {"Flannel":"897763","Indigo":"678fcc","Fern":"8bb07a","Sand":"e9c987","Ash":"aaaaac"},
    "Trousers": {"Workwear":"70624b","Denim":"688db7","Olive":"949952","Khaki":"eac791","Coal":"555663"}
}
const CREAM := Color("f6f2e4")
const MUTED := Color("b4c3b9")
const ACCENT := Color("e6bd77")
var studio := Studio.new()
var field := LineEdit.new()
var message := Label.new()
var choices := {}
var rows := {}
var profile_path := "user://creator_study.cfg"

func _ready():
    var preview := Control.new()
    add_child(preview)
    preview.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    preview.anchor_right = 0.6
    preview.add_child(studio)
    studio.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    var panel := PanelContainer.new()
    add_child(panel)
    panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
    panel.anchor_left = 0.6
    var style := _box(Color("17211f"))
    style.content_margin_left = 56
    style.content_margin_right = 56
    style.content_margin_top = 38
    style.content_margin_bottom = 38
    panel.add_theme_stylebox_override("panel", style)
    var scroll := ScrollContainer.new()
    scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
    panel.add_child(scroll)
    var stack := VBoxContainer.new()
    stack.size_flags_vertical = SIZE_EXPAND_FILL
    stack.size_flags_horizontal = SIZE_EXPAND_FILL
    stack.add_theme_constant_override("separation", 19)
    scroll.add_child(stack)
    _label(stack, "T E R R A F O R E S T     /     S T U D Y   0 1", 17, ACCENT)
    _label(stack, "Create survivor", 46)
    if not studio.setup():
        _label(stack, "Study model unavailable. See the creator README.", 20)
        return
    var controls := HBoxContainer.new()
    preview.add_child(controls)
    controls.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM)
    controls.offset_left = -290
    controls.offset_right = 290
    controls.offset_top = -86
    controls.offset_bottom = -28
    controls.add_theme_constant_override("separation", 8)
    for i in 3:
        _button(controls, ["Full body","Upper body","Portrait"][i], studio.focus_view.bind(i))
    var hint := _label(preview, "Drag to rotate    /    Scroll to zoom", 20)
    hint.position = Vector2(32,26)
    hint.mouse_filter = MOUSE_FILTER_IGNORE
    _label(stack, "Survivor name", 23, MUTED)
    field.max_length = 22
    field.placeholder_text = "Enter a name"
    field.custom_minimum_size.y = 62
    field.add_theme_font_size_override("font_size", 25)
    field.add_theme_stylebox_override("normal", _box(Color("0e1716")))
    field.text_changed.connect(func(_value): message.text = "")
    field.text_submitted.connect(func(_value): save_profile())
    stack.add_child(field)
    for key in PALETTES:
        var title := HBoxContainer.new()
        stack.add_child(title)
        _label(title, key, 23).size_flags_horizontal = SIZE_EXPAND_FILL
        var selection := _label(title, "", 21, MUTED)
        var row := HBoxContainer.new()
        row.add_theme_constant_override("separation", 12)
        stack.add_child(row)
        rows[key] = [selection, row]
        for i in PALETTES[key].size():
            var option: String = PALETTES[key].keys()[i]
            var swatch := _button(row, "Off" if option == "Off" else "", choose.bind(key, i))
            swatch.tooltip_text = option
            swatch.accessibility_name = key + " " + option
            swatch.custom_minimum_size.y = 55
    var spacer := Control.new()
    spacer.size_flags_vertical = SIZE_EXPAND_FILL
    stack.add_child(spacer)
    var actions := HBoxContainer.new()
    stack.add_child(actions)
    _button(actions, "Randomize", randomize_look)
    _button(actions, "Reset look", reset_look)
    stack.add_child(message)
    message.add_theme_font_size_override("font_size", 19)
    message.add_theme_color_override("font_color", MUTED)
    var save := _button(stack, "Save survivor", save_profile)
    save.custom_minimum_size.y = 68
    save.add_theme_stylebox_override("normal", _box(ACCENT))
    save.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.15)))
    for state in ["font_color","font_hover_color","font_focus_color"]:
        save.add_theme_color_override(state, Color("17211f"))
    load_profile()

func _box(colour: Color, selected := false) -> StyleBoxFlat:
    var box := StyleBoxFlat.new()
    box.bg_color = colour
    box.set_corner_radius_all(5)
    box.content_margin_left = 14
    box.content_margin_right = 14
    if selected:
        box.set_border_width_all(4)
        box.border_color = CREAM
    return box

func _label(parent: Control, caption: String, points: int, colour := CREAM) -> Label:
    var label := Label.new()
    label.text = caption
    label.add_theme_font_size_override("font_size", points)
    label.add_theme_color_override("font_color", colour)
    parent.add_child(label)
    return label

func _button(parent: Control, caption: String, action: Callable) -> Button:
    var button := Button.new()
    button.text = caption
    button.size_flags_horizontal = SIZE_EXPAND_FILL
    button.custom_minimum_size.y = 52
    button.add_theme_font_size_override("font_size", 21)
    button.add_theme_stylebox_override("normal", _box(Color("30403c")))
    button.add_theme_stylebox_override("hover", _box(Color("465953")))
    button.pressed.connect(action)
    parent.add_child(button)
    return button

func choose(key: String, index: int, focus := true):
    var palette: Dictionary = PALETTES[key]
    choices[key] = palette.keys()[index]
    rows[key][0].text = choices[key]
    for i in palette.size():
        var button: Button = rows[key][1].get_child(i)
        var colour := Color(palette.values()[i])
        button.add_theme_stylebox_override("normal", _box(colour, i == index))
        button.add_theme_stylebox_override("hover", _box(colour.lightened(0.1), i == index))
    studio.apply(key, index, Color(palette.values()[index]))
    if focus:
        studio.focus_view({"Eyes":2,"Cap":2,"Sleeves":1,"Trousers":0}[key])
    message.text = ""

func randomize_look():
    for key in PALETTES:
        choose(key, randi_range(0, PALETTES[key].size()-1), false)
    studio.focus_view(0)

func reset_look():
    for key in PALETTES:
        choose(key, 0, false)
    studio.focus_view(0, true)

func save_profile():
    var cleaned := Settings.clean_player_name(field.text)
    if cleaned.is_empty() or cleaned != field.text.strip_edges():
        message.text = "Use letters, numbers, spaces, hyphens or underscores."
        return
    field.text = cleaned
    var config := ConfigFile.new()
    config.set_value("profile", "name", cleaned)
    for key in choices:
        config.set_value("look", key, choices[key])
    message.text = "Saved locally in the creation lab." if config.save(profile_path) == OK else "Could not save this profile."

func load_profile():
    var config := ConfigFile.new()
    var loaded := config.load(profile_path) == OK
    field.text = Settings.clean_player_name(str(config.get_value("profile","name","")))
    for key in PALETTES:
        var index: int = PALETTES[key].keys().find(config.get_value("look", key, ""))
        choose(key, maxi(0, index), false)
    message.text = "Local profile loaded." if loaded else "This profile stays in the creation lab."
