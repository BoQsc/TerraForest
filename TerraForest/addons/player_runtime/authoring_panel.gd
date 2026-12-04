# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Discover actual editor providers. One tool retains its original layout;
## multiple tools get lazy tabs without losing their separately owned drafts.
var _host:WeakRef
var tools:Dictionary={}
var empty:=Label.new()
var _tabs:TabContainer
var _refreshing:=false
var capabilities:=PackedStringArray(["editor.tool","editor.session"])
func bind(host:RefCounted)->void:
	_host=weakref(host);empty.text="No authoring addons are active.";add_child(empty);host.changed.connect(_refresh);visibility_changed.connect(_visible);_refresh(0)
func _ready()->void:_refresh(0)
func _visible()->void:
	if is_visible_in_tree():_refresh(0)
func _slot(identity:String,provider:Object)->VBoxContainer:
	var slot:=VBoxContainer.new();slot.set_meta("provider_id",identity)
	slot.name=provider.title() if provider.has_method("title") else identity
	return slot
func _ensure(identity:String)->void:
	if not tools.has(identity) or is_instance_valid(tools[identity].control):return
	var entry:Dictionary=tools[identity]
	var control:Variant=entry.provider.create_panel()
	if control is Control and not control.is_inside_tree():
		entry.control=control
		if is_instance_valid(entry.slot):entry.slot.add_child(control)
		else:add_child(control)
func _selected(_index:int)->void:
	if _refreshing or not is_instance_valid(_tabs):return
	var slot:Control=_tabs.get_current_tab_control()
	if slot!=null:_ensure(slot.get_meta("provider_id",""))
func _refresh(_revision:int)->void:
	var host:RefCounted=_host.get_ref() if _host!=null else null
	if host==null:return
	var active:Dictionary={}
	for capability:String in capabilities:
		for entry:Dictionary in host.entries(capability):
			if entry.get("value") is Object and entry.value.has_method("create_panel"):active[entry.id]=entry.value
	_refreshing=true
	for identity:String in tools.keys():
		if active.get(identity)==tools[identity].provider:continue
		var entry:Dictionary=tools[identity]
		if is_instance_valid(entry.slot):entry.slot.queue_free()
		elif is_instance_valid(entry.control):entry.control.queue_free()
		tools.erase(identity)
	empty.visible=active.is_empty()
	if not is_visible_in_tree():_refreshing=false;return
	if active.size()>1 and _tabs==null:
		_tabs=TabContainer.new();_tabs.name="AuthoringTools";_tabs.size_flags_vertical=Control.SIZE_EXPAND_FILL;add_child(_tabs);_tabs.tab_changed.connect(_selected)
		for identity:String in tools:
			var entry:Dictionary=tools[identity];var slot:=_slot(identity,entry.provider);entry.slot=slot;_tabs.add_child(slot)
			if is_instance_valid(entry.control):entry.control.reparent(slot)
	for identity:String in active:
		if tools.has(identity):continue
		var slot:Control=_slot(identity,active[identity]) if _tabs!=null else null
		tools[identity]={"provider":active[identity],"control":null,"slot":slot}
		if slot!=null:_tabs.add_child(slot)
		else:_ensure(identity)
	_refreshing=false
	if _tabs!=null:_selected(_tabs.current_tab)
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
	if _tabs!=null:
		var slot:Control=_tabs.get_current_tab_control()
		if slot!=null:
			var identity:String=slot.get_meta("provider_id","");_ensure(identity)
			if tools.has(identity) and is_instance_valid(tools[identity].control) and tools[identity].control.has_method("request_asset"):
				tools[identity].control.request_asset(asset);return {"ok":true}
	for entry:Dictionary in tools.values():
		if is_instance_valid(entry.control) and entry.control.has_method("request_asset"):
			entry.control.request_asset(asset);return {"ok":true}
	return {"ok":false,"reason":"Activate an authoring addon that supports structural prefabs."}
