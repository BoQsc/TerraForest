# SPDX-License-Identifier: 0BSD
extends Node
## One pending join's control fence and worker lifetime. The session owns the
## existing connection; native owners handle every world product and byte span.
signal control_requested(peer: int, fields: Array)
signal cache_ready
signal failed(reason: String)
const Transfer=preload("world_transfer.gd")
const CACHE_BYTES:=64*1024*1024
var _adapter: RefCounted
var _owner: WeakRef
var _transfer: Node
var _peer:=0
var _domain:=0
var _nonce:=PackedByteArray()
var _sender:=false
var _offered:=false
var _released:=false
var _cache: RefCounted
var _taken:=false
var _streaming:=false
var _offer: Dictionary={}
var _used:=false

func start_source(adapter: RefCounted,owner: Object,peer: int,domain: int,source: RefCounted,nonce: PackedByteArray) -> bool:
	if not _open(adapter,owner,peer,domain,nonce,true): return false
	_transfer.prepared.connect(func(offer: Dictionary):
		_offer=offer;_offered=true
		control_requested.emit(_peer,["world_offer",_domain,_nonce,offer]))
	if not _transfer.start_source(_port(),peer,source,nonce): stop();return false
	return true

func start_receiver(adapter: RefCounted,owner: Object,fields: Array,directory: String) -> bool:
	if fields.size()!=4 or fields[0]!="world_offer" or not fields[1] is int or not fields[2] is PackedByteArray or not fields[3] is Dictionary: return false
	if not _open(adapter,owner,1,fields[1],fields[2],false): return false
	_offer=fields[3].duplicate(true)
	_transfer.prepared.connect(func(_value: Dictionary):control_requested.emit(1,["world_receiver_ready",_domain,_nonce]))
	_transfer.view_ready.connect(func(_value: RefCounted):
		if not _transfer.request_cache_handoff(): _refuse("World cache lifecycle request refused"))
	_transfer.cache_handoff_ready.connect(func(_value: RefCounted):
		_cache=_transfer.take_cache()
		if _cache==null: _refuse("World cache ownership unavailable")
		else: cache_ready.emit())
	if not _transfer.start_receiver(_port(),_offer,_nonce,directory,CACHE_BYTES): stop();return false
	return true

var _stream: RefCounted
func _port() -> RefCounted: return _stream
func _open(adapter: RefCounted,owner: Object,peer: int,domain: int,nonce: PackedByteArray,sender: bool) -> bool:
	if _used or _transfer!=null or not is_inside_tree() or adapter==null or not is_instance_valid(owner) or peer<1 or domain<1 or domain>65535 or nonce.size()!=16: return false
	var stream: RefCounted=adapter.create_stream_port(owner,self,domain)
	if stream==null: return false
	_used=true
	_adapter=adapter;_owner=weakref(owner);_stream=stream;_peer=peer;_domain=domain;_nonce=nonce;_sender=sender
	_transfer=Transfer.new();add_child(_transfer);_transfer.failed.connect(_refuse)
	return true

func receive_control(peer: int,fields: Array) -> bool:
	if not _sender or not _offered or _released or peer!=_peer or fields.size()!=3 or fields[0]!="world_receiver_ready" or not fields[1] is int or not fields[2] is PackedByteArray or fields[1]!=_domain or fields[2]!=_nonce: return false
	_released=_transfer.release_sender();return _released

## The receiver worker must acknowledge ownership before a scene can claim it.
## Native readiness here is not collision readiness or player admission.
func take_cache() -> RefCounted:
	if _sender or _taken or _cache==null: return null
	_taken=true;return _cache
## Keep optional traffic off the connection while the consumer instantiates
## its scene. The native worker still acknowledges all mandatory products.
func begin_streaming() -> bool:
	if not _taken or _streaming or _transfer==null:return false
	_streaming=_transfer.request_background()
	return _streaming
func offer() -> Dictionary: return _offer.duplicate(true)
func status() -> Dictionary: return _transfer.status() if _transfer!=null else {}
func _refuse(reason: String) -> void:
	failed.emit(reason);stop.call_deferred()
func stop() -> void:
	if _transfer!=null: _transfer.stop();_transfer.queue_free();_transfer=null
	if _cache!=null and not _taken: _cache.close()
	_cache=null
	var owner: Object=_owner.get_ref() if _owner!=null else null
	if _adapter!=null and owner!=null and _domain>0: _adapter.release_domain_port(owner,_domain)
	_stream=null;_adapter=null;_owner=null;_domain=0
func _exit_tree() -> void: stop()
