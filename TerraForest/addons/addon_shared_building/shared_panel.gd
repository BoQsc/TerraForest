# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Only scene/UI coordination. Activation itself creates no panel or network pump.
var session:RefCounted
var workspace:Control
var port:SpinBox
var token:LineEdit
var invitation:LineEdit
var writer:OptionButton
var status:Label
var feedback:Label
var host_button:Button
var join_button:Button
var leave_button:Button
var invite_button:Button
var writer_button:Button
var site_button:Button
var materials:Label
var _admission:HBoxContainer
var _connection:HBoxContainer
func _init(value:RefCounted)->void:session=value
func button(row:Node,label:String,action:Callable,node_name:String)->Button:
	var control:=Button.new();control.text=label;control.name=node_name;control.pressed.connect(action);row.add_child(control);return control
func _ready()->void:
	status=Label.new();status.name="SessionStatus";add_child(status)
	var connection:=HBoxContainer.new();add_child(connection)
	_connection=connection
	var caption:=Label.new();caption.text="Port";connection.add_child(caption)
	port=SpinBox.new();port.min_value=1024;port.max_value=65535;port.value=7861;port.name="SessionPort";connection.add_child(port)
	host_button=button(connection,"Host",_host,"HostSession")
	token=LineEdit.new();token.placeholder_text="Invite";token.name="SessionInvite";token.size_flags_horizontal=Control.SIZE_EXPAND_FILL;connection.add_child(token)
	join_button=button(connection,"Join",_join,"JoinSession")
	leave_button=button(connection,"Leave",func():tell({"ok":session.leave()}),"LeaveSession")
	var admission:=HBoxContainer.new();add_child(admission)
	_admission=admission
	invite_button=button(admission,"Create invite",_invite,"GrantBuilder")
	invitation=LineEdit.new();invitation.editable=false;invitation.placeholder_text="Invite for the next builder";invitation.name="GrantedInvite";invitation.size_flags_horizontal=Control.SIZE_EXPAND_FILL;admission.add_child(invitation)
	writer=OptionButton.new();writer.name="SessionWriter";admission.add_child(writer)
	writer_button=button(admission,"Set writer",_writer,"GrantWriter")
	site_button=button(admission,"Grant Construction selection",func():tell(session.grant_site()),"GrantSite")
	materials=Label.new();materials.name="SharedMaterials";materials.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(materials)
	feedback=Label.new();feedback.name="SessionFeedback";feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(feedback)
	session.changed.connect(_refresh);session.binding_changed.connect(_bind);session.connection_failed.connect(_connection_failed)
	_bind();set_process(false)
func tell(result:Dictionary)->void:
	feedback.text=(result.get("status","Waiting for host…") if result.get("pending",false) else "Done") if result.get("ok",false) else str(result.get("reason","Session busy")).replace("_"," ").capitalize()
	_refresh()
func _connection_failed(reason:String)->void:tell({"ok":false,"reason":reason})
func _host()->void:tell(session.host(get_tree().root,int(port.value)))
func _join()->void:tell(session.join(get_tree().root,int(port.value),token.text.strip_edges()))
func _invite()->void:
	var selected:int=writer.get_item_metadata(writer.selected) if writer.selected>=0 else 1
	var result:Dictionary=session.grant_builder(selected if selected>1 else 0)
	if result.get("ok",false):invitation.text=result.token
	tell(result)
func _writer()->void:
	if writer.selected>=0:tell(session.transfer_writer(writer.get_item_metadata(writer.selected)))
func _bind()->void:
	var document:RefCounted=session.projected_document() if session.mode==session.Mode.CLIENT else session.authoritative_document()
	if is_instance_valid(workspace) and workspace.session==document:_refresh();return
	if is_instance_valid(workspace):workspace.hide();workspace.queue_free()
	workspace=session.create_workspace()
	if workspace!=null:add_child(workspace)
	_refresh()
func _refresh()->void:
	if status==null:return
	var hosting:bool=session.mode==session.Mode.HOST;var idle:bool=session.mode==session.Mode.IDLE
	var writer_name:String="Host" if session.writer_actor==1 else "Builder "+str(session.writer_actor)
	status.text="Local draft" if idle else ("Hosting · Writer: " if hosting else "Connected as Builder "+str(session.local_actor())+" · Writer: ")+writer_name
	if not idle and not hosting and session._game_readonly:status.text="Read-only shared view · Writer: "+writer_name
	if not idle and not hosting and (session.replication()==null or not session.replication().ready):status.text="Synchronizing shared view…"
	_admission.visible=hosting
	_connection.visible=not session.game_bound();invite_button.visible=not session.game_bound();invitation.visible=not session.game_bound()
	host_button.disabled=not idle;join_button.disabled=not idle;leave_button.disabled=idle;port.editable=idle;token.editable=idle
	# The same control also readmits a selected existing builder at capacity.
	# The authority owns capacity/admission; do not duplicate that rule in the UI.
	invite_button.disabled=not hosting
	writer_button.disabled=not hosting;writer.disabled=not hosting
	site_button.disabled=not hosting
	var inventory:RefCounted=session.materials_view()
	if inventory==null:materials.text="Host materials · select and grant a Construction site"
	else:
		var totals:Dictionary={}
		for slot:Dictionary in inventory.snapshot().slots:
			if slot.item>0:totals[slot.item]=totals.get(slot.item,0)+slot.count
		var labels:=PackedStringArray()
		for id:int in totals:labels.append(preload("res://addons/player_runtime/item_catalog.gd").item_name(id)+" × "+str(totals[id]))
		materials.text="Host materials · "+(", ".join(labels) if not labels.is_empty() else "empty")
	writer.clear()
	for actor:int in session.builders():
		writer.add_item("Host" if actor==1 else "Builder "+str(actor));writer.set_item_metadata(writer.item_count-1,actor)
		if actor==session.writer_actor:writer.select(writer.item_count-1)
func request_asset(asset:Resource)->void:
	if is_instance_valid(workspace):workspace.request_asset(asset)
func request_close(accepted:Callable)->bool:
	if session.mode!=session.Mode.IDLE and session.local_actor()!=session.writer_actor:return true
	return workspace==null or workspace.request_close(accepted)
func _exit_tree()->void:
	if session!=null:
		if session.changed.is_connected(_refresh):session.changed.disconnect(_refresh)
		if session.binding_changed.is_connected(_bind):session.binding_changed.disconnect(_bind)
		if session.connection_failed.is_connected(_connection_failed):session.connection_failed.disconnect(_connection_failed)
