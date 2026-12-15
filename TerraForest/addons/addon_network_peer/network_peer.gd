# SPDX-License-Identifier: 0BSD
extends RefCounted
## Optional ENet transport. Activation alone opens no sockets and polls nothing.
## The host grants identities; actual callable registration remains in the domain.
const Wire=preload("wire.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const DocumentPanel=preload("document_panel.gd")
const MAX_PEERS:=2
const MAX_POLL_PACKETS:=32
const MAX_POLL_USEC:=2000
const TIMEOUT_MSEC:=5000
const BANDWIDTH:=128*1024
const RETRY_MSEC:=250
const MAX_RETRIES:=2
signal admitted(peer:int,actor:int,last_request:int)
signal disconnected(actor:int)
signal receipt(request_id:int,result:Dictionary)
signal command_applied(peer:int,request:Command,result:Dictionary)
signal stopped(reason:String)
signal document_packet(peer:int,packet:Dictionary)
signal peer_left(peer:int)
signal polled
signal session_packet(peer:int,packet:Dictionary)
var epoch:=0
var actor:=0
var last_request:=0
var _active:=false
var _polling:=false
var _server:=false
var _dispatcher:WeakRef
var _document_owner:WeakRef
var _socket:ENetMultiplayerPeer
var _pump:Node
var _grants:Dictionary={}
var _peers:Dictionary={}
var _connecting:Dictionary={}
var _token:=""
var _hello_sent:=false
var _lost:=false
var _deadline:=0
var _pending:=PackedByteArray()
var _pending_id:=0
var _pending_sent:=0
var _retries:=0
var _publication:Dictionary={}
var _session_owner:WeakRef
var _session_previous_dispatcher:WeakRef
var _session_codec:RefCounted
var _session_constants:Dictionary={}
var _session_capacity:=MAX_PEERS
var _session_bandwidth:=BANDWIDTH
var _session_channels:=1
var _session_address:="127.0.0.1"
var _session_last_frame:=-1
var _domain_parent:WeakRef
var _domain_owner:WeakRef
var _domain_id:=0
var _domain_open:=false
var _raw_stream:=false
var _domain_ports:Dictionary={}
var _domain_used:=PackedByteArray()
var _stats:Dictionary={"received_bytes":0,"sent_bytes":0,"received_packets":0,"poll_max_usec":0,"engine_poll_max_usec":0,"dispatch_max_usec":0}

func prepare(context:RefCounted)->bool:
	if context.world!=null:_dispatcher=weakref(context.world.commands)
	return context.provide("transport.adapter",context.package_id,self)
func activate()->bool:_active=true;return true
## One composite replication owner per transport. A stopped connection keeps
## its lease until its receiver disconnects, preventing duplicate receivers.
func acquire_document(owner:Object)->bool:
	if not is_instance_valid(owner):return false
	if _session_owner!=null:return false
	var current:Object=_document_owner.get_ref() if _document_owner!=null else null
	if current!=null and current!=owner:return false
	_document_owner=weakref(owner);return true
func release_document(owner:Object)->bool:
	if _document_owner==null or _document_owner.get_ref()!=owner:return false
	_document_owner=null;return true
func current_dispatcher()->Dispatch:
	return _dispatcher.get_ref() if _dispatcher!=null else null
func attach(dispatcher:Dispatch)->bool:
	if not _active or _is_open() or dispatcher==null:return false
	_dispatcher=weakref(dispatcher);return true
func quiesce()->bool:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if _polling or (dispatch!=null and not dispatch.authority_idle()):return false
	for reference:WeakRef in _domain_ports.values():
		var port:RefCounted=reference.get_ref()
		if port!=null and not port.quiesce():return false
	return true
func deactivate()->void:
	if not quiesce():return
	_close("deactivated");_active=false;_dispatcher=null

## The grant is one-use and scoped to this server epoch. Reconnect requires a
## fresh explicit host grant with resume=true; a client cannot pick an actor.
func grant(identity:int,resume:bool=false)->String:
	if _domain_parent!=null or not _server or _socket==null or identity<=0 or _grants.size()+_peers.size()>=_session_capacity:return ""
	for value:Dictionary in _grants.values():
		if value.actor==identity:return ""
	for value:Dictionary in _peers.values():
		if value.actor==identity:return ""
	var token:=Crypto.new().generate_random_bytes(32).hex_encode()
	_grants[token]={"actor":identity,"resume":resume};return token

func start_server(parent:Node,port:int)->bool:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if not _can_start(parent,port) or dispatch==null or not dispatch.authority_idle():return false
	if _domain_parent!=null:
		var transport:RefCounted=_domain_parent.get_ref()
		if transport==null or not transport.authority():return false
		_server=true;epoch=transport.epoch;_domain_open=true;return true
	var socket:=ENetMultiplayerPeer.new();socket.set_bind_ip(_session_address)
	if socket.create_server(port,_session_capacity,_session_channels,_session_bandwidth,_session_bandwidth)!=OK:return false
	# Reassert the intended limits before accepting peers. Godot ed1daf0bf's
	# create_server forwards its channel count as incoming bandwidth, starving
	# unreliable input. Keep both ENet and native scheduling budgets enabled.
	socket.host.bandwidth_limit(_session_bandwidth,_session_bandwidth)
	_server=true;epoch=Crypto.new().generate_random_bytes(8).decode_s64(0)&0x7fffffffffffffff
	if epoch==0:epoch=1
	_begin(parent,socket);return true

func start_client(parent:Node,port:int,token:String,listed:bool=false)->bool:
	if not _can_start(parent,port) or not _valid_token(token):return false
	if listed and _session_owner==null:return false
	if _domain_parent!=null:
		var transport:RefCounted=_domain_parent.get_ref()
		if transport==null or transport.authority() or not transport.connected():return false
		_server=false;epoch=transport.epoch;actor=0;last_request=0;_domain_open=true;_deadline=Time.get_ticks_msec()+TIMEOUT_MSEC;return true
	var socket:=ENetMultiplayerPeer.new()
	if socket.create_client(_session_address,port,_session_channels,_session_bandwidth,_session_bandwidth)!=OK:return false
	_server=false;epoch=0;actor=0;last_request=0;_hello_sent=false
	_token="listed/"+token if listed else token
	_deadline=Time.get_ticks_msec()+TIMEOUT_MSEC
	_begin(parent,socket);return true

func _can_start(parent:Node,port:int)->bool:
	if not _active or _is_open() or not is_instance_valid(parent) or not parent.is_inside_tree() or port<1024 or port>65535:return false
	if _domain_parent!=null:
		var transport:RefCounted=_domain_parent.get_ref()
		return transport!=null and transport.connected() and transport._owns_domain(self,_domain_id)
	return true
static func _valid_token(token:String)->bool:
	if token.length()!=64:return false
	for character:String in token:
		if character not in "0123456789abcdef":return false
	return true
func _begin(parent:Node,socket:ENetMultiplayerPeer)->void:
	_socket=socket;_lost=false;_socket.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_socket.peer_connected.connect(_connected);_socket.peer_disconnected.connect(_disconnected)
	_pump=Pump.new();_pump.adapter=weakref(self);parent.add_child(_pump)
func _connected(peer:int)->void:
	if _server:_connecting[peer]=Time.get_ticks_msec()+TIMEOUT_MSEC
func _disconnected(peer:int)->void:
	if _server:_drop(peer,false)
	else:_lost=true

## Capture expected_epoch when the caller creates the intent, and retain it with
## that command for retry. A fresh authority must never rewrap an older intent.
func submit(request:Command,expected_epoch:int)->bool:
	if _server or not _active or not _is_open() or epoch==0 or actor==0 or expected_epoch!=epoch:return false
	var bytes:=Wire.encode_command(request,epoch)
	if bytes.is_empty() or (not _pending.is_empty() and _pending!=bytes):return false
	var now:=Time.get_ticks_msec()
	if not _pending.is_empty() and (_retries>=MAX_RETRIES or now-_pending_sent<RETRY_MSEC):return false
	# No application queue. The original immutable request is retained for retry.
	if not _send(1,bytes):return false
	if _pending.is_empty():_deadline=now+TIMEOUT_MSEC;_retries=0
	else:_retries+=1
	_pending=bytes;_pending_id=request.request_id;_pending_sent=now;return true

func stats()->Dictionary:return _stats.duplicate()
func active_commit()->Dictionary:return _publication.duplicate(true)
## Optional client view; opening it never starts a socket or another document.
func create_document_panel(replica:RefCounted,document:RefCounted)->Control:
	return DocumentPanel.new(self,replica,document) if _active and replica!=null and document!=null else null
func authority()->bool:return _server
func send_document(peer:int,kind:int,sequence:int,body:PackedByteArray)->bool:
	if not _is_open() or epoch<=0:return false
	if _server:
		if not _peers.has(peer) or kind not in [Wire.Kind.CHANGE,Wire.Kind.SNAPSHOT_BEGIN,Wire.Kind.SNAPSHOT_CHUNK,Wire.Kind.SNAPSHOT_END]:return false
	elif peer!=1 or actor<=0 or kind not in [Wire.Kind.RESYNC,Wire.Kind.SNAPSHOT_ACK]:return false
	return _send(peer,Wire.frame(kind,epoch,sequence,body))
func connected()->bool:return _is_open() and (_server or actor>0 or _raw_stream)
func pending_request()->int:return _pending_id
func stop()->bool:
	if not quiesce():return false
	_close("stopped")
	if _domain_parent!=null:
		var parent:RefCounted=_domain_parent.get_ref()
		if parent!=null and parent._owns_domain(self,_domain_id):parent._domain_ports.erase(_domain_id)
	return true

func poll()->void:
	if _domain_parent!=null:return # The sole physical owner feeds this port.
	if _polling or _socket==null:return
	if _session_owner!=null:
		if _session_owner.get_ref()==null:_close("session_owner_gone");return
		var frame:=Engine.get_physics_frames()
		if _session_last_frame==frame:return
		_session_last_frame=frame
	_polling=true
	var started:=Time.get_ticks_usec()
	_socket.poll()
	_stats.engine_poll_max_usec=maxi(_stats.engine_poll_max_usec,Time.get_ticks_usec()-started)
	if _lost:_close("disconnected")
	if _socket!=null and not _server and not _hello_sent and _socket.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED:
		_hello_sent=_send(1,Wire.frame(Wire.Kind.HELLO,0,0,Wire.encode_value(_token)))
		if _hello_sent:_token=""
	var count:=0
	while _socket!=null and _socket.get_available_packet_count()>0 and count<MAX_POLL_PACKETS and Time.get_ticks_usec()-started<MAX_POLL_USEC:
		var peer:=_socket.get_packet_peer()
		# These getters describe the next packet, before get_packet consumes it.
		var channel:int=_socket.get_packet_channel() if _session_codec!=null else 0
		var mode:int=_socket.get_packet_mode() if _session_codec!=null else MultiplayerPeer.TRANSFER_MODE_RELIABLE
		var bytes:=_socket.get_packet();count+=1
		_stats.received_bytes+=bytes.size();_stats.received_packets+=1
		if _session_codec!=null:
			var session:Dictionary=_session_codec.unframe(bytes)
			if session.ok:
				_receive_session(peer,session,channel,mode);continue
		var packet:=Wire.unframe(bytes)
		if not packet.ok:_reject(peer);continue
		if _server:_receive_server(peer,packet)
		else:_receive_client(peer,packet)
	if _socket!=null:
		var now:=Time.get_ticks_msec()
		if _server:
			for peer:int in _connecting.keys():
				if now>=_connecting[peer]:_reject(peer)
		elif (actor==0 or not _pending.is_empty()) and now>=_deadline:_close("timeout")
	if _socket!=null:
		polled.emit()
		for reference:WeakRef in _domain_ports.values():
			var port:RefCounted=reference.get_ref()
			if port!=null:port._domain_tick()
		_flush_session()
	_stats.poll_max_usec=maxi(_stats.poll_max_usec,Time.get_ticks_usec()-started)
	_polling=false

func _receive_server(peer:int,packet:Dictionary)->void:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if dispatch==null:_reject(peer);return
	if not _peers.has(peer):
		if not _connecting.has(peer) or packet.kind!=Wire.Kind.HELLO or packet.epoch!=0 or packet.sequence!=0:_reject(peer);return
		var value:=Wire.decode_value(packet.body)
		if not value.ok or not value.value is String:_reject(peer);return
		var token:String=value.value
		# A listing ID is public and is never itself a grant. Only the leased
		# session owner can authorize a fresh principal for this connection.
		if token.begins_with("listed/") and _session_owner!=null:
			var owner:Object=_session_owner.get_ref()
			if owner==null or not owner.has_method("grant_listed_player"):_reject(peer);return
			token=owner.grant_listed_player(token.trim_prefix("listed/"))
		elif not _grants.has(token) and _session_owner!=null:
			var owner:Object=_session_owner.get_ref()
			if owner!=null and owner.has_method("grant_returning_player"):token=owner.grant_returning_player(token)
		if not _grants.has(token):_reject(peer);return
		var permission:Dictionary=_grants[token];var session:=RefCounted.new()
		var accepted:bool=dispatch.resume_actor(session,permission.actor) if permission.resume else dispatch.bind_actor(session,permission.actor)
		if not accepted:_reject(peer);return
		_grants.erase(token);_connecting.erase(peer)
		_peers[peer]={"actor":permission.actor,"session":session}
		var last:int=dispatch.last_request(session)
		if not _send(peer,Wire.frame(Wire.Kind.ACCEPT,epoch,0,Wire.encode_value([permission.actor,last]))):_reject(peer);return
		admitted.emit(peer,permission.actor,last);return
	if packet.epoch!=epoch:_reject(peer);return
	# A logical port carries admission and snapshots on independent reliable
	# channels. Wait for the accepted role to reach the client before publishing
	# bulk data; reliable ordering only applies within one channel.
	if _domain_parent!=null and _peers[peer].has("admission"):
		var value:=Wire.decode_value(packet.body)
		var expected:Array=[_peers[peer].actor,dispatch.last_request(_peers[peer].session)]
		if packet.kind!=Wire.Kind.ACCEPT or packet.sequence!=0 or not value.ok or value.value!=expected:_reject(peer);return
		_peers[peer].erase("admission")
		admitted.emit(peer,expected[0],expected[1]);return
	if packet.kind in [Wire.Kind.RESYNC,Wire.Kind.SNAPSHOT_ACK]:
		document_packet.emit(peer,packet);return
	if packet.kind!=Wire.Kind.COMMAND:_reject(peer);return
	var request:=Wire.decode_command(packet)
	if request==null:_reject(peer);return
	var session:RefCounted=_peers[peer].session
	var previous:int=dispatch.last_request(session);var started:=Time.get_ticks_usec()
	var result:Dictionary=dispatch.execute(session,request)
	_stats.dispatch_max_usec=maxi(_stats.dispatch_max_usec,Time.get_ticks_usec()-started)
	if result.ok and request.request_id>previous and result.get("changed",false):
		_publication={"command":request.snapshot(),"result":result.duplicate(true)}
		var published:=Command.new(request.request_id,request.operation,request.arguments,request.expected_revision)
		command_applied.emit(peer,published,result.duplicate(true))
		_publication.clear()
	var response:=Wire.encode_value(result)
	if response.is_empty() or not _send(peer,Wire.frame(Wire.Kind.RECEIPT,epoch,request.request_id,response)):_reject(peer);return

func _receive_client(peer:int,packet:Dictionary)->void:
	if peer!=1:_close("wrong_authority");return
	if actor>0 and packet.epoch==epoch and packet.kind in [Wire.Kind.CHANGE,Wire.Kind.SNAPSHOT_BEGIN,Wire.Kind.SNAPSHOT_CHUNK,Wire.Kind.SNAPSHOT_END]:
		document_packet.emit(peer,packet);return
	var value:=Wire.decode_value(packet.body)
	if not value.ok:_close("invalid_response");return
	if actor==0:
		if packet.kind!=Wire.Kind.ACCEPT or packet.epoch<=0 or packet.sequence!=0 or not value.value is Array or value.value.size()!=2:_close("invalid_admission");return
		var fields:Array=value.value
		if not fields[0] is int or fields[0]<=0 or not fields[1] is int or fields[1]<0 or fields[1]>0xffffffff:_close("invalid_admission");return
		epoch=packet.epoch;actor=fields[0];last_request=fields[1]
		admitted.emit(1,actor,last_request)
		if _domain_parent!=null and not _send(1,Wire.frame(Wire.Kind.ACCEPT,epoch,0,packet.body)):_close("admission_ack_refused")
		return
	if packet.epoch!=epoch or packet.kind!=Wire.Kind.RECEIPT or not value.value is Dictionary or not Dispatch._valid_result(value.value):_close("invalid_receipt");return
	# Delayed duplicate receipts are harmless; an unsolicited future receipt is not.
	if packet.sequence!=_pending_id:
		if packet.sequence<=last_request:return
		_close("unexpected_receipt");return
	if value.value.ok:last_request=maxi(last_request,packet.sequence)
	_pending=PackedByteArray();_pending_id=0
	receipt.emit(packet.sequence,value.value)

func _send(peer:int,bytes:PackedByteArray)->bool:
	if _domain_parent!=null:
		var transport:RefCounted=_domain_parent.get_ref()
		if not _is_open() or transport==null:return false
		var packet:=Wire.unframe(bytes)
		if not packet.ok:return false
		var lane:int=transport._session_constants.BULK if packet.kind in [Wire.Kind.SNAPSHOT_BEGIN,Wire.Kind.SNAPSHOT_CHUNK,Wire.Kind.SNAPSHOT_END] else transport._session_constants.CONTROL
		return transport.send_session(peer,transport._session_constants.DOMAIN,lane,_domain_id,packet.sequence,bytes)
	if _socket==null or bytes.is_empty():return false
	_socket.transfer_channel=0;_socket.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
	_socket.set_target_peer(peer)
	if _socket.put_packet(bytes)!=OK:return false
	_stats.sent_bytes+=bytes.size();return true
func _reject(peer:int)->void:
	if _server:_drop(peer,true)
	else:_close("invalid_packet")
func _drop(peer:int,disconnect_socket:bool)->void:
	if _raw_stream and _domain_parent!=null:
		peer_left.emit(peer);return
	var was_known:bool=_connecting.has(peer) or _peers.has(peer)
	_connecting.erase(peer)
	if _peers.has(peer):
		var previous:Dictionary=_peers[peer];_peers.erase(peer)
		var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
		if dispatch!=null:dispatch.unbind_actor(previous.session)
		disconnected.emit(previous.actor)
		peer_left.emit(peer)
	for reference:WeakRef in _domain_ports.values():
		var port:RefCounted=reference.get_ref()
		if port!=null and (was_known or not port._raw_stream):port._drop(peer,false)
	if _session_codec!=null:_session_codec.remove_peer(peer)
	# ENet may expose already-queued unreliable data after peer_disconnected.
	# Retiring application state twice is harmless; disconnecting an ENet peer
	# that has already gone is an engine error and must not be retried.
	if disconnect_socket and _socket!=null and was_known:_socket.disconnect_peer(peer,true)
func _close(reason:String)->void:
	var was_open:=_socket!=null or _domain_open
	for peer:int in _peers.keys():_drop(peer,false)
	for reference:WeakRef in _domain_ports.values():
		var port:RefCounted=reference.get_ref()
		if port!=null:port._close(reason)
	if _socket!=null:_socket.close()
	_socket=null;_connecting.clear();_grants.clear();_token="";_pending=PackedByteArray();_pending_id=0;actor=0;epoch=0
	_domain_open=false;_session_last_frame=-1
	if _session_codec!=null:_session_codec.clear()
	if is_instance_valid(_pump):_pump.queue_free()
	_pump=null
	if was_open:stopped.emit(reason)

## Explicit lease for the one physical session owner. Merely activating this
## package still allocates no codec, socket, timer or recurring work.
func acquire_session(owner:Object,dispatcher:Dispatch,capacity:int=2,bandwidth:int=BANDWIDTH,address:String="127.0.0.1")->bool:
	if not _active or _domain_parent!=null or _socket!=null or _session_owner!=null or not is_instance_valid(owner) or dispatcher==null or not dispatcher.authority_idle():return false
	if _document_owner!=null and _document_owner.get_ref()!=null:return false
	if not address.is_valid_ip_address() or capacity<1 or capacity>128:return false
	if not ClassDB.class_exists("NativeReplication"):GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	if not ClassDB.class_exists("NativeReplication"):return false
	var codec:RefCounted=ClassDB.instantiate("NativeReplication")
	if not codec.configure(capacity,bandwidth):return false
	_session_codec=codec;_session_owner=weakref(owner);_session_previous_dispatcher=_dispatcher;_dispatcher=weakref(dispatcher)
	_session_capacity=capacity;_session_bandwidth=bandwidth;_session_channels=4;_session_address=address
	for name:String in ClassDB.class_get_integer_constant_list("NativeReplication",true):_session_constants[name]=ClassDB.class_get_integer_constant("NativeReplication",name)
	return true
func release_session(owner:Object)->bool:
	if not is_session_owner(owner) or _socket!=null or not quiesce():return false
	_domain_ports.clear();_domain_used=PackedByteArray();_session_codec=null;_session_owner=null;_session_constants.clear()
	_dispatcher=_session_previous_dispatcher;_session_previous_dispatcher=null
	_session_capacity=MAX_PEERS;_session_bandwidth=BANDWIDTH;_session_channels=1;_session_address="127.0.0.1";return true
func is_session_owner(owner:Object)->bool:return _session_owner!=null and _session_owner.get_ref()==owner
## Opt in before opening the physical connection. Existing session callers keep
## the original credit profile; this changes neither frames nor queue limits.
func configure_session_credit(owner:Object,peer_bytes:int,global_bytes:int)->bool:
	return is_session_owner(owner) and _socket==null and _session_codec!=null and _session_codec.configure_credit_window(peer_bytes,global_bytes)
func disconnect_session_peer(owner:Object,peer:int)->bool:
	if not is_session_owner(owner) or not _server or not _peers.has(peer):return false
	_drop(peer,true);return true
func revoke_session_grant(owner:Object,identity:int)->bool:
	if not is_session_owner(owner) or not _server:return false
	for token:String in _grants.keys():
		if _grants[token].actor==identity:_grants.erase(token);return true
	return false
func session_constants()->Dictionary:return _session_constants.duplicate()
func create_domain_port(owner:Object,provider:Object,identity:int)->RefCounted:
	if not is_session_owner(owner) or not is_instance_valid(provider) or identity<1 or identity>65535 or _domain_ports.size()>=32 or _domain_ports.has(identity):return null
	if _domain_used.is_empty():_domain_used.resize(8192);_domain_used.fill(0)
	var index:=identity>>3;var bit:=1<<(identity&7)
	if _domain_used[index]&bit:return null # No domain ID reuse within an epoch.
	# Reuse this exact command/receipt implementation. A logical port never creates
	# a socket or pump and cannot stop or steal its parent's physical connection.
	var port:RefCounted=get_script().new()
	port._domain_parent=weakref(self);port._domain_owner=weakref(provider);port._domain_id=identity;port._active=true
	_domain_ports[identity]=weakref(port);_domain_used[index]|=bit;return port
## Opaque data stream on the same connection/credit lanes. The owning service
## validates its own native messages; no document role or player body is created.
func create_stream_port(owner:Object,provider:Object,identity:int)->RefCounted:
	if not connected():return null
	var port:=create_domain_port(owner,provider,identity)
	if port==null:return null
	port._raw_stream=true;port._server=_server;port.epoch=epoch;port._domain_open=true
	return port
func send_stream(peer:int,lane:int,sequence:int,body:PackedByteArray)->bool:
	var parent:RefCounted=_domain_parent.get_ref() if _domain_parent!=null else null
	if not _raw_stream or not _is_open() or parent==null or lane not in [parent._session_constants.CONTROL,parent._session_constants.BULK]:return false
	return parent.send_session(peer,parent._session_constants.DOMAIN,lane,_domain_id,sequence,body)
func is_stream_port()->bool:return _raw_stream and _is_open()
func stream_lanes()->Dictionary:
	var parent:RefCounted=_domain_parent.get_ref() if _domain_parent!=null else null
	return {"CONTROL":parent._session_constants.CONTROL,"BULK":parent._session_constants.BULK} if is_stream_port() and parent!=null else {}
func release_domain_port(owner:Object,identity:int)->bool:
	if not is_session_owner(owner) or not _domain_ports.has(identity):return false
	var port:RefCounted=_domain_ports[identity].get_ref()
	if port!=null and not port.stop():return false
	_domain_ports.erase(identity);return true
func _owns_domain(port:Object,identity:int)->bool:
	return _session_owner!=null and _session_owner.get_ref()!=null and _domain_ports.has(identity) and _domain_ports[identity].get_ref()==port
func is_domain_port()->bool:return _domain_parent!=null
func start_domain(parent:Node,server:bool)->bool:
	if _domain_parent==null or not _can_start(parent,1024) or current_dispatcher()==null:return false
	var transport:RefCounted=_domain_parent.get_ref()
	if transport==null or transport.authority()!=server:return false
	_server=server;epoch=transport.epoch;actor=0;last_request=0;_domain_open=true
	_deadline=Time.get_ticks_msec()+TIMEOUT_MSEC;return true
func reset_domain_admission(owner:Object,peer:int=1)->bool:
	var parent:RefCounted=_domain_parent.get_ref() if _domain_parent!=null else null
	if parent==null or not parent.is_session_owner(owner) or not _is_open() or not quiesce() or not _pending.is_empty():return false
	if _server:
		if not _peers.has(peer):return false
		_drop(peer,false)
	else:
		actor=0;last_request=0;_deadline=Time.get_ticks_msec()+TIMEOUT_MSEC
	return true
func _is_open()->bool:
	if _domain_parent==null:return _socket!=null
	var parent:RefCounted=_domain_parent.get_ref()
	return _domain_open and parent!=null and parent.connected() and parent._owns_domain(self,_domain_id) and _domain_owner!=null and _domain_owner.get_ref()!=null
func transfer_chunk_bytes()->int:return 4096-Wire.HEADER-4 if _domain_parent!=null else Wire.MAX_CHUNK_BYTES-4
## Called by the admitted game-session owner with an explicit scoped role,
## never with an automatically reused physical-peer/player entity identity.
func admit_domain_actor(owner:Object,peer:int,identity:int,resume:bool=false)->bool:
	var parent:RefCounted=_domain_parent.get_ref() if _domain_parent!=null else null
	var dispatch:Dispatch=current_dispatcher()
	if parent==null or not parent.is_session_owner(owner) or not _is_open() or not _server or not parent._peers.has(peer) or _peers.has(peer) or identity<=0 or dispatch==null:return false
	for row:Dictionary in _peers.values():
		if row.actor==identity:return false
	var session:=RefCounted.new()
	if not (dispatch.resume_actor(session,identity) if resume else dispatch.bind_actor(session,identity)):return false
	_peers[peer]={"actor":identity,"session":session,"admission":Time.get_ticks_msec()+TIMEOUT_MSEC}
	var last:int=dispatch.last_request(session)
	if not _send(peer,Wire.frame(Wire.Kind.ACCEPT,epoch,0,Wire.encode_value([identity,last]))):_drop(peer,false);return false
	return true
func _domain_tick()->void:
	if not _is_open():return
	if _raw_stream:
		_polling=true;polled.emit();_polling=false;return
	if _server:
		for peer:int in _peers.keys():
			if _peers[peer].has("admission") and Time.get_ticks_msec()>=_peers[peer].admission:_reject(peer)
	if not _server and (actor==0 or not _pending.is_empty()) and Time.get_ticks_msec()>=_deadline:_close("timeout");return
	_polling=true
	polled.emit()
	_polling=false
func session_stats()->Dictionary:return _session_codec.stats() if _session_codec!=null else {}
func link_details(peer:int)->String:
	if _socket==null or (_server and not _peers.has(peer)) or (not _server and (peer!=1 or actor<=0)):return "No link"
	var link:ENetPacketPeer=_socket.get_peer(peer)
	if link==null or not link.is_active():return "No link"
	return "%d ms RTT · ±%d ms · %.2f%% reliable loss"%[roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)),roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)),100.0*link.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS)/ENetPacketPeer.PACKET_LOSS_SCALE]
func link_sample(peer:int)->Vector2i:
	if not _server or _socket==null or not _peers.has(peer):return Vector2i(-1,-1)
	var link:ENetPacketPeer=_socket.get_peer(peer)
	if link==null or not link.is_active():return Vector2i(-1,-1)
	return Vector2i(roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME)),roundi(link.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME_VARIANCE)))
func send_session(peer:int,kind:int,lane:int,domain:int,sequence:int,body:PackedByteArray,coalesce_key:int=0)->bool:
	if _session_codec==null or _socket==null or epoch<=0:return false
	if (_server and not _peers.has(peer)) or (not _server and (peer!=1 or actor<=0)):return false
	var packet:PackedByteArray=_session_codec.frame(kind,lane,domain,epoch,sequence,body)
	if packet.is_empty() or not _session_codec.enqueue(peer,lane,packet,coalesce_key):return false
	# Physics/input publication can flush immediately; bulk remains credit paced.
	if not _polling and lane in [_session_constants.INPUT,_session_constants.MOTION]:_flush_session()
	return true
func _flush_session()->void:
	if _session_codec==null or _socket==null:return
	var sent:=false
	for packet:Dictionary in _session_codec.drain(Time.get_ticks_usec()):
		if _socket==null:break
		if _server and not _peers.has(packet.peer):continue
		_socket.transfer_channel=packet.lane
		_socket.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE if packet.lane in [_session_constants.CONTROL,_session_constants.BULK] else MultiplayerPeer.TRANSFER_MODE_UNRELIABLE
		_socket.set_target_peer(packet.peer)
		if _socket.put_packet(packet.bytes)!=OK:_reject(packet.peer);continue
		_stats.sent_bytes+=packet.bytes.size();sent=true
	if _socket!=null:
		_socket.transfer_channel=0;_socket.transfer_mode=MultiplayerPeer.TRANSFER_MODE_RELIABLE
		if sent:_socket.get_host().flush()
func _receive_session(peer:int,packet:Dictionary,channel:int,mode:int)->void:
	var reliable:bool=packet.lane in [_session_constants.CONTROL,_session_constants.BULK]
	if packet.epoch!=epoch or channel!=packet.lane or (mode==MultiplayerPeer.TRANSFER_MODE_RELIABLE)!=reliable or (_server and not _peers.has(peer)) or (not _server and (peer!=1 or actor<=0)):_reject(peer);return
	if packet.kind==_session_constants.DOMAIN:
		var port:RefCounted=_domain_ports[packet.domain].get_ref() if _domain_ports.has(packet.domain) else null
		# A removed optional source can still have valid in-flight packets. Never
		# recreate it or disconnect the whole game because its old domain is gone.
		if port==null or not port._is_open():return
		if port._raw_stream:
			port._polling=true;port.session_packet.emit(peer,packet);port._polling=false;return
		var inner:Dictionary=Wire.unframe(packet.body)
		if not inner.ok:port._reject(peer);return
		port._polling=true
		if port.authority():port._receive_server(peer,inner)
		else:port._receive_client(peer,inner)
		port._polling=false
	else:session_packet.emit(peer,packet)
func _notification(what:int)->void:
	if what!=NOTIFICATION_PREDELETE:return
	# RefCounted is already at zero here: calling another method on this script
	# would attempt to resurrect it. Only release foreign/native owners inline.
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if dispatch!=null:
		for value:Dictionary in _peers.values():dispatch.unbind_actor(value.session)
	if _socket!=null:_socket.close()
	if is_instance_valid(_pump):_pump.queue_free()

class Pump:
	extends Node
	var adapter:WeakRef
	func _process(_delta:float)->void:
		var owner:RefCounted=adapter.get_ref()
		if owner!=null:owner.poll()
		else:queue_free()
