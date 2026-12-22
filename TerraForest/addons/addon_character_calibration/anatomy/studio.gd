# SPDX-License-Identifier: 0BSD
extends Node3D

const Human=preload("human.gd")
var model:=Human.new()
var camera:Camera3D
var label:=Label.new()
var ready_to_fit:=false
var _hands:Dictionary={}
var _left:=false
var _angle:=0.
var _view:=0
var _stance:=1.
var _curl:=0.

func _ready() -> void:
	add_child(model)
	add_child(label)
	label.position=Vector2(18,16)
	label.add_theme_font_size_override("font_size",19)
	label.add_theme_color_override("font_shadow_color",Color("00000088"))
	label.add_theme_constant_override("shadow_offset_y",2)
	ready_to_fit=model.build()
	if not ready_to_fit:
		label.text="Missing survivor study. See the calibration lab README."
		return
	if get_tree().current_scene!=self:
		label.visible=false
		return
	open_studio()

func open_studio() -> void:
	if camera:return
	label.visible=true
	camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("334550")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("d4e5fc")
	environment.ambient_light_energy=.42
	environment.ssao_enabled=true
	camera.environment=environment
	for light in [[Vector3(3,5,-4),Color("fff3dc"),1.02],[Vector3(-3,1,-2),Color("c4dfff"),.29],[Vector3(-2,2,4),Color("c7ecff"),1.]]:
		var lamp:=DirectionalLight3D.new()
		add_child(lamp)
		lamp.look_at_from_position(light[0],Vector3.ZERO)
		lamp.light_color=light[1]
		lamp.light_energy=light[2]
	get_viewport().size_changed.connect(_refresh)
	_refresh()

func _unhandled_key_input(event:InputEvent) -> void:
	if not ready_to_fit or get_tree().current_scene!=self:return
	if not event is InputEventKey or not event.pressed:return
	select_view(event.keycode)

func select_view(key:int) -> void:
	match key:
		KEY_1,KEY_2,KEY_3,KEY_4:
			_view=key-KEY_1
			_angle=0.
		KEY_T:_stance=0.
		KEY_R:_stance=1.
		KEY_L:_left=not _left
		KEY_LEFT:_angle-=15.
		KEY_RIGHT:_angle+=15.
		KEY_SPACE:_curl=1.-_curl
		KEY_UP:_stance=minf(1.,_stance+.1)
		KEY_DOWN:_stance=maxf(0.,_stance-.1)
		_:return
	_refresh()

func _refresh() -> void:
	var size:=get_viewport().get_visible_rect().size
	frame(camera,_view,_stance,_angle,_curl,_left)
	camera.size=maxf(camera.size,(2.14 if _view==0 else camera.size)*size.y/maxf(1.,size.x))*1.12
	label.text="Anatomy    /    1   Body     2   Arm     3   Hand     4   Shoulder     L   Switch side\nT   T-pose     R   Rest     ↑ ↓   Blend     ← →   Turn     Space   Curl\n%d°    ·    Relaxed %d%%"%[roundi(_angle),roundi(_stance*100)]

func hand_mesh(side:String) -> ArrayMesh:
	if _hands.has(side):return _hands[side]
	var isolated:=ArrayMesh.new()
	# Show the same skinned surface without the thigh blocking the palm.
	for i in model.geometry.get_surface_count():
		if model.geometry.surface_get_name(i).begins_with("Hand"+side):
			isolated.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,model.geometry.surface_get_arrays(i),
				[],{},model.geometry.surface_get_format(i))
			isolated.surface_set_material(0,model.geometry.surface_get_material(i))
	_hands[side]=isolated
	return isolated

func frame(lens:Camera3D,view:int,stance:float,angle:float,curl:=0.,left:=false) -> void:
	model.set_stance(stance,curl)
	model.force_update_all_bone_transforms()
	var tag:="L" if left else "R"
	var side:=-1. if left else 1.
	model.body.mesh=hand_mesh(tag) if view==2 else model.geometry
	model.get_node("Eyes").visible=view!=2
	var target:=Vector3(0,.91,0)
	var spin:=Basis(Vector3.UP,deg_to_rad(angle*side))
	var focus:=target
	lens.size=1.99
	if view==1:
		focus=model.joint_position("UpperArm_"+tag).lerp(model.joint_position("Hand_"+tag),.57)
		lens.size=1.01
	elif view==2:
		var hand:=model.get_bone_global_pose(model.joints["Hand_"+tag])
		focus=hand*Vector3(.060*side,0.,0.)
		# Fingers down, dorsal side towards the camera at zero yaw.
		spin=spin*Basis(Vector3.DOWN*side,Vector3.FORWARD,Vector3.RIGHT*side)*hand.basis.transposed()
		lens.size=.282
	elif view==3:
		focus=model.joint_position("UpperArm_"+tag)+Vector3(-.023*side,-.028,0.)
		lens.size=.407
	model.transform=Transform3D(spin,target-spin*focus)
	lens.look_at_from_position(target+Vector3(0,.14 if view==0 else 0.,-3.),target)
