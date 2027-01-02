# SPDX-License-Identifier: 0BSD
extends RefCounted
## A bounded private viewing capability over the existing container owners.
## Inventory transactions and snapshot validation remain in their native codecs.
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var _scope:WeakRef
var _profiles:WeakRef
var _views:Dictionary={}
var _sequence:=1
var _expected:Dictionary={}
var _client_sequence:=-1
var _requests:Dictionary={}
var _heartbeat:=0
var _bindings:Array=[]
var _close_pending:=false
const MAX_VIEWS:=128
const VIEW_MSEC:=10000
# Reserved withdrawal on the existing typed command. Slots 0–31 remain single-stack moves.
const TAKE_ALL_SLOT:=-1
func prepare(scope:RefCounted,profiles:RefCounted)->bool:
	if _scope!=null or scope==null or profiles==null:return false
	_scope=weakref(scope);_profiles=weakref(profiles)
	return scope.provide("gameplay.storage",scope.package_id,self)
func bind_scene(world:Node,authority:bool)->void:
	var seen:Dictionary={}
	var loot:Node=world.get("corpse_loot")
	if loot!=null and not authority:
		# Never install private guest patches in a saved world owner.
		var mirror:RefCounted=ClassDB.instantiate("NativeContainerStore")
		if mirror.configure(world.player_hud.inventory,4096,8):
			loot.remote_view=true;loot.ui.store=mirror
	for owner:Dictionary in catalog(world).values():
		if owner.get("ui")==null:continue
		if seen.has(owner.ui):continue
		seen[owner.ui]=true
		_bindings.append({"ui":weakref(owner.ui),"processing":owner.ui.is_processing(),"loot":weakref(loot) if owner.has("loot") else null})
		owner.ui.shared_actions=self
		if not authority:owner.ui.set_process(false) # Local authored loot never owns a joined view.
func _profile()->RefCounted:return _profiles.get_ref() if _profiles!=null else null
func _world()->RefCounted:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	return scope.world if scope!=null and not scope.cancelled else null
func catalog(world:Node)->Dictionary:
	var context:RefCounted=_world()
	var all:=preload("res://addons/player_runtime/container_data.gd").storage_catalog(world,context.packages if context!=null else null)
	var loot:Node=world.get("corpse_loot")
	if loot!=null and loot.store!=null:
		all[loot.SHARED_KEY]={"ui":loot.ui,"store":loot.ui.store,"collection":loot,"loot":true}
	return all
func _target(actor:int,key:String,identity:int)->Dictionary:
	var profiles:=_profile()
	if profiles==null or identity<=0:return {"ok":false,"reason":"Container identity unavailable"}
	var state:Dictionary=profiles.actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Authoritative player is not ready"}
	var owners:=catalog(state.world)
	if not owners.has(key):return {"ok":false,"reason":"Container owner unavailable"}
	var owner:Dictionary=owners[key]
	if owner.get("store")==null or not is_instance_valid(owner.get("collection")):return {"ok":false,"reason":"Container owner is no longer active"}
	if owner.has("loot"):
		if not state.get("input_ready",false) or owner.collection.remote_view or owner.collection.shared_pick(state.origin,state.direction,state.body.get_rid())!=identity or owner.store.corpse(identity).is_empty():
			return {"ok":false,"reason":"Look at the fallen zombie within 3 m"}
		state.merge({"owner":owner,"identity":identity,"key":key});return state
	var hit:Dictionary=state.world.structures.blocks.raycast_scene(state.origin,state.origin+state.direction*3.0,7,[state.body.get_rid()])
	if hit.is_empty() or hit.collider!=owner.collection or owner.collection.placement_for_body(hit.rid)!=identity:return {"ok":false,"reason":"Look at this container within 3 m"}
	state.merge({"owner":owner,"identity":identity,"key":key});return state
func open_container(actor:int,key:String,identity:int,inventory_revision:int)->Dictionary:
	var state:=_target(actor,key,identity)
	if not state.get("ok",false):return {"ok":false,"reason":state.get("reason","Container unavailable")}
	if state.inventory.snapshot().revision!=inventory_revision:return {"ok":false,"reason":"Inventory changed; try opening again"}
	if not _views.has(actor) and _views.size()>=MAX_VIEWS:return {"ok":false,"reason":"Container viewer capacity reached"}
	if state.owner.store.is_locked(identity):
		var lock:Dictionary=state.owner.store.lock_state(identity)
		var result:Dictionary=state.owner.store.attempt_unlock(identity,state.inventory,inventory_revision,lock.store_revision)
		if result.get("ok",false):state.owner.collection.set_removal_protected(identity,state.owner.store.requires_protection(identity));_profile().committed()
		if not result.get("opened",false):return {"ok":true,"changed":result.get("ok",false),"revision":int(state.inventory.snapshot().revision),"opened":false,"reason":"Locked · use a lockpick or break the lock"}
	_views[actor]={"key":key,"identity":identity,"revision":-1,"until":Time.get_ticks_msec()+VIEW_MSEC}
	if not _publish(actor,state):_views.erase(actor);return {"ok":false,"reason":"Private container view unavailable"}
	return {"ok":true,"changed":false,"revision":int(state.inventory.snapshot().revision),"opened":true,"reason":"Container opened"}
func keep_container(actor:int,key:String,identity:int)->Dictionary:
	if not _views.has(actor) or _views[actor].key!=key or _views[actor].identity!=identity or not _target(actor,key,identity).get("ok",false):return {"ok":false,"reason":"Container view expired"}
	_views[actor]["until"]=Time.get_ticks_msec()+VIEW_MSEC
	return {"ok":true,"changed":false,"revision":1}
func close_container(actor:int)->Dictionary:
	release(actor);return {"ok":true,"changed":false,"revision":1}
func _active(actor:int,key:String,identity:int)->Dictionary:
	if not _views.has(actor) or _views[actor].key!=key or _views[actor].identity!=identity or Time.get_ticks_msec()>_views[actor]["until"]:return {"ok":false}
	var state:=_target(actor,key,identity)
	if state.get("ok",false) and state.owner.store.is_locked(identity):return {"ok":false}
	return state
func _protect(owner:Dictionary,identity:int,enabled:bool)->bool:
	# Corpse retention is based on native contents, not a removable building.
	return owner.has("loot") or owner.collection.set_removal_protected(identity,enabled)
func move_container(actor:int,key:String,identity:int,deposit:bool,slot:int,count:int,inventory_revision:int,container_revision:int)->Dictionary:
	var state:=_active(actor,key,identity)
	if not state.get("ok",false):return {"ok":false,"reason":"Active reachable container view required"}
	var existed:bool=state.owner.store.requires_protection(identity)
	if deposit and not _protect(state.owner,identity,true):return {"ok":false,"reason":"Container publication unavailable"}
	var result:Dictionary
	if not deposit and slot==TAKE_ALL_SLOT and count==0:
		var hud:Node=state.world.player_hud if state.get("world")!=null and "player_hud" in state.world else null
		result=preload("res://addons/player_runtime/container_rules.gd").take_all(state.owner.store,identity,state.inventory,inventory_revision,container_revision,hud)
		if result.ok and not result.changed:
			return {"ok":true,"changed":false,"revision":inventory_revision,"reason":result.reason}
	else:
		result=state.owner.store.deposit(identity,state.inventory,slot,count,inventory_revision,container_revision) if deposit else state.owner.store.withdraw(identity,state.inventory,slot,count,inventory_revision,container_revision)
	if not result.ok and not existed:_protect(state.owner,identity,false)
	if result.ok:_protect(state.owner,identity,state.owner.store.requires_protection(identity));_views[actor]["until"]=Time.get_ticks_msec()+VIEW_MSEC
	return _profile()._complete_action(state,result)
func drag_container(actor:int,source_chest:bool,target_chest:bool,source:int,target:int,count:int,inventory_revision:int,container_revision:int)->Dictionary:
	# One stable key/identity is already held by the view, so this larger UI
	# gesture uses its active lease rather than accepting another target identity.
	if not _views.has(actor):return {"ok":false,"reason":"Active reachable container view required"}
	var key:String=_views[actor].key;var identity:int=_views[actor].identity
	var state:=_active(actor,key,identity)
	if not state.get("ok",false):return {"ok":false,"reason":"Active reachable container view required"}
	var existed:bool=state.owner.store.requires_protection(identity)
	if not _protect(state.owner,identity,true):return {"ok":false,"reason":"Container publication unavailable"}
	var result:Dictionary=state.owner.store.drag_slots(identity,state.inventory,source_chest,target_chest,source,target,count,inventory_revision,container_revision)
	if not result.ok and not existed:_protect(state.owner,identity,false)
	if result.ok:_protect(state.owner,identity,state.owner.store.requires_protection(identity));_views[actor]["until"]=Time.get_ticks_msec()+VIEW_MSEC
	return _profile()._complete_action(state,result)
func _publish(actor:int,state:Dictionary)->bool:
	if not _views.has(actor):return false
	var current:Dictionary=state.owner.store.container_patch_state()
	var patch:PackedByteArray=state.owner.store.capture_container_patch(PackedInt64Array([state.identity]),current.revision,current.owner)
	if patch.is_empty():return false
	_sequence=(_sequence+1)&0xffffffff
	if _sequence==0:_sequence=1
	# Global revision drives dirty publication; transactions compare this one
	# container's native view revision, which may differ after restoring a save.
	var view:Dictionary=state.owner.store.snapshot(state.identity)
	if not view.get("ok",false):return false
	var fields:Array=["container.v1",actor,state.key,state.identity,int(view.store_revision),patch]
	if not _profile().deliver_private(actor,_sequence,fields):return false
	_views[actor].revision=current.revision;return true
func advance()->void:
	var profiles:=_profile()
	if profiles!=null and _expected.has("revision"):
		if Time.get_ticks_msec()>=_heartbeat and _requests.is_empty():
			_heartbeat=Time.get_ticks_msec()+2000
			if profiles._server:
				var ui:Node=_expected.ui.get_ref()
				if ui!=null and ui.opened:keep_container(1,_expected.key,_expected.identity)
			else:_queue(keep_container,[_expected.key,_expected.identity])
	for actor:int in _views.keys():
		var row:Dictionary=_views[actor]
		var state:=_active(actor,row.key,row.identity)
		if not state.get("ok",false):release(actor);continue
		if state.owner.store.container_patch_state().revision!=row.revision and not _publish(actor,state):release(actor)
func release(actor:int)->void:
	if _views.erase(actor) and _profile()!=null:_profile().deliver_private(actor,0,["container.closed",actor])
func clear()->void:
	for actor:int in _views.keys():release(actor)
	_close_client();_requests.clear();_client_sequence=-1;_close_pending=false
	for binding:Dictionary in _bindings:
		var ui:Node=binding.ui.get_ref()
		if ui!=null and ui.shared_actions==self:ui.shared_actions=null;ui.set_process(binding.processing)
		if binding.loot!=null:
			var loot:Node=binding.loot.get_ref()
			if loot!=null:
				loot.clear_remote();loot.remote_view=false;loot.ui.store=loot.store
	_bindings.clear()
func receive_private(peer:int,packet:Dictionary)->bool:
	if peer!=1 or packet.kind!=Wire.Kind.CHANGE:return false
	var decoded:Dictionary=Wire.decode_value(packet.body)
	if not decoded.get("ok",false) or not decoded.value is Array or decoded.value.is_empty() or decoded.value[0] not in ["container.v1","container.closed"]:return false
	var profiles:=_profile()
	if profiles==null or profiles._port==null or profiles._server:return true
	var fields:Array=decoded.value
	if fields.size()<2 or not fields[1] is int or fields[1]!=profiles._port.actor:return true
	if fields[0]=="container.closed":
		if fields.size()==2:_close_client()
		return true
	if int(packet.sequence)<=_client_sequence:return true
	if _install(fields,false):_client_sequence=packet.sequence
	return true
func install_local(fields:Array)->bool:return _install(fields,true)
func _install(fields:Array,local:bool)->bool:
	var context:=_world()
	if context==null or context.scene==null:return false
	if fields.size()==2 and fields[0]=="container.closed":_close_client();return true
	if fields.size()!=6 or fields[0]!="container.v1" or not fields[2] is String or not fields[3] is int or not fields[4] is int or fields[4]<0 or not fields[5] is PackedByteArray:return false
	if not local and (_expected.get("key")!=fields[2] or _expected.get("identity")!=fields[3]):return false
	var owners:=catalog(context.scene)
	if not owners.has(fields[2]):return false
	var owner:Dictionary=owners[fields[2]]
	if not local:
		if not owner.store.validate_container_patch(fields[5]):return false
		# The real native patch validates all supplied slots before publication.
		var current:Dictionary=owner.store.container_patch_state()
		if not owner.store.restore_container_patch(fields[5],current.revision,current.owner).ok:return false
	_expected={"key":fields[2],"identity":fields[3],"revision":fields[4],"ui":weakref(owner.ui)}
	_heartbeat=Time.get_ticks_msec()+2000
	owner.ui.present_shared(fields[2],fields[3]);return true
func _close_client()->void:
	var ui:Node=_expected.ui.get_ref() if _expected.has("ui") else null
	_expected.clear()
	if ui!=null:ui.close()
func command_receipt(request:int,result:Dictionary)->void:
	if not _requests.erase(request):return
	if not result.ok or result.get("opened",true)==false:_close_client()
	if _close_pending and _requests.is_empty():_close_pending=false;_queue(close_container,[])
func _queue(handler:Callable,arguments:Array)->Dictionary:
	if not _requests.is_empty() or _profile()==null:return {"ok":false,"reason":"Container action pending"}
	var result:Dictionary=_profile().submit_action(handler,arguments,&"storage")
	if result.get("pending",false):_requests[result.request]=true
	return result
func request_open(ui:Node,identity:int)->bool:
	# A second E press must not discard the identity awaiting the first
	# private reply or fall through to picking up a different object.
	if not _requests.is_empty():return true
	var key:String=ui.shared_key()
	_expected={"key":key,"identity":identity,"ui":weakref(ui)}
	var result:=_queue(open_container,[key,identity,int(ui.game.player_hud.inventory.snapshot().revision)])
	if not result.ok:_expected.clear();return false
	return true
func request_move(ui:Node,deposit:bool,slot:int,count:int,inventory_revision:int)->Dictionary:
	if _expected.get("ui")==null or _expected.ui.get_ref()!=ui or not _expected.has("revision"):return {"ok":false,"reason":"Container view not ready"}
	return _queue(move_container,[_expected.key,_expected.identity,deposit,slot,count,inventory_revision,_expected.revision])
func request_take_all(ui:Node,inventory_revision:int)->Dictionary:
	return request_move(ui,false,TAKE_ALL_SLOT,0,inventory_revision)
func request_drag(ui:Node,source_chest:bool,target_chest:bool,source:int,target:int,count:int,inventory_revision:int)->Dictionary:
	if _expected.get("ui")==null or _expected.ui.get_ref()!=ui or not _expected.has("revision"):return {"ok":false,"reason":"Container view not ready"}
	return _queue(drag_container,[source_chest,target_chest,source,target,count,inventory_revision,_expected.revision])
func close_from_ui(ui:Node)->void:
	if not _expected.has("ui") or _expected.ui.get_ref()!=ui:return
	_expected.clear()
	if not _requests.is_empty():_close_pending=true
	else:_queue(close_container,[])
func try_interact(world:Node)->bool:
	var loot:Node=world.get("corpse_loot")
	if loot!=null and loot.ui.shared_actions==self and loot.aimed_id()>0:return loot.ui.try_open()
	for name:String in ["storage","pack_storage"]:
		if not name in world:continue
		var ui:Node=world.get(name)
		if ui!=null and ui.aimed_id()>0:return ui.try_open()
	return false
