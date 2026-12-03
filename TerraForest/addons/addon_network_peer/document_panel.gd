# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Optional event-driven client view. The native document remains the source of
## geometry; the existing reflected operation remains the source of mutations.
const Command=preload("res://addons/tf_runtime/api/command.gd")
var _adapter:WeakRef
var _replica:WeakRef
var _document:WeakRef
var _pending:Command
var _intent_epoch:=0
var _draw_queued:=false
var _palette:RefCounted
var coordinates:Array[SpinBox]=[]
var material_picker:OptionButton
var add_button:Button
var erase_button:Button
var retry_button:Button
var discard_button:Button
var refresh_button:Button
var status:Label
var feedback:Label
var view:SubViewport
var preview:Node3D
var camera:Camera3D
func _init(adapter:RefCounted,replica:RefCounted,document:RefCounted)->void:
	_adapter=weakref(adapter);_replica=weakref(replica);_document=weakref(document)
func button(row:Node,label:String,action:Callable)->Button:
	var result:=Button.new();result.text=label;result.pressed.connect(action);row.add_child(result);return result
func _ready()->void:
	if _adapter.get_ref()==null or _replica.get_ref()==null or _document.get_ref()==null:queue_free();return
	add_theme_constant_override("separation",10)
	var heading:=Label.new();heading.text="Shared building document";heading.add_theme_font_size_override("font_size",24);add_child(heading)
	status=Label.new();add_child(status)
	var hint:=Label.new();hint.text="Edits appear after the authority commits them. A retained edit stays tied to the connection where it was created.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(hint)
	var row:=HBoxContainer.new();add_child(row)
	for axis:String in ["X ","Y ","Z "]:
		var field:=SpinBox.new();field.min_value=-4095;field.max_value=4095;field.step=1;field.prefix=axis;field.custom_minimum_size.x=125;row.add_child(field);coordinates.append(field)
	material_picker=OptionButton.new()
	for label:String in ["Brick","Wood","Concrete","Metal"]:material_picker.add_item(label)
	row.add_child(material_picker)
	add_button=button(row,"Add / replace",func():edit(false));erase_button=button(row,"Erase",func():edit(true))
	var recovery:=HBoxContainer.new();add_child(recovery)
	retry_button=button(recovery,"Retry retained edit",retry_pending);discard_button=button(recovery,"Discard retained edit",discard_pending)
	refresh_button=button(recovery,"Refresh document",func():_replica.get_ref().resynchronize())
	feedback=Label.new();feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(feedback)
	var canvas:=TextureRect.new();canvas.custom_minimum_size=Vector2(640,390);canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL;canvas.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;add_child(canvas)
	view=SubViewport.new();view.size=Vector2i(960,540);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(view);canvas.texture=view.get_texture()
	preview=ClassDB.instantiate("NativeBlockWorld");preview.set_collision_radius(0);preview.set_process(false);view.add_child(preview)
	preview.set_texture_set(ProjectSettings.get_setting("structures/material_set","original"))
	camera=Camera3D.new();camera.far=16000;view.add_child(camera)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-50,-30,0);view.add_child(light)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.035,.06,.075);environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.55;view.add_child(environment)
	_palette=_document.get_ref().material_catalog()
	if _palette!=null:_palette.changed.connect(_palette_changed)
	_adapter.get_ref().receipt.connect(_receipt);_adapter.get_ref().stopped.connect(_stopped)
	_replica.get_ref().updated.connect(_refresh);_replica.get_ref().unavailable.connect(_unavailable)
	visibility_changed.connect(_draw);set_process(false);_refresh()
func edit(erase:bool)->void:
	var adapter:RefCounted=_adapter.get_ref();var replica:RefCounted=_replica.get_ref();var document:RefCounted=_document.get_ref()
	if adapter==null or replica==null or document==null or not replica.ready or _pending!=null:return
	var position:=Vector3(coordinates[0].value,coordinates[1].value,coordinates[2].value)
	var word:int=0 if erase else document.document.encode_block(1,0,material_picker.selected)
	# Capture this intent's epoch exactly once. Reconnection cannot update it.
	_intent_epoch=replica.authority_epoch()
	_pending=Command.new(adapter.last_request+1,replica.operation(),[position,word],replica.revision)
	retry_pending()
func retry_pending()->void:
	var replica:RefCounted=_replica.get_ref()
	if _pending==null or replica==null:return
	feedback.text="Waiting for the authority…" if replica.submit(_pending,_intent_epoch) else "This edit could not be sent. Review the connection and retained edit."
	_controls()
func discard_pending()->void:
	var replica:RefCounted=_replica.get_ref()
	if replica!=null and replica.ready and _intent_epoch==replica.authority_epoch():return
	_pending=null;_intent_epoch=0;feedback.text="Retained edit discarded. The document is unchanged.";_controls()
func _receipt(id:int,result:Dictionary)->void:
	var replica:RefCounted=_replica.get_ref()
	if _pending==null or replica==null or id!=_pending.request_id or _intent_epoch!=replica.authority_epoch():return
	_pending=null;_intent_epoch=0
	if result.ok:feedback.text="Edit committed."
	elif result.get("reason")=="author_unavailable":feedback.text="This document is owned by another author."
	elif result.get("reason")=="stale_revision":feedback.text="The document changed. Review it and create a new edit."
	else:feedback.text="The authority refused this edit."
	_controls()
func _controls()->void:
	if add_button==null:return
	var replica:RefCounted=_replica.get_ref();var document:RefCounted=_document.get_ref()
	var available:bool=replica!=null and replica.ready and document!=null and is_instance_valid(document.document)
	add_button.disabled=not available or _pending!=null;erase_button.disabled=add_button.disabled
	retry_button.disabled=not available or _pending==null or _intent_epoch!=replica.authority_epoch()
	discard_button.disabled=_pending==null or (available and _intent_epoch==replica.authority_epoch())
	refresh_button.disabled=not available or _pending!=null
	status.text="Connected · current authority document" if available else "Waiting for connection and complete document…"
	if available and _pending!=null and _intent_epoch!=replica.authority_epoch():feedback.text="An edit from the earlier connection is retained. Discard it before creating a new edit."
func _refresh(_revision:int=0)->void:
	_controls()
	var document:RefCounted=_document.get_ref()
	if document==null or preview==null or not is_instance_valid(document.document):return
	preview.restore_snapshot(document.capture_preview());preview.set_process(false)
	if _palette!=null:_palette.apply_to(preview)
	var bounds:AABB=document.document_stats().bounds
	if bounds.size==Vector3.ZERO:bounds=AABB(Vector3(-2,0,-2),Vector3(4,4,4))
	var center:=bounds.get_center();var distance:=clampf(bounds.size.length()*.9,6,8000)
	camera.position=center+Vector3(.6,.7,.8)*distance;camera.look_at(center);_draw()
func _stopped(_reason:String)->void:_controls()
func _unavailable(_reason:String)->void:_controls()
func _palette_changed()->void:
	if _palette!=null and preview!=null:_palette.apply_to(preview);_draw()
func _draw()->void:
	if view==null:return
	if not is_visible_in_tree():view.render_target_update_mode=SubViewport.UPDATE_DISABLED;return
	if not _draw_queued:_draw_queued=true;_render.call_deferred()
func _render()->void:
	_draw_queued=false
	if not is_visible_in_tree() or preview==null:return
	preview.flush_bakes();preview.set_process(false);view.render_target_update_mode=SubViewport.UPDATE_ONCE
func _exit_tree()->void:
	if _palette!=null and _palette.changed.is_connected(_palette_changed):_palette.changed.disconnect(_palette_changed)
	var adapter:RefCounted=_adapter.get_ref();var replica:RefCounted=_replica.get_ref()
	if adapter!=null:
		if adapter.receipt.is_connected(_receipt):adapter.receipt.disconnect(_receipt)
		if adapter.stopped.is_connected(_stopped):adapter.stopped.disconnect(_stopped)
	if replica!=null:
		if replica.updated.is_connected(_refresh):replica.updated.disconnect(_refresh)
		if replica.unavailable.is_connected(_unavailable):replica.unavailable.disconnect(_unavailable)
