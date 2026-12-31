# SPDX-License-Identifier: 0BSD
# Pose the original imported skin in a disposable authoring scene. The
# fitted surfaces include their forearms. No gameplay character is mounted.
extends Node3D
var skeleton:Skeleton3D
var camera:=Camera3D.new()
var palms:=[MeshInstance3D.new(),MeshInstance3D.new()]
var ids:={}
var floor_model:=MeshInstance3D.new()

func setup()->bool:
	add_child(camera)
	camera.current=true
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.025
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202a34")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("cedef2")
	env.ambient_light_energy=.61
	env.ssao_enabled=true
	env.ssao_radius=.054
	env.ssao_intensity=1.84
	camera.environment=env
	for v in [Vector3(-38,142,1.48),Vector3(-24,-123,.68),Vector3(-53,-27,1.58)]:
		var sun:=DirectionalLight3D.new()
		add_child(sun)
		sun.rotation_degrees=Vector3(v.x,v.y,0)
		sun.light_energy=v.z
		sun.light_color=Color("fff1d8") if v.y>0 else Color("daebff")
		sun.shadow_enabled=v.y>0
		sun.directional_shadow_max_distance=7.
	var plane:=PlaneMesh.new()
	plane.size=Vector2(200.,200.)
	var shader:=ShaderMaterial.new()
	shader.shader=Shader.new()
	shader.shader.code="""shader_type spatial;
void fragment() {
	vec2 p = (UV-.5)*200.;
	vec2 m = abs(fract(4.*p+.5)-.5)/max(fwidth(p*4.),vec2(.0001));
	float line = 1.-smoothstep(.15,1.,min(m.x,m.y));
	float ring = 1.-smoothstep(.002,.006,abs(length(p)-.88));
	float light = exp(-dot(p,p)*.33);
	vec2 contact = vec2((abs(p.x)-.108)/.067, (p.y-.023)/.153);
	float shadow = .66 * exp(-dot(contact,contact)) + .19 * exp(-dot(p,p)*9.);
	ALBEDO = (vec3(.009,.014,.021) + light*(vec3(.032,.039,.048)+line*.016+ring*vec3(.02,.061,.056))) * (1.-shadow);
	ROUGHNESS = .92;
}"""
	plane.material=shader
	floor_model.mesh=plane
	add_child(floor_model)
	var gltf:=GLTFDocument.new()
	var state:=GLTFState.new()
	if gltf.append_from_file(preload("../lab_survivor/fitted.gd").CURRENT,state)!=OK:return false
	var actor:=gltf.generate_scene(state,60.,false,false)
	if not actor:return false
	add_child(actor)
	var found:=actor.find_children("*","Skeleton3D",true,false)
	if found.size()!=1:return false
	skeleton=found[0]
	if skeleton.get_bone_count()!=57:return false
	for i in skeleton.get_bone_count():ids[String(skeleton.get_bone_name(i))]=i
	for part in actor.find_children("*","MeshInstance3D",true,false):
		part.visible=part.skin!=null and not str(part.name).begins_with("SkinHand")
	for palm in palms:add_child(palm)
	camera.make_current()
	return true

static func uniform(q:Quaternion)->Vector4:
	return Vector4(q.x,q.y,q.z,q.w)

func display(f:Dictionary)->void:
	var bones:Dictionary=f.bones
	for key in bones:
		var i:int=ids[key]
		var parent:=skeleton.get_bone_parent(i)
		var m:Transform3D=bones[key]
		if parent>=0:
			var base:Transform3D=bones[String(skeleton.get_bone_name(parent))]
			m=base.affine_inverse()*m
		skeleton.set_bone_pose(i,m)
	for side in 2:
		var limb:Dictionary=f.arms[side]
		var palm:MeshInstance3D=palms[side]
		palm.transform=limb.wrist
		palm.mesh=limb.shape.mesh
		palm.material_override=limb.shape.material
		palm.set_instance_shader_parameter(&"joint_turn",uniform(limb.turn))
		palm.set_instance_shader_parameter(&"joint_end",uniform(limb.end))

func look(target:Vector3,yaw:float,elevation:float,size:float,offset:=0.)->void:
	var angle:=deg_to_rad(yaw)
	var dir:=Vector3(sin(angle),tan(deg_to_rad(elevation)),-cos(angle)).normalized()
	camera.size=size
	camera.look_at_from_position(target+dir*3.5,target,Vector3.UP)
	camera.position+=camera.basis.x*offset*size

func close_hand(f:Dictionary,side:int,view:int)->void:
	var hand:Transform3D=f.arms[side].wrist
	var sign_side:=1. if side else -1.
	var from:Vector3=[Vector3.BACK,Vector3.FORWARD,Vector3.LEFT*sign_side,Vector3.RIGHT*sign_side,Vector3(0,1,.87).normalized()][view]
	var centre:=hand*Vector3(0,.088,-.012)
	camera.h_offset=0.
	camera.size=.26
	camera.look_at_from_position(centre+hand.basis*from*.29,centre,hand.basis*(Vector3.BACK if view==4 else Vector3.UP))
