# SPDX-License-Identifier: 0BSD
extends VBoxContainer
var _session:WeakRef
var address:=LineEdit.new()
var port:=SpinBox.new()
var capacity:=SpinBox.new()
var token:=LineEdit.new()
var retained:=SpinBox.new()
var message:=Label.new()
var status:=Label.new()
var domain:=OptionButton.new()
var domain_principal:=SpinBox.new()
var domain_role:=SpinBox.new()
func _init(session:RefCounted)->void:_session=weakref(session)
func field(title:String,control:Control)->void:
	var label:=Label.new();label.text=title;add_child(label);add_child(control)
func action(title:String,callback:Callable)->Button:
	var button:=Button.new();button.text=title
	button.pressed.connect(func():preload("res://addons/world_runtime/action_log.gd").record("ui.session_action",{"action":title}))
	button.pressed.connect(callback);add_child(button);return button
func _ready()->void:
	add_child(status)
	address.text="127.0.0.1";field("Server address",address)
	port.min_value=1024;port.max_value=65535;port.value=29871;field("Port",port)
	capacity.min_value=1;capacity.max_value=8;capacity.value=3;field("Prepared player slots (including listen host)",capacity)
	action("Host this world",_host)
	token.placeholder_text="One-use host invitation";field("Invitation",token)
	action("Join prepared checkpoint",_join)
	action("Create player invitation",_grant)
	if OS.get_name()=="Windows":action("Open local test client",_open_local_client)
	retained.min_value=0;retained.max_value=2147483647;field("Retained principal to reconnect (0 creates a player)",retained)
	field("Optional shared domain",domain)
	domain_principal.min_value=1;domain_principal.max_value=2147483647;domain_principal.value=1001;field("Admitted principal for domain access",domain_principal)
	domain_role.min_value=0;domain_role.max_value=2147483647;field("Saved domain role to resume (0 grants a new role)",domain_role)
	action("Grant domain access",_grant_domain)
	action("Leave session",func()->void:
		var session:RefCounted=_session.get_ref()
		if session!=null and not session.stop():message.text="Wait for the current publication to finish")
	message.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(message)
	var session:RefCounted=_session.get_ref()
	if session!=null:session.changed.connect(_refresh)
	_refresh()
func _host()->void:
	var session:RefCounted=_session.get_ref()
	if session==null:return
	var context:RefCounted=session._context();var scene:Node=context.scene if context!=null else null
	if scene!=null and not scene.terrain.backend.temporary:
		var loader:Node=get_tree().root.get_node_or_null("WorldSession")
		if loader==null or not await loader.checkpoint_session_view(scene):
			message.text="World checkpoint did not complete"
			preload("res://addons/world_runtime/action_log.gd").record("session.host_refused",{"reason":message.text})
			return
		scene.shutdown_requested=false
	var result:Dictionary=session.host_world(get_tree().root,int(port.value),int(capacity.value),address.text.strip_edges())
	message.text="Hosting verified world" if result.ok else result.reason
func _join()->void:
	var session:RefCounted=_session.get_ref()
	if session==null:return
	var result:Dictionary=session.join(get_tree().root,int(port.value),token.text.strip_edges(),address.text.strip_edges())
	message.text=result.get("status","Connecting…") if result.ok else result.reason
func _grant()->void:
	var session:RefCounted=_session.get_ref()
	if session==null:return
	var result:Dictionary=session.grant_player(int(retained.value))
	if result.ok:token.text=result.token;message.text="Principal %d · entity %d · generation %d · invite %ds"%[result.principal,result.entity,result.generation,int(result.expires_in_ms/1000)]
	else:message.text=result.reason
func _open_local_client()->void:
	var loader:Node=get_tree().root.get_node_or_null("WorldSession")
	if loader==null:return
	var result:Dictionary=loader.open_local_test_client();message.text=result.reason
func _refresh()->void:
	var session:RefCounted=_session.get_ref()
	if session==null:return
	status.text="%s · player %d · %d peers"%[session.mode,session.entity,session.roster().size()]
	if session.mode=="joined" and not session.stats().view_ready:status.text="Waiting for the committed world view"
	var choices:PackedStringArray=session.domain_choices()
	if choices.size()!=domain.item_count:
		domain.clear()
		for identity:String in choices:domain.add_item(identity)
	if not session.last_error.is_empty():message.text=session.last_error
func _grant_domain()->void:
	var session:RefCounted=_session.get_ref()
	if session==null or domain.selected<0:return
	var result:Dictionary=session.grant_domain(int(domain_principal.value),domain.get_item_text(domain.selected),int(domain_role.value))
	message.text="Negotiating scoped domain access…" if result.ok else result.reason
func _exit_tree()->void:
	var session:RefCounted=_session.get_ref()
	if session!=null and session.changed.is_connected(_refresh):session.changed.disconnect(_refresh)
