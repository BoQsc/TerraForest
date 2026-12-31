# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## World-local private state. Legacy host payloads keep their existing owners
## and sections; the profile table owns only remote state and verifier records.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
var _scope:WeakRef
var _players:RefCounted
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const ActionContext=preload("res://addons/player_runtime/world_action_context.gd")
const ToolView=preload("res://addons/player_runtime/tool_view.gd")
const Rally=preload("res://addons/player_runtime/quest_rally.gd")
const QuestWorld=preload("res://addons/player_runtime/quest_world.gd")
var _strikes:Dictionary={}
var _recent_digs:Dictionary={}
var _next_fire:Dictionary={}
var _reload_poses:Dictionary={}
var _fire_request:=-1
var _merchant_pending:Dictionary={}
var _merchant_sequence:=0
var _merchant_parts:Dictionary={}
const QUEST_BUDGET:=10240 # Leave 6 KiB for the other private components and archive.
const QUEST_PART:=3584
var _attack:WeakRef
var _construction:WeakRef
var _building:RefCounted
var _feedback:RefCounted
var _presentation:WeakRef
var _selected_slot:=-2
var _selection_request:=-1
var _queued_action:Dictionary={}
var _recent_actions:Array[StringName]=[]
var last_gather_result:Dictionary={}
var _inventory:WeakRef
var _private_sources:Dictionary={}
var _session:WeakRef
var _port:RefCounted
var _game_owner:WeakRef
var _server:=false
var _commands:RefCounted
var _host_actor:RefCounted
var _controls:WeakRef
var _control_requests:Dictionary={}
var _world_requests:Dictionary={}
var _containers:WeakRef
var _streams:Dictionary={}
var _connections:Dictionary={}
var _deliveries:Dictionary={}
var _requested:Dictionary={}
var _world:=PackedByteArray()
var _credential:=PackedByteArray()
var _client_ready:=false
var _host_principal:=0
var last_error:=""
func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled or not ClassDB.class_exists("NativeSessionPlayers"):return false
	_scope=weakref(context);identity=context.package_id+".players"
	schema_version=ClassDB.class_get_integer_constant("NativeSessionPlayers","VERSION")
	for provider:Dictionary in context.entries("game.session"):
		if _session!=null:return false
		_session=weakref(provider.value)
	if _session!=null and not context.subscribe(_session.get_ref().changed,_session_changed):return false
	return context.provide_state(self) and context.provide("gameplay.profiles",context.package_id,self) and context.provide("session.domain",context.package_id,self)
func bind_inventory(source:RefCounted)->bool:
	if _inventory!=null or source==null:return false
	if not bind_private_source("inventory",source):return false
	_inventory=weakref(source);return true
func bind_private_source(component:String,source:RefCounted)->bool:
	if component.is_empty() or source==null:return false
	if _private_sources.has(component):return _private_sources[component].get_ref()==source
	_private_sources[component]=weakref(source);return true
func private_source(component:String)->RefCounted:return _private_sources[component].get_ref() if _private_sources.has(component) else null
func _bind_private(principal:int,profile:int)->bool:
	for reference:WeakRef in _private_sources.values():
		var source:RefCounted=reference.get_ref()
		if source==null or not source.bind_profile(principal,profile):return false
	return not _private_sources.is_empty()
func _unbind_private(profile:int)->void:
	for reference:WeakRef in _private_sources.values():
		var source:RefCounted=reference.get_ref()
		if source!=null and source.native_owner!=null:source.native_owner.unbind_owner(profile)
func state_revision(component:String,local_revision:int)->int:
	var source:=private_source(component)
	if source==null or source.native_owner==null:return -1
	if source._authority:return local_revision
	if not source.baseline_ready():return -1
	return source.native_owner.authority_revision(local_revision) if source.native_owner.has_method("authority_revision") else local_revision
func prepare_game_world(scene:Node,server:bool)->Dictionary:
	if not server:return {"ok":true}
	if scene==null or not "persistence" in scene or scene.persistence.location_baselines==null:return {"ok":false,"reason":"Persistent world identity owner unavailable"}
	if scene.persistence.location_baselines.world_identity().is_empty() and _players!=null:
		return {"ok":false,"reason":"Existing legacy player profiles require their original world identity; saved data retained"}
	if not scene.persistence.ensure_session_identity():return {"ok":false,"reason":"Open this legacy world writable before hosting persistent players"}
	return {"ok":true}
func bind_containers(service:RefCounted)->bool:
	if service==null or _containers!=null:return false
	_containers=weakref(service);return true
func containers()->RefCounted:return _containers.get_ref() if _containers!=null else null
func bind_presentation(source:RefCounted)->bool:
	if source==null or _presentation!=null:return false
	_presentation=weakref(source);return true
func presentation()->RefCounted:return _presentation.get_ref() if _presentation!=null else null
func select_carried(actor:int,slot:int)->Dictionary:
	var state:=actor_context(actor);var view:=presentation()
	if view==null or not state.get("ok",false):return {"ok":false,"reason":"Authoritative player view unavailable"}
	return view.select(state,slot)
func _sync_carried()->void:
	var controls:Node=_controls.get_ref() if _controls!=null else null
	if presentation()==null or controls==null or _selection_request>=0 or not _queued_action.is_empty() or (_port!=null and _port.pending_request()>0) or not action_ready():return
	# The authority already refreshes contents of its selected inventory slot.
	# Resending on private item changes can race the inventory projection and
	# block a queued gameplay intent behind a stale cosmetic request.
	if controls.active_slot==_selected_slot:return
	var result:=submit_action(select_carried,[controls.active_slot])
	if result.get("ok",false):
		_selected_slot=controls.active_slot
		if result.get("pending",false):_selection_request=result.request
func _source()->RefCounted:return _inventory.get_ref() if _inventory!=null else null
func source_stopped(source:RefCounted)->void:
	var owned:=false
	for reference:WeakRef in _private_sources.values():owned=reference.get_ref()==source or owned
	if not owned:return
	var controls:Node=_controls.get_ref() if _controls!=null else null
	if controls!=null:controls.clear_transfer_binding(move_from_controls)
	var combat:=_combat()
	if combat!=null and combat.session_reload==reload_from_controls:
		combat.session_reload_request=-1
		combat.session_reload_pose=Callable();combat.cancel_reload();combat.session_reload=Callable();combat.session_fire=Callable();combat.session_counts.clear()
		combat.cancel_session_input()
	_reload_poses.clear()
	_next_fire.clear();_fire_request=-1
	var shop:=_merchant()
	if shop!=null and shop.ui.session_request==merchant_from_controls:
		shop.ui.close();shop.ui.session_request=Callable();shop.session_stock=null
		shop.game.quests.bind_party(null)
		shop.game.quests.session_view=null
	_merchant_pending.clear();_merchant_sequence=0;_merchant_parts.clear()
	var attack:RefCounted=_attack.get_ref() if _attack!=null else null
	if attack!=null and attack.action_request==gather_from_controls:attack.action_request=Callable();attack.action_cancel=Callable()
	_attack=null;_clear_construction();_strikes.clear();_recent_digs.clear();last_gather_result.clear()
	if _feedback!=null:_feedback.close()
	_controls=null;_control_requests.clear();_world_requests.clear()
	_recent_actions.clear()
	_queued_action.clear()
	_selected_slot=-2;_selection_request=-1
	if containers()!=null:containers().clear()
	for row:Dictionary in _connections.values():_unbind_private(row.profile);release(row.principal)
	_connections.clear();_deliveries.clear();_requested.clear();_release_host()
func _session_changed()->void:_advance_session.call_deferred()
func _advance_session()->void:
	var session:RefCounted=_session.get_ref() if _session!=null else null
	if _context()==null or session==null:return
	if session.mode=="idle":
		if _game_owner==null:_release_host()
		_requested.clear();return
	if session.mode!="hosting":return
	if not ensure_authority(session.world_identity()):last_error="Saved player profiles belong to another world";return
	_world=session.world_identity()
	if session.principal>0 and _players.profile_for(session.principal)==0:
		if not bind_host(session.principal).ok or _source()==null or not _bind_private(session.principal,1):last_error="Host profile binding refused";return
	for row:Dictionary in session.roster():
		if row.state!="active" or row.principal==session.principal or _requested.has(row.principal):continue
		_requested[row.principal]=true
		var result:Dictionary=session.grant_domain(row.principal,_scope.get_ref().package_id)
		if not result.ok:_requested.erase(row.principal);last_error=result.get("reason","Gameplay admission unavailable")
func _bind_commands()->bool:
	if _commands!=null:return true
	if _building==null:_building=preload("construction_actions.gd").new();_building.attach(self)
	_contact_feedback()
	_commands=Dispatch.new()
	for handler:Callable in [confirm_profile,move_stack,drop_supply,collect_supply,begin_gather,cancel_gather,craft_items,spend_skill,wear_clothing,consume_item,place_block,select_carried,developer_grant,developer_spawn,reload_item,fire_item,reload_pose,use_bucket,visit_merchant,trade_goods,activate_party_quest,vehicle_item]:
		if not _commands.register(handler,command_revision,&"gameplay"):return false
	for handler:Callable in [_building.begin_variant,_building.outcome,_building.place_object,_building.place_ground,_building.toggle_door]:
		if not _commands.register(handler,command_revision,&"construction"):return false
	if not _commands.register(_feedback.contact_result,command_revision,&"gameplay"):return false
	if containers()!=null:
		for handler:Callable in [containers().open_container,containers().keep_container,containers().close_container,containers().move_container,containers().drag_container]:
			if not _commands.register(handler,command_revision,&"storage"):return false
	return true
func command_revision()->int:return schema_version
func bind_game_domain(owner:RefCounted,port:RefCounted,parent:Node,server:bool,_role:int=0)->bool:
	if _port!=null or owner==null or port==null or not port.is_domain_port() or not _bind_commands():return false
	if server and (not ensure_authority(owner.world_identity()) or _source()==null):return false
	_game_owner=weakref(owner);_server=server;_world=owner.world_identity();_port=port
	if not port.attach(_commands) or not port.start_domain(parent,server):_port=null;_game_owner=null;return false
	port.admitted.connect(_admitted);port.disconnected.connect(_disconnected);port.document_packet.connect(_document)
	port.receipt.connect(_receipt)
	return true
func game_admission_data(owner:RefCounted)->PackedByteArray:
	if _server or _game_owner==null or _game_owner.get_ref()!=owner:return PackedByteArray()
	_credential=_load_credential(_world)
	return _credential
func admit_game_actor(_owner:RefCounted,_peer:int,_role:int=0)->Dictionary:return {"ok":false,"reason":"Private profile proof required"}
func admit_game_participant(owner:RefCounted,peer:int,_role:int,proof:PackedByteArray)->Dictionary:
	if not _server or _game_owner==null or _game_owner.get_ref()!=owner or _port==null or proof.size() not in [0,40]:return {"ok":false,"reason":"Invalid profile admission"}
	var principal:int=owner.connection_principal(peer)
	if principal<=0 or _connections.has(peer):return {"ok":false,"reason":"Active connection required"}
	var result:Dictionary=create_player(principal) if proof.is_empty() else authenticate(principal,proof)
	if not result.ok:return {"ok":false,"reason":"Saved profile credential refused"}
	var profile:int=result.profile
	if not _bind_private(principal,profile) or not _port.admit_domain_actor(owner,peer,profile,_streams.has(profile)):
		_unbind_private(profile);release(principal);return {"ok":false,"reason":"Profile stream binding refused"}
	_streams[profile]=true;_connections[peer]={"principal":principal,"profile":profile,"confirmed":false}
	_deliveries[peer]=result.get("credential",proof)
	return {"ok":true,"actor":profile}
func _admitted(peer:int,profile:int,_last:int)->void:
	if _server:
		if _deliveries.has(peer):_port.send_document(peer,Wire.Kind.CHANGE,1,Wire.encode_value([_world,profile,_deliveries[peer]]))
	else:
		_client_ready=false
func _document(peer:int,packet:Dictionary)->void:
	if _server:return
	if _feedback!=null and _feedback.receive_private(peer,packet):return
	if containers()!=null and containers().receive_private(peer,packet):return
	var decoded:Dictionary=Wire.decode_value(packet.body)
	if peer==1 and packet.kind==Wire.Kind.CHANGE and decoded.ok and decoded.value is Array and decoded.value.size()==4 and decoded.value[0] in ["merchant.v1","merchant.part","merchant.end"]:
		if packet.sequence>_merchant_sequence:_receive_shop(packet.sequence,decoded.value)
		return
	if peer!=1 or packet.kind!=Wire.Kind.CHANGE or packet.sequence!=1 or not decoded.ok or not decoded.value is Array or decoded.value.size()!=3:last_error="Invalid private profile delivery";return
	var fields:Array=decoded.value
	if not fields[0] is PackedByteArray or fields[0]!=_world or not fields[1] is int or fields[1]!=_port.actor or not fields[2] is PackedByteArray or fields[2].size()!=40 or fields[2].decode_u64(0)!=fields[1] or (not _credential.is_empty() and _credential!=fields[2]):last_error="Private profile identity refused";return
	if not _save_credential(_world,fields[2]) or _source()==null or not _bind_private(0,fields[1]):last_error="Private profile storage/binding unavailable";return
	_credential=fields[2]
	var request:=Command.new(_port.last_request+1,Dispatch.operation_for(confirm_profile,&"gameplay"),[],schema_version)
	if not _port.submit(request,_port.epoch):last_error="Profile confirmation could not be queued"
func confirm_profile(actor:int)->Dictionary:
	var session:RefCounted=_game_owner.get_ref() if _game_owner!=null else null
	if not _server or session==null or _source()==null:return {"ok":false,"reason":"Profile authority unavailable"}
	for peer:int in _connections:
		var row:Dictionary=_connections[peer]
		if row.profile!=actor:continue
		for reference:WeakRef in _private_sources.values():
			var source:RefCounted=reference.get_ref()
			if source==null or not session.authorize_private_source(self,row.principal,source.identity,actor):return {"ok":false,"reason":"Private projection admission unavailable"}
		row.confirmed=true
		_deliveries.erase(peer)
		if "social" in session and session.connection_principal(peer)==row.principal:
			session.social.profile_confirmed(row.principal,actor)
		var result:Dictionary={"ok":true,"changed":false,"revision":schema_version}
		var state:=owners(row.principal)
		_include_counts(result,state)
		_sync_shop(row,state)
		return result
	return {"ok":false,"reason":"Active profile required"}
func deliver_private(actor:int,sequence:int,fields:Array)->bool:
	if actor==1:return containers()!=null and containers().install_local(fields)
	if not _server or _port==null:return false
	for peer:int in _connections:
		var row:Dictionary=_connections[peer]
		if row.profile==actor and row.confirmed and _principal_for_profile(actor)==row.principal:
			return _port.send_document(peer,Wire.Kind.CHANGE,sequence,Wire.encode_value(fields))
	return false
func _principal_for_profile(profile:int)->int:
	if profile==1:return _host_principal
	var session:RefCounted=_session.get_ref() if _session!=null else null
	if session==null or session.mode!="hosting":return 0
	for peer:int in _connections:
		var row:Dictionary=_connections[peer]
		if row.profile==profile and row.confirmed and session.connection_principal(peer)==row.principal:return row.principal
	return 0
## One trusted action boundary resolves current canonical owners and physical
## authority. Consumers never accept a peer-supplied body, transform or profile ID.
func actor_context(actor:int)->Dictionary:
	var context:RefCounted=_context();var session:RefCounted=_session.get_ref() if _session!=null else null
	if context==null or session==null or session.mode!="hosting" or context.scene==null:return {"ok":false}
	var principal:=_principal_for_profile(actor);var state:Dictionary=owners(principal)
	if not state.get("ok",false):return {"ok":false}
	if state.has("life") and state.life.snapshot().dead:return {"ok":false}
	var world:Node=context.scene
	if not world.startup_complete or world.loading_active or world.shutdown_requested:return {"ok":false}
	for provider:Dictionary in context.packages.entries("replication.source"):
		if not provider.value.has_method("authoritative_actor"):continue
		var body:Dictionary=provider.value.authoritative_actor(principal)
		if not body.get("ok",false):continue
		if body.body.has_meta("_tf_session_carrier"):return {"ok":false}
		state.merge(body);state.world=world;state.principal=principal;return state
	return {"ok":false}
## Only the stable actor is supplied by the dispatcher. Inventory costs and
## state come from its native owner, never a client-provided slot snapshot.
func move_stack(actor:int,source:int,destination:int,count:int,revision:int)->Dictionary:
	var state:Dictionary=actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Active player profile required"}
	var result:Dictionary=state.inventory.transfer(source,destination,count,revision)
	return _complete_action(state,result)
func craft_items(actor:int,recipe:int,batches:int,revision:int,progression_revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Active player profile required"}
	if state.progression.snapshot().revision!=progression_revision:return {"ok":false,"reason":"Progression changed"}
	var result:Dictionary=preload("res://addons/player_runtime/crafting.gd").craft(state.inventory,recipe,batches,revision,state.progression,state.get("survival"))
	return _complete_action(state,result)
func spend_skill(actor:int,skill:int,revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Active player profile required"}
	return _complete_action(state,state.progression.spend(skill,revision))
func wear_clothing(actor:int,taking:bool,source:int,destination:int,revision:int,equipment_revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false) or not state.has("equipment"):return {"ok":false,"reason":"Active equipment owner required"}
	if source<0 or source>=32 or destination<0 or destination>=32 or state.equipment.container_patch_state().revision!=equipment_revision:return {"ok":false,"reason":"Equipment changed"}
	var carried:Dictionary=state.inventory.snapshot();var worn:Dictionary=state.equipment.snapshot(1)
	var types:Dictionary=preload("res://addons/player_runtime/character_panel.gd").TYPES
	if taking:
		if source>=3 or not state.equipment.has_contents(1) or (carried.slots[destination].count>0 and types.get(int(carried.slots[destination].item),-1)!=source):return {"ok":false,"reason":"Choose compatible clothing storage"}
	else:
		if destination>=3 or types.get(int(carried.slots[source].item),-1)!=destination:return {"ok":false,"reason":"Choose compatible clothing"}
	return _complete_action(state,state.equipment.drag_slots(1,state.inventory,taking,not taking,source,destination,1,revision,worn.store_revision))
func consume_item(actor:int,slot:int,revision:int,survival_revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false) or not state.has("survival"):return {"ok":false,"reason":"Active survival owner required"}
	var result:Dictionary=state.survival.use(state.inventory,state.progression,slot,revision,survival_revision)
	if result.ok:result.merge({"slot":slot})
	return _complete_action(state,result)
func use_bucket(actor:int,slot:int,pour:bool,revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("input_ready",false) or slot<0 or slot>=10 or _building==null:return {"ok":false,"reason":"Select a bucket on the toolbelt"}
	var snapshot:Dictionary=state.inventory.snapshot()
	var item:int=snapshot.slots[slot].item
	if snapshot.revision!=revision or item<401 or item>411:return {"ok":false,"reason":"Bucket changed"}
	var replay:RefCounted=_building._replay()
	if replay==null:return {"ok":false,"reason":"Shared water unavailable"}
	return _complete_action(state,replay.transfer_bucket(state,slot,pour,revision))
func bucket_from_controls(slot:int,pour:bool,revision:int)->Dictionary:
	return _world_action(use_bucket,[slot,pour,revision])

func _merchant()->Node:
	var context:=_context()
	return context.scene.get("trader") if context!=null and context.scene!=null else null

static func _new_quest_log(inventory:RefCounted)->RefCounted:
	var logbook:RefCounted=ClassDB.instantiate("NativeQuestLog")
	return logbook if logbook.configure(inventory,601) else null

# Import definitions only. Older guest profiles already contain the first mine.
static func _prepare_expedition(logbook:RefCounted,world_log:RefCounted)->bool:
	var world:Dictionary=world_log.snapshot()
	var before:Dictionary=logbook.snapshot()
	var entries:Array=world_log.get_locations()
	var upgraded:=false
	# Existing guests can have the same location count and an older mine.
	if before.locations>0 and before.seed==world.seed:
		for entry:Dictionary in entries:
			if not QuestWorld.Blackridge.extended(entry):continue
			var previous:=QuestWorld.location_for(logbook,entry.key)
			if previous.get("residents",[]).size()==13 and previous.containers==entry.containers:
				upgraded=QuestWorld.Blackridge.upgrade_journal(logbook,entry,world.introduction!=0,QUEST_BUDGET)
				if not upgraded:return false
			break
	if world.locations<=before.locations:return upgraded
	if world.introduction!=0:
		for index in entries.size():
			if entries[index].layout=="coal_mine":
				entries.push_front(entries.pop_at(index))
				break
	var original:PackedByteArray=logbook.capture_storage_snapshot()
	# For unusually large catalogs find the largest prefix that fits. Native
	# registration preserves existing definitions, cycles and completion counts.
	var low:=0
	var high:=entries.size()
	var count:=high
	while low<high:
		if not logbook.register_locations(world.seed,entries.slice(0,count)).ok:return false
		if logbook.capture_storage_snapshot().size()<=QUEST_BUDGET:low=count
		else:
			logbook.restore_storage_snapshot(original)
			high=count-1
		count=(low+high+1)>>1
	if low==0:return false
	if logbook.snapshot().locations==before.locations:logbook.register_locations(world.seed,entries.slice(0,low))
	if before.locations==0 and world.introduction!=0:logbook.initialize_introduction(logbook.snapshot().revision)
	return upgraded or logbook.snapshot().locations>before.locations

static func _shop_frames(revision:int,stock:PackedByteArray,quests:PackedByteArray)->Array:
	var single:=["merchant.v1",revision,stock,quests]
	if not Wire.encode_value(single).is_empty():return [single]
	var frames:Array=[]
	for offset in range(0,quests.size(),QUEST_PART):
		frames.append(["merchant.part",offset,quests.size(),quests.slice(offset,offset+QUEST_PART)])
	frames.append(["merchant.end",revision,stock,quests.size()])
	return frames

func _receive_shop(sequence:int,fields:Array)->void:
	if fields[0]=="merchant.part":
		if not fields[1] is int or not fields[2] is int or not fields[3] is PackedByteArray:return
		if fields[2]<=0 or fields[2]>QUEST_BUDGET or fields[3].size()>QUEST_PART:return
		if fields[1]==0:_merchant_parts={"sequence":sequence,"size":fields[2],"bytes":PackedByteArray()}
		if _merchant_parts.get("sequence",-1)!=sequence or _merchant_parts.size!=fields[2]:return
		var data:PackedByteArray=_merchant_parts.bytes
		if data.size()!=fields[1] or data.size()+fields[3].size()>fields[2]:return
		data.append_array(fields[3]);_merchant_parts.bytes=data
		return
	if fields[0]=="merchant.end":
		if _merchant_parts.get("sequence",-1)!=sequence or fields[3]!=_merchant_parts.size or _merchant_parts.bytes.size()!=fields[3]:return
		fields=["merchant.v1",fields[1],fields[2],_merchant_parts.bytes]
	_merchant_parts.clear()
	if _install_shop(fields):_merchant_sequence=sequence

func _sync_shop(row:Dictionary,state:Dictionary)->void:
	var shop:=_merchant()
	if shop==null or not state.has("quests") or state.profile==1:return
	if not row.has("shop_seen") and _prepare_expedition(state.quests,shop.game.quests.store):committed()
	var stock:RefCounted=shop.trader.stock
	var revisions:=[stock.snapshot().revision,state.quests.snapshot().revision]
	if row.get("shop_seen",[])==revisions:return
	_merchant_sequence+=1
	for fields:Array in _shop_frames(revisions[0],stock.capture_storage_snapshot(),state.quests.capture_storage_snapshot()):
		if not deliver_private(state.profile,_merchant_sequence,fields):return
	row.shop_seen=revisions

func _install_shop(fields:Array)->bool:
	var shop:=_merchant()
	if shop==null or not fields[1] is int or not fields[2] is PackedByteArray or not fields[3] is PackedByteArray:return false
	var stock:RefCounted=shop.trader.stock.snapshot_view(fields[2],fields[1])
	var view:RefCounted=shop.game.quests.session_view
	var previous:Dictionary=shop.game.quests.current()
	if view==null or stock==null or not view.restore_storage_snapshot(fields[3]):return false
	if shop.session_stock==null:shop.session_stock=preload("res://addons/player_runtime/trader_inventory.gd").new()
	shop.session_stock.stock=stock
	shop.game.quests.shared_update(previous)
	if shop.ui.opened:shop.ui.refresh(true);shop.ui.refresh_quests()
	return true

func _advance_merchants()->void:
	var shop:=_merchant()
	if shop==null:return
	for row:Dictionary in _connections.values():
		if not row.confirmed:continue
		var state:=owners(row.principal)
		if not state.has("quests"):continue
		if state.quests.snapshot().phase==3:
			var actor:=actor_context(state.profile)
			if actor.get("ok",false) and shop.game.quests.advance_guest(state.quests,actor.body.global_position):committed()
		_sync_shop(row,state)
	var roster:=_roster()
	if roster!=null:
		for id:int in roster.players:
			if roster.party(id)==id and not roster.objective(id).is_empty():_sync_objective(roster,id)

func _sync_objective(roster:RefCounted,id:int,key:int=0)->void:
	if key==0:key=roster.objective(id).get("key",0)
	var progress:Dictionary={}
	for member:int in roster.members(id):
		var profile:=owners(member)
		if not profile.has("quests"):continue
		var state:Dictionary=profile.quests.snapshot()
		if state.phase not in [3,4] or state.key!=key:continue
		var left:=maxi(0,state.target_count-state.defeated)
		if progress.is_empty() or left<progress.left:
			progress={"key":key,"title":String(state.location.title).left(96),"left":left,"total":state.target_count}
	roster.set_objective(id,progress)

func _at_shop(actor:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("input_ready",false) or not state.world.trader.reachable_from(state.origin,state.body):return {}
	return state

func _roster()->RefCounted:
	var session:RefCounted=_session.get_ref() if _session!=null else null
	return session.social if session!=null and "social" in session else null

func _party_members(roster:RefCounted,id:int,key:int,expedition:bool)->Dictionary:
	var eligible:Array=[]
	for member:int in roster.members(id):
		var profile:=owners(member)
		var title:String=roster.players[member].name
		if not profile.has("quests") or _principal_for_profile(profile.profile)!=member:
			return {"ok":false,"reason":"Waiting for %s to finish joining."%title}
		var state:Dictionary=profile.quests.snapshot()
		if state.phase!=0:return {"ok":false,"reason":"%s already has a quest. Finish it first."%title}
		var entry:=QuestWorld.location_for(profile.quests,key)
		if entry.is_empty():return {"ok":false,"reason":"This location is unavailable for %s."%title}
		if expedition and entry.completed>0:continue # Intro supplies and the introductory reward stay one-time.
		if not expedition and state.introduction in [1,2]:
			return {"ok":false,"reason":"Finish %s’s introductory expedition first."%title}
		eligible.append(profile)
	if eligible.is_empty():return {"ok":false,"reason":"Everyone has claimed this location."}
	return {"ok":true,"eligible":eligible}

func _reset_conflict(entry:Dictionary,own_reservation:int=0)->String:
	var roster:=_roster()
	if roster==null:return ""
	for id:int in roster.players:
		var profile:=owners(id)
		if not profile.has("quests"):continue
		var state:Dictionary=profile.quests.snapshot()
		if state.key==entry.key and state.phase in [1,2,3] and not (state.phase==1 and id==own_reservation):return "%s is still on this quest."%roster.players[id].name
		var actor:=actor_context(profile.profile)
		if is_instance_valid(actor.get("body")) and entry.bounds.has_point(actor.body.global_position):
			return "%s must leave the quest area first."%roster.players[id].name
	return ""

func _reserve_party(roster:RefCounted,state:Dictionary,action:String,value:int)->Dictionary:
	var expedition:=action=="expedition"
	var status:Dictionary=state.quests.snapshot()
	if not roster.reservation(state.principal).is_empty():return {"ok":false,"reason":"Your party already reserved a quest."}
	if status.phase!=0 or expedition!=(status.introduction==2) or status.introduction==1:return {"ok":false,"reason":"Check your current quest."}
	var entry:Dictionary={}
	if expedition:
		for candidate:Dictionary in state.quests.get_locations():
			if candidate.layout=="coal_mine":entry=candidate;break
	else:
		entry=QuestWorld.location_for(state.quests,value)
		if action!="restore_site":
			var available:Dictionary=state.world.quests.check_shared(entry)
			if not available.ok:return available
	if entry.is_empty() or (expedition and entry.completed!=0):return {"ok":false,"reason":"Quest unavailable."}
	var group:=_party_members(roster,state.principal,entry.key,expedition)
	if not group.ok:return group
	if not roster.reserve(state.principal,entry.key,expedition,action=="restore_site"):return {"ok":false,"reason":"Party changed."}
	return {"ok":true,"changed":false,"revision":status.revision,"reason":"Party quest reserved. Press E at the gold ? to start."}

# Stage every participant on native copies before publishing anything. A full
# pack, changed membership or incompatible log cannot partially start a job.
func _stage_party_member(profile:Dictionary,job:Dictionary,point:Vector3)->Dictionary:
	var inventory:RefCounted=profile.inventory
	var bag:RefCounted=inventory.snapshot_view(inventory.capture_storage_snapshot(),inventory.snapshot().revision)
	if bag==null:return {}
	var logbook:=_new_quest_log(bag)
	if logbook==null or not logbook.restore_storage_snapshot(profile.quests.capture_storage_snapshot()):return {}
	var supplies:bool=job.expedition and logbook.snapshot().introduction in [1,2]
	if supplies:
		if logbook.snapshot().introduction==1 and not logbook.talk_to_trader(logbook.snapshot().revision).ok:return {}
		if not logbook.accept_first_visit(job.key,bag,logbook.snapshot().revision,bag.snapshot().revision).ok:return {"blocked":"needs room for expedition supplies"}
	elif not QuestWorld.start_shared(logbook,job.key).ok:return {}
	logbook.advance_search(point,0)
	var snapshot:PackedByteArray=logbook.capture_storage_snapshot()
	if not profile.quests.validate_snapshot(snapshot):return {}
	return {"profile":profile,"quests":snapshot,"supplies":bag.capture_storage_snapshot() if supplies else PackedByteArray()}

# A destructive repeat is a separate, explicitly authorised reservation.
# Each profile is staged before the existing checkpoint operation begins.
func _full_activation(state:Dictionary,job:Dictionary,entry:Dictionary,prepared:Array)->Dictionary:
	var roster:=_roster()
	var session:RefCounted=_session.get_ref()
	var source:RefCounted=session.get("_world_source")
	if source==null or not source.has_method("reserve_location"):return {"ok":false,"reason":"A shared saved world is required."}
	var principal:int=state.principal
	var party:bool=job.serial>0
	var conflict:=_reset_conflict(entry,0 if party else principal)
	if not conflict.is_empty():return {"ok":false,"reason":conflict}
	if session.activity!=null and (not session.activity._rides.is_empty() or not session.activity._trips.is_empty()):
		return {"ok":false,"reason":"Finish vehicle trips and travel first."}
	for peer:int in session._peers:
		if session.connection_principal(peer)==0:return {"ok":false,"reason":"Wait for players to finish joining."}
	var participants:Array=roster.members(principal) if party else [principal]
	var author:int=job.get("author",job.owner)
	var previous:Dictionary=state.world.quests.current()
	for staged:Dictionary in prepared:staged.revision=staged.profile.quests.snapshot().revision
	var valid:=func()->bool:
		if session.mode!="hosting" or session._world_source!=source or not roster.players.has(author) or (author!=1 and not roster.is_admin(author)):return false
		if party and (roster.members(principal)!=participants or roster.reservation(principal).get("serial",0)!=job.serial or roster.reservation(principal).get("author",0)!=author or author not in participants):return false
		for staged:Dictionary in prepared:
			if _principal_for_profile(staged.profile.profile) not in participants or staged.profile.quests.snapshot().revision!=staged.revision:return false
		return true
	if not valid.call():return {"ok":false,"reason":"The original host or admin must still be present. Reserve again."}
	var activate:=func()->bool:
		for staged:Dictionary in prepared:
			if not staged.profile.quests.restore_storage_snapshot(staged.quests):return false
		return true
	var finish:=func(ok:bool,reason:String)->void:
		if ok:
			if party and roster.reservation(principal).get("serial",0)==job.serial:
				roster.finish_reservation(principal)
				_sync_objective(roster,principal,entry.key)
			state.world.quests.shared_update(previous)
			committed()
		for member:int in participants:
			if roster.players.has(member):roster.notice(member,"Location restored. Quest started." if ok else reason)
	var result:Dictionary=state.world.quests.resetter.begin({"state":{"phase":1,"key":entry.key,"location":entry},"source":source,"valid":valid,"activate":activate,"finish":finish})
	if not result.ok:return result
	roster._server_notice("Restoring %s. Gameplay will resume after the save."%entry.title)
	return {"ok":true,"changed":false,"revision":state.inventory.snapshot().revision,"reason":"Restoring the quest location…"}

func _activate_personal(state:Dictionary)->Dictionary:
	var status:Dictionary=state.quests.snapshot()
	if status.phase!=1 or not Rally.reachable(state,status.location):return {"ok":false,"reason":"Aim at your reserved location marker."}
	var logbook:=_new_quest_log(state.inventory)
	if logbook==null or not logbook.restore_storage_snapshot(state.quests.capture_storage_snapshot()):return {"ok":false,"reason":"Quest unavailable."}
	var cycle:Dictionary=logbook.begin_reset(logbook.snapshot().revision)
	if not cycle.ok or not logbook.finish_reset(cycle.cycle,true,cycle.revision).ok:return {"ok":false,"reason":"Invalid reservation."}
	logbook.advance_search(status.location.marker,0)
	return _full_activation(state,{"serial":0,"owner":state.principal},status.location,[{"profile":state,"quests":logbook.capture_storage_snapshot()}])

func activate_party_quest(actor:int,serial:int)->Dictionary:
	var state:=actor_context(actor)
	var roster:=_roster()
	if roster==null or not state.get("input_ready",false):return {"ok":false,"reason":"Active player required."}
	var job:Dictionary=roster.reservation(state.principal)
	if serial==0:return _activate_personal(state)
	if job.is_empty() or job.serial!=serial:return {"ok":false,"reason":"Party quest no longer pending."}
	var location:=QuestWorld.location_for(state.quests,job.key)
	if location.is_empty() or not Rally.reachable(state,location):return {"ok":false,"reason":"Move closer and aim at the gold question mark."}
	var group:=_party_members(roster,state.principal,job.key,job.expedition)
	if not group.ok:return group
	var reset:=false
	if not job.expedition and not job.get("restore_site",false):
		for participant:Dictionary in group.eligible:
			var candidate:=QuestWorld.location_for(participant.quests,job.key)
			if candidate.completed>0:location=candidate;break
		var available:Dictionary=state.world.quests.check_shared(location)
		if not available.ok:return available
		reset=available.get("reset",false)
	var prepared:Array=[]
	for profile:Dictionary in group.eligible:
		var staged:=_stage_party_member(profile,job,location.marker)
		if staged.is_empty() or staged.has("blocked"):
			var member:=_principal_for_profile(profile.profile)
			var reason:="%s %s."%[roster.players[member].name,staged.get("blocked","needs to check their quest progress")]
			for other:int in roster.members(member):
				if other!=state.principal:roster.notice(other,reason)
			return {"ok":false,"reason":reason}
		prepared.append(staged)
	if job.get("restore_site",false):return _full_activation(state,job,location,prepared)
	if reset:
		var conflict:=_reset_conflict(location)
		if not conflict.is_empty():return {"ok":false,"reason":conflict}
		var restored:Dictionary=state.world.quests.reset_shared(location)
		if not restored.ok:return restored
	var previous:Dictionary=state.world.quests.current()
	for staged:Dictionary in prepared:
		if not staged.supplies.is_empty():staged.profile.inventory.restore_storage_snapshot(staged.supplies)
		staged.profile.quests.restore_storage_snapshot(staged.quests)
	roster.finish_reservation(state.principal)
	_sync_objective(roster,state.principal,job.key)
	state.world.terrain.changed_since_save=true
	state.world.quests.shared_update(previous)
	return _complete_action(state,{"ok":true,"reason":"Party quest started · "+String(location.title)})

func visit_merchant(actor:int,action:String,value:int)->Dictionary:
	var state:=_at_shop(actor)
	if state.is_empty() or not state.has("quests"):return {"ok":false,"reason":"Approach the trader first"}
	var status:Dictionary=state.quests.snapshot()
	var roster:=_roster()
	if action=="restore_site":
		if roster==null or (state.principal!=1 and not roster.is_admin(state.principal)):return {"ok":false,"reason":"Only the host or an admin can reserve a full reset."}
		if status.phase!=0 or status.introduction in [1,2,3]:return {"ok":false,"reason":"Finish the current quest first."}
		if _session.get_ref().get("_world_source")==null:return {"ok":false,"reason":"A shared saved world is required."}
		var site:=QuestWorld.location_for(state.quests,value)
		if site.is_empty() or not state.world.quests.can_restore_site(site):return {"ok":false,"reason":"This location has no saved original."}
		if roster.party(state.principal)!=0:return _reserve_party(roster,state,action,value)
		if not state.quests.accept(value,status.revision).ok:return {"ok":false,"reason":"Cannot reserve this location."}
		state.world.terrain.changed_since_save=true
		if state.profile==1:state.world.quests.shared_update(status)
		return _complete_action(state,{"ok":true,"reason":"Reserved. Press E at the gold ? to replace this location."})
	if action=="mine_ride":
		var job:Dictionary=roster.reservation(state.principal) if roster!=null else {}
		var key:int=job.key if job.get("expedition",false) else status.key if status.introduction==3 and status.phase==3 else 0
		if key==0:return {"ok":false,"reason":"Accept or reserve the coal-mine expedition first."}
		var trip:Dictionary=state.world.trader.ride.book_shared_expedition(state.principal,QuestWorld.location_for(state.quests,key))
		if not trip.ok:return trip
		return _complete_action(state,trip)
	if action=="ride":
		var service:Node=state.world.trader.ride
		var booked:Dictionary=service.book_shared(state.principal,state.inventory,value,committed)
		if not booked.ok:return booked
		return _complete_action(state,booked)
	if action=="visit" and state.get("principal",1)!=1 and is_instance_valid(state.world.trader.ride) and state.world.trader.ride is Node:
		var session:RefCounted=_game_owner.get_ref() if _game_owner!=null else null
		if session!=null:
			for peer:int in _connections:
				if _connections[peer].principal==state.principal:
					session._control(peer,["towns",state.world.trader.ride.quotes()])
					break
	if roster!=null and roster.party(state.principal)!=0:
		if action in ["accept","expedition"]:return _reserve_party(roster,state,action,value)
		var job:Dictionary=roster.reservation(state.principal)
		if action=="cancel_party" and job.get("serial",0)==value and not job.is_empty():
			if state.principal not in [job.owner,roster.party(state.principal)]:return {"ok":false,"reason":"Only the leader or quest owner can cancel."}
			roster.finish_reservation(state.principal)
			return {"ok":true,"changed":false,"revision":status.revision,"reason":"Party quest cancelled."}
		if action=="visit" and not job.is_empty():return {"ok":true,"changed":false,"revision":status.revision}
	var result:Dictionary
	if action=="visit":
		if status.introduction!=1:return {"ok":true,"changed":false,"revision":status.revision}
		result=state.quests.talk_to_trader(status.revision)
	elif action=="expedition" and status.introduction==2:
		for entry:Dictionary in state.quests.get_locations():
			if entry.layout!="coal_mine":continue
			result=state.quests.accept_first_visit(entry.key,state.inventory,status.revision,value)
			break
	elif action=="accept" and status.phase==0:
		var entry:=QuestWorld.location_for(state.quests,value)
		var ready:Dictionary=state.world.quests.check_shared(entry)
		if not ready.ok:return ready
		if ready.get("reset",false):
			var conflict:=_reset_conflict(entry)
			if not conflict.is_empty():return {"ok":false,"reason":conflict}
		result=state.world.quests.accept_shared(state.quests,value)
		if not result.ok:return result
	elif action=="abandon" and status.phase in [1,3] and status.key==value:
		result=state.quests.abandon(status.revision)
	elif action=="claim" and status.phase==4:
		result=state.quests.claim(state.rewards,state.progression,status.revision)
		if result.get("ok",false):state.rewards.claim_available(state.inventory,state.inventory.snapshot().revision)
	if not result.get("ok",false):return {"ok":false,"reason":"Make room for supplies or check your current quest"}
	state.world.terrain.changed_since_save=true
	if state.profile==1:state.world.quests.shared_update(status)
	var messages:={"expedition":"Expedition accepted","accept":"Quest accepted","abandon":"Quest abandoned","claim":"Reward collected"}
	return _complete_action(state,{"ok":true,"reason":messages.get(action,"")})

func trade_goods(actor:int,item:int,amount:int,buying:bool,revision:int,stock_revision:int,slot:int)->Dictionary:
	var state:=_at_shop(actor)
	if state.is_empty():return {"ok":false,"reason":"Approach the trader first"}
	var merchant:RefCounted=state.world.trader.trader
	var result:Dictionary=merchant.exchange(state.inventory,item,amount,buying,revision,stock_revision,slot)
	if not result.ok:return {"ok":false,"reason":String(result.reason)}
	state.world.terrain.changed_since_save=true
	return _complete_action(state,{"ok":true,"reason":"%s %d × %s"%["Bought" if buying else "Sold",amount,merchant.name_of(item)]})

func merchant_from_controls(action:String,arguments:Array)->Dictionary:
	var shop:=_merchant()
	if shop==null or not _merchant_pending.is_empty():return {"ok":false,"reason":"Wait for the current trade"}
	if shop.game.quests.session_view!=null and shop.session_stock==null:return {"ok":false,"reason":"Waiting for the trader's stock"}
	var value:int=shop.game.player_hud.inventory.snapshot().revision
	if action in ["accept","restore_site","abandon","cancel_party","ride"]:
		if arguments.size()!=1 or not arguments[0] is int:return {"ok":false,"reason":"Choose a quest"}
		value=arguments[0]
	var result:=submit_action(trade_goods,arguments) if action=="trade" else submit_action(visit_merchant,[action,value])
	if result.get("pending",false):
		_merchant_pending={"id":result.request,"action":action,"panel":shop.ui.session_token}
		result.merge({"reason":"Waiting for the trader…"})
	elif action=="visit" and result.ok:
		shop.try_open(shop.game.world_interaction.hit(shop.game))
		result.merge({"reason":""})
	if result.ok and not result.get("pending",false):shop.game.player_hud.refresh()
	return result

func advance_survival()->void:
	var principals:Array=[_host_principal]
	for row:Dictionary in _connections.values():
		if row.confirmed:principals.append(row.principal)
	var dirty:=false
	for principal:int in principals:
		if principal<=0:continue
		var state:Dictionary=owners(principal)
		if state.get("ok",false) and state.has("survival") and actor_context(state.profile).get("ok",false):
			dirty=state.survival.advance(1000) or dirty
			if principal!=_host_principal and state.has("rewards"):
				var delivery:Dictionary=state.rewards.claim_available(state.inventory,state.inventory.get_revision())
				dirty=int(delivery.get("delivered",0))>0 or dirty
	if dirty:committed()
func bind_construction(owner:RefCounted)->bool:
	if owner==null or _construction!=null or owner.action_request.is_valid() or owner.prefab_request.is_valid() or owner.object_request.is_valid() or owner.ground_request.is_valid():return false
	if _building==null:_building=preload("construction_actions.gd").new();_building.attach(self)
	_construction=weakref(owner);owner.action_request=build_from_controls;owner.prefab_request=_building.request
	owner.object_request=_building.request_object
	owner.ground_request=_building.request_ground
	return true
func _clear_construction()->void:
	var owner:RefCounted=_construction.get_ref() if _construction!=null else null
	if owner!=null and owner.action_request==build_from_controls:owner.action_request=Callable()
	if owner!=null and _building!=null and owner.prefab_request==_building.request:owner.prefab_request=Callable()
	if owner!=null and _building!=null and owner.object_request==_building.request_object:owner.object_request=Callable()
	if owner!=null and _building!=null and owner.ground_request==_building.request_ground:owner.ground_request=Callable()
	_construction=null
	if _building!=null:_building.close()
func build_from_controls(slot:int,word:int,revision:int)->Dictionary:
	if not action_ready():return {"ok":false,"reason":"World updating; try again shortly"}
	return _world_action(place_block,[slot,word,revision])
func _building_target(state:Dictionary,word:int)->Dictionary:
	var world:Node=state.world;var definition:Dictionary=world.structures.blocks.decode_block(word)
	var query=preload("res://addons/structures/construction_target.gd")
	var selected:Dictionary=query.query(world,state.origin,state.origin+state.direction*4.0,[state.body.get_rid()],false,int(definition.get("shape",1)),int(definition.get("rotation",0)))
	if selected.is_empty() or not selected.get("placement_ok",false):return selected
	var mesh:Mesh=world.structures.blocks.preview_mesh(definition.shape,definition.rotation)
	var bounds:=AABB(Vector3(selected.target)+mesh.get_aabb().position,mesh.get_aabb().size)
	if not query.clear(world,bounds):selected.placement_ok=false;selected.reason="Placement intersects a player or solid object"
	return selected
func place_block(actor:int,slot:int,word:int,revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false) or not state.get("input_ready",false):return {"ok":false,"reason":"Authoritative player input is not ready"}
	var world:Node=state.world;var blocks:Node3D=world.structures.blocks
	var construction:RefCounted=world.get("construction_inventory")
	if construction==null or not construction.gameplay or not world.terrain.world_ready or world.terrain.pending_edit:return {"ok":false,"reason":"World construction is unavailable"}
	var inventory:Dictionary=state.inventory.snapshot()
	if inventory.revision!=revision or slot<0 or slot>=32:return {"ok":false,"reason":"Inventory changed"}
	var carried:Dictionary=inventory.slots[slot];var definition:Dictionary=blocks.decode_block(word)
	if word<=0 or carried.count<=0 or not Items.MATERIALS.has(carried.item) or definition.is_empty() or carried.item!=101+int(definition.material):return {"ok":false,"reason":"Equip the owned material for this block"}
	var target:Dictionary=_building_target(state,word)
	if target.is_empty() or not target.get("placement_ok",false):return {"ok":false,"reason":target.get("reason","Aim at nearby supported terrain or a building")}
	if not construction.place_block(blocks,state.inventory,target.target,word):return {"ok":false,"reason":construction.reason}
	world.world_attack.durability.forget(world.world_attack.block_key(target.target));world.terrain.changed_since_save=true
	return _complete_placement(state,slot,carried.item,{"ok":true,"reason":"Block placed","cell":target.target,"word":word})
func _combat()->Node:
	var context:=_context()
	return context.scene.get("combat") if context!=null and context.scene!=null else null
static func _new_combat()->RefCounted:return ClassDB.instantiate("NativeCombatState")
static func _new_life()->RefCounted:return ClassDB.instantiate("NativePlayerLife")
static func _include_counts(result:Dictionary,state:Dictionary)->void:
	if state.has("combat"):
		result.merge({"loaded7":state.combat.get_rounds(7),"loaded8":state.combat.get_rounds(8),"loaded9":state.combat.get_rounds(9)})
func reload_from_controls(slot:int,item:int,revision:int)->Dictionary:
	return _world_action(reload_item,[slot,item,revision])
func reload_pose_from_controls(slot:int,item:int,revision:int,starting:bool)->void:
	submit_action(reload_pose,[slot,item,revision,starting])
func reload_pose(actor:int,slot:int,item:int,revision:int,starting:bool)->Dictionary:
	# Announce the animation at windup. Payment and the final ammo count
	# still belong exclusively to reload_item at the local animation marker.
	var session:RefCounted=_session.get_ref() if _session!=null else null
	var state:=actor_context(actor)
	if session==null or not state.get("input_ready",false) or not state.has("combat") or item not in [7,8,9]:
		return {"ok":false,"reason":"Active player required"}
	var now:=Time.get_ticks_msec()
	var previous:Dictionary=_reload_poses.get(actor,{})
	if starting:
		var snapshot:Dictionary=state.inventory.snapshot()
		if slot<0 or slot>=10 or revision!=snapshot.revision or snapshot.slots[slot].item!=item or now<int(previous.get("next",0)):
			return {"ok":false,"reason":"Selection changed or reload already starting"}
		if presentation()!=null:presentation().select(state,slot)
		_reload_poses[actor]={"item":item,"next":now+300}
	else:
		if previous.get("item")!=item:return {"ok":false,"reason":"No active reload"}
		previous.item=0
	session.publish_action_effect(["reload" if starting else "cancel_reload",state.principal,item,state.origin,state.combat.get_rounds(item)==0])
	return {"ok":true,"changed":false,"revision":schema_version}
func fire_from_controls(slot:int,item:int,revision:int,aiming:bool)->Dictionary:
	if _fire_request>=0:return {"ok":false}
	var result:=submit_action(fire_item,[slot,item,revision,aiming])
	if result.get("pending",false):_fire_request=result.request
	return result
func fire_item(actor:int,slot:int,item:int,revision:int,aiming:bool)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("input_ready",false) or not state.has("combat") or slot<0 or slot>=10:return {"ok":false,"reason":"Active player required"}
	var combat:Node=state.world.combat
	var context:RefCounted=ActionContext.from_actor(state,slot)
	var now:=Time.get_ticks_usec()
	if not combat.WEAPONS.has(item) or context.item!=item or state.inventory.snapshot().revision!=revision:return {"ok":false,"reason":"Selection or inventory changed"}
	if now<_next_fire.get(actor,0) or _strikes.has(actor) or not state.world.terrain.world_ready:return {"ok":false,"reason":"Action in progress"}
	if not combat.launch_shared(context,state.combat,state.principal,aiming):return {"ok":false,"reason":"Shot unavailable"}
	_next_fire[actor]=now+roundi(combat.WEAPONS[item].interval*1000000.0)
	if presentation()!=null:presentation().select(state,slot)
	var result:Dictionary={"ok":true,"fired":item,"slot":slot}
	_include_counts(result,state)
	return _complete_action(state,result)
func reload_item(actor:int,slot:int,item:int,revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("input_ready",false) or not state.has("combat"):return {"ok":false,"reason":"Active player required"}
	var snapshot:Dictionary=state.inventory.snapshot()
	var catalog:Dictionary=state.world.combat.WEAPONS
	if slot<0 or slot>=10 or revision!=snapshot.revision or not catalog.has(item) or snapshot.slots[slot].item!=item or snapshot.slots[slot].count<1:
		return {"ok":false,"reason":"Selection or inventory changed"}
	var entry:Dictionary=catalog[item]
	var reserve:=0
	for stack:Dictionary in snapshot.slots:
		if stack.item==entry.ammo:reserve+=int(stack.count)
	var count:=mini(reserve,int(entry.get("capacity",30))-state.combat.get_rounds(item))
	if count<=0:return {"ok":false,"reason":"Nothing to reload"}
	var paid:Dictionary=state.inventory.consume_items(PackedInt64Array([entry.ammo,count]),revision)
	if not paid.ok:return paid
	state.combat.load_rounds(count,item)
	_reload_poses.erase(actor)
	var result:Dictionary={"ok":true,"reason":"Reloaded"}
	_include_counts(result,state)
	return _complete_action(state,result)
func _complete_placement(state:Dictionary,slot:int,item:int,result:Dictionary)->Dictionary:
	if presentation()!=null:presentation().action(state,true)
	result.merge({"placement_slot":slot,"placement_item":item})
	return _complete_action(state,result)
func _complete_action(state:Dictionary,result:Dictionary)->Dictionary:
	if result.ok:
		# Literal keys retain the dispatcher's String-key result contract. Dot
		# insertion would add a StringName key and fault the following command.
		result.merge({"changed":true,"revision":int(state.inventory.snapshot().revision)},true)
		committed()
	return result
func drop_supply(actor:int,slot:int,count:int,revision:int)->Dictionary:
	var state:Dictionary=actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Active player profile required"}
	var world:Node=state.world
	if not world.terrain.world_ready or world.terrain.pending_edit:return {"ok":false,"reason":"World collision not ready"}
	var collision:Callable=world.collision_ready if world.has_method("collision_ready") else world._actor_collision_ready
	var result:Dictionary=world.pickups.drop_carried(state.body,state.inventory,slot,revision,count,world.terrain.player_region_ready,collision,world.pickups.reachable_from.bind(state.body))
	return _complete_action(state,result)
func collect_supply(actor:int,revision:int)->Dictionary:
	var state:Dictionary=actor_context(actor)
	if not state.get("ok",false):return {"ok":false,"reason":"Active player profile required"}
	var world:Node=state.world
	if not world.terrain.world_ready or world.terrain.pending_edit or state.inventory.snapshot().revision!=revision:return {"ok":false,"reason":"World or inventory changed"}
	if state.get("input_ready",false) and world.get("ground_enabled") and world.get("ground_interaction")!=null:
		var end:Vector3=state.origin+state.direction*world.ground_interaction.reach(true)
		var aimed:Dictionary=world.ground_interaction.pickup_probe(state.origin,end)
		if aimed.get("blocked",false):return {"ok":false,"reason":"Ground cover updating"}
		if aimed.ok:return _complete_action(state,world.ground_interaction.collect(state.origin,end,state.inventory,true))
	var result:Dictionary=world.pickups.collect_near(state.body.global_position+Vector3.UP*.5,state.inventory,world.pickups.reachable_from.bind(state.body))
	return _complete_action(state,result)
func request_drop_supply(slot:int,count:int,revision:int)->bool:return submit_action(drop_supply,[slot,count,revision]).get("ok",false)
func bind_attack(attack:RefCounted)->bool:
	if attack==null or _attack!=null or attack.action_request.is_valid():return false
	_attack=weakref(attack);attack.action_request=gather_from_controls;attack.action_cancel=cancel_from_controls;return true
func action_ready()->bool:
	var context:RefCounted=_context();var session:RefCounted=_session.get_ref() if _session!=null else null
	if context==null or session==null:return false
	if session.mode=="hosting":return actor_context(1).get("input_ready",false)
	if session.mode!="joined" or not ready() or not session._view_ready:return false
	for provider:Dictionary in context.packages.entries("replication.source"):
		if provider.value.has_method("local_action_ready"):return provider.value.local_action_ready()
	return false
func gather_from_controls(slot:int,revision:int,clip:String,repairing:bool)->Dictionary:
	if not action_ready():return {"ok":false,"reason":"World updating; try again shortly"}
	var attack:RefCounted=_attack.get_ref() if _attack!=null else null
	return _contact_feedback().request(slot,revision,clip,repairing,int(attack.pending.get("identity",0)) if attack!=null else 0)
func _contact_feedback()->RefCounted:
	if _feedback==null:_feedback=preload("gather_feedback.gd").new();_feedback.attach(self)
	return _feedback
func cancel_from_controls()->void:submit_action(cancel_gather,[])
func begin_gather(actor:int,slot:int,revision:int,clip:String,repairing:bool)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("ok",false) or not state.get("input_ready",false):return {"ok":false,"reason":"Authoritative player input is not ready"}
	var world:Node=state.world
	if world.get("world_attack")==null or not world.terrain.world_ready or world.terrain.pending_edit:return {"ok":false,"reason":"World interaction is not ready"}
	var now:=Time.get_ticks_usec()
	if _strikes.has(actor) and now>=_strikes[actor].finish:_strikes.erase(actor)
	if _strikes.has(actor) or _strikes.size()>=128:return {"ok":false,"reason":"Finish the current swing"}
	if state.inventory.snapshot().revision!=revision:return {"ok":false,"reason":"Inventory changed"}
	var context:RefCounted=ActionContext.from_actor(state,slot)
	if context==null or context.item not in world.world_attack.TOOLS or (repairing and context.item!=3):return {"ok":false,"reason":"Equip a supported gathering tool"}
	var profile:Dictionary=ToolView.authored_attack_profile(context.item,clip)
	if profile.is_empty():return {"ok":false,"reason":"Authored tool action unavailable"}
	var ticket:String=_contact_feedback().reserve(actor)
	if ticket.is_empty():return {"ok":false,"reason":"Contact feedback is busy"}
	# Consume one host-observed dig per follow-up. No target is accepted from a peer.
	var prior:Dictionary=_recent_digs.get(actor,{})
	_recent_digs.erase(actor)
	if context.item==1 and not prior.is_empty() and now<=prior.until and prior.slot==slot and prior.generation==state.generation and prior.epoch==world.terrain.epoch:
		context.previous_dig=prior
	_strikes[actor]={"ticket":ticket,"context":context,"generation":state.generation,"epoch":world.terrain.epoch,"revision":revision,"repairing":repairing,"contacted":false,"contact":now+int(profile.contact*1000000),"finish":now+int(profile.duration*1000000)}
	if presentation()!=null:
		presentation().select(state,slot);presentation().action(state)
	return {"ok":true,"changed":false,"revision":revision,"reason":"Swing accepted","ticket":ticket}
func cancel_gather(actor:int)->Dictionary:
	# Cancellation cannot shorten the authority recovery and accelerate attacks.
	if _strikes.has(actor):
		_strikes[actor].contacted=true
		_contact_feedback().complete(actor,_strikes[actor].ticket,false,"Swing cancelled before contact")
	return {"ok":true,"changed":false,"revision":schema_version}
func advance_gather()->void:
	if _strikes.is_empty():return
	var now:=Time.get_ticks_usec()
	for actor:int in _strikes.keys():
		var pending:Dictionary=_strikes[actor]
		if not pending.contacted and now>=pending.contact:
			pending.contacted=true
			var state:=actor_context(actor)
			if not state.get("ok",false) or not state.get("input_ready",false) or state.generation!=pending.generation or state.inventory!=pending.context.inventory or state.inventory.snapshot().revision!=pending.revision or state.world!=pending.context.world or state.world.terrain.epoch!=pending.epoch:
				_contact_feedback().complete(actor,pending.ticket,false,"Player or world changed before contact");continue
			var context:RefCounted=ActionContext.from_actor(state,pending.context.active_slot)
			context.previous_dig=pending.context.previous_dig
			context.repairing=pending.repairing
			var selected:Dictionary=state.world.world_attack.target(context)
			if selected.get("kind","") not in ["terrain","tree","cover","block","model","zombie"] or (pending.repairing and selected.kind=="zombie"):
				_contact_feedback().complete(actor,pending.ticket,false);continue
			if selected.kind=="zombie":
				selected.attacker_origin=context.origin
				selected.local_hit=context.body==state.world.get("player")
			var accepted:bool=state.world.world_attack.repair_target(selected,context) if pending.repairing else state.world.world_attack.apply_target(selected,context)
			if accepted:state.world.world_attack.contact_noise(selected.get("position",context.origin),context.item)
			if accepted and context.item==1 and selected.kind=="terrain" and selected.get("destroyed",false):
				_recent_digs[actor]={"slot":context.active_slot,"generation":state.generation,"epoch":pending.epoch,"until":pending.finish+5000000,"origin":context.origin,"direction":context.direction,"point":selected.position}
			last_gather_result={"ok":accepted,"profile":actor,"kind":selected.kind,"feedback":context.feedback.duplicate(),"reason":context.message}
			selected.repairing=pending.repairing
			_contact_feedback().complete(actor,pending.ticket,accepted,context.message,context.feedback,selected,pending.finish)
			if accepted:committed()
		if now>=pending.finish:_strikes.erase(actor)
func request_collect_supply(revision:int)->bool:return submit_action(collect_supply,[revision]).get("ok",false)
func request_move_stack(source:int,destination:int,count:int,revision:int)->bool:
	return submit_action(move_stack,[source,destination,count,revision]).get("ok",false)
func admin_context(actor:int)->Dictionary:
	var session:RefCounted=_session.get_ref() if _session!=null else null
	var state:=actor_context(actor)
	if session==null or session.mode!="hosting" or not state.get("ok",false) or not session.social.is_admin(state.principal):
		return {"ok":false,"reason":"Server admin required"}
	return state

func developer_grant(actor:int,item:int,count:int,revision:int)->Dictionary:
	var state:=admin_context(actor)
	if not state.ok:return state
	var limit:=Items.stack_limit(item)
	if item>=0x40000000 and "player_hud" in state.world:limit=state.world.player_hud.item_stack_limit(item)
	if count<1 or count>limit:return {"ok":false,"reason":"Choose a valid server item and stack size"}
	var result:Dictionary=state.inventory.grant(item,count,revision)
	if result.ok:result.merge({"reason":"Added %d × %s"%[count,Items.item_name(item)]},true)
	return _complete_action(state,result)

func developer_from_controls(item:int,count:int,revision:int)->Dictionary:
	return _world_action(developer_grant,[item,count,revision])

func developer_spawn(actor:int,kind:String)->Dictionary:
	var state:=admin_context(actor)
	if not state.ok:return state
	if not "session_menu" in state.world or state.world.session_menu==null:return {"ok":false,"reason":"A listen host is required"}
	var result:Dictionary=state.world.session_menu.spawner.authority_spawn(state,kind,_session.get_ref())
	if result.ok:result.merge({"revision":schema_version,"changed":true})
	return result

func spawn_from_controls(kind:String)->Dictionary:
	return _world_action(developer_spawn,[kind])

func vehicle_from_controls(id:int,slot:int,revision:int)->Dictionary:
	return _world_action(vehicle_item,[id,slot,revision])

# A positive vehicle identity means pickup. Deployment uses the selected belt
# slot. Neither action takes a client-supplied position, wear or player ID.
func vehicle_item(actor:int,id:int,slot:int,revision:int)->Dictionary:
	var state:=actor_context(actor)
	if not state.get("input_ready",false) or id<0:return {"ok":false,"reason":"Wait for a confirmed on-foot position"}
	var session:RefCounted=_session.get_ref()
	var scene:Node=state.world
	if session.activity==null or session.restoring_location() or scene.terrain.pending_edit or not scene.terrain.world_ready:
		return {"ok":false,"reason":"Wait for the current world update"}
	var inventory:RefCounted=state.inventory
	var snapshot:Dictionary=inventory.snapshot()
	if snapshot.revision!=revision:return {"ok":false,"reason":"Inventory changed"}
	var fleet:Node=scene.world_vehicle
	if not fleet.has_method("_spawn") or not fleet.authority_idle():return {"ok":false,"reason":"Vehicle interaction unavailable"}
	if id>0:
		if slot!=-1 or not fleet.reachable(scene,id,state.body):return {"ok":false,"reason":"Walk closer to the vehicle"}
		if fleet.is_service(id):
			var ride:Node=fleet.service
			if ride.customer!=state.principal or ride.state.phase!=ride.BOARDING:return {"ok":false,"reason":"No reservation to cancel"}
			ride.leave_shared(state.principal)
			return {"ok":ride.customer==0,"reason":"Ride cancelled" if ride.customer==0 else "Wait for a clear exit"}
		if not session.can_publish_vehicle(id):return {"ok":false,"reason":"Shared vehicle update limit reached"}
		if id in fleet.occupied_vehicle_ids():return {"ok":false,"reason":"Vehicle occupied"}
		if fleet.fleet.get_record(id).kind!=fleet.Packs.DEFAULT:return {"ok":false,"reason":"This vehicle has no inventory item"}
		var body:RigidBody3D=session.activity._body(id)
		if is_instance_valid(body) and body.linear_velocity.length()>.5:return {"ok":false,"reason":"Wait for the vehicle to stop"}
		var key:="vehicle:%d"%id
		var wear:int=scene.world_attack.durability.damage(key,300)
		if not inventory.grant_durable(501,wear,revision).ok:return {"ok":false,"reason":"Make room for the vehicle"}
		if not fleet.remove_vehicle(id):
			inventory.restore(snapshot,inventory.snapshot().revision)
			return {"ok":false,"reason":"Vehicle pickup cancelled"}
		scene.world_attack.durability.forget(key)
		session.retire_vehicle(id)
		scene.terrain.changed_since_save=true
		return _complete_action(state,{"ok":true,"reason":"Vehicle picked up"})
	if slot<0 or slot>=10 or snapshot.slots[slot].item!=501 or snapshot.slots[slot].count!=1:
		return {"ok":false,"reason":"Equip an owned vehicle first"}
	if not session.can_publish_vehicle(0):return {"ok":false,"reason":"Shared vehicle update limit reached"}
	fleet.last_spawn_identity=0
	var reason:String=fleet._spawn(scene,false,state)
	var placed:int=fleet.last_spawn_identity
	if placed<=0:return {"ok":false,"reason":reason}
	var car:RigidBody3D=session.activity._body(placed)
	if not is_instance_valid(car) or not inventory.consume(slot,1,revision).ok:
		fleet.remove_vehicle(placed)
		return {"ok":false,"reason":"Vehicle placement cancelled"}
	if snapshot.slots[slot].wear>0:scene.world_attack.durability.hit("vehicle:%d"%placed,300,snapshot.slots[slot].wear)
	session.publish_spawn("v%d"%placed,fleet.Packs.DEFAULT,car.global_transform)
	scene.terrain.changed_since_save=true
	return _complete_placement(state,slot,501,{"ok":true,"reason":"Vehicle placed"})

func bind_controls(controls:Node,authority:bool=true)->bool:
	if controls==null or _controls!=null:return false
	for name:String in ["transfer_request","craft_request","skill_request","equipment_request","use_request"]:
		if controls.get(name).is_valid():return false
	_controls=weakref(controls);controls.transfer_request=move_from_controls
	var shop:=_merchant()
	if shop!=null:
		shop.ui.session_request=merchant_from_controls
		if not authority:shop.game.quests.session_view=_new_quest_log(controls.inventory)
		shop.game.quests.bind_party(_roster())
	var combat:=_combat()
	if combat!=null:
		combat.cancel_reload();combat.session_reload=reload_from_controls;combat.session_fire=fire_from_controls
		combat.session_reload_request=-1
		combat.session_reload_pose=reload_pose_from_controls
		combat.session_counts={} if authority else {7:0,8:0,9:0}
	if "developer_request" in controls:controls.developer_request=developer_from_controls
	if "spawn_request" in controls:controls.spawn_request=spawn_from_controls
	if "vehicle_request" in controls:controls.vehicle_request=vehicle_from_controls
	if "bucket_request" in controls:controls.bucket_request=bucket_from_controls
	controls.supply_drop_request=drop_from_controls;controls.supply_collect_request=collect_from_controls
	controls.craft_request=craft_from_controls;controls.skill_request=skill_from_controls
	controls.equipment_request=equipment_from_controls;controls.use_request=use_from_controls;controls.refresh_developer_tabs();return true
func equipment_from_controls(taking:bool,source:int,destination:int,revision:int,equipment_revision:int)->Dictionary:
	var controls:Node=_controls.get_ref() if _controls!=null else null
	if controls==null or controls.equipment.snapshot(1).store_revision!=equipment_revision:return {"ok":false,"reason":"Equipment changed"}
	var expected:=state_revision("equipment",controls.equipment.container_patch_state().revision)
	if expected<0:return {"ok":false,"reason":"Private equipment is not ready"}
	return _profile_action(wear_clothing,[taking,source,destination,revision,expected],"equipment")
func use_from_controls(slot:int,revision:int,survival_revision:int)->Dictionary:
	var expected:=state_revision("survival",survival_revision)
	if expected<0:return {"ok":false,"reason":"Private survival state is not ready"}
	return _profile_action(consume_item,[slot,revision,expected],"use")
func craft_from_controls(recipe:int,batches:int,revision:int,progression_revision:int)->Dictionary:
	var expected:=state_revision("progression",progression_revision)
	if expected<0:return {"ok":false,"reason":"Private progression is not ready"}
	return _profile_action(craft_items,[recipe,batches,revision,expected],"craft")
func skill_from_controls(skill:int,revision:int)->Dictionary:
	var expected:=state_revision("progression",revision)
	if expected<0:return {"ok":false,"reason":"Private progression is not ready"}
	return _profile_action(spend_skill,[skill,expected],"skill")
func _profile_action(handler:Callable,arguments:Array,kind:String)->Dictionary:
	var result:=submit_action(handler,arguments)
	if result.get("pending",false):_control_requests[result.request]=kind
	return result
func drop_from_controls(slot:int,revision:int,count:int=1)->Dictionary:return _world_action(drop_supply,[slot,count,revision])
func collect_from_controls(revision:int)->Dictionary:
	var context:RefCounted=_context()
	var shop:=_merchant()
	if shop!=null:
		var hit:Dictionary=context.scene.world_interaction.hit(context.scene)
		if shop.aimed(hit):return merchant_from_controls("visit",[])
		if shop.game.quests.rally.aimed(hit):return _world_action(activate_party_quest,[shop.game.quests.current().get("serial",0)])
	if containers()!=null and context!=null and context.scene!=null and containers().try_interact(context.scene):return {"ok":true,"pending":true,"reason":"Opening container…"}
	if _building!=null and context!=null and context.scene!=null and context.scene.get("doors")!=null:
		var world:Node=context.scene
		var target:Dictionary=world.doors.aimed(world.world_interaction.hit(world))
		if not target.is_empty():
			if not action_ready():return {"ok":false,"reason":"World updating, try again shortly"}
			var pose:PackedFloat32Array=target.type.collection.get_instance(target.identity)
			return _world_action(_building.toggle_door,[target.type.id,target.identity,hash(pose),revision],&"construction")
	return _world_action(collect_supply,[revision])
func _present_placement(result:Dictionary)->void:
	if not result.get("ok",false) or not result.has("placement_item"):return
	var context:=_context()
	var scene:Node=context.scene if context!=null else null
	if scene==null or scene.get("tool_view")==null:return
	# The inventory update can clear the spent slot before the receipt.
	# Never interrupt a different selection that was made while waiting.
	var current:=Vector2i(scene.player_hud.active_slot,scene.equipped_tool)
	if current==Vector2i(result.placement_slot,result.placement_item) or current==Vector2i(-1,0):
		scene.tool_view.place()
func _world_action(handler:Callable,arguments:Array,domain:StringName=&"gameplay")->Dictionary:
	var result:=submit_action(handler,arguments,domain)
	if not result.has("reason"):result.merge({"reason":"Action queued" if result.ok else "Gameplay action unavailable"})
	if result.get("pending",false):_world_requests[result.request]=true;result.merge({"reason":"Waiting for host…"})
	else:_present_placement(result)
	return result
func move_from_controls(source:int,destination:int,count:int,revision:int)->Dictionary:
	var result:=submit_action(move_stack,[source,destination,count,revision])
	if result.get("pending",false):_control_requests[result.request]="transfer"
	return result
## Both local and remote controls use the same reflected handler and serial
## dispatcher. Local authority adds no network hop and supplies no actor ID.
func action_summary()->String:
	var waiting:=PackedStringArray()
	if _port!=null and _port.pending_request()>0:waiting.append("request #"+str(_port.pending_request()))
	if not _queued_action.is_empty():waiting.append("queued after #"+str(_queued_action.after))
	if not _merchant_pending.is_empty():waiting.append("trader")
	if not _strikes.is_empty():waiting.append("contacts "+str(_strikes.size()))
	return "Pending %s · recent %s"%["none" if waiting.is_empty() else ", ".join(waiting),"none" if _recent_actions.is_empty() else ", ".join(PackedStringArray(_recent_actions))]

func submit_action(handler:Callable,arguments:Array,domain:StringName=&"gameplay")->Dictionary:
	var session:RefCounted=_session.get_ref() if _session!=null else null
	if session==null:return {"ok":false,"reason":"Gameplay authority unavailable"}
	# Record only local operation names. Arguments may contain private data.
	_recent_actions.append(handler.get_method())
	if _recent_actions.size()>3:_recent_actions.pop_front()
	if session.has_method("restoring_location") and session.restoring_location():return {"ok":false,"reason":"Wait for the location reset to finish."}
	if session.mode=="hosting":
		if _host_principal<=0 or not _bind_commands():return {"ok":false,"reason":"Host profile unavailable"}
		if _host_actor==null:
			_host_actor=RefCounted.new()
			if not _commands.bind_actor(_host_actor,1):_host_actor=null;return {"ok":false,"reason":"Host action binding refused"}
		return _commands.execute(_host_actor,Command.new(_commands.last_request(_host_actor)+1,Dispatch.operation_for(handler,domain),arguments,schema_version))
	if _port==null or _server or not _client_ready:return {"ok":false,"reason":"Player profile not ready"}
	if not _queued_action.is_empty():return {"ok":false,"reason":"Player action pending"}
	var current:int=_port.pending_request();var waiting:bool=current>0
	var request:int=(current if waiting else _port.last_request)+1
	var command:=Command.new(request,Dispatch.operation_for(handler,domain),arguments,schema_version)
	if waiting:
		if Wire.encode_command(command,_port.epoch).is_empty():return {"ok":false,"reason":"Invalid gameplay action"}
		_queued_action={"command":command,"port":_port,"after":current,"epoch":_port.epoch,"actor":_port.actor,"view":session.view,"generation":session.generation,"expires":Time.get_ticks_msec()+5000}
	elif not _port.submit(command,_port.epoch):return {"ok":false,"reason":"Gameplay action could not be queued"}
	return {"ok":true,"pending":true,"request":request}

func _advance_queued_action()->void:
	if _queued_action.is_empty():return
	var pending:Dictionary=_queued_action;var session:RefCounted=_session.get_ref() if _session!=null else null
	var reason:=""
	if _port==null or _port!=pending.port or session==null or session.mode!="joined" or _port.epoch!=pending.epoch or _port.actor!=pending.actor or session.view!=pending.view or session.generation!=pending.generation:reason="Player or world view changed; try again"
	elif Time.get_ticks_msec()>=int(pending.expires):reason="Player action expired; try again"
	elif _port.pending_request()>0:return
	elif _port.last_request!=int(pending.after):reason="Previous action refused; try again"
	elif not _port.submit(pending.command,pending.epoch):reason="Gameplay action could not be queued"
	var request:int=pending.command.request_id
	_queued_action={}
	if not reason.is_empty():_receipt(request,{"ok":false,"reason":reason})
func _receipt(request:int,result:Dictionary)->void:
	if not _server:
		var receiver:=_combat()
		if receiver!=null:
			if result.ok and result.has("loaded7"):
				receiver.session_counts={7:result.loaded7,8:result.loaded8,9:result.loaded9}
			if receiver.session_reload_request==request:receiver.session_reload_request=-1
	if not _server and result.ok:_client_ready=true
	if _merchant_pending.get("id",-1)==request:
		var shop:=_merchant()
		var pending:=_merchant_pending;_merchant_pending={}
		if shop!=null and pending.panel==shop.ui.session_token:
			if pending.action=="visit":
				if result.ok and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED:shop.try_open(shop.game.world_interaction.hit(shop.game))
				elif not result.ok:shop.game._show_lake_notice(result.reason)
			else:shop.ui.session_result(pending.action,result)
		return
	if request==_fire_request:
		_fire_request=-1
		var combat:=_combat()
		if combat!=null:combat.confirm_session_shot(result)
		return
	if request==_selection_request:
		_selection_request=-1
		if not result.ok:_selected_slot=-2
		return
	if _building!=null and _building.receipt(request,result):return
	if _feedback!=null and _feedback.receipt(request,result):return
	if containers()!=null:containers().command_receipt(request,result)
	if _control_requests.has(request):
		var kind:String=_control_requests[request];_control_requests.erase(request)
		var controls:Node=_controls.get_ref() if _controls!=null else null
		if controls!=null:
			if kind=="transfer":controls.inventory_transfer_receipt(result)
			else:controls.profile_action_receipt(kind,result)
	if _world_requests.erase(request):
		_present_placement(result)
		var context:RefCounted=_context()
		var controls:Node=_controls.get_ref() if _controls!=null else null
		if result.ok and result.has("bucket_slot") and controls!=null and controls.active_slot==result.bucket_slot and context!=null and context.scene!=null:
			context.scene.tool_view.swing()
		if controls!=null and controls.has_method("developer_receipt"):controls.developer_receipt(request,result)
		if context!=null and context.scene!=null:context.scene._show_lake_notice(result.get("reason","Action completed" if result.ok else "Action refused"))
func ready()->bool:
	if _server:return _players!=null
	if not _client_ready:return false
	for reference:WeakRef in _private_sources.values():
		var source:RefCounted=reference.get_ref()
		if source==null or not source.baseline_ready():return false
	return true
func _disconnected(profile:int)->void:
	_reload_poses.erase(profile)
	_next_fire.erase(profile)
	if _building!=null:_building.release(profile)
	if _feedback!=null:_feedback.release(profile)
	_strikes.erase(profile)
	_recent_digs.erase(profile)
	if containers()!=null:containers().release(profile)
	for peer:int in _connections.keys():
		var row:Dictionary=_connections[peer]
		if row.profile!=profile:continue
		_unbind_private(profile)
		release(row.principal);_requested.erase(row.principal);_connections.erase(peer);_deliveries.erase(peer)
	_client_ready=false
	_queued_action.clear()
func end_game_domain(owner:RefCounted)->bool:
	if _game_owner==null or _game_owner.get_ref()!=owner or _port==null or not _port.quiesce() or (_building!=null and not _building.quiesce()):return false
	if not _port.stop():return false
	_queued_action.clear()
	for row:Dictionary in _connections.values():_unbind_private(row.profile);release(row.principal)
	_strikes.clear();_recent_digs.clear();_connections.clear();_deliveries.clear();_port=null;_game_owner=null;_client_ready=false
	if _feedback!=null:_feedback.close()
	if _commands!=null:_commands.close()
	_commands=null;_host_actor=null;_streams.clear();_release_host();return true
func _release_host()->void:
	if _players!=null and _host_principal>0:_unbind_private(1);_players.release(_host_principal)
	_host_principal=0
	if _port==null:_server=false
	if _port==null and _commands!=null:_commands.close();_commands=null;_host_actor=null
static func _credential_path(world:PackedByteArray)->String:return "user://player_profiles/"+world.hex_encode()+".key"
static func _load_credential(world:PackedByteArray)->PackedByteArray:
	if world.size()!=32:return PackedByteArray()
	var path:=_credential_path(world)
	if not FileAccess.file_exists(path):return PackedByteArray()
	var file:=FileAccess.open(path,FileAccess.READ)
	return file.get_buffer(40) if file!=null and file.get_length()==40 else PackedByteArray()
static func _save_credential(world:PackedByteArray,credential:PackedByteArray)->bool:
	if world.size()!=32 or credential.size()!=40:return false
	var path:=_credential_path(world)
	if FileAccess.file_exists(path):return _load_credential(world)==credential
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://player_profiles"))!=OK:return false
	# A crash leftover is never overwritten. Only an exact same credential can
	# complete its original atomic publication on the next attempt.
	var pending:=path+".pending"
	if FileAccess.file_exists(pending):
		if FileAccess.get_file_as_bytes(pending)!=credential:return false
	else:
		var file:=FileAccess.open(pending,FileAccess.WRITE)
		if file==null:return false
		file.store_buffer(credential);file.flush();var error:=file.get_error();file.close()
		if error!=OK:return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(pending),ProjectSettings.globalize_path(path))==OK
func _context()->RefCounted:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	return scope.world if scope!=null and not scope.cancelled else null
func _new_owner(world:PackedByteArray)->RefCounted:
	var context:RefCounted=_context()
	if context==null or world.size()!=32:return null
	var inventory:Object=context.state_owner("player_loadout")
	var rewards:Object=context.state_owner("pending_rewards")
	var progression:Object=context.state_owner("player_progression")
	if inventory==null or rewards==null or progression==null:return null
	var prepared:RefCounted=inventory
	for provider:Dictionary in context.packages.entries("item.catalog"):
		if provider.value.has_method("schema_view"):
			prepared=provider.value.schema_view(prepared,context.saves.restore_record(provider.value))
			if prepared==null:return null
	var schema:RefCounted=Items.create_inventory()
	Items.grant_starter_loadout(schema,true)
	# Installed catalog extensions are bound to the real host inventory. Clone
	# its immutable schema, then grant canonical starters into the empty clone.
	var shared:RefCounted=prepared.snapshot_view(schema.capture_storage_snapshot(),0)
	if shared==null:return null
	var owner:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	if not owner.configure(world,shared,progression,shared.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) or not owner.set_host_owners(inventory,rewards,progression):return null
	var equipment:Object=context.state_owner("player_equipment")
	if equipment!=null and not owner.register_component("equipment",Items.create_equipment.bind(shared),equipment):return null
	var survival:Object=context.state_owner("player_survival")
	if survival!=null and not owner.register_component("survival",preload("res://addons/player_runtime/consumables.gd").create,survival):return null
	var combat:=_combat()
	if combat!=null and combat.get("state")!=null and not owner.register_component("combat",_new_combat,combat.state):return null
	var life:Object=context.state_owner("player_life")
	if life!=null and not owner.register_component("life",_new_life,life):return null
	var quests:Object=context.state_owner("player_quests")
	if quests!=null and not owner.register_component("quests",_new_quest_log.bind(shared),quests):return null
	return owner
func ensure_authority(world:PackedByteArray)->bool:
	if _context()==null:return false
	if _players!=null:return _players.world_identity()==world
	_players=_new_owner(world)
	return _players!=null
func native_owner()->RefCounted:
	var context:RefCounted=_context()
	if context==null or _players==null or context.saves.restoring or not context.saves.restore_ok:return null
	return _players if _players.bind_live_schema(context.state_owner("player_loadout")) else null
func capture_state()->PackedByteArray:
	return _players.capture_storage_snapshot() if _players!=null else PackedByteArray()
func _candidate(payload:PackedByteArray,version:int)->RefCounted:
	if version!=schema_version or payload.size()<96:return null
	var world:PackedByteArray=payload.slice(8,40)
	if _players!=null and _players.world_identity()!=world:return null
	var staged:RefCounted=_new_owner(world)
	return staged if staged!=null and staged.validate_snapshot(payload) else null
func validate_state(payload:PackedByteArray,version:int)->bool:
	return version==schema_version if payload.is_empty() else _candidate(payload,version)!=null
func restore_state(payload:PackedByteArray,version:int)->bool:
	if payload.is_empty():return version==schema_version and _players==null
	if _players!=null and _players.statistics().active!=0:return false
	var staged:RefCounted=_candidate(payload,version)
	if staged==null or not staged.restore_storage_snapshot(payload):return false
	_players=staged;return true
func create_player(principal:int)->Dictionary:
	if native_owner()==null:return {"ok":false}
	var result:Dictionary=_players.create_profile(principal)
	if result.ok:changed.emit()
	return result
func bind_host(principal:int)->Dictionary:
	if native_owner()==null:return {"ok":false}
	var result:Dictionary=_players.bind_host(principal)
	if result.ok:
		# The listen host already owns gameplay. The remote domain port opens
		# only after a guest finishes joining, possibly much later or never.
		_host_principal=principal;_server=true
		changed.emit()
	return result
func authenticate(principal:int,credential:PackedByteArray)->Dictionary:
	return _players.authenticate(principal,credential) if native_owner()!=null else {"ok":false}
func release(principal:int)->bool:return native_owner()!=null and _players.release(principal)
func owners(principal:int)->Dictionary:return _players.owners(principal) if native_owner()!=null else {"ok":false}
func committed()->void:
	if native_owner()!=null:changed.emit()
func advance_actions(tick:int)->void:
	_advance_queued_action()
	if _server and tick%30==0 and (not _connections.is_empty() or (_roster()!=null and not _roster().objective(_host_principal).is_empty())):_advance_merchants()
	_sync_carried()
	if _building!=null:_building.advance(tick)
	if _feedback!=null:_feedback.advance(tick)
func quiesce()->bool:return _queued_action.is_empty() and (_building==null or _building.quiesce()) and _strikes.is_empty() and (_commands==null or _commands.authority_idle()) and (_port==null or _port.quiesce())
func end()->void:
	_queued_action.clear()
	_clear_construction()
	if _feedback!=null:_feedback.close()
	if _port!=null and _game_owner!=null and _game_owner.get_ref()!=null:end_game_domain(_game_owner.get_ref())
	_release_host();_players=null;_scope=null;_requested.clear();_credential=PackedByteArray();_private_sources.clear()
