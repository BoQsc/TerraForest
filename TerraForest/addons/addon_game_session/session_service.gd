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
signal changed
signal connection_failed(reason:String)
var mode:="idle"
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
var _offers:Dictionary={}
var _view_ready:=true
var _view_catalog:Dictionary={}
var _view_count:=-1
var _view_version:=0
var _last_frame:=-1
var _deadline:=0
var _stats:Dictionary={"steps":0,"received":0,"rejected":0,"sent_states":0,"applied_states":0,"refused_states":0,"stream_max_us":0,"stream_last_us":0,"source_last_us":0,"coordination_last_us":0,"present_last_us":0,"present_max_us":0,"resyncs":0}

func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled:return false
	_scope=weakref(context)
	return context.provide("game.session",context.package_id,self)
func activate()->bool:return _scope!=null
func title()->String:return "Game session"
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
	last_error=reason;connection_failed.emit(reason);changed.emit();return {"ok":false,"reason":reason}
func _begin(server:bool,parent:Node,capacity:int,address:String)->Dictionary:
	if mode=="idle":last_error="";_stop_requested=false
	var context:RefCounted=_context()
	if mode!="idle" or context==null or context.scene==null or not is_instance_valid(parent) or not parent.is_inside_tree():return _fail("Session owner unavailable or already active")
	var scene:Node=context.scene
	if scene.loading_active or scene.shutdown_requested or not scene.startup_complete or not scene.terrain.world_ready or scene.terrain.pending_edit:return _fail("Finish world preparation and edits first")
	var candidates:Array=[]
	for provider:Dictionary in context.packages.entries("transport.adapter"):
		if provider.value is RefCounted and provider.value.has_method("acquire_session"):candidates.append(provider.value)
	if candidates.size()!=1:return _fail("Exactly one session-capable transport is required")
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
	var descriptor:Dictionary=Services.prepare_identity(scene,sources,[self,candidates[0]])
	if not descriptor.ok:
		for source:RefCounted in sources:source.stop()
		return _fail(descriptor.reason)
	_commands=Dispatch.new();var adapter:RefCounted=candidates[0]
	if not adapter.acquire_session(self,_commands,capacity,128*1024,address):
		for source:RefCounted in sources:source.stop()
		_commands.close();_commands=null;return _fail("Close the existing transport owner before starting a game session")
	_scene=weakref(scene);_clock=weakref(context);_transport=weakref(adapter);_identity=descriptor.identity;_capacity=capacity;_server=server
	_view_ready=server;_view_catalog.clear();_view_count=-1;_view_version=view
	_registry=ClassDB.instantiate("NativeReplicationRegistry")
	for provider:Dictionary in context.packages.entries("session.domain"):
		if provider.value is RefCounted and provider.value.has_method("bind_game_domain") and provider.value.has_method("end_game_domain") and provider.value.has_method("admit_game_actor"):_domain_providers[provider.id]=provider.value
	for source:RefCounted in sources:
		_sources[source.identity]={"family":_next_family,"source":source};_by_id[_next_family]=source
		if server and not _registry.register_source(_next_family,source.native_owner):stop();return _fail("Native source registration refused")
		_next_family+=1
	adapter.session_packet.connect(_packet);adapter.admitted.connect(_admitted);adapter.peer_left.connect(_peer_left);adapter.stopped.connect(_stopped)
	context.physics_tick.connect(_physics)
	context.packages.changed.connect(_catalog_changed)
	_pump=Presentation.new();_pump.owner_ref=weakref(self);parent.add_child(_pump)
	_last_frame=-1;_tick=0;_deadline=Time.get_ticks_msec()+ADMISSION_MSEC
	return {"ok":true}
func host(parent:Node,port:int,capacity:int=8,address:String="127.0.0.1")->Dictionary:
	var begun:=_begin(true,parent,capacity,address)
	if not begun.ok:return begun
	if not _adapter().start_server(parent,port):stop();return _fail("Listening socket could not start")
	mode="hosting"
	var scene:Node=_world()
	if "player" in scene and scene.player is CharacterBody3D:
		principal=1;entity=1;generation=1;_slots[1]=1
		_leases[1]={"entity":1,"generation":1,"peer":0,"state":"active","expires":0}
		if not _admit_sources(1,1,1,true,false):stop();return _fail("Local player binding unavailable")
	changed.emit();return {"ok":true,"epoch":_adapter().epoch,"capacity":capacity}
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
func grant_player(resume_principal:int=0)->Dictionary:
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
	var lifetime:int=LEASE_MSEC if resume else INVITATION_MSEC
	_leases[identity]={"entity":slot,"generation":spawn,"peer":0,"state":"reserved","expires":Time.get_ticks_msec()+lifetime,"resume":resume}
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
func _control(peer:int,value:Array)->bool:
	var adapter:RefCounted=_adapter()
	if adapter==null:return false
	var constants:Dictionary=adapter.session_constants();var bytes:=Wire.encode_value(value)
	return not bytes.is_empty() and adapter.send_session(peer,constants.SESSION,constants.CONTROL,0,0,bytes)
func _admitted(peer:int,identity:int,_request:int)->void:
	if not _server:principal=identity;return
	if not _leases.has(identity) or _leases[identity].state!="reserved":_adapter().disconnect_session_peer(self,peer);return
	var lease:Dictionary=_leases[identity];lease.peer=peer;lease.state="admitting"
	var nonce:=Crypto.new().generate_random_bytes(16).hex_encode()
	_peers[peer]={"principal":identity,"state":"admitting","nonce":nonce,"families":[],"expires":Time.get_ticks_msec()+ADMISSION_MSEC}
	_control(peer,["welcome",_identity.descriptor(),identity,lease.entity,lease.generation,nonce,_sources.size()])
	for row:Dictionary in _sources.values():
		var source:RefCounted=row.source
		_control(peer,["source",row.family,source.identity,Services.fingerprint([source.description(),source.policy(),Services.implementation(source)]),source.required])
	_control(peer,["catalog_end",nonce])

func _abort(reason:String)->void:
	last_error=reason;_stop_requested=true;connection_failed.emit(reason)
	# A receive callback may be inside the transport's polling guard.
	stop.call_deferred()
func _refuse(peer:int,reason:String)->void:
	_stats.rejected+=1
	if _server:_adapter().disconnect_session_peer(self,peer)
	else:_abort(reason)
func _packet(peer:int,packet:Dictionary)->void:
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
	if not _by_id.has(packet.domain):return # Optional retired family, never recreate it.
	var source:RefCounted=_by_id[packet.domain]
	if _server:
		if not _peers.has(peer) or _peers[peer].state!="active" or not packet.domain in _peers[peer].families or packet.kind!=constants.INTENT or packet.lane!=constants.INPUT or packet.body.is_empty() or packet.body.size()>source.input_limit:_refuse(peer,"Unauthorized input");return
		# The source binds this principal to its canonical entity/generation. The
		# client never supplies a body transform, dt or another player's handle.
		if not source.accept_intent(_peers[peer].principal,packet.body):_stats.rejected+=1
	else:
		if mode!="joined" or packet.kind!=constants.STATE or packet.lane!=constants.MOTION:return
		if source.world_view_required and not _view_ready:return
		if _registry.receive(packet.domain,packet.body,packet.sequence):
			_stats.applied_states+=1;source.received();_control(1,["ack",packet.domain,_registry.receipt(packet.domain,packet.body)])
		else:
			_stats.refused_states+=1
			if source.resync_required():
				_view_ready=false;_stats.resyncs+=1
				if not _control(1,["resync",view]):_abort("Fresh native baseline could not be requested")
func _server_control(peer:int,fields:Array)->void:
	if not _peers.has(peer):return
	var row:Dictionary=_peers[peer]
	if fields[0]=="resync":
		if row.state!="active" or fields.size()!=2 or not fields[1] is int:_refuse(peer,"Invalid resynchronization request");return
		if fields[1]!=view:_send_view(peer);return
		var now:=Time.get_ticks_msec()
		if now-int(row.get("last_resync",-2000))<2000:_refuse(peer,"Repeated baseline requests exceed the session bound");return
		row.last_resync=now;_stats.resyncs+=1;_advance_view();return
	if fields[0] in ["source_accept","source_unsubscribe","source_query"]:
		_source_response(peer,fields);return
	if fields[0]=="view_ready":
		if fields.size()==2 and fields[1]==view and row.state=="active":row.await_view=0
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
	var lease:Dictionary=_leases[row.principal]
	if not _admit_sources(row.principal,lease.entity,lease.generation,false,lease.get("resume",false)):_refuse(peer,"Player source unavailable");return
	row.state="active";row.families=accepted;lease.state="active";lease.expires=0
	_control(peer,["active",row.nonce]);_send_view(peer);changed.emit()
func _client_control(fields:Array)->void:
	match fields[0]:
		"view_begin":
			if mode!="joined" or fields.size()!=3 or not fields[1] is int or fields[1]<view or fields[1]>0xffffffff or not fields[2] is int or fields[2]<0 or fields[2]>32:_abort("Invalid world view fence");return
			_view_ready=false;_view_version=fields[1];_view_count=fields[2];_view_catalog.clear()
		"view_domain":
			if _view_count<0 or fields.size()!=4 or fields[1]!=_view_version or not fields[2] is int or _view_catalog.has(fields[2]) or not fields[3] is String or fields[3].length()!=64 or _view_catalog.size()>=_view_count:_abort("Invalid world domain fence");return
			_view_catalog[fields[2]]=fields[3]
		"view_end":
			if _view_count<0 or fields.size()!=2 or fields[1]!=_view_version or _view_catalog.size()!=_view_count:_abort("Incomplete world view fence");return
			view=_view_version;_view_count=-1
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
			if not _admit_sources(principal,entity,generation,true,false):_abort("Local prediction owner unavailable");return
			mode="ready";_control(1,["ready",_nonce,accepted])
		"active":
			if mode!="ready" or fields.size()!=2 or fields[1]!=_nonce:_abort("Invalid active fence");return
			mode="joined";changed.emit()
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
func _physics(frame:int,_delta:float)->void:
	if _busy or frame==_last_frame or mode=="idle":return
	_last_frame=frame;_busy=true
	var start:=Time.get_ticks_usec();var source_us:=0;var adapter:RefCounted=_adapter()
	if adapter!=null:adapter.poll()
	if adapter!=null and adapter.connected():
		_expire()
		if not _server and not _view_ready and _view_count<0:_check_view()
		if not _stop_requested and (_server or mode=="joined"):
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
			if _server and _tick%3==0:_publish()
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
		return
	for peer:int in _peers.keys():
		if _peers[peer].state!="active" and now>=_peers[peer].expires:_adapter().disconnect_session_peer(self,peer)
	for identity:int in _leases.keys():
		var row:Dictionary=_leases[identity]
		if row.state=="active" or now<row.expires:continue
		_adapter().revoke_session_grant(self,identity)
		for source:Dictionary in _sources.values():source.source.retire_actor(identity,row.entity,row.generation)
		_commands.retire_actor(identity)
		_leases.erase(identity);changed.emit()
func _peer_left(peer:int)->void:
	if not _server or not _peers.has(peer):return
	var identity:int=_peers[peer].principal;_peers.erase(peer)
	if _registry!=null:_registry.remove_peer(peer)
	_domain_pending.erase(peer)
	_offers.erase(peer)
	for domain:Dictionary in _domains.values():domain.roles.erase(peer)
	if _leases.has(identity):
		var row:Dictionary=_leases[identity];row.peer=0;row.state="retained";row.expires=Time.get_ticks_msec()+LEASE_MSEC
		for source:Dictionary in _sources.values():source.source.suspend_actor(identity)
	changed.emit()
func _stopped(reason:String)->void:
	if mode!="idle":_abort("Transport "+reason)
func present()->void:
	if mode=="idle":return
	var start:=Time.get_ticks_usec()
	if _adapter()!=null:_adapter().poll()
	if _stop_requested:stop();return
	_expire()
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
func stop()->bool:
	var adapter:RefCounted=_adapter()
	if not quiesce():return false
	var scene:Node=_world()
	var return_view:bool=not _server and is_instance_valid(scene) and scene.get_meta("session_view",false) and not scene.shutdown_requested
	if return_view:scene.shutdown_requested=true
	mode="idle"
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
	_sources.clear();_by_id.clear();_peers.clear();_leases.clear();_slots.clear();_external.clear();_input_frame.clear();_catalog.clear()
	_offers.clear()
	principal=0;entity=0;generation=0;view=1;_next_family=1;_next_principal=1000;_nonce="";_server=false;_view_ready=true;_view_count=-1;_view_catalog.clear()
	if return_view:
		var loader:Node=scene.get_tree().root.get_node_or_null("WorldSession")
		if loader!=null:loader.return_from_session_view.call_deferred(scene)
	changed.emit();return true

## Explicit principal-to-domain role grant. The domain owns its codec, command
## allowlist and saved roles; this router never recognizes building operations.
func grant_domain(identity:int,provider_id:String,resume_role:int=0)->Dictionary:
	if not _server or mode!="hosting" or not _leases.has(identity) or _leases[identity].state!="active" or not _domain_providers.has(provider_id):return _fail("Active player and installed domain required")
	var peer:int=_leases[identity].peer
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
	if not _control(peer,["domain_open",domain,provider_id,signature,nonce,resume_role]):_domain_pending[peer].erase(domain);return _fail("Domain grant could not be queued")
	# Watching existing geometry can advance the view and automatically grant
	# readers. Reserve/queue this explicit grant first so that callback cannot
	# recursively replace its role or make a successful request report failure.
	if not _domains[domain].has("view_callback"):_watch_domain(domain)
	return {"ok":true,"pending":true,"domain":domain}
func _open_client_domain(fields:Array)->void:
	if mode!="joined" or fields.size()!=6 or not fields[1] is int or fields[1]<1 or fields[1]>65535 or not fields[2] is String or not fields[3] is String or not fields[4] is String or fields[4].length()!=32 or not fields[5] is int or fields[5]<-1:_abort("Invalid scoped domain grant");return
	var domain:int=fields[1];var key:String=fields[2]
	if _domains.has(domain):
		var current:Dictionary=_domains[domain]
		if current.identity!=key or not current.provider.has_method("prepare_game_admission") or not current.provider.prepare_game_admission(self,1,fields[5]):_control(1,["domain_refused",domain,fields[4]]);return
		_control(1,["domain_ready",domain,fields[4]]);return
	if not _domain_providers.has(key) or fields[3]!=Services.fingerprint(Services.implementation(_domain_providers[key])):
		_control(1,["domain_refused",domain,fields[4]])
		if _view_catalog.has(domain):_abort("Install the matching world domain: "+key)
		return
	var provider:RefCounted=_domain_providers[key];var port:RefCounted=_adapter().create_domain_port(self,provider,domain)
	if port==null or not provider.bind_game_domain(self,port,_pump.get_parent(),false,fields[5]):
		_adapter().release_domain_port(self,domain);_control(1,["domain_refused",domain,fields[4]]);return
	_domains[domain]={"identity":key,"provider":provider,"port":port,"roles":{}}
	_control(1,["domain_ready",domain,fields[4]])
func _domain_response(peer:int,fields:Array)->void:
	if fields.size()!=3 or not fields[1] is int or not fields[2] is String or not _domain_pending.get(peer,{}).has(fields[1]):_refuse(peer,"Invalid domain acknowledgement");return
	var domain:int=fields[1];var pending:Dictionary=_domain_pending[peer][domain]
	if fields[2]!=pending.nonce or Time.get_ticks_msec()>=pending.expires:_refuse(peer,"Stale domain acknowledgement");return
	_domain_pending[peer].erase(domain)
	if fields[0]=="domain_refused":last_error="Client needs the matching installed domain";changed.emit();return
	var result:Dictionary=_domains[domain].provider.admit_game_actor(self,peer,pending.resume)
	if result.ok:_domains[domain].roles[peer]={"actor":result.actor,"read_only":result.get("read_only",false)}
	else:last_error=result.get("reason","Scoped role refused")
	changed.emit()
func domain_roles()->Array:
	var result:Array=[]
	for id:int in _domains:
		for peer:int in _domains[id].roles:result.append({"domain":id,"provider":_domains[id].identity,"principal":_peers.get(peer,{}).get("principal",0),"role":_domains[id].roles[peer].actor,"read_only":_domains[id].roles[peer].read_only})
	return result
func domain_choices()->PackedStringArray:return PackedStringArray(_domain_providers.keys())
func _installed_sources()->Dictionary:
	var result:Dictionary={};var context:RefCounted=_context()
	if context!=null:
		for provider:Dictionary in context.packages.entries("replication.source"):
			if provider.value is Source:result[provider.value.identity]=provider.value
	return result
func _catalog_changed(_revision:int)->void:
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
	row.stamp=digest;_advance_view()
func _advance_view()->void:
	if view>=0xffffffff:_abort("Prepare a new session epoch before advancing more world views");return
	view+=1
	for source:Dictionary in _sources.values():
		if not source.source.establish_view(view):_abort("Native collision view transition refused");return
	for peer:int in _peers:
		if _peers[peer].state=="active":_send_view(peer)
func _send_view(peer:int)->void:
	var fences:Array=[]
	for domain:int in _domains:
		var row:Dictionary=_domains[domain]
		if not str(row.get("stamp","")).is_empty():fences.append(domain)
	_peers[peer].await_view=view
	_control(peer,["view_begin",view,fences.size()])
	for domain:int in fences:
		var row:Dictionary=_domains[domain]
		_control(peer,["view_domain",view,domain,row.stamp])
		# Seeing committed world geometry grants a read-only domain view, never
		# an editor/writer capability. The provider owns its separate role policy.
		if not row.roles.has(peer) and not _domain_pending.get(peer,{}).has(domain):grant_domain(_peers[peer].principal,row.identity,-1)
	_control(peer,["view_end",view])
func _check_view()->void:
	for domain:int in _view_catalog:
		if not _domains.has(domain):return
		var provider:RefCounted=_domains[domain].provider
		if not provider.has_method("collision_view") or provider.collision_view().get("digest","")!=_view_catalog[domain]:return
	_view_ready=true;_control(1,["view_ready",view]);changed.emit()
class Presentation extends Node:
	var owner_ref:WeakRef
	func _process(_delta:float)->void:
		var service:RefCounted=owner_ref.get_ref()
		if service==null:queue_free()
		else:service.present()
