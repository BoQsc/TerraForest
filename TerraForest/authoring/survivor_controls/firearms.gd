# SPDX-License-Identifier: 0BSD
extends "migration.gd"

func run()->void:
	var args:=OS.get_cmdline_user_args()
	if "--player-firearms" in args:await compare()
	elif "--player-tracks" in args:bake()
	elif "--player-cues" in args:verify()
	else:expect(false,"mode")
	print("CONTROL ","FAIL" if failed else "PASS"," checks=",checks)
	quit(1 if failed else 0)

# Extract the original authored action paths once. Do not copy any actor,
# skinning, finger tracks or gait into the runtime motion library.
const Assets:="res://addons/characters/runtime/"
const Mount=preload("../../addons/characters/runtime/px9/item_mount.gd")
const TrackPath:="res://addons/addon_character_calibration/anatomy/firearm_motion.res"
const TargetNames:=["Weapon","Magazine","Guide","Primary"]
const Flip:=Transform3D(Basis(Vector3.LEFT,Vector3.UP,Vector3.FORWARD),Vector3.ZERO)

func rigid(mesh:MeshInstance3D,bone:String)->ArrayMesh:
	var result:=ArrayMesh.new()
	var index:=-1
	var skin:=mesh.skin
	for i in skin.get_bind_count():
		if skin.get_bind_name(i)==bone:index=i
	if not expect(index>=0,"binding "+bone):return result
	for surface in mesh.mesh.get_surface_count():
		var a:=mesh.mesh.surface_get_arrays(surface)
		var selected:=PackedInt32Array()
		for vertex in a[Mesh.ARRAY_INDEX]:
			if a[Mesh.ARRAY_BONES][4*vertex]!=index:continue
			if not expect(a[Mesh.ARRAY_WEIGHTS][4*vertex]>.9999,"rigid"):return result
			selected.append(vertex)
		if selected.is_empty():continue
		if not expect(selected.size()%3==0,"whole triangles"):return result
		a[Mesh.ARRAY_BONES]=null
		a[Mesh.ARRAY_WEIGHTS]=null
		a[Mesh.ARRAY_INDEX]=selected
		result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		result.surface_set_material(result.get_surface_count()-1,mesh.mesh.surface_get_material(surface).duplicate())
	return result

func bake()->void:
	var art:=AnimationLibrary.new()
	var actor:Node3D=load(Assets+"human_view.gd").new()
	actor.prewarm_handgun=false
	root.add_child(actor)
	actor.position=Vector3.ZERO
	actor.set_third_person(true)
	actor.set_process(false)
	var skeleton:=Mount.find_skeleton(actor.model)
	var gun:=skeleton.find_bone("Weapon_Carbine")
	var mag:=skeleton.find_bone("Weapon_Magazine")
	var left:=skeleton.find_bone("LeftHand")
	var right:=skeleton.find_bone("RightHand")
	var gun_rest:=skeleton.get_bone_global_rest(gun).affine_inverse()
	var mag_rest:=skeleton.get_bone_global_rest(mag).affine_inverse()
	for mesh:MeshInstance3D in actor.meshes:
		if String(mesh.name).replace("_",".")=="Equipment.Carbine":
			art.set_meta("body",rigid(mesh,"Weapon_Carbine"))
			art.set_meta("magazine",rigid(mesh,"Weapon_Magazine"))
	expect(art.has_meta("body") and art.get_meta("body").get_surface_count()>0 and art.get_meta("magazine").get_surface_count()>0,"separate carbine and magazine")
	var clips:={"idle":"Rifle_Idle","walk":"Rifle_Walk","run":"Rifle_Run","jump":"Rifle_Jump","fire":"Rifle_Fire","automatic":"Ranger_Fire","reload":"Rifle_Reload","equip":"FP_Rifle_Equip","holster":"FP_Rifle_Holster"}
	clips.aim="Rifle_Aim"
	for id:String in clips.keys():
		if id not in ["equip","holster"]:clips["fp_"+id]="FP_"+clips[id]
	clips.fp_hip="FP_Rifle_HipFire"
	clips.fp_auto_hip="FP_Ranger_HipFire"
	var rifle:={"fps":60000,"actions":[]}
	var local:={"fps":60000,"actions":[]}
	for id:String in clips:
		var name:String=clips[id]
		var player:AnimationPlayer=actor.animation_player
		var path:String=actor.clips[name]
		var source:=player.get_animation(path)
		var duration:float=roundf(source.length*rifle.fps)/rifle.fps
		var key:=id.trim_prefix("fp_")
		var loop:=key in ["idle","walk","run","aim"]
		var action:={"id":key,"human_clip":name,"loop":loop,"return_action":"" if loop or key in ["holster","jump"] else "idle","frame_end":roundi(duration*rifle.fps)}
		if not id.begins_with("fp_"):rifle.actions.append(action)
		if id.begins_with("fp_") or id in ["equip","holster"]:local.actions.append(action)
		var clip:=make_clip(duration,loop)
		player.play(path,0.)
		var samples:=ceili(duration*60.)
		for frame in samples+1:
			var t:=duration*frame/samples
			player.seek(t,true,true)
			var weapon:=Flip*skeleton.get_bone_global_pose(gun)*gun_rest
			var magazine:=Flip*skeleton.get_bone_global_pose(mag)*mag_rest
			write_pose(clip,t,[weapon,magazine,Flip*skeleton.get_bone_global_pose(left),Flip*skeleton.get_bone_global_pose(right)])
			if frame==0 or (id=="reload" and frame%30==0):
				print("TRACK ",id," ",t," gun ",weapon," mag ",magazine.origin," L ",Flip*skeleton.get_bone_global_pose(left).origin," R ",Flip*skeleton.get_bone_global_pose(right).origin)
		art.add_animation(name,clip)
	art.set_meta("rifle",rifle)
	art.set_meta("local",local)
	actor.animation_player.play(actor.clips.Idle,0.)
	actor.animation_player.seek(0.,true,true)
	actor.equip(9)
	var clock=actor.px9.motion
	var item:=Mount.find_skeleton(actor.px9.item)
	var definition:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(Assets+"px9/item_px9.json"))
	for action:Dictionary in definition.actions:
		var id:String=action.id
		if not expect(clock.play_action(id)==OK,"clock "+id):break
		var clip:=make_clip(clock.duration_seconds(),action.get("loop",false))
		for k in int(action.frame_end)+1:
			var t:float=float(k)/definition.fps
			clock.seek_seconds(t)
			var weapon:Transform3D=Flip*skeleton.get_bone_global_pose(right)*actor.px9.item.transform
			write_pose(clip,t,[weapon,Transform3D.IDENTITY,Flip*skeleton.get_bone_global_pose(left),Flip*skeleton.get_bone_global_pose(right)])
			if k==0 or (id=="reload" and k%30==0):
				print("PX9 ",id," ",t," gun ",weapon," L ",Flip*skeleton.get_bone_global_pose(left).origin," R ",Flip*skeleton.get_bone_global_pose(right).origin," grip ",weapon*item.get_bone_global_pose(item.find_bone("grip_socket")).origin," tip ",weapon*item.get_bone_global_pose(item.find_bone("muzzle_socket")).origin)
		art.add_animation(action.human_clip,clip)
	for path:String in ["assets/Human.r11.glb","px9/item_px9.json","px9/Human.px9_eclipse.res","px9/PX9_Eclipse_FP.glb"]:
		art.set_meta(path.get_file().validate_node_name().replace(".","_"),FileAccess.get_sha256(Assets+path))
	actor.free()
	if failed:return
	var target:=ProjectSettings.localize_path(folder.path_join("firearm_motion.res"))
	expect(ResourceSaver.save(art,target,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)==OK,"save tracks")
	var saved:=load(target) as AnimationLibrary
	expect(saved!=null and saved.get_animation_list()==art.get_animation_list(),"reload")
	print("AUDIT weapon paths ",art.get_animation_list().size()," ",FileAccess.get_sha256(target))

func make_clip(duration:float,loop:bool)->Animation:
	var clip:=Animation.new()
	clip.length=duration
	clip.loop_mode=Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	for target:String in TargetNames:
		for kind in [Animation.TYPE_POSITION_3D,Animation.TYPE_ROTATION_3D]:
			clip.track_set_path(clip.add_track(kind),NodePath(target))
	return clip

func write_pose(clip:Animation,t:float,transforms:Array)->void:
	for i in transforms.size():
		var pose:Transform3D=transforms[i]
		clip.position_track_insert_key(2*i,t,pose.origin)
		clip.rotation_track_insert_key(2*i+1,t,pose.basis.orthonormalized().get_rotation_quaternion())

var reloads:=0
var sounds:Array[String]=[]

func tick(actor:Node3D,item:int,n:int)->void:
	for i in n:
		actor.present_carried(item,0,0.)
		actor.human._process(1./60.)
		var p:Dictionary=actor.human.body.parts
		expect(actor.human.visible and actor.human.body.survivor_library==Figure.CURRENT,"same visible survivor")
		if not actor.human.presentation.firearm:continue
		for side in ["L","R"]:
			var top:Node3D=p["UpperArm"+side]
			var elbow:Node3D=p["Forearm"+side]
			var wrist:Node3D=p["Hand"+side]
			expect(absf(top.position.distance_to(elbow.position)-.30)<.00025 and absf(wrist.position.distance_to(elbow.position)-.26)<.00025 and wrist.transform.is_finite(),"arm lengths "+side)
			expect(wrist.mesh.has_meta(&"survivor_slot"),"published surface")

func verify()->void:
	var actor:=Remote.new()
	root.add_child(actor)
	var display:=actor.human
	display.set_process(false)
	var second:=Remote.new()
	root.add_child(second)
	var body_id:int=display.body.get_instance_id()
	var view_id:int=actor.get_meta("_tf_player_visual")
	var clips:=load(TrackPath) as AnimationLibrary
	expect(clips!=null and clips.get_animation_list().size()==40,"authored trajectories")
	for path:String in ["assets/Human.r11.glb","px9/item_px9.json","px9/Human.px9_eclipse.res","px9/PX9_Eclipse_FP.glb"]:
		expect(clips.get_meta(path.get_file().validate_node_name().replace(".","_"))==FileAccess.get_sha256(Assets+path),"source "+path)
	for id in [7,8,9]:
		actor.present_motion(Vector3.ZERO,true,false,.12)
		actor.present_carried(id,0,0.)
		if not expect(actor.human==display and display.firearm!=null,"same actor"):break
		var view:Node3D=display.firearm
		if id==7:
			view.rifle_reload_finished.connect(func():reloads+=1)
			view.handgun_event.connect(func(event:String,_detail:Dictionary):sounds.append(event))
		tick(actor,id,115)
		if not expect(view.current==id and view.clock.current_action=="idle","equipped "+str(id)):break
		expect(view_id==actor.get_meta("_tf_player_visual") and display.body.get_instance_id()==body_id,"stable mounts")
		expect(actor._visual.get_child_count()==1 and not display.find_children("*","CharacterBody3D",true,false).size(),"no second actor")
		expect(second.human.firearm==null,"independent hands")
		var base:Transform3D=view.weapon.transform
		actor.present_weapon("shot",id,true)
		expect(view.action_remaining>0. and actor._weapon_cue.is_empty(),"confirmed fire")
		tick(actor,id,2)
		expect(not view.weapon.transform.is_equal_approx(base),"visible recoil")
		if id==8:expect(view._flash.visible and is_equal_approx(view.clock.duration_seconds(),.08),"automatic cadence")
		if id==9:expect(view._flash.bursts==1 and view.clock.current_action=="fire_last","last round")
		tick(actor,id,28)
		actor.present_weapon("reload",id,true)
		tick(actor,id,5)
		actor.present_weapon("cancel_reload",id,true)
		expect(view.action_remaining==0. and reloads==id-7,"cancel "+str(id))
		sounds.clear()
		actor.present_weapon("reload",id,true)
		var clip:String=view.clock.current_action
		expect(clip==("reload_empty" if id==9 else "reload"),"reload choice")
		tick(actor,id,63)
		if id!=9:expect(view.magazine.position.distance_to(view.weapon.position)>.04,"separate magazine")
		else:expect("magazine_out" in sounds,"magazine signal")
		tick(actor,id,162)
		expect(reloads==id-6 and view.action_remaining==0.,"one completion")
		if id==9:
			expect(sounds.count("magazine_seated")==1 and sounds.count("slide_release")==1,"one sound per event")
			actor.present_weapon("reload",id,false)
			expect(view.clock.current_action=="reload","partial reload")
			actor.present_weapon("shot",id,false)
			expect(view.clock.current_action=="fire","shot interrupts reload")
			tick(actor,id,24)
		actor.present_motion(Vector3(0,0,-8.),true,true,-.28)
		tick(actor,id,8)
		expect(view.clock.current_action=="run","run "+str(id))
		actor.present_motion(Vector3.ZERO,false,false,.35)
		tick(actor,id,5)
		expect(view.clock.current_action=="jump","jump "+str(id))
	actor.present_motion(Vector3.ZERO,true,false,0.)
	tick(actor,8,2)
	tick(actor,1,80)
	expect(display.held_item==1 and not display.firearm.visible and display.presentation.firearm==null,"replace pending switch and restore tool")
	actor.present_weapon("shot",8,false)
	tick(actor,8,4)
	expect(not actor._weapon_cue.is_empty(),"pending during draw")
	tick(actor,8,70)
	expect(actor._weapon_cue.is_empty(),"delayed event consumed")
	print("AUDIT reloads ",reloads," sound events ",sounds)
	# Compare repeated equipment changes independently of idle animation.
	var instances:Dictionary={}
	var memory:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var switch_us:=0
	var worst_us:=0
	for cycle in 5:
		for id:int in [9,7,8]:
			for frame in 115:
				var start:=Time.get_ticks_usec()
				actor.present_carried(id,0,0.)
				actor.human._process(1./60.)
				var dt:=Time.get_ticks_usec()-start
				switch_us+=dt
				worst_us=maxi(worst_us,dt)
			var active:Node3D=display.firearm
			expect(active.current==id and active._body.is_visible_in_tree(),"active equipment")
			instances[active._body.get_instance_id()]=true
			for child:Node3D in active.weapon.get_children():
				if child!=active._body:expect(not child.visible and not child.can_process(),"parked body")
	expect(instances.size()==3,"one body per weapon across all changes")
	print("SWITCH changes=15 bodies=",instances.size()," cpu_us=",switch_us," worst_us=",worst_us," bytes=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
	actor.free()
	second.free()

func compare()->void:
	var camera:=Camera3D.new()
	root.add_child(camera)
	camera.position=Vector3(1.05,1.58,-3.15)
	camera.look_at(Vector3(0,1.25,0))
	camera.fov=32.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("4e6066")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("dce7ff")
	env.ambient_light_energy=.66
	camera.environment=env
	var sun:=DirectionalLight3D.new()
	sun.rotation_degrees=Vector3(-36.,153.,0)
	root.add_child(sun)
	var rid:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(rid,true)
	var actors:Array[Node3D]=[]
	var before:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var start:=Time.get_ticks_usec()
	for i in 3:
		var actor:=Remote.new()
		root.add_child(actor)
		actor.position.x=(1-i)*1.02
		actor.rotation.y=.72
		actor.present_motion(Vector3.ZERO,true,false,0.)
		expect(actor.present_carried(i+7,0,0.),"equip")
		actor.human.set_process(false)
		actors.append(actor)
	var setup:=Time.get_ticks_usec()-start
	var allocated:=OS.get_static_memory_usage()-before
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
	var calls:=0
	var gpu:=0.
	var draws:=0.
	var primitives:=0.
	var rendering:=0.
	var loop_before:=0
	var loop_objects:=0.
	var samples:=0
	var step:=1./30.
	for tick in 154:
		if tick==20:
			loop_before=OS.get_static_memory_usage()
			loop_objects=Performance.get_monitor(Performance.OBJECT_COUNT)
		var t:=Time.get_ticks_usec()
		for i in 3:
			var actor=actors[i]
			if tick==38:actor.present_weapon("shot",i+7,true)
			if tick==57:actor.present_weapon("reload",i+7,true)
			actor.present_motion(Vector3.FORWARD*(1.3 if tick>=112 else 0.),tick!=148,tick>=125 and tick<145,0.)
			actor.present_carried(i+7,0,0.)
			actor.human._process(step)
		if tick>=20:calls+=Time.get_ticks_usec()-t
		await RenderingServer.frame_post_draw
		if tick==34 or tick==84:
			var label:="actors.jpg" if tick==34 else "reload.jpg"
			var img:=root.get_texture().get_image()
			img.resize(1440,810,Image.INTERPOLATE_LANCZOS)
			expect(img.save_jpg(folder.path_join(label),.89)==OK,"save "+label)
		if tick<20:continue
		samples+=1
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		rendering+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		draws+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("COST ",JSON.stringify({"setup_us":setup,"bytes":allocated,"objects":count,"frames":samples,"actors":3,"calls_us":calls,"gpu_ms":gpu/samples,"render_ms":rendering/samples,"draws":draws/samples,"primitives":primitives/samples,"loop_bytes":OS.get_static_memory_usage()-loop_before,"loop_objects":Performance.get_monitor(Performance.OBJECT_COUNT)-loop_objects,"peak":OS.get_static_memory_peak_usage()}))
	for actor in actors:
		expect(actor._weapon_cue.is_empty(),"consumed cues")
		actor.free()
	await predicted(camera)

func predicted(camera:Camera3D)->void:
	var selection:=Selection.new()
	var provider:=selection.open([],"")
	var scene:Node3D=provider.character_scene.instantiate()
	var physics:=CharacterBody3D.new()
	var capsule:=CollisionShape3D.new()
	capsule.shape=CapsuleShape3D.new()
	capsule.shape.height=1.8
	capsule.shape.radius=.34
	physics.add_child(capsule)
	root.add_child(physics)
	scene.mount(physics,false)
	scene.unmount()
	scene.view=camera
	scene.third=false
	scene.body.first_person(true)
	camera.make_current()
	camera.transform=Transform3D(Basis.IDENTITY,Vector3.UP*1.65)
	camera.fov=61.
	var sheet:=Image.create(1440,1215,false,Image.FORMAT_RGB8)
	var pistol:=Image.create(1920,540,false,Image.FORMAT_RGB8)
	for i in 3:
		var id:=i+7
		expect(scene.carry_firearm(id,func(_item:int):pass),"predicted equip")
		var view:Node3D=scene.firearm
		for j in 2:
			view.rifle_aiming=j==1
			for frame in (122 if j==0 else 15):
				scene.present_replica(1./60.,Vector3.ZERO,Vector3.ZERO,true,false)
				if j and frame==4:expect(view.weapon.position.x>.024 and view.weapon.position.x<.097,"aim blends "+str(id))
			expect(view.current==id and view.visible and scene.body.parts.HandR.mesh==view._grip and scene.body.parts.HandL.mesh==view._left,"predicted hands "+str(id))
			expect(view._local and view.rifle_aiming==(j==1),"predicted clock")
			if j:expect(absf(view.weapon.position.x)<.003,"aim centre")
			print("EYE ",id," ",view.clock.current_action," ",view.weapon.position)
			if id==9:
				await measure_pistol(scene,j)
			else:
				for frame in 2:await RenderingServer.frame_post_draw
			var img:=root.get_texture().get_image()
			if id==9:
				var copy:=img.duplicate() as Image
				copy.resize(960,540,Image.INTERPOLATE_LANCZOS)
				copy.convert(Image.FORMAT_RGB8)
				pistol.blit_rect(copy,Rect2i(0,0,960,540),Vector2i(j*960,0))
				if j:check_post(img,"loaded")
			img.resize(720,405,Image.INTERPOLATE_LANCZOS)
			img.convert(Image.FORMAT_RGB8)
			if j:expect(img.get_pixel(360,197).is_equal_approx(img.get_pixel(24,16)),"clear above front sight "+str(id))
			sheet.blit_rect(img,Rect2i(0,0,720,405),Vector2i(j*720,i*405))
	expect(sheet.save_jpg(folder.path_join("first.jpg"),.91)==OK,"first person")
	expect(pistol.save_jpg(folder.path_join("pistol.jpg"),.92)==OK,"pistol")
	var px9:Node3D=scene.firearm
	px9.handgun_empty=true
	for i in 15:scene.present_replica(1./60.,Vector3.ZERO,Vector3.ZERO,true,false)
	for i in 2:await RenderingServer.frame_post_draw
	expect(px9.clock.current_action=="aim_idle_empty","empty aimed slide")
	check_post(root.get_texture().get_image(),"empty")
	px9.rifle_aiming=false
	for i in 15:scene.present_replica(1./60.,Vector3.ZERO,Vector3.ZERO,true,false)
	expect(px9.clock.current_action=="idle_empty" and px9.weapon.position.x>.10,"empty returns to hip")
	expect(camera.fov==61. and camera.position.is_equal_approx(Vector3.UP*1.65),"unchanged camera")
	physics.free()

# Sample the centre column before resizing. A clear ray alone could
# also mean the pistol has disappeared from the viewport.
func check_post(img:Image,state:String)->void:
	var centre:=img.get_size()/2
	var sky:=img.get_pixel(24,16)
	var band:=ceili(img.get_height()*.04)
	var top:=centre.y-band
	while top<centre.y+band and img.get_pixel(centre.x,top).is_equal_approx(sky):top+=1
	print("SIGHT ",state," ",img.get_size()," centre=",centre," top=",top," delta=",top-centre.y)
	expect(top>=centre.y and top-centre.y<=ceili(img.get_height()*.004),"PX9 front post just below centre "+state)

func measure_pistol(scene:Node3D,aimed:int)->void:
	var rid:=root.get_viewport_rid()
	var dt:=1./60.
	var still:=Vector3.ZERO
	var gpu:=0.
	var render:=0.
	var calls:=0.
	var tris:=0.
	var cpu:=0
	var memory:=0
	var objects:=0.
	for i in 84:
		if i==12:
			memory=OS.get_static_memory_usage()
			objects=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:=Time.get_ticks_usec()
		scene.present_replica(dt,still,still,true,false)
		if i>=12:cpu+=Time.get_ticks_usec()-start
		await RenderingServer.frame_post_draw
		if i<12:continue
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(rid)
		render+=RenderingServer.viewport_get_measured_render_time_cpu(rid)
		calls+=Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
		tris+=Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME)
	print("PISTOL ",aimed," ticks=72 cpu_us=",cpu," GPU=",gpu," render=",render," draws=",calls," tris=",tris," bytes=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
