# SPDX-License-Identifier: 0BSD
extends RefCounted
const Population=preload("actor_population.gd")
var populations:Array[RefCounted]=[]
var _scope:WeakRef
var _dispatcher:WeakRef
var _operations:Array[StringName]=[]
func prepare(context:RefCounted)->bool:
	_scope=weakref(context)
	var directory:String=get_script().resource_path.get_base_dir()
	var file:=FileAccess.open(directory.path_join("profiles.json"),FileAccess.READ)
	if file==null or file.get_length()>65536:return false
	var definitions:Variant=JSON.parse_string(file.get_as_text());file.close()
	if not definitions is Array or definitions.is_empty() or definitions.size()>8:return false
	for definition:Variant in definitions:
		if not definition is Dictionary:return false
		var population:RefCounted=create_population()
		if not population is Population:return false
		if not population.prepare_definition(definition,directory) or not population.identity.begins_with(context.package_id+"."):population.close();return false
		populations.append(population)
		if context.world!=null:population.role=context.world.packages.role
		if not context.provide_state(population) or not context.provide("actor.profile",population.identity,population):return false
	return true
func activate()->bool:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope==null:return false
	var world:RefCounted=scope.world
	_dispatcher=weakref(world.commands) if world!=null else null
	var owner:Node3D=world.component("actors") if world!=null else null
	for population:RefCounted in populations:
		if owner!=null and not population.attach(owner):return false
		if world!=null:
			for handler:Callable in [population.spawn,population.order,population.erase]:
				if not world.commands.register(handler,population.revision,population.identity):return false
				_operations.append(StringName(population.identity+"."+String(handler.get_method())))
	return true
func quiesce()->bool:
	for population:RefCounted in populations:
		if not population.quiesce():return false
	var dispatcher:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	return dispatcher==null or dispatcher.authority_idle()
func deactivate()->void:
	var dispatcher:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if dispatcher!=null:
		for operation:StringName in _operations:dispatcher.unregister(operation)
	_operations.clear()
	for population:RefCounted in populations:population.close()
	populations.clear();_scope=null;_dispatcher=null

func create_population()->RefCounted:return Population.new()
