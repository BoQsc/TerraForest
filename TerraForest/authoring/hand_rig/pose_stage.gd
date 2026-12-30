# SPDX-License-Identifier: 0BSD
extends Node3D
const Session=preload("pose_session.gd")
const Guard=preload("pose_guard.gd")
const ANGLES:=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT,Vector3.RIGHT,Vector3.UP]
const LOOKS:=["Back","Palm","Thumb","Little","Tips"]
var pair:Session
var camera:=Camera3D.new()
var guide:=Node3D.new()
var axle:=MeshInstance3D.new()
var reference:=[MeshInstance3D.new(),MeshInstance3D.new()]
var mode:=0
var view:=0
var guides:=false
var active:=1
var zoom:=1.

func setup(session:Session)->void:
	pair=session
	add_child(camera)
	add_child(guide)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202a35")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("e6f3ff")
	env.ambient_light_energy=.57
	env.ssao_enabled=true
	env.ssao_radius=.033
	env.ssao_intensity=2.2
	env.ssao_light_affect=.50
	camera.environment=env
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.03
	camera.current=true
	for v in [Vector3(-42.,-39.,1.16),Vector3(-25.,147.,1.03),Vector3(22.,66.,.48)]:
		var light:=DirectionalLight3D.new()
		add_child(light)
		if v.y<0:
			light.shadow_enabled=true
			light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
			light.directional_shadow_max_distance=1.2
			light.shadow_bias=.015
			light.shadow_normal_bias=.5
			light.shadow_opacity=.74
		light.rotation_degrees=Vector3(v.x,v.y,0)
		light.light_energy=v.z
		light.light_color=Color("ffeedd") if v.y<0 else Color("cde6ff")
	for i in 2:
		add_child(reference[i])
		reference[i].position=pair.hands[i].position
	var shaft:=CylinderMesh.new()
	shaft.top_radius=Guard.RAD*.001
	shaft.bottom_radius=shaft.top_radius
	shaft.height=.43
	shaft.radial_segments=64
	var steel:=StandardMaterial3D.new()
	steel.albedo_color=Color("669191")
	steel.roughness=.38
	shaft.material=steel
	axle.mesh=shaft
	axle.rotate_z(PI*.5)
	axle.position=Vector3(0,Guard.BAR.x,Guard.BAR.y)*.001
	add_child(axle)
	update_view()

func overlay()->void:
	for child in guide.get_children():child.free()
	if not guides or mode!=0:return
	var rig:=pair.hands[active]
	guide.transform=rig.transform
	var m:=StandardMaterial3D.new()
	m.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test=true
	m.render_priority=10
	m.albedo_color=Color("72ebd1")
	var marker:=SphereMesh.new()
	marker.radius=.0017
	marker.height=.0034
	marker.material=m
	var line:=ImmediateMesh.new()
	line.surface_begin(Mesh.PRIMITIVE_LINES,m)
	for j in rig.joints.size():
		var pin:=MeshInstance3D.new()
		pin.mesh=marker
		pin.position=rig.joints[j]
		guide.add_child(pin)
		if j>0:
			line.surface_add_vertex(rig.joints[0 if (j-1)%4==0 else j-1])
			line.surface_add_vertex(pin.position)
	line.surface_end()
	var rods:=MeshInstance3D.new()
	rods.mesh=line
	guide.add_child(rods)

func look(axis:Vector3,center:Vector3,size_m:float,shift:bool)->void:
	camera.size=size_m
	camera.h_offset=size_m*170./720. if shift else 0.
	camera.position=center+axis.normalized()*.65
	camera.look_at(center,Vector3.FORWARD if axis==Vector3.UP else Vector3.UP)

func update_view()->void:
	var single:=view in [2,3] or zoom>1.3
	for i in 2:
		var show_side:bool=not single or active==i
		pair.hands[i].visible=mode==0 and show_side
		reference[i].visible=mode!=0 and show_side
		var sample:=pair.references[i]
		var instance:MeshInstance3D=reference[i]
		instance.transform=pair.closed[i].transform if mode==2 else pair.opened[i].transform
		instance.mesh=sample.mesh if mode==2 else pair.opened[i].source
		if mode==2:instance.set_blend_shape_value(0,sample.feed)
		# Compare the two hands in wrist space, with the captured elbow
		# correction and finger release, independent of the weapon camera.
		for joint in ["joint_turn","joint_end"]:
			instance.set_instance_shader_parameter(joint,sample[joint] if mode==2 else null)
	axle.visible=mode==0 and pair.bar
	var axis:Vector3=ANGLES[view]
	if active==0 and view in [2,3]:axis=-axis
	var center:=Vector3(0,.068,-.017)
	if single:center.x=pair.hands[active].position.x
	var span:=.277
	if view==4:center.z=-.03
	look(axis,center,span/zoom,true)
	overlay()
