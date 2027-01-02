# SPDX-License-Identifier: 0BSD
# Fixed workload, passive avatars and shared pickup storage. No input or saves.
extends SceneTree

const Avatar = preload("res://addons/addon_character_calibration/anatomy/survivor_display.gd")
const Pickups = preload("res://addons/world_runtime/material_pickups.gd")
const Persistence = preload("res://addons/world_runtime/world_persistence.gd")
const Icons = preload("res://addons/player_runtime/item_icons.gd")
const STEPS := 180
var failures := 0
var folder := ""

func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	if folder.is_empty():quit(2)
	else:run.call_deferred()

func check(ok:bool,label:String) -> void:
	if not ok:
		failures+=1
		push_error(label)

func foreground(lab:Node3D,id:int) -> void:
	var provider:=load("res://addons/addon_clyoan_weapons/selection.gd") as Script
	var pair:Node3D=provider.WeaponView.new()
	pair.current=id
	lab.third=false
	lab.sample(1./60.)
	lab.present(1.,1./60.)
	lab.view.add_child(pair)
	var kit:PackedScene=load(provider.ASSETS[id])
	pair.prepare(kit.instantiate())
	var parts:RefCounted=provider.Parts.new(lab)
	var reloads:=[]
	pair.rifle_reload_finished.connect(func():reloads.append(id))
	pair.mount(parts,false)
	check(parts._replacement==pair and not pair.rifle_action("Fire"),"first-person draw blocks early shot")
	for i in 30:pair._process(1./60.)
	check(pair.rifle_action("Fire") and pair.assembly.transform.is_finite(),"fitted first-person shot")
	for i in 30:pair._process(1./60.)
	check(pair.rifle_action("Reload") and not pair.rifle_action("Fire"),"block first-person shot during reload")
	pair._process(.25)
	pair.cancel_rifle_reload()
	check(reloads.is_empty() and not pair.reloading,"interrupted reload cannot credit rounds")
	check(pair.rifle_action("Reload"),"restart first-person reload")
	for i in 360:pair._process(1./60.)
	check(reloads==[id] and not pair.reloading,"one completion for one reload")
	pair.unmount()
	check(parts._replacement==null,"restore ordinary arms")
	pair.free()
	parts.dispose()
	lab.third=true
	lab.sample(1./60.)
	lab.present(1.,1./60.)

func offline() -> void:
	var player:=CharacterBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	player.add_child(shape)
	root.add_child(player)
	var lab:=preload("res://addons/addon_character_calibration/player_view.gd").new()
	lab.third=true
	lab.mount(player,false,15)
	lab.reset_pose()
	var restored:=[]
	for id in [8,9]:
		check(lab.carry_firearm(id,func(item:int):restored.append(item)),"third-person carry")
		for tick in 90:
			lab.sample(1./60.)
			lab.present(1.,1./60.)
		check(lab.firearm.clock.current_action!="equip" and lab.firearm.action_remaining==0.,"offline third-person draw completes")
		check(lab.firearm.rifle_action("Reload"),"offline reload clip")
		lab.firearm.release_visual()
		check(lab.presentation.firearm==null and lab.firearm.current==0 and not lab.body.paired_grip,"camera releases world weapon")
		foreground(lab,id)
	check(restored==[0,0],"one callback per camera handoff")
	lab.unmount()
	player.free()

func size_comparison(camera:Camera3D) -> void:
	# Two independent worlds with identical inventory inputs and camera scale.
	# Show the actual selected MultiMeshes, including the fallback and apple.
	var bag:=preload("res://addons/player_runtime/item_catalog.gd").create_inventory()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=1.65
	camera.look_at_from_position(Vector3(0,3,0),Vector3.ZERO,Vector3.FORWARD)
	var rows:=[]
	for mode in 2:
		var drops:=Pickups.new()
		root.add_child(drops)
		rows.append(drops)
		check(drops.prepare(Persistence.new()),"comparison world")
		drops.set_full_size_enabled(mode==0)
		var z:float=-.33 if mode==0 else .44
		var label:=Label3D.new()
		label.text="Original size" if mode==0 else "Compact"
		label.font_size=40
		label.pixel_size=.00135
		label.horizontal_alignment=HORIZONTAL_ALIGNMENT_LEFT
		label.position=Vector3(-1.32,.1,z-.32)
		label.rotation.x=-PI/2
		drops.add_child(label)
		for item:int in [8,7,9,229]:
			var x:float={8:-.81,7:.19,9:.90,229:1.26}[item]
			bag.grant(item,1,bag.snapshot().revision)
			check(drops.drop_one(bag,0,bag.snapshot().revision,Vector3(x,.17,z)).ok,"drop comparison item")
		drops.update_view(.2,Vector3.ZERO,true)
		var material:ShaderMaterial=drops.renderers[0].multimesh.mesh.surface_get_material(0)
		for item:int in [7,8,9]:
			var mask:PackedInt32Array=material.get_shader_parameter("bits%d"%item)
			check((mask[0]!=0)==(item!=7 or mode==0),"selected firearm profile "+str(item))
		check(drops.render_status[0].rendered==4,"mixed drops remain in one batch")
	for i in 5:await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image()
	image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	check(image.save_jpg(folder.path_join("sizes.jpg"),.96)==OK,"save size comparison")
	for row in rows:row.free()

func run() -> void:
	var baseline := "--baseline" in OS.get_cmdline_user_args()
	if baseline:
		var library:=load("res://addons/tf_content/asset_library.gd") as Script
		library.preferences.enable("clyoan",false)
	var camera := Camera3D.new()
	root.add_child(camera)
	camera.look_at_from_position(Vector3(2.4,1.8,-2.3),Vector3(0,1.15,-.15))
	camera.fov=36
	var light := DirectionalLight3D.new()
	light.rotation_degrees=Vector3(-42,143,0)
	light.light_energy=2.
	root.add_child(light)
	var env := Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("87949b")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.75
	camera.environment=env
	var rid := root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var phases:=[OS.get_static_memory_peak_usage()]
	var before := OS.get_static_memory_usage()
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var start := Time.get_ticks_usec()
	var drops := Pickups.new()
	root.add_child(drops)
	check(drops.prepare(Persistence.new()),"pickup preparation")
	phases.append(OS.get_static_memory_peak_usage())
	var actors := []
	for id in [8,9]:
		var actor := Avatar.new()
		root.add_child(actor)
		phases.append(OS.get_static_memory_peak_usage())
		actor.set_process(false)
		actor.position.x=float(id)-8.5
		actor.equip(id)
		phases.append(OS.get_static_memory_peak_usage())
		actors.append(actor)
		var icon := Icons.texture(id)
		check(icon!=null,"icon")
		print("ASSET_BEFORE ",id," ",icon.resource_path," ",actor.firearm._body.scene_file_path," ",drops.store_item(id))
	for i in 32:
		check(drops.spawn([8,9,229,221][i%4],Vector3((i%8-3.5)*.4,.17,-.45-.4*floori(i/8.)))>0,"spawn")
	var first:=Time.get_ticks_usec()
	drops.update_view(.2,Vector3.ZERO,true)
	print("FIRST_VISIBLE_US ",Time.get_ticks_usec()-first)
	phases.append(OS.get_static_memory_peak_usage())
	var setup := [Time.get_ticks_usec()-start,OS.get_static_memory_usage()-before,int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects]
	for i in 90:
		for actor in actors:actor._process(1./60.)
	for i in 16:await process_frame
	var cpu := 0
	var draws := 0
	var primitives := 0
	var gpu := 0.
	var submit := 0.
	var count := 0
	var peak := 0
	objects=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	for tick in STEPS:
		start=Time.get_ticks_usec()
		for actor in actors:
			if tick==0:check(actor.firearm.rifle_action("HipFire"),"fire")
			if tick==45:check(actor.firearm.rifle_action("Reload"),"reload")
			actor._process(1./60.)
			count+=1
		drops.update_view(1./60.,Vector3.ZERO,true)
		cpu+=Time.get_ticks_usec()-start
		await process_frame
		peak=maxi(peak,int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		submit+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		draws+=int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives+=int(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	print("ASSET_COST ",JSON.stringify({"setup_us_bytes_objects":setup,"cpu_us":cpu,"actor_steps":count,"gpu":gpu/STEPS,"submit":submit/STEPS,"draws":draws/float(STEPS),"primitives":primitives/float(STEPS),"peak_objects":peak,"phase_peaks":phases,"peak_bytes":OS.get_static_memory_peak_usage()}))
	var provider:=load("res://addons/addon_clyoan_weapons/selection.gd") as Script
	check(provider.DEFAULT and provider.new().enabled,"Clyoan is the default with no saved preference")
	if baseline:
		for actor in actors:
			check(actor.firearm._body.get_meta("asset_id","")=="" and Icons.texture(actor.current).resource_path.ends_with(".svg"),"explicit opt-out at startup")
	else:
		var assets:=load("res://addons/tf_content/asset_library.gd") as Script
		var shader:ShaderMaterial=drops.renderers[0].multimesh.mesh.surface_get_material(0)
		var models:=load("res://addons/player_runtime/item_models.gd") as Script
		for item in [0,220,224,225,229,230,601]:
			var hand:Mesh=models.model(item)
			var expected:String="supply.pouch" if item==0 else assets.key_for(item)
			check(hand!=null and hand.get_meta("asset_id","")==expected and hand.get_surface_count()==1,"published supply "+str(item))
		check(models.model(401)==load("res://addons/volumetric_water/bucket_model.gd").mesh(),"unchanged bucket pickup")
		var total:=0
		for actor in actors:
			var id:int=actor.current
			var key:String=assets.key_for(id)
			var model:Resource=assets.art(id)
			var icon:=Icons.texture(id)
			check(key!="" and model.get_meta("asset_id")==key and actor.firearm._body.get_meta("asset_id","")==key,"shared world identity")
			check(icon.get_meta("asset_id","")==key and icon.get_meta("source_hash")==model.get_meta("source_hash"),"source-derived icon")
			check(ResourceLoader.exists(assets.role(key,"first_person")),"fitted first person")
			var mask:PackedInt32Array=shader.get_shader_parameter("bits%d"%id)
			check(mask.size()==8 and mask[0]!=0,"visible shared drop")
			check(shader.get_shader_parameter("icon%d"%id) is Texture2D,"embedded drop texture")
			var vertices:PackedVector3Array=icon.get_meta("vertices")
			check(vertices.size()>12 and vertices.size()%3==0,"compact drop")
			for point in vertices:
				check(point.is_finite() and point.abs()[point.abs().max_axis_index()]<=.17001,"drop exceeds compact physics")
			var rig:Node=actor.firearm
			check(rig._published[id].original.is_empty(),"no legacy geometry loaded")
			if model.has_meta("joints"):
				var instance:MeshInstance3D=rig._published[id].replacement[0]
				check(instance.skin.get_bind_count()==model.get_meta("joints").size() and instance.mesh==model.get_meta("skinned"),"all moving sockets bound")
			else:
				check(rig._published[id].replacement.size()==model.get_meta("parts").size(),"all world parts mounted")
			total+=1
		check(total==2 and assets.key_for(7)=="" and assets.key_for(999999)=="","separate carbine and unknown items")
		check(drops.store_item(8)==0 and drops.store_item(9)==0 and drops.store_item(229)==0,"shared storage")
		assets.preferences.enable("clyoan",false)
		drops.update_view(.2,Vector3.ZERO,true)
		for actor in actors:
			var id:int=actor.current
			var mask:PackedInt32Array=shader.get_shader_parameter("bits%d"%id)
			var fallback:Array=actor.firearm._published[id].original
			check(fallback.size()==(17 if id==9 else 2) and fallback[0].is_visible_in_tree(),"visible original geometry")
			check(mask[0]==0 and not actor.firearm._body.has_meta("asset_id") and Icons.texture(id).resource_path.ends_with(".svg"),"live opt-out")
		assets.preferences.enable("clyoan",true)
		drops.update_view(.2,Vector3.ZERO,true)
		for actor in actors:check(actor.firearm._body.has_meta("asset_id"),"live re-enable")
		# Compare the two appearances on the same GPU clock and identical
		# frozen pose. Alternate order within the same process after warm-up.
		var windows:=[]
		for showing in [true,false,false,true,true,false,false,true]:
			assets.preferences.enable("clyoan",showing)
			drops.update_view(.2,Vector3.ZERO,true)
			for i in 6:await process_frame
			var measured:=0.
			for i in 30:
				await process_frame
				measured+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
			windows.append(snappedf(measured/30.,.0001))
		print("ASSET_GPU_ABBA ",windows)
		if failures==0:print("PASS published weapon roles, shared drops, fallback and action clocks")
		var image:=root.get_texture().get_image()
		image.resize(960,540)
		image.save_jpg(folder.path_join("actors.jpg"),.92)
		camera.look_at_from_position(Vector3(-.8,1.35,-1.03),Vector3(-.8,.01,-.63))
		camera.fov=33
		for i in 4:await process_frame
		image=root.get_texture().get_image()
		image.resize(960,540)
		image.save_jpg(folder.path_join("drops.jpg"),.96)
		for id in [8,9]:
			var thumb:=Icons.texture(id).get_image()
			check(thumb.get_used_rect().size.x>95 and thumb.get_used_rect().size.y>15,"visible inventory icon")
			thumb.save_png(folder.path_join("icon%d.png"%id))
		offline()
		drops.hide()
		for actor in actors:actor.hide()
		await size_comparison(camera)
	print("ASSET_PRESENTATIONS failures=",failures)
	quit(1 if failures else 0)
