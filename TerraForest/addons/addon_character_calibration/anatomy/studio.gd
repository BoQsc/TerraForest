# SPDX-License-Identifier: 0BSD
extends Node3D

const Human=preload("human.gd")
const FaceFit=preload("face_fit.gd")
const Portrait=preload("survivor_portrait.gd")
const TorsoGaze=preload("torso_gaze.gd")
var model:=Human.new()
var camera:Camera3D
var _dressed_environment:Environment
var _clay_environment:Environment
var _dressed_far:float
var _dressed_near:float
var _rim:DirectionalLight3D
var _dressed_angle:float
var label:=Label.new()
var ready_to_fit:=false
var _hands:Dictionary={}
var _torsos:={}
var _outfits:={}
var rebuilt:=false
var _left:=false
var _angle:=0.
var _view:=0
var _stance:=1.
var _curl:=0.
var workwear
var walking:=false
var relaxed_posture:=false
var joint_fit:=false
enum Face { EARLIER, REBUILT, REFINED, RESTORED }
var _face:=Face.EARLIER
var face_grey:=false
var perspective:=true
var _faces:={}
var _refined_faces:={}
var _restored_faces:={}
var _glance:=-1.
var _gaze:TorsoGaze
var _orbit:=0.
var _grey:StandardMaterial3D
var _portrait_environment:Environment
var _portrait_lights:={}
var _seconds:=0.

func _ready() -> void:
	set_process(false)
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

# Keep contact shading smaller than the gap from the chest to the
# outer arm. A wide sampling radius obscures the floor of the socket.
func configure_clay_occlusion(env:Environment)->void:
	env.ssao_enabled=true
	env.ssao_radius=.038
	env.ssao_intensity=1.6
	env.ssao_light_affect=.25

# The back light can shine through the ribs onto the inside of the
# triceps. Bound the orthographic shadow volume to the fitting stage.
# The high deltoid view puts the lens a little over 6 m from its target.
func configure_clay_rim(lens:Camera3D,rim:DirectionalLight3D)->void:
	lens.far=8.
	rim.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	rim.directional_shadow_max_distance=lens.far
	# A finite source left isolated bright samples along the grazing
	# edge of the triceps. Use the standard filtered directional shadow.
	rim.light_angular_distance=0.
	rim.shadow_bias=.015
	rim.shadow_normal_bias=.5
	rim.shadow_enabled=true

func open_studio() -> void:
	if camera:return
	label.visible=true
	camera=Camera3D.new()
	add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	_dressed_far=camera.far
	_dressed_near=camera.near
	var environment:=Environment.new()
	environment.background_mode=Environment.BG_COLOR
	environment.background_color=Color("334550")
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("d4e5fc")
	environment.ambient_light_energy=.42
	environment.ssao_enabled=true
	_dressed_environment=environment
	_clay_environment=environment.duplicate()
	configure_clay_occlusion(_clay_environment)
	for light in [[Vector3(3,5,-4),Color("fff3dc"),1.02],[Vector3(-3,1,-2),Color("c4dfff"),.29],[Vector3(-2,2,4),Color("c7ecff"),1.]]:
		var lamp:=DirectionalLight3D.new()
		add_child(lamp)
		lamp.look_at_from_position(light[0],Vector3.ZERO)
		lamp.light_color=light[1]
		lamp.light_energy=light[2]
		if lamp.position.z>0.:
			_rim=lamp
			_dressed_angle=lamp.light_angular_distance
	get_viewport().size_changed.connect(_refresh)
	_refresh()

func _unhandled_key_input(event:InputEvent) -> void:
	if not ready_to_fit or get_tree().current_scene!=self:return
	if not event is InputEventKey or not event.pressed:return
	select_view(event.keycode)

func select_view(key:int) -> void:
	if _gaze:
		if key==KEY_LEFT or key==KEY_RIGHT:
			_orbit+=15. if key==KEY_RIGHT else -15.
			TorsoGaze.frame(camera,_orbit)
			return
		if key not in [KEY_U,KEY_S,KEY_F,KEY_H,KEY_C,KEY_1]:return
		_gaze=null
		set_process(false)
		if key in [KEY_U,KEY_S]:
			_refresh()
			return
	if key==KEY_U:
		walking=false
		_glance=-1.
		_seconds=0.
		_orbit=0.
		_angle=0.
		_stance=1.
		_view=17
		_face=Face.RESTORED
		rebuilt=true
		joint_fit=true
		relaxed_posture=true
		face_grey=false
		perspective=true
		_refresh()
		_gaze=TorsoGaze.new(model)
		_frame_gaze()
		set_process(true)
		return
	if _view==17 and key==KEY_I and _face==Face.RESTORED and not face_grey:
		_glance=0.
		set_process(true)
		return
	if key in [KEY_F,KEY_H,KEY_S]:
		if _view!=17:
			_view=17
			rebuilt=true
			joint_fit=true
			relaxed_posture=true
			_stance=1.
			_face=Face.EARLIER
			perspective=true
			face_grey=false
		# Each study compares against its immediate predecessor.
		match key:
			KEY_S:_face=Face.REFINED if _face==Face.RESTORED else Face.RESTORED
			KEY_H:_face=Face.REBUILT if _face==Face.REFINED else Face.REFINED
			KEY_F:_face=Face.EARLIER if _face==Face.REBUILT else Face.REBUILT
		_refresh()
		return
	if _view==17 and key in [KEY_G,KEY_O]:
		if key==KEY_G:face_grey=not face_grey
		else:perspective=not perspective
		_refresh()
		return
	if key==KEY_J:
		if _view<13:
			_view=13
			rebuilt=true
			_stance=1.
			relaxed_posture=true
			joint_fit=true
		else:joint_fit=not joint_fit
		_refresh()
		return
	if key==KEY_P:
		if _view<13:
			_view=13
			rebuilt=true
			_stance=1.
			relaxed_posture=true
		else:relaxed_posture=not relaxed_posture
		_refresh()
		return
	if key==KEY_B:
		if _view<4:
			_view=4
			rebuilt=true
			_angle=0.
		else:rebuilt=not rebuilt
		_refresh()
		return
	if key==KEY_W:
		walking=not walking
		if _view<13:_view=13
		_stance=1.
		_seconds=0.
		set_process(walking)
		_refresh()
		return
	if key==KEY_C:
		_view=14 if _view==13 else 13
		_refresh()
		return
	if _view>=13 and key in [KEY_N,KEY_E]:
		_view=15 if key==KEY_N else 16
		_refresh()
		return
	if _view>=13 and key in [KEY_T,KEY_R,KEY_UP,KEY_DOWN,KEY_SPACE]:
		walking=false
		set_process(false)
	match key:
		KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6,KEY_7:
			_view=key-KEY_1
			_angle=0.
		KEY_8,KEY_9,KEY_0,KEY_D:
			_view={KEY_8:9,KEY_9:10,KEY_0:11,KEY_D:12}[key]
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
	if _glance>=0.:
		_glance=-1.
		set_process(walking)
	if _view!=17 and camera.environment==_portrait_environment and _portrait_environment:
		portrait_material(false)
		for lamp in _portrait_lights:
			lamp.show()
			_portrait_lights[lamp].hide()
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.near=_dressed_near
	if _view<13 and workwear and workwear.arms.visible:
		walking=false
		set_process(false)
		workwear.reset()
	camera.environment=_clay_environment if _view>=4 else _dressed_environment
	if _view>=4 and not _rim.shadow_enabled:
		configure_clay_rim(camera,_rim)
	elif _view<4 and _rim.shadow_enabled:
		camera.far=_dressed_far
		_rim.shadow_enabled=false
		_rim.light_angular_distance=_dressed_angle
	if _view>=13:
		show_workwear()
		walk_frame(camera,_view==14,_angle,_seconds if walking else -1.,_stance)
		var span:=1.12 if _view==14 else lerpf(2.,1.26,_stance)
		camera.size=maxf(camera.size,span*size.y/size.x)
		if _view==17:
			portrait_lighting()
			if _face==Face.RESTORED:show_restored(face_grey)
			else:show_face(_face!=Face.EARLIER,face_grey,_face==Face.REFINED)
			if _gaze:
				_frame_gaze()
				return
			for lamp in _portrait_lights.values():lamp.directional_shadow_max_distance=1.5
			FaceFit.frame(camera,model,perspective)
			var version:String=Face.keys()[_face].capitalize()
			label.text="Face    /    %s    S  Compare    F  Rebuild    H  Refine    G  %s    O  %s"%[
				version,"Grey" if face_grey else "Textured",
				"Perspective" if perspective else "Orthographic"]
			label.text+="\n← →   Turn     W   Walk or stand     C   Body     1   Original"
			if _face==Face.RESTORED and not face_grey:label.text+="     I   Blink     U   Torso gaze"
			return
		if _view>=15:frame_joint(camera,_view==15,_left)
		label.text="Workwear    /    C  Body or shoulders    W  Walk or stand    T  T-pose    R  Rest    ← →  Turn    1  Original    5  Grey"
		label.text+="\nB   Shoulder comparison    "+("Rebuilt" if rebuilt else "Original")
		label.text+="    P   Posture    "+("Relaxed" if relaxed_posture else "Earlier")
		label.text+="    J   Jaw and elbows    "+("Rebuilt" if joint_fit else "Earlier")
		label.text+="\nN   Neck    E   Elbow    L   Switch arm    S   Restored face"
		return
	frame(camera,_view,_stance,_angle,_curl,_left)
	camera.size=maxf(camera.size,(2.14 if _view in [0,4] else camera.size)*size.y/maxf(1.,size.x))*1.12
	label.text="Anatomy    /    1  Body    2  Arm    3  Hand    4  Shoulder\nGrey    /    5  Torso    6  Shoulder    7  Underarm    8  Upper arm    9  Elbow    0  Abdomen    D  Deltoid\nT   T-pose     R   Rest     ↑ ↓   Blend     ← →   Turn     Space   Curl     L   Switch side\n%d°    ·    Relaxed %d%%"%[roundi(_angle),roundi(_stance*100)]
	label.text+="\nC   Fitted workwear     W   Walk     P   Relaxed posture     J   Jaw and elbows"
	label.text+="\nB   Shoulder comparison"
	if _view>=4:label.text+="    Rebuilt" if rebuilt else "    Original"
	label.text+="     S   Restored face     U   Torso gaze     F / H   Previous faces"

func _frame_gaze()->void:
	for lamp in _portrait_lights.values():lamp.directional_shadow_max_distance=4.
	_gaze.pose(_seconds)
	TorsoGaze.frame(camera,_orbit)
	label.text="Torso    /    ← →   Orbit     U   Face     1   Original"

func portrait_lighting()->void:
	if not _portrait_environment:
		_portrait_environment=_clay_environment.duplicate()
		FaceFit.background(_portrait_environment)
		for lamp in get_children():
			if not lamp is DirectionalLight3D:continue
			var white:=DirectionalLight3D.new()
			add_child(white)
			white.transform=lamp.transform
			FaceFit.light(white)
			_portrait_lights[lamp]=white
	camera.environment=_portrait_environment
	for lamp in _portrait_lights:
		lamp.hide()
		_portrait_lights[lamp].show()

func portrait_material(grey:bool,revised:=false)->void:
	if not _grey:
		_grey=StandardMaterial3D.new()
		_grey.albedo_color=Color("858585")
		_grey.roughness=.82
	var mat:=_grey if grey else null
	model.body.material_override=mat
	for eye in model.get_node("Eyes").get_children():
		eye.material_override=mat
		var side:=signf(eye.position.x)
		eye.basis=Basis(Vector3.UP,.013*side)
		if not grey:
			eye.set_instance_shader_parameter(&"eye_pose",Vector4(.013*side,0.,FaceFit.LID_REST if revised else 0.,side))
	if workwear:workwear.arms.material_override=mat

func show_restored(grey:=false)->void:
	var clothes:ArrayMesh=workwear.clothes
	if not _restored_faces.has(clothes):_restored_faces[clothes]=Portrait.build(clothes)
	model.body.mesh=_restored_faces[clothes]
	portrait_material(grey)
	if not grey:Portrait.look(model,Vector2.ZERO,0.)

func show_face(revised:bool,grey:bool,refined:=false)->void:
	var face_rebuilt:=revised or refined
	var clothes:ArrayMesh=workwear.clothes
	if face_rebuilt and not _faces.has(clothes):_faces[clothes]=FaceFit.build(clothes)
	if refined and not _refined_faces.has(clothes):_refined_faces[clothes]=FaceFit.build(_faces[clothes],true)
	model.body.mesh=_refined_faces[clothes] if refined else (_faces[clothes] if face_rebuilt else clothes)
	portrait_material(grey,face_rebuilt)

func _use_girdle(enabled:bool)->void:
	if model.narrow_girdle==enabled:return
	if model.upper_body:_torsos[model.narrow_girdle]=model.upper_body
	model.fit_girdle(enabled)
	model.upper_body=_torsos.get(enabled)

func show_workwear()->void:
	var fit_id:=int(rebuilt)+2*int(joint_fit)
	if workwear and workwear!=_outfits.get(fit_id):
		workwear.arms.material_override=null
		workwear.reset()
	_use_girdle(rebuilt)
	if not _outfits.has(fit_id):
		show_upper()
		var script:=load("res://addons/addon_character_calibration/anatomy/workwear.gd") as GDScript
		workwear=script.new()
		workwear.fit(model,joint_fit)
		_outfits[fit_id]=workwear
	else:workwear=_outfits[fit_id]
	workwear.relaxed_posture=relaxed_posture
	workwear.dress()

func walk_frame(lens:Camera3D,detail:bool,angle:float,seconds:float,amount:=1.)->void:
	if seconds<0.:workwear.stand(amount)
	else:workwear.walk(seconds)
	model.transform=Transform3D(Basis(Vector3.UP,deg_to_rad(angle)),Vector3.ZERO)
	var focus:=Vector3(0.,1.372 if detail else .90,0.)
	lens.size=.98 if detail else 1.99
	lens.look_at_from_position(focus+Vector3(0.,.20 if detail else .40,-4.),focus)

func frame_joint(lens:Camera3D,jaw:bool,left:=false)->void:
	var focus:=model.joint_position("Head")+Vector3(0.,.022,0.)
	if not jaw:
		var side:="_L" if left else "_R"
		focus=model.joint_position("Forearm"+side).lerp(model.joint_position("Hand"+side),.31)
	focus=model.transform*focus
	lens.size=.388 if jaw else .495
	lens.look_at_from_position(focus+Vector3(0.,-.24 if jaw else .12,-4.),focus)

func _process(dt:float)->void:
	if _gaze:
		_seconds=fposmod(_seconds+dt,TorsoGaze.DURATION)
		_gaze.pose(_seconds)
		return
	if walking:
		_seconds=fposmod(_seconds+dt,workwear.PERIOD)
		workwear.walk(_seconds)
	if _glance>=0.:
		var t:=_glance
		var glance:=smoothstep(.05,.17,t)*(1.-smoothstep(.65,.79,t))
		var blink:=smoothstep(.62,.697,t)*(1.-smoothstep(.731,.861,t))
		Portrait.look(model,Vector2(.23,-.08)*glance,blink)
		_glance+=dt
		if _glance>.88:
			_glance=-1.
			Portrait.look(model,Vector2.ZERO,0.)
			set_process(walking)
	elif _view==17 and _face==Face.RESTORED and not face_grey:
		Portrait.orient(model)
	if not walking:return
	if _view==17:FaceFit.frame(camera,model,perspective)
	elif _view>=15:frame_joint(camera,_view==15,_left)

func show_upper() -> void:
	_use_girdle(rebuilt)
	if not model.upper_body:
		var script:=load("res://addons/addon_character_calibration/anatomy/upper_body.gd") as GDScript
		model.upper_body=script.new().build(model)
	model.body.mesh=model.upper_body
	model.get_node("Eyes").visible=false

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

func frame(lens:Camera3D,view:int,stance:float,angle:float,curl:=0.,left:=false,close:=false) -> void:
	if view>=4:show_upper()
	else:
		_use_girdle(false)
		model.body.mesh=hand_mesh("L" if left else "R") if view==2 else model.geometry
		model.get_node("Eyes").visible=view!=2
	model.set_stance(stance,curl)
	model.force_update_all_bone_transforms()
	var tag:="L" if left else "R"
	var side:=-1. if left else 1.
	var target:=Vector3(0,.91,0)
	var spin:=Basis(Vector3.UP,deg_to_rad(angle*side))
	var focus:=target
	lens.size=1.99
	if view==1:
		focus=model.joint_position("UpperArm_"+tag).lerp(model.joint_position("Hand_"+tag),.57)
		lens.size=1.01
	elif view==2:
		var hand:=model.get_bone_global_pose(model.joints["Hand_"+tag])
		# Offset toward the thumb to keep the whole hand in a narrow crop.
		focus=hand*Vector3((.104 if close else .060)*side,0.,-.014 if close else 0.)
		# Fingers down, dorsal side towards the camera at zero yaw.
		spin=spin*Basis(Vector3.DOWN*side,Vector3.FORWARD,Vector3.RIGHT*side)*hand.basis.transposed()
		lens.size=.204 if close else .282
	elif view==3:
		focus=model.joint_position("UpperArm_"+tag)+Vector3(-.023*side,-.050 if close else -.028,0.)
		lens.size=.321 if close else .407
	elif view==4:
		focus=Vector3(0,1.165,0)
		lens.size=1.05
	elif view==5:
		focus=model.joint_position("UpperArm_"+tag)+Vector3(-.009*side,-.044,0.)
		lens.size=.404
	elif view==6:
		focus=model.joint_position("UpperArm_"+tag)+Vector3(-.021*side,-.080,0.)
		lens.size=.294
	elif view==7:
		focus=Vector3(.518*side,1.417,0.)
		lens.size=.393
	elif view==8:
		focus=Vector3(.237*side,1.088,-.026)
		lens.size=1.013
	elif view==9:
		focus=model.joint_position("UpperArm_"+tag).lerp(model.joint_position("Forearm_"+tag),.56)
		lens.size=lerpf(.345,.437,stance)
	elif view==10:
		focus=model.joint_position("Forearm_"+tag)
		lens.size=.249
	elif view==11:
		focus=Vector3(0,1.169,0.)
		lens.size=.435
	elif view==12:
		focus=model.joint_position("UpperArm_"+tag).lerp(model.joint_position("Forearm_"+tag),.26)
		lens.size=lerpf(.288,.369,stance)
	model.transform=Transform3D(spin,target-spin*focus)
	var height:=lerpf(-2.6,-1.34,stance) if view==6 else (.14 if view==0 else 0.)
	# Look across the outer shoulder when the extended arm points at the lens.
	if view==12:height=.24+5.*(1.-stance)*pow(maxf(0.,sin(deg_to_rad(angle))),4.)
	lens.look_at_from_position(target+Vector3(0,height,-3.),target)
