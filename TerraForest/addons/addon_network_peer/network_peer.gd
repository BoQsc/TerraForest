# SPDX-License-Identifier: 0BSD
extends RefCounted
## Optional localhost transport. Activation alone opens no sockets and polls nothing.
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
var _stats:Dictionary={"received_bytes":0,"sent_bytes":0,"received_packets":0,"poll_max_usec":0,"engine_poll_max_usec":0,"dispatch_max_usec":0}

func prepare(context:RefCounted)->bool:
	if context.world!=null:_dispatcher=weakref(context.world.commands)
	return context.provide("transport.adapter",context.package_id,self)
func activate()->bool:_active=true;return true
## One composite replication owner per transport. A stopped connection keeps
## its lease until its receiver disconnects, preventing duplicate receivers.
func acquire_document(owner:Object)->bool:
	if not is_instance_valid(owner):return false
	var current:Object=_document_owner.get_ref() if _document_owner!=null else null
	if current!=null and current!=owner:return false
	_document_owner=weakref(owner);return true
func release_document(owner:Object)->bool:
	if _document_owner==null or _document_owner.get_ref()!=owner:return false
	_document_owner=null;return true
func current_dispatcher()->Dispatch:
	return _dispatcher.get_ref() if _dispatcher!=null else null
func attach(dispatcher:Dispatch)->bool:
	if not _active or _socket!=null or dispatcher==null:return false
	_dispatcher=weakref(dispatcher);return true
func quiesce()->bool:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	return not _polling and (dispatch==null or dispatch.authority_idle())
func deactivate()->void:
	if not quiesce():return
	_close("deactivated");_active=false;_dispatcher=null

## The grant is one-use and scoped to this server epoch. Reconnect requires a
## fresh explicit host grant with resume=true; a client cannot pick an actor.
func grant(identity:int,resume:bool=false)->String:
	if not _server or _socket==null or identity<=0 or _grants.size()+_peers.size()>=MAX_PEERS:return ""
	for value:Dictionary in _grants.values():
		if value.actor==identity:return ""
	for value:Dictionary in _peers.values():
		if value.actor==identity:return ""
	var token:=Crypto.new().generate_random_bytes(32).hex_encode()
	_grants[token]={"actor":identity,"resume":resume};return token

func start_server(parent:Node,port:int)->bool:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if not _can_start(parent,port) or dispatch==null or not dispatch.authority_idle():return false
	var socket:=ENetMultiplayerPeer.new();socket.set_bind_ip("127.0.0.1")
	if socket.create_server(port,MAX_PEERS,1,BANDWIDTH,BANDWIDTH)!=OK:return false
	_server=true;epoch=Crypto.new().generate_random_bytes(8).decode_s64(0)&0x7fffffffffffffff
	if epoch==0:epoch=1
	_begin(parent,socket);return true

func start_client(parent:Node,port:int,token:String)->bool:
	if not _can_start(parent,port) or not _valid_token(token):return false
	var socket:=ENetMultiplayerPeer.new()
	if socket.create_client("127.0.0.1",port,1,BANDWIDTH,BANDWIDTH)!=OK:return false
	_server=false;epoch=0;actor=0;last_request=0;_token=token;_hello_sent=false
	_deadline=Time.get_ticks_msec()+TIMEOUT_MSEC
	_begin(parent,socket);return true

func _can_start(parent:Node,port:int)->bool:
	return _active and _socket==null and is_instance_valid(parent) and parent.is_inside_tree() and port>1023 and port<=65535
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
	if _server or not _active or _socket==null or epoch==0 or actor==0 or expected_epoch!=epoch:return false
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
	if _socket==null or epoch<=0:return false
	if _server:
		if not _peers.has(peer) or kind not in [Wire.Kind.CHANGE,Wire.Kind.SNAPSHOT_BEGIN,Wire.Kind.SNAPSHOT_CHUNK,Wire.Kind.SNAPSHOT_END]:return false
	elif peer!=1 or actor<=0 or kind not in [Wire.Kind.RESYNC,Wire.Kind.SNAPSHOT_ACK]:return false
	return _send(peer,Wire.frame(kind,epoch,sequence,body))
func connected()->bool:return _socket!=null and (_server or actor>0)
func stop()->bool:
	if not quiesce():return false
	_close("stopped");return true

func poll()->void:
	if _polling or _socket==null:return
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
		var peer:=_socket.get_packet_peer();var bytes:=_socket.get_packet();count+=1
		_stats.received_bytes+=bytes.size();_stats.received_packets+=1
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
	if _socket!=null:polled.emit()
	_stats.poll_max_usec=maxi(_stats.poll_max_usec,Time.get_ticks_usec()-started)
	_polling=false

func _receive_server(peer:int,packet:Dictionary)->void:
	var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if dispatch==null:_reject(peer);return
	if not _peers.has(peer):
		if not _connecting.has(peer) or packet.kind!=Wire.Kind.HELLO or packet.epoch!=0 or packet.sequence!=0:_reject(peer);return
		var value:=Wire.decode_value(packet.body)
		if not value.ok or not value.value is String or not _grants.has(value.value):_reject(peer);return
		var permission:Dictionary=_grants[value.value];var session:=RefCounted.new()
		var accepted:bool=dispatch.resume_actor(session,permission.actor) if permission.resume else dispatch.bind_actor(session,permission.actor)
		if not accepted:_reject(peer);return
		_grants.erase(value.value);_connecting.erase(peer)
		_peers[peer]={"actor":permission.actor,"session":session}
		var last:int=dispatch.last_request(session)
		if not _send(peer,Wire.frame(Wire.Kind.ACCEPT,epoch,0,Wire.encode_value([permission.actor,last]))):_reject(peer);return
		admitted.emit(peer,permission.actor,last);return
	if packet.epoch!=epoch:_reject(peer);return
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
		epoch=packet.epoch;actor=fields[0];last_request=fields[1];admitted.emit(1,actor,last_request);return
	if packet.epoch!=epoch or packet.kind!=Wire.Kind.RECEIPT or not value.value is Dictionary or not Dispatch._valid_result(value.value):_close("invalid_receipt");return
	# Delayed duplicate receipts are harmless; an unsolicited future receipt is not.
	if packet.sequence!=_pending_id:
		if packet.sequence<=last_request:return
		_close("unexpected_receipt");return
	if value.value.ok:last_request=maxi(last_request,packet.sequence)
	_pending=PackedByteArray();_pending_id=0
	receipt.emit(packet.sequence,value.value)

func _send(peer:int,bytes:PackedByteArray)->bool:
	if _socket==null or bytes.is_empty():return false
	_socket.set_target_peer(peer)
	if _socket.put_packet(bytes)!=OK:return false
	_stats.sent_bytes+=bytes.size();return true
func _reject(peer:int)->void:
	if _server:_drop(peer,true)
	else:_close("invalid_packet")
func _drop(peer:int,disconnect_socket:bool)->void:
	_connecting.erase(peer)
	if _peers.has(peer):
		var previous:Dictionary=_peers[peer];_peers.erase(peer)
		var dispatch:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
		if dispatch!=null:dispatch.unbind_actor(previous.session)
		disconnected.emit(previous.actor)
		peer_left.emit(peer)
	if disconnect_socket and _socket!=null:_socket.disconnect_peer(peer,true)
func _close(reason:String)->void:
	var was_open:=_socket!=null
	for peer:int in _peers.keys():_drop(peer,false)
	if _socket!=null:_socket.close()
	_socket=null;_connecting.clear();_grants.clear();_token="";_pending=PackedByteArray();_pending_id=0;actor=0;epoch=0
	if is_instance_valid(_pump):_pump.queue_free()
	_pump=null
	if was_open:stopped.emit(reason)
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
