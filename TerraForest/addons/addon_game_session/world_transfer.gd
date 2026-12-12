# SPDX-License-Identifier: 0BSD
extends Node
## Lifecycle bridge only. The native worker owns record selection, codecs,
## hashes, cache I/O, resume and credit windows. This node owns no socket/tick.
signal prepared(offer: Dictionary)
signal view_ready(cache: RefCounted)
signal cache_handoff_ready(cache: RefCounted)
signal failed(reason: String)
const MAX_JOBS := 64
const MAX_INPUT_BYTES := 256*1024
const WorldSource=preload("res://addons/world_runtime/session_world_source.gd")
var _port: RefCounted
var _peer := 0
var _worker: Worker
var _thread := Thread.new()
var _outgoing: Array = []
var _prepared := false
var _view_ready := false
var _failed := false
var _handoff_notified := false
var _cache_taken := false
var _snapshot := {}
var _sequence := 0
var _lane := 0
var _index_remaining:=0
var _header_bytes:=0

func start_sender(port: RefCounted,peer: int,source: RefCounted,nonce: PackedByteArray) -> bool:
	return _start(port,peer,{"sender":true,"source":source,"nonce":nonce})
func start_source(port: RefCounted,peer: int,source: RefCounted,nonce: PackedByteArray) -> bool:
	if not source is WorldSource or source.native==null: return false
	return _start(port,peer,{"sender":true,"source":source.native,"nonce":nonce,"owner":source})
func start_receiver(port: RefCounted,offer: Dictionary,nonce: PackedByteArray,directory: String,budget: int) -> bool:
	return _start(port,1,{"sender":false,"offer":offer.duplicate(true),"nonce":nonce,"directory":directory,"budget":budget})
func _start(port: RefCounted,peer: int,configuration: Dictionary) -> bool:
	if not is_inside_tree() or _thread.is_started() or port == null or not port.connected() or not port.is_stream_port() or peer < 1: return false
	if not ClassDB.class_exists("NativeSessionTransfer"): return false
	configuration.message_limit = ClassDB.class_get_integer_constant("NativeSessionWorld","MAX_MESSAGE_BYTES")
	_index_remaining=configuration.get("offer",{}).get("manifest_bytes",0)
	_header_bytes=configuration.message_limit-ClassDB.class_get_integer_constant("NativeSessionWorld","MAX_SPAN_BYTES")
	_lane = port.stream_lanes().BULK if configuration.sender else port.stream_lanes().CONTROL
	_worker = Worker.new(); _worker.configuration = configuration
	_port = port; _peer = peer; _snapshot = {}; _outgoing = []; _sequence = 0
	_prepared = false; _view_ready = false; _failed = false
	_handoff_notified=false;_cache_taken=false
	if _thread.start(_worker.run) != OK: _worker = null; _port = null; return false
	_port.session_packet.connect(_receive); _port.polled.connect(_poll); _port.stopped.connect(_stopped); _port.peer_left.connect(_peer_left)
	return true
## Call only after the receiving worker has accepted the offer. Reliable ENet
## ordering is per lane, so an offer on control cannot fence bulk by itself.
func release_sender(selection:PackedByteArray=PackedByteArray()) -> bool:
	return _worker != null and not _failed and _worker.open_gate(selection)
func request_background() -> bool:
	return _worker != null and _view_ready and _worker.background()
func request_cache_handoff() -> bool:
	return _worker!=null and _view_ready and not _failed and _worker.handoff()
## The scene owner closes this cache only after its backend has stopped. Until
## this explicit take, cancellation remains the transfer node's responsibility.
func take_cache() -> RefCounted:
	if _worker==null or _cache_taken or not _snapshot.get("cache_detached",false): return null
	var result: Dictionary=_worker.take(false)
	if not result.state.get("error","").is_empty() or result.cache==null: return null
	_cache_taken=true;return result.cache
func status() -> Dictionary:
	var result:=_snapshot.duplicate(true)
	# Only a display hint. The native worker still validates the index and
	# every required product before publishing a ready cache.
	if _header_bytes>0 and result.get("manifest_bytes",0)>0 and not result.get("sender",true):
		result.checking_cache=_index_remaining==0 and not result.get("cache",{}).get("open",false)
	return result
func _receive(peer: int,packet: Dictionary) -> void:
	if peer != _peer or _worker == null or _failed: return
	if not _worker.submit(packet.body): _refuse("World transfer input queue exhausted")
	elif _index_remaining>0:
		# No world product can be requested before the complete manifest.
		_index_remaining=maxi(0,_index_remaining-maxi(0,packet.body.size()-_header_bytes))
func _poll() -> void:
	if _worker == null or _failed: return
	var result := _worker.take(_outgoing.is_empty())
	_snapshot = result.state
	if not _snapshot.get("error","").is_empty(): _refuse(_snapshot.error); return
	if _outgoing.is_empty(): _outgoing = result.frames
	if not _prepared and _snapshot.get("configured",false):
		_prepared = true; prepared.emit(result.offer)
	if _worker == null: return # A prepared listener can cancel the owned job.
	while not _outgoing.is_empty():
		# Backpressure retains this exact immutable message. The worker's outbox
		# is also bounded to one native batch, never an unbounded script FIFO.
		if not _port.send_stream(_peer,_lane,_sequence,_outgoing[0]): break
		_sequence = (_sequence+1)&0xffffffff; _outgoing.pop_front()
	if not _view_ready and _snapshot.get("ready",false):
		_view_ready = true; view_ready.emit(result.cache)
	if _worker==null: return
	if not _handoff_notified and _snapshot.get("cache_detached",false):
		_handoff_notified=true;cache_handoff_ready.emit(result.cache)
func _refuse(reason: String) -> void:
	if _failed: return
	_failed = true; failed.emit(reason)
	# A receive listener is inside the existing transport's polling guard.
	stop.call_deferred()
func _peer_left(peer: int) -> void:
	if peer == _peer: _refuse("World transfer peer left")
func _stopped(reason: String) -> void: _refuse(reason)
func stop() -> void:
	if _port != null:
		for pair: Array in [[_port.session_packet,_receive],[_port.polled,_poll],[_port.stopped,_stopped],[_port.peer_left,_peer_left]]:
			if pair[0].is_connected(pair[1]): pair[0].disconnect(pair[1])
	if _worker != null: _worker.cancel()
	if _thread.is_started(): _thread.wait_to_finish()
	if _worker!=null and not _cache_taken:
		var result: Dictionary=_worker.take(false)
		if result.state.get("cache_detached",false) and result.cache!=null: result.cache.close()
	_worker = null; _port = null; _peer = 0; _outgoing.clear()
func _exit_tree() -> void: stop()

class Worker:
	extends RefCounted
	var configuration := {}
	var _mutex := Mutex.new()
	var _wake := Semaphore.new()
	var _jobs: Array[PackedByteArray] = []
	var _input_bytes := 0
	var _job_count := 0
	var _frames: Array = []
	var _state := {}
	var _offer := {}
	var _cache: RefCounted
	var _cancelled := false
	var _notified := false
	var _gate := false
	var _selection:=PackedByteArray()
	var _background := false
	var _handoff := false
	var _handoff_used := false
	var _pending := {}
	var _pending_delivered := false
	var _applied := -1
	func _notify() -> void:
		if not _notified: _notified = true; _wake.post()
	func submit(bytes: PackedByteArray) -> bool:
		_mutex.lock()
		var accepted: bool = not _cancelled and bytes.size() > 0 and bytes.size() <= configuration.message_limit and _job_count < MAX_JOBS and bytes.size() <= MAX_INPUT_BYTES-_input_bytes
		if accepted: _jobs.append(bytes); _input_bytes += bytes.size(); _job_count += 1; _notify()
		_mutex.unlock(); return accepted
	func open_gate(selection:PackedByteArray=PackedByteArray()) -> bool:
		_mutex.lock(); var accepted: bool = not _cancelled and not _gate and configuration.sender
		if accepted: _selection=selection.duplicate(); _gate = true; _notify()
		_mutex.unlock(); return accepted
	func background() -> bool:
		_mutex.lock(); var accepted: bool = not _cancelled and not configuration.sender
		if accepted: _background = true; _notify()
		_mutex.unlock(); return accepted
	func handoff() -> bool:
		_mutex.lock();var accepted: bool=not _cancelled and not configuration.sender and not _handoff_used
		if accepted: _handoff=true;_handoff_used=true;_notify()
		_mutex.unlock();return accepted
	func take(frames: bool) -> Dictionary:
		_mutex.lock()
		var batch:Dictionary={}
		if not _pending_delivered and not _pending.is_empty():batch=_pending.duplicate(true);_pending_delivered=true
		var result := {"state":_state.duplicate(true),"offer":_offer.duplicate(true),"frames":_frames if frames else [],"cache":_cache,"batch":batch}
		if frames and not _frames.is_empty(): _frames = []; _notify()
		_mutex.unlock(); return result
	func nudge() -> void:
		_mutex.lock()
		if not _cancelled:_notify()
		_mutex.unlock()
	func applied(through: int) -> bool:
		_mutex.lock()
		var accepted: bool=not _cancelled and configuration.get("catchup",false) and not configuration.sender and _applied<0 and through>0
		if accepted:_applied=through;_notify()
		_mutex.unlock();return accepted
	func cancel() -> void:
		_mutex.lock(); _cancelled = true; _jobs.clear(); _notify(); _mutex.unlock()
	func run() -> void:
		var catchup:bool=configuration.get("catchup",false)
		var native: RefCounted = ClassDB.instantiate("NativeSessionCatchup" if catchup else "NativeSessionTransfer")
		var configured: bool
		if catchup:configured=native.configure_sender(configuration.journal,configuration.nonce,configuration.watermark) if configuration.sender else native.configure_receiver(configuration.world,configuration.epoch,configuration.nonce,configuration.watermark)
		else:
			configured=native.configure_sender(configuration.source,configuration.nonce) if configuration.sender else native.configure_receiver(configuration.directory,configuration.offer,configuration.nonce,configuration.budget)
			if configured:configured=native.configure_input_window(MAX_JOBS,MAX_INPUT_BYTES)
		_mutex.lock()
		_state = native.state() if configured else {"error":"Native world transfer configuration refused"}
		_offer = {} if catchup else native.offer(); _mutex.unlock()
		if configured:
			while true:
				_wake.wait(); _mutex.lock(); _notified = false
				var cancelled := _cancelled; var jobs := _jobs; _jobs = []; var job_bytes := _input_bytes
				var publish := _frames.is_empty(); var gate := _gate; var background := _background; _background = false
				var selection:=_selection;_selection=PackedByteArray()
				var handoff_requested:=_handoff;_handoff=false
				var applied_through:=_applied;_applied=-1
				_mutex.unlock()
				if cancelled: break
				if not selection.is_empty() and (catchup or not native.select_regional(selection)):
					_mutex.lock();_state={"error":"Regional manifest selection refused"};_mutex.unlock()
					break
				for bytes: PackedByteArray in jobs:
					if not native.receive(bytes): break
				# Input ownership ends after consumption, before potentially slow
				# source reads in drain. No processed payload keeps a queue slot.
				var consumed:int=jobs.size();jobs.clear()
				_mutex.lock();_input_bytes-=job_bytes;_job_count-=consumed;_mutex.unlock()
				var applied_refused:bool=catchup and applied_through>=0 and not native.acknowledge_applied(applied_through)
				if background: native.request_background()
				var handoff_refused: bool=handoff_requested and native.handoff_cache()==null
				var frames: Array = native.drain() if publish and (not configuration.sender or gate) else []
				var state: Dictionary = native.state(); var cache: RefCounted = null if catchup else native.cache()
				if handoff_refused: state.error="Cache ownership handoff refused"
				if applied_refused:state.error="Scene catch-up acknowledgement refused"
				var pending:Dictionary=native.pending() if catchup else {}
				_mutex.lock()
				if pending.get("through",-1)!=_pending.get("through",-1):_pending_delivered=false
				_state = state; _cache = cache;_pending=pending
				if publish: _frames = frames
				# A cache-only slice can finish without network traffic. Resume
				# locally, respecting the existing one-batch outbox and cancellation.
				if _frames.is_empty() and state.get("scan_pending",false):_notify()
				_mutex.unlock()
				if not state.error.is_empty(): break
		native.close()
		if configuration.get("owner")!=null: configuration.owner.close()
