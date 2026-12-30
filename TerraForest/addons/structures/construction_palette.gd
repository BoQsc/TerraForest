# SPDX-License-Identifier: 0BSD
extends CanvasLayer
signal authoring_requested(index:int)
const ShapeCatalog = preload("res://addons/structures/shape_catalog.gd")
const TextInputFocus = preload("res://addons/player_runtime/text_input_focus.gd")
signal selection_requested(field: String,value: int)
signal history_requested(forward: bool)
signal capture_requested(action: String,title: String)
signal supply_requested(item: int)
signal stack_requested(count: int,title: String)
signal settlement_requested(indices: PackedInt32Array,lots: int,width: int,gap: int,seed: int,title: String,streets: int)
signal frontage_requested(lots: int,width: int,gap: int,seed: int,title: String)
signal frontage_sources_requested(indices: PackedInt32Array,lots: int,width: int,gap: int,seed: int,title: String)
signal survey_requested
signal preparation_requested
signal preparation_stop_requested
signal prepared_placement_requested
signal preparation_status_requested
var preparation_status_button: Button
var place_prepared_button: Button
var prepare_button: Button
var stop_preparation_button: Button
var survey_button: Button
var survey_dialog: AcceptDialog
var survey_busy:=false
var frontage_button: Button
var frontage_dialog: AcceptDialog
var _selected_prefab: int=-1
var frontage_streets: SpinBox
var frontage_lots: SpinBox
var frontage_width: SpinBox
var frontage_gap: SpinBox
var frontage_seed: SpinBox
var frontage_mix: CheckBox
var frontage_sources: ItemList
var frontage_name: LineEdit
var frontage_status: Label
var frontage_presets: Array[Button]=[]
var _frontage_assets: Array[Resource]=[]
var stack_count: SpinBox
var stack_button: Button
var supply: OptionButton
var supply_button: Button
var capture_name: LineEdit
var capture_status: Label
var archive_button: Button
var shape: OptionButton
var appearance: OptionButton
var search: LineEdit
var family: OptionButton
var orientation_preview: TextureRect
var assembly_preview: TextureRect
var assembly_hint: Label
var selected_shape:=1
var material: OptionButton
var rotation_choice: OptionButton
var prefab: OptionButton
var panel: PanelContainer
var editor_controls: Array[Control]=[]
func _ready() -> void:
	layer=15
	panel=PanelContainer.new();panel.position=Vector2(1500,36);panel.custom_minimum_size=Vector2(380,0);add_child(panel)
	panel.minimum_size_changed.connect(panel.reset_size)
	var margin:=MarginContainer.new()
	for side in ["left","right","top","bottom"]: margin.add_theme_constant_override("margin_"+side,20)
	panel.add_child(margin)
	var column:=VBoxContainer.new();column.add_theme_constant_override("separation",10);margin.add_child(column)
	var title:=Label.new();title.text="CONSTRUCTION";title.add_theme_font_size_override("font_size",22);column.add_child(title)
	search=LineEdit.new();TextInputFocus.configure(search);search.placeholder_text="Search shape name or ID";search.clear_button_enabled=true;column.add_child(search)
	family=OptionButton.new();family.focus_mode=Control.FOCUS_NONE
	for name: String in ShapeCatalog.FAMILIES: family.add_item(name)
	column.add_child(family)
	shape=_option(column,"Shape",ShapeCatalog.NAMES,"shape")
	shape.add_theme_constant_override("icon_max_width",36)
	search.text_changed.connect(func(_text: String): _filter_shapes())
	family.item_selected.connect(func(_index: int): _filter_shapes())
	var preview_row:=HBoxContainer.new();column.add_child(preview_row)
	orientation_preview=TextureRect.new();orientation_preview.custom_minimum_size=Vector2(96,96);orientation_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;orientation_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;preview_row.add_child(orientation_preview)
	assembly_hint=Label.new();assembly_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;assembly_hint.custom_minimum_size.x=225;assembly_hint.size_flags_horizontal=Control.SIZE_EXPAND_FILL;preview_row.add_child(assembly_hint)
	_filter_shapes()
	material=_option(column,"Material",["Brick","Wood","Concrete","Metal"],"material")
	appearance=_option(column,"Appearance",ShapeCatalog.ORIGINAL_APPEARANCES,"appearance")
	_add_town_yard()
	appearance.tooltip_text="Surface finish. Construction and salvage use the structural material above."
	rotation_choice=_option(column,"Rotation",["0°","90°","180°","270°"],"rotation")
	rotation_choice.tooltip_text="R turns around the vertical axis. Shift+R changes the mounting direction of modular blocks."
	assembly_preview=TextureRect.new();assembly_preview.custom_minimum_size=Vector2(160,100);assembly_preview.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;assembly_preview.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;assembly_preview.tooltip_text="Example assembly: each piece remains an individual building block.";column.add_child(assembly_preview)
	prefab=_option(column,"Prefab",["Single blocks"],"prefab")
	prefab.tooltip_text="Outline: red = blocked; amber = placement checks pending; green = block space clear. Materials are checked when placing."
	var author:=Button.new();author.text="Open selected prefab in workshop";author.focus_mode=Control.FOCUS_NONE;column.add_child(author)
	author.pressed.connect(func():
		if _selected_prefab>=0:authoring_requested.emit(_selected_prefab))
	var editor_start:=column.get_child_count()
	survey_button=Button.new();survey_button.text="Survey ground for selected prefab";survey_button.focus_mode=Control.FOCUS_NONE;column.add_child(survey_button)
	survey_button.pressed.connect(func(): survey_requested.emit())
	preparation_status_button=Button.new();preparation_status_button.text="Reopen site preparation";preparation_status_button.focus_mode=Control.FOCUS_NONE;column.add_child(preparation_status_button);preparation_status_button.hide()
	preparation_status_button.pressed.connect(func(): preparation_status_requested.emit())
	survey_dialog=AcceptDialog.new();survey_dialog.title="Building site survey";add_child(survey_dialog)
	prepare_button=survey_dialog.add_button("Prepare stone foundation",false,"prepare");prepare_button.disabled=true
	place_prepared_button=survey_dialog.add_button("Place prefab on prepared site",false,"place_prepared");place_prepared_button.hide()
	stop_preparation_button=survey_dialog.add_button("Stop after current edit",false,"stop");stop_preparation_button.hide()
	survey_dialog.custom_action.connect(func(action: String):
		if action=="prepare": preparation_requested.emit()
		elif action=="stop": preparation_stop_requested.emit())
	survey_dialog.custom_action.connect(func(action: String):
		if action=="place_prepared": prepared_placement_requested.emit())
	var corners:=HBoxContainer.new();column.add_child(corners)
	for action: String in ["a","b"]:
		var button:=Button.new();button.text="Mark corner "+action.to_upper();button.focus_mode=Control.FOCUS_NONE
		button.pressed.connect(func(): capture_requested.emit(action,""));corners.add_child(button)
	var clear:=Button.new();clear.text="Clear";clear.focus_mode=Control.FOCUS_NONE;clear.pressed.connect(func(): capture_requested.emit("clear",""));corners.add_child(clear)
	capture_status=Label.new();capture_status.text="Aim at a block, then mark each corner.";capture_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;column.add_child(capture_status)
	capture_name=LineEdit.new();TextInputFocus.configure(capture_name);capture_name.placeholder_text="Prefab name";capture_name.max_length=48;column.add_child(capture_name)
	capture_name.text_submitted.connect(func(_text: String): capture_name.release_focus())
	var save:=Button.new();save.text="Capture and save prefab";save.focus_mode=Control.FOCUS_NONE
	save.pressed.connect(func(): capture_requested.emit("save",capture_name.text));column.add_child(save)
	var stack_row:=HBoxContainer.new();column.add_child(stack_row)
	stack_count=SpinBox.new();stack_count.custom_minimum_size=Vector2(130,0);stack_count.min_value=2;stack_count.max_value=32;stack_count.value=4;stack_count.step=1;stack_count.suffix="repeats";stack_row.add_child(stack_count)
	stack_button=Button.new();stack_button.text="Stack selected prefab";stack_button.focus_mode=Control.FOCUS_NONE
	stack_button.pressed.connect(func(): stack_requested.emit(int(stack_count.value),capture_name.text));stack_row.add_child(stack_button)
	frontage_button=Button.new();frontage_button.text="Create streets / settlement from prefabs";frontage_button.focus_mode=Control.FOCUS_NONE;column.add_child(frontage_button)
	frontage_dialog=AcceptDialog.new();frontage_dialog.title="Street and settlement layout";frontage_dialog.ok_button_text="Create and save layout";frontage_dialog.dialog_hide_on_ok=false;add_child(frontage_dialog)
	var frontage_fields:=VBoxContainer.new();frontage_dialog.add_child(frontage_fields)
	frontage_name=LineEdit.new();TextInputFocus.configure(frontage_name);frontage_name.placeholder_text="Settlement name";frontage_name.max_length=48;frontage_fields.add_child(frontage_name)
	var presets:=HBoxContainer.new();frontage_fields.add_child(presets)
	for mixed in [false,true]:
		var button:=Button.new();button.text="Mixed neighborhood" if mixed else "Cottage neighborhood";button.focus_mode=Control.FOCUS_NONE
		button.pressed.connect(_apply_settlement_preset.bind(mixed));presets.add_child(button);frontage_presets.append(button)
	frontage_streets=_number(frontage_fields,"Connected streets",1,8,1,1)
	frontage_lots=_number(frontage_fields,"Buildings per side",1,64,2,1)
	frontage_width=_number(frontage_fields,"Street width (m)",4,64,8,2)
	frontage_gap=_number(frontage_fields,"Building gap / setback (m)",1,32,3,1)
	frontage_seed=_number(frontage_fields,"Layout seed",0,4294967295,1703,1)
	frontage_seed.custom_minimum_size.x=180
	frontage_mix=CheckBox.new();frontage_mix.text="Mix selected building types";frontage_fields.add_child(frontage_mix)
	frontage_sources=ItemList.new();frontage_sources.select_mode=ItemList.SELECT_TOGGLE;frontage_sources.custom_minimum_size=Vector2(500,160);frontage_fields.add_child(frontage_sources)
	frontage_sources.tooltip_text="Click each building type to include or exclude it. List order and seed determine the layout."
	var notice:=Label.new();notice.text="Click building types to include / exclude them.\nBuilding fronts must face local +Z.\nAfter creation: Survey ground, Prepare foundation, then Place prefab.";frontage_fields.add_child(notice)
	frontage_status=Label.new();frontage_status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;frontage_fields.add_child(frontage_status)
	frontage_button.pressed.connect(func():
		frontage_name.text=capture_name.text
		frontage_status.text=""
		if _selected_prefab<0:frontage_mix.button_pressed=true
		frontage_dialog.popup_centered(Vector2i(570,620)))
	frontage_dialog.confirmed.connect(_request_frontage)
	archive_button=Button.new();archive_button.text="Archive selected personal prefab";archive_button.focus_mode=Control.FOCUS_NONE;archive_button.disabled=true
	archive_button.pressed.connect(func(): capture_requested.emit("archive",""));column.add_child(archive_button)
	var restore:=Button.new();restore.text="Restore last archived prefab";restore.focus_mode=Control.FOCUS_NONE
	restore.pressed.connect(func(): capture_requested.emit("restore",""));column.add_child(restore)
	var supply_row:=HBoxContainer.new();column.add_child(supply_row)
	supply=OptionButton.new();supply.focus_mode=Control.FOCUS_NONE
	for title_text: String in ["Brick","Wood","Concrete","Metal"]: supply.add_item(title_text)
	supply_row.add_child(supply)
	supply_button=Button.new();supply_button.text="Place supply at aim";supply_button.focus_mode=Control.FOCUS_NONE
	supply_button.pressed.connect(func(): supply_requested.emit(101+supply.selected));supply_row.add_child(supply_button)
	var hint:=Label.new();hint.text="[ / ] mark aimed corners A / B\nHold Alt: tool controls · Esc: session / close settings\nLMB removes · RMB places\nCtrl+Z / Ctrl+Y undo / redo";column.add_child(hint)
	var history_row:=HBoxContainer.new();column.add_child(history_row)
	for forward in [false,true]:
		var history_button:=Button.new();history_button.text="Redo" if forward else "Undo";history_button.pressed.connect(func():history_requested.emit(forward));history_row.add_child(history_button)
	for child in column.get_children().slice(editor_start):editor_controls.append(child)
	panel.hide()
func _add_town_yard() -> void:
	# Keep legacy IDs stable. The separator is a presentation row only.
	var icons: Resource = preload("res://addons/structures/textures/town_and_yard/icons.res")
	var swatches: Array = icons.get_meta("images")
	appearance.add_separator("Town & Yard")
	appearance.set_item_id(appearance.item_count - 1, -2)
	for i in ShapeCatalog.TownYard.NAMES.size():
		var id := ShapeCatalog.TownYard.FIRST + i + 1
		appearance.add_icon_item(ImageTexture.create_from_image(swatches[i]), ShapeCatalog.APPEARANCES[id], id)

func _option(parent: Control,title: String,values: Array,field: String) -> OptionButton:
	var label:=Label.new();label.text=title;parent.add_child(label)
	var option:=OptionButton.new();option.custom_minimum_size=Vector2(340,36);option.focus_mode=Control.FOCUS_NONE
	for value: String in values: option.add_item(value)
	option.item_selected.connect(func(index: int): selection_requested.emit(field,option.get_item_id(index)))
	parent.add_child(option)
	return option
func _number(parent: Control,title: String,lo: int,hi: int,value: int,step: int) -> SpinBox:
	var row:=HBoxContainer.new();parent.add_child(row)
	var label:=Label.new();label.text=title;label.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(label)
	var field:=SpinBox.new();field.min_value=lo;field.max_value=hi;field.step=step;field.value=value;row.add_child(field)
	return field
func configure(assets: Array[Resource]) -> void:
	_frontage_assets=assets.duplicate()
	prefab.clear();prefab.add_item("Single blocks")
	for asset in assets: prefab.add_item(asset.resource_name)
	frontage_sources.clear()
	for asset in assets: frontage_sources.add_item(asset.resource_name)
	var cottage:=false;var tower:=false
	for asset in assets:
		cottage=cottage or asset.resource_name=="Furnished cottage with door and windows"
		tower=tower or asset.resource_name=="Furnished tower · 3 floors"
	frontage_presets[0].disabled=not cottage
	frontage_presets[1].disabled=not (cottage and tower)

func _apply_settlement_preset(mixed: bool) -> void:
	frontage_sources.deselect_all()
	for i in frontage_sources.item_count:
		var title: String=frontage_sources.get_item_text(i)
		if title=="Furnished cottage with door and windows" or (mixed and title=="Furnished tower · 3 floors"):frontage_sources.select(i,false)
	frontage_mix.button_pressed=true
	frontage_streets.value=2;frontage_lots.value=2 if mixed else 1
	frontage_width.value=8;frontage_gap.value=3;frontage_seed.value=1703
	frontage_name.text="Mixed neighborhood" if mixed else "Cottage neighborhood"
	frontage_status.text=""

func _request_frontage() -> void:
	if frontage_mix.button_pressed and frontage_sources.get_selected_items().is_empty():
		frontage_status.text="Choose at least one building type.";return
	if not frontage_mix.button_pressed and _selected_prefab<0:
		frontage_status.text="Choose a building prefab or a neighborhood preset.";return
	var chosen: Array[Resource]=[]
	var indices: PackedInt32Array=frontage_sources.get_selected_items() if frontage_mix.button_pressed else PackedInt32Array([_selected_prefab])
	for i in indices:
		if i<0 or i>=_frontage_assets.size():frontage_status.text="Building catalog changed; reopen the layout editor.";return
		chosen.append(_frontage_assets[i])
	var counter: Resource=ClassDB.instantiate("NativeBlockPrefab")
	var counts: Dictionary=counter.layout_counts(chosen,int(frontage_lots.value),int(frontage_seed.value),int(frontage_streets.value))
	if not counts.ok:
		frontage_status.text=counts.reason;return
	capture_name.text=frontage_name.text
	frontage_dialog.hide()
	if int(frontage_streets.value)>1:
		var selected: PackedInt32Array=frontage_sources.get_selected_items()
		if not frontage_mix.button_pressed: selected=PackedInt32Array([_selected_prefab])
		settlement_requested.emit(selected,int(frontage_lots.value),int(frontage_width.value),int(frontage_gap.value),int(frontage_seed.value),capture_name.text,int(frontage_streets.value))
		return
	if frontage_mix.button_pressed:
		frontage_sources_requested.emit(frontage_sources.get_selected_items(),int(frontage_lots.value),int(frontage_width.value),int(frontage_gap.value),int(frontage_seed.value),capture_name.text)
	else:
		frontage_requested.emit(int(frontage_lots.value),int(frontage_width.value),int(frontage_gap.value),int(frontage_seed.value),capture_name.text)
func synchronize(active: bool,shape_id: int,material_id: int,quarter_turn: int,prefab_index: int,manage_visibility: bool=true,appearance_id: int=-1) -> void:
	if panel==null: return
	if manage_visibility:panel.visible=active
	var rotations: int = 4 if prefab_index>=0 else ShapeCatalog.rotation_count(shape_id)
	if rotation_choice.item_count!=rotations:
		rotation_choice.clear()
		for orientation in rotations:
			rotation_choice.add_item(ShapeCatalog.rotation_name(orientation) if rotations>4 else "%d°" % (orientation*90))
	selected_shape=shape_id
	shape.select(shape.get_item_index(shape_id-1));appearance.select(appearance.get_item_index(appearance_id+1));material.select(material_id);rotation_choice.select(quarter_turn);prefab.select(prefab_index+1)
	orientation_preview.texture=preload("res://addons/player_runtime/shape_orientations.gd").texture(shape_id,quarter_turn)
	assembly_hint.text=ShapeCatalog.assembly_hint(shape_id)
	assembly_preview.texture=preload("res://addons/player_runtime/building_assemblies.gd").texture(shape_id)
	assembly_preview.visible=assembly_preview.texture!=null and prefab_index<0
	appearance.disabled=prefab_index>=0
	shape.disabled=prefab_index>=0 or shape.item_count==0
	material.disabled=prefab_index>=0
	stack_button.disabled=prefab_index<0
	_selected_prefab=prefab_index
	frontage_button.disabled=not active or frontage_sources.item_count==0
	if not frontage_dialog.visible and prefab_index>=0 and frontage_sources.get_selected_items().is_empty(): frontage_sources.select(prefab_index)
	survey_button.disabled=prefab_index<0 or survey_busy
	survey_button.text="Surveying ground…" if survey_busy else "Survey ground for selected prefab"
	if not active: frontage_dialog.hide()
	if not active: survey_dialog.hide()

func show_survey(message: String,can_prepare: bool=false) -> void:
	place_prepared_button.hide()
	prepare_button.disabled=not can_prepare
	survey_dialog.dialog_text=message
	survey_dialog.popup_centered(Vector2i(600,240))

func _filter_shapes() -> void:
	shape.clear()
	var query:=search.text.strip_edges().to_lower()
	for id in range(1,ShapeCatalog.NAMES.size()+1):
		if family.selected>0 and ShapeCatalog.family(id)!=family.selected:continue
		if not query.is_empty() and not query in ShapeCatalog.NAMES[id-1].to_lower() and query!=str(id):continue
		shape.add_icon_item(preload("res://addons/player_runtime/shape_icons.gd").texture(id),ShapeCatalog.NAMES[id-1],id-1)
	shape.select(shape.get_item_index(selected_shape-1))
	if shape.item_count==0:shape.text="No matching shapes"
	shape.disabled=shape.item_count==0
