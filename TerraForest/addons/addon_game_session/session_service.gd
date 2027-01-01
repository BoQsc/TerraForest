# SPDX-License-Identifier: 0BSD
extends RefCounted
## One transport/admission owner. Component families supply their own native
## codecs, input authority and presentation. No player/property cases live here.
const Source=preload("res://addons/tf_runtime/api/replication_source.gd")
const Services=preload("res://addons/world_runtime/world_services.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const LEASE_MSEC:=10000
const ADMISSION_MSEC:=5000
const INVITATION_MSEC:=300000
const BOOTSTRAP_MSEC:=120000
const SCENE_MSEC:=120000
const ActionLog=preload("res://addons/world_runtime/action_log.gd")
const Build=preload("res://addons/world_runtime/build_identity.gd")
# Only these labels can cross the connection on a failed join. Never forward
# arbitrary errors, player data, paths or an exception from the other machine.
const JOIN_END_CODES:=["client_error","cancelled","native_mismatch","physics_mismatch",
	"content_mismatch","codecs_mismatch","session_protocol_mismatch","checkpoint_mismatch",
	"world_lineage_mismatch","transfer_failed","load_failed","admission_failed",
	"cache_refused","input_queue_full","transfer_configuration","collision_timeout"]
const JOIN_ERRORS:={"Join cancelled":"cancelled","Owned session cache admission refused":"cache_refused",
	"World transfer input queue exhausted":"input_queue_full",
	"Native world transfer configuration refused":"transfer_configuration",
	"Host world collision preparation timed out":"collision_timeout"}
signal changed
signal connection_failed(reason:String)
signal peer_refused(peer:int,reason:String)
signal world_cache_ready(cache:RefCounted,metadata:Dictionary)
const Bootstrap=preload("world_bootstrap.gd")
const Catchup=preload("world_catchup.gd")
var session_cache_directory:="user://session_worlds"
var allow_regional_water:=false
var _public_host:=false
var _advertiser:Node
var _world_journal:RefCounted
var _world_source:RefCounted
var _publication_waiting:=false
var _terrain_through:=-1
var _terrain_deadline:=0
var _placement_fenced:=false
var _world_source_id:=""
var _world_view_cursor:=-1
var _world_joins:Dictionary={}
var _public_metadata:Dictionary={}
var _downloaded_cache:RefCounted
var mode:="idle"
var _last_frame_us:=0
var _frame_gap_ms:=0
var _peak_gap_ms:=0
var _last_stall_ms:=0
var _stall_count:=0
var _report_after:=0
var social:=preload("server_chat.gd").new(self)
signal developer_spawned(key:String,kind:String,pose:Transform3D)
const MAX_SPAWNS:=18
var _spawn_poses:Dictionary={}
var activity:RefCounted
var principal:=0
var entity:=0
var generation:=0
var view:=1
var last_error:=""
var _scope:WeakRef
var _scene:WeakRef
var _clock:WeakRef
var _transport:WeakRef
var _commands:RefCounted
var _registry:RefCounted
var _identity:RefCounted
var _sources:Dictionary={}
var _by_id:Dictionary={}
var _peers:Dictionary={}
var _leases:Dictionary={}
var resume_offer:=""
var _slots:Dictionary={}
var _capacity:=0
var _next_principal:=1000
var _next_family:=1
var _tick:=0
var _sequence:=0
var _busy:=false
var _server:=false
var _pump:Node
var _nonce:=""
var _catalog:Dictionary={}
var _catalog_expected:=0
var _input_frame:Dictionary={}
var _external:Dictionary={}
var _domain_providers:Dictionary={}
var _domains:Dictionary={}
var _domain_pending:Dictionary={}
var _next_domain:=1
var _stop_requested:=false
var _join_end_until:=0
var _offers:Dictionary={}
var _view_ready:=true
var _location_view:=0
var _view_catalog:Dictionary={}
var _view_count:=-1
var _view_version:=0
var _view_received:=false
var _resync_pending:=false
var _view_report_at:=0
const VIEW_WAITS:=["transfer","terrain_pages","terrain_publish","terrain_collision","water_install","water_publish","ground","trees","blocks","model","model_render","model_collision","history_ack","domain","confirmation"]
var _local_actor_pending:=false
var _last_frame:=-1
var _deadline:=0
var _stats:Dictionary={"steps":0,"received":0,"rejected":0,"sent_states":0,"applied_states":0,"refused_states":0,"stream_max_us":0,"stream_last_us":0,"source_last_us":0,"coordination_last_us":0,"present_last_us":0,"present_max_us":0,"resyncs":0}

func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled:return false
	if not changed.is_connected(_trace_state):changed.connect(_trace_state)
	if not peer_refused.is_connected(_trace_refusal):peer_refused.connect(_trace_refusal)
	_scope=weakref(context)
	return context.provide("game.session",context.package_id,self)
func activate()->bool:return _scope!=null
func title()->String:return "Game session"
func _trace_state()->void:
	ActionLog.record("session.state",{"mode":mode,"principal":principal,"entity":entity,"peers":_peers.size(),"view_ready":_view_ready,"reason":last_error,"listing":listing_status()})
func _trace_refusal(peer:int,reason:String)->void:
	preload("res://addons/world_runtime/action_log.gd").record("session.peer_refused",{"peer":peer,"reason":reason})
func _trace_host_join(peer:int,step:String,reason:String="")->void:
	if not _world_joins.has(peer) or not _peers.has(peer):return
	var pending:Dictionary=_world_joins[peer]
	if not pending.has("started"):return
	var now:=Time.get_ticks_msec()
	if step not in ["progress","closed"]:pending.phase=step
	var flow:Node=pending.flow
	var transfer:Dictionary=flow.status() if is_instance_valid(flow) else {}
	ActionLog.record("session.host_join",{"principal":_peers[peer].principal,"step":step,
		"phase":pending.phase,"join_ms":now-pending.started,"reason":reason,
		"prepared_bytes":transfer.get("sent_bytes",0),"reply_bytes":transfer.get("received_bytes",0),
		"inflight_bytes":transfer.get("inflight_bytes",0)})
	pending.next_log=now+5000

func _native_signature()->PackedByteArray:
	var build:Node=_pump.get_tree().root.get_node_or_null("BuildIdentity") if is_instance_valid(_pump) else null
	return build.native_signature if build!=null else PackedByteArray()

func _offer_world(peer:int,fields:Array)->void:
	# An optional hint for newer browsers. Keep the native manifest and the
	# full six-field world identity unchanged, including for older senders.
	var offer:Dictionary=fields[3].duplicate()
	offer.join_v1=_native_signature()
	if not _control(peer,["world_offer",fields[1],fields[2],offer]):
		_refuse(peer,"World offer could not be sent")
		return
	_trace_host_join(peer,"offered")

func report_join_end(reason:String)->void:
	if _server or not _public_metadata.get("join_v1",false) or mode in ["idle","joined"]:return
	_public_metadata.join_v1=false
	var code:="client_error"
	if JOIN_ERRORS.has(reason):code=JOIN_ERRORS[reason]
	elif reason in JOIN_END_CODES:code=reason
	elif mode=="world_downloading":code="transfer_failed"
	elif mode=="world_available":code="load_failed"
	elif mode in ["connecting","preparing","ready","catching_up"]:code="admission_failed"
	if _control(1,["world_join_end",_public_metadata.nonce,code]):
		# Closing ENet immediately discards queued reliable frames. Let the
		# existing pump deliver this one status, never hold a failed UI open.
		_join_end_until=Time.get_ticks_msec()+500

func join_end_pending()->bool:
	return _join_end_until>Time.get_ticks_msec() and _adapter()!=null and _adapter().connected()
func initial_view_radius()->float:return 256.0
## Read-only UI query; counters already published by the native transfer worker.
func join_progress()->Dictionary:
	var result:Dictionary={"mode":mode,"accepted":principal>0,"received_bytes":0,"verified_bytes":0}
	var flow:Node=_world_joins.get(1,{}).get("flow")
	if is_instance_valid(flow):
		var snapshot:Dictionary=flow.status()
		result.received_bytes=int(snapshot.get("received_bytes",0));result.verified_bytes=int(snapshot.get("verified_bytes",0))
		result.checking_cache=snapshot.get("checking_cache",false)
		result.manifest_bytes=snapshot.get("manifest_bytes",0)
		result.manifest_received=snapshot.get("manifest_received",0)
		result.reused_bytes=snapshot.get("cache",{}).get("reused_bytes",0)
		result.missing=snapshot.get("cache",{}).get("missing",-1)
		result.pending=snapshot.get("pending_records",0)
		result.scanning=snapshot.get("scan_pending",false)
	return result
func create_panel()->Control:return preload("session_panel.gd").new(self)
func _context()->RefCounted:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	return scope.world if scope!=null else null
func _adapter()->RefCounted:return _transport.get_ref() if _transport!=null else null
func _world()->Node:return _scene.get_ref() if _scene!=null else null
func quiesce()->bool:
	var adapter:RefCounted=_adapter()
	for row:Dictionary in _domains.values():
		if not row.provider.quiesce():return false
	return not _busy and (adapter==null or adapter.quiesce())
func deactivate()->void:stop();_scope=null
func _fail(reason:String)->Dictionary:
	report_join_end(reason)
	last_error=reason;connection_failed.emit(reason);changed.emit();return {"ok":false,"reason":reason}
func _transport_candidate(context:RefCounted)->RefCounted:
	var candidates:Array=[]
	for provider:Dictionary in context.packages.entries("transport.adapter"):
		if provider.value is RefCounted and provider.value.has_method("acquire_session"):candidates.append(provider.value)
	return candidates[0] if candidates.size()==1 else null

## Source binding can happen after a browser connection has obtained its world.
## This same preparation remains the only path for prepared local checkpoints.
func _prepare_scene(context:RefCounted,scene:Node,server:bool,capacity:int,adapter:RefCounted)->Dictionary:
	# Optional domains prepare their actual data owners once, before simulation
	# sources or credentials bind. No domain-specific rules enter the transport.
	for provider:Dictionary in context.packages.entries("session.domain"):
		if not provider.value.has_method("prepare_game_world"):continue
		var prepared:Variant=provider.value.prepare_game_world(scene,server)
		if not prepared is Dictionary or not prepared.get("ok",false):return _fail(prepared.get("reason","Game world preparation refused") if prepared is Dictionary else "Invalid game world preparation result")
	var sources:Array=[]
	for provider:Dictionary in context.packages.entries("replication.source"):
		if not provider.value is Source:return _fail("Invalid installed simulation source")
		sources.append(provider.value)
	sources.sort_custom(func(a:RefCounted,b:RefCounted)->bool:return a.identity<b.identity)
	if sources.is_empty() or sources.size()>32:return _fail("Install a bounded simulation source set")
	var limit:=128
	for source:RefCounted in sources:
		limit=mini(limit,source.max_players())
		if not source.begin(scene,server):
			for prepared:RefCounted in sources:prepared.stop()
			return _fail("Simulation source unavailable: "+source.identity)
		if not source.establish_view(view):
			for prepared:RefCounted in sources:prepared.stop()
			return _fail("Source view binding unavailable: "+source.identity)
	if capacity<1 or capacity>limit:
		for source:RefCounted in sources:source.stop()
		return _fail("Prepared world supports at most "+str(limit)+" player slots")
	var descriptor:Dictionary=Services.prepare_identity(scene,sources,[self,adapter])
	if not descriptor.ok:
		for source:RefCounted in sources:source.stop()
		return _fail(descriptor.reason)
	return {"ok":true,"sources":sources,"identity":descriptor.identity}

## One transport, dispatcher and presentation pump outlive scene preparation.
func _open_transport(context:RefCounted,parent:Node,adapter:RefCounted,server:bool,capacity:int,address:String,public_world:bool=false)->Dictionary:
	_commands=Dispatch.new()
	if not adapter.acquire_session(self,_commands,capacity,4*1024*1024 if public_world else 128*1024,address):
		_commands.close();_commands=null;return _fail("Close the existing transport owner before starting a game session")
	if public_world and not adapter.configure_session_credit(self,65536,131072):
		adapter.release_session(self);_commands.close();_commands=null;return _fail("Public world transport profile unavailable")
	_clock=weakref(context);_transport=weakref(adapter);_capacity=capacity;_server=server
	_registry=ClassDB.instantiate("NativeReplicationRegistry")
	adapter.session_packet.connect(_packet);adapter.admitted.connect(_admitted);adapter.peer_left.connect(_peer_left);adapter.stopped.connect(_stopped)
	_pump=Presentation.new();_pump.owner_ref=weakref(self);parent.add_child(_pump)
	_last_frame=-1;_tick=0;_deadline=Time.get_ticks_msec()+ADMISSION_MSEC
	return {"ok":true}

func _bind_scene(context:RefCounted,scene:Node,prepared:Dictionary)->Dictionary:
	_scene=weakref(scene);_identity=prepared.identity
	_view_ready=_server;_view_catalog.clear();_view_count=-1;_view_version=view;_view_received=false;_local_actor_pending=false
	for provider:Dictionary in context.packages.entries("session.domain"):
		if provider.value is RefCounted and provider.value.has_method("bind_game_domain") and provider.value.has_method("end_game_domain") and provider.value.has_method("admit_game_actor"):_domain_providers[provider.id]=provider.value
	for source:RefCounted in prepared.sources:
		_sources[source.identity]={"family":_next_family,"source":source};_by_id[_next_family]=source
		if _server and not _registry.register_source(_next_family,source.native_owner):stop();return _fail("Native source registration refused")
		_next_family+=1
		if source.has_method("authoritative_body") and "session_menu" in scene and "zombies" in scene and "world_vehicle" in scene:
			activity=preload("world_activity.gd").new()
			activity.attach(scene,source,self)
	context.physics_tick.connect(_physics)
	context.packages.changed.connect(_catalog_changed)
	return {"ok":true}

func _begin(server:bool,parent:Node,capacity:int,address:String,public_world:bool=false)->Dictionary:
	if mode=="idle":last_error="";_stop_requested=false
	var context:RefCounted=_context()
	if mode!="idle" or context==null or context.scene==null or not is_instance_valid(parent) or not parent.is_inside_tree():return _fail("Session owner unavailable or already active")
	var scene:Node=context.scene
	if scene.loading_active or scene.shutdown_requested or not scene.startup_complete or not scene.terrain.world_ready or scene.terrain.pending_edit:return _fail("Finish world preparation and edits first")
	var adapter:RefCounted=_transport_candidate(context)
	if adapter==null:return _fail("Exactly one session-capable transport is required")
	var prepared:Dictionary=_prepare_scene(context,scene,server,capacity,adapter)
	if not prepared.ok:return prepared
	var opened:Dictionary=_open_transport(context,parent,adapter,server,capacity,address,public_world)
	if not opened.ok:
		for source:RefCounted in prepared.sources:source.stop()
		return opened
	return _bind_scene(context,scene,prepared)

## Browser connection only. No local scene, simulation source or actor is
## created; the admitted connection remains owned here through world preparation.
func begin_world_join(parent:Node,port:int,token:String,address:String="127.0.0.1",listed:bool=false)->Dictionary:
	var context:RefCounted=_context()
	if mode!="idle" or context==null or context.scene!=null or not is_instance_valid(parent) or not parent.is_inside_tree():return _fail("Join from an idle world browser")
	last_error="";_stop_requested=false
	var adapter:RefCounted=_transport_candidate(context)
	if adapter==null:return _fail("Exactly one session-capable transport is required")
	var opened:Dictionary=_open_transport(context,parent,adapter,false,8,address,true)
	if not opened.ok:return opened
	var connected:bool=adapter.start_client(parent,port,token,true) if listed else adapter.start_client(parent,port,token)
	if not connected:stop();return _fail("Client connection could not start")
	mode="world_connecting";_view_ready=false;_deadline=Time.get_ticks_msec()+BOOTSTRAP_MSEC
	changed.emit();return {"ok":true,"pending":true}
func host(parent:Node,port:int,capacity:int=8,address:String="127.0.0.1",public_world:bool=false)->Dictionary:
	var begun:=_begin(true,parent,capacity,address,public_world)
	if not begun.ok:return begun
	_public_host=public_world
	if not _adapter().start_server(parent,port):stop();return _fail("Listening socket could not start")
	if public_world:
		_world_journal=ClassDB.instantiate("NativeSessionJournal")
		if _world_journal==null or not _world_journal.configure(_identity.session_world().sha256_buffer(),_adapter().epoch):stop();return _fail("Committed world history unavailable")
		if not _bind_world_source(_world(),true):stop();return _fail("Install a compatible world replay provider")
	mode="hosting"
	var scene:Node=_world()
	social.start_host(scene,world_identity())
	if "player" in scene and scene.player is CharacterBody3D:
		principal=1;entity=1;generation=1;_slots[1]=1
		_leases[1]={"entity":1,"generation":1,"peer":0,"state":"active","expires":0}
		if not _admit_sources(1,1,1,true,false):stop();return _fail("Local player binding unavailable")
		social.admitted(principal,entity,generation)
		if "headlamp" in scene and is_instance_valid(scene.headlamp) and scene.headlamp.visible:social.set_lamp(true)
	changed.emit();return {"ok":true,"epoch":_adapter().epoch,"capacity":capacity}
## Checkpoint sharing and public discovery are independent. Programmatic hosts
## (including local tests) stay invite-only unless they request a listing.
func host_world(parent:Node,port:int,capacity:int=8,address:String="127.0.0.1",listing:Dictionary={})->Dictionary:
	var result:=host(parent,port,capacity,address if listing.is_empty() else "0.0.0.0",true)
	if result.ok and not listing.is_empty():
		_advertiser=preload("res://addons/hub/public_host.gd").new()
		parent.add_child(_advertiser)
		_advertiser.status_changed.connect(changed.emit)
		_advertiser.start(port,capacity,_leases.size(),listing)
		changed.emit()
	return result

func listing_status()->String:
	return _advertiser.status if is_instance_valid(_advertiser) else ""

func grant_listed_player(listing_id:String)->String:
	if not _public_host or mode!="hosting" or not is_instance_valid(_advertiser) or not _advertiser.accepts(listing_id):return ""
	if _leases.size()>=_capacity or _world_joins.size()>=2:return ""
	var grant:=grant_player(0,true)
	if not grant.ok:return ""
	return grant.token
func join(parent:Node,port:int,token:String,address:String="127.0.0.1")->Dictionary:
	var context:RefCounted=_context()
	if context!=null and context.scene!=null and "player" in context.scene and not context.scene.get_meta("session_view",false):
		var loader:Node=parent.get_tree().root.get_node_or_null("WorldSession")
		if loader==null:return _fail("World scene loader unavailable")
		if context.scene==parent.get_tree().current_scene:return loader.open_session_view(context.scene,_scope.get_ref().package_id,port,token,"game.session",address)
		if not context.scene.terrain.backend.generation_view:return _fail("Join requires a fresh verified generation view")
	var begun:=_begin(false,parent,8,address)
	if not begun.ok:return begun
	if not _adapter().start_client(parent,port,token):stop();return _fail("Client connection could not start")
	mode="connecting";changed.emit();return {"ok":true,"pending":true}
# Offer a fresh return to the same body only while its disconnected lease
# remains valid. A grant replaces the lease, consuming this offer once.
func grant_returning_player(offer:String)->String:
	if not _server or offer.length()!=64:return ""
	for id:int in _leases:
		var row:Dictionary=_leases[id]
		if row.state=="retained" and row.expires>Time.get_ticks_msec() and row.get("return_offer","")==offer:
			return grant_player(id).get("token","")
	return ""

func grant_player(resume_principal:int=0,listed:bool=false)->Dictionary:
	if not _server or mode!="hosting" or _adapter()==null:return _fail("Hosting authority required")
	var identity:=resume_principal;var slot:=0;var spawn:=1;var resume:=false
	if identity>0:
		if not _leases.has(identity) or _leases[identity].state!="retained":return _fail("Retained player lease unavailable")
		slot=_leases[identity].entity;spawn=_leases[identity].generation;resume=true
	else:
		var occupied:Dictionary={}
		for row:Dictionary in _leases.values():occupied[row.entity]=true
		for candidate in range(1,_capacity+1):
			if not occupied.has(candidate):slot=candidate;break
		if slot==0:return _fail("Prepared player slots are full")
		_next_principal+=1;identity=_next_principal;spawn=int(_slots.get(slot,0))+1
	var token:String=_adapter().grant(identity,resume)
	if token.is_empty():return _fail("Transport invitation refused")
	_slots[slot]=spawn
	# A new invite must survive normal save/view preparation before the socket
	# handshake begins. Retained bodies and active admission keep their shorter
	# deadlines; reserving a new invite never creates a physical player body.
	var lifetime:int=ADMISSION_MSEC if listed else (LEASE_MSEC if resume else INVITATION_MSEC)
	_leases[identity]={"entity":slot,"generation":spawn,"peer":0,"state":"reserved","expires":Time.get_ticks_msec()+lifetime,"resume":resume}
	ActionLog.record("session.invitation_created",{"principal":identity,"entity":slot,"resume":resume,"listed":listed,"expires_in_ms":lifetime})
	changed.emit();return {"ok":true,"principal":identity,"entity":slot,"generation":spawn,"token":token,"resume":resume,"expires_in_ms":lifetime}
func _admit_sources(identity:int,handle:int,spawn:int,local:bool,resume:bool)->bool:
	var prepared:Array=[]
	for row:Dictionary in _sources.values():
		var source:RefCounted=row.source
		var admitted:bool=source.resume_actor(identity) if resume and source.has_method("resume_actor") else source.admit_actor(identity,handle,spawn,local)
		if not admitted:
			for previous:RefCounted in prepared:previous.retire_actor(identity,handle,spawn)
			return false
		prepared.append(source)
	return true
func spawn_capacity_available()->bool:return _spawn_poses.size()<MAX_SPAWNS

func can_publish_vehicle(id:int)->bool:
	return _server and mode=="hosting" and ((id>0 and _spawn_poses.has("v%d"%id)) or spawn_capacity_available())

func retire_vehicle(id:int)->void:
	if id<=0 or not can_publish_vehicle(id):return
	# A joining peer may have the parked car in its older checkpoint.
	# Replace the last pose in the bounded admission replay, even after pickup.
	var key:="v%d"%id
	_spawn_poses[key]=["vehicle_removed",id]
	for peer:int in _peers:
		if connection_principal(peer)>0:_control(peer,_spawn_poses[key])

func publish_spawn(key:String,kind:String,pose:Transform3D)->void:
	if not _server or mode!="hosting" or not pose.is_finite():return
	if not _spawn_poses.has(key) and not spawn_capacity_available():return
	_spawn_poses[key]=["spawn_pose",key,kind,pose]
	for peer:int in _peers:
		if connection_principal(peer)>0:_control(peer,_spawn_poses[key])

func spawn_notice(id:int,notice:String)->void:
	if not _server or mode!="hosting":return
	if id==principal:_world()._show_lake_notice(notice)
	elif _leases.has(id) and _leases[id].state=="active":_control(_leases[id].peer,["spawn_notice",notice.left(160)])

func publish_action_effect(event:Array, nearby_only:bool=true)->void:
	# One-shot events cannot be replaced by a newer motion snapshot. Only the
	# server creates them. Actor zero is a world impact, already presented
	# on the host and needed by every nearby guest including the shooter.
	if not _server or mode!="hosting" or event.size()!=5:return
	if activity!=null and event[1]!=0 and principal!=event[1]:activity.present_action(event)
	for peer:int in _peers:
		var id:=connection_principal(peer)
		if id<=0 or id==event[1]:continue
		if nearby_only and activity!=null and not activity.action_in_range(id,event[3]):continue
		if not _control(peer,["action_fx",event]) and not nearby_only:
			# Queue pressure can discard a cosmetic burst, never a glass change.
			_peers[peer].window_replay={}

func _control(peer:int,value:Array)->bool:
	var adapter:RefCounted=_adapter()
	if adapter==null:return false
	var constants:Dictionary=adapter.session_constants();var bytes:=Wire.encode_value(value)
	return not bytes.is_empty() and adapter.send_session(peer,constants.SESSION,constants.CONTROL,0,0,bytes)
func _admitted(peer:int,identity:int,_request:int)->void:
	if not _server:
		principal=identity
		if mode=="world_connecting":ActionLog.record("session.join_accepted",{"principal":identity})
		return
	if not _leases.has(identity) or _leases[identity].state!="reserved":_adapter().disconnect_session_peer(self,peer);return
	var lease:Dictionary=_leases[identity];lease.peer=peer;lease.state="admitting"
	var nonce:=Crypto.new().generate_random_bytes(16).hex_encode()
	_peers[peer]={"principal":identity,"state":"admitting","nonce":nonce,"families":[],"expires":Time.get_ticks_msec()+ADMISSION_MSEC}
	if _public_host:
		if _world_joins.size()>=2:_refuse(peer,"Public world preparation slots are full");return
		_peers[peer].state="world_bootstrap";_peers[peer].expires=Time.get_ticks_msec()+BOOTSTRAP_MSEC;lease.expires=_peers[peer].expires
		_world_joins[peer]={"flow":null,"received":false,"source":null,"reason":"","started":Time.get_ticks_msec()}
		_trace_host_join(peer,"checkpoint")
		_prepare_public_peer.call_deferred(peer);return
	_send_admission(peer,_identity.descriptor())

func _send_admission(peer:int,descriptor:Dictionary)->void:
	var row:Dictionary=_peers[peer];var lease:Dictionary=_leases[row.principal]
	_control(peer,["welcome",descriptor,row.principal,lease.entity,lease.generation,row.nonce,_sources.size()])
	for source_row:Dictionary in _sources.values():
		var source:RefCounted=source_row.source
		_control(peer,["source",source_row.family,source.identity,Services.fingerprint([source.description(),source.policy(),Services.implementation(source)]),source.required])
	_control(peer,["catalog_end",_peers[peer].nonce])

func _prepare_public_peer(peer:int)->void:
	var scene:Node=_world()
	if not is_instance_valid(scene) or not _world_joins.has(peer):return
	var deadline:int=Time.get_ticks_msec()+BOOTSTRAP_MSEC
	while is_instance_valid(scene) and _world_joins.has(peer) and (scene.terrain.pending_edit or scene.terrain.backend.publication_pending() or (_world_source!=null and not _world_source.quiesce()) or not _checkpoint_ready(scene,peer)):
		if Time.get_ticks_msec()>=deadline:_refuse(peer,"World checkpoint preparation timed out");return
		await scene.get_tree().process_frame
	if not is_instance_valid(scene) or not _world_joins.has(peer):return
	var point:Vector3=scene.player.global_position if "player" in scene else scene.focus
	# Include complete existing overview roots intersecting the initial view,
	# plus the normal reconstruction halo; distant records remain background.
	var radius:=initial_view_radius()
	var root_size:int=scene.terrain.roots[0].z
	var minimum:=Vector3i(clampi(floori((floorf((point.x-radius)/root_size)*root_size-32)/64.0),0,31),0,clampi(floori((floorf((point.z-radius)/root_size)*root_size-32)/64.0),0,31))
	var maximum:=Vector3i(clampi(floori(((floorf((point.x+radius)/root_size)+1)*root_size+32)/64.0),0,31),4,clampi(floori(((floorf((point.z+radius)/root_size)+1)*root_size+32)/64.0),0,31))
	var policy:RefCounted=_context().saves.public_projection()
	if not scene.terrain.public_source_ready.is_connected(_public_source_ready):scene.terrain.public_source_ready.connect(_public_source_ready)
	if not scene.terrain.prepare_public_source(policy,_identity.session_world().sha256_buffer(),_adapter().epoch,0,minimum,maximum,peer,_world_journal):_refuse(peer,"Public world source unavailable");return
	_trace_host_join(peer,"source")
	_release_checkpoint(_world_joins[peer])
	while is_instance_valid(scene) and _world_joins.has(peer) and not _world_joins[peer].received and Time.get_ticks_msec()<deadline:await scene.get_tree().process_frame
	if not _world_joins.has(peer):return
	var pending:Dictionary=_world_joins[peer]
	if not pending.received or pending.source==null:_refuse(peer,"Public world source could not be pinned");return
	if _next_domain>65535:pending.source.close();_refuse(peer,"World stream identities exhausted");return
	var flow:=Bootstrap.new();_pump.get_parent().add_child(flow);pending.flow=flow
	var domain:int=_next_domain;_next_domain+=1
	pending.minimum=minimum;pending.maximum=maximum;pending.spawn=point
	flow.control_requested.connect(_offer_world);flow.failed.connect(_world_join_failed.bind(peer))
	if not _control(peer,["world_context",_peers[peer].nonce,_identity.descriptor(),minimum,maximum,point]):_refuse(peer,"World context could not be sent");return
	_trace_host_join(peer,"context")
	if not flow.start_source(_adapter(),self,peer,domain,pending.source,_peers[peer].nonce.hex_decode()):_refuse(peer,"World stream could not start")

func _checkpoint_ready(scene:Node,peer:int)->bool:
	var row:Dictionary=_world_joins[peer];var backend:RefCounted=scene.terrain.backend
	if not row.has("checkpoint_owner"):
		row.checkpoint_owner=RefCounted.new();row.checkpoint_prepare=backend.snapshot_prepare;row.checkpoint_release=backend.snapshot_release
	if row.checkpoint_prepare.is_valid():return bool(row.checkpoint_prepare.call(row.checkpoint_owner))
	return not backend.snapshot_ready.is_valid() or bool(backend.snapshot_ready.call("save"))
func _release_checkpoint(row:Dictionary)->void:
	if row.get("checkpoint_owner")==null:return
	var release:Callable=row.get("checkpoint_release",Callable())
	if release.is_valid():release.call(row.checkpoint_owner)
	row.erase("checkpoint_owner");row.erase("checkpoint_prepare");row.erase("checkpoint_release")

func _public_source_ready(token:int,source:RefCounted,reason:String)->void:
	if not _world_joins.has(token):
		if source!=null:source.close()
		return
	_world_joins[token].received=true;_world_joins[token].source=source;_world_joins[token].reason=reason
func _world_join_failed(reason:String,peer:int)->void:
	# The host closing a reported cancellation is the expected acknowledgement.
	if _join_end_until==0 and not _stop_requested:_refuse(peer,reason)
func _close_world_join(peer:int)->void:
	if not _world_joins.has(peer):return
	var row:Dictionary=_world_joins[peer];_world_joins.erase(peer)
	_release_checkpoint(row)
	if row.get("history")!=null:
		row.history.stop();row.history.queue_free()
		if _adapter()!=null:_adapter().release_domain_port(self,row.history_domain)
	if row.get("flow")!=null:row.flow.stop();row.flow.queue_free()
	elif row.get("source")!=null:row.source.close()

func take_world_cache()->RefCounted:
	var result:RefCounted=_downloaded_cache;_downloaded_cache=null;return result

func _receive_world_control(fields:Array)->void:
	if fields[0]=="world_context":
		if mode!="world_connecting" or fields.size()!=6 or not fields[1] is String or fields[1].length()!=32 or not fields[2] is Dictionary or not fields[3] is Vector3i or not fields[4] is Vector3i or not fields[5] is Vector3 or not fields[5].is_finite():_abort("Invalid public world context");return
		for axis in 3:
			if fields[3][axis]<0 or fields[4][axis]>(4 if axis==1 else 31) or fields[3][axis]>fields[4][axis]:_abort("Invalid public world window");return
		_public_metadata={"nonce":fields[1],"identity":fields[2].duplicate(true),"minimum":fields[3],"maximum":fields[4],"spawn":fields[5]}
		mode="world_waiting";changed.emit();return
	if fields[0]!="world_offer" or mode!="world_waiting" or fields.size()!=4 or fields[2]!=_public_metadata.nonce.hex_decode() or not fields[3] is Dictionary:_abort("Invalid public world offer");return
	var offer:Dictionary=fields[3]
	if offer.get("world")!=str(_public_metadata.identity.get("world","")).sha256_buffer():_abort("Public world lineage mismatch");return
	if offer.has("join_v1"):
		if offer.size()>16 or not offer.join_v1 is PackedByteArray or offer.join_v1.size() not in [0,32]:_abort("Invalid join profile");return
		_public_metadata.join_v1=true
		var local:=_native_signature()
		if not local.is_empty() and not offer.join_v1.is_empty() and local!=offer.join_v1:
			_abort("native_mismatch");return
		offer.erase("join_v1")
	var folder:String=ProjectSettings.globalize_path(session_cache_directory).path_join(PackedByteArray(offer.world).hex_encode()+".session-cache")
	var flow:=Bootstrap.new();_pump.get_parent().add_child(flow)
	_world_joins[1]={"flow":flow,"source":null}
	flow.control_requested.connect(_control);flow.failed.connect(_world_join_failed.bind(1));flow.cache_ready.connect(_world_cache_prepared)
	if not flow.start_receiver(_adapter(),self,fields,folder,allow_regional_water):_abort("Owned world cache could not start");return
	_public_metadata["offer"]=flow.offer();_public_metadata["regional_water"]=flow.regional_water
	mode="world_downloading"
	changed.emit()

func _world_cache_prepared()->void:
	if not _world_joins.has(1):return
	var transfer:Dictionary=_world_joins[1].flow.status()
	var cache:Dictionary=transfer.get("cache",{})
	preload("res://addons/world_runtime/action_log.gd").record("session.join_cache",{
		"wire_bytes":transfer.get("received_bytes",0),"manifest_bytes":transfer.get("manifest_bytes",0),
		"verified_bytes":transfer.get("verified_bytes",0),"reused_bytes":cache.get("reused_bytes",0),
		"inventory_files":cache.get("inventory_files",0),"inventory_ms":cache.get("inventory_us",0)/1000.0,
		"reused_records":cache.get("reused_records",0),"probe_ms":cache.get("probe_us",0)/1000.0})
	_downloaded_cache=_world_joins[1].flow.take_cache()
	if _downloaded_cache==null:_abort("Public cache ownership unavailable");return
	if not _control(1,["world_cached",_public_metadata.nonce,_public_metadata.offer.root_digest]):_abort("Verified cache handoff could not be acknowledged");return
	_deadline=Time.get_ticks_msec()+SCENE_MSEC
	mode="world_available";world_cache_ready.emit(_downloaded_cache,_public_metadata.duplicate(true));changed.emit()

func begin_world_streaming(scene:Node)->bool:
	var context:RefCounted=_context()
	if mode!="world_available" or not is_instance_valid(scene) or context==null or context.scene!=scene:return false
	var flow:Node=_world_joins.get(1,{}).get("flow")
	return is_instance_valid(flow) and flow.begin_streaming()

func finish_world_join(scene:Node)->Dictionary:
	var context:RefCounted=_context()
	if mode!="world_available" or context==null or context.scene!=scene or not is_instance_valid(scene) or scene.loading_active or not scene.terrain.world_ready:return _fail("Downloaded world is not ready")
	var prepared:Dictionary=_prepare_scene(context,scene,false,_capacity,_adapter())
	if not prepared.ok:return prepared
	var expected:Dictionary=_public_metadata.identity.duplicate(true)
	expected.checkpoint=PackedByteArray(_public_metadata.offer.root_digest).hex_encode()
	var compared:Dictionary=prepared.identity.compare(expected,true)
	if not compared.ok:
		for source:RefCounted in prepared.sources:source.stop()
		return _fail(compared.reason)
	var bound:Dictionary=_bind_scene(context,scene,prepared)
	if not bound.ok:return bound
	if not _bind_world_source(scene,false):return _fail("Install a compatible world replay provider")
	mode="connecting";_deadline=Time.get_ticks_msec()+ADMISSION_MSEC
	if not _control(1,["world_mounted",_public_metadata.nonce,_public_metadata.offer.root_digest]):return _fail("World mount fence could not be sent")
	return {"ok":true}

func _bind_world_source(scene:Node,authority:bool)->bool:
	var providers:Array=_context().packages.entries("world.replay")
	if providers.size()!=1:return false
	_world_source=providers[0].value;_world_source_id=providers[0].id
	var watermark:int=0 if authority else int(_public_metadata.offer.watermark)
	if not _world_source.begin(scene,authority,_world_journal,watermark):_world_source=null;return false
	_world_source.changed.connect(_world_source_changed);_world_source.failed.connect(_world_source_failed);_world_source.batch_applied.connect(_world_batch_applied)
	if _world_source.has_signal("motion_committed"):_world_source.motion_committed.connect(_world_motion_committed)
	if _world_source.has_signal("terrain_committed"):_world_source.terrain_committed.connect(_world_terrain_committed)
	if _world_source.has_signal("placement_started"):_world_source.placement_started.connect(_world_placement_started)
	return true
func _world_source_failed(reason:String)->void:_abort(reason)
func _world_terrain_committed(through:int)->void:
	if not _server or not _public_host:return
	# Deliver the patch while both motors still have their current input
	# baseline. The history cursor advances only after actual scene installation.
	# A slow guest cannot postpone the ordinary view fence indefinitely.
	_wake_history()
	if _placement_fenced:return
	if _terrain_through<0:_terrain_deadline=Time.get_ticks_msec()+1500
	_terrain_through=through
	_publication_waiting=true
func _terrain_in_transit()->bool:
	if _terrain_through<0 or Time.get_ticks_msec()>=_terrain_deadline:return false
	for peer:int in _world_joins:
		if _peers.get(peer,{}).get("state","")!="active":continue
		var history:Variant=_world_joins[peer].get("history")
		if history!=null and int(history.status().get("cursor",-1))<_terrain_through:return true
	return false
func _world_placement_started()->void:
	if not _server or not _public_host or _placement_fenced:return
	_placement_fenced=true
	_advance_view()
	if restoring_location():
		# The view itself follows the saved region (or the unchanged checkpoint
		# on cancellation). Hold prediction until that complete view is ready.
		for peer:int in _peers:
			if _peers[peer].state=="active":_control(peer,["location_hold",view])
func _world_source_changed()->void:
	if not _server or not _public_host:return
	if _placement_fenced:
		_wake_history()
		return
	# Keep accepting inputs against the last committed view while encoding.
	# The authority still integrates against real, locally ready collision.
	_publication_waiting=_world_source!=null and not _world_source.quiesce()
	if not _publication_waiting:_advance_view()
func _world_motion_committed()->void:
	if not _server or not _public_host:return
	_wake_history()
	# Admission still requires a fully installed world, including moving doors.
	for peer:int in _peers:
		if _peers[peer].state=="catching_up":_publication_waiting=true
func _world_batch_applied(through:int)->void:
	if _world_joins.has(1) and _world_joins[1].get("history")!=null:
		if not _world_joins[1].history.acknowledge_scene(through):_abort("Committed scene acknowledgement unavailable")
func _start_world_history(peer:int)->bool:
	if _next_domain>65535 or _world_source==null:return false
	var row:Dictionary=_world_joins[peer];var flow:=Catchup.new();_pump.get_parent().add_child(flow)
	var domain:=_next_domain;_next_domain+=1
	var port:RefCounted=_adapter().create_stream_port(self,flow,domain)
	if port==null:flow.queue_free();return false
	row.history=flow;row.history_domain=domain
	var offer:Dictionary=row.flow.offer()
	var description:Dictionary={"world":offer.world,"epoch":offer.epoch,"watermark":offer.watermark,"provider":_world_source_id,"signature":Services.fingerprint(Services.implementation(_world_source))}
	description.wait_reports=true
	description.diagnostics=1
	description.build=Build.local_tag()
	flow.prepared.connect(func(_value:Dictionary):_control(peer,["catchup_offer",domain,_peers[peer].nonce,description]))
	flow.failed.connect(_world_join_failed.bind(peer))
	return flow.start_history_source(port,peer,_world_journal,_peers[peer].nonce.hex_decode(),offer.watermark)
func _receive_world_history(fields:Array)->void:
	if _world_source==null or not _world_joins.has(1) or _world_joins[1].get("history")!=null or fields.size()!=4 or not fields[1] is int or fields[1]<1 or fields[1]>65535 or fields[2]!=_public_metadata.nonce or not fields[3] is Dictionary:_abort("Invalid committed-world offer");return
	var description:Dictionary=fields[3]
	for key:String in ["world","epoch","watermark"]:
		if description.get(key)!=_public_metadata.offer.get(key):_abort("Committed-world baseline mismatch");return
	if description.get("provider")!=_world_source_id or description.get("signature")!=Services.fingerprint(Services.implementation(_world_source)):_abort("Matching world replay provider required");return
	var flow:=Catchup.new();_pump.get_parent().add_child(flow)
	var port:RefCounted=_adapter().create_stream_port(self,flow,fields[1])
	if port==null:flow.queue_free();_abort("Committed-world stream unavailable");return
	_world_joins[1].history=flow;_world_joins[1].history_domain=fields[1]
	_world_joins[1].wait_reports=description.get("wait_reports",false)==true
	_world_joins[1].diagnostics=description.get("diagnostics")==1
	if Build.valid_tag(description.get("build")):_world_joins[1].build=description.build
	flow.prepared.connect(func(_value:Dictionary):_control(1,["catchup_receiver_ready",fields[1],fields[2]]))
	flow.failed.connect(_public_history_failed);flow.batch_ready.connect(_world_source.accept_batch)
	if not flow.start_history_receiver(port,description.world,description.epoch,fields[2].hex_decode(),description.watermark):_abort("Committed-world receiver unavailable")
func _public_history_failed(reason:String)->void:_abort(reason)

func _abort(reason:String)->void:
	if _stop_requested:return
	report_join_end(reason)
	if not _server and mode!="joined":
		var progress:=join_progress()
		ActionLog.record("session.join_failed",{"principal":principal,"phase":mode,"reason":reason,
			"received_bytes":progress.received_bytes,"verified_bytes":progress.verified_bytes,
			"manifest_received":progress.get("manifest_received",0),"manifest_bytes":progress.get("manifest_bytes",0)})
	last_error=reason;_stop_requested=true;connection_failed.emit(reason)
	# A receive callback may be inside the transport's polling guard.
	if not join_end_pending():stop.call_deferred()
func _refuse(peer:int,reason:String)->void:
	_stats.rejected+=1
	if _server:
		if _world_joins.has(peer):_world_joins[peer].end_reason=reason
		_adapter().disconnect_session_peer(self,peer)
	else:_abort(reason)
	peer_refused.emit(peer,reason)
func _packet(peer:int,packet:Dictionary)->void:
	if _stop_requested or _join_end_until!=0:return
	var adapter:RefCounted=_adapter()
	if adapter==null:return
	var constants:Dictionary=adapter.session_constants()
	_stats.received+=1
	if packet.kind==constants.SESSION:
		var decoded:=Wire.decode_value(packet.body)
		if packet.domain!=0 or packet.lane!=constants.CONTROL or not decoded.ok or not decoded.value is Array or decoded.value.is_empty() or not decoded.value[0] is String:_refuse(peer,"Invalid session control");return
		if _server:_server_control(peer,decoded.value)
		else:_client_control(decoded.value)
		return
	if activity!=null and packet.domain in [activity.VEHICLES,activity.CREATURES,activity.EFFECTS,activity.PARTY]:
		if not _server and mode=="joined" and packet.kind==constants.STATE and packet.lane==constants.MOTION:
			activity.receive(packet.domain,packet.sequence,packet.body)
		return
	if not _by_id.has(packet.domain):return # Optional retired family, never recreate it.
	var source:RefCounted=_by_id[packet.domain]
	if _server:
		if not _peers.has(peer) or _peers[peer].state!="active" or not packet.domain in _peers[peer].families or packet.kind!=constants.INTENT or packet.lane!=constants.INPUT or packet.body.is_empty() or packet.body.size()>source.input_limit:_refuse(peer,"Unauthorized input");return
		# The source binds this principal to its canonical entity/generation. The
		# client never supplies a body transform, dt or another player's handle.
		if restoring_location():return
		var sender:Dictionary=_peers[peer]
		if not source.accept_intent(sender.principal,packet.body):_stats.rejected+=1
		elif source.has_method("local_action_ready"):
			var now:=Time.get_ticks_msec()
			if sender.has("view_started") and sender.get("await_view",-1)==0 and not sender.has("view_pending"):
				_trace_host_view(peer,"input",now)
				sender.erase("view_started");sender.erase("view_report")
			elif not sender.has("view_started") and now-int(sender.get("last_input",now))>=500:
				ActionLog.record("session.host_input_gap",{"principal":sender.principal,"view":view,"gap_ms":now-sender.last_input,"host_ticks":(_tick-int(sender.last_input_tick))&0xffffffff})
			sender.last_input=now;sender.last_input_tick=_tick
	else:
		if mode!="joined" or packet.kind!=constants.STATE or packet.lane!=constants.MOTION:return
		var records:PackedByteArray=packet.body
		if source.world_view_required:
			# A mixed source may still have presentation-only rows while
			# physical prediction is waiting for a committed collision view.
			if source.native_owner.has_method("view_records"):
				records=source.native_owner.view_records(records,_view_ready)
				if records.is_empty():return
			elif not _view_ready:return
		if _registry.receive(packet.domain,records,packet.sequence):
			_stats.applied_states+=1;source.received();_control(1,["ack",packet.domain,_registry.receipt(packet.domain,records)])
		else:
			_stats.refused_states+=1
			if source.resync_required() and _view_ready:
				# The previous completed fence cannot authorize another baseline.
				_view_ready=false;_view_received=false;_stats.resyncs+=1
				_resync_pending=not _control(1,["resync",view])
func _server_control(peer:int,fields:Array)->void:
	if not _peers.has(peer):return
	if fields[0] in ["play_report","frame_gap"]:
		_receive_diagnostic(peer,fields)
		return
	if restoring_location() and fields[0] in ["seat_request","travel_request","party"]:
		social.notice(connection_principal(peer),"Wait for the location reset to finish.")
		return
	if fields[0] in ["seat_request","travel_request"]:
		if activity!=null:activity.request(connection_principal(peer),fields)
		return
	if fields[0] in ["nickname","say","party","party_marks","announce","lamp"]:
		social.request(peer,fields)
		return
	var row:Dictionary=_peers[peer]
	if fields[0]=="world_join_end":
		if row.state=="active" or not _world_joins.has(peer) or fields.size()!=3 or fields[1]!=row.nonce or not fields[2] is String or fields[2] not in JOIN_END_CODES:
			_refuse(peer,"Invalid join status");return
		_world_joins[peer].end_reason="client_reported_"+fields[2]
		_adapter().disconnect_session_peer(self,peer)
		return
	if fields[0]=="world_cached":
		if row.state!="world_bootstrap" or fields.size()!=3 or fields[1]!=row.nonce or not fields[2] is PackedByteArray or not _world_joins.has(peer) or _world_joins[peer].flow==null:_refuse(peer,"Invalid verified cache handoff");return
		var offered:Dictionary=_world_joins[peer].flow.offer()
		if fields[2]!=offered.get("root_digest"):_refuse(peer,"Verified cache identity mismatch");return
		row.state="world_preparing";row.expires=Time.get_ticks_msec()+SCENE_MSEC;_leases[row.principal].expires=row.expires
		_trace_host_join(peer,"cached")
		return
	if fields[0]=="catchup_receiver_ready":
		if fields.size()!=3 or not _world_joins.has(peer) or _world_joins[peer].get("history")==null or fields[1]!=_world_joins[peer].history_domain or fields[2]!=row.nonce or not _world_joins[peer].history.release_sender():_refuse(peer,"Invalid committed-world receiver fence")
		return
	if fields[0]=="world_receiver_ready":
		if row.state!="world_bootstrap" or not _world_joins.has(peer) or _world_joins[peer].flow==null or not _world_joins[peer].flow.receive_control(peer,fields):_refuse(peer,"Invalid world receiver fence")
		else:_trace_host_join(peer,"downloading")
		return
	if fields[0]=="world_mounted":
		if row.state!="world_preparing" or fields.size()!=3 or fields[1]!=row.nonce or not fields[2] is PackedByteArray or not _world_joins.has(peer) or _world_joins[peer].flow==null:_refuse(peer,"Invalid mounted world fence");return
		var offer:Dictionary=_world_joins[peer].flow.offer()
		if fields[2]!=offer.get("root_digest"):_refuse(peer,"Mounted world identity mismatch");return
		if not _start_world_history(peer):_refuse(peer,"Committed-world source unavailable");return
		row.state="admitting";row.expires=Time.get_ticks_msec()+ADMISSION_MSEC
		_trace_host_join(peer,"mounted")
		var descriptor:Dictionary=_identity.descriptor();descriptor.checkpoint=PackedByteArray(offer.root_digest).hex_encode()
		_send_admission(peer,descriptor);return
	if fields[0]=="resync":
		if row.state!="active" or fields.size()!=2 or not fields[1] is int:_refuse(peer,"Invalid resynchronization request");return
		if fields[1]!=view:_send_view(peer);return
		var now:=Time.get_ticks_msec()
		if now-int(row.get("last_resync",-2000))<2000:_refuse(peer,"Repeated baseline requests exceed the session bound");return
		row.last_resync=now;_stats.resyncs+=1;_advance_view();return
	if fields[0] in ["source_accept","source_unsubscribe","source_query"]:
		_source_response(peer,fields);return
	if fields[0]=="view_wait":
		# Diagnostic only. Only a separate view_ready can release movement.
		if row.state!="active" or row.get("await_view",0)!=view or fields.size()!=5:return
		if not fields[1] is int or fields[1]!=view or not fields[2] is String or fields[2] not in VIEW_WAITS:return
		if not fields[3] is int or fields[3]<0 or not fields[4] is int or fields[4]<0:return
		var now:=Time.get_ticks_msec()
		if now<row.get("next_wait_report",0):return
		row.next_wait_report=now+4000
		ActionLog.record("session.peer_view",{"principal":row.principal,"view":view,"stage":fields[2],"history":fields[3],"scene":fields[4]})
		return
	if fields[0]=="view_ready":
		if fields.size()!=2 or not fields[1] is int or fields[1]!=view:return
		if row.has("view_pending") or row.get("await_view",0)!=view:return
		if row.state=="active":row.await_view=0
		elif row.state=="catching_up" and row.get("await_view",0)==view:_activate_peer(peer)
		return
	if fields[0] in ["domain_ready","domain_refused"]:
		_domain_response(peer,fields);return
	if fields[0]=="ack" and fields.size()==3 and row.state=="active" and fields[1] is int and fields[1] in row.families and fields[2] is PackedByteArray:
		_registry.acknowledge(peer,fields[1],fields[2]);return
	if fields[0]!="ready" or fields.size()!=3 or row.state!="admitting" or fields[1]!=row.nonce or not fields[2] is Array:_refuse(peer,"Unexpected session admission");return
	var accepted:Array=[]
	for family:Variant in fields[2]:
		if not family is int or not _by_id.has(family) or family in accepted:_refuse(peer,"Invalid source admission");return
		accepted.append(family)
	for family:int in _by_id:
		if _by_id[family].required and not family in accepted:_refuse(peer,"Required source unavailable");return
	row.families=accepted
	if _world_joins.has(peer):
		# The downloaded checkpoint may precede committed domain changes. Grant
		# readers and wait for their actual collision view before creating actors.
		row.state="catching_up";row.expires=Time.get_ticks_msec()+BOOTSTRAP_MSEC
		_trace_host_join(peer,"catching_up")
		_leases[row.principal].expires=row.expires
		_control(peer,["catchup_begin",row.nonce]);_send_view(peer)
	else:_activate_peer(peer)
func _activate_peer(peer:int)->void:
	if not _peers.has(peer):return
	var row:Dictionary=_peers[peer]
	if row.state not in ["admitting","catching_up"]:return
	var lease:Dictionary=_leases[row.principal]
	if not _admit_sources(row.principal,lease.entity,lease.generation,false,lease.get("resume",false)):_refuse(peer,"Player source unavailable");return
	var caught_up:bool=row.state=="catching_up"
	row.state="active";row.await_view=0;lease.state="active";lease.expires=0
	_trace_host_join(peer,"active")
	_control(peer,["active",row.nonce])
	if _public_host:
		lease.return_offer=Crypto.new().generate_random_bytes(32).hex_encode()
		_control(peer,["resume_offer",lease.return_offer])
	social.admitted(row.principal,lease.entity,lease.generation)
	for spawn:Array in _spawn_poses.values():_control(peer,spawn)
	if activity!=null:activity.replay(peer)
	if not caught_up:_send_view(peer)
	changed.emit()
func _publish_boards()->void:
	if _peers.is_empty():return
	var scene:=_world()
	var boards:bool=scene!=null and "doors" in scene and scene.doors is Node and scene.doors.has_method("publish_boards")
	for peer:int in _peers:
		var row:Dictionary=_peers[peer]
		if row.state!="active":continue
		if row.has("window_replay") and activity!=null:activity.send_glass(peer,row)
		if not boards:continue
		if not row.has("boards"):row.boards={}
		scene.doors.publish_boards(row.boards,func(packet:Array)->bool:return _control(peer,packet))

func _client_control(fields:Array)->void:
	if fields[0]=="window_state":
		if mode=="joined" and activity!=null:activity.receive_glass(fields)
		return
	if fields[0]=="location_hold":
		if mode=="joined" and fields.size()==2 and fields[1] is int and fields[1]>view and fields[1]<=0xffffffff:
			_location_view=maxi(_location_view,fields[1])
		return
	if fields[0]=="service_park":
		if mode=="joined" and activity!=null:activity.service_park(fields)
		return
	if fields[0]=="towns":
		var scene:=_world()
		if mode=="joined" and scene!=null and fields.size()==2 and fields[1] is Array and fields[1].size()<=16:
			scene.trader.ride.remote_offers=fields[1]
			if scene.trader.ui.opened:scene.trader.ui._refresh_travel()
		return
	if fields[0]=="resume_offer":
		if mode=="joined" and fields.size()==2 and fields[1] is String and fields[1].length()==64 and fields[1].is_valid_hex_number(false):resume_offer=fields[1]
		return
	if fields[0]=="boards":
		var scene:=_world()
		if mode=="joined" and scene!=null and "doors" in scene and scene.doors is Node and scene.doors.has_method("receive_boards"):scene.doors.receive_boards(fields)
		return
	if fields[0]=="travel_arrived":
		if mode=="joined" and activity!=null and fields.size()==2 and fields[1] is Vector3 and fields[1].is_finite():
			activity.arrived(fields[1])
		return
	if fields[0]=="remains":
		if mode=="joined" and activity!=null:activity.creatures.receive_body(fields)
		return
	if fields[0]=="action_fx":
		if mode=="joined" and activity!=null and fields.size()==2 and fields[1] is Array:activity.present_action(fields[1])
		return
	if fields[0] in ["vitals","hit_feedback"]:
		if mode=="joined" and activity!=null:activity.creatures.receive_private(fields)
		return
	if fields[0]=="ride":
		if activity!=null and mode=="joined":activity.ride(fields)
		return
	if fields[0]=="vehicle_removed":
		if mode!="joined" or fields.size()!=2 or not fields[1] is int or fields[1]<=0 or activity==null:return
		var key:="v%d"%fields[1]
		if not _spawn_poses.has(key) and not spawn_capacity_available():return
		_spawn_poses[key]=fields
		activity.retire_vehicle(fields[1])
		return
	if fields[0]=="spawn_pose":
		if mode!="joined" or fields.size()!=4 or not fields[1] is String or not fields[2] is String or not fields[3] is Transform3D:return
		if fields[1].length()>48 or fields[2].length()>128 or not fields[3].is_finite():return
		if not _spawn_poses.has(fields[1]) and _spawn_poses.size()>=MAX_SPAWNS:return
		if _spawn_poses.get(fields[1],[""])[0]=="vehicle_removed":return
		_spawn_poses[fields[1]]=fields
		if activity!=null and activity.update_saved_vehicle(fields[1],fields[2],fields[3]):return
		developer_spawned.emit(fields[1],fields[2],fields[3])
		return
	if fields[0]=="spawn_notice":
		if mode=="joined" and fields.size()==2 and fields[1] is String and _world()!=null:_world()._show_lake_notice(fields[1].left(160))
		return
	if fields[0] in ["roster","chat","presence","chat_wait","party_notice","party_marks","links","announcement"]:
		if mode=="joined":social.receive(fields)
		return
	if fields[0] in ["world_context","world_offer"]:_receive_world_control(fields);return
	if fields[0]=="catchup_offer":_receive_world_history(fields);return
	match fields[0]:
		"catchup_begin":
			if mode!="ready" or not _local_actor_pending or fields.size()!=2 or fields[1]!=_nonce:_abort("Invalid world catch-up admission");return
			mode="catching_up";_deadline=Time.get_ticks_msec()+BOOTSTRAP_MSEC
		"view_begin":
			if mode not in ["joined","catching_up"] or fields.size()!=3 or not fields[1] is int or fields[1]<view or fields[1]>0xffffffff or not fields[2] is int or fields[2]<0 or fields[2]>32:_abort("Invalid world view fence");return
			_resync_pending=false;_view_report_at=Time.get_ticks_msec()+5000
			_view_ready=false;_view_received=false;_view_version=fields[1];_view_count=fields[2];_view_catalog.clear();_world_view_cursor=-1
		"view_world":
			if _public_metadata.is_empty() or _view_count<0 or fields.size()!=3 or fields[1]!=_view_version or not fields[2] is int or fields[2]<0 or _world_view_cursor>=0:_abort("Invalid committed-world view fence");return
			_world_view_cursor=fields[2]
		"view_domain":
			if _view_count<0 or fields.size()!=4 or fields[1]!=_view_version or not fields[2] is int or _view_catalog.has(fields[2]) or not fields[3] is String or fields[3].length()!=64 or _view_catalog.size()>=_view_count:_abort("Invalid world domain fence");return
			_view_catalog[fields[2]]=fields[3]
		"view_end":
			if _view_count<0 or fields.size()!=2 or fields[1]!=_view_version or _view_catalog.size()!=_view_count:_abort("Incomplete world view fence");return
			if not _public_metadata.is_empty() and _world_view_cursor<0:_abort("Missing committed-world view fence");return
			view=_view_version;_view_count=-1;_view_received=true
			for row:Dictionary in _sources.values():
				if not row.source.establish_view(view):_abort("Native world view binding refused");return
		"source_offer":
			_accept_offer(fields)
		"source_drop":
			if fields.size()!=3 or not fields[1] is int or not fields[2] is String:_abort("Invalid retired source");return
			if _sources.has(fields[2]) and _sources[fields[2]].family==fields[1]:_drop_source(fields[2],false)
		"domain_open":
			_open_client_domain(fields)
		"welcome":
			if mode!="connecting" or fields.size()!=7 or not fields[1] is Dictionary or fields[2]!=principal or not fields[3] is int or fields[3]<1 or not fields[4] is int or fields[4]<1 or not fields[5] is String or fields[5].length()!=32 or not fields[6] is int or fields[6]<1 or fields[6]>32:_abort("Invalid world admission");return
			var compared:Dictionary=_identity.compare(fields[1],true)
			if not compared.ok:_abort(compared.reason);return
			entity=fields[3];generation=fields[4];_nonce=fields[5];_catalog_expected=fields[6];_catalog.clear();_by_id.clear();mode="preparing"
		"source":
			if mode!="preparing" or fields.size()!=5 or not fields[1] is int or fields[1]<1 or fields[1]>65535 or _catalog.has(fields[1]) or not fields[2] is String or not fields[3] is String or not fields[4] is bool or _catalog.size()>=_catalog_expected:_abort("Invalid source catalog");return
			_catalog[fields[1]]=fields.slice(2)
		"catalog_end":
			if mode!="preparing" or fields.size()!=2 or fields[1]!=_nonce or _catalog.size()!=_catalog_expected:_abort("Incomplete source catalog");return
			var accepted:Array=[];var installed:Dictionary={}
			for family:int in _catalog:
				var descriptor:Array=_catalog[family];var key:String=descriptor[0]
				if installed.has(key):_abort("Duplicate source identity");return
				installed[key]=true
				if not _sources.has(key):
					if descriptor[2]:_abort("Install required source: "+key);return
					continue
				var source:RefCounted=_sources[key].source
				if descriptor[1]!=Services.fingerprint([source.description(),source.policy(),Services.implementation(source)]):_abort("Source implementation mismatch: "+key);return
				if not _registry.register_source(family,source.native_owner):_abort("Native source binding refused");return
				_by_id[family]=source;_sources[key].family=family;accepted.append(family)
			for key:String in _sources:
				if _sources[key].source.required and not installed.has(key):_abort("Required local source absent");return
			for key:String in _sources.keys():
				if not installed.has(key):_sources[key].source.stop();_sources.erase(key)
			_local_actor_pending=not _public_metadata.is_empty()
			if not _local_actor_pending and not _admit_sources(principal,entity,generation,true,false):_abort("Local prediction owner unavailable");return
			mode="ready";_control(1,["ready",_nonce,accepted])
		"active":
			if mode not in ["ready","catching_up"] or fields.size()!=2 or fields[1]!=_nonce:_abort("Invalid active fence");return
			if _local_actor_pending:
				if mode!="catching_up" or not _view_ready or not _view_received:_abort("World catch-up has not completed");return
				if not _admit_sources(principal,entity,generation,true,false):_abort("Local prediction owner unavailable");return
				_local_actor_pending=false
			mode="joined"
			_control(1,["nickname",preload("res://addons/hub/settings.gd").player_name()])
			var scene:=_world()
			if scene!=null and "headlamp" in scene and is_instance_valid(scene.headlamp) and scene.headlamp.visible:social.set_lamp(true)
			changed.emit()
		_:
			_abort("Unknown session control")

## Device adapters submit the same opaque native intent as the normal controls.
## At most one sample per source enters each physical step; no script FIFO.
func submit_intent(source_id:String,bytes:PackedByteArray)->bool:
	if mode not in ["joined","hosting"] or principal<=0 or not _sources.has(source_id):return false
	var source:RefCounted=_sources[source_id].source
	var frame:=Engine.get_physics_frames()
	if bytes.is_empty() or bytes.size()>source.input_limit or _input_frame.get(source_id,-1)==frame:return false
	_input_frame[source_id]=frame;_external[source_id]=bytes;return true
func restoring_location()->bool:
	if not _server:return _location_view!=0
	return _world_source!=null and "resetting" in _world_source and _world_source.resetting

func _physics(frame:int,_delta:float)->void:
	if _busy or frame==_last_frame or mode=="idle":return
	_last_frame=frame;_busy=true
	var start:=Time.get_ticks_usec();var source_us:=0;var adapter:RefCounted=_adapter()
	if adapter!=null:adapter.poll()
	if adapter!=null and adapter.connected():
		_expire()
		if not _server and not _view_ready and _view_count<0:_check_view()
		# Keep transport alive while the checkpoint is held. Advancing an actor
		# here would invalidate both the exclusion check and the saved roster.
		if not _stop_requested and not restoring_location() and (_server or mode=="joined"):
			_tick=(_tick+1)&0xffffffff
			for key:String in _sources:
				var source:RefCounted=_sources[key].source
				if principal>0 and source.simulation_ready() and (_view_ready or not source.world_view_required):
					var sample:PackedByteArray=_external.get(key,PackedByteArray())
					if sample.is_empty():sample=source.capture_intent()
					if not sample.is_empty():
						if _server:source.accept_intent(principal,sample)
						else:
							var prediction_start:=Time.get_ticks_usec()
							var predicted:bool=source.predict_intent(sample,view)
							source_us+=Time.get_ticks_usec()-prediction_start
							if predicted:
								_sequence=(_sequence+1)&0xffffffff
								adapter.send_session(1,adapter.session_constants().INTENT,adapter.session_constants().INPUT,_sources[key].family,_sequence,source.intent_packet())
				var simulation_start:=Time.get_ticks_usec()
				source.simulate(_tick,view)
				source_us+=Time.get_ticks_usec()-simulation_start
			_external.clear()
			if activity!=null:activity.step(_tick,_delta)
			if _tick%3==0:social.flush_markers()
			if _server and _tick%120==0:social.sample_links(adapter)
			if _server and _tick%3==0:_publish();_publish_boards()
			_stats.steps+=1
	_stats.stream_last_us=Time.get_ticks_usec()-start
	_stats.source_last_us=source_us
	_stats.coordination_last_us=_stats.stream_last_us-source_us
	_stats.stream_max_us=maxi(_stats.stream_max_us,_stats.stream_last_us)
	_busy=false
func _publish()->void:
	if not _registry.refresh_sources():_stats.rejected+=1
	var adapter:RefCounted=_adapter();var constants:Dictionary=adapter.session_constants()
	for peer:int in _peers:
		var row:Dictionary=_peers[peer]
		if row.state!="active":continue
		var position:=Vector3.INF;var radius:=0.0
		for family:int in row.families:
			var source:RefCounted=_by_id[family];var candidate:Vector3=source.interest_position(row.principal)
			if candidate.is_finite():position=candidate
			radius=maxf(radius,source.interest_radius)
		if not position.is_finite() or not _registry.set_interest(peer,position,radius):continue
		for family:int in row.families:
			if not _publication_due(family):continue
			var bytes:PackedByteArray=_registry.collect(peer,family,1168)
			if bytes.is_empty():continue
			_sequence=(_sequence+1)&0xffffffff
			if adapter.send_session(peer,constants.STATE,constants.MOTION,family,_sequence,bytes,family):_stats.sent_states+=1
func _publication_due(family:int)->bool:
	var rate:int=_by_id[family].frequency_hz
	if rate==20:return true
	var slot:int=_tick/3
	return int(slot*rate/20)!=int((slot-1)*rate/20)
func _expire()->void:
	var now:=Time.get_ticks_msec()
	if not _server:
		if mode!="joined" and now>=_deadline:_abort("World admission timed out")
		elif mode=="joined" and not _view_ready and now>=_view_report_at:
			_view_report_at=now+5000
			_trace_guest_view()
		return
	for peer:int in _peers.keys():
		var row:Dictionary=_peers[peer]
		if row.has("view_report") and now>=row.view_report:
			row.view_report=now+5000
			_trace_host_view(peer,"waiting",now)
		if _peers[peer].state!="active" and now>=_peers[peer].expires:_refuse(peer,"World admission deadline expired")
		elif _peers[peer].state!="active" and _world_joins.has(peer) and now>=_world_joins[peer].get("next_log",now+1):
			_trace_host_join(peer,"progress")
	for identity:int in _leases.keys():
		var row:Dictionary=_leases[identity]
		if row.state=="active" or now<row.expires:continue
		_adapter().revoke_session_grant(self,identity)
		for source:Dictionary in _sources.values():source.source.retire_actor(identity,row.entity,row.generation)
		_commands.retire_actor(identity)
		social.expire_principal(identity)
		_leases.erase(identity);changed.emit()
func _peer_left(peer:int)->void:
	if _server and _peers.get(peer,{}).has("view_started"):_trace_host_view(peer,"left",Time.get_ticks_msec())
	if _server and _world_joins.has(peer) and _peers.has(peer) and _peers[peer].state!="active":
		_trace_host_join(peer,"closed",_world_joins[peer].get("end_reason","transport_closed"))
	_close_world_join(peer)
	if not _server or not _peers.has(peer):return
	var identity:int=_peers[peer].principal;var admitted:bool=_peers[peer].state=="active";_peers.erase(peer)
	if activity!=null:activity.depart(identity)
	social.departed(identity)
	if _registry!=null:_registry.remove_peer(peer)
	_domain_pending.erase(peer)
	_offers.erase(peer)
	for domain:Dictionary in _domains.values():domain.roles.erase(peer)
	if _leases.has(identity):
		var row:Dictionary=_leases[identity]
		if not admitted and not row.get("resume",false):
			# An invitation is not a spawned player. Cancellation must not retain
			# an unused slot or turn a never-admitted principal into a reconnect.
			if _adapter()!=null:_adapter().revoke_session_grant(self,identity)
			for source:Dictionary in _sources.values():source.source.retire_actor(identity,row.entity,row.generation)
			if _commands!=null:_commands.retire_actor(identity)
			_leases.erase(identity)
		else:
			row.peer=0;row.state="retained";row.expires=Time.get_ticks_msec()+LEASE_MSEC
			for source:Dictionary in _sources.values():source.source.suspend_actor(identity)
	changed.emit()
func _stopped(reason:String)->void:
	if mode!="idle" and _join_end_until==0:_abort("Transport "+reason)
func present()->void:
	if mode=="idle":return
	var start:=Time.get_ticks_usec()
	if mode=="hosting" or mode=="joined":_sample_frame(start)
	if _adapter()!=null:_adapter().poll()
	if _stop_requested or _join_end_until!=0:
		if not join_end_pending():stop()
		return
	if _world_source!=null:_world_source.advance()
	if _server:_flush_views()
	_expire()
	if is_instance_valid(_advertiser):_advertiser.set_used(_leases.size())
	if mode in ["hosting","joined"]:
		for row:Dictionary in _sources.values():row.source.present(_tick)
	_stats.present_last_us=Time.get_ticks_usec()-start
	_stats.present_max_us=maxi(_stats.present_max_us,_stats.present_last_us)
func roster()->Array:
	var result:Array=[]
	for identity:int in _leases:
		var row:Dictionary=_leases[identity];result.append({"principal":identity,"entity":row.entity,"generation":row.generation,"state":row.state})
	return result
func stats()->Dictionary:
	var result:=_stats.duplicate();result.mode=mode;result.principal=principal;result.entity=entity;result.generation=generation;result.tick=_tick
	result.transport=_adapter().session_stats() if _adapter()!=null else {};result.registry=_registry.stats() if _registry!=null else {}
	result.view=view;result.view_ready=_view_ready
	return result

# Snapshot only on request or after a stall. Neither reports nor the displayed
# view numbers acknowledge a world update or authorize a gameplay operation.
func _sample_frame(now:int)->void:
	var previous:=_last_frame_us
	_last_frame_us=now
	if previous==0:return
	_frame_gap_ms=roundi((now-previous)/1000.0)
	if _frame_gap_ms>_peak_gap_ms:_peak_gap_ms=_frame_gap_ms
	if _frame_gap_ms<500:return
	_stall_count+=1
	if _last_stall_ms>0 and now/1000-_last_stall_ms<5000:return
	_last_stall_ms=now/1000
	var context:=_report_context()
	ActionLog.record("session.frame_gap",{"principal":principal,"view":view,"gap_ms":_frame_gap_ms,"context":context})
	if not _server and _world_joins.get(1,{}).get("diagnostics",false):
		_control(1,["frame_gap",view,_frame_gap_ms,context])

func _pending_text()->String:
	for provider:RefCounted in _domain_providers.values():
		if provider.has_method("action_summary"):return provider.action_summary()
	return "No shared gameplay profile"

func _sync_text()->String:
	if _server:
		var waits:=PackedStringArray()
		if _publication_waiting:waits.append("publishing world")
		for peer:int in _peers:
			var row:Dictionary=_peers[peer]
			if row.get("state","")!="active":continue
			if row.has("view_pending") or row.get("await_view",0)!=0:
				waits.append("#%s %s"%[row.principal,"sending" if row.has("view_pending") else "awaiting confirmation"])
		return "View %d · %s"%[view,"no pending confirmations" if waits.is_empty() else ", ".join(waits)]
	var state:=_guest_progress()
	return "View %d · %s · installed %d / %d · received %d"%[view,"ready" if _view_ready else state.stage,state.scene,_world_view_cursor,state.history]

func _net_text()->String:
	var link:=_adapter()
	if link==null or not link.has_method("link_details"):return "No link"
	if not _server:return link.link_details(1)
	var lines:=PackedStringArray()
	for peer:int in _peers:
		var id:=connection_principal(peer)
		if id>0:lines.append("#%d  %s"%[id,link.link_details(peer)])
	return "Hosting · no connected guests" if lines.is_empty() else "\n".join(lines)

func _report_context()->String:
	var scene:=_world()
	var location:=""
	if scene!=null and scene.get("player") is Node3D:
		location="at %s item %s · "%[scene.player.global_position.round(),scene.get("equipped_tool")]
	var link:="" if _server else " · "+_net_text()
	return ("%s%s · %d FPS · gap %d ms · %s%s"%[location,_sync_text(),Engine.get_frames_per_second(),_peak_gap_ms,_pending_text(),link]).left(300)

func console_command(command:String,argument:String="")->String:
	if command=="version":
		var local:=Build.local_tag()
		var remote:String=_world_joins.get(1,{}).get("build","")
		var text:="Libraries / gameplay scripts\nLocal  "+("unknown" if local.is_empty() else local)
		if mode=="joined":text+="\nHost   %s · %s"%[remote if not remote.is_empty() else "unknown",Build.compare_tags(local,remote)]
		return text
	if mode not in ["hosting","joined"]:return "Join or host a server first."
	match command:
		"net":return _net_text()
		"sync":return _sync_text()
		"pending":return _pending_text()
		"perf":return "%d FPS · last %d ms · peak %d ms · %d gaps of 500 ms or more"%[Engine.get_frames_per_second(),_frame_gap_ms,_peak_gap_ms,_stall_count]
		"report":
			var body:String=social._clean(argument)
			if body.is_empty():return "Usage  report <message>"
			var now:=Time.get_ticks_msec()
			if now<_report_after:return "Please wait a moment before reporting again."
			var context:=_report_context()
			if not _server:
				if not _world_joins.get(1,{}).get("diagnostics",false):return "This host does not support private reports."
				if not _control(1,["play_report",view,body,context]):return "Could not queue the report. Try again."
			_report_after=now+5000
			_write_report(principal,view,body,context)
			return "Report logged." if _server else "Report logged locally and queued for the host."
	return "Unknown diagnostic."

func _write_report(id:int,reported_view:int,body:String,context:String)->void:
	ActionLog.record("session.report",{"utc":Time.get_datetime_string_from_system(true)+"Z","principal":id,
		"name":social.players.get(id,{}).get("name","Player %d"%id),"view":reported_view,"local_view":view,"text":body,"context":context})

func _receive_diagnostic(peer:int,fields:Array)->void:
	var id:=connection_principal(peer)
	if id<=0 or fields.size()!=4 or not fields[1] is int or fields[1]<1 or fields[1]>0xffffffff:return
	if not fields[3] is String or fields[3].length()>300:return
	var row:Dictionary=_peers[peer]
	var cooldown:="next_"+str(fields[0])
	var now:=Time.get_ticks_msec()
	if now<row.get(cooldown,0):return
	row[cooldown]=now+4000
	var context:String=social._clean(fields[3],300)
	if fields[0]=="frame_gap":
		if not fields[2] is int or fields[2]<500 or fields[2]>3600000:return
		ActionLog.record("session.peer_frame_gap",{"principal":id,"view":fields[1],"local_view":view,"gap_ms":fields[2],"context":context})
	elif fields[2] is String and fields[2].length()<=social.LENGTH:
		var body:String=social._clean(fields[2])
		if not body.is_empty():_write_report(id,fields[1],body,context)

func stop()->bool:
	var adapter:RefCounted=_adapter()
	if not quiesce():return false
	var scene:Node=_world()
	var return_view:bool=not _server and is_instance_valid(scene) and scene.get_meta("session_view",false) and not scene.shutdown_requested
	var public_view:bool=not _server and not _public_metadata.is_empty()
	if return_view:scene.shutdown_requested=true
	if activity!=null:activity.close();activity=null
	mode="idle"
	_join_end_until=0
	_spawn_poses.clear()
	social.clear()
	if is_instance_valid(_advertiser):
		_advertiser.status_changed.disconnect(changed.emit)
		_advertiser.stop()
	_advertiser=null
	for peer:int in _world_joins.keys():_close_world_join(peer)
	if _world_source!=null:
		if _world_source.has_signal("terrain_committed") and _world_source.terrain_committed.is_connected(_world_terrain_committed):_world_source.terrain_committed.disconnect(_world_terrain_committed)
		_terrain_through=-1
		if _world_source.has_signal("motion_committed") and _world_source.motion_committed.is_connected(_world_motion_committed):_world_source.motion_committed.disconnect(_world_motion_committed)
		if _world_source.has_signal("placement_started") and _world_source.placement_started.is_connected(_world_placement_started):_world_source.placement_started.disconnect(_world_placement_started)
		_placement_fenced=false
		_publication_waiting=false
		for pair:Array in [[_world_source.changed,_world_source_changed],[_world_source.failed,_world_source_failed],[_world_source.batch_applied,_world_batch_applied]]:
			if pair[0].is_connected(pair[1]):pair[0].disconnect(pair[1])
		_world_source.end();_world_source=null;_world_source_id="";_world_view_cursor=-1
	if _world_journal!=null:_world_journal.close();_world_journal=null
	if _downloaded_cache!=null:_downloaded_cache.close();_downloaded_cache=null
	if is_instance_valid(scene) and scene.terrain.public_source_ready.is_connected(_public_source_ready):scene.terrain.public_source_ready.disconnect(_public_source_ready)
	_public_metadata.clear();_public_host=false
	var clock:RefCounted=_clock.get_ref() if _clock!=null else null
	if clock!=null and clock.physics_tick.is_connected(_physics):clock.physics_tick.disconnect(_physics)
	if clock!=null and clock.packages.changed.is_connected(_catalog_changed):clock.packages.changed.disconnect(_catalog_changed)
	for row:Dictionary in _domains.values():
		if row.has("view_callback") and row.provider.collision_view_changed.is_connected(row.view_callback):row.provider.collision_view_changed.disconnect(row.view_callback)
		row.provider.end_game_domain(self)
	_domains.clear();_domain_pending.clear();_domain_providers.clear();_next_domain=1
	if adapter!=null:
		for pair:Array in [[adapter.session_packet,_packet],[adapter.admitted,_admitted],[adapter.peer_left,_peer_left],[adapter.stopped,_stopped]]:
			if pair[0].is_connected(pair[1]):pair[0].disconnect(pair[1])
		adapter.stop();adapter.release_session(self)
	for row:Dictionary in _sources.values():row.source.stop()
	if _commands!=null:_commands.close()
	if is_instance_valid(_pump):_pump.queue_free()
	_pump=null;_commands=null;_registry=null;_identity=null;_transport=null;_scene=null;_clock=null
	resume_offer=""
	_sources.clear();_by_id.clear();_peers.clear();_leases.clear();_slots.clear();_external.clear();_input_frame.clear();_catalog.clear()
	_offers.clear()
	_resync_pending=false;_view_report_at=0
	_location_view=0
	_last_frame_us=0;_frame_gap_ms=0;_peak_gap_ms=0;_last_stall_ms=0;_stall_count=0;_report_after=0
	principal=0;entity=0;generation=0;view=1;_next_family=1;_next_principal=1000;_nonce="";_server=false;_view_ready=true;_view_count=-1;_view_received=false;_local_actor_pending=false;_view_catalog.clear()
	if return_view:
		var loader:Node=scene.get_tree().root.get_node_or_null("WorldSession")
		if loader!=null:
			if public_view:loader._public_join_failed(last_error if not last_error.is_empty() else "Left shared world")
			else:loader.return_from_session_view.call_deferred(scene)
	changed.emit();return true

## Explicit principal-to-domain role grant. The domain owns its codec, command
## allowlist and saved roles; this router never recognizes building operations.
func grant_domain(identity:int,provider_id:String,resume_role:int=0)->Dictionary:
	if not _server or mode!="hosting" or not _leases.has(identity) or not _domain_providers.has(provider_id):return _fail("Active player and installed domain required")
	var peer:int=_leases[identity].peer
	var pending_reader:bool=resume_role<0 and _leases[identity].state=="admitting" and _peers.get(peer,{}).get("state","")=="catching_up"
	if _leases[identity].state!="active" and not pending_reader:return _fail("Active player and installed domain required")
	if peer<=0:return _fail("Choose a remote admitted player")
	var domain:=0
	for id:int in _domains:
		if _domains[id].identity==provider_id:domain=id;break
	if domain==0:
		if _next_domain>65535:return _fail("Start a fresh session before adding more domains")
		domain=_next_domain;_next_domain+=1
		var provider:RefCounted=_domain_providers[provider_id];var port:RefCounted=_adapter().create_domain_port(self,provider,domain)
		if port==null or not provider.bind_game_domain(self,port,_pump.get_parent(),true):
			_adapter().release_domain_port(self,domain);return _fail("Domain authority could not start")
		_domains[domain]={"identity":provider_id,"provider":provider,"port":port,"roles":{}}
	if _domain_pending.get(peer,{}).has(domain):return _fail("Domain role pending")
	if _domains[domain].roles.has(peer):
		if not _domains[domain].roles[peer].get("read_only",false) or resume_role<0:return _fail("Domain role already admitted")
		if not _domains[domain].provider.has_method("prepare_game_admission") or not _domains[domain].provider.prepare_game_admission(self,peer,resume_role):return _fail("Wait for the current domain publication")
	var nonce:=Crypto.new().generate_random_bytes(16).hex_encode()
	if not _domain_pending.has(peer):_domain_pending[peer]={}
	_domain_pending[peer][domain]={"nonce":nonce,"resume":resume_role,"expires":Time.get_ticks_msec()+ADMISSION_MSEC}
	var signature:=Services.fingerprint(Services.implementation(_domains[domain].provider))
	if not _control(peer,["domain_open",domain,provider_id,signature,nonce,resume_role]):
		_domain_pending[peer].erase(domain)
		# Automatic readers are retried with their pending collision view.
		if resume_role<0:return {"ok":false,"retry":true}
		return _fail("Domain grant could not be queued")
	# Watching existing geometry can advance the view and automatically grant
	# readers. Reserve/queue this explicit grant first so that callback cannot
	# recursively replace its role or make a successful request report failure.
	if not _domains[domain].has("view_callback"):_watch_domain(domain)
	return {"ok":true,"pending":true,"domain":domain}
func _open_client_domain(fields:Array)->void:
	if mode not in ["joined","catching_up"] or fields.size()!=6 or not fields[1] is int or fields[1]<1 or fields[1]>65535 or not fields[2] is String or not fields[3] is String or not fields[4] is String or fields[4].length()!=32 or not fields[5] is int or fields[5]<-1 or (mode=="catching_up" and fields[5]!=-1):_abort("Invalid scoped domain grant");return
	var domain:int=fields[1];var key:String=fields[2]
	if _domains.has(domain):
		var current:Dictionary=_domains[domain]
		if current.identity!=key or not current.provider.has_method("prepare_game_admission") or not current.provider.prepare_game_admission(self,1,fields[5]):_control(1,["domain_refused",domain,fields[4]]);return
		_domain_ready(current.provider,domain,fields[4]);return
	if not _domain_providers.has(key) or fields[3]!=Services.fingerprint(Services.implementation(_domain_providers[key])):
		_control(1,["domain_refused",domain,fields[4]])
		if _view_catalog.has(domain):_abort("Install the matching world domain: "+key)
		return
	var provider:RefCounted=_domain_providers[key];var port:RefCounted=_adapter().create_domain_port(self,provider,domain)
	if port==null or not provider.bind_game_domain(self,port,_pump.get_parent(),false,fields[5]):
		_adapter().release_domain_port(self,domain);_control(1,["domain_refused",domain,fields[4]]);return
	_domains[domain]={"identity":key,"provider":provider,"port":port,"roles":{}}
	_domain_ready(provider,domain,fields[4])
func _domain_ready(provider:RefCounted,domain:int,nonce:String)->void:
	var response:Array=["domain_ready",domain,nonce]
	if provider.has_method("game_admission_data"):
		var proof:Variant=provider.game_admission_data(self)
		if not proof is PackedByteArray or proof.size()>128:_abort("Invalid installed domain admission proof");return
		response.append(proof)
	_control(1,response)
func _domain_response(peer:int,fields:Array)->void:
	if fields.size() not in [3,4] or not fields[1] is int or not fields[2] is String or not _domain_pending.get(peer,{}).has(fields[1]):_refuse(peer,"Invalid domain acknowledgement");return
	var domain:int=fields[1];var pending:Dictionary=_domain_pending[peer][domain]
	if fields[2]!=pending.nonce or Time.get_ticks_msec()>=pending.expires:_refuse(peer,"Stale domain acknowledgement");return
	_domain_pending[peer].erase(domain)
	if fields[0]=="domain_refused":last_error="Client needs the matching installed domain";changed.emit();return
	var provider:RefCounted=_domains[domain].provider;var result:Dictionary
	if provider.has_method("admit_game_participant"):
		if fields.size()!=4 or not fields[3] is PackedByteArray or fields[3].size()>128:_refuse(peer,"Invalid domain admission proof");return
		result=provider.admit_game_participant(self,peer,pending.resume,fields[3])
	else:
		if fields.size()!=3:_refuse(peer,"Unexpected domain admission proof");return
		result=provider.admit_game_actor(self,peer,pending.resume)
	if result.ok:_domains[domain].roles[peer]={"actor":result.actor,"read_only":result.get("read_only",false)}
	else:last_error=result.get("reason","Scoped role refused")
	changed.emit()
func domain_roles()->Array:
	var result:Array=[]
	for id:int in _domains:
		for peer:int in _domains[id].roles:result.append({"domain":id,"provider":_domains[id].identity,"principal":_peers.get(peer,{}).get("principal",0),"role":_domains[id].roles[peer].actor,"read_only":_domains[id].roles[peer].read_only})
	return result
func domain_choices()->PackedStringArray:return PackedStringArray(_domain_providers.keys())
## Domains may carry a bounded opaque admission proof. They own its meaning;
## the session still owns the physical peer, source catalog and connection.
func world_identity()->PackedByteArray:return _identity.session_world().sha256_buffer() if _identity!=null else PackedByteArray()
func connection_principal(peer:int)->int:return _peers[peer].principal if _server and _peers.get(peer,{}).get("state","")=="active" else 0
func authorize_private_source(provider:Object,identity:int,source_id:String,owner_entity:int)->bool:
	if not _server or mode!="hosting" or not _leases.has(identity) or not _sources.has(source_id):return false
	var bound:=false
	for domain:Dictionary in _domains.values():
		if domain.provider==provider:bound=true;break
	if not bound:return false
	var peer:int=_leases[identity].peer;var family:int=_sources[source_id].family
	if not _peers.has(peer) or family not in _peers[peer].families:return false
	var position:=Vector3.INF;var radius:=1.0
	for accepted:int in _peers[peer].families:
		var source:RefCounted=_by_id[accepted];var candidate:Vector3=source.interest_position(identity)
		if candidate.is_finite():position=candidate
		radius=maxf(radius,source.interest_radius)
	if not position.is_finite() or not _registry.set_interest(peer,position,radius):return false
	return _registry.set_private_interest(peer,family,owner_entity)
func _installed_sources()->Dictionary:
	var result:Dictionary={};var context:RefCounted=_context()
	if context!=null:
		for provider:Dictionary in context.packages.entries("replication.source"):
			if provider.value is Source:result[provider.value.identity]=provider.value
	return result
func _catalog_changed(_revision:int)->void:
	if _world_source!=null and not _stop_requested:
		var owners:Array=_context().packages.entries("world.replay")
		if owners.size()!=1 or owners[0].value!=_world_source:
			_abort("Active world replay owner removed; return to the saved checkpoint before starting a new session");return
	if mode not in ["hosting","joined"] or _stop_requested:return
	var available_domains:Dictionary={}
	for provider:Dictionary in _context().packages.entries("session.domain"):available_domains[provider.id]=provider.value
	for domain:int in _domains:
		if available_domains.get(_domains[domain].identity)!=_domains[domain].provider:
			_abort("Active world domain removed; return to the saved checkpoint before starting a new session");return
	var installed:=_installed_sources()
	for key:String in _sources.keys():
		if installed.get(key)!=_sources[key].source:_drop_source(key,true)
	for key:String in installed:
		if _sources.has(key):continue
		var source:RefCounted=installed[key]
		if source.required:_abort("Required simulation changes need a new session epoch");return
		if _server:
			if _sources.size()>=32 or _next_family>65535 or not source.begin(_world(),true):continue
			var family:=_next_family;_next_family+=1
			if not _registry.register_source(family,source.native_owner):source.stop();continue
			_sources[key]={"family":family,"source":source};_by_id[family]=source
			for identity:int in _leases:
				var row:Dictionary=_leases[identity]
				if row.state in ["active","retained"]:source.admit_actor(identity,row.entity,row.generation,identity==principal)
			for peer:int in _peers:
				if _peers[peer].state=="active":_offer(peer,key)
		else:_control(1,["source_query",key])
func _drop_source(key:String,notify:bool)->void:
	if not _sources.has(key):return
	var row:Dictionary=_sources[key]
	if row.source.required:_abort("Required simulation source removed");return
	_registry.unregister_source(row.family);_by_id.erase(row.family);_sources.erase(key);_external.erase(key)
	row.source.stop()
	if _server:
		for peer:int in _peers:
			_peers[peer].families.erase(row.family)
			if _offers.has(peer):_offers[peer].erase(row.family)
			if notify and _peers[peer].state=="active":_control(peer,["source_drop",row.family,key])
	elif notify:_control(1,["source_unsubscribe",row.family])
func _offer(peer:int,key:String)->void:
	if not _sources.has(key):return
	var row:Dictionary=_sources[key];var source:RefCounted=row.source
	if source.required or row.family in _peers[peer].families:return
	if not _offers.has(peer):_offers[peer]={}
	_offers[peer][row.family]=true
	_control(peer,["source_offer",row.family,key,Services.fingerprint([source.description(),source.policy(),Services.implementation(source)])])
func _accept_offer(fields:Array)->void:
	if mode!="joined" or fields.size()!=4 or not fields[1] is int or fields[1]<1 or fields[1]>65535 or not fields[2] is String or not fields[3] is String:_abort("Invalid optional source offer");return
	var family:int=fields[1];var key:String=fields[2]
	if _sources.has(key):return
	var installed:=_installed_sources()
	if not installed.has(key):return
	var source:RefCounted=installed[key]
	if source.required or not source.begin(_world(),false):return
	if fields[3]!=Services.fingerprint([source.description(),source.policy(),Services.implementation(source)]) or not _registry.register_source(family,source.native_owner):source.stop();return
	if not source.admit_actor(principal,entity,generation,true):_registry.unregister_source(family);source.stop();return
	_sources[key]={"family":family,"source":source};_by_id[family]=source;_control(1,["source_accept",family])
func _source_response(peer:int,fields:Array)->void:
	if _peers[peer].state!="active" or fields.size()!=2:_refuse(peer,"Invalid optional source response");return
	if fields[0]=="source_query":
		if not fields[1] is String:_refuse(peer,"Invalid optional source identity");return
		if _sources.has(fields[1]):
			var row:Dictionary=_sources[fields[1]]
			if row.source.required or row.family in _peers[peer].families:return
			var now:=Time.get_ticks_msec()
			if now<int(_peers[peer].get("catalog_after",0)):return
			_peers[peer].catalog_after=now+500
			# An unsubscribed client may have retired this numeric family. Roll the
			# optional binding generation, retaining the canonical native owner,
			# so delayed old packets can never target a reinstalled component.
			_roll_family(fields[1])
		return
	if not fields[1] is int or not _by_id.has(fields[1]):return
	var family:int=fields[1]
	if _by_id[family].required:_refuse(peer,"Required source cannot be unsubscribed");return
	if fields[0]=="source_unsubscribe":_peers[peer].families.erase(family);return
	if _offers.get(peer,{}).has(family):_offers[peer].erase(family);_peers[peer].families.append(family)
func _roll_family(key:String)->bool:
	if not _sources.has(key) or _sources[key].source.required or _next_family>65535:return false
	var row:Dictionary=_sources[key];var old:int=row.family
	_registry.unregister_source(old);_by_id.erase(old)
	for peer:int in _peers:
		_peers[peer].families.erase(old)
		if _offers.has(peer):_offers[peer].erase(old)
		if _peers[peer].state=="active":_control(peer,["source_drop",old,key])
	row.family=_next_family;_next_family+=1
	if not _registry.register_source(row.family,row.source.native_owner):_abort("Optional native baseline refused");return false
	_by_id[row.family]=row.source
	for peer:int in _peers:
		if _peers[peer].state=="active":_offer(peer,key)
	return true
func _watch_domain(domain:int)->void:
	var row:Dictionary=_domains[domain]
	if not row.provider.has_method("collision_view") or not row.provider.has_signal("collision_view_changed"):return
	var callback:Callable=_domain_view_changed.bind(domain)
	row.view_callback=callback;row.stamp="";row.provider.collision_view_changed.connect(callback)
	_domain_view_changed(domain)
func _domain_view_changed(domain:int)->void:
	if not _server or not _domains.has(domain):return
	var row:Dictionary=_domains[domain];var stamp:Dictionary=row.provider.collision_view()
	var digest:String=stamp.get("digest","")
	if digest==row.get("stamp",""):return
	if digest.length()!=64 or view>=0xffffffff:_abort("World geometry view unavailable; prepare a new session epoch");return
	if _world_journal!=null:
		var previous:int=row.get("journal_revision",0)
		var committed:Dictionary=_world_journal.publish([{"key":"domain/"+row.identity,"codec":"session.collision-view","version":1,"expected":previous,"revision":previous+1,"removed":false,"payload":digest.hex_decode()}])
		if not committed.ok:_abort("Committed domain history unavailable");return
		row.journal_revision=previous+1
	row.stamp=digest;_advance_view()
func _advance_view()->void:
	if view>=0xffffffff:_abort("Prepare a new session epoch before advancing more world views");return
	_terrain_through=-1
	_publication_waiting=false
	view+=1
	for source:Dictionary in _sources.values():
		if not source.source.establish_view(view):_abort("Native collision view transition refused");return
	# Terrain and collision domains share the journal. Either writer can
	# advance its cursor while the history sender is asleep.
	_wake_history()
	for peer:int in _peers:
		if _peers[peer].state in ["active","catching_up"]:_send_view(peer)
func _wake_history()->void:
	for row:Dictionary in _world_joins.values():
		if row.get("history")!=null:row.history.wake_source()
func _trace_host_view(peer:int,step:String,now:int)->void:
	var row:Dictionary=_peers[peer]
	var history:Variant=_world_joins.get(peer,{}).get("history")
	var state:Dictionary=history.status() if history!=null else {}
	var stage:="publication" if row.has("view_pending") else ("confirmation" if row.get("await_view",0)!=0 else "movement")
	if row.has("view_frames"):stage=row.view_frames[0][0]
	ActionLog.record("session.host_view",{"principal":row.principal,"view":view,"step":step,"stage":stage,
		"wait_ms":now-row.view_started,"cursor":state.get("cursor",-1),"target":state.get("current",-1),"inflight_bytes":state.get("inflight_bytes",0)})
func _guest_progress()->Dictionary:
	var join:Dictionary=_world_joins.get(1,{})
	var history:Variant=join.get("history")
	var received:int=history.status().get("cursor",-1) if history!=null else -1
	var status:Dictionary=_world_source.status() if _world_source!=null and _world_source.has_method("status") else {}
	var installed:int=status.get("cursor",-1)
	var stage:String=status.get("waiting","")
	if stage.is_empty():
		if not _view_received or installed<_world_view_cursor:stage="transfer"
		elif received<_world_view_cursor:stage="history_ack"
		else:stage="confirmation" if _domains_ready() else "domain"
	return {"history":received,"scene":installed,"stage":stage,"status":status}
func _trace_guest_view()->void:
	var join:Dictionary=_world_joins.get(1,{})
	var state:=_guest_progress()
	var received:int=state.history
	var installed:int=state.scene
	var stage:String=state.stage
	var status:Dictionary=state.status
	ActionLog.record("session.guest_view",{"view":_view_version,"complete":_view_received,"target":_world_view_cursor,
		"history":received,"scene":installed,"stage":stage,
		"terrain_pending":status.get("terrain_pending",false),"collision_ready":status.get("collision_ready")})
	if join.get("wait_reports",false) and _view_received and received>=0 and installed>=0 and stage in VIEW_WAITS:
		_control(1,["view_wait",_view_version,stage,received,installed])
func _send_view(peer:int)->void:
	var recipient:Dictionary=_peers[peer]
	# A newer begin replaces any unfinished version on the receiver too.
	recipient.erase("view_frames")
	recipient.view_pending=true
	if _world_journal!=null and not recipient.has("view_started"):
		recipient.view_started=Time.get_ticks_msec()
		recipient.view_report=recipient.view_started+5000
	if _world_journal!=null and (_world_source==null or not _world_source.quiesce()):
		# Keep one latest-view marker in the existing bounded peer row. Never
		# open a client fence which cannot yet carry its committed-world cursor.
		return
	var fences:Array=[]
	for domain:int in _domains:
		var row:Dictionary=_domains[domain]
		if not str(row.get("stamp","")).is_empty():fences.append(domain)
	var frames:Array=[["view_begin",view,fences.size()]]
	if _world_journal!=null:
		frames.append(["view_world",view,int(_world_journal.state().sequence)])
	for domain:int in fences:
		var row:Dictionary=_domains[domain]
		frames.append(["view_domain",view,domain,row.stamp])
		# Seeing committed world geometry grants a read-only domain view, never
		# an editor/writer capability. The provider owns its separate role policy.
		if not row.roles.has(peer) and not _domain_pending.get(peer,{}).has(domain):
			var reader:=grant_domain(recipient.principal,row.identity,-1)
			if reader.get("retry",false):return
	frames.append(["view_end",view])
	recipient.view_frames=frames
	_drain_view(peer,recipient)
func _drain_view(peer:int,recipient:Dictionary)->void:
	# Reliable delivery starts only after enqueue succeeds. Keep at most one
	# remaining suffix per peer (begin, cursor, up to 32 domains, end).
	var frames:Array=recipient.view_frames
	while not frames.is_empty():
		if not _control(peer,frames[0]):return
		frames.pop_front()
	recipient.erase("view_frames")
	recipient.erase("view_pending")
	recipient.await_view=view
func _flush_views()->void:
	if not _server or (_world_source!=null and not _world_source.quiesce()):return
	_placement_fenced=false
	if _publication_waiting:
		if _terrain_in_transit():return
		_publication_waiting=false
		_advance_view()
		return
	for peer:int in _peers:
		var row:Dictionary=_peers[peer]
		if not row.get("view_pending",false) or row.state not in ["active","catching_up"]:continue
		if row.has("view_frames"):_drain_view(peer,row)
		else:_send_view(peer)
func _domains_ready()->bool:
	for domain:int in _view_catalog:
		if not _domains.has(domain):return false
		var provider:RefCounted=_domains[domain].provider
		if not provider.has_method("collision_view") or provider.collision_view().get("digest","")!=_view_catalog[domain]:return false
	return true
func _check_view()->void:
	if _resync_pending:
		_resync_pending=not _control(1,["resync",view])
		return
	if not _view_received or _view_count>=0 or mode not in ["joined","catching_up"]:return
	if not _public_metadata.is_empty():
		if _world_view_cursor<0 or _world_source==null or not _world_source.quiesce() or _world_source.cursor()<_world_view_cursor or not _world_joins.has(1) or _world_joins[1].get("history")==null:return
		if int(_world_joins[1].history.status().get("cursor",-1))<_world_view_cursor:return
	if not _domains_ready():return
	if not _control(1,["view_ready",view]):return
	if view>=_location_view:_location_view=0
	_view_ready=true;changed.emit()
class Presentation extends Node:
	var owner_ref:WeakRef
	func _process(_delta:float)->void:
		var service:RefCounted=owner_ref.get_ref()
		if service==null:queue_free()
		else:service.present()
