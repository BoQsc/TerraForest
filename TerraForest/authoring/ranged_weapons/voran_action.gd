# SPDX-License-Identifier: 0BSD
# Original VORAN joint and motion keys CC0-1.0.
extends RefCounted

const Rig=preload("voran_rig.gd")
const Writer=preload("korven_bake.gd")
const HOME:="res://authoring/ranged_weapons/"
const TITLE:="VORAN_Idle_Aim_Fire_Recovery"
const FILE:="VORAN_Motion.scn"
const FRAMES:=300
const RATE:=60.
const SHOTS:=[124,155,190]
const NOZZLE:=Vector3(0.,.032726,-.14317)
const REAR:=Vector3(0.,.04931,.015972)
const FRONT:=Vector3(0.,.04813,-.1266)
const PIVOT:=Vector3(-.003,-.017,.041)
const RACK:=[0.,.0112,.01484,.0143,.010,.0053,.0015,0.]
var stage:Node3D
var assembly:Node3D
var camera:Camera3D
var trigger:Node3D
var slide:Node3D
var bridge:Node3D
var slide_origin:Vector3
var bridge_origin:Vector3
var ready:Transform3D
var aimed:Transform3D
var fov:float
var aim:=0.
var kick:=0.
var reach:=0.
var press:=0.
var fx
var hands:Array=[]
var releases:Array[Transform3D]=[]
var player:AnimationPlayer

func locate(node:Node3D) -> void:
	stage=node
	camera=node.get_node("FirstPerson")
	assembly=node.get_node("VORAN_Assembly")
	trigger=assembly.get_node("Pistol/Body/Trigger")
	slide=assembly.get_node("Pistol/Body/Slide")
	bridge=slide.get_node("Bridge")

static func transition(a:float,b:float,n:float) -> float:
	var u:=clampf((n-a)/(b-a),0.,1.)
	return u*u*u*(10.+u*(6.*u-15.))

func placement(n:float) -> Transform3D:
	aim=transition(43.,99.,n)*(1.-transition(220.,276.,n))
	var brace:=transition(65.,108.,n)*(1.-transition(197.,247.,n))
	var u:=n/FRAMES
	var envelope:=transition(0.,16.,n)*(1.-transition(280.,300.,n))
	var breath:=envelope*(1.-brace)*sin(TAU*u*1.72)
	var side:=envelope*(1.-brace)*sin(TAU*u*1.17+.59)
	var lift:=sin(PI*aim)
	var turn:=Basis.IDENTITY.slerp(ready.basis*aimed.basis.transposed(),aim)
	var drift:=Vector3(.0032*side+.005*lift,.0039*breath-.005*lift,-.003*breath+.012*lift)
	var roll:=.46*side-3.1*lift
	var yaw:=.23*side
	var push:=0.
	kick=.22*breath
	for i in SHOTS.size():
		var age:float=(n-SHOTS[i])/RATE
		if age<0.:continue
		var strength:float=[1.,.91,1.04][i]
		var decay:=1.-transition(.35,.55,age)
		var pulse:=(1.-exp(-120.*age))*exp(-22.*age)*decay
		var rise:=(1.-exp(-58.*age))*exp(-10.*age)*decay
		var settle:=sin(19.*age)*exp(-7.3*age)*decay
		kick+=strength*(5.2*rise+1.6*settle)
		yaw+=rise*[.52,-.41,.63][i]+.19*settle
		roll+=rise*[1.36,.62,-.91][i]
		push+=strength*(.026*pulse+.0045*settle)
	if n<=0. or n>=FRAMES:return Transform3D.IDENTITY
	var centre:=REAR.lerp(ready*(aimed.affine_inverse()*REAR),aim)+ready.basis*drift
	var load:=Basis.from_euler(Vector3(kick,yaw,roll)*PI/180.)
	return Transform3D(turn,centre-turn*REAR)*Transform3D(load,PIVOT-load*PIVOT+Vector3.BACK*push)

func pose(n:int) -> void:
	assembly.transform=placement(n)
	camera.fov=lerpf(fov,29.8,aim)
	reach=transition(72.,110.,n)*(1.-transition(207.,244.,n))
	var dt:=1000
	press=0.
	for fire:int in SHOTS:
		var age:=n-fire
		press+=transition(-11.,0.,age)*(1.-transition(3.,14.,age))
		if age>=0:dt=age
	var travel:float=RACK[dt] if dt<RACK.size() else 0.
	slide.position=slide_origin+Vector3.BACK*travel
	bridge.position=bridge_origin+Vector3.FORWARD*travel+Vector3.DOWN*(travel*.113)
	trigger.rotation.x=-deg_to_rad(12.)*press
	for rig in hands:rig.drive(aim,kick,reach,press)
	fx.update(dt/RATE,assembly.transform,NOZZLE,false,true)
	if fx.flash.visible:
		fx.lamp.light_energy*=.29
		fx.set_alpha(fx.core,.72*exp(-dt*.95))
		fx.core.scale*=1.24
	for k in SHOTS.size():
		var age:float=(n-SHOTS[k])/RATE
		if age<0. or age>.52:continue
		fx.trail(k,age,releases[k],NOZZLE,false,k)
		if fx.cases[k].visible:
			var t:=age-.025
			var speed:=Vector3(1.63+.09*k,1.05+.12*k,.41)
			var pos:=releases[k]*(Vector3(.012,.036,-.042)+speed*t)+Vector3.DOWN*4.905*t*t
			fx.cases[k].transform=Transform3D(releases[k].basis*Basis.from_euler(
				Vector3(24.*t+.48*k,8.*t,34.*t+.37*k)),pos)

func prepare_fx(writer) -> void:
	fx=preload("effects.gd").new()
	fx.prepare(stage)
	fx.flash.name="MuzzleFlash"
	fx.core.name="Ignition"
	fx.jet.name="Jet"
	fx.lamp.name="Light"
	var cards:Array=[fx.core,fx.jet]
	for group in [fx.cases,fx.puffs,fx.wisps]:group.pop_back().free()
	for k in SHOTS.size():
		fx.cases[k].name="Brass"+str(k)
		fx.puffs[k].name="Puff"+str(k)
		fx.wisps[k].name="Wisp"+str(k)
		cards.append_array([fx.puffs[k],fx.wisps[k]])
	for card in cards:writer.prepare_material(card.mesh.material)
	for fire in SHOTS:releases.append(placement(fire))

func sound(writer) -> bool:
	# Two original stereo effects, with the direct report and outdoor tail
	# aligned at each shot. One shared cue per layer and three keys.
	for i in 2:
		var audio:=AudioStreamPlayer.new()
		audio.name="Field" if i else "Sidearm"
		audio.volume_db=linear_to_db(.32 if i else .62)
		stage.add_child(audio)
		var cue:=AudioStreamWAV.load_from_file(HOME+"audio/"+("pistol_field.wav" if i else "sidearm.wav"))
		if not cue or cue.mix_rate!=48000 or not cue.stereo:return false
		var track:int=writer.animation.add_track(Animation.TYPE_AUDIO)
		writer.animation.track_set_path(track,stage.get_path_to(audio))
		writer.animation.audio_track_set_use_blend(track,false)
		for fire in SHOTS:
			writer.animation.audio_track_insert_key(track,fire/RATE-(10151. if i else 824.)/48000.,cue)
	return true

func capture(writer) -> void:
	for n in FRAMES+1:
		pose(n)
		var t:=n/RATE
		writer.transform_keys(assembly,t)
		writer.key(slide,"",Animation.TYPE_POSITION_3D,t,slide.position)
		writer.key(bridge,"",Animation.TYPE_POSITION_3D,t,bridge.position)
		writer.key(trigger,"",Animation.TYPE_ROTATION_3D,t,trigger.quaternion)
		writer.channel(camera,"fov",t,camera.fov)
		for rig in hands:
			var sk:Skeleton3D=rig.skeleton
			for i in range(1,2 if rig.side else 5):
				writer.key(sk,sk.get_bone_name(i),Animation.TYPE_ROTATION_3D,t,sk.get_bone_pose_rotation(i))
		writer.channel(fx.flash,"visible",t,fx.flash.visible)
		writer.transform_keys(fx.flash,t)
		for part in [fx.core,fx.jet]:
			writer.transform_keys(part,t,true)
			writer.channel(part,"mesh:material:albedo_color",t,part.mesh.material.albedo_color)
		writer.channel(fx.lamp,"light_energy",t,fx.lamp.light_energy)
		writer.key(fx.lamp,"",Animation.TYPE_POSITION_3D,t,fx.lamp.position)
		for i in SHOTS.size():
			for part in [fx.puffs[i],fx.wisps[i],fx.cases[i]]:
				writer.channel(part,"visible",t,part.visible)
				writer.transform_keys(part,t,part!=fx.cases[i])
				if part!=fx.cases[i]:
					writer.channel(part,"mesh:material:albedo_color",t,part.mesh.material.albedo_color)
	pose(0)

# Loading a PortableCompressedTexture2D drops the encoded backing buffer.
# Re-embed every map before saving, including those on the pistol materials.
func embed_maps(writer) -> void:
	for m in assembly.find_children("*","MeshInstance3D",true,false):
		for n in m.mesh.get_surface_count():
			for mat in [m.material_override,m.mesh.surface_get_material(n),m.get_surface_override_material(n)]:
				if not mat:continue
				if mat is ShaderMaterial:
					if writer.seen.has(mat):continue
					writer.seen[mat]=true
					for entry in mat.shader.get_shader_uniform_list():
						var tex=mat.get_shader_parameter(entry.name)
						if tex is Texture2D:mat.set_shader_parameter(entry.name,writer.portable(tex))
				else:writer.prepare_material(mat)
	print("VORAN embedded maps=",writer.images.size())

func build(tree:SceneTree,node:Node3D,output:String) -> bool:
	locate(node)
	stage.name="VORAN_Motion"
	stage.set_meta("rest_sha256",FileAccess.get_sha256(HOME+"VORAN_Fitted.scn"))
	stage.set_meta("take","CC0-1.0 motion. See authoring/ranged_weapons/NOTICE.md for audio and source credits.")
	assembly.get_node("Guides").free()
	slide_origin=slide.position
	bridge_origin=bridge.position
	ready=camera.transform
	fov=camera.fov
	aimed=Transform3D(Basis.IDENTITY,REAR+(REAR-FRONT)*2.93).looking_at(FRONT)
	for side in ["Support","Primary"]:
		var rig:=Rig.new()
		if not rig.bind(assembly.get_node(side),side=="Support"):return false
		hands.append(rig)
	var writer:=Writer.new()
	writer.stage.free()
	writer.stage=stage
	writer.sound.free()
	embed_maps(writer)
	prepare_fx(writer)
	if not sound(writer):return false
	capture(writer)
	var clip:Animation=writer.animation
	clip.resource_name=TITLE
	clip.length=FRAMES/RATE
	clip.step=1./RATE
	clip.loop_mode=Animation.LOOP_LINEAR
	var lib:=AnimationLibrary.new()
	lib.add_animation(TITLE,clip)
	player=writer.player
	player.name="AnimationPlayer"
	player.add_animation_library("",lib)
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	player.autoplay=TITLE
	stage.add_child(player)
	writer.set_owners(stage)
	var count:=0
	for i in clip.get_track_count():count+=clip.track_get_key_count(i)
	print("VORAN tracks=",clip.get_track_count()," keys=",count," skeletons=2 bones=36")
	player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_IDLE
	var pack:=PackedScene.new()
	if pack.pack(stage)!=OK:return false
	var path:=output.path_join(FILE)
	if ResourceSaver.save(pack,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:return false
	if not ResourceLoader.get_dependencies(path).is_empty():return false
	pack=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP)
	var copy:=pack.instantiate()
	var a:AnimationPlayer=copy.get_node("AnimationPlayer")
	if a.autoplay!=StringName(TITLE):return false
	a.autoplay=""
	tree.root.add_child(copy)
	var replay=load(HOME+"voran_action.gd").new()
	if not replay.setup_replay(copy,a):return false
	var err:=0.
	var angle:=0.
	for n in range(FRAMES+1)+[227,155,17,125,94,0]:
		# Check the authored end pose directly before looping.
		pose(n)
		a.seek(n/RATE,true)
		var other:Node3D=replay.assembly
		err=maxf(err,assembly.position.distance_to(other.position))
		err=maxf(err,slide.position.distance_to(replay.slide.position))
		err=maxf(err,bridge.position.distance_to(replay.bridge.position))
		angle=maxf(angle,1.-absf(assembly.quaternion.dot(other.quaternion)))
		angle=maxf(angle,1.-absf(trigger.quaternion.dot(replay.trigger.quaternion)))
		if absf(camera.fov-replay.camera.fov)>.001:return false
		if fx.flash.visible!=copy.get_node("MuzzleFlash").visible:return false
		for rig in hands:
			var sk:Skeleton3D=copy.get_node(stage.get_path_to(rig.skeleton))
			for j in range(1,5):
				angle=maxf(angle,1.-absf(sk.get_bone_pose_rotation(j).dot(rig.skeleton.get_bone_pose_rotation(j))))
	print("VORAN reload max_mm=",err*1000.," angle_dot_error=",angle)
	var valid:bool=err<.00002 and angle<.000001 and replay.verify(tree,copy)
	copy.free()
	return valid

func setup_replay(node:Node3D,a:AnimationPlayer) -> bool:
	locate(node)
	player=a
	if not a.has_animation(TITLE):return false
	var clip:=a.get_animation(TITLE).duplicate() as Animation
	var sounds:=0
	for i in clip.get_track_count():
		if clip.track_get_type(i)==Animation.TYPE_AUDIO:
			if clip.track_get_key_count(i)!=3:return false
			clip.track_set_enabled(i,false)
			sounds+=1
	var lib:=AnimationLibrary.new()
	lib.add_animation(TITLE,clip)
	a.remove_animation_library("")
	a.add_animation_library("",lib)
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.play(TITLE)
	a.seek(0.,true)
	return sounds==2

func verify(tree:SceneTree,node:Node3D) -> bool:
	var original:Node3D=load(HOME+"VORAN_Fitted.scn").instantiate()
	var rest:Node3D=original.get_node("VORAN_Assembly")
	var ok:=true
	for side in ["Support","Primary"]:
		var skin:MeshInstance3D=assembly.get_node(side+"/Skin")
		var sk:=skin.get_node(skin.skeleton) as Skeleton3D
		var before:MeshInstance3D=rest.get_node(side+"/Skin")
		var mesh:=skin.mesh.surface_get_arrays(0)
		var base:=before.mesh.surface_get_arrays(0)
		ok=ok and sk.get_bone_count()==18 and skin.skin.get_bind_count()==18
		ok=ok and skin.get_parent().transform.is_equal_approx(before.get_parent().transform)
		for i in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_INDEX,Mesh.ARRAY_CUSTOM0,Mesh.ARRAY_CUSTOM1,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2]:
			ok=ok and mesh[i]==base[i]
		var mat:=skin.mesh.surface_get_material(0) as ShaderMaterial
		for key in ["palm","cloth_or_skin"]:
			var tex:=mat.get_shader_parameter(key) as Texture2D
			var orig:=before.mesh.surface_get_material(0).get_shader_parameter(key) as Texture2D
			ok=ok and tex!=null and tex.get_width()>64 and tex.get_size()==orig.get_size() and tex.get_image()!=null
	original.free()
	var flashes:=0
	var max_error:=0.
	var start:=slide.position
	var finger:=assembly.get_node("Primary/PrimaryRig") as Skeleton3D
	for n in FRAMES+1:
		player.seek(n/RATE,true)
		if n==0 or n==FRAMES:
			ok=ok and assembly.transform.is_equal_approx(Transform3D.IDENTITY) and finger.get_bone_pose_rotation(4).is_equal_approx(Quaternion.IDENTITY)
		if n in [110,121]:
			for mark in [REAR,FRONT]:
				var p:=camera.to_local(assembly.to_global(mark))
				max_error=maxf(max_error,Vector2(p.x,p.y).length())
		if n in SHOTS:
			ok=ok and absf(trigger.rotation.x+deg_to_rad(12.))<.0001 and node.get_node("MuzzleFlash").visible
			flashes+=1
		if n-2 in SHOTS:ok=ok and absf(slide.position.z-start.z-.01484)<.00001
		if n-4 in SHOTS:ok=ok and node.get_node("Brass"+str(SHOTS.find(n-4))).visible
	player.seek(0.,true)
	print("VORAN checked frames=301 flashes=",flashes," sight_error_mm=",max_error*1000.," rest=",ok)
	return ok and max_error<.00001

func sweep(output:String) -> bool:
	# Save the two wrist-local palettes from the real player, including the
	# actual uploaded weight stencil. No per-frame mesh copies are stored.
	var f:=FileAccess.open(output.path_join("poses.bin"),FileAccess.WRITE)
	if not f:return false
	for side in ["Support","Primary"]:
		var surface:MeshInstance3D=assembly.get_node(side+"/Skin")
		var data:=surface.mesh.surface_get_arrays(0)
		f.store_buffer(data[Mesh.ARRAY_BONES].to_byte_array())
		f.store_buffer(data[Mesh.ARRAY_WEIGHTS].to_byte_array())
	for n in FRAMES+1:
		player.seek(n/RATE,true)
		f.store_float(trigger.rotation.x)
		f.store_float(slide.position.z)
		for side in ["Support","Primary"]:
			var skin:MeshInstance3D=assembly.get_node(side+"/Skin")
			var sk:=skin.get_node(skin.skeleton) as Skeleton3D
			sk.force_update_all_bone_transforms()
			for i in range(1,5):
				var tr:=sk.get_bone_global_pose(i)*skin.skin.get_bind_pose(i)
				for p in [tr.basis.x,tr.basis.y,tr.basis.z,tr.origin]:
					f.store_buffer(PackedFloat32Array([p.x,p.y,p.z]).to_byte_array())
	f.close()
	return true

func render(tree:SceneTree,mode:String,output:String) -> bool:
	var script:=load(HOME+"voran_movie.gd") as Script
	if not script or not script.can_instantiate():return false
	return await script.new().run(tree,self,mode,output)
