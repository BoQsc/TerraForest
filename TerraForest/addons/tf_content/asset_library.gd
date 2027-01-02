# SPDX-License-Identifier: 0BSD
## Runtime index. Only string identities and paths are eager. Meshes stay lazy.
extends RefCounted

const BATCH := "res://addons/tf_content/published/shared_pickups.res"
const INDEX := "res://addons/tf_content/published/catalog.res"
class Preferences extends RefCounted:
	signal changed
	var disabled := {}
	func enable(profile:String,value:bool) -> void:
		if disabled.has(profile)==(not value):return
		if value:disabled.erase(profile)
		else:disabled[profile]=true
		changed.emit()

static var preferences := Preferences.new()
static var _entries := {}
static var _items := {}
static var pickup_spans := {}
static var _index:Resource

static func entries() -> Dictionary:
	if not _index:
		_index=load(INDEX)
		_entries=_index.get_meta("assets")
		pickup_spans=_index.get_meta("pickup_spans",{})
		for key:String in _entries:
			var row:Dictionary=_entries[key]
			# A ground-only profile does not select alternate equipped art.
			if row.has("item") and not row.roles.has("pickup_parts"):_items[int(row.item)]=key
	return _entries

static func role_map(profile:String,role:String) -> Dictionary:
	var result := {}
	for row:Dictionary in entries().values():
		if not row.has("item") or row.get("profile","")!=profile:continue
		if role=="title":result[int(row.item)]=row.title
		elif row.roles.has(role):result[int(row.item)]=row.roles[role]
	return result

static func key_for(item:int) -> String:
	entries()
	var key:String=_items.get(item,"")
	if key!="" and not preferences.disabled.has(_entries[key].get("profile","")):return key
	return ""

static func role(key:String,name:String) -> String:
	return entries().get(key,{}).get("roles",{}).get(name,"")

# A shared mechanical rig is independent of the selected appearance.
static func item_role(item:int,name:String) -> String:
	entries()
	return role(_items.get(item,""),name)

static func art(item:int) -> Resource:
	var path:=role(key_for(item),"model")
	return load(path) if path!="" else null
