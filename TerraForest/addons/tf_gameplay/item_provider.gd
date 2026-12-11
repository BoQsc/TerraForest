# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## World-owned additive item contracts. Active definitions provide names/art/use;
## immutable historical contracts keep inventories and universal drops readable
## while an optional pack is absent. No item ticks or global catalog mutation.
const Legacy = preload("res://addons/player_runtime/item_catalog.gd")
var definitions := {}
var contracts := {}
var errors: Array[String] = []
var _host: WeakRef
var _inventory: WeakRef
var _meshes := {}
var _labels := {}
var _active_labels := {}
var _limits := {}
var _closed := false
func _init()->void:
	super("terraforest.gameplay.item_contracts")
	public_state=true # Immutable shared item contracts; no player slots/actions/art.
static func native_id(stable_identity:String)->int:
	return (stable_identity.sha256_text().substr(0,8).hex_to_int() & 0x3fffffff) | 0x40000000
func bind(host:RefCounted,inventory:RefCounted)->bool:
	if _host!=null or _closed or not inventory.has_method("extend_catalog"):return false
	_host=weakref(host);_inventory=weakref(inventory);host.changed.connect(_refresh);_refresh(0)
	return errors.is_empty()
func _install(candidate:Dictionary)->bool:
	if _inventory==null or _inventory.get_ref()==null:return true
	return _inventory.get_ref().extend_catalog(_rows(candidate))
static func _rows(candidate:Dictionary)->PackedInt64Array:
	var rows:=PackedInt64Array()
	for key:String in candidate:
		rows.append_array(PackedInt64Array([native_id(key),candidate[key].limit,candidate[key].durability]))
	return rows
func schema_view(prototype:RefCounted,record:Dictionary={})->RefCounted:
	if _closed or prototype==null:return null
	var candidate:=contracts.duplicate(true)
	if record.get("ok",false):
		var parsed:=_decode(record.payload,record.schema)
		if not parsed.ok:return null
		candidate.merge(parsed.rows,true)
	if candidate.size()>128:return null
	var view:RefCounted=prototype.clone_schema()
	return view if view!=null and view.extend_catalog(_rows(candidate)) else null
## Capture on the main thread. The load worker receives only immutable schema
## data and the canonical decoder, never a live catalog or package context.
func snapshot_schema()->RefCounted:
	var inventory:RefCounted=_inventory.get_ref() if _inventory!=null else null
	return SnapshotSchema.new(inventory,contracts,get_script()) if not _closed and inventory!=null else null
class SnapshotSchema extends RefCounted:
	var _prototype:RefCounted
	var _contracts:Dictionary
	var _codec:Script
	func _init(prototype:RefCounted,contracts:Dictionary,codec:Script)->void:
		# Supply only this provider's contracts. Each consumer retains its own
		# base catalog; merchant and player schemas need not be identical.
		_prototype=ClassDB.instantiate(prototype.get_class());_contracts=contracts.duplicate(true);_codec=codec
	func prepare(record:Dictionary)->RefCounted:
		var candidate:=_contracts.duplicate(true)
		if record.get("ok",false):
			var parsed:Dictionary=_codec.call("_decode_contracts",record.payload,record.schema,_contracts)
			if not parsed.ok:return null
			candidate.merge(parsed.rows,true)
		if candidate.size()>128:return null
		var view:RefCounted=_prototype.clone_schema()
		return view if view!=null and view.extend_catalog(_codec.call("_rows",candidate)) else null
func _refresh(_revision:int)->void:
	if _closed or _host==null or _host.get_ref()==null:return
	var host:RefCounted=_host.get_ref();var next:Dictionary={};var history:=contracts.duplicate(true);var ids:Dictionary={};errors.clear()
	for key:String in history:ids[native_id(key)]=key
	for entry:Dictionary in host.entries("inventory.item"):
		if not host.is_trusted(entry.module) or not _valid_definition(entry):errors.append("Invalid item: "+entry.id);continue
		var key:String=entry.id;var item:=native_id(key);var contract:Dictionary={"limit":int(entry.limit),"durability":int(entry.get("durability",0))}
		if ids.has(item) and ids[item]!=key:errors.append("Item identity collision: "+key);continue
		if history.has(key) and history[key]!=contract:errors.append("Saved item contract changed: "+key);continue
		if not history.has(key) and history.size()>=128:errors.append("Item contract capacity reached");continue
		if entry.has("mesh"):
			if not entry.mesh is String or not Manifest.local_path(entry.mesh):errors.append("Invalid item art: "+key);continue
			entry.mesh=host.manifest(entry.module).path.get_base_dir().path_join(entry.mesh)
		history[key]=contract;ids[item]=key;next[item]=entry
	if not _install(history):errors.append("Native item capacity or immutable schema conflict");return
	contracts=history;definitions=next;_meshes.clear();_rebuild_labels();changed.emit()
func _valid_definition(entry:Dictionary)->bool:
	return entry.get("name") is String and not entry.name.is_empty() and entry.name.length()<=96 and _valid_contract(entry) and (not entry.has("action") or (entry.action is Object and entry.action.has_method("use")))
static func _integer(value:Variant)->bool:return (value is int or value is float) and is_finite(float(value)) and value==int(value)
static func _valid_contract(entry:Dictionary)->bool:
	var limit:Variant=entry.get("limit");var durable:Variant=entry.get("durability",0)
	return _integer(limit) and _integer(durable) and limit>=1 and limit<=1000000 and durable>=0 and durable<=1000000 and (durable==0 or limit==1)
func _rebuild_labels()->void:
	_labels.clear();_active_labels.clear();_limits.clear()
	for key:String in contracts:
		var item:=native_id(key);_labels[item]="Unavailable: "+key;_limits[item]=contracts[key].limit
	for item:int in definitions:_labels[item]=definitions[item].name;_active_labels[item]=definitions[item].name
func names(active_only:bool=false)->Dictionary:return (_active_labels if active_only else _labels).duplicate()
func item_name(item:int)->String:return _labels.get(item,Legacy.item_name(item))
func stack_limit(item:int)->int:return _limits.get(item,Legacy.stack_limit(item))
func mesh_for(item:int)->Mesh:
	if not definitions.has(item) or not definitions[item].has("mesh"):return null
	if not _meshes.has(item):
		var resource:Resource=load(definitions[item].mesh)
		if not resource is Mesh:return null
		_meshes[item]=resource
	return _meshes[item]
func can_use(item:int)->bool:return not _closed and definitions.has(item) and definitions[item].has("action")
## Read-only tool observation. Mutating addons use the world's command service;
## this path deliberately cannot bypass native inventory transactions.
func use(item:int,queries:RefCounted,from:Vector3,to:Vector3)->Dictionary:
	if not can_use(item) or queries==null:return {"ok":false,"reason":"Tool unavailable"}
	return definitions[item].action.use(queries,from,to)
func capture_state()->PackedByteArray:
	var bytes:=PackedByteArray();bytes.resize(2);bytes.encode_u16(0,contracts.size());var keys:=contracts.keys();keys.sort()
	for key:String in keys:
		var text:=key.to_utf8_buffer();var cursor:=bytes.size();bytes.resize(cursor+2);bytes.encode_u16(cursor,text.size());bytes.append_array(text);cursor=bytes.size();bytes.resize(cursor+8);bytes.encode_u32(cursor,contracts[key].limit);bytes.encode_u32(cursor+4,contracts[key].durability)
	return bytes
static func _decode_contracts(bytes:PackedByteArray,schema:int,existing:Dictionary)->Dictionary:
	if schema!=1 or bytes.size()<2 or bytes.size()>14082 or bytes.decode_u16(0)>128:return {"ok":false}
	var rows:Dictionary={};var ids:Dictionary={};var cursor:=2;var previous:=""
	for index in bytes.decode_u16(0):
		if cursor+2>bytes.size():return {"ok":false}
		var length:=bytes.decode_u16(cursor);cursor+=2
		if length<1 or length>96 or cursor+length+8>bytes.size():return {"ok":false}
		var text:=bytes.slice(cursor,cursor+length);var key:=text.get_string_from_utf8();cursor+=length
		if not Manifest.valid_id(key) or text!=key.to_utf8_buffer() or key<=previous or ids.has(native_id(key)):return {"ok":false}
		var contract:Dictionary={"limit":bytes.decode_u32(cursor),"durability":bytes.decode_u32(cursor+4)};cursor+=8
		if not _valid_contract(contract) or (existing.has(key) and existing[key]!=contract):return {"ok":false}
		rows[key]=contract;ids[native_id(key)]=true;previous=key
	return {"ok":cursor==bytes.size(),"rows":rows}
func _decode(bytes:PackedByteArray,schema:int)->Dictionary:
	return _decode_contracts(bytes,schema,contracts)
func validate_state(bytes:PackedByteArray,schema:int)->bool:return _decode(bytes,schema).ok
func restore_state(bytes:PackedByteArray,schema:int)->bool:
	var parsed:=_decode(bytes,schema)
	if not parsed.ok:return false
	var candidate:=contracts.duplicate(true);candidate.merge(parsed.rows,true)
	if candidate.size()>128 or not _install(candidate):return false
	contracts=candidate;_rebuild_labels();changed.emit()
	return true
func close()->void:
	if _host!=null and _host.get_ref()!=null and _host.get_ref().changed.is_connected(_refresh):_host.get_ref().changed.disconnect(_refresh)
	_closed=true;_host=null;_inventory=null;definitions.clear();_meshes.clear()
