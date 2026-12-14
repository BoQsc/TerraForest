# SPDX-License-Identifier: 0BSD
extends RefCounted
## Only package publication changes the composition. The player, inventory and
## input stay with the world regardless of which Control owns a display slot.
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
signal changed
var _packages: WeakRef
var _hud: CanvasLayer
var _mounted := {}
var _slots := {}
var _busy := false
var _bound := false
var errors: Array[String] = []

func bind(packages: RefCounted, hud: CanvasLayer) -> void:
	_packages = weakref(packages)
	_hud = hud
	packages.changed.connect(_refresh)
	_refresh(packages.revision)

func close() -> void:
	var packages: RefCounted = _packages.get_ref() if _packages else null
	if packages != null and packages.changed.is_connected(_refresh):
		packages.changed.disconnect(_refresh)
	_mounted.clear()
	_slots.clear()
	_hud = null

func view(slot: String, module: String = "") -> Control:
	var item: Dictionary = _slots.get(slot, {})
	if not module.is_empty() and item.get("module") != module: return null
	return item.get("control")

func provider(slot: String) -> String:
	return _slots.get(slot, {}).get("id", "")

func uses_shared(slot: String) -> bool:
	return _slots.get(slot, {}).get("shared", false)

func _create(entry: Dictionary) -> Control:
	var node: Variant
	if entry.has("factory"):
		var factory: Variant = entry.factory
		if not factory is RefCounted or not factory.has_method("create_hud_part"):
			return null
		node = factory.create_hud_part(entry.slot, _hud)
	else:
		var path: Variant = entry.get("scene")
		if not path is String or not Manifest.local_path(path) or path.get_extension() not in ["tscn", "scn"]:
			return null
		var packages: RefCounted = _packages.get_ref()
		var base: String = packages.manifest(entry.module).path.get_base_dir()
		var full_path := base.path_join(path)
		if not ResourceLoader.exists(full_path, "PackedScene"):
			return null
		var scene := load(full_path) as PackedScene
		if scene == null or not scene.can_instantiate():
			return null
		node = scene.instantiate()
	if not node is Node or node.get_parent() != null:
		return null
	if not node is Control or (node.has_method("bind_hud") and node.bind_hud(_hud, entry.slot) != true):
		node.free()
		return null
	return node

func _refresh(_revision: int) -> void:
	if _busy:
		_refresh.call_deferred(_revision)
		return
	var packages: RefCounted = _packages.get_ref()
	if packages == null or _hud == null:
		return
	_busy = true
	errors.clear()
	var candidates: Array[Dictionary] = []
	for entry: Dictionary in packages.entries("player.hud"):
		if not packages.is_trusted(entry.module):
			continue
		var priority: Variant = entry.get("priority", 0)
		var mode: Variant = entry.get("mode", "replace")
		if (not Manifest.valid_id(entry.get("slot")) or mode not in ["whole", "replace", "extend", "hide", "shared"]
				or not (priority is int or priority is float) or not is_finite(priority)):
			errors.append(entry.id)
			continue
		entry.mode = mode
		entry.priority = priority
		candidates.append(entry)
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		if (a.mode == "whole") != (b.mode == "whole"): return a.mode == "whole"
		return a.id < b.id if a.priority == b.priority else a.priority > b.priority)
	var next := {}
	var slots := {}
	for entry: Dictionary in candidates:
		var slot: String = entry.slot
		if entry.mode != "extend" and slots.has(slot):
			continue
		var item: Dictionary = _mounted.get(entry.id, {})
		if item.is_empty():
			var control: Control
			if entry.mode not in ["hide", "shared"]:
				control = _create(entry)
				if control == null:
					errors.append(entry.id)
					continue
			item = {"id":entry.id, "module":entry.module, "control":control, "shared":entry.mode == "shared"}
		next[entry.id] = item
		if entry.mode != "extend":
			slots[slot] = item
		if entry.mode == "whole":
			break
	if _mounted == next and _slots == slots and _bound:
		_busy = false
		return
	# Publish only after all replacement candidates have bound successfully.
	for id: String in _mounted:
		if next.has(id): continue
		var old: Control = _mounted[id].control
		if is_instance_valid(old):
			var focus := old.get_viewport().gui_get_focus_owner()
			if focus != null and (old == focus or old.is_ancestor_of(focus)):
				focus.release_focus()
			old.free()
	_slots = slots
	_mounted = next
	# Lower priority draws first. Reuse unchanged views, including their focus.
	var order := next.keys()
	order.reverse()
	for id: String in order:
		var control: Control = next[id].control
		if control != null:
			if control.get_parent() == null:
				_hud.add_child(control)
			_hud.move_child(control, -1)
	_bound = true
	changed.emit()
	_busy = false
