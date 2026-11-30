# SPDX-License-Identifier: 0BSD
extends RefCounted
const ModelState=preload("model_state.gd")
var models:Array[RefCounted]=[]
var _scope:WeakRef
var _dispatcher:WeakRef
var _operations:Array[StringName]=[]
func prepare(context:RefCounted)->bool:
	_scope=weakref(context)
	var directory:String=get_script().resource_path.get_base_dir()
	var file:=FileAccess.open(directory.path_join("models.json"),FileAccess.READ)
	if file==null or file.get_length()>65536:return false
	var definitions:Variant=JSON.parse_string(file.get_as_text());file.close()
	if not definitions is Array or definitions.is_empty() or definitions.size()>8:return false
	for definition:Variant in definitions:
		if not definition is Dictionary:return false
		var model:RefCounted=create_model()
		if not model is ModelState:return false
		if not model.prepare_definition(definition,directory) or not model.identity.begins_with(context.package_id+"."):model.close();return false
		models.append(model)
		if not context.provide_state(model) or not context.provide("world.model",model.identity,model):return false
	return true
func activate()->bool:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	if scope==null:return false
	var world:RefCounted=scope.world
	_dispatcher=weakref(world.commands) if world!=null else null
	var owner:Node3D=world.component("structures") if world!=null else null
	for model:RefCounted in models:
		if owner!=null and not model.attach(owner):return false
		if world!=null:
			for handler:Callable in [model.place,model.erase]:
				if not world.commands.register(handler,model.revision,model.identity):return false
				_operations.append(StringName(model.identity+"."+String(handler.get_method())))
	return true
func quiesce()->bool:
	for model:RefCounted in models:
		if not model.quiesce():return false
	var dispatcher:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	return dispatcher==null or dispatcher.authority_idle()
func deactivate()->void:
	var dispatcher:RefCounted=_dispatcher.get_ref() if _dispatcher!=null else null
	if dispatcher!=null:
		for operation:StringName in _operations:dispatcher.unregister(operation)
	_operations.clear()
	for model:RefCounted in models:model.close()
	models.clear();_scope=null;_dispatcher=null

func create_model()->RefCounted:return ModelState.new()
