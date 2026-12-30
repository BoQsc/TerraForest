# SPDX-License-Identifier: 0BSD
# K20 joint weights, performance and camera data CC0-1.0.
# Bake the exact take as an editable Godot animation without a solver
# script, a character import or a dependency on the development checkout.
extends RefCounted

const Track=preload("korven_action.gd")
const TITLE:="KORVEN_Idle_Aim_Burst_Recovery"
const CLIP:="KORVEN_K20.scn"
const RATE:=float(Track.RATE)
var stage:=Node3D.new()
var animation:=Animation.new()
var player:=AnimationPlayer.new()
var paths:={}
var images:={}
var seen:={}
var sound:=AudioStreamPlayer.new()
var bones:Array[Skeleton3D]=[]
var meshes:=0
var animated:=0

func fail(reason:String) -> bool:
	print("TAKE bake rejected ",reason)
	return false

func key(node:Node,sub:String,kind:int,time:float,value:Variant,stepped:=false) -> void:
	var path:=str(stage.get_path_to(node))
	if not sub.is_empty():path+=":"+sub
	var label:=str(kind)+"/"+path
	var index:int
	if not paths.has(label):
		index=animation.add_track(kind)
		animation.track_set_path(index,NodePath(path))
		if stepped:
			animation.track_set_interpolation_type(index,Animation.INTERPOLATION_NEAREST)
			animation.value_track_set_update_mode(index,Animation.UPDATE_CONTINUOUS)
		paths[label]=index
	else:
		index=paths[label]
		# A sustained pose has only entrance and exit keys. Preserve the
		# actual easing and recoil samples, including the frame before fire.
		var count:=animation.track_get_key_count(index)
		if count>=1 and animation.track_get_key_value(index,count-1)==value:
			if count>=2 and animation.track_get_key_value(index,count-2)==value:
				animation.track_remove_key(index,count-1)
	animation.track_insert_key(index,time,value)

func transform_keys(node:Node3D,t:float,scaling:=false) -> void:
	key(node,"",Animation.TYPE_POSITION_3D,t,node.position)
	key(node,"",Animation.TYPE_ROTATION_3D,t,node.quaternion)
	if scaling:key(node,"",Animation.TYPE_SCALE_3D,t,node.scale)

func channel(node:Node,sub:String,time:float,value:Variant) -> void:
	key(node,sub,Animation.TYPE_VALUE,time,value,typeof(value)==TYPE_BOOL)

func set_owners(node:Node) -> void:
	for child in node.get_children():
		child.owner=stage
		set_owners(child)

func portable(source:Texture2D) -> Texture2D:
	if source==null:return null
	if images.has(source):return images[source]
	var data:=source.get_image()
	if data.is_compressed():data.decompress()
	if data.has_mipmaps():data.clear_mipmaps()
	var packed:=PortableCompressedTexture2D.new()
	packed.keep_compressed_buffer=true
	packed.create_from_image(data,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
	images[source]=packed
	return packed

func prepare_material(mat:Material) -> void:
	if not mat or seen.has(mat):return
	seen[mat]=true
	if mat is ShaderMaterial:
		var s:=mat as ShaderMaterial
		var cloth:Texture2D=s.get_shader_parameter("cloth_or_skin")
		var palm:Texture2D=s.get_shader_parameter("palm")
		var shader:=Shader.new()
		shader.code=s.shader.code
		s.shader=shader
		s.set_shader_parameter("cloth_or_skin",portable(cloth))
		s.set_shader_parameter("palm",portable(palm))
		if "free_fingers" in shader.code:s.set_shader_parameter("free_fingers",false)
	elif mat is BaseMaterial3D:
		for item in mat.get_property_list():
			var prop:String=item.name
			if prop.ends_with("_texture") and item.type==TYPE_OBJECT and mat.get(prop) is Texture2D:
				mat.set(prop,portable(mat.get(prop)))

func collect(scene, take,model:String) -> bool:
	stage.name="KORVEN_K20"
	stage.set_meta("license","CC0-1.0 original performance. Clyoan Public Edition 01. See authoring/ranged_weapons/NOTICE.md")
	stage.set_meta("survivor_sha256",scene.SOURCE_HASH)
	stage.set_meta("weapon_sha256",FileAccess.get_sha256(scene.DIR+model+".glb"))
	stage.set_meta("grip","K20, narrow thenar. Grip retained. Index remains short of Control.")
	scene.root.add_child(stage)
	take.base.reparent(stage,false)
	take.camera.reparent(stage,false)
	take.camera.name="FirstPerson"
	take.camera.current=true
	for light in scene.stage.get_children():
		if light is DirectionalLight3D:light.reparent(stage,false)
	for side in 2:
		var rig=take.support if side==0 else take.primary
		var old=scene.hands[side]
		var wrist:=Node3D.new()
		wrist.name="Support" if side==0 else "Primary"
		take.base.add_child(wrist)
		wrist.transform=old.transform
		var skin:MeshInstance3D=old.skin
		var skeleton:Skeleton3D=rig.skeleton
		skin.name="Skin"
		skeleton.reparent(wrist,false)
		skin.reparent(wrist,false)
		skin.skeleton=skin.get_path_to(skeleton)
		bones.append(skeleton)
		# Leave pose construction, guard and rig-authoring scripts behind.
		old.reparent(scene.stage,false)
	var fx=take.effects
	fx.flash.name="Muzzle"
	fx.core.name="Ignition"
	fx.jet.name="Jet"
	fx.lamp.name="Light"
	fx.flash.reparent(stage,false)
	for k in Track.COUNT:
		fx.cases[k].name="Case"+str(k+1)
		fx.puffs[k].name="Puff"+str(k+1)
		fx.wisps[k].name="Wisp"+str(k+1)
		for node in [fx.cases[k],fx.puffs[k],fx.wisps[k]]:
			node.reparent(stage,false)
	for m:MeshInstance3D in stage.find_children("*","MeshInstance3D",true,false):
		if not m.mesh:continue
		meshes+=1
		prepare_material(m.material_override)
		for n in m.mesh.get_surface_count():
			prepare_material(m.mesh.surface_get_material(n))
			prepare_material(m.get_surface_override_material(n))
	for node in stage.find_children("*","",true,false):
		if node.get_script():return fail("unexpected external script "+str(node))
	sound.name="Burst"
	stage.add_child(sound)
	sound.volume_db=linear_to_db(.68)
	var cue:=AudioStreamWAV.load_from_file("res://authoring/ranged_weapons/audio/burst.wav")
	if not cue or cue.mix_rate!=48000:return fail("source cue")
	var audio:=animation.add_track(Animation.TYPE_AUDIO)
	animation.track_set_path(audio,stage.get_path_to(sound))
	animation.audio_track_insert_key(audio,2.19123,cue)
	player.name="AnimationPlayer"
	animation.resource_name=TITLE
	animation.length=Track.LENGTH/RATE
	animation.step=1./RATE
	animation.loop_mode=Animation.LOOP_LINEAR
	return true

func capture(take) -> void:
	var fx=take.effects
	for frame in Track.LENGTH+1:
		var time:=frame/RATE
		take.seek(frame)
		transform_keys(take.base,time)
		key(take.trigger,"",Animation.TYPE_ROTATION_3D,time,take.trigger.quaternion)
		key(take.slide,"",Animation.TYPE_POSITION_3D,time,take.slide.position)
		channel(take.camera,"fov",time,take.camera.fov)
		for skeleton in bones:
			key(skeleton,"Forearm",Animation.TYPE_ROTATION_3D,time,skeleton.get_bone_pose_rotation(1))
		key(bones[0],"Thenar",Animation.TYPE_POSITION_3D,time,bones[0].get_bone_pose_position(17))
		for j in [2,3,4]:
			key(bones[1],bones[1].get_bone_name(j),Animation.TYPE_ROTATION_3D,time,bones[1].get_bone_pose_rotation(j))
		channel(fx.flash,"visible",time,fx.flash.visible)
		transform_keys(fx.flash,time)
		for node in [fx.core,fx.jet]:
			transform_keys(node,time,true)
			channel(node,"mesh:material:albedo_color",time,node.mesh.material.albedo_color)
		channel(fx.lamp,"light_energy",time,fx.lamp.light_energy)
		key(fx.lamp,"",Animation.TYPE_POSITION_3D,time,fx.lamp.position)
		for k in Track.COUNT:
			for node in [fx.puffs[k],fx.wisps[k],fx.cases[k]]:
				channel(node,"visible",time,node.visible)
				transform_keys(node,time,node!=fx.cases[k])
				if node!=fx.cases[k]:
					channel(node,"mesh:material:albedo_color",time,node.mesh.material.albedo_color)
	take.seek(0)
	var library:=AnimationLibrary.new()
	library.add_animation(TITLE,animation)
	player.add_animation_library("",library)
	player.autoplay=TITLE
	stage.add_child(player)
	set_owners(stage)
	for i in animation.get_track_count():animated+=animation.track_get_key_count(i)
	print("TAKE bake tracks=",animation.get_track_count()," keys=",animated," meshes=",meshes," maps=",images.size())

func compare(node:Node, take) -> bool:
	var a:AnimationPlayer=node.get_node("AnimationPlayer")
	var s:Skeleton3D=node.get_node("KORVEN_Assembly/Support/SupportRig")
	var r:Skeleton3D=node.get_node("KORVEN_Assembly/Primary/PrimaryRig")
	var lens:Camera3D=node.get_node("FirstPerson")
	var assembly:Node3D=node.get_node("KORVEN_Assembly")
	var trigger:Node3D=node.get_node(stage.get_path_to(take.trigger))
	var slide:Node3D=node.get_node(stage.get_path_to(take.slide))
	if s.get_bone_count()!=18 or r.get_bone_count()!=18:return fail("restored skeleton")
	if not a.has_animation(TITLE) or a.get_animation(TITLE).get_track_count()!=animation.get_track_count():return fail("track loss")
	var error:=0.
	var angle:=0.
	for rig in [s,r]:
		var surface:MeshInstance3D=rig.get_node("../Skin")
		if surface.get_node(surface.skeleton)!=rig or not surface.skin or surface.skin.get_bind_count()!=18:return fail("skin binding")
		var original=take.support if rig==s else take.primary
		var data:=surface.mesh.surface_get_arrays(0)
		if data[Mesh.ARRAY_VERTEX]!=original.rest or data[Mesh.ARRAY_INDEX]!=original.ids:return fail("skin topology")
		if data[Mesh.ARRAY_BONES]!=original.joints or data[Mesh.ARRAY_WEIGHTS]!=original.weights:return fail("skin weights")
		if not surface.material_override.get_shader_parameter("palm"):return fail("missing skin map")
	# Disable only the inspection copy of the audio track before jumping
	# around in time. Keep the saved clip and its single cue intact.
	var copy:=a.get_animation(TITLE).duplicate() as Animation
	var review:=AnimationLibrary.new()
	for i in copy.get_track_count():
		if copy.track_get_type(i)==Animation.TYPE_AUDIO:copy.track_set_enabled(i,false)
	review.add_animation(TITLE,copy)
	a.remove_animation_library("")
	a.add_animation_library("",review)
	a.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	a.play(TITLE)
	# Exercise direct non-monotonic seek as well as a normal playback.
	for frame in range(Track.LENGTH)+[0,77,120,132,134,144,150,191,234,299,2,163,0]:
		take.seek(frame)
		a.seek(frame/RATE,true)
		var d:=assembly.position.distance_to(take.base.position)
		error=maxf(error,maxf(d,slide.position.distance_to(take.slide.position)))
		error=maxf(error,s.get_bone_pose_position(17).distance_to(bones[0].get_bone_pose_position(17)))
		for j in [1,2,3,4]:
			var q:=absf(r.get_bone_pose_rotation(j).dot(bones[1].get_bone_pose_rotation(j)))
			angle=maxf(angle,1.-q)
		angle=maxf(angle,1.-absf(s.get_bone_pose_rotation(1).dot(bones[0].get_bone_pose_rotation(1))))
		angle=maxf(angle,1.-absf(assembly.quaternion.dot(take.base.quaternion)))
		angle=maxf(angle,1.-absf(trigger.quaternion.dot(take.trigger.quaternion)))
		if absf(lens.fov-take.camera.fov)>.001:return fail("lens track at "+str(frame))
		if node.get_node("Muzzle").visible!=take.effects.flash.visible:
			return fail("flash at "+str([frame,node.get_node("Muzzle").visible,take.effects.flash.visible]))
		for k in Track.COUNT:
			if node.get_node("Case"+str(k+1)).visible!=take.effects.cases[k].visible:return fail("case at "+str([k,frame]))
		if error>.00002 or angle>.000001:return fail("restored keys "+str([frame,error,angle]))
	a.stop()
	print("TAKE bake replay peak_mm=",error*1000.," rotation_dot_loss=",angle)
	return true

func save(scene, take,model:String, memory_only:=false) -> bool:
	take.seek(0)
	if not collect(scene,take,model):return false
	capture(take)
	var baked:=PackedScene.new()
	if baked.pack(stage)!=OK:return fail("packing")
	var check:=baked.instantiate()
	if not check:return fail("instantiate")
	(check.get_node("AnimationPlayer") as AnimationPlayer).autoplay=""
	scene.root.add_child(check)
	var ok:=compare(check,take)
	check.free()
	if not ok:return false
	if memory_only:
		stage.free()
		return true
	var path:String=scene.output.path_join(CLIP)
	if ResourceSaver.save(baked,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)!=OK:return fail("save")
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f:return fail("missing scene")
	var size:=f.get_length()
	f.close()
	print("TAKE baked bytes=",size)
	if size<1000000 or size>13500*1024:return fail("scene size")
	var deps:=ResourceLoader.get_dependencies(path)
	if not deps.is_empty():return fail("external resources "+str(deps).left(200))
	var loaded:=ResourceLoader.load(path,"PackedScene",ResourceLoader.CACHE_MODE_IGNORE_DEEP) as PackedScene
	if not loaded:return fail("reopen")
	var instance:=loaded.instantiate()
	(instance.get_node("AnimationPlayer") as AnimationPlayer).autoplay=""
	scene.root.add_child(instance)
	ok=compare(instance,take)
	instance.free()
	stage.free()
	return ok
