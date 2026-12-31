# SPDX-License-Identifier: 0BSD
extends RefCounted
## Discrete actions use Godot's existing console/rotating log. No polling or files.
static var _redaction:RegEx

static func line(event:String,details:Dictionary={})->String:
	if _redaction==null:
		_redaction=RegEx.new();_redaction.compile("(?i)[0-9a-f]{64,}")
	var safe:Dictionary={}
	for key:Variant in details:
		if safe.size()>=8:break
		var label:=str(key).to_lower()
		if label in ["token","invitation","password","credential","nonce","secret"]:continue
		var value:Variant=details[key]
		if value is String or value is StringName:safe[str(key).left(32)]=str(value).left(384)
		elif value==null or value is bool or value is int or value is float:safe[str(key).left(32)]=value
	var result:=JSON.stringify({"elapsed_ms":Time.get_ticks_msec(),"pid":OS.get_process_id(),"event":event.left(64),"details":safe})
	return "PLAYER_ACTION "+_redaction.sub(result,"[credential redacted]",true)

static func record(event:String,details:Dictionary={})->void:
	print(line(event,details))

# A running world owns one FIFO writer for its status messages. Format and
# redact on the caller so timestamps describe the action and the worker
# only ever sees immutable strings. Other action channels stay synchronous.
const CAPACITY:=64
var _writer:=Thread.new()
var _pending:Array[String]=[]
var _lock:=Mutex.new()
var _items:=Semaphore.new()
var _space:=Semaphore.new()

func _init()->void:
	for i in CAPACITY:_space.post()

func start()->void:
	if not _writer.is_started() and _writer.start(_write)!=OK:
		push_warning("Using synchronous world message logging")

func post(event:String,details:Dictionary={})->void:
	if not _writer.is_started():
		record(event,details)
		return
	_push(line(event,details))

func _push(text:String)->void:
	# Block only on a full queue. Never drop records or grow without limit.
	_space.wait()
	_lock.lock()
	_pending.append(text)
	_lock.unlock()
	_items.post()

func _write()->void:
	while true:
		_items.wait()
		_lock.lock()
		var text:String=_pending.pop_front()
		_lock.unlock()
		_space.post()
		if text.is_empty():return
		print(text)

func finish()->void:
	if not _writer.is_started():return
	_push("")
	_writer.wait_to_finish()
