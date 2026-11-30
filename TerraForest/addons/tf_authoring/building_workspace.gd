# SPDX-License-Identifier: 0BSD
extends VBoxContainer
## Event-driven view of the exact native document bytes. No generation loops,
## gameplay input interception, duplicate history or continuously rendered view.
var session:RefCounted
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
func _init(document:RefCounted)->void:session=document
func button(row:Node,text:String,action:Callable)->Button:
	var result:=Button.new();result.text=text;result.pressed.connect(action);row.add_child(result);return result
func _ready()->void:
	add_theme_constant_override("separation",10)
	var heading:=Label.new();heading.text=session.title();heading.add_theme_font_size_override("font_size",22);add_child(heading)
	var hint:=Label.new();hint.text="Author an independent scene. Left click: add · Right click: erase · Middle drag: orbit · Wheel: zoom. Save world retains this document.";hint.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;add_child(hint)
	var row:=HBoxContainer.new();add_child(row)
	for axis:String in ["X ","Y ","Z "]:
		var field:=SpinBox.new();field.min_value=0;field.max_value=31;field.step=1;field.prefix=axis;row.add_child(field);coordinates.append(field)
	material_picker=OptionButton.new()
	for label:String in ["Brick","Wood","Concrete","Metal"]:material_picker.add_item(label)
	row.add_child(material_picker)
	button(row,"Add / replace",apply);button(row,"Erase",erase)
	var history:=HBoxContainer.new();add_child(history);button(history,"Undo",func():session.undo(session.owner_actor));button(history,"Redo",func():session.redo(session.owner_actor))
	canvas=TextureRect.new();canvas.custom_minimum_size=Vector2(600,340);canvas.stretch_mode=TextureRect.STRETCH_KEEP_ASPECT_CENTERED;canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE;canvas.mouse_filter=Control.MOUSE_FILTER_STOP;canvas.focus_mode=Control.FOCUS_ALL;add_child(canvas)
	view=SubViewport.new();view.size=Vector2i(600,340);view.own_world_3d=true;view.render_target_update_mode=SubViewport.UPDATE_DISABLED;add_child(view);canvas.texture=view.get_texture()
	preview=ClassDB.instantiate("NativeBlockWorld");view.add_child(preview);preview.set_process(false)
	camera=Camera3D.new();view.add_child(camera);camera.far=160;_position_camera()
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-50,-30,0);view.add_child(light)
	var environment:=WorldEnvironment.new();environment.environment=Environment.new();environment.environment.background_mode=Environment.BG_COLOR;environment.environment.background_color=Color(.03,.06,.07);environment.environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;environment.environment.ambient_light_color=Color.WHITE;environment.environment.ambient_light_energy=.55;view.add_child(environment)
	var floor_mesh:=PlaneMesh.new();floor_mesh.size=Vector2(32,32);var floor_material:=StandardMaterial3D.new();floor_material.albedo_color=Color(.15,.21,.22);floor_mesh.material=floor_material;var floor_node:=MeshInstance3D.new();floor_node.mesh=floor_mesh;floor_node.position=Vector3(16,-.015,16);view.add_child(floor_node)
	status=Label.new();add_child(status);palette=session.material_catalog()
	if palette!=null:palette.changed.connect(_refresh_palette)
	session.changed.connect(_refresh);session.retired.connect(_retired);visibility_changed.connect(_draw);canvas.gui_input.connect(_input_canvas);_refresh()
func position_value()->Vector3:return Vector3(coordinates[0].value,coordinates[1].value,coordinates[2].value)
func apply()->void:session.edit(session.owner_actor,position_value(),session.document.encode_block(1,0,material_picker.selected))
func erase()->void:session.edit(session.owner_actor,position_value(),0)
func _refresh()->void:
	if session.document==null:return
	preview.restore_snapshot(session.capture_state());preview.set_process(false)
	if palette!=null:palette.apply_to(preview)
	status.text="%d blocks · native history %d undo / %d redo · document revision %d"%[session.document.stats().cells,session.document.history_stats().undo_steps,session.document.history_stats().redo_steps,session.revision()]
	_draw()
func _refresh_palette()->void:
	if palette!=null:palette.apply_to(preview);_draw()
func _draw()->void:
	if view==null:return
	if is_visible_in_tree() and session.document!=null:preview.flush_bakes();preview.set_process(false);view.render_target_update_mode=SubViewport.UPDATE_ONCE
	else:view.render_target_update_mode=SubViewport.UPDATE_DISABLED
func _retired()->void:
	hide();view.render_target_update_mode=SubViewport.UPDATE_DISABLED
func _position_camera()->void:
	camera.position=pivot+Vector3(sin(yaw)*distance,distance*.7,cos(yaw)*distance);camera.look_at(pivot)
func _input_canvas(event:InputEvent)->void:
	if session.document==null:return
	if event is InputEventMouseMotion and event.button_mask&MOUSE_BUTTON_MASK_MIDDLE:yaw-=event.relative.x*.01;_position_camera();_draw();canvas.accept_event()
	if not event is InputEventMouseButton or not event.pressed:return
	if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:distance=clampf(distance*(.85 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.15),3,60);_position_camera();_draw();canvas.accept_event();return
	if event.button_index not in [MOUSE_BUTTON_LEFT,MOUSE_BUTTON_RIGHT]:return
	var point:Vector2=event.position*Vector2(view.size)/canvas.size;var from:=camera.project_ray_origin(point);var direction:=camera.project_ray_normal(point);var hit:Dictionary=preview.raycast_cells(from,from+direction*120)
	var cell:Vector3
	if not hit.is_empty():cell=Vector3(hit.cell)+(hit.normal.round() if event.button_index==MOUSE_BUTTON_LEFT else Vector3.ZERO)
	elif event.button_index==MOUSE_BUTTON_LEFT and absf(direction.y)>.0001:
		var t:float=(coordinates[1].value-from.y)/direction.y
		if t<0:return
		cell=(from+direction*t).floor();cell.y=coordinates[1].value
	else:return
	session.edit(session.owner_actor,cell,session.document.encode_block(1,0,material_picker.selected) if event.button_index==MOUSE_BUTTON_LEFT else 0);canvas.accept_event()
