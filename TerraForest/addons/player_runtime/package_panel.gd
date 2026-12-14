# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Presentation only: every action uses the same host-owned installation service.
var _service: WeakRef
var _host: WeakRef
var _rows: VBoxContainer
var _message: Label
var _location: LineEdit
var _hash: LineEdit
var _trust: CheckBox
var _install: Button
var _cancel: Button
var _files: FileDialog
var _confirm: ConfirmationDialog
var _remove_id := ""
var _hash_task := -1
var _hash_revision := 0

func bind(host: RefCounted, service: Node = null) -> void:
	_host=weakref(host)
	host.changed.connect(_host_changed)
	if service!=null:
		_service=weakref(service)
		service.finished.connect(_finished)
		service.status_changed.connect(_status_changed)
	add_theme_constant_override("separation",12)
	_label(self,"Addons").add_theme_font_size_override("font_size",22)
	_label(self,"Disable or remove an addon to suspend its features. Its saved world data stays available for reinstall.")
	_rows=VBoxContainer.new(); _rows.add_theme_constant_override("separation",8); add_child(_rows)
	if service!=null:
		add_child(HSeparator.new())
		_label(self,"Install an addon")
		var row := HBoxContainer.new(); add_child(row)
		_location=LineEdit.new(); _location.placeholder_text="ZIP file or HTTPS download URL"; _location.max_length=4096; _location.size_flags_horizontal=Control.SIZE_EXPAND_FILL; row.add_child(_location)
		_button(row,"Browse…",func():_files.popup_centered_ratio(.7))
		_hash=LineEdit.new(); _hash.placeholder_text="Expected SHA-256 from the publisher"; _hash.max_length=64; add_child(_hash)
		_trust=CheckBox.new(); _trust.text="I trust the code in this addon"; add_child(_trust)
		row=HBoxContainer.new(); add_child(row)
		_install=_button(row,"Install and activate",install_selected)
		_cancel=_button(row,"Cancel download",func():_manager().cancel())
		_files=FileDialog.new(); _files.access=FileDialog.ACCESS_FILESYSTEM; _files.file_mode=FileDialog.FILE_MODE_OPEN_FILE; _files.filters=PackedStringArray(["*.zip ; Addon ZIP"]); _files.file_selected.connect(select_file); add_child(_files)
		_confirm=ConfirmationDialog.new(); _confirm.title="Remove addon files"; _confirm.dialog_text="Remove the installed files? Dependent features will stop. Saved world data will be kept for reinstall."; _confirm.confirmed.connect(func():request_action("remove",_remove_id)); add_child(_confirm)
	_message=_label(self,"" if service!=null else "Installation is unavailable in this temporary session.")
	refresh()

func _label(parent: Node, value: String) -> Label:
	var label := Label.new(); label.text=value; label.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART; parent.add_child(label); return label
func _button(parent: Node, value: String, action: Callable) -> Button:
	var button := Button.new(); button.text=value; button.custom_minimum_size.y=36; button.pressed.connect(action); parent.add_child(button); return button
func _manager() -> Node:return _service.get_ref() if _service!=null else null
func _host_changed(_revision: int) -> void:refresh.call_deferred()
func _status_changed(value: String) -> void:
	_message.text=value.capitalize() if value!="idle" else _message.text
	refresh.call_deferred()
func _finished(result: Dictionary) -> void:
	_message.text=result.get("reason","Restart the game to activate this addon." if result.get("restart_required",false) else "Addon files removed; saved data retained." if result.has("removed") else "Addon updated.")
	if not result.get("retained_folder","").is_empty():_message.text+=" Retained files: "+result.retained_folder
	refresh.call_deferred()
func refresh() -> void:
	if _rows==null:return
	for child: Node in _rows.get_children():_rows.remove_child(child); child.queue_free()
	var manager := _manager(); var entries: Array=[]
	var busy: bool=manager!=null and manager.status!="idle"
	if manager!=null:entries=manager.packages()
	elif _host!=null and _host.get_ref()!=null:
		var host: RefCounted=_host.get_ref()
		for manifest: Dictionary in host.manifests():
			var temporary_toggle: bool = manifest.source.get("player_hud", false) == true and manifest.activation == "live" and host.is_trusted(manifest.id)
			entries.append({"id":manifest.id,"version":manifest.version,"active":host.is_active(manifest.id),"owned":false,"enabled":host.is_active(manifest.id) or not temporary_toggle,"path":manifest.path.get_base_dir(),"restart_required":false,"temporary_toggle":temporary_toggle})
	for item: Dictionary in entries:
		var row := HBoxContainer.new(); _rows.add_child(row)
		var state := "Restart required" if item.restart_required else "Active" if item.active else "Waiting for dependencies" if item.enabled else "Disabled"
		var label := _label(row,item.id+"  "+item.get("version","")+"\n"+state+" · "+("Installed" if item.owned else "Bundled")); label.size_flags_horizontal=Control.SIZE_EXPAND_FILL; label.tooltip_text=item.path
		if manager!=null or item.get("temporary_toggle",false):
			var toggle := _button(row,"Disable" if item.enabled else "Enable",request_action.bind("disable" if item.enabled else "enable",item.id)); toggle.disabled=busy
			if item.owned:
				var remove := _button(row,"Remove…",_confirm_remove.bind(item.id)); remove.disabled=busy
	if _install!=null:_install.disabled=busy or _hash_task>=0; _cancel.disabled=not busy
func _confirm_remove(identity: String) -> void:_remove_id=identity; _confirm.popup_centered()
func request_action(action: String, identity: String) -> Dictionary:
	var manager := _manager()
	if manager == null and action in ["enable", "disable"]:
		var host: RefCounted = _host.get_ref()
		if host != null and host.is_trusted(identity) and host.manifest(identity).source.get("player_hud",false) == true:
			var change: Dictionary = host.activate(identity) if action == "enable" else host.disable(identity)
			_message.text = "HUD selection applies to this temporary session." if change.ok else change.reason
			return change
	if manager==null:return {"ok":false,"reason":"Installation service unavailable"}
	if action not in ["enable","disable","remove"]:return {"ok":false,"reason":"Unknown addon action"}
	var result: Dictionary=manager.call(action,identity)
	if not result.ok:_finished(result)
	return result
func install_selected() -> Dictionary:
	var manager := _manager()
	if manager==null:return {"ok":false,"reason":"Installation service unavailable"}
	var path := _location.text.strip_edges(); var expected := _hash.text.strip_edges().to_lower()
	var result: Dictionary=manager.download(path,expected,_trust.button_pressed) if path.begins_with("https://") else manager.install_zip(path,expected,_trust.button_pressed)
	if not result.ok:_finished(result)
	return result
func select_file(path: String) -> void:
	if _hash_task>=0:return
	_location.text=path; _hash.text=""; _hash_revision+=1
	var revision := _hash_revision
	_message.text="Checking local file…"
	_hash_task=WorkerThreadPool.add_task(func():
		var file := FileAccess.open(path,FileAccess.READ); var hash := ""
		if file!=null and file.get_length()<=64*1024*1024:file.close(); hash=FileAccess.get_sha256(path)
		call_deferred("_file_hashed",path,hash,revision))
	refresh()
func _file_hashed(path: String, hash: String, revision: int) -> void:
	if revision!=_hash_revision:return
	WorkerThreadPool.wait_for_task_completion(_hash_task); _hash_task=-1
	if _location.text==path:_hash.text=hash
	_message.text="Ready to install the selected file." if not hash.is_empty() else "Cannot read this file, or it exceeds the package limit."
	refresh()
func _exit_tree() -> void:
	_hash_revision+=1
	if _hash_task>=0:WorkerThreadPool.wait_for_task_completion(_hash_task); _hash_task=-1
