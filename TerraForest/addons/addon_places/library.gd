# SPDX-License-Identifier: 0BSD
extends RefCounted
## Immutable authoring index. Structural assets are resolved only on request.
## The presence of a place never grants permission to spawn it.
const Browser = preload("browser.gd")
const READERS = ["prefab","city","e2","furnished","old_cottage","old_shop","tower",
	"cellar","workshop","mine","bridge","lake_bridge","cave","review","site"]
const MAX_INDEX_BYTES = 65536
var _root: String
var _active := false
var _owner: String
var _groups: Array[Dictionary] = []
var _rows: Dictionary = {}
var _worker: Thread
var _recipient: WeakRef

func _read(relative: String) -> Variant:
	var file := FileAccess.open(_root.path_join(relative),FileAccess.READ)
	if file == null or file.get_length() > MAX_INDEX_BYTES:
		return null
	return JSON.parse_string(file.get_as_text())

static func _key(key: Variant) -> bool:
	if not key is String or key.is_empty() or key.length() > 40:
		return false
	for c in key:
		if c not in "abcdefghijklmnopqrstuvwxyz0123456789_":
			return false
	return true

static func _label(value: Variant) -> bool:
	return value is String and not value.strip_edges().is_empty() and value.length() <= 180

static func valid_row(row: Variant, group: String = "") -> bool:
	if not row is Dictionary or not _key(row.get("key")) or not _label(row.get("title")):
		return false
	if row.get("reader") not in READERS or not _label(row.get("source")):
		return false
	var path: String = row.source
	if path.contains("..") or path.contains(":") or path.contains("\\"):
		return false
	if row.has("note") and not _label(row.note):
		return false
	if row.has("requires_model") and (not _label(row.requires_model) or not row.has("note")):
		return false
	if row.has("workshop_preview_only") and (row.workshop_preview_only != true or row.reader != "prefab" or not row.has("note") or not path.begins_with("addons/addon_places/")):
		return false
	if row.reader in ["review","site"]:
		return row.has("note") and path.begins_with("reviews/" if row.reader=="review" else "addons/structures/")
	if path.begins_with("addons/addon_places/"):
		return row.reader=="prefab" and _key(group) and path=="addons/addon_places/"+group+"/"+row.key+"/building.tres"
	if not (path.begins_with("addons/structures/") or path.begins_with("addons/exploration/")):
		return false
	return row.reader!="prefab" or path.ends_with(".tres")

func prepare(context: RefCounted) -> bool:
	_root = get_script().resource_path.get_base_dir()
	_owner = context.package_id
	var index: Variant = _read("index.json")
	if not index is Dictionary or index.get("schema")!=1 or not index.get("groups") is Array:
		return false
	if index.groups.is_empty() or index.groups.size()>32:
		return false
	var known := {}
	for group in index.groups:
		if not group is Dictionary or not _key(group.get("id")) or not _label(group.get("title")) or known.has(group.id):
			return false
		known[group.id] = true
		var rows: Variant = _read(group.id+"/index.json")
		if not rows is Array or rows.is_empty() or rows.size()>128:
			return false
		var ids: Array[String] = []
		for row in rows:
			if not valid_row(row,group.id):
				return false
			var identity: String = "place."+group.id+"."+row.key
			if _rows.has(identity):
				return false
			if row.has("record"):
				if row.record != group.id+"/"+row.key+"/place.json" or row.reader!="review":
					return false
				var record: Variant = _read(row.record)
				if not record is Dictionary or record.get("schema")!=1 or record.get("id")!=identity or record.get("design")!=row.source or record.get("world_generation_enabled")!=false:
					return false
			row["id"] = identity
			row["editable"] = row.reader not in ["review","site"] and not row.get("workshop_preview_only",false)
			_rows[identity] = row
			ids.append(identity)
		_groups.append({"title":group.title,"id":group.id,"places":ids})
	return context.provide("editor.library",_owner,self)

func activate() -> bool:
	_active = true
	return true

func quiesce() -> bool:
	return _worker == null

func deactivate() -> void:
	_active = false
	_recipient = null
	if _worker != null:
		_worker.wait_to_finish()
		_worker = null
	_groups.clear()
	_rows.clear()

func groups() -> Array[Dictionary]:
	return _groups.duplicate(true)

func describe(id: String) -> Dictionary:
	return _rows.get(id,{}).duplicate(true)

func create_browser(workspace: Control) -> Control:
	return Browser.new(self, workspace)

# Only the main thread touches the live document. A cold furnished catalogue
# can take seconds to prepare. Keep at most one explicitly requested copy.
func request(id: String, receiver: Object) -> bool:
	if not _active or _worker!=null or not _rows.has(id) or not _rows[id].editable:
		return false
	_recipient = weakref(receiver)
	_worker = Thread.new()
	if _worker.start(_read_copy.bind(id),Thread.PRIORITY_LOW)!=OK:
		_worker = null
		_recipient = null
		return false
	return true

func _read_copy(id: String) -> Dictionary:
	var result := resolve(id)
	_deliver.call_deferred()
	return result

func _deliver() -> void:
	if _worker==null:
		return
	var result: Dictionary = _worker.wait_to_finish()
	_worker = null
	var receiver: Object = _recipient.get_ref()
	_recipient = null
	if _active and is_instance_valid(receiver):
		receiver.receive_place(result)

func resolve(id: String) -> Dictionary:
	if not _active or not _rows.has(id):
		return {"ok":false,"reason":"Place is unavailable"}
	var row: Dictionary = _rows[id]
	if not row.editable:
		return {"ok":false,"reason":row.note}
	var original := _load_asset(row)
	if original == null or not original.is_class("NativeBlockPrefab") or original.get_script()!=null:
		return {"ok":false,"reason":"Missing structural source for "+row.title}
	return {"ok":true,"asset":original.duplicate(),"descriptor":{"package":_owner,"id":id,"kind":"structural_poi"}}

# Keep the stock loaders responsible for furnishings and existing identities.
# Only these closed adapters can execute code. A manifest cannot name a method.
func _load_asset(row: Dictionary) -> Resource:
	match row.reader:
		"prefab":
			var path: String = "res://"+row.source
			return load(path) if ResourceLoader.exists(path) else null
		"e2":
			return load("res://addons/structures/expansion_catalog.gd").asset(row.key)
		"city":
			var catalog = load("res://addons/structures/city_catalog.gd")
			return catalog.asset(catalog.IDS.find(row.key))
		"furnished":
			return load("res://addons/structures/furniture_catalog.gd").furnished_cottage()
		"old_cottage":
			return load("res://addons/structures/furniture_catalog.gd").legacy_enclosed_cottage()
		"old_shop":
			return load("res://addons/structures/workshop_catalog.gd").legacy_village_shop()
		"tower":
			return load("res://addons/structures/furniture_catalog.gd").furnished_tower()
		"cellar":
			return load("res://addons/structures/cellar_catalog.gd").cottage()
		"workshop":
			return load("res://addons/structures/workshop_catalog.gd").workshop()
		"mine":
			return load("res://addons/structures/mine_catalog.gd").entrance()
		"bridge":
			return load("res://addons/structures/bridge_catalog.gd").footbridge()
		"lake_bridge":
			return load("res://addons/structures/bridge_catalog.gd").lake_crossing(24)
		"cave":
			var layouts = load("res://addons/exploration/cave_layouts.gd")
			for layout in layouts.load_catalog():
				if layout.id==row.key:
					return layouts.prefab(layout)
	return null
