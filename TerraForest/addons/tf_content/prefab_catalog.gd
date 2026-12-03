# SPDX-License-Identifier: 0BSD
extends RefCounted
## Event-driven projection. Leases protect definitions during owned export jobs;
## placed blocks/models remain owned by the existing native world stores.
signal changed
const Definition=preload("prefab_definition.gd")
var _scope:WeakRef
var _choices:Array[Dictionary]=[]
var _leases:Dictionary={}
var _next:=0
var _guard:Callable
func prepare(context:RefCounted)->bool:
	_scope=weakref(context)
	if context.world!=null and not context.subscribe(context.world.packages.changed,_refresh):return false
	return context.provide("prefab.catalog",context.package_id,self)
func activate()->bool:_refresh();return true
func _refresh(_revision:int=0)->void:
	var context:RefCounted=_scope.get_ref() if _scope!=null else null
	if context==null or context.cancelled:return
	_choices=_source_choices(context)
	# Host changed is emitted after its transaction has ended. Registration during
	# activate is intentionally refused by the host; retry on committed change.
	if context.world!=null and not _guard.is_valid():
		var reference:=weakref(self)
		var probe:=func(closure:Array)->bool:
			var catalog:RefCounted=reference.get_ref()
			return catalog==null or catalog.removal_ready(closure)
		if context.world.packages.guard_removal(probe):_guard=probe
	changed.emit()
func _source_choices(context:RefCounted)->Array[Dictionary]:
	var choices:Array[Dictionary]=[];var seen:Dictionary={}
	for entry:Dictionary in context.entries("prefab.source"):
		if not entry.get("value") is Resource:continue
		var identity:String=entry.value.get_meta("tf_variant_id","")
		if seen.has(identity):continue
		seen[identity]=true;choices.append({"id":identity,"asset":entry.value,"package":entry.module})
	return choices
func choices()->Array[Dictionary]:return _choices.duplicate()
func acquire(definitions:Array[Dictionary])->int:
	var owners:Array[String]=[]
	# Reuse the exporter's admitted immutable inspection records. Ownership is
	# derived once alongside native validation, before any worker is started.
	for definition:Dictionary in definitions:
		for owner:String in definition.requires:
			if not owner in owners:owners.append(owner)
	for choice:Dictionary in _choices:
		for definition:Dictionary in definitions:
			if choice.id==definition.id and not choice.package in owners:owners.append(choice.package)
	_next+=1;_leases[_next]=owners;return _next
func release(token:int)->void:_leases.erase(token)
func uses_packages(asset:Resource,closure:Array)->bool:
	for choice:Dictionary in _choices:
		if choice.id==asset.get_meta("tf_variant_id","") and choice.package in closure:return true
	var context:RefCounted=_scope.get_ref() if _scope!=null else null
	var inspected:Dictionary=Definition.inspect(asset,Definition.models(context))
	if inspected.ok:
		for owner:String in inspected.requires:
			if owner in closure:return true
	return false
func removal_ready(closure:Array)->bool:
	for owners:Array in _leases.values():
		for owner:String in owners:
			if owner in closure:return false
	return true
func quiesce()->bool:return _leases.is_empty()
func deactivate()->void:
	_choices.clear();_leases.clear();_scope=null;_guard=Callable()
