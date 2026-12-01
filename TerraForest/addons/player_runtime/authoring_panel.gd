# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Optional UI contributions follow active provider objects. Unchanged tools keep
## their current controls; revoked providers lose their owned view automatically.
var _host:WeakRef
var tools:Dictionary={}
var empty:=Label.new()
func bind(host:RefCounted)->void:
	_host=weakref(host);empty.text="No authoring addons are active.";add_child(empty);host.changed.connect(_refresh);visibility_changed.connect(_visible);_refresh(0)
func _ready()->void:_refresh(0)
func _visible()->void:
	if is_visible_in_tree():_refresh(0)
func _refresh(_revision:int)->void:
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host==null:return
	var active:Dictionary={}
	for entry:Dictionary in host.entries("editor.tool"):
		if entry.get("value") is Object and entry.value.has_method("create_panel"):active[entry.id]=entry.value
	for identity:String in tools.keys():
		if active.get(identity)!=tools[identity].provider:tools[identity].control.queue_free();tools.erase(identity)
	for identity:String in active:
		if tools.has(identity) or not is_visible_in_tree():continue
		var control:Variant=active[identity].create_panel()
		if control is Control and not control.is_inside_tree():add_child(control);tools[identity]={"provider":active[identity],"control":control}
	empty.visible=active.is_empty()
func _exit_tree()->void:
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host!=null and host.changed.is_connected(_refresh):host.changed.disconnect(_refresh)
	tools.clear();_host=null
func request_close(accepted:Callable)->bool:
	for entry:Dictionary in tools.values():
		if is_instance_valid(entry.control) and entry.control.has_method("request_close") and not entry.control.request_close(accepted):return false
	return true
func open_asset(asset:Resource)->Dictionary:
	_refresh(0)
	for entry:Dictionary in tools.values():
		if is_instance_valid(entry.control) and entry.control.has_method("request_asset"):
			entry.control.request_asset(asset);return {"ok":true}
	return {"ok":false,"reason":"Activate an authoring addon that supports structural prefabs."}
