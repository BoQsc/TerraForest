# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Event-driven view of the exact native document bytes. No generation loops,
## gameplay input interception, duplicate history or continuously rendered view.
var session:RefCounted
var _router:Callable
var _completion:Object
var _pending_operation:StringName
var _pending_method:StringName
var _after_operation:Callable
var view:SubViewport
var preview:Node3D
var camera:Camera3D
var canvas:TextureRect
var coordinates:Array[SpinBox]=[]
var material_picker:OptionButton
var status:Label
var palette:RefCounted
var pivot:=Vector3(3,0,3)
var yaw:=.65
var distance:=12.0
var source_picker:OptionButton
var variant_name:LineEdit
var feedback:Label
var inspector:Label
var parts:ItemList
var objects:OptionButton
var mode:OptionButton
var shape:OptionButton
var size_fields:Array[SpinBox]=[]
var offset_fields:Array[SpinBox]=[]
var pose_fields:Array[SpinBox]=[]
var turns:SpinBox
var part_controls:VBoxContainer
var model_root:Node3D
var save_button:Button
var place_button:Button
var last_saved:Resource
var _buffers_hash:=-1
var _was_complete:=false
var _pending:Callable
var _closing:=false
var _choice:ConfirmationDialog
var _floor:MeshInstance3D
var _draw_queued:=false
var _export_dialog:ConfirmationDialog
var _export_variants:ItemList
var _export_id:LineEdit
var _export_version:LineEdit
var _export_path:LineEdit
var _export_rights:CheckBox
var _export_result:Dictionary={}
var _install_export:Button
var _repeat_dialog:ConfirmationDialog
var _repeat_size:Array[SpinBox]=[]
var _repeat_step:Array[SpinBox]=[]
var _repeat_summary:Label
var _repeat_selection:PackedInt32Array
var _repeat_revision:=-1
var _build_dialog:ConfirmationDialog
var _build_mode:OptionButton
var _build_hint:Label
var _build_button:Button
var _build_revision:=-1
var _building:=false
var _object_scales:Array[Vector3]=[]
var _draft_bounds:AABB
var _elevation:=.7
func fields(row:Node,prefixes:Array,low:float,high:float,step:float=1)->Array[SpinBox]:
	var result:Array[SpinBox]=[]
	for prefix:String in prefixes:
		var field:=SpinBox.new();field.min_value=low;field.max_value=high;field.step=step;field.prefix=prefix;field.custom_minimum_size.x=72;row.add_child(field);result.append(field)
	return result
func tell(result:Dictionary)->void:
	feedback.text="Waiting for host" if result.get("pending",false) else (result.get("reason","") if not result.get("ok",false) else "Done")
func _init(document:RefCounted,router:Callable=Callable(),completion:Object=null)->void:
	session=document;_router=router;_completion=completion
func _invoke(handler:Callable,arguments:Array)->Variant:
	if not _pending_operation.is_empty():return {"ok":false,"reason":"Waiting for host"}
	var result:Variant
	if _router.is_valid():result=_router.call(handler,arguments)
	else:
		var values:Array=[session.owner_actor];values.append_array(arguments);result=handler.callv(values)
	if result is Dictionary and result.get("pending",false):
		_pending_operation=result.get("operation",&"");_pending_method=handler.get_method()
	return result
func _settled(operation:StringName,result:Dictionary)->void:
	if operation!=_pending_operation:return
	var method:=_pending_method;_pending_operation=&"";_pending_method=&""
	if method in [session.open_source.get_method(),session.open_asset.get_method(),session.open_selection.get_method(),session.new_scene.get_method()]:_opened(result)
	elif method==session.save_variant.get_method():
		if _saved_result(result) and _pending.is_valid():
			var callback:=_pending;_pending=Callable();callback.call()
	else:tell(result)
	var continuation:=_after_operation;_after_operation=Callable()
	if result.get("ok",false) and continuation.is_valid():continuation.call()
func _continue_after(result:Dictionary,callback:Callable)->void:
	tell(result)
	if result.get("pending",false):_after_operation=callback
	elif result.get("ok",false) and callback.is_valid():callback.call()
func button(row:Node,text:String,action:Callable)->Button:
	var result:=Button.new();result.text=text;result.pressed.connect(action);row.add_child(result);return result
func _ready()->void:
	add_theme_constant_override("separation",10)
	var heading:=Label.new();heading.text=session.title();heading.add_theme_font_size_override("font_size",22);add_child(heading)
	var hint:=Label.new();hint.text="Edit a detached definition. Originals stay intact. Middle drag: orbit · Wheel: zoom. Drafts save with the world; Save variant creates a new catalog asset.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(hint)
	var sources:=HBoxContainer.new();add_child(sources)
	source_picker=OptionButton.new();source_picker.name="PrefabSources";source_picker.fit_to_longest_item=false;source_picker.clip_text=true;source_picker.custom_minimum_size.x=240;source_picker.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sources.add_child(source_picker)
	button(sources,"Open prefab / POI",open_selected).name="OpenPrefab"
	var source_actions:=HBoxContainer.new();add_child(source_actions)
	button(source_actions,"World selection",func():_request(func():_opened(_invoke(session.open_selection,[true])))).name="OpenWorldSelection"
	button(source_actions,"New scene",func():_request(func():_opened(_invoke(session.new_scene,[true])))).name="NewScene"
	button(source_actions,"Refresh",_sources)
	button(source_actions,"Export addon",open_export).name="ExportAddon"
	button(source_actions,"Cancel export",func():_invoke(session.cancel_export,[]))
	_install_export=button(source_actions,"Open exported ZIP in Addons",func():tell(_invoke(session.offer_export,[_export_result.get("archive","")])))
	_install_export.disabled=true
	var body:=HBoxContainer.new();body.add_theme_constant_override("separation",12);add_child(body)
	var left:=VBoxContainer.new();left.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_child(left)
	var row:=HBoxContainer.new();left.add_child(row)
	for axis:String in ["X ","Y ","Z "]:
		var field:=SpinBox.new();field.min_value=0;field.max_value=31;field.step=1;field.prefix=axis;row.add_child(field);coordinates.append(field)
	material_picker=OptionButton.new()
	for label:String in ["Brick","Wood","Concrete","Metal"]:material_picker.add_item(label)
	row.add_child(material_picker)
	button(row,"Add / replace",apply);button(row,"Erase",erase)
	var history:=HBoxContainer.new();left.add_child(history);button(history,"Undo",func():tell(_invoke(session.undo,[]))).name="Undo";button(history,"Redo",func():tell(_invoke(session.redo,[]))).name="Redo"
	button(history,"Fit scene",fit_scene)
	mode=OptionButton.new()
	for label:String in ["Select","Add blocks","Erase blocks"]:mode.add_item(label)
	mode.select(1);history.add_child(mode)
	shape=OptionButton.new();var names:Array=preload("res://addons/structures/shape_catalog.gd").NAMES
	for label:String in names:shape.add_item(label)
	shape.fit_to_longest_item=false;shape.clip_text=true;shape.custom_minimum_size.x=120;history.add_child(shape)
	canvas=TextureRect.new();canvas.name="SceneCanvas";canvas.custom_minimum_size=Vector2(520,294);canvas.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;canvas.mouse_filter=Control.MOUSE_FILTER_STOP;canvas.focus_mode=Control.FOCUS_ALL;left.add_child(canvas)
	if _can_repeat():
		body.size_flags_vertical=Control.SIZE_EXPAND_FILL
		canvas.size_flags_vertical=Control.SIZE_EXPAND_FILL
		hint.text="Click an object to select it. Shift-click to add or remove objects. Middle drag orbits, the wheel zooms. Repeat edits the draft."
	view=SubViewport.new();view.size=Vector2i(600,340);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(view);canvas.texture=view.get_texture()
	preview=ClassDB.instantiate("NativeBlockWorld");preview.set_collision_radius(0);view.add_child(preview);preview.set_process(false)
	# Prepare the configured material while opening the view, before the first edit.
	var textures:String=ProjectSettings.get_setting("structures/material_set","original")
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--block-textures="):textures=argument.trim_prefix("--block-textures=")
	preview.set_texture_set(textures)
	model_root=Node3D.new();view.add_child(model_root)
	camera=Camera3D.new();view.add_child(camera);camera.far=16000;_position_camera()
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-50,-30,0);view.add_child(light)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.03,.06,.07);environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.55;view.add_child(environment)
	var floor_mesh:=PlaneMesh.new();floor_mesh.size=Vector2(32,32);var floor_material:=StandardMaterial3D.new();floor_material.albedo_color=Color(.15,.21,.22);floor_mesh.material=floor_material;_floor=MeshInstance3D.new();_floor.mesh=floor_mesh;_floor.position=Vector3(16,-.015,16);view.add_child(_floor)
	status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;left.add_child(status)
	part_controls=VBoxContainer.new();part_controls.visible=false;part_controls.custom_minimum_size.x=280;body.add_child(part_controls)
	inspector=Label.new();inspector.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;part_controls.add_child(inspector)
	var selection_row:=HBoxContainer.new();part_controls.add_child(selection_row);size_fields=fields(selection_row,["W ","H ","D "],1,256)
	if _can_repeat():
		var range_actions:=HBoxContainer.new();part_controls.add_child(range_actions)
		button(range_actions,"Range + objects",select_range)
		var box_button:=button(range_actions,"Objects in box",select_box)
		box_button.name="SelectObjectsInBox"
		box_button.tooltip_text="Select object origins from X, Y, Z up to the width, height and depth above."
	else:button(part_controls,"Select range + objects",select_range)
	parts=ItemList.new();parts.name="AttachedObjects";parts.select_mode=ItemList.SELECT_MULTI;parts.custom_minimum_size=Vector2(240,110);part_controls.add_child(parts);parts.multi_selected.connect(func(_index:int,_selected:bool):select_models())
	var offset:=HBoxContainer.new();part_controls.add_child(offset);offset_fields=fields(offset,["dx ","dy ","dz "],-8190,8190);offset_fields[0].value=1
	var actions:=HBoxContainer.new();part_controls.add_child(actions);turns=SpinBox.new();turns.min_value=0;turns.max_value=3;turns.step=1;turns.prefix="¼ turns ";actions.add_child(turns)
	button(actions,"Move",transform_parts.bind(false,false));button(actions,"Copy",transform_parts.bind(true,false))
	if _can_repeat():
		var selection_actions:=HBoxContainer.new();part_controls.add_child(selection_actions)
		button(selection_actions,"Erase selection",transform_parts.bind(false,true))
		button(selection_actions,"Repeat…",open_repeat).name="RepeatObjects"
	else:button(part_controls,"Erase selection",transform_parts.bind(false,true))
	objects=OptionButton.new();objects.name="ObjectDefinitions";objects.fit_to_longest_item=false;objects.clip_text=true;part_controls.add_child(objects);button(part_controls,"Add object at coordinates",add_object)
	var pose:=HBoxContainer.new();part_controls.add_child(pose);pose_fields=fields(pose,["X ","Y ","Z "],-4096,4096,.05)
	button(part_controls,"Set object position",set_object_position)
	var publication:=HBoxContainer.new();add_child(publication)
	variant_name=LineEdit.new();variant_name.name="VariantName";variant_name.placeholder_text="New variant name";variant_name.max_length=48;variant_name.size_flags_horizontal=Control.SIZE_EXPAND_FILL;publication.add_child(variant_name)
	save_button=button(publication,"Save variant",save_variant);save_button.name="SaveVariant"
	place_button=button(publication,"Place saved variant",place_variant);place_button.name="PlaceVariant";place_button.disabled=true
	if _can_repeat() and session.sources.world()!=null and session.sources.world().has_method("place_authoring_variant"):
		_build_button=button(publication,"Build in world…",open_layout)
		_build_button.name="BuildWorldLayout"
		_build_button.tooltip_text="Fit draft objects to the terrain or your current floor in solo Development mode."
		visibility_changed.connect(_layout_visibility)
		tree_exiting.connect(_cancel_layout)
	feedback=Label.new();feedback.name="WorkshopFeedback";feedback.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(feedback)
	move_child(publication,4);move_child(feedback,5)
	palette=session.material_catalog()
	if palette!=null:palette.changed.connect(_refresh_palette)
	session.changed.connect(_refresh);session.catalog_changed.connect(_sources);session.retired.connect(_retired);visibility_changed.connect(_draw);canvas.gui_input.connect(_input_canvas);_sources();_refresh()
	if is_instance_valid(_completion) and _completion.has_signal("completed"):_completion.completed.connect(_settled)
	set_process(false)
func open_export()->void:
	if session.export_busy():feedback.text="Export in progress";return
	if _export_dialog==null:
		_export_dialog=ConfirmationDialog.new();_export_dialog.title="Export building addon";_export_dialog.ok_button_text="Export";add_child(_export_dialog)
		var form:=VBoxContainer.new();_export_dialog.add_child(form)
		var hint:=Label.new();hint.text="Select saved original designs. Referenced models stay in their own addons.";form.add_child(hint)
		_export_variants=ItemList.new();_export_variants.select_mode=ItemList.SELECT_MULTI;_export_variants.custom_minimum_size=Vector2(580,140);form.add_child(_export_variants)
		_export_id=LineEdit.new();_export_id.text="my.buildings";_export_id.placeholder_text="Package ID";form.add_child(_export_id)
		_export_version=LineEdit.new();_export_version.text="1.0.0";_export_version.placeholder_text="Version";form.add_child(_export_version)
		_export_path=LineEdit.new();_export_path.placeholder_text="New destination folder (must not exist)";form.add_child(_export_path)
		var browse:=FileDialog.new();browse.access=FileDialog.ACCESS_FILESYSTEM;browse.file_mode=FileDialog.FILE_MODE_OPEN_DIR;add_child(browse)
		browse.dir_selected.connect(func(path:String):_export_path.text=path.path_join("building_pack_"+str(Time.get_unix_time_from_system()).get_slice(".",0)))
		button(form,"Choose parent folder",func():browse.popup_centered_ratio(.7))
		_export_rights=CheckBox.new();_export_rights.text="I created these designs and dedicate them under CC0";form.add_child(_export_rights)
		_export_dialog.confirmed.connect(start_export)
	_export_variants.clear()
	for asset:Resource in session.saved_variants():
		_export_variants.add_item(asset.resource_name);_export_variants.set_item_metadata(_export_variants.item_count-1,asset.get_meta("tf_variant_id",""))
	_export_dialog.popup_centered()
func start_export()->void:
	var ids:=PackedStringArray()
	for index:int in _export_variants.get_selected_items():ids.append(_export_variants.get_item_metadata(index))
	var result:Dictionary=_invoke(session.begin_export,[ids,_export_id.text,_export_version.text,_export_path.text,_export_rights.button_pressed])
	tell(result)
	if result.ok:feedback.text="Exporting building addon…";set_process(true)
func _process(_delta:float)->void:
	var result:Dictionary=_invoke(session.poll_export,[])
	if result.is_empty():return
	set_process(false);_export_result=result
	_install_export.disabled=not result.ok
	feedback.text=("Exported: "+result.archive+"\nOpen Addons and choose this ZIP to install it.") if result.ok else result.reason
func position_value()->Vector3:return Vector3(coordinates[0].value,coordinates[1].value,coordinates[2].value)
func apply()->void:tell(_invoke(session.edit,[position_value(),session.document.encode_block(shape.selected+1,0,material_picker.selected)]))
func erase()->void:tell(_invoke(session.edit,[position_value(),0]))
func _refresh()->void:
	if session.document==null:return
	preview.restore_snapshot(session.capture_preview());preview.set_process(false)
	if palette!=null:palette.apply_to(preview)
	var history:Dictionary=session.history_stats()
	status.text="%d blocks · Undo %d / Redo %d · Revision %d · %s"%[session.document.stats().cells,history.undo_steps,history.redo_steps,session.revision(),"Draft changed" if session.dirty() else "Draft retained"]
	var complete:bool=session.complete_document()
	if complete!=_was_complete:
		part_controls.visible=complete
		for field:SpinBox in coordinates:field.min_value=-4095 if complete else 0;field.max_value=4095 if complete else 31
	if complete:
		var source:Dictionary=session.source_identity();var data:Dictionary=history
		_draft_bounds=history.bounds
		inspector.text="%d attached objects\nSource: %s\nLocal pivot preserved.\nStructural copy; cave/road terrain, actors and live inventories stay outside this scene."%[data.models,str(source.get("asset","blank"))]
		if _can_repeat():inspector.text="Objects in draft · %d\nSelect by origin and size"%data.models
		if not _was_complete:mode.select(0);fit_scene()
	_refresh_models();_was_complete=complete
	_draw()
func _sources()->void:
	if source_picker==null:return
	var selected:String=source_picker.get_item_metadata(source_picker.selected) if source_picker.selected>=0 else ""
	source_picker.clear()
	for entry:Dictionary in session.sources.sources():
		source_picker.add_item(entry.title);source_picker.set_item_metadata(source_picker.item_count-1,entry.id)
		if entry.id==selected:source_picker.select(source_picker.item_count-1)
	objects.clear()
	_object_scales.clear()
	var catalog:Dictionary=session.sources.model_catalog()
	for key:String in catalog:
		if _can_repeat() and catalog[key].has("presets"):
			for preset:Dictionary in catalog[key].presets:
				objects.add_item(preset.title)
				objects.set_item_metadata(objects.item_count-1,key)
				objects.set_item_tooltip(objects.item_count-1,key)
				_object_scales.append(preset.scale)
			continue
		var title:String=catalog[key].title if _can_repeat() else key
		objects.add_item(title);objects.set_item_metadata(objects.item_count-1,key)
		if _can_repeat():
			objects.set_item_tooltip(objects.item_count-1,key)
			_object_scales.append(Vector3.ONE)
	_buffers_hash=-1
	_refresh_models()
func _refresh_models()->void:
	var buffers:Dictionary=session.model_buffers();var current:=hash(buffers)
	if current==_buffers_hash:return
	_buffers_hash=current
	for child:Node in model_root.get_children():child.free()
	parts.clear();var definitions:Dictionary=session.sources.model_catalog()
	if not session.complete_document():return
	var asset:Resource=session.capture_asset()
	if _can_repeat():
		for item:Dictionary in asset.get_model_attachments():
			parts.add_item("%s  %s"%[str(item.transform.origin),definitions.get(item.model,{}).get("title",item.model)])
	else:
		for item:Dictionary in asset.get_model_attachments():parts.add_item("%s  %s"%[item.model,str(item.transform.origin)])
	for index:int in session.selected_parts().models:
		if index<parts.item_count:parts.select(index,false)
	for key:String in buffers:
		if not definitions.has(key):feedback.text="Missing content: "+key;continue
		var batch:Node3D=ClassDB.instantiate("NativeStaticBatch")
		if batch.set_instances(definitions[key].mesh,buffers[key]):model_root.add_child(batch)
		else:batch.free()
func fit_scene()->void:
	if not session.complete_document():pivot=Vector3(3,0,3);distance=12;_position_camera();_draw();return
	var bounds:AABB=_draft_bounds if _can_repeat() else session.document_stats().bounds
	if bounds.size==Vector3.ZERO:bounds=AABB(Vector3(-2,0,-2),Vector3(4,4,4))
	pivot=bounds.get_center();distance=clampf(bounds.size.length()*.9,6,8000)
	if _can_repeat():
		# Fit every corner in camera space. The preview has a fixed vertical FOV.
		var direction:=Vector3(sin(yaw),_elevation,cos(yaw))
		var axes:=Basis.looking_at(-direction)
		var slope:=tan(deg_to_rad(camera.fov)*.5)*.9
		var aspect:=float(view.size.x)/view.size.y
		var depth:=0.0
		for corner in 8:
			var p:=axes.transposed()*(bounds.get_endpoint(corner)-pivot)
			depth=maxf(depth,p.z+maxf(absf(p.x)/aspect,absf(p.y))/slope)
		distance=clampf(depth/direction.length(),3,8000)
	_floor.position=Vector3(pivot.x,minf(0,bounds.position.y)-.015,pivot.z);_floor.mesh.size=Vector2(maxf(32,bounds.size.x+8),maxf(32,bounds.size.z+8))
	_position_camera();_draw()
func open_selected()->void:
	if source_picker.selected<0:return
	var identity:String=source_picker.get_item_metadata(source_picker.selected)
	_request(func():_opened(_invoke(session.open_source,[identity,true])))
func request_asset(asset:Resource)->void:
	var descriptor:Dictionary={"id":"resource."+str(asset.resource_path if not asset.resource_path.is_empty() else asset.resource_name).sha256_text().substr(0,32),"kind":"prefab"}
	for entry:Dictionary in session.sources.sources():
		if entry.asset==asset:descriptor=entry;break
	request_definition(asset,descriptor)

func request_definition(asset:Resource,descriptor:Dictionary)->void:
	_request(func():_opened(_invoke(session.open_asset,[asset,descriptor,true])))
func _opened(result:Dictionary)->void:
	tell(result)
	if result.get("pending",false):return
	if result.get("ok",false):
		last_saved=null;place_button.disabled=true;mode.select(0);fit_scene()
		variant_name.text=(session.capture_asset().resource_name+" variant").left(48)
func select_range()->void:
	var size:=Vector3(size_fields[0].value,size_fields[1].value,size_fields[2].value)
	tell(_invoke(session.select_parts,[AABB(position_value(),size),parts.get_selected_items()]))
func _can_repeat()->bool:
	return not _router.is_valid() and session.sources.include_carried
func open_layout()->void:
	if _building:_cancel_layout();return
	if not session.complete_document():feedback.text="Start with New scene and add an object.";return
	if _build_dialog==null:
		_build_dialog=ConfirmationDialog.new()
		_build_dialog.title="Build in world"
		_build_dialog.ok_button_text="Build in world"
		_build_dialog.confirmed.connect(_build_layout)
		add_child(_build_dialog)
		var form:=VBoxContainer.new()
		form.custom_minimum_size.x=460
		form.add_theme_constant_override("separation",12)
		_build_dialog.add_child(form)
		_build_mode=OptionButton.new()
		for title:String in ["Follow terrain and paving","Stay on this floor","Add a level platform (flight)"]:_build_mode.add_item(title)
		form.add_child(_build_mode)
		_build_mode.item_selected.connect(_layout_description)
		_build_hint=Label.new()
		_build_hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
		_build_hint.custom_minimum_size=Vector2(460,136)
		form.add_child(_build_hint)
	_build_revision=session.revision()
	_layout_description(_build_mode.selected)
	_build_dialog.popup_centered()

func _layout_description(index:int)->void:
	var info:String=[
		"Each object follows the ground. Occupied or unsupported spaces stay empty.",
		"Stand on the intended floor. Only free spaces within 0.65 m of your feet are used. Walls, holes and low ceilings stay clear.",
		"Fly over a clear area. This adds a platform about 1 m below you with a 14 m approach."
	][index]
	var count:int=session.document_stats().models
	var amount:="one object" if count==1 else "up to %d objects"%count
	_build_hint.text="Place %s starting 3 m ahead, facing the nearest compass direction. %s\n\nThis changes the world. Workshop Undo only affects the draft."%[amount,info]

func _layout_visibility()->void:
	if not is_visible_in_tree():_cancel_layout()
func _cancel_layout()->void:
	if not _building:return
	session.cancel_layout()
	_build_button.text="Build in world…"
	_building=false
	feedback.text="Layout cancelled."
func _build_layout()->void:
	if _building or not is_visible_in_tree():return
	var placement:String=["ground","level","platform"][_build_mode.selected]
	var result:Dictionary=_invoke(session.begin_layout,[_build_revision,placement])
	if not result.ok:tell(result);return
	_building=true
	_build_button.text="Cancel placement"
	while _building:
		feedback.text="Checking support · %d positions surveyed · %d fitted"%[result.surveyed,result.prepared_models] if result.has("surveyed") else "Checking layout · %d objects prepared"%result.get("prepared_models",0)
		await get_tree().process_frame
		if not _building:return
		result=_invoke(session.advance_layout,[])
		if not result.ok or result.status=="committed":break
	_building=false
	_build_button.text="Build in world…"
	if not result.ok:tell(result);return
	session.keep_draft(session.owner_actor)
	feedback.text="Placed one object." if result.object_count==1 else "Placed %d objects."%result.object_count
	if result.skipped>0:
		feedback.text+=" Skipped one blocked or unsupported space." if result.skipped==1 else " Skipped %d blocked or unsupported spaces."%result.skipped
	feedback.text+=" Allow collision to load."
	if placement=="platform":feedback.text+=" Fly forward onto the platform before landing."
func select_box()->void:
	var size:=Vector3(size_fields[0].value,size_fields[1].value,size_fields[2].value)
	var result:Dictionary=_invoke(session.select_objects_in_box,[AABB(position_value(),size)])
	if not result.ok:tell(result);return
	parts.deselect_all()
	var selected:PackedInt32Array=session.selected_parts().models
	for index in selected:parts.select(index,false)
	feedback.text="%d objects selected by origin"%selected.size()
func open_repeat()->void:
	var selected:Dictionary=session.selected_parts()
	if selected.models.is_empty() or selected.cells!=AABB():
		feedback.text="Select objects in the preview, list or box first."
		return
	_repeat_selection=selected.models
	_repeat_revision=session.revision()
	if _repeat_dialog==null:
		_repeat_dialog=ConfirmationDialog.new()
		_repeat_dialog.title="Repeat selected objects"
		_repeat_dialog.get_ok_button().text="Apply to draft"
		add_child(_repeat_dialog)
		var form:=VBoxContainer.new();_repeat_dialog.add_child(form)
		var counts:=HBoxContainer.new();form.add_child(counts)
		_repeat_size=fields(counts,["Columns ","Rows "],1,4096)
		_repeat_size[0].value=2
		var step:=HBoxContainer.new();form.add_child(step)
		_repeat_step=fields(step,["X spacing ","Z spacing "],.05,8190,.05)
		for field:SpinBox in _repeat_step:field.value=2;field.suffix="m"
		for field:SpinBox in _repeat_size+_repeat_step:
			field.size_flags_horizontal=Control.SIZE_EXPAND_FILL
			field.value_changed.connect(_summarize_repeat)
		_repeat_summary=Label.new();form.add_child(_repeat_summary)
		_repeat_dialog.confirmed.connect(_apply_repeat)
	_summarize_repeat()
	_repeat_dialog.popup_centered(Vector2i(430,190))
func _summarize_repeat(_unused:float=0)->void:
	var total:=int(_repeat_size[0].value)*int(_repeat_size[1].value)*_repeat_selection.size()
	var added:=total-_repeat_selection.size()
	var fits:=parts.item_count+added<=4096
	_repeat_summary.text="%d objects including the selection · %d new"%[total,added] if fits else "Too many objects. A draft holds up to 4,096."
	_repeat_dialog.get_ok_button().disabled=not fits or added==0
func _apply_repeat()->void:
	if _repeat_selection!=session.selected_parts().models:
		feedback.text="Selection changed. Reopen Repeat."
		return
	var count:=Vector2i(int(_repeat_size[0].value),int(_repeat_size[1].value))
	var step:=Vector2(_repeat_step[0].value,_repeat_step[1].value)
	var result:Dictionary=_invoke(session.repeat_objects,[count,step,_repeat_revision])
	if not result.ok:tell(result);return
	yaw=.12;_elevation=1.4
	fit_scene()
	feedback.text="Added %d copies · %d columns × %d rows · Undo removes the copies."%[(count.x*count.y-1)*_repeat_selection.size(),count.x,count.y]
func select_models()->void:
	var indices:=parts.get_selected_items();tell(_invoke(session.select_parts,[AABB(),indices]))
	if indices.size()==1:
		var pose:Transform3D=session.capture_asset().get_model_attachments()[indices[0]].transform
		for axis in 3:pose_fields[axis].value=pose.origin[axis]
func transform_parts(duplicate:bool,erase:bool)->void:
	var offset:=Vector3i(int(offset_fields[0].value),int(offset_fields[1].value),int(offset_fields[2].value))
	tell(_invoke(session.transform_parts,[offset,int(turns.value),duplicate,erase]))
func add_object()->void:
	if objects.selected<0:return
	var key:String=objects.get_item_metadata(objects.selected)
	var basis:=Basis.from_scale(_object_scales[objects.selected]) if _can_repeat() else Basis.IDENTITY
	var result:Dictionary=_invoke(session.apply_compound,[PackedInt32Array(),[{"index":-1,"value":{"model":key,"transform":Transform3D(basis,position_value())}}]])
	tell(result)
	if _can_repeat() and result.ok and parts.item_count>0:
		parts.select(parts.item_count-1);select_models()
func set_object_position()->void:
	var indices:=parts.get_selected_items()
	if indices.size()!=1:feedback.text="Highlight one attached object first.";return
	var item:Dictionary=session.capture_asset().get_model_attachments()[indices[0]]
	item.transform.origin=Vector3(pose_fields[0].value,pose_fields[1].value,pose_fields[2].value)
	tell(_invoke(session.apply_compound,[PackedInt32Array(),[{"index":indices[0],"value":item}]]))
func save_variant()->bool:
	return _saved_result(_invoke(session.save_variant,[variant_name.text]))
func _saved_result(result:Dictionary)->bool:
	tell(result)
	if result.get("pending",false):return false
	if result.get("ok",false) and not result.get("asset") is Resource and _completion!=null and _completion.has_method("resolve_variant"):
		result=result.duplicate();result["asset"]=_completion.resolve_variant(result.get("id",""),result.get("fingerprint",""))
	if result.get("ok",false) and result.get("asset") is Resource:last_saved=result.asset;place_button.disabled=false;feedback.text="Saved a new variant; the original is intact.";return true
	return false
func place_variant()->void:
	if last_saved!=null:_request(func():tell(_invoke(session.place_variant,[last_saved])),true)
func _request(action:Callable,closing:bool=false)->void:
	if not _pending_operation.is_empty():feedback.text="Waiting for host";return
	if not session.dirty():action.call();return
	_pending=action;_closing=closing
	if _choice==null:
		_choice=ConfirmationDialog.new();_choice.title="Keep your authoring changes";_choice.dialog_text="Save a new variant, keep the current draft, or discard changes.";_choice.get_ok_button().text="Save variant";_choice.get_cancel_button().text="Cancel";add_child(_choice)
		_choice.add_button("Keep draft" ,false,"keep");_choice.add_button("Discard",false,"discard")
		_choice.confirmed.connect(func():
			if save_variant():
				var continuation:=_pending;_pending=Callable()
				if continuation.is_valid():continuation.call())
		_choice.canceled.connect(func():_pending=Callable())
		_choice.custom_action.connect(func(choice:StringName):
			var callback:=_pending;_pending=Callable();_choice.hide()
			if choice==&"keep":
				if _closing:
					_continue_after(_invoke(session.keep_draft,[]),callback)
				else:feedback.text="Current draft kept; still editing this source."
			elif choice==&"discard":
				_continue_after(_invoke(session.discard_changes,[]),callback))
	_choice.popup_centered(Vector2i(540,180))
func request_close(accepted:Callable)->bool:
	if not _pending_operation.is_empty():feedback.text="Waiting for host";return false
	if not session.dirty():return true
	_request(accepted,true);return false
func _refresh_palette()->void:
	if palette!=null:palette.apply_to(preview);_draw()
func _draw()->void:
	if view==null:return
	if not is_visible_in_tree() or session.document==null:view.render_target_update_mode=SubViewport.UPDATE_DISABLED;return
	if not _draw_queued:_draw_queued=true;_render_preview.call_deferred()
func _render_preview()->void:
	_draw_queued=false
	if not is_visible_in_tree() or session.document==null:return
	preview.flush_bakes();preview.set_process(false);view.render_target_update_mode=SubViewport.UPDATE_ONCE
func _retired()->void:
	set_process(false)
	hide();view.render_target_update_mode=SubViewport.UPDATE_DISABLED
func _position_camera()->void:
	camera.position=pivot+Vector3(sin(yaw)*distance,distance*_elevation,cos(yaw)*distance);camera.look_at(pivot)
func _input_canvas(event:InputEvent)->void:
	if session.document==null:return
	if event is InputEventKey and event.pressed and not event.echo and session.complete_document():
		if event.physical_keycode==KEY_DELETE:transform_parts(false,true);canvas.accept_event();return
		if event.ctrl_pressed and event.physical_keycode==KEY_D:transform_parts(true,false);canvas.accept_event();return
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:yaw-=event.relative.x*.01;_position_camera();_draw();canvas.accept_event()
	if not event is InputEventMouseButton or not event.pressed:return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:distance=clampf(distance*(.85 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.15),3,8000 if session.complete_document() else 60);_position_camera();_draw();canvas.accept_event();return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	canvas.grab_focus()
	var drawn:=Vector2(view.size)*minf(canvas.size.x/view.size.x,canvas.size.y/view.size.y);var offset:Vector2=(canvas.size-drawn)*.5
	if not Rect2(offset,drawn).has_point(event.position):return
	var point:Vector2=(event.position-offset)*Vector2(view.size)/drawn;var from:=camera.project_ray_origin(point);var direction:=camera.project_ray_normal(point);var hit:Dictionary=preview.raycast_cells(from,from+direction*16000)
	if session.complete_document() and mode.selected==0:
		var model:Dictionary=session.pick_model(from,from+direction*16000)
		if model.get("index",-1)>=0 and (hit.is_empty() or float(model.fraction)<float(hit.fraction)):
			if _can_repeat() and event.shift_pressed:
				if parts.is_selected(model.index):parts.deselect(model.index)
				else:parts.select(model.index,false)
			else:parts.select(model.index)
			select_models()
		elif not hit.is_empty():
			parts.deselect_all()
			for axis in 3:coordinates[axis].value=hit.cell[axis]
			tell(_invoke(session.select_parts,[AABB(Vector3(hit.cell),Vector3.ONE),PackedInt32Array()]))
		canvas.accept_event();return
	var cell:Vector3
	if not hit.is_empty():cell=Vector3(hit.cell)+(hit.normal.round() if event.button_index==MOUSE_BUTTON_LEFT else Vector3.ZERO)
	elif event.button_index==MOUSE_BUTTON_LEFT and absf(direction.y)>.0001:
		var t:float=(coordinates[1].value-from.y)/direction.y
		if t<0:return
		cell=(from+direction*t).floor();cell.y=coordinates[1].value
	else:return
	var erase_mode:bool=event.button_index==MOUSE_BUTTON_RIGHT or (session.complete_document() and mode.selected==2)
	if erase_mode and not hit.is_empty():cell=Vector3(hit.cell)
	tell(_invoke(session.edit,[cell,0 if erase_mode else session.document.encode_block(shape.selected+1,0,material_picker.selected)]));canvas.accept_event()
