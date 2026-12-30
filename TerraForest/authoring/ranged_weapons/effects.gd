# SPDX-License-Identifier: 0BSD
# Original effect maps, brass profile and motion CC0-1.0.
extends RefCounted

const DIR:="res://authoring/ranged_weapons/effects/"
var flash:=Node3D.new()
var core:MeshInstance3D
var jet:MeshInstance3D
var lamp:=OmniLight3D.new()
var puffs:Array[MeshInstance3D]=[]
var wisps:Array[MeshInstance3D]=[]
var cases:Array[MeshInstance3D]=[]
var textures:={}

func card(parent:Node3D,id:String,hot:bool) -> MeshInstance3D:
	if not textures.has(id):
		var texture:=Image.load_from_file(DIR+id+".png")
		texture.generate_mipmaps()
		textures[id]=ImageTexture.create_from_image(texture)
	var material:=StandardMaterial3D.new()
	material.albedo_texture=textures[id]
	material.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	if hot:material.blend_mode=BaseMaterial3D.BLEND_MODE_ADD
	var quad:=QuadMesh.new()
	quad.size=Vector2.ONE
	quad.material=material
	var node:=MeshInstance3D.new()
	node.mesh=quad
	node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(node)
	return node

func prepare(stage:Node3D) -> void:
	stage.add_child(flash)
	core=card(flash,"ignition",true)
	jet=card(flash,"jet",true)
	flash.add_child(lamp)
	lamp.light_color=Color("ffd19d")
	lamp.omni_range=.94
	lamp.shadow_enabled=false
	var brass:=CylinderMesh.new()
	brass.height=.0195
	brass.top_radius=.00445
	brass.bottom_radius=.0048
	brass.radial_segments=12
	brass.cap_top=false
	brass.rings=0
	var alloy:=StandardMaterial3D.new()
	alloy.albedo_color=Color("bf9954")
	alloy.metallic=.67
	alloy.roughness=.34
	alloy.cull_mode=BaseMaterial3D.CULL_DISABLED
	brass.material=alloy
	for i in 4:
		puffs.append(card(stage,"puff",false))
		wisps.append(card(stage,"drift",false))
		var casing:=MeshInstance3D.new()
		casing.mesh=brass
		casing.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		stage.add_child(casing)
		cases.append(casing)

func set_alpha(node:MeshInstance3D,a:float) -> void:
	var mat:=node.mesh.surface_get_material(0) as StandardMaterial3D
	mat.albedo_color=Color(1.,1.,1.,clampf(a,0.,1.))

func update(age:float,body:Transform3D,tip:Vector3,rifle:bool,aiming:bool) -> void:
	# Two small additive cards. Place the root at the animated muzzle,
	# with the jet extending forward along the gun's local -Z.
	var scale:=1.52 if rifle else 1.
	var side:=-1. if aiming else 1.
	flash.visible=age>=-.00001 and age<.042
	if flash.visible:
		var pulse:=exp(-age*55.)
		var radius:=scale*(.128+age*.88)
		flash.transform=Transform3D(body.basis,body*tip)
		core.global_transform=Transform3D(Basis(Vector3.BACK,side*.37+age*7.).scaled(Vector3.ONE*radius),body*(tip+Vector3.FORWARD*.029))
		var length:=scale*(.169+age*1.6)
		jet.transform=Transform3D(Basis(Vector3.BACK*length,Vector3.UP*radius,Vector3.LEFT),Vector3.FORWARD*(.40*length))
		set_alpha(core,pulse*(.54 if aiming else .97))
		set_alpha(jet,pulse)
		lamp.position=Vector3(0.,.015,.026)
		lamp.light_energy=(1.03 if rifle else .51)*pulse
	for i in cases.size():
		puffs[i].hide()
		wisps[i].hide()
		cases[i].hide()

func trail(i:int,age:float,release:Transform3D,tip:Vector3,rifle:bool,shot:int) -> void:
	var scale:=1.52 if rifle else 1.
	var side:=-1. if shot%2 else 1.
	var puff:=puffs[i]
	var drift:=wisps[i]
	var casing:=cases[i]
	# Gas expands into the old shot line, then slows and lifts. It must not
	# follow the slide back or move when the player returns to idle.
	var origin:=release*tip
	puff.visible=age>=.015 and age<.38
	drift.visible=age>=.035 and age<.49
	var travel:=1.-exp(-10.*maxf(age,0.))
	var lift:=Vector3(.048*side,.143,0.)*age
	var advance:=release.basis.z*(-.133*scale*travel)
	if puff.visible:
		var radius:=(.045+.173*travel)*scale
		puff.transform=Transform3D(Basis(Vector3.BACK,side*(.4+age)).scaled(Vector3.ONE*radius),origin+advance+lift)
		set_alpha(puff,.56*smoothstep(.015,.057,age)*(1.-smoothstep(.085,.38,age)))
	if drift.visible:
		var radius:=(.105+.185*travel)*scale
		drift.transform=Transform3D(Basis(Vector3.BACK,-side*(.3+age*.78)).scaled(Vector3.ONE*radius),origin+advance*.65+lift*1.6)
		set_alpha(drift,.32*smoothstep(.035,.106,age)*(1.-smoothstep(.119,.49,age)))
	casing.visible=age>=.025 and age<.43
	if casing.visible:
		var flight:=age-.025
		var port:=Vector3(.023,.077,.04) if rifle else Vector3(.012,.036,-.048)
		casing.position=release*port+Vector3(1.97+.1*i,1.33+.083*i-.5*9.81*flight,.41)*flight
		casing.rotation=Vector3(17.*flight,3.8*flight,25.*flight)
		casing.scale=Vector3(1.,1.65 if rifle else 1.,1.)
