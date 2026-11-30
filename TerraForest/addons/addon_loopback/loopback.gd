# SPDX-License-Identifier: 0BSD
extends RefCounted
## Development loopback/record-replay adapter. No socket, authentication,
## prediction or replication is implemented. Host admission owns actor identity.
const Command = preload("res://addons/tf_runtime/api/command.gd")
const Dispatch = preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const MAX_EVENTS := 256
signal peer_disconnected(actor: int)
var _active := false
var _receiving := false
var _dispatcher: WeakRef
var _prepared_dispatcher: WeakRef
var _peers: Dictionary = {}
var _events: Array[Dictionary] = []

func prepare(context: RefCounted) -> bool:
	var world: RefCounted = context.world
	if world != null: _prepared_dispatcher = weakref(world.commands)
	return context.provide("transport.adapter", context.package_id, self)
func activate() -> bool:
	_active = true
	if _prepared_dispatcher != null:
		var dispatcher: RefCounted = _prepared_dispatcher.get_ref()
		_prepared_dispatcher = null
		return dispatcher != null and attach(dispatcher)
	return true
func quiesce() -> bool:
	var dispatcher: RefCounted = _dispatcher.get_ref() if _dispatcher != null else null
	return not _receiving and (dispatcher == null or dispatcher.authority_idle())
func deactivate() -> void:
	_active = false
	_prepared_dispatcher = null
	detach()

## Bind the actual host boundary. The adapter defines no domain operations.
func attach(dispatcher: Dispatch) -> bool:
	if not _active or dispatcher == null or _dispatcher != null: return false
	_dispatcher = weakref(dispatcher)
	_events.clear()
	return true

func detach() -> bool:
	if not quiesce(): return false
	_receiving = true
	for peer: int in _peers.keys(): _disconnect(peer)
	_dispatcher = null
	_receiving = false
	return true

## Host-only admission/recovery: this identity never comes from a command packet.
func admit(peer: int, actor: int, resume: bool = false) -> bool:
	if not _available(): return false
	var accepted := false
	var dispatcher: RefCounted = _dispatcher.get_ref()
	if peer > 0 and actor > 0 and not _peers.has(peer) and _peers.size() < Dispatch.MAX_ACTORS:
		var session := RefCounted.new()
		accepted = dispatcher.resume_actor(session,actor) if resume else dispatcher.bind_actor(session,actor)
		if accepted: _peers[peer] = {"session":session,"actor":actor}
	_events.append({"kind":"admit","peer":peer,"actor":actor,"resume":resume,"result":accepted})
	return accepted

func disconnect_peer(peer: int) -> bool:
	if not _available(): return false
	if not _dispatcher.get_ref().authority_idle(): return false
	_receiving = true
	var accepted := _disconnect(peer)
	_receiving = false
	_events.append({"kind":"disconnect","peer":peer,"result":accepted})
	return accepted

func _disconnect(peer: int) -> bool:
	if not _peers.has(peer): return false
	var dispatcher: RefCounted = _dispatcher.get_ref() if _dispatcher != null else null
	var previous: Dictionary = _peers[peer]
	# A closed dispatcher has already released every session. Normal removal is
	# allowed only while idle, so its actor binding cannot outlive this peer.
	if dispatcher != null: dispatcher.unbind_actor(previous.session)
	_peers.erase(peer)
	peer_disconnected.emit(previous.actor)
	return true

static func encode(request: Command) -> PackedByteArray:
	if request == null: return PackedByteArray()
	var packet := request.snapshot()
	return packet.encoded if packet.ok else PackedByteArray()

## This sample consumes the existing command snapshot encoding. bytes_to_var
## does not allow Objects. A production network codec needs its own hostile-input
## qualification; this bounded in-process proof is not that security claim.
func receive(peer: int, bytes: PackedByteArray) -> Dictionary:
	if not _available(): return {"ok":false,"reason":"adapter_unavailable"}
	var result := {"ok":false,"reason":"invalid_packet"}
	if not _peers.has(peer):
		result.reason = "peer_unavailable"
	elif bytes.size() > 0 and bytes.size() <= Command.MAX_PACKET_BYTES:
		var packet: Variant = bytes_to_var(bytes)
		if packet is Array and packet.size() == 5 and packet[0] is int and packet[0] == Command.VERSION and packet[1] is int and packet[2] is StringName and packet[3] is int and packet[4] is Array:
			var request := Command.new(packet[1],packet[2],packet[4],packet[3])
			if request.snapshot().get("encoded",PackedByteArray()) == bytes:
				_receiving = true
				result = _dispatcher.get_ref().execute(_peers[peer].session,request)
				_receiving = false
	_events.append({"kind":"receive","peer":peer,"packet":bytes.duplicate() if bytes.size()<=Command.MAX_PACKET_BYTES else PackedByteArray(),"oversized":bytes.size()>Command.MAX_PACKET_BYTES,"result":result.duplicate(true)})
	return result

func transcript() -> Array[Dictionary]:
	return _events.duplicate(true)

## Replay into a fresh host state/dispatcher. Refuse malformed transcripts before
## executing any event. A result divergence stops replay and is reported explicitly.
func replay(events: Array[Dictionary]) -> Dictionary:
	if not _available() or not _events.is_empty() or not _peers.is_empty() or events.size()>MAX_EVENTS: return {"ok":false,"reason":"replay_unavailable"}
	for event: Dictionary in events:
		if not event.get("peer") is int or not event.has("result"): return {"ok":false,"reason":"invalid_transcript"}
		match event.get("kind"):
			"admit":
				if not event.get("actor") is int or not event.get("resume") is bool or not event.result is bool: return {"ok":false,"reason":"invalid_transcript"}
			"disconnect":
				if not event.result is bool: return {"ok":false,"reason":"invalid_transcript"}
			"receive":
				if not event.get("packet") is PackedByteArray or event.packet.size()>Command.MAX_PACKET_BYTES or not event.get("oversized") is bool or not event.result is Dictionary: return {"ok":false,"reason":"invalid_transcript"}
			_: return {"ok":false,"reason":"invalid_transcript"}
	for index: int in events.size():
		var event: Dictionary = events[index]
		var result: Variant
		match event.kind:
			"admit": result = admit(event.peer,event.actor,event.resume)
			"disconnect": result = disconnect_peer(event.peer)
			"receive":
				var packet: PackedByteArray = event.packet
				if event.oversized: packet = PackedByteArray(); packet.resize(Command.MAX_PACKET_BYTES+1)
				result = receive(event.peer,packet)
		if result != event.result: return {"ok":false,"reason":"replay_diverged","event":index}
	return {"ok":true,"events":events.size()}

func _available() -> bool:
	return _active and not _receiving and _dispatcher != null and _dispatcher.get_ref() != null and _events.size()<MAX_EVENTS
