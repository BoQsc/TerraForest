# SPDX-License-Identifier: 0BSD
extends Button
## Created by Scene Workshop for one live activation. The popup owns no draft.
var _catalog: RefCounted
var _workspace: Control
var _dialog: ConfirmationDialog
var _collections: OptionButton
var _places: OptionButton
var _detail: Label
var _path: Label
var _groups: Array[Dictionary]
var _revision := -1

func _init(catalog: RefCounted, workspace: Control) -> void:
	_catalog = catalog
	_workspace = workspace
	name = "PlacesLibrary"
	text = "Places…"
	tooltip_text = "Browse locations by generation"
	pressed.connect(browse)

func browse() -> void:
	if _dialog==null:
		_dialog = ConfirmationDialog.new()
		_dialog.title = "Places library"
		_dialog.name = "PlacesDialog"
		_dialog.ok_button_text = "Open structural copy"
		_dialog.confirmed.connect(_open)
		add_child(_dialog)
		var form := VBoxContainer.new()
		form.add_theme_constant_override("separation",10)
		form.custom_minimum_size.x = 450
		form.size.x = 500
		_dialog.add_child(form)
		_groups = _catalog.groups()
		_collections = _picker(form,"Generation","PlaceGeneration")
		_places = _picker(form,"Building or location","PlaceSelection")
		for group in _groups:
			_collections.add_item(group.title+"  ("+str(group.places.size())+")")
		_detail = Label.new()
		_detail.size.x = 480
		_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_detail.custom_minimum_size.y = 82
		form.add_child(_detail)
		_path = Label.new()
		_path.size.x = 480
		_path.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
		form.add_child(_path)
		_collections.item_selected.connect(_select_group)
		_places.item_selected.connect(_describe)
		if not _groups.is_empty():
			_select_group(0)
	if not _catalog.groups().is_empty():
		_dialog.popup_centered(Vector2i(540,370))

func _picker(form: VBoxContainer, title: String, key: String) -> OptionButton:
	var label := Label.new()
	label.text = title
	form.add_child(label)
	var picker := OptionButton.new()
	picker.name = key
	picker.fit_to_longest_item = false
	picker.clip_text = true
	form.add_child(picker)
	return picker

func _select_group(index: int) -> void:
	_places.clear()
	for identity in _groups[index].places:
		var row: Dictionary = _catalog.describe(identity)
		if row.is_empty():
			continue
		_places.add_item(row.title)
		_places.set_item_metadata(_places.item_count-1,identity)
	_describe(_places.selected)

func _describe(index: int) -> void:
	_dialog.get_ok_button().disabled = true
	if index<0:
		return
	var row: Dictionary = _catalog.describe(_places.get_item_metadata(index))
	if row.is_empty():
		return
	_path.text = row.source
	var allowed: bool = row.editable
	var detail: String = row.get("note","Opens a detached draft. The original, terrain and live objects stay intact.")
	if row.has("requires_model"):
		allowed = allowed and _workspace.session.sources.model_catalog().has(row.requires_model)
		if allowed:
			detail = "Structural copy only. Terrain and live objects stay intact."
	_detail.text = ("Editable · " if allowed else "Reference only · ")+detail
	_dialog.get_ok_button().disabled = not allowed

func _open() -> void:
	if _places.selected<0:
		return
	if _dialog.get_ok_button().disabled:
		return
	_revision = _workspace.session.revision()
	if not _catalog.request(_places.get_item_metadata(_places.selected), self):
		_workspace.tell({"reason":"Place unavailable or another copy is loading."})
		return
	disabled = true
	text = "Loading…"

func receive_place(result: Dictionary) -> void:
	disabled = false
	text = "Places…"
	if not is_inside_tree() or not is_instance_valid(_workspace) or not _workspace.is_visible_in_tree():
		return
	if _revision!=_workspace.session.revision():
		_workspace.tell({"reason":"The draft changed while loading. Open the place again to switch."})
		return
	if not result.ok:
		_workspace.tell(result)
		return
	_workspace.request_definition(result.asset,result.descriptor)
