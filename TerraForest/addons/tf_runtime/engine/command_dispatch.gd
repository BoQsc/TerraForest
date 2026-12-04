# SPDX-License-Identifier: 0BSD
extends RefCounted
## Trusted host boundary for bounded mutations. Register an actual domain method
## once; its name, argument types and defaults are reflected at binding time.
## Queries and per-body physics remain direct calls. No transport is implemented.
const Command = preload("../api/command.gd")
const MAX_ACTORS := 128
const MAX_HANDLERS := 64
const RECEIPT_WINDOW := 32
signal committed(actor: int, operation: StringName, request_id: int, result: Dictionary)
var _handlers: Dictionary = {}
var _actors: Dictionary = {}
var _closed := false
var _busy := false
var _faulted := false

## Lifecycle consumers defer teardown until command publication has completed.
## Closed/faulted state has no in-flight publication and can be released safely.
func authority_idle() -> bool:
	return not _busy

## Domain methods take the authoritative actor as their first int argument,
## return a compact Dictionary or bool, and perform one synchronous atomic mutation.
## Boolean success/refusal uses the actual revision to derive a changed result;
## existing domain methods retain their signatures without command wrappers.
func register(handler: Callable, revision: Callable, domain: StringName = &"") -> bool:
	if _closed or _busy or not handler.is_valid() or not handler.is_standard() or not revision.is_valid(): return false
	if handler.get_bound_arguments_count() != 0 or handler.get_unbound_arguments_count() != 0: return false
	var method := handler.get_method()
	var operation := operation_for(handler,domain)
	if operation.is_empty() or _handlers.has(operation) or _handlers.size() >= MAX_HANDLERS: return false
	for definition: Dictionary in handler.get_object().get_method_list():
		if definition.name != method: continue
		var args: Array = definition.args
		if args.is_empty() or args.size() > Command.MAX_ARGUMENTS + 1 or args[0].type != TYPE_INT or definition.return.type not in [TYPE_DICTIONARY,TYPE_BOOL] or definition.flags & METHOD_FLAG_VARARG: return false
		_handlers[operation] = {"call":handler,"revision":revision,"args":args.duplicate(true),"minimum":maxi(1,args.size()-definition.default_args.size()),"boolean":definition.return.type==TYPE_BOOL}
		return true
	return false

## Keep a method's identity derived from its actual callable. A domain is an
## explicit provider identity and permits independent addons to use common names.
static func operation_for(handler: Callable, domain: StringName = &"") -> StringName:
	if not handler.is_valid() or not handler.is_standard(): return &""
	var method := str(handler.get_method())
	if method.begins_with("_"): return &""
	var operation := StringName(str(domain)+"."+method if not domain.is_empty() else method)
	return operation if Command.valid_operation(operation) else &""

func unregister(operation: StringName) -> bool:
	return not _closed and not _busy and _handlers.erase(operation)

## Identity admission is a host operation. Retired actor streams retain receipts
## until this dispatcher closes; explicit host resume cannot reset retry IDs.
func bind_actor(session: Object, actor: int) -> bool:
	if _closed or _busy or not is_instance_valid(session) or actor <= 0 or _actors.has(actor) or _actors.size() >= MAX_ACTORS: return false
	for row: Dictionary in _actors.values():
		if row.session != null and row.session.get_ref() == session: return false
	_actors[actor] = {"session":weakref(session),"last":0,"receipts":[]}
	return true

## The host has already recovered the actor identity. This supplies no remote
## authentication. A live session must be retired before another can replace it.
func resume_actor(session: Object, actor: int) -> bool:
	if _closed or _busy or not is_instance_valid(session) or not _actors.has(actor) or _actor(session) != 0: return false
	var stream: Dictionary = _actors[actor]
	if stream.session != null and stream.session.get_ref() != null: return false
	stream.session = weakref(session)
	return true

func unbind_actor(session: Object) -> bool:
	if _closed or _busy: return false
	var actor := _actor(session)
	if actor == 0: return false
	_actors[actor].session = null
	return true
## Only expired, unbound principals may be forgotten. Retained reconnect and
## saved domain roles keep their receipt history until the owner retires them.
func retire_actor(actor:int)->bool:
	if _closed or _busy or not _actors.has(actor):return false
	var reference:WeakRef=_actors[actor].session
	if reference!=null and reference.get_ref()!=null:return false
	_actors.erase(actor);return true

func last_request(session: Object) -> int:
	var actor := _actor(session)
	return _actors[actor].last if actor != 0 else 0

func execute(session: Object, request: Command) -> Dictionary:
	if _closed or _busy or _faulted: return _refused("dispatcher_unavailable")
	var actor := _actor(session)
	if actor == 0 or request == null: return _refused("actor_unavailable")
	var packet := request.snapshot()
	if not packet.ok: return _refused("invalid_request")
	var stream: Dictionary = _actors[actor]
	if packet.id <= stream.last:
		for receipt: Dictionary in stream.receipts:
			if receipt.id == packet.id:
				return receipt.result.duplicate(true) if receipt.encoded == packet.encoded else _refused("conflicting_retry")
		return _refused("expired_retry")
	if packet.id != stream.last + 1: return _refused("skipped_request")
	if not _handlers.has(packet.operation): return _refused("operation_unavailable")
	var handler: Dictionary = _handlers[packet.operation]
	if not handler.call.is_valid() or not handler.revision.is_valid(): return _refused("provider_unavailable")
	var values: Array = [actor]; values.append_array(packet.arguments)
	if values.size() < handler.minimum or values.size() > handler.args.size(): return _refused("argument_count")
	for index in values.size():
		if handler.args[index].type != TYPE_NIL and typeof(values[index]) != handler.args[index].type: return _refused("argument_type")
	# Serial execution includes precondition, native commit, receipt and events.
	_busy = true
	var current: Variant = handler.revision.call()
	if not current is int or current != packet.revision:
		_busy = false; return _refused("stale_revision")
	var result: Variant = handler.call.callv(values)
	if handler.boolean:
		var after: Variant = handler.revision.call()
		if not result is bool or not after is int or after < current or (not result and after != current):
			result = null
		else:
			result = {"ok":true,"changed":after!=current,"revision":after} if result else _refused("handler_refused")
	if not _valid_result(result):
		# A broken trusted handler may already have changed state. Halt further
		# commands; pretending it was a safely retryable refusal could repeat it.
		_faulted = true; _busy = false; return _refused("invalid_handler_result")
	if result.ok:
		if stream.receipts.size() == RECEIPT_WINDOW: stream.receipts.pop_front()
		stream.last = packet.id
		stream.receipts.append({"id":packet.id,"encoded":packet.encoded,"result":result.duplicate(true)})
		if result.get("changed",false): committed.emit(actor,packet.operation,packet.id,result.duplicate(true))
	_busy = false
	return result.duplicate(true)

func close() -> bool:
	if _busy: return false
	_closed = true; _handlers.clear(); _actors.clear()
	return true

func _actor(session: Object) -> int:
	if not is_instance_valid(session): return 0
	for actor: int in _actors:
		if _actors[actor].session != null and _actors[actor].session.get_ref() == session: return actor
	return 0

static func _valid_result(result: Variant) -> bool:
	if not result is Dictionary or result.size() > 16 or not result.get("ok") is bool: return false
	if result.ok and (not result.get("revision") is int or result.revision < 0 or not result.get("changed",false) is bool): return false
	for key: Variant in result:
		if not key is String or key.length() > 64 or not Command.valid_argument(result[key]): return false
	return var_to_bytes(result).size() <= Command.MAX_PACKET_BYTES

static func _refused(reason: String) -> Dictionary:
	return {"ok":false,"reason":reason}
