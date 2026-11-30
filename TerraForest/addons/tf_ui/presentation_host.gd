# SPDX-License-Identifier: 0BSD
extends Control
## Scene ownership changes only on explicit selection/package lifecycle events.
## Simulation and the persistent WorldSession do not belong to the chosen view.
const Manifest=preload("res://addons/tf_runtime/engine/package_manifest.gd")
signal fallback_changed(visible:bool)
var requested:=""
var selected:=""
var view:Control
var errors:Array[String]=[]
var _host:WeakRef
var _session:WeakRef
var _busy:=false
var _closed:=false
func bind(packages:RefCounted,session:Node)->bool:
	if _host!=null or _closed:return false
	_host=weakref(packages);_session=weakref(session) if session!=null else null
	mouse_filter=Control.MOUSE_FILTER_IGNORE;set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	packages.changed.connect(_refresh);return true
func choices()->Array[Dictionary]:
	var result:Array[Dictionary]=[];var host:RefCounted=_host.get_ref() if _host!=null else null
	if host==null:return result
	for module:Dictionary in host.manifests():
		if module.role not in ["client","shared"]:continue
		for descriptor:Dictionary in module.providers.values():
			if descriptor.capability=="presentation.scene":result.append(descriptor)
	result.sort_custom(func(a:Dictionary,b:Dictionary):return a.id<b.id);return result
func select(identity:String)->bool:
	if _closed or _busy:return false
	if identity.is_empty():requested="";_clear();return true
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host==null:return false
	for definition:Dictionary in choices():
		if definition.id!=identity:continue
		if not host.is_trusted(definition.module):return false
		_busy=true
		var activated:Dictionary=host.activate(definition.module)
		var ok:bool=activated.ok and _replace(definition)
		_busy=false
		if ok:requested=identity
		return ok
	return false
func _replace(definition:Dictionary)->bool:
	if selected==definition.id and is_instance_valid(view):return true
	var path:Variant=definition.get("scene")
	if not path is String or not Manifest.local_path(path) or path.get_extension() not in ["tscn","scn"]:return false
	var resource:Resource=load(definition.manifest.get_base_dir().path_join(path))
	if not resource is PackedScene:return false
	var instance:Node=resource.instantiate()
	if not instance is Control:instance.free();return false
	var session:Node=_session.get_ref() if _session!=null else null
	if instance.has_method("bind_session") and instance.bind_session(session)!=true:instance.free();return false
	_clear(false);view=instance;selected=definition.id
	add_child(view);view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fallback_changed.emit(false);return true
func _clear(fallback:bool=true)->void:
	if is_instance_valid(view):
		var focused:Control=view.get_viewport().gui_get_focus_owner() if view.is_inside_tree() else null
		if focused!=null and (focused==view or view.is_ancestor_of(focused)):focused.release_focus()
		view.process_mode=Node.PROCESS_MODE_DISABLED;view.hide();view.free()
	view=null;selected=""
	if fallback:fallback_changed.emit(true)
func _refresh(_revision:int)->void:
	if _busy or _closed:return
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host==null:_clear();return
	for entry:Dictionary in host.entries("presentation.scene"):
		if entry.id==requested and host.is_trusted(entry.module):
			if not _replace(entry):errors.append("Presentation refused: "+entry.id);_clear()
			return
	if not selected.is_empty():_clear()
func close()->void:
	if _closed:return
	_closed=true
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host!=null and host.changed.is_connected(_refresh):host.changed.disconnect(_refresh)
	_clear(false);_host=null;_session=null
func _exit_tree()->void:close()
