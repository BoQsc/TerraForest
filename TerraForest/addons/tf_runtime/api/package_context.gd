# SPDX-License-Identifier: 0BSD
extends RefCounted
const StateProvider = preload("state_provider.gd")
## One activation's owned registrations and callbacks. A retained context becomes
## cancelled on disable; its old callbacks can never reach a later activation.
var package_id: String
var generation: int
var cancelled := false
## The actual session services are reflected from their defining object. Resolve
## them through this activation; do not retain a strong world reference in an
## addon. Standalone hosts and cancelled/closed scopes resolve to null.
var world: RefCounted:
	get:
		var host: Variant = _host.get_ref()
		return host._world.get_ref() if not cancelled and host != null and host._world != null else null
var _host: WeakRef
var _published := false
var _accepting := true
var _providers: Dictionary = {}
var _subscriptions: Array[Dictionary] = []
var _states: Array[RefCounted] = []

func _init(host: RefCounted, identity: String, epoch: int) -> void:
	_host = weakref(host); package_id = identity; generation = epoch

## Register a real provider object or a data descriptor. The object itself supplies
## reflected methods, properties and signals; no separate API declaration exists.
func provide(capability: String, identity: String, value: Variant) -> bool:
	if cancelled or not _accepting or _providers.size() >= 32: return false
	var host: Variant = _host.get_ref()
	if host == null or not host.valid_provider(capability, identity, value): return false
	var key := capability + ":" + identity
	if _providers.has(key): return false
	_providers[key] = {"capability": capability, "id": identity, "module": package_id, "value": value.duplicate(true) if value is Dictionary else value}
	return true

func entries(capability: String) -> Array[Dictionary]:
	var host: Variant = _host.get_ref()
	return host._context_entries(capability) if not cancelled and host != null else []

func provide_state(provider: RefCounted) -> bool:
	var host: Variant = _host.get_ref()
	if cancelled or not _accepting or _states.size() >= 32 or host == null or host.saves == null: return false
	if not provider is StateProvider: return false
	if not provider.identity.begins_with(package_id + "."): return false
	for present: RefCounted in _states:
		if present.identity == provider.identity: return false
	_states.append(provider)
	return true

## Subscriptions stay disconnected until the whole activation commits. Only
## signals owned by a live object and valid callables can enter the scope.
func subscribe(event: Signal, callback: Callable) -> bool:
	if cancelled or not _accepting or _subscriptions.size() >= 256 or event.is_null() or not callback.is_valid(): return false
	var emitter := event.get_object()
	if not is_instance_valid(emitter): return false
	var arguments := -1
	for definition: Dictionary in emitter.get_signal_list():
		if definition.name == event.get_name(): arguments = definition.args.size(); break
	if arguments < 0 or arguments > 8: return false
	var reference := weakref(self)
	# The real signal supplies arity; no parallel event-schema definition. Bound
	# callbacks support ordinary Godot signals (zero through eight arguments).
	var guarded := func(a: Variant = null, b: Variant = null, c: Variant = null, d: Variant = null, e: Variant = null, f: Variant = null, g: Variant = null, h: Variant = null):
		var context: Variant = reference.get_ref()
		if context != null and context._published and not context.cancelled and callback.is_valid(): callback.callv([a, b, c, d, e, f, g, h].slice(0, arguments))
	_subscriptions.append({"signal": event, "callback": guarded})
	return true

## Freeze prepared registrations before restoration and activation callbacks.
func _seal() -> void:
	_accepting = false

func _commit() -> void:
	_accepting = false
	_published = true
	for subscription: Dictionary in _subscriptions:
		var event: Signal = subscription.signal
		if not event.is_null(): event.connect(subscription.callback)

func _revoke() -> void:
	cancelled = true; _published = false; _accepting = false
	for subscription: Dictionary in _subscriptions:
		var event: Signal = subscription.signal
		if not event.is_null() and event.is_connected(subscription.callback): event.disconnect(subscription.callback)
	_subscriptions.clear(); _providers.clear(); _states.clear()
