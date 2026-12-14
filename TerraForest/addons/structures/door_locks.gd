# SPDX-License-Identifier: 0BSD
extends RefCounted

const PICK_ITEM:=213
const CAPACITY:=4096
signal changed
var store:RefCounted

# A remote viewer knows board counts only. Keep this out of saved lock data.
const PAGE:=96
var revision:=1
var _remote:=false
var _stages:Dictionary={}
var _pending:Dictionary={}
var _ids_revision:=0
var _ids:=PackedInt64Array()

func invalidate()->void:revision+=1

func visible_ids()->PackedInt64Array:
	return PackedInt64Array(_stages.keys()) if _remote else store.get_ids()

func stage(identity:int)->int:
	if _remote:return _stages.get(identity,0)
	var state:Dictionary=store.lock_state(identity)
	return ceili(float(state.remaining)*3.0/state.maximum) if state.locked else 0

func publish(asset:String,cursor:Dictionary,send:Callable)->bool:
	if cursor.get("revision",0)==revision and cursor.get("done",false):return false
	if _ids_revision!=revision:
		_ids=store.get_ids();_ids_revision=revision
	var start:int=cursor.get("offset",0) if cursor.get("revision",0)==revision else 0
	var end:=mini(start+PAGE,_ids.size())
	var data:=PackedByteArray();data.resize((end-start)*9)
	for index in range(start,end):
		var pos:=(index-start)*9
		data.encode_s64(pos,_ids[index])
		data[pos+8]=stage(_ids[index])
	if send.call(["boards",asset,start,end==_ids.size(),data]):
		cursor.merge({"revision":revision,"offset":end,"done":end==_ids.size()},true)
	return true

func receive(start:int,last:bool,data:PackedByteArray)->void:
	if data.size()>PAGE*9 or data.size()%9!=0 or start<0 or start>CAPACITY:return
	if start==0:_pending={}
	if start!=_pending.size() or start*9+data.size()>CAPACITY*9:return
	for pos in range(0,data.size(),9):
		var identity:=data.decode_s64(pos)
		if identity<=0 or data[pos+8] not in [1,2,3] or _pending.has(identity):
			_pending={};return
		_pending[identity]=data[pos+8]
	if last:
		_remote=true;_stages=_pending;_pending={}
		changed.emit()

func detach()->void:
	_pending={}
	if _remote:
		_remote=false;_stages={};changed.emit()

func _init()->void:
	changed.connect(invalidate)
	var catalog:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	catalog.register_item(PICK_ITEM,999)
	store=ClassDB.instantiate("NativeContainerStore")
	if not store.configure(catalog,CAPACITY,16,PICK_ITEM):store=null

func seed(identity:int,health:int,world_seed:int)->bool:
	if not store.seed_lock(identity,health,world_seed&0x7fffffffffffffff):return false
	changed.emit();return true

func attempt(identity:int,inventory:RefCounted)->Dictionary:
	var result:Dictionary=store.attempt_unlock(identity,inventory,inventory.snapshot().revision,store.lock_state(identity).store_revision)
	if result.ok:changed.emit()
	return result

func damage(identity:int,amount:int)->Dictionary:
	var result:Dictionary=store.damage_lock(identity,amount,store.lock_state(identity).store_revision)
	if result.ok:changed.emit()
	return result

func forget(identity:int)->void:
	if _remote:
		if _stages.erase(identity):changed.emit()
		return
	if store.is_locked(identity):damage(identity,store.lock_state(identity).remaining)

func capture_storage_snapshot()->PackedByteArray:return store.capture_storage_snapshot()

func validate_snapshot(bytes:PackedByteArray)->bool:
	return store.validate_snapshot(bytes) and bytes.decode_u64(8)==0

func restore_storage_snapshot(bytes:PackedByteArray)->bool:
	if not validate_snapshot(bytes) or not store.restore_storage_snapshot(bytes):return false
	changed.emit();return true

static func empty_patch(ids:PackedInt64Array)->PackedByteArray:
	var owner=load("res://addons/structures/door_locks.gd").new()
	return preload("res://addons/world_runtime/location_capture.gd").patch(owner.store,"container",[ids])

static func validate_lock_patch(bytes:PackedByteArray)->bool:
	var owner=load("res://addons/structures/door_locks.gd").new()
	var token:Dictionary=owner.store.container_patch_state()
	var result:Dictionary=owner.store.restore_container_patch(bytes,token.revision,token.owner)
	return result.ok and owner.validate_snapshot(owner.capture_storage_snapshot())
