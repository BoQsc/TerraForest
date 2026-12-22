# SPDX-License-Identifier: 0BSD
extends SceneTree

const YARD := "res://addons/addon_character_calibration/yard.tscn"
const SURVIVOR_SOURCE:="res://authoring/lab_survivor/survivor.glb"
const SURVIVOR_LIBRARY:="res://addons/addon_character_calibration/survivor.res"
var failures := 0

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures += 1
		printerr("FAIL ", label)

func solid(at:Vector3, size:Vector3) -> StaticBody3D:
	var block:=StaticBody3D.new()
	var shape:=BoxShape3D.new()
	shape.size=size
	var collider:=CollisionShape3D.new()
	collider.shape=shape
	block.position=at
	block.add_child(collider)
	root.add_child(block)
	return block

func route(actor:CharacterBody3D, start:Vector3, direction:Vector3, ticks:int, fast:=false, low:=false) -> Vector3:
	actor.reset_at(start,0.0)
	var dt:=1.0/Engine.physics_ticks_per_second
	for tick in ticks:
		actor.simulate(dt,direction if tick>=6 else Vector3.ZERO,fast,false,low)
	return actor.position

func motion_cost(actor:CharacterBody3D, label:String, start:Vector3) -> void:
	var probe:Object=ClassDB.instantiate("NativeResourceUsage")
	var end:=route(actor,start,Vector3.FORWARD,84)
	var before:PackedInt64Array=probe.thread_work()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var begin:=Time.get_ticks_usec()
	for repeat in 240:
		end=route(actor,start,Vector3.FORWARD,84)
	var elapsed:=Time.get_ticks_usec()-begin
	var retained:=OS.get_static_memory_usage()-memory
	var net:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
	var after:PackedInt64Array=probe.thread_work()
	print("H01_COST ",label," ticks=20160 end=",end," cpu_us=",after[1]-before[1]," elapsed_us=",elapsed,
		" cycles=",after[0]-before[0]," net=",net," bytes=",retained," peak=",OS.get_static_memory_peak_usage())

func world_steps() -> void:
	# Same unchanged prefab, path and capsule as player_cottage_stairs.gd.
	var world:Node=ClassDB.instantiate("NativeBlockWorld")
	root.add_child(world)
	world.set_collision_radius(48)
	world.set_cells(load("res://addons/structures/prefabs/brick_cottage.tres").get_records())
	world.flush_bakes()
	var ground:=solid(Vector3(0,-.5,2),Vector3(26,1,24))
	var actor:=CharacterBody3D.new()
	var native:Object=ClassDB.instantiate("NativePlayerMovement")
	native.configure_body(actor)
	actor.collision_mask=15
	root.add_child(actor)
	var scene=load("res://addons/addon_character_calibration/player_view.tscn").instantiate()
	scene.mount(actor,false,15)
	check(actor.native==null,"standalone motor on the world capsule")
	for i in 3: await physics_frame
	var start:=Vector3(.5,.03,9)
	motion_cost(actor,"flat",Vector3(10,.03,9))
	motion_cost(actor,"cottage",start)
	for rate in [60,120]:
		Engine.physics_ticks_per_second=rate
		await physics_frame
		await physics_frame
		for mode in ["walk","sprint","crouch"]:
			var speed:=9.9 if mode=="sprint" else (2.6 if mode=="crouch" else 5.5)
			actor.reset_at(start,0.0)
			var air_ticks:=0
			for tick in 6+ceili(7.1*rate/speed):
				await physics_frame
				actor.simulate(1.0/rate,Vector3.FORWARD if tick>=6 else Vector3.ZERO,mode=="sprint",false,mode=="crouch")
				if tick>=6 and not actor.supported:air_ticks+=1
			var end:=actor.position
			print("H01_STAIRS ",rate," ",mode," end=",end," unsupported=",air_ticks)
			check(air_ticks==0,"continuous support %s %d"%[mode,rate])
			check(absf(end.z-1.9)<.3 and absf(end.y-1)<.05 and actor.supported,"cottage stairs and doorway %s %d"%[mode,rate])
			air_ticks=0
			for tick in ceili(7.1*rate/speed):
				await physics_frame
				actor.simulate(1.0/rate,Vector3.BACK,mode=="sprint",false,mode=="crouch")
				if not actor.supported:air_ticks+=1
			print("H01_DOWN ",rate," ",mode," end=",actor.position," unsupported=",air_ticks)
			check(actor.position.distance_to(start)<.35 and air_ticks==0,"descend cottage stairs %s %d"%[mode,rate])
	Engine.physics_ticks_per_second=60
	var barrier:=solid(Vector3(9,.5,5),Vector3(2,1,2))
	var step:=solid(Vector3(-9,.125,5),Vector3(2,.25,2))
	var ceiling:=solid(Vector3(-9,2.05,5.5),Vector3(2,.2,3))
	await physics_frame
	await physics_frame
	var stop:=route(actor,Vector3(9,.03,8),Vector3.FORWARD,60,true)
	check(stop.z>6 and stop.y<.31,"one-metre wall blocks H01")
	stop=route(actor,Vector3(-9,.03,8),Vector3.FORWARD,60)
	check(stop.z>6 and stop.y+1.8<1.98,"low ceiling blocks H01 step")
	ceiling.free()
	await physics_frame
	stop=route(actor,Vector3(-9,.03,8),Vector3.FORWARD,38)
	print("H01_RAW_STEP ",stop)
	check(stop.z<5.4 and absf(stop.y-.25)<.02,"ordinary untagged 25 cm step")
	actor.reset_at(Vector3(-9,.03,8),0)
	for tick in 42:
		await physics_frame
		actor.simulate(1.0/60,Vector3.FORWARD if tick>=6 else Vector3.ZERO,false,false,false)
		if actor.stepped and actor.delta_y>.01:break
	var edge:=actor.position
	for tick in 15:
		await physics_frame
		actor.simulate(1.0/60,Vector3.ZERO,false,false,false)
	print("H01_PAUSE ",edge," to ",actor.position," support=",actor.supported)
	check(edge.y>.01 and actor.position.distance_to(edge)<.01 and actor.supported,"pause on the first rising contact")
	for tick in 16:
		await physics_frame
		actor.simulate(1.0/60,Vector3.FORWARD,false,false,false)
	check(actor.position.z<5.4 and absf(actor.position.y-.25)<.02,"resume ascent")
	# Raising the same tread above the step budget must block traversal.
	step.position.y+=.07
	await physics_frame
	await physics_frame
	stop=route(actor,Vector3(-9,.03,8),Vector3.FORWARD,60)
	check(stop.z>6 and stop.y<.05,"32 cm riser exceeds step budget")
	barrier.free()
	step.free()
	actor.free()
	world.free()
	ground.free()
	await process_frame

func yard_path(yard:Node, station:int) -> void:
	yard.warp(station)
	for tick in 78:
		if tick==6:yard.keys[KEY_W]=true
		yard._physics_process(1.0/60)
		yard.character.present(1.0)
	yard.keys.clear()

func yard_review(yard:Node, station:int) -> void:
	yard.set_physics_process(false)
	yard.set_process(false)
	var probe:Object=ClassDB.instantiate("NativeResourceUsage")
	yard_path(yard,station)
	var before:PackedInt64Array=probe.thread_work()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var begin:=Time.get_ticks_usec()
	for repeat in 60:
		yard_path(yard,station)
	var elapsed:=Time.get_ticks_usec()-begin
	var retained:=OS.get_static_memory_usage()-memory
	var net:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
	var after:PackedInt64Array=probe.thread_work()
	print("YARD_PATH ",station+1," ticks=4680 end=",yard.player.position," cpu_us=",after[1]-before[1]," elapsed_us=",elapsed,
		" cycles=",after[0]-before[0]," net=",net," bytes=",retained," peak=",OS.get_static_memory_peak_usage())
	match station:
		7:check(yard.player.climbing and yard.player.position.y>1.0,"ladder replay")
		8:check(yard.player.swimming and yard.player.depth>0.0,"swim replay")
		9:check(yard.player.supported and yard.character.held_visual.visible,"carry replay")
		_:
			check(yard.player.supported and absf(yard.player.position.y-(3.0 if station==2 else 1.0))<.02,"yard path endpoint")
			yard.warp(station)
			for i in 12:yard._physics_process(1.0/60)
	yard.character.present(1.0)
	yard.refresh_readouts()
	var viewport:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var gpu:=0.0
	var cpu:=0.0
	var draws:=0
	var primitives:=0
	for i in 72:
		await RenderingServer.frame_post_draw
		if i<12:continue
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("YARD_RENDER ",station+1," frames=60 cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws," primitives=",primitives)
	check(gpu>0 and draws>0,"yard viewport timings")
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir=") and station==6 and "--survivor" not in OS.get_cmdline_user_args():
			var image:=root.get_texture().get_image()
			image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
			var data:=image.save_jpg_to_buffer(.9)
			if data.is_empty() or data.size()>300*1024:
				check(false,"bounded yard preview")
				break
			var file:=FileAccess.open(arg.trim_prefix("--check-evidence-dir=").path_join("stairs.jpg"),FileAccess.WRITE)
			check(file!=null and file.store_buffer(data),"save yard preview")
	yard.set_process(true)
	yard.set_physics_process(true)

func cottage_station(yard:Node) -> void:
	yard.command(KEY_7)
	for tick in 6:await physics_frame
	var origin:Vector3=yard.player.position
	check(yard.zone()==6 and yard.selected==6 and yard.air_ticks==0,"7 selects ordinary cottage steps")
	var count:int=yard.course.solids.get_child_count()
	var tread:Dictionary=yard.player.ray(Vector3(16.5,2,-5.1),Vector3(16.5,0,-5.1))
	check(not tread.is_empty() and is_equal_approx(tread.position.y,.25) and not tread.collider.shape_owner_get_owner(
		tread.collider.shape_find_owner(tread.shape)).has_meta("calibration_tread"),"first step is an ordinary quarter metre box")
	for smooth in [true,false]:
		yard.soft=smooth
		var slowest:=INF
		yard.keys[KEY_W]=true
		for i in 72:
			await physics_frame
			slowest=minf(slowest,yard.player.stride_speed)
		yard.keys.clear()
		yard.refresh_readouts()
		print("YARD_STEPS smooth=",smooth," ",yard.hud.text.get_slice("\n",1))
		check(yard.air_ticks==0 and yard.player.supported and yard.player.position.z<-7.5,"cottage crossing")
		check("5.50 m/s" in yard.hud.text and "Rise +1.00 m" in yard.hud.text and yard.peak_vertical_tick>.01,"speed, height and motion readouts")
		yard.keys[KEY_S]=true
		for i in 72:
			await physics_frame
			slowest=minf(slowest,yard.player.stride_speed)
		yard.keys.clear()
		print("YARD_RETURN start=",origin," end=",yard.player.position," air=",yard.air_ticks," minimum_speed=",slowest)
		check(slowest>=5.5*.99,"keep walking speed within one percent on cottage steps")
		check(yard.air_ticks==0 and yard.player.position.distance_to(origin)<.02,"supported return to start")
	yard.command(KEY_SPACE)
	for i in 12:await physics_frame
	check(yard.air_ticks>0 and not yard.player.supported,"jump registers airborne time")
	yard.command(KEY_T)
	for i in 6:await physics_frame
	check(yard.air_ticks==0 and yard.peak_vertical_tick<.001 and yard.player.position.distance_to(origin)<.01,"T clears measurements")
	yard.command(KEY_M)
	yard.refresh_readouts()
	check("Airborne" not in yard.hud.text,"hide measurements")
	yard.command(KEY_M)
	for lane in [-1,1]:
		yard.player.reset_at(origin+Vector3(2.5*lane,0,0),0)
		for i in 6:await physics_frame
		yard.keys[KEY_W]=true
		for i in 51:await physics_frame
		check(yard.player.position.z>-5 and yard.player.position.y<.15,"blocked standing lane "+str(lane))
		if lane==1:
			yard.keys[KEY_CTRL]=true
			for i in 28:await physics_frame
			check(yard.player.position.z<-5.5 and absf(yard.player.position.y-.25)<.02,"crouched clearance")
		yard.keys.clear()
	check(count==yard.course.solids.get_child_count(),"no duplicate fixture")
	yard.command(KEY_C)
	for i in 3:await physics_frame
	check(yard.selected==0 and yard.zone()==0,"C returns to eye line independently of station 7")

func preview(yard:Node,name:String) -> void:
	var args:=OS.get_cmdline_user_args()
	if "--yard-review" not in args or "--isolated-render" not in args:return
	for tick in 5: await RenderingServer.frame_post_draw
	if "--no-captures" in args:return
	for arg in args:
		if not arg.begins_with("--check-evidence-dir="):continue
		var image:=root.get_texture().get_image()
		image.resize(960,540,Image.INTERPOLATE_LANCZOS)
		var data:=image.save_jpg_to_buffer(.87)
		if data.is_empty() or data.size()>160*1024:
			check(false,"bounded "+name+" preview")
			return
		var file:=FileAccess.open(arg.trim_prefix("--check-evidence-dir=").path_join(name+".jpg"),FileAccess.WRITE)
		check(file!=null and file.store_buffer(data),"save "+name)

func switch_model(yard:Node) -> void:
	var figure:Node=yard.body
	var camera:Camera3D=yard.view
	var pose:=camera.global_transform
	var body_pose:Transform3D=yard.player.global_transform
	var hand:MeshInstance3D=figure.parts.HandR
	var wrist:=hand.transform
	var previous:=hand.mesh
	var initial:bool=figure.human
	var rid:RID=yard.player.get_rid()
	yard.command(KEY_P)
	check(figure.human!=initial and hand.mesh!=previous and figure.parts.HandR==hand,"swap meshes in place")
	check(yard.view==camera and camera.global_transform==pose and wrist==hand.transform,"no camera or wrist reset")
	check(yard.player.get_rid()==rid and yard.player.global_transform==body_pose,"same actor")
	if figure.gripping:
		check(yard.character.held_visual.get_parent()==hand and yard.character.held_visual.visible,"carry across change")
	yard.command(KEY_P)
	check(figure.human==initial and hand.mesh==previous,"restore original hand")

func check_bends(figure:Node) -> void:
	if "--isolated-render" not in OS.get_cmdline_user_args():return
	var head:MeshInstance3D=figure.parts.Head
	var torso:MeshInstance3D=figure.parts.Torso
	var collar:Vector4=head.get_instance_shader_parameter(&"collar_pose")
	var pivot:=head.position+Vector3(0,collar.x,collar.y)
	check(pivot.distance_to(torso.transform*(Vector3.UP*.47))<.0001,"neck follows vest")
	check(Vector3(0,collar.z,collar.w).distance_to(torso.basis.y)<.0001,"neck tilt follows vest")
	for tag in ["L","R"]:
		var hand:MeshInstance3D=figure.parts["Hand"+tag]
		var elbow:Node3D=figure.parts["Forearm"+tag]
		var arm:MeshInstance3D=figure.parts["UpperArm"+tag]
		var from_wrist:Vector4=hand.get_instance_shader_parameter(&"joint_turn")
		var to_cuff:Vector4=arm.get_instance_shader_parameter(&"joint_end")
		var fore:=Quaternion(from_wrist.x,from_wrist.y,from_wrist.z,from_wrist.w)
		var sleeve:=Quaternion(to_cuff.x,to_cuff.y,to_cuff.z,to_cuff.w)
		check((hand.transform*(fore*Vector3.DOWN*.26)).distance_to(elbow.position)<.001,"forearm into cuff "+tag)
		check((arm.transform*(sleeve*Vector3.UP*.30)).distance_to(elbow.position)<.001,"sleeve to elbow "+tag)

# The UV charts split for storage. Both copies of every seam vertex must
# move and shade together, including after the GLB to MeshLibrary bake.
func check_head_seam(mesh:ArrayMesh) -> void:
	if mesh.get_surface_count()!=3:
		check(false,"head, detail and cap")
		return
	var face:=mesh.surface_get_arrays(0)
	var hair:=mesh.surface_get_arrays(1)
	var skin:Texture2D=mesh.surface_get_material(0).get_shader_parameter("skin")
	var atlas:Texture2D=mesh.surface_get_material(1).get_shader_parameter("atlas")
	check(skin!=null and skin!=atlas and skin.get_size()==Vector2(1254,1254),"dedicated portrait on playable head")
	# Check the baked features against the texture landmarks, in millimetres
	# relative to the eye pivot. Include depth to catch a flattened profile.
	var landmarks:=[Vector3(0,-37,-113),Vector3(0,-65.6,-94)]
	var nearest:=[INF,INF]
	var upper:=0
	var lower:=0
	var projected:=0
	var margin:=0
	var brow:=-INF
	var bridge:=INF
	var crease:=INF
	var chin:=-INF
	for i in face[Mesh.ARRAY_VERTEX].size():
		var point:Vector3=face[Mesh.ARRAY_VERTEX][i]*1000
		if absf(point.x)<.1 and point.z<0:
			if point.y>8 and point.y<21:brow=maxf(brow,-point.z)
			if point.y>=-6 and point.y<=8:bridge=minf(bridge,-point.z)
			if point.y>=-82 and point.y<=-72:crease=minf(crease,-point.z)
			if point.y>=-94 and point.y< -82:chin=maxf(chin,-point.z)
		var motion:Vector2=face[Mesh.ARRAY_TEX_UV2][i]
		if motion.x>1.5:
			var mask:float=face[Mesh.ARRAY_COLOR][i].a
			if mask>.99:projected+=1
			if motion.y < -4 and mask<.5:margin+=1
			if motion.y < -4:upper+=1
			if motion.y > 1:lower+=1
			continue
		for j in landmarks.size():
			var distance:=point.distance_to(landmarks[j])
			if distance>=nearest[j] or distance>3:continue
			var pixel:Vector2=face[Mesh.ARRAY_TEX_UV][i]*1254
			if pixel.distance_to(Vector2(636-7.9*point.x,419-8*point.y))>1:continue
			nearest[j]=distance
	check(upper>8 and lower>8,"baked upper and lower lid travel")
	check(projected>80 and margin>=16,"separate skin and lash margin weights")
	check(nearest.max()<=3,"baked nose and lip landmarks "+str(nearest))
	if "--study-survivor" in OS.get_cmdline_user_args():
		check(brow-bridge>4 and brow-bridge<10,"brow to nasal root relief")
		check(chin-crease>3 and chin-crease<9,"lower lip to chin relief")
		print("SURVIVOR_PROFILE brow_mm=",brow-bridge," chin_mm=",chin-crease)
	var points:Dictionary={}
	var shared:=0
	for chart in [face,hair]:
		if chart[Mesh.ARRAY_TEX_UV2]==null or chart[Mesh.ARRAY_NORMAL]==null:
			check(false,"missing baked head weights or normals")
			return
	for i in face[Mesh.ARRAY_VERTEX].size():
		points[face[Mesh.ARRAY_VERTEX][i]]=i
	for i in hair[Mesh.ARRAY_VERTEX].size():
		var j:int=points.get(hair[Mesh.ARRAY_VERTEX][i],-1)
		if j<0:continue
		shared+=1
		var weights:Vector2=hair[Mesh.ARRAY_TEX_UV2][i]
		check(weights.is_equal_approx(face[Mesh.ARRAY_TEX_UV2][j]) and is_equal_approx(weights.y,1),"continuous neck weights and complexion")
		check(hair[Mesh.ARRAY_NORMAL][i].is_equal_approx(face[Mesh.ARRAY_NORMAL][j]),"continuous head normal")
	check(shared>0,"head material boundary")
	print("SURVIVOR_HEAD shared=",shared," cap=",mesh.surface_get_name(2))

func survivor_review(yard:Node) -> void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var before:PackedInt64Array=meter.thread_work()
	var start:=Time.get_ticks_usec()
	switch_model(yard)
	var elapsed:=Time.get_ticks_usec()-start
	var after:PackedInt64Array=meter.thread_work()
	print("SURVIVOR_LOAD first round trip us=",elapsed," cycles=",after[0]-before[0],
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-count," bytes=",OS.get_static_memory_usage()-memory)
	var actor:Node=yard.character
	var hand:Mesh=actor.body.parts.HandR.mesh
	count=Performance.get_monitor(Performance.OBJECT_COUNT)
	memory=OS.get_static_memory_usage()
	before=meter.thread_work()
	start=Time.get_ticks_usec()
	for i in 200:
		actor.change_model(true)
		actor.change_model(false)
	elapsed=Time.get_ticks_usec()-start
	after=meter.thread_work()
	print("SURVIVOR_SWAP 400 warm changes us=",elapsed," cycles=",after[0]-before[0],
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-count," bytes=",OS.get_static_memory_usage()-memory)
	check(actor.body.parts.HandR.mesh==hand and not actor.survivor,"no mesh drift")
	yard.command(KEY_P)
	check(yard.body.human and yard.course.survivor_datum!=null,"select playable survivor")
	var total:=0
	var atlas:Texture2D
	for key in yard.body.parts:
		var part:MeshInstance3D=yard.body.parts[key]
		check(part.mesh!=yard.course.witness.parts[key].mesh,"replacement "+key)
		if key in ["ForearmL","ForearmR","Neck"] or (yard.body._trousers and key in ["ThighL","ThighR","ShinL","ShinR"]):
			check(part.mesh==null,"articulation retained as pose marker "+key)
		else:
			for surface in part.mesh.get_surface_count():
				total+=part.mesh.surface_get_array_len(surface)
			if key in ["Head","Torso"]:
				var expected:=3 if key=="Head" else 2
				check(part.mesh.get_surface_count()==expected,"baked surfaces on "+key)
				if part.mesh.get_surface_count()!=expected:continue
				var detail:=part.mesh.surface_get_material(1)
				var texture:Texture2D=detail.get_shader_parameter("atlas") if key=="Head" else detail.albedo_texture
				check(texture!=null,"baked detail atlas on "+key)
				if atlas==null:atlas=texture
				check(atlas==texture,"shared ear, nape and shoulder atlas")
			if key in ["UpperArmL","UpperArmR"]:
				var sleeve:=part.mesh.surface_get_material(0) as ShaderMaterial
				check(sleeve!=null and sleeve.get_shader_parameter("sleeve")==true,"shoulder drop on "+key)
	check_head_seam(yard.body.parts.Head.mesh)
	if yard.body._trousers:
		check_legs(yard.body)
	if "--study-survivor" in OS.get_cmdline_user_args():
		var coat:Mesh=yard.body.parts.Torso.mesh
		var surface:=coat.surface_get_arrays(0)
		var press_studs:=0
		var corners:={}
		for i in surface[Mesh.ARRAY_VERTEX].size():
			var p:Vector3=surface[Mesh.ARRAY_VERTEX][i]
			var color:Color=surface[Mesh.ARRAY_COLOR][i]
			if absf(p.x)>.06 and color.a<.5:
				corners[Vector2i(signi(roundi(p.x*100)),int(p.y>.30))]=true
				press_studs+=1
		check(press_studs>0 and corners.size()==4,"metal hardware on all four pocket flaps")
		check(coat.surface_get_material(0).get_shader_parameter("workwear")==true,"workwear shader")
	var left:MeshInstance3D=yard.body.parts.Head.get_node("EyeL")
	var right:MeshInstance3D=yard.body.parts.Head.get_node("EyeR")
	total+=left.mesh.surface_get_array_len(0)+right.mesh.surface_get_array_len(0)
	print("SURVIVOR vertices=",total," joints=",yard.body.parts.size()," wrist=",yard.body.anchors.WristR)
	check(not left.visible and not right.visible,"no globes inside first person")
	check(left.mesh!=right.mesh and is_equal_approx(left.position.distance_to(right.position),.063),"separate eyes and pupil spacing")
	check(yard.course.survivor_datum.parts.Head.get_node("EyeL").visible,"reference eyes independent")
	check(yard.body.parts.Head.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY,"head and neck shadow only in first person")
	if "--abilities" in OS.get_cmdline_user_args():return
	yard.character.look_yaw=.21
	yard.character.look_pitch=-.21
	for i in 12:await physics_frame
	check_bends(yard.body)
	await preview(yard,"hands")
	yard.character.look_pitch=-1.38
	for i in 10:await physics_frame
	check_bends(yard.body)
	await preview(yard,"look-down")
	yard.command(KEY_V)
	yard.character.look_yaw=0
	yard.character.look_pitch=-.24
	for i in 10:await physics_frame
	check(left.visible and right.visible,"eyes restored in chase view")
	check(-left.global_basis.z.y<-.12,"playable gaze follows downward pitch")
	check(not yard.body.local_view and yard.body.parts.Head.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_ON,"third-person head")
	check_bends(yard.body)
	await preview(yard,"third")
	if "--eye-tracking" in OS.get_cmdline_user_args():
		yard.command(KEY_P)
		check(not yard.body.human and not left.visible and not right.visible,"H01 has no survivor eyes")
		check(yard.body.parts.Head.get_parent().transform==Transform3D.IDENTITY,"no residual turn on H01")
		yard.command(KEY_P)
		check(left.visible and right.visible and left==yard.body.parts.Head.get_node("EyeL"),"reuse both globes")
	yard.command(KEY_V)
	yard.command(KEY_1)
	for i in 6:await physics_frame
	if "--eye-tracking" in OS.get_cmdline_user_args():
		var reference:Node3D=yard.course.survivor_datum
		var globe:Node3D=reference.parts.Head.get_node("EyeL")
		for side in [-1,1]:
			yard.player.reset_at(reference.position+Vector3(side*.49,0,1.24),0)
			for i in 18:await physics_frame
			var heading:Vector3=-globe.global_basis.z
			check(heading.x*side>.23 and heading.z>.85,"reference follows visitor "+str(side))
			var early:Vector3=-reference.parts.Head.global_basis.z
			for i in 30:await physics_frame
			var settled:Vector3=-reference.parts.Head.global_basis.z
			check(settled.x*side>.20 and settled.x*side<.32,"reference turns toward visitor")
			check((-globe.global_basis.z).distance_to(heading)<.07,"eyes stay on visitor as head catches up")
			print("SURVIVOR_TRACK side=",side," aim=",heading," early=",early," settled=",settled)
		yard.warp(0)

func abilities(yard:Node) -> void:
	var actor:CharacterBody3D=yard.player
	var scene:Node=yard.character
	yard.command(KEY_0)
	for tick in 25:await physics_frame
	check(yard.zone()==9 and scene.held_item==1,"0 loads rack and equips pickaxe")
	if scene.survivor:
		switch_model(yard)
		check_bends(yard.body)
	await preview(yard,"rack")
	for i in range(1,yard.ITEMS.size()):
		var model:Mesh=load(yard.MODEL_SOURCE).model(yard.ITEMS[i])
		check(scene.held_item==yard.ITEMS[i] and scene.held_visual.mesh==model and yard.course.get_node("RackItem%d"%i).mesh==model,"TerraForest model "+str(i))
		check(scene.held_visual.visible and scene.body.gripping and scene.held_visual.get_parent()==scene.body.parts.HandR,"right grip "+str(i))
		yard.command(KEY_Y)
		await physics_frame
	check(scene.held_item==0 and not scene.held_visual.visible and not scene.body.gripping,"empty hand")
	yard.command(KEY_Y)
	yard.command(KEY_8)
	for tick in 18:await physics_frame
	check(yard.zone()==7,"8 selects ladder")
	await preview(yard,"ladder")
	yard.keys[KEY_W]=true
	for i in 72:await physics_frame
	yard.keys.clear()
	var held:=actor.position
	print("H01_LADDER hang=",held)
	check(actor.climbing and held.y>1.1 and not scene.held_visual.visible,"climb and stow")
	if scene.survivor:
		switch_model(yard)
		check(actor.climbing and not scene.held_visual.visible,"change model while climbing")
	for i in 15:await physics_frame
	check(actor.position.distance_to(held)<.005,"hang")
	yard.keys[KEY_S]=true
	for i in 12:await physics_frame
	check(actor.position.y<held.y-.35,"descend")
	yard.keys.clear()
	yard.command(KEY_SPACE)
	await physics_frame
	check(not actor.climbing and actor.velocity.y>4 and actor.velocity.z< -2 and scene.held_visual.visible,"jump off and restore grip")
	yard.keys[KEY_W]=true
	await physics_frame
	check(not actor.climbing,"jump cooldown")
	yard.command(KEY_T)
	for tick in 6:await physics_frame
	yard.keys[KEY_W]=true
	for i in 165:
		await physics_frame
		if actor.position.z>13.65:yard.keys.clear()
	print("H01_DECK ",actor.position)
	check(actor.supported and absf(actor.position.y-3)<.03 and actor.position.z>13.5,"walk onto deck")
	yard.command(KEY_9)
	for tick in 15:await physics_frame
	check(yard.zone()==8,"9 selects swim lane")
	await preview(yard,"pool")
	yard.keys[KEY_W]=true
	for i in 130:
		await physics_frame
		if actor.position.z>12.1:break
	yard.keys.clear()
	for i in 18:await physics_frame
	var surface:=actor.position
	print("H01_POOL ",surface," depth=",actor.depth)
	check(actor.swimming and actor.depth>0 and not scene.held_visual.visible,"swim and stow")
	if scene.survivor:
		switch_model(yard)
		check(actor.swimming and not scene.held_visual.visible,"change model in water")
	yard.keys[KEY_CTRL]=true
	for i in 34:await physics_frame
	yard.keys.clear()
	check(actor.position.y<surface.y-.35 and not actor.duck,"dive independently of crouch")
	yard.keys[KEY_SPACE]=true
	for i in 25:await physics_frame
	yard.keys.clear()
	check(actor.position.y>.65,"surface")
	yard.keys[KEY_W]=true
	for i in 155:
		await physics_frame
		if actor.position.z>17.15:yard.keys.clear()
	print("H01_EXIT ",actor.position," depth=",actor.depth)
	check(not actor.swimming and actor.supported and actor.position.y>2.36 and scene.held_visual.visible,"walk onto far bank with item")

func studio_light(stage:Node, position:Vector3, tint:Color, energy:float, shadows:=false) -> void:
	var light:=DirectionalLight3D.new()
	stage.add_child(light)
	light.look_at_from_position(position,Vector3.ZERO)
	light.light_color=tint
	light.light_energy=energy
	light.shadow_enabled=shadows
	light.light_angular_distance=1.0
	light.shadow_bias=.015
	light.shadow_normal_bias=.5
	light.directional_shadow_mode=DirectionalLight3D.SHADOW_ORTHOGONAL
	light.directional_shadow_max_distance=8.0

# Test-only studio. The floor curves up behind the figure, clear of the arms.
func backdrop(stage:Node) -> void:
	var surface:=SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	var previous:=Vector3(0,0,-6)
	var normal:=Vector3.UP
	for i in 26:
		var angle:=minf(i/24.0,1.0)*PI*.5
		var next_normal:=Vector3(0,cos(angle),-sin(angle))
		var next:=Vector3(0,.8,.7)-.8*next_normal
		if i==25:next.y=4.0
		for corner in [0,1,2,2,1,3]:
			surface.set_normal(normal if corner<2 else next_normal)
			surface.add_vertex((previous if corner<2 else next)+Vector3.RIGHT*(3 if corner%2 else -3))
		previous=next
		normal=next_normal
	var material:=StandardMaterial3D.new()
	material.albedo_color=Color("384952")
	material.roughness=1
	material.cull_mode=BaseMaterial3D.CULL_DISABLED
	var sweep:=MeshInstance3D.new()
	sweep.layers=2
	sweep.mesh=surface.commit()
	sweep.material_override=material
	sweep.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	stage.add_child(sweep)
	var wash:=OmniLight3D.new()
	wash.position=Vector3(0,1.14,.6)
	wash.light_cull_mask=2
	wash.light_color=Color("cbe4f3")
	wash.light_energy=1.0
	wash.omni_range=2.2
	stage.add_child(wash)

# Exercise both reused standing poses and changing pitch outside the render
# measurements. Each studio process starts from the same head pose.
func standing_cost(figure:Node3D) -> void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var before:PackedInt64Array=meter.thread_work()
	var start:=Time.get_ticks_usec()
	var reused:=0
	for tick in 12000:
		var phase:=tick%240
		var pitch:=.22*sin(phase*TAU/120) if phase<120 else 0.0
		figure.pose(1.0/60,0,Vector3.ZERO,true,false,pitch,0)
		if figure.pose_reused:reused+=1
	var elapsed:=Time.get_ticks_usec()-start
	var after:PackedInt64Array=meter.thread_work()
	print("SURVIVOR_STAND poses=12000 reused=",reused," us=",elapsed," cycles=",after[0]-before[0],
		" cpu_us=",after[1]-before[1]," net=",Performance.get_monitor(Performance.OBJECT_COUNT)-count,
		" bytes=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())
	check(figure.anchors.Eyes.is_equal_approx(Vector3.UP*1.68),"stationary eye pivot")

# Omit the cap only on a private copy of the studio figure. The resource
# cached for playable characters keeps the hat and all its shadow geometry.
func remove_studio_cap(figure:Node3D) -> void:
	var head:MeshInstance3D=figure.parts.Head
	var source:=head.mesh as ArrayMesh
	var bare:=ArrayMesh.new()
	for i in source.get_surface_count():
		if source.surface_get_name(i)=="Cap":continue
		bare.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(i))
		bare.surface_set_material(i,source.surface_get_material(i))
	head.mesh=bare
	check(bare.get_surface_count()==2 and source.get_surface_count()==3,"remove cap only in studio")

func head_sheet(stage:SubViewport,figure:Node3D,camera:Camera3D,close_up:bool) -> Image:
	remove_studio_cap(figure)
	figure.pose(0,0,Vector3.ZERO,true,false,0,0)
	figure.fit_skin()
	check_bends(figure)
	var tile_size:=Vector2i(1024,1060) if close_up else Vector2i(784,896)
	var ears:=not close_up and "--ear-detail" in OS.get_cmdline_user_args()
	if ears:tile_size=Vector2i(676,720)
	const GAP:=6
	stage.size=tile_size
	var sheet:=Image.create_empty(tile_size.x*3+2*GAP,tile_size.y if close_up else tile_size.y*2+GAP,false,Image.FORMAT_RGB8)
	sheet.fill(Color("141e24"))
	var pivot:=Vector3(0,1.647,-.061) if close_up else Vector3(0,1.635,0)
	camera.size=.167 if close_up else .370
	if ears:camera.size=.119
	camera.look_at_from_position(pivot+Vector3.FORWARD*3,pivot)
	var label:=Label.new()
	label.position=Vector2(22,16)
	label.add_theme_font_size_override("font_size",24)
	label.add_theme_color_override("font_color",Color("edf5f6"))
	stage.add_child(label)
	var views:=[["Front",0,0],["Three-quarter",44,0],["Profile",90,0],
			["Under the jaw",-38,-27],["Rear three-quarter",-132,0],["Crown and nape",180,26]]
	if ears:
		views=[["Temple",58,0],["Profile",90,0],["Behind",126,-9],
				["Temple",-58,0],["Profile",-90,0],["Behind",-126,-9]]
	if close_up:views.resize(3)
	if close_up or ears:
		label.add_theme_color_override("font_shadow_color",Color.BLACK)
		label.add_theme_constant_override("shadow_outline_size",3)
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var cpu:=0.0
	var gpu:=0.0
	var draws:=0
	var primitives:=0
	var retained:=0
	var objects:=0.0
	for i in views.size():
		var view:Array=views[i]
		var rot:=Basis(Vector3.RIGHT,deg_to_rad(-view[2]))*Basis(Vector3.UP,deg_to_rad(view[1]))
		var focus:=pivot
		if ears:focus=Vector3(signi(view[1])*.072,1.668,-.009)
		figure.transform=Transform3D(rot,pivot-rot*focus)
		label.text=view[0]
		for frame in 6:await RenderingServer.frame_post_draw
		var before:=OS.get_static_memory_usage()
		var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
		for frame in 10:
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		retained+=OS.get_static_memory_usage()-before
		objects+=Performance.get_monitor(Performance.OBJECT_COUNT)-count
		var tile:=stage.get_texture().get_image()
		tile.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,tile_size),Vector2i(i%3,i/3)*(tile_size+Vector2i.ONE*GAP))
	print("SURVIVOR_FACE frames=",views.size()*10," cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws," primitives=",primitives,
		" net=",objects," bytes=",retained," peak=",OS.get_static_memory_peak_usage())
	check(gpu>0 and draws>0,"head viewport timings")
	if "--eye-cost" in OS.get_cmdline_user_args():standing_cost(figure)
	return sheet

# Photograph the actual playable mesh. Rotate around the collar so the two
# poses share a framing, lighting rig and scale even in the overhead view.
func torso_sheet(stage:SubViewport,figure:Node3D,camera:Camera3D,rear:bool) -> Image:
	var views:=[["Front",0,0],["Three-quarter",45,0],["Profile",90,16]]
	if rear:views=[["Rear three-quarter",135,0],["Back",180,0],["From above",-35,49]]
	const TILE:=Vector2i(1120,800)
	const GAP:=6
	stage.size=TILE
	var sheet:=Image.create_empty(TILE.x*2+GAP,TILE.y*3+2*GAP,false,Image.FORMAT_RGB8)
	sheet.fill(Color("141e24"))
	var pivot:=Vector3(0,1.52,0)
	camera.size=.596
	camera.look_at_from_position(pivot+Vector3.FORWARD*3,pivot)
	var label:=Label.new()
	label.position=Vector2(24,16)
	label.add_theme_font_size_override("font_size",24)
	label.add_theme_color_override("font_color",Color("edf5f6"))
	stage.add_child(label)
	for col in 2:
		if col==1:
			figure.pose(0,0,Vector3.ZERO,true,false,0,0)
			figure.fit_skin()
			for tag in ["L","R"]:
				var shoulder:Vector3=figure.anchors["Shoulder"+tag]
				var wrist:Vector3=figure.anchors["Wrist"+tag]
				check(shoulder.y-wrist.y>.50,"relaxed arm "+tag)
			check_bends(figure)
		for row in views.size():
			var view:Array=views[row]
			var rot:=Basis(Vector3.RIGHT,deg_to_rad(-view[2]))*Basis(Vector3.UP,deg_to_rad(view[1]))
			figure.transform=Transform3D(rot,pivot-rot*pivot)
			label.text=("%s   /   %s"%["T-pose" if col==0 else "Relaxed",view[0]])
			for frame in 6:await RenderingServer.frame_post_draw
			var tile:=stage.get_texture().get_image()
			tile.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,TILE),Vector2i(col,row)*(TILE+Vector2i.ONE*GAP))
	return sheet

func eye_sheet(stage:SubViewport,figure:Node3D,camera:Camera3D) -> Image:
	remove_studio_cap(figure)
	var detail:="--lid-detail" in OS.get_cmdline_user_args()
	var size:=Vector2i(400,160) if detail else Vector2i(928,332)
	stage.size=size
	camera.size=.016 if detail else .046
	var pivot:=Vector3(.030,1.678,-.086) if detail else Vector3(0,1.68,-.076)
	camera.look_at_from_position(pivot+Vector3.FORWARD*3,pivot)
	var sheet:=Image.create_empty(size.x*2+6,size.y*3+12,false,Image.FORMAT_RGB8)
	sheet.fill(Color("141e24"))
	var views:=[Vector4.ZERO,Vector4(0,0,1,0),Vector4(.32,.08,0,0),Vector4(-.32,-.13,0,0),
			Vector4(0,0,.52,35),Vector4(-.16,0,0,82)]
	if detail:
		views=[Vector4.ZERO,Vector4(0,0,1,0),Vector4(0,0,.5,0),Vector4(0,0,.88,0),
			Vector4(.2,.07,0,42),Vector4(-.16,0,0,76)]
	for i in views.size():
		var view:Vector4=views[i]
		var rot:=Basis(Vector3.UP,deg_to_rad(view.w))
		figure.transform=Transform3D(rot,pivot-rot*pivot)
		figure.aim_eyes(Vector2(view.x,view.y),view.z)
		for frame in 5:await RenderingServer.frame_post_draw
		var tile:=stage.get_texture().get_image()
		tile.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(tile,Rect2i(Vector2i.ZERO,size),Vector2i(i%2,i/2)*(size+Vector2i.ONE*6))
	return sheet

# Store opaque Godot renders as one bounded, looping WebP.
# Each frame shares the normal studio capture budget. No staging files.
func webp_chunk(tag:String,bytes:PackedByteArray) -> PackedByteArray:
	var chunk:=tag.to_ascii_buffer()
	chunk.resize(8)
	chunk.encode_u32(4,bytes.size())
	chunk.append_array(bytes)
	if bytes.size()%2:chunk.append(0)
	return chunk

func eye_movie(stage:SubViewport,figure:Node3D,camera:Camera3D,folder:String) -> void:
	remove_studio_cap(figure)
	var args:=OS.get_cmdline_user_args()
	var full:="--full-face" in args
	var torso:="--torso" in args
	var measure:=torso and "--no-captures" in args and "--encode" not in args
	var size:=Vector2i(800,960) if full else Vector2i(528,196)
	camera.size=.268 if full else .048
	var pivot:=Vector3(0,1.67 if full else 1.68,-.076)
	if torso:
		figure.enable_neck_motion()
		figure.pose(0,0,Vector3.ZERO,true,false,0,0)
		figure.fit_skin()
		check_bends(figure)
		size=Vector2i(720,800)
		camera.size=.90
		pivot=Vector3(0,1.405,0)
	stage.size=size
	camera.look_at_from_position(pivot+Vector3.FORWARD*3,pivot)
	var header:=PackedByteArray()
	header.resize(10)
	header[0]=2 # Animated, no alpha.
	header.encode_u16(4,size.x-1)
	header.encode_u16(7,size.y-1)
	var body:="WEBP".to_ascii_buffer()
	body.append_array(webp_chunk("VP8X",header))
	body.append_array(webp_chunk("ANIM",PackedByteArray([0,0,0,255,0,0])))
	var head:MeshInstance3D=figure.parts.Head
	var left:MeshInstance3D=head.get_node("EyeL")
	var right:MeshInstance3D=head.get_node("EyeR")
	var rest:=head.transform
	var lens:=camera.transform
	var last:=Basis.IDENTITY
	var closure:=-1.0
	var encoded:=0
	var start:=0
	var closed:=0
	var reopening:=false
	var sequence:Image
	if full and "--eyes" in OS.get_cmdline_user_args():
		sequence=Image.create_empty(size.x*3+12,size.y,false,Image.FORMAT_RGB8)
		sequence.fill(Color("141e24"))
	var column:=0
	var frame:=PackedByteArray()
	var samples:=180 if full or torso else 120
	var previous:=head.global_transform
	var work:=0
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var cycles:=0
	var peak:=0
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var cpu:=0.0
	var gpu:=0.0
	var draws:=0
	var primitives:=0
	var retained:=0
	var objects:=0.0
	if torso:
		for i in 12:await RenderingServer.frame_post_draw
	for i in samples+1:
		var target:=Vector2.ZERO
		if i>=19 and i<48:target=Vector2(.23,.04)
		if i>=66 and i<96:target=Vector2(-.21,-.105)
		if full and i>=119 and i<149:target=Vector2(.16,.095)
		if torso:
			target=Vector2.ZERO
			if i>=14 and i<58:target=Vector2(.68,.18)
			if i>=58 and i<110:target=Vector2(-.76,-.22)
			if i>=110 and i<146:target=Vector2(.42,-.09)
		var before:=OS.get_static_memory_usage()
		var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var cpu_start:PackedInt64Array=meter.thread_work()
		var tick:=Time.get_ticks_usec()
		figure.advance_eyes(1.0/30,target,1.65)
		work+=Time.get_ticks_usec()-tick
		cycles+=meter.thread_work()[0]-cpu_start[0]
		retained+=OS.get_static_memory_usage()-before
		objects+=Performance.get_monitor(Performance.OBJECT_COUNT)-count
		var blink:Vector2=head.get_instance_shader_parameter(&"lid_pose")
		check(head.transform==rest and camera.transform==lens,"eye motion isolated")
		if torso:
			check_bends(figure)
			var q:Vector4=head.get_instance_shader_parameter(&"neck_inverse")
			var shift:Vector3=head.get_instance_shader_parameter(&"neck_shift")
			var inverse:=Quaternion(q.x,q.y,q.z,q.w)
			var collar:=Vector3(.06,-.23,-.04)
			check((head.global_transform*(inverse*(collar-shift))).distance_to(rest*collar)<.00001,"collar stays attached")
			var forward:=-head.global_basis.z
			if i==14:check(-left.global_basis.z.x>.09 and absf(forward.x)<.001,"eyes lead the turn")
			if i==46:check(forward.x>.41 and forward.y>.08,"turn and lift")
			if i==98:check(forward.x<-.46 and forward.y<-.1,"reverse and dip")
			if i==179:check(forward.distance_to(Vector3.FORWARD)<.004,"settled facing forward")
		check(left.basis.is_conformal() and right.basis.is_conformal(),"rigid eye rotation")
		check(absf(left.basis.z.y-right.basis.z.y)<.0001 and left.basis.z.x>right.basis.z.x,"convergent gaze")
		if blink.x>.99:closed+=1
		if closed>0 and blink.x<.01:reopening=true
		if i==36:check(-left.global_basis.z.x>.125,"look right")
		if i==90:check(-right.global_basis.z.x<-.11,"look left")
		var snapshot:=sequence!=null and (i==32 or (column==1 and blink.x>.99) or i==90)
		var same:=last==left.basis and blink.x==closure and previous==head.global_transform
		if not torso and i<samples and not snapshot and same:continue
		if i<samples:
			if not torso:
				for warmup in (5 if i==0 else 2):await RenderingServer.frame_post_draw
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			peak=maxi(peak,OS.get_static_memory_peak_usage())
			if measure or (same and not snapshot):continue
		if not frame.is_empty():
			frame.encode_u16(12,roundi(i*1000./30)-start)
			body.append_array(webp_chunk("ANMF",frame))
			encoded+=1
		if i==samples:break
		start=roundi(i*1000./30)
		last=left.basis
		closure=blink.x
		previous=head.global_transform
		var image:=stage.get_texture().get_image()
		image.convert(Image.FORMAT_RGB8)
		if snapshot:
			sequence.blit_rect(image,Rect2i(Vector2i.ZERO,size),Vector2i((size.x+6)*column,0))
			column+=1
		# Update the moving region from the same full-resolution render.
		var rect:=Rect2i(Vector2i.ZERO,size)
		if (full or torso) and i>0:
			rect=Rect2i(224,16,272,384) if torso else Rect2i(192,380,416,128)
			image=image.get_region(rect)
		var quality:=.90 if full or torso else .84
		if torso and i>0:quality=.76
		var still:=image.save_webp_to_buffer(true,quality)
		if still.size()<20 or still.slice(12,16).get_string_from_ascii()!="VP8 ":
			check(false,"opaque WebP frame")
			return
		frame=PackedByteArray()
		frame.resize(16)
		frame.encode_u16(0,rect.position.x>>1)
		frame.encode_u16(3,rect.position.y>>1)
		frame.encode_u16(6,rect.size.x-1)
		frame.encode_u16(9,rect.size.y-1)
		frame[15]=2
		frame.append_array(still.slice(12))
	var movie:=webp_chunk("RIFF",body)
	print("SURVIVOR_EYES frames=",encoded," closed=",closed," bytes=",movie.size(),
		" cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws," primitives=",primitives,
		" net=",objects," retained=",retained," peak=",peak," gaze_us=",work," cycles=",cycles)
	check(draws>0 and gpu>0,"eye studio timings")
	check(closed>0 and closed<4 and reopening and (measure or encoded>12),"blink and reopen")
	if measure:
		standing_cost(figure)
		return
	var filename:="survivor-eyes.webp"
	if sequence!=null:
		check(column==3,"both glances and full closure captured")
		filename="survivor-t-pose.jpg"
		movie=sequence.save_jpg_to_buffer(.92)
	if movie.is_empty() or movie.size()>512*1024:
		check(false,"bounded eye preview")
	elif not failures and "--no-captures" not in OS.get_cmdline_user_args():
		var file:=FileAccess.open(folder.path_join(filename),FileAccess.WRITE)
		check(file!=null and file.store_buffer(movie),"save eye preview")

const ARM_STUDIO := "res://.build/survivor-arms"
const ARM_BEFORE := "4095054bb8214a4d67a7a8f54ee3e97b1c72e4e5cf6870b5acfc225e33fb44cb"
const DETAIL_STUDIO := "res://.build/survivor-details"
const DETAIL_BEFORE := "ca0bd05cca6626c47e9c5d6017b0080b6bbf89cf6207d78e5bae7976113a0b8f"
const FABRIC_STUDIO := "res://.build/survivor-thumb-plaid"
const FABRIC_BEFORE := "5240d2dd7f7295d5af1bd8ef79a200a0bbf445134e2c6aad2bb2a7df0b8d4757"
const WALK_SAMPLES := 26
const WALK_DT := 1.0 / (1.14 * WALK_SAMPLES)

func arm_step(figure:Node3D) -> void:
	figure.pose(WALK_DT,0,Vector3.FORWARD*5.5,true,false,0,0)
	figure.fit_skin()

func arm_pose_check(figure:Node3D) -> void:
	check_bends(figure)
	for tag in ["L","R"]:
		var a:Vector3=figure.anchors["Shoulder"+tag]
		var b:Vector3=figure.anchors["Elbow"+tag]
		var c:Vector3=figure.anchors["Wrist"+tag]
		check(absf(a.distance_to(b)-.30)<.00001 and absf(b.distance_to(c)-.26)<.00001,"walking arm lengths")
		if figure._tailored_arms:
			var hand:MeshInstance3D=figure.parts["Hand"+tag]
			var q:Vector4=hand.get_instance_shader_parameter(&"joint_end")
			var upper:=Quaternion(q.x,q.y,q.z,q.w)
			check((hand.basis*(upper*Vector3.UP)).distance_to((b-a).normalized())<.001,"skin follows upper arm "+tag)
			if b.y<a.y-.20:
				check(absf(b.x)<.275 and absf(c.x)<.26,"elbow and wrist stay near torso "+tag)
				if figure._relaxed_hands:
					var side:=1 if tag=="R" else -1
					check(hand.basis.z.x*side>.9 and hand.basis.x.z*side>.8,"palm in, thumb forward "+tag)

func arm_cost(stage:SubViewport,figure:Node3D,camera:Camera3D) -> void:
	remove_studio_cap(figure)
	figure.pose(0,0,Vector3.ZERO,true,false,0,0)
	figure.fit_skin()
	arm_pose_check(figure)
	print("SURVIVOR_REST elbow=",figure.anchors.ElbowR," wrist=",figure.anchors.WristR)
	var lower:="--lower-body" in OS.get_cmdline_user_args()
	var centre:=Vector3(0,.565 if lower else 1.235,0)
	stage.size=Vector2i(760,920)
	camera.size=1.32 if lower else 1.27
	camera.look_at_from_position(centre+Vector3.FORWARD*3,centre)
	for i in WALK_SAMPLES:arm_step(figure)
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var before:PackedInt64Array=meter.thread_work()
	var start:=Time.get_ticks_usec()
	for i in 200*WALK_SAMPLES:arm_step(figure)
	var elapsed:=Time.get_ticks_usec()-start
	var after:PackedInt64Array=meter.thread_work()
	print("SURVIVOR_WALK poses=",200*WALK_SAMPLES," us=",elapsed," cycles=",after[0]-before[0],
		" cpu_us=",after[1]-before[1]," net=",Performance.get_monitor(Performance.OBJECT_COUNT)-count,
		" bytes=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var cpu:=0.0
	var gpu:=0.0
	var draws:=0
	var primitives:=0
	var extent:=Vector2(INF,-INF)
	for angle in [0,42,90,145]:
		figure.rotation.y=deg_to_rad(angle)
		for warmup in 8:await RenderingServer.frame_post_draw
		for i in WALK_SAMPLES:
			arm_step(figure)
			arm_pose_check(figure)
			var elbow:Vector3=figure.anchors.ElbowR
			extent=Vector2(minf(extent.x,elbow.x),maxf(extent.y,elbow.x))
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("SURVIVOR_ARMS frames=",4*WALK_SAMPLES," cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws,
		" primitives=",primitives," peak=",OS.get_static_memory_peak_usage()," elbow_x=",extent)
	check(gpu>0 and draws>0,"walking viewport timing")

func arm_label(stage:SubViewport,x:int) -> Label:
	var label:=Label.new()
	label.position=Vector2(x,12)
	label.add_theme_font_size_override("font_size",22)
	label.add_theme_color_override("font_color",Color("f1f6fa"))
	label.add_theme_color_override("font_shadow_color",Color.BLACK)
	label.add_theme_constant_override("shadow_outline_size",3)
	stage.add_child(label)
	return label

# Preserve the same lens and lighting for the two columns. For the T-pose
# centre the near arm so it can fill the image from the vest to the nails.
func arm_sheet(stage:SubViewport,models:Array,camera:Camera3D,straight:bool) -> Image:
	var views:=[["Front",0,0],["Three-quarter",43,0],["Side",90,0],["Back",180,0]]
	if straight:views=[["Front",0,0],["Three-quarter",42,8],["Above",0,72],["Back",180,0]]
	var tile:=Vector2i(1176,456) if straight else Vector2i(704,932)
	var layout:=Vector2i(2,4) if straight else Vector2i(4,2)
	var sheet:=Image.create_empty((tile.x+6)*layout.x-6,(tile.y+6)*layout.y-6,false,Image.FORMAT_RGB8)
	sheet.fill(Color("13212b"))
	stage.size=tile
	var focus:=Vector3(.51,1.45,0) if straight else Vector3(0,1.246,0)
	var centre:=Vector3(0,focus.y,0)
	camera.size=.411 if straight else 1.24
	camera.look_at_from_position(centre+Vector3.FORWARD*3,centre)
	var label:=arm_label(stage,17)
	for col in 2:
		var model:Node3D=models[col]
		models[1-col].hide()
		model.show()
		model.pose(0,0,Vector3.ZERO,true,false,0,0)
		if straight:model.t_pose()
		else:model.fit_skin()
		arm_pose_check(model)
		for row in views.size():
			var view:Array=views[row]
			var rot:=Basis(Vector3.RIGHT,deg_to_rad(-view[2]))*Basis(Vector3.UP,deg_to_rad(view[1]))
			model.transform=Transform3D(rot,centre-rot*focus)
			label.text=("%s    /    %s"%["Before" if col==0 else "Revised",view[0]])
			for warmup in 5:await RenderingServer.frame_post_draw
			var image:=stage.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			var cell:=Vector2i(col,row) if straight else Vector2i(row,col)
			sheet.blit_rect(image,Rect2i(Vector2i.ZERO,tile),cell*(tile+Vector2i.ONE*6))
	label.free()
	return sheet

func arm_save(folder:String,filename:String,bytes:PackedByteArray,limit:int,files:Dictionary) -> void:
	if bytes.is_empty() or bytes.size()>limit*1024*1024:
		check(false,"arm capture size "+filename+" "+str(bytes.size()))
		return
	var path:=folder.path_join(filename)
	var file:=FileAccess.open(path,FileAccess.WRITE)
	check(file!=null and file.store_buffer(bytes),"write "+filename)
	if file:
		file.close()
		files[filename]=FileAccess.get_sha256(path)

func walk_header(size:Vector2i) -> PackedByteArray:
	var header:=PackedByteArray()
	header.resize(10)
	header[0]=2
	header.encode_u16(4,size.x-1)
	header.encode_u16(7,size.y-1)
	var body:="WEBP".to_ascii_buffer()
	body.append_array(webp_chunk("VP8X",header))
	body.append_array(webp_chunk("ANIM",PackedByteArray([0,0,0,255,0,0])))
	return body

func walk_frame(body:PackedByteArray,still:PackedByteArray,size:Vector2i,n:int,dt:=WALK_DT) -> void:
	if still.size()<20 or still.slice(12,16).get_string_from_ascii()!="VP8 ":
		check(false,"walking WebP frame")
		return
	var frame:=PackedByteArray()
	frame.resize(16)
	frame.encode_u16(6,size.x-1)
	frame.encode_u16(9,size.y-1)
	frame.encode_u16(12,roundi((n+1)*dt*1000)-roundi(n*dt*1000))
	frame[15]=2
	frame.append_array(still.slice(12))
	body.append_array(webp_chunk("ANMF",frame))

func arm_movie(stage:SubViewport,models:Array,camera:Camera3D,folder:String,files:Dictionary,preview:bool) -> void:
	const SIZE:=Vector2i(1248,800)
	stage.size=SIZE
	camera.size=1.285
	var centre:=Vector3(0,1.22,0)
	camera.look_at_from_position(centre+Vector3.FORWARD*3,centre)
	var labels:=[arm_label(stage,18),arm_label(stage,642)]
	var divider:=ColorRect.new()
	divider.position=Vector2(622,0)
	divider.size=Vector2(4,800)
	divider.color=Color("13212b")
	stage.add_child(divider)
	for model in models:
		model.show()
		for i in WALK_SAMPLES:arm_step(model)
	var body:=walk_header(SIZE)
	var stills:=Image.create_empty(SIZE.x,SIZE.y*3,false,Image.FORMAT_RGB8)
	var n:=0
	var shots:=[["Front",0],["Three-quarter",43],["Side",90]]
	for index in shots.size():
		var shot:Array=shots[index]
		for col in 2:
			labels[col].text=("Before" if col==0 else "Revised")+"   /   "+shot[0]
			models[col].transform=Transform3D(Basis(Vector3.UP,deg_to_rad(shot[1])),Vector3(.501 if col==0 else -.501,0,0))
		for warmup in 5:await RenderingServer.frame_post_draw
		for tick in WALK_SAMPLES*2:
			for model in models:
				arm_step(model)
				arm_pose_check(model)
			check(models[0].anchors.Hip==models[1].anchors.Hip,"paired gait phase")
			var sample:=tick==5
			if preview and not sample:continue
			await RenderingServer.frame_post_draw
			var image:=stage.get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if sample:
				stills.blit_rect(image,Rect2i(Vector2i.ZERO,SIZE),Vector2i(0,SIZE.y*index))
			if preview:continue
			walk_frame(body,image.save_webp_to_buffer(true,.86),SIZE,n)
			n+=1
	if not failures:
		arm_save(folder,"stride.jpg",stills.save_jpg_to_buffer(.94),2,files)
		if not preview:arm_save(folder,"walking.webp",webp_chunk("RIFF",body),24,files)
	print("SURVIVOR_STRIDE frames=",n," seconds=",n*WALK_DT," bytes=",body.size())

# Replay joint.gdshader on the baked shoulder vertices. A face that
# crosses its own outward normals signals a folded-back row of cloth.
func reversed_sleeve_faces(figure:Node3D,tag:String) -> int:
	var arm:MeshInstance3D=figure.parts["UpperArm"+tag]
	var arrays:=arm.mesh.surface_get_arrays(0)
	var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var colours:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var start:Vector4=arm.get_instance_shader_parameter(&"joint_turn")
	var end:Vector4=arm.get_instance_shader_parameter(&"joint_end")
	var torso:=Quaternion(start.x,start.y,start.z,start.w)
	var axis:=Quaternion(end.x,end.y,end.z,end.w)*Vector3.UP
	var drop:=maxf(0,-axis.dot(torso*Vector3.BACK))
	var region:Vector2=arm.mesh.surface_get_material(0).get_shader_parameter("bend_region")
	var bind:=p.duplicate()
	for i in p.size():
		var y:=p[i].y
		var q:=start.lerp(end,smoothstep(region.x,region.y,y)).normalized()
		var twist:=Quaternion(q.x,q.y,q.z,q.w)
		var adjustment:=Vector3(0,-.015*(1-smoothstep(.055,.185,y)),-.023*(1-smoothstep(.012,.093,y)))*smoothstep(-.097,.008,y)
		if figure._relaxed_hands:
			adjustment.y+=.015*smoothstep(.008,.070,-p[i].z)*smoothstep(-.043,.065,y)*(1-smoothstep(.065,.140,y))*drop
			adjustment.z+=(.10*colours[i].a-.016)*drop
		p[i]=twist*p[i]+torso*adjustment*drop
		normals[i]=twist*normals[i]
	var count:=0
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		# Godot uses clockwise winding. Exclude the hidden cap and rolled cuff.
		if maxf(bind[a].y,maxf(bind[b].y,bind[c].y))>.155:continue
		if minf(bind[a].y,minf(bind[b].y,bind[c].y))<-.098:continue
		var face:=(p[c]-p[a]).cross(p[b]-p[a])
		if face.dot(normals[a]+normals[b]+normals[c])<=0:count+=1
	return count

func check_thumb_web(figure:Node3D,tag:String,revised:bool) -> void:
	var hand:Mesh=figure.parts["Hand"+tag].mesh
	var arrays:=hand.surface_get_arrays(0)
	var p:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var folds:=0
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var centre:=(p[a]+p[b]+p[c])/3.
		if absf(centre.x)<.025 or centre.y<.015 or centre.y>.08:continue
		var face:=(p[c]-p[a]).cross(p[b]-p[a])
		if face.dot(normals[a]+normals[b]+normals[c])<=0:folds+=1
	print("SURVIVOR_WEB ",tag," revised=",revised," reversals=",folds)
	check(folds==0 if revised else folds>0,"thumb web winding "+tag)
	var sleeve:Mesh=figure.parts["UpperArm"+tag].mesh
	var cloth:Texture2D=sleeve.surface_get_material(0).get_shader_parameter("cloth_or_skin")
	check(cloth.get_width()==(128 if revised else 1254),"sleeve fabric "+tag)

# Render each side separately. At this scale two bodies in one viewport
# would overlap. Track the same joint on both poses at the same lens size.
func arm_details(stage:SubViewport,models:Array,camera:Camera3D,folder:String,files:Dictionary,preview:bool,fabric:bool) -> void:
	const TILE:=Vector2i(672,620)
	const PAIR:=Vector2i(1348,620)
	stage.size=TILE
	var frame:=Image.create_empty(PAIR.x,PAIR.y,false,Image.FORMAT_RGB8)
	var label:=arm_label(stage,14)
	var centre:=Vector3(0,1.2,0)
	camera.look_at_from_position(centre+Vector3.FORWARD*3,centre)
	for model in models:
		model.pose(0,0,Vector3.ZERO,true,false,0,0)
		model.fit_skin()
		arm_pose_check(model)
		if fabric:
			for tag in ["L","R"]:check_thumb_web(model,tag,model==models[1])
	if failures:return
	for walking in [false,true]:
		var reversals:=Vector2i.ZERO
		if walking:
			for model in models:
				for i in WALK_SAMPLES:arm_step(model)
				# At 26 samples the sine peaks lie halfway between frames.
				# Land on both turnarounds instead of repeating their neighbours.
				model.pose(.5*WALK_DT,0,Vector3.FORWARD*5.5,true,false,0,0)
		for fingers in [false,true]:
			var name:="fingers" if fingers else "sleeve"
			var views:=[["Front",8],["Side",78],["Rear",145]] if fingers else [["Front",6],["Three-quarter",39],["Rear",152]]
			camera.size=.269 if fingers else .331
			if fabric:
				name="thumb" if fingers else "plaid"
				views=[["Front",7],["Three-quarter",55],["Palm side",-23]] if fingers else [["Front",10],["Side",74],["Rear",146]]
				camera.size=.141 if fingers else .262
			var sheet:=Image.create_empty(PAIR.x,(PAIR.y+4)*3-4,false,Image.FORMAT_RGB8)
			sheet.fill(Color("13212b"))
			var body:=walk_header(PAIR)
			var n:=0
			for index in views.size():
				var view:Array=views[index]
				var rot:=Basis(Vector3.UP,deg_to_rad(view[1]))
				# Isolate the palm only for the inward view. Otherwise the
				# thigh hides the web on the back half of each stride.
				if fabric and fingers:
					if index==2:rot=Basis(Vector3.RIGHT,deg_to_rad(34))*rot
					for model in models:
						for key in model.parts:
							model.parts[key].visible=index!=2 or key=="HandR"
				var cycle:Array[PackedByteArray]=[]
				for tick in (WALK_SAMPLES if walking else 1):
					if walking:
						for model in models:
							arm_step(model)
							arm_pose_check(model)
					if not fingers and index==0:
						for tag in ["L","R"]:
							reversals.x+=reversed_sleeve_faces(models[0],tag)
							reversals.y+=reversed_sleeve_faces(models[1],tag)
					if walking and preview and tick!=5:continue
					for joint in ["ShoulderR","Hip"]:
						check(models[0].anchors[joint]==models[1].anchors[joint],"same pose "+joint)
					var offset:Vector3=models[1].anchors.WristR-models[0].anchors.WristR
					check(offset.is_equal_approx(Vector3.ZERO if fabric else Vector3(.008,0,0)),"expected wrist position")
					frame.fill(Color("13212b"))
					for col in 2:
						var model:Node3D=models[col]
						models[1-col].hide()
						model.show()
						var focus:Vector3=model.anchors.WristR+Vector3(.003,-.076,-.023) if fingers else model.anchors.ShoulderR+Vector3(-.007,-.052,0)
						if fabric:
							focus=model.parts.HandR.transform*Vector3(-.034,.065,-.010) if fingers else model.anchors.ShoulderR+Vector3(-.002,-.032,0)
						model.transform=Transform3D(rot,centre-rot*focus)
						label.text=("Before" if col==0 else "Revised")+"   /   "+view[0]
						await RenderingServer.frame_post_draw
						var image:=stage.get_texture().get_image()
						image.convert(Image.FORMAT_RGB8)
						frame.blit_rect(image,Rect2i(Vector2i.ZERO,TILE),Vector2i(col*(TILE.x+4),0))
					if walking and not preview:
						cycle.append(frame.save_webp_to_buffer(true,.88))
					else:
						sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,PAIR),Vector2i(0,index*(PAIR.y+4)))
				# Replay one exact stride twice per angle, without re-rendering it.
				for repeat in 2:
					for still in cycle:
						walk_frame(body,still,PAIR,n)
						n+=1
			if failures:break
			if walking and not preview:
				arm_save(folder,name+"-walk.webp",webp_chunk("RIFF",body),12,files)
			else:
				arm_save(folder,name+("-stride.jpg" if walking else "-stand.jpg"),sheet.save_jpg_to_buffer(.96),2,files)
			if fabric and fingers:
				for model in models:
					for key in model.parts:model.parts[key].show()
		print("SURVIVOR_FOLDS walking=",walking," before=",reversals.x," revised=",reversals.y)
		check((reversals.x==0 if fabric else reversals.x>0) and reversals.y==0,"underarm fold comparison")
	label.free()

func arm_review(stage:SubViewport,figure:Node3D,camera:Camera3D,receipt:String) -> void:
	var args:=OS.get_cmdline_user_args()
	var fabric:="--thumb-plaid" in args
	var details:=fabric or "--arm-details" in args
	var studio:=FABRIC_STUDIO if fabric else (DETAIL_STUDIO if details else ARM_STUDIO)
	var expected:=FABRIC_BEFORE if fabric else (DETAIL_BEFORE if details else ARM_BEFORE)
	var before:=studio.path_join("before.res")
	if FileAccess.get_sha256(before)!=expected:
		check(false,"missing arm control "+before)
		return
	var folder:=studio.path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_absolute(folder)!=OK:
		check(false,"unique arm studio directory")
		return
	var control:Node3D=figure.get_script().new()
	stage.add_child(control)
	control.construct()
	control.survivor_library=before
	check(control.use_survivor(true),"arm control loaded")
	check(control._tailored_arms==details and figure._tailored_arms,"correct arm rigs")
	if details:check(control._relaxed_hands==fabric and figure._relaxed_hands,"matching hand rigs")
	if failures:return
	for model in [control,figure]:remove_studio_cap(model)
	var files:={}
	var pair:=[control,figure]
	if details:
		await arm_details(stage,pair,camera,folder,files,"--arm-preview" in args,fabric)
	else:
		for straight in [true,false]:
			var sheet:=await arm_sheet(stage,pair,camera,straight)
			if not failures:arm_save(folder,"t-pose.jpg" if straight else "relaxed.jpg",sheet.save_jpg_to_buffer(.95),2,files)
		await arm_movie(stage,pair,camera,folder,files,"--arm-preview" in args)
	var record:={"run":receipt,"images":files,"before":expected,"study":FileAccess.get_sha256(figure.survivor_library)}
	arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})
	print("SURVIVOR_STUDIO ",folder," files=",files.size())

func check_legs(figure:Node3D) -> void:
	var cloth:MeshInstance3D=figure.parts.Pelvis
	for tag in ["L","R"]:
		var boot:MeshInstance3D=figure.parts["Boot"+tag]
		var left:bool=tag=="L"
		var thigh:Vector3=cloth.get_instance_shader_parameter(&"left_thigh" if left else &"right_thigh")
		var shin:Vector4=cloth.get_instance_shader_parameter(&"left_calf" if left else &"right_calf")
		var calf:=Vector3(shin.x,shin.y,shin.z)
		var hip:=cloth.position+Vector3(-.098 if left else .098,0,0)
		var ankle:=hip+.45*(thigh+calf)
		check(ankle.distance_to(boot.position)<.001,"cloth ends at boot "+tag)
		check(boot.mesh.surface_get_material(0).get_shader_parameter("boot")==true,"articulated boot "+tag)
		var angles:Vector2=boot.get_instance_shader_parameter(&"foot_angles")
		check(absf(angles.x)<=.191 and absf(angles.y)<=.421,"bounded sole roll "+tag)
		check(is_equal_approx(angles.y,shin.w),"cuff follows boot swing "+tag)

# Keep the lens, light and body scale fixed. All six angles share one
# pose sample, including the legs, so each column shows the same instant.
func whole_survivor(stage:SubViewport,figure:Node3D,camera:Camera3D,receipt:String,lower:=false) -> void:
	const VIEWS:=[["Front",0],["Front three-quarter",40],["Right profile",90],
		["Back",180],["Rear three-quarter",-140],["Left profile",-90]]
	var still:=Vector2i(1240,1318) if lower else Vector2i(832,1504)
	var motion:=Vector2i(768,816) if lower else Vector2i(544,984)
	const GAP:=6
	const DT:=WALK_DT*.5
	var family:="res://.build/survivor-lower/" if lower else "res://.build/survivor-full/"
	var folder:=family.path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique full-length studio directory")
		return
	remove_studio_cap(figure)
	figure.pose(0,0,Vector3.ZERO,true,false,0,0)
	figure.fit_skin()
	check(figure.human and not figure.gripping and not figure.local_view,"empty-handed survivor")
	if lower:
		check(figure._trousers,"continuous trousers in the lower-body review")
		camera.size=1.235
		camera.look_at_from_position(Vector3(0,.895,-4),Vector3(0,.55,0))
	else:
		camera.size=2.09
		camera.look_at_from_position(Vector3(0,1.19,-4),Vector3(0,.92,0))
	var label:=arm_label(stage,20)
	var files:={}
	var movies:=[[],[]]
	var size:=Vector2i(3*motion.x+2*GAP,motion.y)
	for moving in [false,true]:
		if moving and "--arm-preview" in OS.get_cmdline_user_args():break
		var tile:=motion if moving else still
		stage.size=tile
		label.add_theme_font_size_override("font_size",21 if moving else 31)
		var panel:=Image.create_empty(tile.x*3+2*GAP,tile.y*(1 if moving else 2)+(0 if moving else GAP),false,Image.FORMAT_RGB8)
		panel.fill(Color("15232c"))
		for warmup in 4:await RenderingServer.frame_post_draw
		for tick in (2*WALK_SAMPLES if moving else 2):
			# Capture rest first, then settle into the lab's normal walk.
			# Thirteen steps place the boots at their maximum separation.
			if not moving and tick==1:
				for step in 13:figure.pose(DT,0,Vector3.FORWARD*5.5,true,false,0,0)
				figure.fit_skin()
			elif moving:
				figure.pose(DT,0,Vector3.FORWARD*5.5,true,false,0,0)
				figure.fit_skin()
			arm_pose_check(figure)
			if lower:check_legs(figure)
			for i in VIEWS.size():
				figure.rotation.y=deg_to_rad(VIEWS[i][1])
				label.text=VIEWS[i][0]
				await RenderingServer.frame_post_draw
				var image:=stage.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				var cell:=Vector2i(i%3,0 if moving or i<3 else 1)
				panel.blit_rect(image,Rect2i(Vector2i.ZERO,tile),cell*(tile+Vector2i.ONE*GAP))
				if moving and i%3==2:
					movies[0 if i<3 else 1].append(panel.save_webp_to_buffer(true,.89))
			if not moving:
				arm_save(folder,"standing.jpg" if tick==0 else "stride.jpg",panel.save_jpg_to_buffer(.955),3,files)
	label.free()
	# Stay within the arm studio's existing media reservation, retaining
	# the exact stride duration and the same sampling rate for both rows.
	var skip:=1
	for frames in movies:
		var bytes:=0
		for frame in frames:bytes+=frame.size()+32
		if bytes>12*1024*1024:skip=2
	for row in 2:
		if movies[row].is_empty():continue
		var body:=walk_header(size)
		for tick in range(0,movies[row].size(),skip):
			walk_frame(body,movies[row][tick],size,tick/skip,DT*skip)
		arm_save(folder,"walk-front.webp" if row==0 else "walk-back.webp",webp_chunk("RIFF",body),12,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(figure.survivor_library),
		"views":VIEWS,"cap":false,"speed_m_s":5.5,"frames_per_loop":movies[0].size()/skip,"sample_seconds":DT*skip}
	arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})
	print("SURVIVOR_LOWER " if lower else "SURVIVOR_FULL ",folder," files=",files.size()," frames_per_loop=",record.frames_per_loop)

# Replay the exact same lab joint stream on two libraries. The studio
# only draws the steps. Foot heights come from the playable yard's rays.
const KNEE_STUDIO := "res://.build/survivor-knees"
const KNEE_BEFORE := "4182eec4f600564ade55c7cfc99d83010c41d070ab2fd3c4c78a8bc0b45df2bb"
const KNEE_ACTIONS := ["Walk","Crouch","Stairs"]
const KNEE_VIEWS := [["Front",12],["Side",84],["Rear three-quarter",142]]

const PLANT_STUDIO := "res://.build/survivor-plant"
const PLANT_BEFORE := "a0f07fb4b65cdf92d7c651e1392ce08d186d2f00ba487c19449af35b1f780aea"
const PLANT_ACTIONS := ["Up","Crouch","Down"]
const PLANT_VIEWS := [["Front",18],["Side",90],["Rear",150]]
var plant_review:=false

# Evaluate the actual lowest tread vertices against the visible boxes,
# including the original sole rock and ankle swing before the fix.
func sole_gap(sole:PackedVector3Array,ankle:Vector3,angles:Vector2,direction:float) -> float:
	var lowest:=INF
	var pivot:=Vector2(-.09,.0761 if angles.x>0 else -.14418)
	var correction:=maxf(0.,-.02076*sin(angles.x)-.00195*cos(angles.x))
	for vertex in sole:
		var yz:=(Vector2(vertex.y,vertex.z)-pivot).rotated(angles.x)+pivot
		yz.x+=correction
		yz=yz.rotated(angles.y)
		var level:=clampi(floori((2.-ankle.z-direction*yz.y)/.3125)+1,0,16)
		lowest=minf(lowest,ankle.y+yz.x-level*.1875)
	return lowest

func verify_contacts(clip:Array,sole:PackedVector3Array,down:bool,prior:bool,scale:float) -> void:
	var direction:=-1. if down else 1.
	var missing:=0
	var buried:=0
	var worst:=0.
	var penetration:=0.
	for frame in clip:
		var closest:=INF
		for i in 2:
			var foot:Vector3=frame.pose.BootL.origin if i==0 else frame.pose.BootR.origin
			foot.z*=direction
			var gap:=sole_gap(sole,frame.feet+foot,frame.angles[i],direction)
			penetration=minf(penetration,gap)
			closest=minf(closest,absf(gap))
			if gap< -.002:buried+=1
		worst=maxf(worst,closest)
		if closest>.002:missing+=1
	print("SOLE ", "control" if prior else "study", " down=",down," scale=",scale," ticks=",clip.size(),
		" missed=",missing," buried=",buried," max_gap_mm=",worst*1000," below_mm=",penetration*1000)
	if prior:check(missing>0,"reproduce the floating boots")
	else:check(missing==0 and buried==0,"one grounded sole and clear swing")

func plant_clips(prior:bool,scale:float,include_walk:=false,gait:=false) -> Array:
	var yard=load(YARD.get_base_dir().path_join("yard.study.tscn")).instantiate()
	yard.study_gait=gait
	yard.prefer_terraforest_motor=false
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.character.third=true
	yard.character.hands=false
	yard.character.interpolate_motion=false
	var body:Node3D=yard.body
	if prior:body.survivor_library=PLANT_STUDIO.path_join("before.res")
	check(not yard.interactive and yard.character.change_model(true),"boot study selection")
	check(body.plant_boots!=prior,"matching foot controller")
	var sole:=PackedVector3Array()
	for v:Vector3 in body.parts.BootR.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		if v.y< -.06:sole.append(v)
	check(sole.size()>100,"sample boot tread")
	var clips:=[[],[],[]]
	if include_walk:clips.append([])
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var micros:=0
	var ticks:=0
	var cycles:=0
	for action in clips.size():
		await physics_frame
		yard.warp(2)
		var down:=action==2
		var walk:=action==3
		var stair:=action==0 or down
		var start:=Vector3(12,3,-4.65) if down else Vector3(12,0,3.8)
		yard.character.look_yaw=PI if down else 0.
		yard.player.reset_at(start if stair else Vector3(9,0,8),yard.character.look_yaw)
		yard.character.reset_pose()
		yard.player.walk_scale=scale
		var full:=[]
		var duration:=ceili(100./scale) if stair else (71 if walk else (60 if include_walk else 31))
		if gait and stair:duration=720
		if gait and walk:duration=78
		for tick in range(-9,duration):
			await physics_frame
			var moving:=tick>=0 and (stair or walk)
			var low:=action==1 and tick>=4 and tick<(38 if include_walk else 19)
			var begin:PackedInt64Array=meter.thread_work()
			var stamp:=Time.get_ticks_usec()
			yard.advance(1./60.,Vector3.FORWARD if moving else Vector3.ZERO,false,false,low)
			yard.character.present(1.)
			micros+=Time.get_ticks_usec()-stamp
			var end:PackedInt64Array=meter.thread_work()
			cycles+=end[0]-begin[0]
			ticks+=1
			var feet:Vector3=yard.player.position
			if tick<(18 if walk else 0) or (stair and (feet.z< -3.09 if down else feet.z>2.31)):continue
			var pose:={}
			for key in body.parts:pose[key]=body.parts[key].transform
			var bend:=maxf(pose.ThighR.basis.y.angle_to(pose.ShinR.basis.y),pose.ThighL.basis.y.angle_to(pose.ShinL.basis.y))
			full.append({"pose":pose,"feet":feet,"foot_y":body.foot_y.duplicate(),
				"stance":body.arm_state,"bend":bend,"on_steps":body.on_steps,"angles":[
				body.parts.BootL.get_instance_shader_parameter(&"foot_angles"),
				body.parts.BootR.get_instance_shader_parameter(&"foot_angles")]})
			if stair and (feet.z>2.31 if down else feet.z< -3.09):break
		check(yard.player.supported and yard.air_ticks==0,"supported in "+("Walk" if walk else PLANT_ACTIONS[action]))
		if stair:
			verify_contacts(full,sole,down,prior,scale)
			for tick in ceili(12./scale):
				await physics_frame
				yard.advance(1./60.,Vector3.FORWARD,false,false,false)
			check(absf(yard.player.position.y-(0. if down else 3.))<.02,"stair landing")
			if not prior and scale<1.:
				# Stop mid-swing. Once the stride has decayed, neither foot
				# may remain frozen in the air or sit inside a riser.
				yard.player.reset_at(full[full.size()/2].feet,yard.character.look_yaw)
				yard.character.reset_pose()
				for i in 22:
					await physics_frame
					if i==3:body.stride=1.
					yard.advance(1./60.,Vector3.ZERO,false,false,false)
					yard.character.present(1.)
				check(body.on_steps and body.stride==0.,"settled on flight")
				var direction:=-1. if down else 1.
				for boot in [body.parts.BootL,body.parts.BootR]:
					var ankle:Vector3=boot.position
					ankle.z*=direction
					var angles:Vector2=boot.get_instance_shader_parameter(&"foot_angles")
					var gap:=sole_gap(sole,yard.player.position+ankle,angles,direction)
					check(absf(gap)<.002,"both soles settle after stopping")
		elif walk:
			var pace:=1.4 if gait else 5.5
			var measured:float=full.front().feet.distance_to(full.back().feet)*60./(full.size()-1)
			check(full.size()==(60 if gait else 53) and absf(measured-pace)<.01,"normal walking pace")
			print("WALK metres_per_second=",measured)
		else:check(full[14].stance.x>.99 and full.back().stance.x<.01,"complete crouch")
		if gait:
			if walk or stair:check_gait(full,action)
			else:check_squat(full)
		# Retain a centred four-step section for slower inspection.
		var first:=maxi(0,full.size()/2-30)
		clips[action]=full if gait else full.slice(first,first+60)
	print("PLANT_PATH prior=",prior," scale=",scale," ticks=",ticks," cycles=",cycles," elapsed_us=",micros)
	yard.free()
	return clips

func check_squat(clip:Array) -> void:
	var deepest:=0.
	var clearance:=INF
	for frame in clip:
		deepest=maxf(deepest,rad_to_deg(frame.bend))
		if frame.stance.x<.999:continue
		var pose:Dictionary=frame.pose
		clearance=minf(clearance,pose.Pelvis.origin.y-maxf(pose.ShinL.origin.y,pose.ShinR.origin.y))
		check(absf(pose.Head.origin.y-1.)<.012,"crouch still meets the 1 m eye line")
		check(absf(pose.BootL.origin.z-pose.BootR.origin.z)<.005,"level crouch stance")
		check(pose.BootR.origin.x-pose.BootL.origin.x>.28,"space for both knees")
	print("SQUAT peak_deg=",deepest," hip_above_knees_mm=",clearance*1000.)
	check(deepest<120. and clearance>.015,"fold through the hip without trapping the thigh")

func check_gait(clip:Array,action:int) -> void:
	var min_yaw:=INF
	var max_yaw:=-INF
	var lean:=0.
	var anti_phase:=0
	var separated:=0
	var transfers:=0
	var offset:=0.
	var previous:=-INF
	var advances:=true
	for frame in clip:
		var chest:Basis=frame.pose.Torso.basis
		var yaw:=rad_to_deg(atan2(chest.x.z,chest.x.x))
		min_yaw=minf(min_yaw,yaw)
		max_yaw=maxf(max_yaw,yaw)
		lean+=rad_to_deg(atan2(-chest.y.z,chest.y.y))
		var span:float=frame.pose.UpperArmL.origin.distance_to(frame.pose.UpperArmR.origin)
		check(absf(span-.42)<.001 and chest.is_conformal() and absf(chest.determinant()-1.)<.001,"rigid shoulder span")
		var boots:float=frame.pose.BootL.origin.z-frame.pose.BootR.origin.z
		if action!=3:
			var hip:Vector3=frame.pose.Pelvis.origin
			var forward:float=(frame.feet.z if action==2 else -frame.feet.z)-hip.z
			advances=advances and forward>previous
			previous=forward
			# As the free ankle passes the supporting one, measure the
			# hip along the direction of travel, independently of camera.
			var left:Vector3=frame.pose.BootL.origin
			var right:Vector3=frame.pose.BootR.origin
			if absf(boots)<.045 and absf(left.y-right.y)>.10:
				var support:=left if left.y<right.y else right
				offset=maxf(offset,absf(hip.z-support.z))
				transfers+=1
		var hands:float=frame.pose.HandL.origin.z-frame.pose.HandR.origin.z
		if absf(boots)>.16:
			separated+=1
			if hands*boots<0:anti_phase+=1
	lean/=clip.size()
	print("GAIT action=",action," ticks=",clip.size()," lean=",lean,
		" yaw=",min_yaw,"..",max_yaw," opposing=",anti_phase,"/",separated)
	check(min_yaw< -4. and max_yaw>4. and lean>3.,"gait weight transfer")
	check(separated>0 and anti_phase>=.94*separated,"opposite arm leads")
	if action!=3:
		print("BALANCE crossings=",transfers," max_offset_mm=",offset*1000.," advancing=",advances)
		check(transfers>=12 and offset<.045 and advances,"hips follow the support foot")
		check(clip.size()>=450 and clip.size()<=590,"stair pace")

# A slower trip spends more ticks on the flight. Replay identical positions
# at the same pace to isolate the rig from the motor and tracking camera.
func compare_gait_rigs(model:Node3D,clips:Array) -> void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var stream:=[clips[3],clips[0],clips[2]]
	for revised in [false,false,true,true]:
		model.study_gait=revised
		model.parts.Head.basis=Basis.IDENTITY
		model.stride=1.
		var count:=0
		var memory:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:PackedInt64Array=meter.thread_work()
		for i in stream.size():
			var facing:=-1. if i==2 else 1.
			var velocity:=Vector3.FORWARD*(1.4 if i==0 else (.60 if i==1 else .65))
			model.phase=0.
			model.on_steps=i!=0
			model.foot_y=[0.,0.]
			for sample in stream[i]:
				if model.on_steps:
					model.place_steps(2.-sample.feet.z,sample.feet.y,.1875,.3125,16,facing,false)
				model.pose(1./60.,0.,velocity,true,false,0.,0.)
				model.fit_skin()
				count+=1
		var end:PackedInt64Array=meter.thread_work()
		var retained:=OS.get_static_memory_usage()-memory
		var added:=Performance.get_monitor(Performance.OBJECT_COUNT)-objects
		print("GAIT_RIG revised=",revised," ticks=",count," cycles=",end[0]-start[0],
			" cpu_us=",end[1]-start[1]," retained=",retained," objects=",added)
	model.study_gait=true

func plant_camera(camera:Camera3D,model:Node3D,view:int,action:int) -> void:
	model.rotation.y=deg_to_rad(PLANT_VIEWS[view][1])
	model.position.y=1.35
	var crouch:=action==1
	var centre:Vector3=model.parts.Pelvis.position+Vector3(0,-.027,-.065) if crouch else Vector3(0,.14,-.035)
	centre=model.to_global(centre)
	var high:=(action==0 and view==0) or (action==2 and view==2)
	var tilt:=deg_to_rad(-6. if crouch else (40. if high else (0. if view==1 else 12.)))
	camera.size=.50 if crouch else .88
	camera.look_at_from_position(centre+Vector3(0,3.*tan(tilt),-3.),centre)

func record_knees() -> Array:
	var yard=load(YARD.get_base_dir().path_join("yard.study.tscn")).instantiate()
	yard.study_gait=false
	yard.prefer_terraforest_motor=false
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.character.third=true
	yard.character.hands=false
	yard.character.interpolate_motion=false
	check(not yard.interactive and yard.character.change_model(true),"study survivor on lab motor")
	check(Engine.physics_ticks_per_second==60,"60 Hz knee capture")
	var clips:=[[],[],[]]
	for action in 3:
		await physics_frame
		yard.warp(2)
		var stair:=action==2
		yard.player.reset_at(Vector3(12,0,3.8) if stair else Vector3(9,0,8),0.)
		yard.character.reset_pose()
		for tick in range(-9,100 if stair else (31 if action==1 else 71)):
			await physics_frame
			var moving:=tick>=0 and action!=1
			var low:=action==1 and tick>=4 and tick<19
			yard.advance(1./60.,Vector3.FORWARD if moving else Vector3.ZERO,false,false,low)
			yard.character.present(1.)
			var feet:Vector3=yard.player.position
			if tick<0 or (action==0 and tick<18) or (stair and feet.z>2.42):continue
			var body:Node3D=yard.body
			var pose:={}
			for key in body.parts:pose[key]=body.parts[key].transform
			var bend:=maxf(pose.ThighR.basis.y.angle_to(pose.ShinR.basis.y),pose.ThighL.basis.y.angle_to(pose.ShinL.basis.y))
			clips[action].append({"pose":pose,"feet":feet,"foot_y":body.foot_y.duplicate(),
				"stance":body.arm_state,"bend":bend})
			if stair and feet.z< -3.32:break
		check(not yard.body.local_view and yard.body.human,"third-person source "+KNEE_ACTIONS[action])
		check(yard.player.supported and yard.air_ticks==0,"supported "+KNEE_ACTIONS[action])
		if stair:check(absf(yard.player.position.y-3.)<.02,"reached the landing")
	check(clips[0].size()==53 and clips[1][14].stance.x>.99 and clips[1].back().stance.x<.01,"walk and full crouch")
	yard.free()
	return clips

func apply_knees(model:Node3D,sample:Dictionary) -> void:
	for key in sample.pose:model.parts[key].transform=sample.pose[key]
	model.arm_state=sample.stance
	model.foot_y=sample.foot_y
	model.on_steps=sample.get("on_steps",false)
	model.fit_skin()

func knee_camera(camera:Camera3D,model:Node3D,view:int,action:int) -> void:
	if gait_cost:
		model.rotation.y=deg_to_rad(PLANT_VIEWS[view][1])
		var target:=Vector3(0,.84,0)
		camera.size=2.38
		camera.look_at_from_position(target+Vector3(0,.31,-3.),target)
		return
	if plant_review:
		plant_camera(camera,model,view,action)
		return
	var angle:float=deg_to_rad(KNEE_VIEWS[view][1])
	# Keep the seamless studio sweep behind the actor in all three views.
	model.rotation.y=angle
	var centre:Vector3=.5*(model.parts.ShinL.position+model.parts.ShinR.position)
	centre=model.basis*centre
	centre.y=maxf(.315,centre.y)
	# Clear the studio floor beneath the descending part of the flight.
	model.position.y=1.1 if action==2 else 0.
	if action==2:centre.y+=model.position.y-.13
	var tilt:=deg_to_rad(34. if view==0 and action==2 else (17. if action==1 and view!=2 else 7.))
	camera.size=1.09 if action==2 else .682
	camera.look_at_from_position(centre+Vector3(0,3.*tan(tilt),-3.),centre)

func knee_steps(stage:SubViewport) -> Node3D:
	# A narrow section exposes the near knee. Each tread matches the second
	# flight of station 3 at x=12, starting at z=2 and ending at z=-3.
	var flight:=Node3D.new()
	stage.add_child(flight)
	var nosing:=StandardMaterial3D.new()
	nosing.albedo_color=Color("eac065")
	for i in range(-1,17):
		var step:=MeshInstance3D.new()
		var slab:=BoxMesh.new()
		var landing:=i==-1 or i==16
		var top:=clampf((i+1)*.1875,0.,3.)
		slab.size=Vector3(.74,top+.15,1.5 if landing else .3125)
		var surface:=StandardMaterial3D.new()
		surface.albedo_color=Color("72888f") if i%2==0 else Color("556c78")
		slab.material=surface
		step.mesh=slab
		var z:=2.75 if i==-1 else (-3.75 if i==16 else 2.-(i+.5)*.3125)
		step.position=Vector3(0,top-.5*slab.size.y,z)
		flight.add_child(step)
		if not landing:
			var edge:=MeshInstance3D.new()
			var strip:=BoxMesh.new()
			strip.size=Vector3(.741,.012,.033)
			strip.material=nosing
			edge.mesh=strip
			edge.position=Vector3(0,top-.004,z+.141)
			flight.add_child(edge)
	return flight

func knee_cost(stage:SubViewport,model:Node3D,camera:Camera3D,clips:Array,trial:String) -> void:
	var viewport:=stage.get_viewport_rid()
	stage.size=Vector2i(760,580)
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var stream:=[]
	for clip in clips:
		for i in 12:stream.append(clip[i*(clip.size()-1)/11])
	for sample in stream:
		apply_knees(model,sample)
		check_legs(model)
	for i in 8:await RenderingServer.frame_post_draw
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var start:PackedInt64Array=meter.thread_work()
	for repeat in 100:
		for sample in stream:apply_knees(model,sample)
	var end:PackedInt64Array=meter.thread_work()
	var retained:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for view in 3:
		knee_camera(camera,model,view,0)
		for warmup in 5:await RenderingServer.frame_post_draw
		for i in stream.size():
			apply_knees(model,stream[i])
			knee_camera(camera,model,view,i/12)
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("KNEE_COST ",trial," poses=3600 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1],
		" retained=",retained," objects=",objects," frames=108 cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," peak=",OS.get_static_memory_peak_usage())
	check(gpu>0 and draws>0,"measured knee replay")
	RenderingServer.viewport_set_measure_render_time(viewport,false)

func knee_image(stage:SubViewport,model:Node3D,camera:Camera3D,flight:Node3D,label:Label,
		sample:Dictionary,action:int,view:int,caption:String) -> Image:
	apply_knees(model,sample)
	check_legs(model)
	knee_camera(camera,model,view,action)
	label.text=caption
	flight.visible=action!=1 if plant_review else action==2
	if flight.visible:
		flight.basis=model.basis*Basis(Vector3.UP,PI) if plant_review and action==2 else model.basis
		flight.position=model.position+flight.basis*Vector3(0,-sample.feet.y,-sample.feet.z)
	await RenderingServer.frame_post_draw
	var frame:=stage.get_texture().get_image()
	frame.convert(Image.FORMAT_RGB8)
	return frame

func knee_review(stage:SubViewport,figure:Node3D,camera:Camera3D,receipt:String) -> void:
	plant_review="--plant-review" in OS.get_cmdline_user_args()
	var family:=PLANT_STUDIO if plant_review else KNEE_STUDIO
	var actions:=PLANT_ACTIONS if plant_review else KNEE_ACTIONS
	var views:=PLANT_VIEWS if plant_review else KNEE_VIEWS
	var expected:=PLANT_BEFORE if plant_review else KNEE_BEFORE
	var before:=family.path_join("before.res")
	var folder:=family.path_join(receipt.replace("\\","/").get_file())
	if FileAccess.get_sha256(before)!=expected or not figure._trousers:
		check(false,"matching knee control and articulated study")
		return
	var preview:="--arm-preview" in OS.get_cmdline_user_args()
	var clips:Array
	var original:Array
	if plant_review:
		if not preview:
			for old in [true,true,false,false]:
				await plant_clips(old,1.)
		original=await plant_clips(true,.25)
		clips=await plant_clips(false,.25)
		if original.size()!=3 or clips.size()!=3:
			check(false,"complete contact recordings")
			return
		for action in 3:
			check(original[action].size()==clips[action].size(),"matched sample count")
			for i in clips[action].size():
				check(original[action][i].feet==clips[action][i].feet,"unchanged capsule path")
	else:
		clips=await record_knees()
		original=clips
	if failures:return
	var control:Node3D=figure.get_script().new()
	stage.add_child(control)
	control.construct()
	control.survivor_library=before
	check(control.use_survivor(true) and control._trousers,"load knee control")
	if failures:return
	var prior:Mesh=control.parts.Pelvis.mesh
	var current:Mesh=figure.parts.Pelvis.mesh
	check(prior.surface_get_array_len(0)==current.surface_get_array_len(0),"same trouser topology")
	check(prior.surface_get_material(0).shader.code!=current.surface_get_material(0).shader.code,"distinct bends")
	var models:=[control,figure]
	for model in models:remove_studio_cap(model)
	if "--no-captures" in OS.get_cmdline_user_args():
		# Interleave the recheck with the revised version first, so an
		# increasing GPU load cannot always favour the same version.
		for i in 4:
			var version:=1-i%2
			control.visible=version==0
			figure.visible=version==1
			await knee_cost(stage,models[version],camera,original if version==0 else clips,("before" if version==0 else "after")+str(1+i/2))
		return
	if not preview:
		for version in 2:
			control.visible=version==0
			figure.visible=version==1
			for repeat in 2:
				await knee_cost(stage,models[version],camera,original if version==0 else clips,("before" if version==0 else "after")+str(repeat+1))
	if failures:return
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_absolute(folder)!=OK:
		check(false,"unique knee review output")
		return
	var flight:=knee_steps(stage)
	var label:=arm_label(stage,14)
	var files:={}
	var log:=[]
	var STILL:=Vector2i(744,554) if plant_review else Vector2i(928,700)
	var TILE:=Vector2i(526,390) if plant_review else Vector2i(650,490)
	var jpg_limit:=1 if plant_review else 2
	var movie_limit:=2 if plant_review else 7
	const GAP:=Vector2i(6,6)
	stage.size=STILL
	label.add_theme_font_size_override("font_size",25)
	var pair:=Image.create_empty(3*STILL.x+12,2*STILL.y+6,false,Image.FORMAT_RGB8)
	var sheet:=Image.create_empty(3*STILL.x+12,3*STILL.y+12,false,Image.FORMAT_RGB8)
	for panel in [sheet,pair]:panel.fill(Color("13212b"))
	for action in 3:
		var clip:Array=clips[action]
		# Compare the loaded leg on the flight, clear of the two landings.
		var peak:=clip.size()/2 if action==2 else 0
		for i in clip.size():
			if action==2 and (clip[i].feet.y<.55 or clip[i].feet.y>2.45):continue
			if clip[i].bend>clip[peak].bend:peak=i
		log.append({"action":actions[action],"ticks":clip.size(),"peak":peak,
			"degrees":rad_to_deg(clip[peak].bend),"start":clip.front().feet,"end":clip.back().feet})
		print("KNEE_POSE ",log.back())
		for version in 2:
			control.visible=version==0
			figure.visible=version==1
			var compare:="Before" if version==0 else "Revised"
			var pose:Dictionary=original[action][peak] if version==0 else clip[peak]
			var title:String=actions[action]+"   /   "+compare
			var angle:=0 if plant_review and action==1 else 1
			var image:=await knee_image(stage,models[version],camera,flight,label,pose,action,angle,title)
			pair.blit_rect(image,Rect2i(Vector2i.ZERO,STILL),Vector2i(action,version)*(STILL+GAP))
		for view in 3:
			var title:String=actions[action]+"   /   "+views[view][0]
			var image:=await knee_image(stage,figure,camera,flight,label,clip[peak],action,view,title)
			sheet.blit_rect(image,Rect2i(Vector2i.ZERO,STILL),Vector2i(view,action)*(STILL+GAP))
	arm_save(folder,"compare.jpg",pair.save_jpg_to_buffer(.955),jpg_limit,files)
	arm_save(folder,"angles.jpg",sheet.save_jpg_to_buffer(.95),jpg_limit,files)
	if not preview:
		stage.size=TILE
		label.add_theme_font_size_override("font_size",19)
		var size:=Vector2i(3*TILE.x+12,TILE.y)
		var panel:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
		panel.fill(Color("13212b"))
		for action in 3:
			var clip:Array=clips[action]
			var frames:=[]
			var bytes:=0
			for pose in clip:
				for view in 3:
					var title:String=actions[action]+"   /   "+views[view][0]
					var image:=await knee_image(stage,figure,camera,flight,label,pose,action,view,title)
					panel.blit_rect(image,Rect2i(Vector2i.ZERO,TILE),Vector2i(view*(TILE.x+6),0))
				var frame:=panel.save_webp_to_buffer(true,.84 if plant_review else .89)
				frames.append(frame)
				bytes+=frame.size()+32
			var skip:=1 if bytes<movie_limit*1024*1024-256 else 2
			var body:=walk_header(size)
			for i in range(0,frames.size(),skip):
				walk_frame(body,frames[i],size,i/skip,skip*(1./15. if action==1 else 1./30.))
			log[action]["skip"]=skip
			arm_save(folder,actions[action].to_lower()+".webp",webp_chunk("RIFF",body),movie_limit,files)
	var record:={"run":receipt,"images":files,"before":expected,"study":FileAccess.get_sha256(figure.survivor_library),
		"views":views,"actions":log,"ticks_per_second":60,"walk_scale":.25 if plant_review else 1.,"playback_speed":[.5,.25,.5]}
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	if plant_review and manifest.size()>64*1024:
		check(false,"stair manifest exceeds 64 KiB")
		return
	arm_save(folder,"review.json",manifest,1,{})
	print("KNEE_REVIEW ",folder," files=",files.size())

# Track the actual lab motor at 60 Hz. Hold one pose while rendering all
# three views. The actor remains at the origin of the tracking shot, so
# the stair section moves by the inverse of the captured capsule position.
const MOTION_CELL:=Vector2i(384,608)
const MOTION_NAMES:=["walk","crouch","up","down"]
const MOTION_ORDER:=[3,1,0,2]
var gait_cost:=false

func motion_panel(stage:SubViewport,model:Node3D,camera:Camera3D,flight:Node3D,
		pose:Dictionary,action:int,views:Array) -> Image:
	var stair:=action==0 or action==2
	var panel:=Image.create_empty(3*MOTION_CELL.x+12,MOTION_CELL.y,false,Image.FORMAT_RGB8)
	panel.fill(Color("14232c"))
	model.position=Vector3.UP*(1.15 if stair else 0.)
	model.advance_eyes(1./60.,Vector2.ZERO)
	apply_knees(model,pose)
	check_legs(model)
	flight.visible=stair
	camera.size=2.35 if stair else 2.08
	# The leading foot drops below the moving capsule when stepping down.
	var centre:Vector3=model.position+Vector3.UP*(.66 if action==2 else (.83 if stair else .90))
	for col in views.size():
		model.rotation.y=deg_to_rad(views[col])
		if stair:
			flight.basis=model.basis*Basis(Vector3.UP,PI) if action==2 else model.basis
			flight.position=model.position+flight.basis*Vector3(0,-pose.feet.y,-pose.feet.z)
		var upper:bool=(action==0 and col==0) or (action==2 and col==2)
		var elevation:=18. if upper else (3. if col==1 else 6.)
		camera.look_at_from_position(centre+Vector3(0,3.*tan(deg_to_rad(elevation)),-3.),centre)
		await RenderingServer.frame_post_draw
		var cell:=stage.get_texture().get_image()
		cell.convert(Image.FORMAT_RGB8)
		panel.blit_rect(cell,Rect2i(Vector2i.ZERO,MOTION_CELL),Vector2i(col*(MOTION_CELL.x+6),0))
	return panel

# Use actual tick boundaries even for the last sample of an odd-length
# clip. Compress duplicate poses during the crouch hold into one frame.
func motion_movie(frames:Array,size:Vector2i,stride:int) -> PackedByteArray:
	var body:=walk_header(size)
	var tick:=0
	while tick<frames.size():
		var until:=mini(tick+stride,frames.size())
		while until<frames.size() and frames[until]==frames[tick]:
			until=mini(until+stride,frames.size())
		var ms:=roundi(until*1000./60.)-roundi(tick*1000./60.)
		walk_frame(body,frames[tick],size,0,ms/1000.)
		tick=until
	return webp_chunk("RIFF",body)

func motion_review(stage:SubViewport,model:Node3D,camera:Camera3D,receipt:String) -> void:
	var gait:="--gait-study" in OS.get_cmdline_user_args()
	gait_cost=gait and "--no-captures" in OS.get_cmdline_user_args()
	var single:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--motion-action="):single=arg.trim_prefix("--motion-action=")
	var limit:=(3800 if single.is_empty() else 1320)*1024
	if gait:limit=12*1024*1024
	model.study_gait=gait
	if gait:
		var cloth:=model.parts.Pelvis.material_override as ShaderMaterial
		check(cloth!=null and cloth.get_shader_parameter("fabric")!=null,"study trouser material")
		check(model.use_survivor(false) and model.parts.Pelvis.material_override==null,"remove tailoring on H01")
		check(model.use_survivor(true) and model.parts.Pelvis.material_override==cloth,"restore study trousers")
	stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
	check(Engine.physics_ticks_per_second==60 and model.plant_boots,"60 Hz planted survivor")
	remove_studio_cap(model)
	if gait_cost:
		for trial in 2:
			var poses:=await plant_clips(false,1.,true,gait)
			if failures:return
			stage.size=MOTION_CELL
			stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
			await knee_cost(stage,model,camera,[poses[3],poses[0],poses[2]],"gait"+str(trial+1))
			stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
			if trial==1:
				compare_gait_rigs(model,poses)
				# Compare the two trouser materials on identical hip and
				# knee transforms, including descent, hold and return.
				var pelvis:MeshInstance3D=model.parts.Pelvis
				var fitted:=pelvis.material_override
				var crouch:Array=poses[1]
				var phases:=[crouch.slice(0,20),crouch.slice(20,40),crouch.slice(40)]
				stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
				# Reverse order on the second pair. Replay the original
				# shader as an override too, to separate material binding
				# cost from the change in cloth shape.
				var original:=pelvis.mesh.surface_get_material(0)
				for label in ["baked1","fitted1","fitted2","baked2","override1","fitted3","override2","baked3"]:
					if label.begins_with("override"):pelvis.material_override=original
					elif label.begins_with("fitted"):pelvis.material_override=fitted
					else:pelvis.material_override=null
					await knee_cost(stage,model,camera,phases,label)
				pelvis.material_override=fitted
				stage.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	var clips:=await plant_clips(false,1.,true,gait)
	if failures:return
	stage.size=MOTION_CELL
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	var flight:=knee_steps(stage)
	var size:=Vector2i(3*MOTION_CELL.x+12,MOTION_CELL.y)
	var sheet:=Image.create_empty(4*MOTION_CELL.x+18,3*MOTION_CELL.y+12,false,Image.FORMAT_RGB8)
	sheet.fill(Color("14232c"))
	var output:={}
	var log:=[]
	for col in MOTION_ORDER.size():
		var action:int=MOTION_ORDER[col]
		var clip:Array=clips[action]
		var name:String=MOTION_NAMES[col]
		if not single.is_empty() and name!=single:continue
		var views:=[38,90,-142] if col>=2 else [8,90,-145]
		var frames:=[]
		var small:=[]
		var still:=clip.size()/2
		if col==0:
			for i in clip.size():
				if clip[i].stance.y>clip[still].stance.y:still=i
		if col>=2:
			for i in range(clip.size()/3,clip.size()*2/3):
				if clip[i].bend>clip[still].bend:still=i
		# Render the long flights at 30 Hz. Retain the original tick
		# indices and clock, including an odd final sample, for playback.
		var paired:=gait and col>=2
		if paired:still-=still%2
		for i in clip.size():
			if paired and i%2==1:
				model.advance_eyes(1./60.,Vector2.ZERO)
				frames.append(frames.back())
				small.append(small.back())
				continue
			var panel:=await motion_panel(stage,model,camera,flight,clip[i],action,views)
			if failures:return
			if i==still:
				for row in 3:
					var src:=Rect2i(Vector2i((MOTION_CELL.x+6)*row,0),MOTION_CELL)
					sheet.blit_rect(panel,src,Vector2i(col,row)*(MOTION_CELL+Vector2i(6,6)))
			frames.append(panel.save_webp_to_buffer(true,.86))
			small.append(panel.save_webp_to_buffer(true,.70 if gait else .66))
		output[name]=[frames,small]
		log.append({"action":name,"ticks":clip.size(),"views":views,"still":still,
			"from":clip.front().feet,"to":clip.back().feet})
		print("MOTION ",name," ticks=",clip.size()," views=",views)
	if failures:return
	# Pick the highest temporal resolution that fits the admitted set.
	# Nothing is published until the complete set fits, including metadata.
	var packed:={}
	var stills:=sheet.save_jpg_to_buffer(.93) if single.is_empty() else PackedByteArray()
	var selected:=[]
	var options:=[[1,1,0],[2,1,0],[2,1,1],[2,2,0],[2,2,1],[3,2,1],[3,3,1],[4,4,1]]
	if gait:options=[[1,2,0],[2,2,0],[1,2,1],[2,2,1],[2,4,0],[2,4,1]]
	for option in options:
		var total:=stills.size()
		for i in log.size():
			var name:String=log[i].action
			var stride:int=option[0 if name in ["walk","crouch"] else 1]
			var movie:=motion_movie(output[name][option[2]],size,stride)
			packed[name+".webp"]=movie
			total+=movie.size()
			log[i]["sample_every"]=stride
		if total<=limit-16384:
			selected=option
			break
	check(not log.is_empty() and not selected.is_empty() and not failures,"bounded normal-speed motion")
	if failures:return
	if single.is_empty():packed["angles.jpg"]=stills
	var family:="res://.build/survivor-gait/" if gait else "res://.build/survivor-motion/"
	var folder:=family.path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique motion review directory")
		return
	var files:={}
	# The aggregate check above bounds the full flight and metadata.
	for file in packed:arm_save(folder,file,packed[file],12 if gait else 4,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(model.survivor_library),
		"actions":log,"ticks_per_second":60,"playback_speed":1.,"cap":false}
	if gait:
		record["walk_m_s"]=model.WALK_PACE
		record["stride_m"]=model.STRIDE_LENGTH
		record["trousers_sha256"]=FileAccess.get_sha256(model.STUDY_TROUSERS)
	else:record["walk_scale"]=1.
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=16384,"motion manifest limit")
	if not failures:arm_save(folder,"review.json",manifest,1,{})
	print("MOTION_REVIEW ",folder," files=",files.size()," encoding=",selected)
	if gait and not failures:compare_gait_rigs(model,clips)

func anatomy_pose(model:Node3D,rest:bool,control:bool) -> void:
	if not control:
		model.set_stance(1. if rest else 0.)
		model.force_update_all_bone_transforms()
	elif rest:
		model.pose(0.,0.,Vector3.ZERO,true,false,0.,0.)
		model.fit_skin()
	else:model.t_pose()

func anatomy_cost(stage:SubViewport,model:Node3D,control:bool) -> void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	stage.size=Vector2i(640,640)
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for i in 12:
		anatomy_pose(model,i%2==1,control)
		await RenderingServer.frame_post_draw
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var start:PackedInt64Array=meter.thread_work()
	for i in 600:anatomy_pose(model,i%2==1,control)
	var end:PackedInt64Array=meter.thread_work()
	var retained:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for i in 48:
		anatomy_pose(model,i%2==1,control)
		model.rotation.y=deg_to_rad(float((i/2)%4)*45.)
		await RenderingServer.frame_post_draw
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	model.rotation.y=0.
	print("ANATOMY_COST control=",control," poses=600 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1],
		" retained=",retained," objects=",objects," frames=48 cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," peak=",OS.get_static_memory_peak_usage())
	check(gpu>0 and draws>0,"measured anatomy review")
	RenderingServer.viewport_set_measure_render_time(viewport,false)

func anatomy_yard() -> void:
	var yard=load(YARD.get_base_dir().path_join("yard.study.tscn")).instantiate()
	root.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	await physics_frame
	yard.warp(0)
	check(yard.survivor_study and yard.study_gait and not yard.interactive,"isolated study yard")
	check(yard.character.change_model(true),"mount earlier human in the yard")
	yard._show_survivor()
	var player=yard.body
	var witness=yard.course.witness
	var camera=yard.view
	yard.command(KEY_K)
	check(yard.anatomy!=null and yard.anatomy.visible and not yard.course.survivor_datum.visible,"display anatomy beside H01")
	if yard.anatomy!=null:
		check(yard.anatomy.joint_position("Hand_R").y<.96,"relaxed yard reference")
		yard.command(KEY_K)
		check(absf(yard.anatomy.joint_position("Hand_R").y-1.45)<.001,"T-pose yard reference")
		yard.command(KEY_K)
		check(not yard.anatomy.visible and yard.course.survivor_datum.visible,"restore earlier human")
		check(yard.body==player and yard.body.human and yard.course.witness==witness and yard.view==camera,"reference leaves player and H01 intact")
	yard.free()

func anatomy_skin(rig:Skeleton3D) -> void:
	var mesh:ArrayMesh=rig.geometry
	var totals:={}
	for i in mesh.get_surface_count():
		var data:=mesh.surface_get_arrays(i)
		var vertices:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var bones:PackedInt32Array=data[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var valid:=true
		for v in vertices.size():
			var total:=0.
			for j in 4:
				var slot:=4*v+j
				total+=weights[slot]
				if weights[slot]<=0.:continue
				var name:=rig.get_bone_name(bones[slot])
				if name.begins_with("Thumb3"):
					totals[name]=totals.get(name,Vector3.ZERO)+Vector3(absf(vertices[v].x),vertices[v].z,1.)*weights[slot]
			valid=valid and vertices[v].is_finite() and absf(total-1.)<.0001
		check(valid,"normalized skin "+mesh.surface_get_name(i))
	for side in ["_L","_R"]:
		var tip:Vector3=totals.get("Thumb3"+side,Vector3.ZERO)
		check(tip.z>1. and tip.y/tip.z<-.05,"forward thumb "+side)
	for id in range(1,rig.get_bone_count()):
		var bind:Transform3D=rig.body.skin.get_bind_pose(id)
		check((rig.get_bone_global_rest(id)*bind).is_equal_approx(Transform3D.IDENTITY),"inverse bind "+str(id))

# Measure the actual weighted surfaces in character space, independent
# of the output resolution and the camera chosen for the contact sheets.
func anatomy_fit(rig:Skeleton3D,rest:bool) -> void:
	var bones:Array[Transform3D]=[]
	for id in rig.get_bone_count():
		bones.append(rig.get_bone_global_pose(id)*rig.body.skin.get_bind_pose(id))
	var mesh:ArrayMesh=rig.geometry
	for index in mesh.get_surface_count():
		var part:=mesh.surface_get_name(index)
		var sleeve:=part.begins_with("UpperArm")
		if not sleeve and not part.begins_with("Hand"):continue
		var data:=mesh.surface_get_arrays(index)
		var positions:PackedVector3Array=data[Mesh.ARRAY_VERTEX]
		var ids:PackedInt32Array=data[Mesh.ARRAY_BONES]
		var weights:PackedFloat32Array=data[Mesh.ARRAY_WEIGHTS]
		var ridge:=0.
		var outside:=0.
		var width:=0.
		var tips:={}
		var hand:=Transform3D.IDENTITY
		if not sleeve:
			var side:=part.get_slice("_",0).right(1)
			hand=rig.get_bone_global_pose(rig.joints["Hand_"+side]).affine_inverse()
		for i in positions.size():
			if not sleeve and absf(data[Mesh.ARRAY_CUSTOM0][4*i+3]-1.)>.0001:continue
			var point:=Vector3.ZERO
			for j in 4:
				var k:=4*i+j
				point+=(bones[ids[k]]*positions[i])*weights[k]
			if sleeve:
				var x:=absf(point.x)
				if x>.132 and x<.163:ridge=maxf(ridge,point.y)
				if x>.236 and x<.277:outside=maxf(outside,point.y)
				if point.y>1.382:width=maxf(width,x)
			else:
				var digit:=rig.get_bone_name(ids[4*i+1]).get_slice("3",0)
				tips[digit]=hand*point
		if sleeve:
			print("FIT ",part," relaxed=",rest," outer_mm=" if rest else " slope_mm=",roundi((width if rest else ridge-outside)*1000.))
			if rest:check(width>.25 and width<.278,"relaxed shoulder width "+part)
			else:check(ridge-outside>.014 and ridge-outside<.038,"sleeve slope "+part)
		else:
			check(tips.size()==4,"four fingertip poles "+part)
			if tips.size()!=4:continue
			var span:float=tips.Little.z-tips.Index.z
			print("FIT ",part," relaxed=",rest," tip_span_mm=",roundi(span*1000.))
			if rest:
				check(span>.045 and span<.059 and tips.Little.y<tips.Index.y,"resting cascade "+part)
			else:
				check(span>.062 and absf(tips.Middle.x)>absf(tips.Index.x) and absf(tips.Ring.x)>absf(tips.Little.x),"finger arch "+part)

func anatomy_review(stage:SubViewport,figure:Node3D,camera:Camera3D,receipt:String) -> void:
	remove_studio_cap(figure)
	figure.study_gait=true
	if "--control-only" in OS.get_cmdline_user_args():
		for i in 2:await anatomy_cost(stage,figure,true)
		return
	var packed:=load(YARD.get_base_dir().path_join("anatomy/studio.tscn")) as PackedScene
	if packed==null:
		check(false,"anatomy studio loads")
		return
	var before:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	var studio=packed.instantiate()
	stage.add_child(studio)
	check(studio.get("ready_to_fit")==true,"anatomy rig constructed")
	if failures:return
	var rig:Skeleton3D=studio.model
	print("ANATOMY bones=",rig.get_bone_count()," vertices=",rig.vertex_count," blended=",rig.blended_count,
		" surfaces=",rig.geometry.get_surface_count()," build_us=",Time.get_ticks_usec()-start," bytes=",OS.get_static_memory_usage()-before)
	check(rig.body.skin.get_bind_count()==rig.get_bone_count() and rig.get_bone_count()==57,"full hierarchy and inverse binds")
	check(rig.blended_count>1500 and rig.geometry.get_surface_count()==11,"skinned torso, bare head, arms and legs")
	for i in range(1,rig.get_bone_count()):
		check(rig.influences[i]>0,"weighted joint "+rig.get_bone_name(i))
	anatomy_skin(rig)
	for side in ["L","R"]:
		var hand_mesh:ArrayMesh=studio.hand_mesh(side)
		check(hand_mesh.get_surface_count()==1 and hand_mesh.surface_get_array_len(0)>2000,"isolate hand "+side)
	if failures:return
	for t in [0.,.5,1.]:
		rig.set_stance(t)
		rig.force_update_all_bone_transforms()
		if t!=.5:anatomy_fit(rig,t==1.)
		for suffix in ["_L","_R"]:
			var top:Vector3=rig.joint_position("UpperArm"+suffix)
			var elbow:Vector3=rig.joint_position("Forearm"+suffix)
			var wrist:Vector3=rig.joint_position("Hand"+suffix)
			check(absf(top.distance_to(elbow)-.3)<.0001 and absf(elbow.distance_to(wrist)-.26)<.0001,"arm span")
			if t==0.:check(absf(wrist.y-1.45)<.0001,"level T")
			if t==1.:
				var hand:Vector3=rig.get_bone_global_pose(rig.joints["Hand"+suffix]).basis.x
				check(absf(wrist.x)>.216 and absf(wrist.x)<.34 and wrist.y<.96,"relaxed arm beside hip")
				check(absf(hand.dot((wrist-elbow).normalized()))>.97,"wrist follows forearm")
	var fixed:Vector3=rig.joint_position("Middle3_L")
	var extended:Vector3=rig.joint_position("Index3_R")
	rig.set_bone_pose_rotation(rig.joints.Index1_R,Quaternion(Vector3.BACK,-1.2))
	rig.force_update_all_bone_transforms()
	check(extended.distance_to(rig.joint_position("Index3_R"))>.03 and fixed.is_equal_approx(rig.joint_position("Middle3_L")),"independent digits")
	rig.set_stance(1.,1.)
	rig.force_update_all_bone_transforms()
	check(fixed.distance_to(rig.joint_position("Middle3_L"))>.045,"curl the hand")
	rig.set_stance(1.)
	rig.force_update_all_bone_transforms()
	check(fixed.is_equal_approx(rig.joint_position("Middle3_L")),"restore the resting hand")
	if failures:return
	var proof:="--proof" in OS.get_cmdline_user_args()
	var details:="--anatomy-details" in OS.get_cmdline_user_args()
	if details:
		figure.visible=false
		for trial in 2:await anatomy_cost(stage,rig,false)
	elif not proof:
		for trial in 2:
			for baseline in [true,false]:
				figure.visible=baseline
				studio.visible=not baseline
				await anatomy_cost(stage,figure if baseline else rig,baseline)
	figure.visible=false
	studio.visible=true
	var files:={}
	var media:={}
	var size:=0
	var limit:=1048576 if proof else 3145728
	var sets:=[
		["t-pose",0,Vector2i(1170,1080),2,[0.,36.,90.,180.],[0.]],
		["standing",0,Vector2i(580,1160),4,[0.,40.,90.,180.],[1.]],
		["sleeves",1,Vector2i(1160,510),2,[0.,180.],[0.]],
		["arms",1,Vector2i(560,1140),4,[15.,66.,110.,154.],[1.]],
		["hands",2,Vector2i(554,840),4,[0.,-58.,74.,180.],[0.,1.]]]
	if details:
		limit=(240 if proof else 1280)*1024
		sets=[
			["shoulders",3,Vector2i(804,660),4,[0.,34.,149.,180.],[0.,1.]],
			["hands",2,Vector2i(636,872),4,[0.,-51.,68.,169.],[0.,1.]]]
	studio.label.visible=true
	for spec in sets:
		var cell:Vector2i=spec[2]
		if proof:cell=Vector2i(cell*.44) if details else cell/2
		var columns:int=spec[3]
		var rows:int=spec[4].size()*spec[5].size()/columns
		var sheet:=Image.create_empty(columns*(cell.x+6)-6,rows*(cell.y+6)-6,false,Image.FORMAT_RGB8)
		sheet.fill(Color("101d26"))
		stage.size=cell
		studio.label.add_theme_font_size_override("font_size",13 if proof else 20)
		studio.label.position=Vector2(9,8) if proof else Vector2(18,16)
		var index:=0
		for pose in spec[5]:
			for angle in spec[4]:
				var left:bool=spec[1]>0 and index%columns>=columns/2
				studio.frame(camera,spec[1],pose,angle,0.,left)
				if spec[0]=="sleeves":camera.size=.47
				var title:="T-pose" if pose==0. else "Relaxed"
				if spec[1]>0:title+="   L" if left else "   R"
				if spec[1]==3:
					if angle==0. or angle==180.:
						studio.frame(camera,0,pose,angle)
						camera.size=.586
						var centre:=Vector3(0,1.394,0)
						camera.look_at_from_position(centre+Vector3(0,.15,-3.),centre)
						title="T-pose" if pose==0. else "Relaxed"
					else:
						var target:=Vector3(0,.91,0)
						camera.look_at_from_position(target+Vector3(0,1.68 if angle==34. else .71,-3.),target)
				studio.label.text="%s   /   %d°"%[title,angle]
				for wait in 2:await RenderingServer.frame_post_draw
				var image:=stage.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image,Rect2i(Vector2i.ZERO,cell),Vector2i(index%columns,index/columns)*(cell+Vector2i(6,6)))
				index+=1
		var buffer:=sheet.save_jpg_to_buffer((.81 if proof else .94) if details else (.87 if proof else .95))
		if details:
			for quality in ([.75,.65,.55] if proof else [.91,.88,.84]):
				if buffer.size()<=(limit-4096)/2:break
				buffer=sheet.save_jpg_to_buffer(quality)
		size+=buffer.size()
		media[spec[0]+".jpg"]=buffer
	print("ANATOMY media_bytes=",size," proof=",proof)
	check(size<limit-4096,"anatomy media allowance")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique anatomy review directory")
		return
	for file in media:arm_save(folder,file,media[file],3,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(rig.LIBRARY),
		"rig":FileAccess.get_sha256(rig.get_script().resource_path),"bones":rig.get_bone_count(),"cap":false,"proof":proof,"details":details}
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"anatomy manifest limit")
	if not failures:arm_save(folder,"review.json",manifest,1,{})
	print("ANATOMY_REVIEW ",folder," files=",files.size())
	studio.open_studio()
	studio.select_view(KEY_4)
	check(rig.body.mesh==rig.geometry and studio.camera.size>=.407 and studio.camera.size<.7,"studio shoulder close-up")
	for key in [KEY_3,KEY_T,KEY_L,KEY_LEFT,KEY_UP,KEY_SPACE]:
		studio.select_view(key)
	var span:float=studio.camera.size*minf(1.,float(stage.size.x)/stage.size.y)
	check(rig.body.mesh==studio.hand_mesh("L") and absf(span-.282*1.12)<.001,"studio isolated left hand")
	for key in [KEY_SPACE,KEY_2,KEY_R,KEY_1]:
		studio.select_view(key)
	check(rig.body.mesh==rig.geometry and studio.camera.size>=1.99,"studio relaxed body")
	await anatomy_yard()

func mannequin_photo() -> void:
	var args:=OS.get_cmdline_user_args()
	var folder:=""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	if folder.is_empty() or "--isolated-render" not in args or "--yard-review" not in args:
		check(false,"T-pose needs the isolated yard review runner")
		return
	var stage:=SubViewport.new()
	stage.size=Vector2i(2048,2048)
	stage.own_world_3d=true
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var figure:Node3D=load(YARD.get_base_dir().path_join("mannequin.gd")).new()
	stage.add_child(figure)
	figure.construct()
	var human:bool="--survivor" in args
	if "--study-survivor" in args:figure.survivor_library=figure.STUDY
	if human:check(figure.use_survivor(true),"studio survivor")
	figure.t_pose()
	if human:check_bends(figure)
	var joints:Dictionary=figure.anchors
	for tag in ["L","R"]:
		var shoulder:Vector3=joints["Shoulder"+tag]
		var elbow:Vector3=joints["Elbow"+tag]
		var wrist:Vector3=joints["Wrist"+tag]
		check(shoulder.y==elbow.y and elbow.y==wrist.y and shoulder.z==wrist.z,"horizontal arm "+tag)
		check(is_equal_approx(shoulder.distance_to(elbow),.30) and is_equal_approx(elbow.distance_to(wrist),.26),"arm lengths "+tag)
	backdrop(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=2.16
	camera.look_at_from_position(Vector3(0,1.09,-4),Vector3(0,.90,0))
	if human and "--hand-detail" in args:
		stage.size=Vector2i(1280,1280)
		camera.size=.294
		var centre:Vector3=joints.WristR+Vector3.RIGHT*.058
		camera.look_at_from_position(centre+Vector3(0,1,-.23),centre,Vector3.RIGHT)
	var environment:=Environment.new()
	environment.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color=Color("d4e5fc")
	environment.ambient_light_energy=.31
	environment.ssao_enabled=true
	environment.ssao_radius=.15
	environment.ssao_intensity=2.2
	environment.ssao_light_affect=.55
	camera.environment=environment
	studio_light(stage,Vector3(3,5,-4),Color("fff3dc"),.88,true)
	studio_light(stage,Vector3(-3,1,-2),Color("c4dfff"),.21)
	studio_light(stage,Vector3(-2,2,4),Color("c7ecff"),.82)
	if human and "--anatomy-review" in args:
		check("--study-survivor" in args,"anatomy requires the local study")
		if not failures:await anatomy_review(stage,figure,camera,folder)
		stage.free()
		return
	if human and "--motion-review" in args:
		check("--study-survivor" in args,"motion requires the local survivor study")
		if not failures:await motion_review(stage,figure,camera,folder)
		stage.free()
		return
	if human and "--knee-review" in args:
		check("--study-survivor" in args,"knees require local survivor study")
		if not failures:await knee_review(stage,figure,camera,folder)
		stage.free()
		return
	if human and "--arm-review" in args:
		check("--study-survivor" in args,"arm study needs the local candidate")
		if not failures:
			if "--no-captures" in args:await arm_cost(stage,figure,camera)
			elif "--lower-body" in args:await whole_survivor(stage,figure,camera,folder,true)
			elif "--whole-survivor" in args:await whole_survivor(stage,figure,camera,folder)
			else:await arm_review(stage,figure,camera,folder)
		stage.free()
		return
	var image:Image
	if human and "--eye-motion" in args:
		await eye_movie(stage,figure,camera,folder)
		stage.free()
		return
	elif human and "--eyes" in args:
		image=await eye_sheet(stage,figure,camera)
	elif human and "--head" in args:
		image=await head_sheet(stage,figure,camera,"--face" in args)
	elif human and "--torso" in args:
		image=await torso_sheet(stage,figure,camera,"--rear" in args)
	else:
		for i in 12:await RenderingServer.frame_post_draw
		image=stage.get_texture().get_image()
	var data:=image.save_jpg_to_buffer(.82 if "--lid-detail" in args else (.93 if "--eyes" in args else .96))
	if data.size()>512*1024 and ("--torso" in args or "--head" in args):
		data=image.save_jpg_to_buffer(.91)
	var vertices:=0
	var faces:=0
	if human:
		for key in ["EyeL","EyeR"]:
			var globe:Mesh=figure.parts.Head.get_node(key).mesh
			vertices+=globe.surface_get_array_len(0)
			faces+=globe.surface_get_array_index_len(0)/3
	for node:MeshInstance3D in figure.parts.values():
		if not node.mesh:continue
		for surface in node.mesh.get_surface_count():
			vertices+=node.mesh.surface_get_array_len(surface)
			faces+=node.mesh.surface_get_array_index_len(surface)/3
	print("SURVIVOR_T_POSE " if human else "H01_T_POSE ",image.get_size()," vertices=",vertices," triangles=",faces," bytes=",data.size())
	if data.is_empty() or data.size()>512*1024:
		check(false,"bounded T-pose photo")
	elif "--no-captures" not in args:
		var file:=FileAccess.open(folder.path_join("survivor-t-pose.jpg" if human else "h01-t-pose.jpg"),FileAccess.WRITE)
		check(file!=null and file.store_buffer(data),"save T-pose photo")
	stage.free()

func bake_survivor() -> void:
	var study:="--study-survivor" in OS.get_cmdline_user_args()
	var destination:=SURVIVOR_LIBRARY
	if study:
		destination=preload("res://addons/addon_character_calibration/mannequin.gd").STUDY
		if DirAccess.make_dir_recursive_absolute(destination.get_base_dir())!=OK:
			check(false,"create survivor study directory")
			return
	var digest:=FileAccess.get_sha256(SURVIVOR_SOURCE)
	var source:=SURVIVOR_SOURCE.get_base_dir().path_join("joint.gdshader")
	var neck_source:=SURVIVOR_SOURCE.get_base_dir().path_join("neck.gdshader")
	var face_hash:=FileAccess.get_sha256(SURVIVOR_SOURCE.get_base_dir().path_join("face.png"))
	var detail_hash:=FileAccess.get_sha256(SURVIVOR_SOURCE.get_base_dir().path_join("detail.png"))
	var eye_source:=SURVIVOR_SOURCE.get_base_dir().path_join("eye.gdshader")
	var lower_source:=SURVIVOR_SOURCE.get_base_dir().path_join("lower.gdshader")
	var lower_hash:=FileAccess.get_sha256(lower_source)
	var eye_hash:=FileAccess.get_sha256(eye_source)
	var shader_hash:=FileAccess.get_sha256(source)
	var neck_hash:=FileAccess.get_sha256(neck_source)
	if (digest.is_empty() or shader_hash.is_empty() or neck_hash.is_empty() or face_hash.is_empty()
			or eye_hash.is_empty() or detail_hash.is_empty() or lower_hash.is_empty()):
		check(false,"missing source GLB, portrait or shader")
		return
	var refresh:="--refresh-neck" in OS.get_cmdline_user_args()
	var knees:="--refresh-knees" in OS.get_cmdline_user_args()
	if knees:
		# PortableCompressedTexture2D drops the encoded source buffer on
		# load. Reimport the matching GLB to retain every embedded image.
		var before:=KNEE_STUDIO.path_join("before.res")
		if not study or refresh or FileAccess.get_sha256(before)!=KNEE_BEFORE:
			check(false,"knee refresh requires the verified study control")
			return
		var control:MeshLibrary=load(before)
		check(control.get_meta("source_sha256","")==digest and control.get_meta("shader_sha256","")==shader_hash
				and control.get_meta("neck_sha256","")==neck_hash and control.get_meta("eye_sha256","")==eye_hash
				and control.get_meta("face_sha256","")==face_hash and control.get_meta("detail_sha256","")==detail_hash
				and control.get_meta("fitted_trousers",false),"only the leg shader may change")
		if failures:return
	var matched:=false
	if not knees and ResourceLoader.exists(destination):
		var current:MeshLibrary=load(destination)
		if (current.get_meta("source_sha256","")==digest and current.get_meta("shader_sha256","")==shader_hash
				and current.get_meta("face_sha256","")==face_hash
				and current.get_meta("lower_sha256","")==lower_hash and current.get_meta("fitted_trousers",false)
				and current.get_meta("eye_sha256","")==eye_hash and current.get_meta("detail_sha256","")==detail_hash
				and current.get_meta("exact_head",false)):
			if current.get_meta("neck_sha256","")==neck_hash and current.get_meta("relaxed_hands",false):
				print("SURVIVOR_BAKE unchanged ",digest)
				return
			if refresh:
				var path:=FileAccess.open(destination,FileAccess.READ)
				check(path.get_length()<=21*262144,"existing survivor fits shader refresh")
				path.close()
				var code:=FileAccess.get_file_as_string(neck_source)
				check(code.to_utf8_buffer().size()<=32768,"neck shader size")
				matched=true
	if refresh and (not matched or failures):
		check(false,"shader refresh requires an existing matching survivor bake")
		return
	var doc:=GLTFDocument.new()
	var state:=GLTFState.new()
	if doc.append_from_file(SURVIVOR_SOURCE,state)!=OK:
		check(false,"load GLB")
		return
	var library:=MeshLibrary.new()
	var meshes:=state.get_meshes()
	var prepared:Dictionary={}
	var shader:=Shader.new()
	shader.code=FileAccess.get_file_as_string(source)
	var bends:Dictionary={}
	var head:ArrayMesh
	var cap:ArrayMesh
	var eye_material:=ShaderMaterial.new()
	eye_material.shader=Shader.new()
	eye_material.shader.code=FileAccess.get_file_as_string(eye_source)
	var lower_shader:=Shader.new()
	lower_shader.code=FileAccess.get_file_as_string(lower_source)
	check(meshes.size()==13,"survivor part count")
	for i in meshes.size():
		var label:String=meshes[i].original_name
		var raw:ImporterMesh=meshes[i].mesh
		var mesh:ArrayMesh
		if label in ["Head","EyeL","EyeR"]:
			# The default import quantizes each chart relative to its own
			# bounding box. Keep identical seam positions bit-for-bit.
			mesh=ArrayMesh.new()
			for surface in raw.get_surface_count():
				var arrays:=raw.get_surface_arrays(surface)
				mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
				mesh.surface_set_material(surface,raw.get_surface_material(surface))
		else:
			mesh=raw.get_mesh()
		check(not label.is_empty() and library.find_item_by_name(label)<0,"unique joint "+label)
		if label in ["EyeL","EyeR"]:
			check(mesh.get_surface_count()==1 and mesh.surface_get_array_len(0)>400,"complete globe "+label)
			for point:Vector3 in mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
				check(absf(point.length()-.014)<.00001,"eye radius")
			mesh.surface_set_material(0,eye_material)
			library.create_item(i)
			library.set_item_name(i,label)
			library.set_item_mesh(i,mesh)
			continue
		for surface in mesh.get_surface_count():
			var source_material:StandardMaterial3D=mesh.surface_get_material(surface)
			if prepared.has(source_material):continue
			# ImporterMesh.get_mesh() bypasses the GLTF scene material pass.
			source_material.vertex_color_use_as_albedo=true
			source_material.vertex_color_is_srgb=false
			var detail:=source_material.resource_name=="SurvivorDetail"
			var face:=source_material.resource_name=="SurvivorFace"
			var pixels:=source_material.albedo_texture.get_image()
			if face:
				check(label=="Head" and surface==0 and pixels.get_size()==Vector2i(1254,1254),"dedicated face texture")
			pixels.generate_mipmaps()
			var texture:=PortableCompressedTexture2D.new()
			texture.keep_compressed_buffer=true
			var mode:=PortableCompressedTexture2D.COMPRESSION_MODE_LOSSY if detail or face else PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS
			texture.create_from_image(pixels,mode,false,.94)
			source_material.albedo_texture=texture
			prepared[source_material]=source_material.resource_name
		if label=="Cap":
			cap=mesh
			continue
		if label in ["Pelvis","BootL","BootR"]:
			var cloth:StandardMaterial3D=mesh.surface_get_material(0)
			var lower:=ShaderMaterial.new()
			lower.shader=lower_shader
			lower.set_shader_parameter("boot",label!="Pelvis")
			lower.set_shader_parameter("fabric",cloth.albedo_texture)
			lower.set_shader_parameter("roughness",cloth.roughness)
			mesh.surface_set_material(0,lower)
			mesh.custom_aabb=mesh.get_aabb().grow(.48 if label=="Pelvis" else .06)
		if label=="Torso":
			var fabric:StandardMaterial3D=mesh.surface_get_material(0)
			var wear:=ShaderMaterial.new()
			wear.shader=shader
			wear.set_shader_parameter("workwear",true)
			wear.set_shader_parameter("cloth_or_skin",fabric.albedo_texture)
			wear.set_shader_parameter("roughness",fabric.roughness)
			mesh.surface_set_material(0,wear)
		if label=="Head":
			head=mesh
			eye_material.set_shader_parameter("portrait",mesh.surface_get_material(0).albedo_texture)
			var detail:StandardMaterial3D=mesh.surface_get_material(1)
			var skin_shader:=Shader.new()
			skin_shader.code=FileAccess.get_file_as_string(neck_source)
			for surface in mesh.get_surface_count():
				var skin:StandardMaterial3D=mesh.surface_get_material(surface)
				var neck:=ShaderMaterial.new()
				neck.shader=skin_shader
				neck.set_shader_parameter("skin",skin.albedo_texture)
				neck.set_shader_parameter("atlas",detail.albedo_texture)
				neck.set_shader_parameter("roughness",skin.roughness)
				check(mesh.surface_get_format(surface)&Mesh.ARRAY_FORMAT_TEX_UV2!=0,"neck and complexion weights")
				mesh.surface_set_material(surface,neck)
			mesh.custom_aabb=mesh.get_aabb().grow(.22)
		var wrist:=label.begins_with("Hand") or label=="GripR"
		if wrist or label.begins_with("UpperArm"):
			var material:StandardMaterial3D=mesh.surface_get_material(0)
			if not bends.has(wrist):
				var blend:=ShaderMaterial.new()
				blend.shader=shader
				blend.set_shader_parameter("cloth_or_skin",material.albedo_texture)
				blend.set_shader_parameter("roughness",material.roughness)
				var shoulder:=Vector2(-.063,.093)
				blend.set_shader_parameter("bend_region",Vector2(-.047,.024) if wrist else shoulder)
				blend.set_shader_parameter("sleeve",not wrist)
				bends[wrist]=blend
			mesh.surface_set_material(0,bends[wrist])
			# The proximal end can leave the imported bind-pose bounds.
			var radius:=.34 if wrist else .17
			mesh.custom_aabb=mesh.get_aabb().merge(AABB(-Vector3.ONE*radius,Vector3.ONE*radius*2.0))
		library.create_item(i)
		library.set_item_name(i,label)
		library.set_item_mesh(i,mesh)
	check(prepared.size()==7 and prepared.values().has("SurvivorFace") and prepared.values().has("SurvivorDetail")
			and prepared.values().has("TrouserTwill") and prepared.values().has("BootLeather")
			and prepared.values().has("SleevePlaid") and library.find_item_by_name("GripR")>=0,"seven textures and right hand")
	check(head!=null and cap!=null and cap.get_surface_count()==1 and head.get_surface_count()==2,"head and removable cap")
	if failures:return
	# The cap shares the eye pivot and visibility rules in the game. Keep
	# its indices separate so studio views can omit it without editing the model.
	head.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,cap.surface_get_arrays(0))
	head.surface_set_material(2,cap.surface_get_material(0))
	head.surface_set_name(2,"Cap")
	check_head_seam(head)
	if failures:return
	library.set_meta("exact_head",true)
	library.set_meta("tailored_arms",true)
	library.set_meta("relaxed_hands",true)
	library.set_meta("fitted_trousers",true)
	library.set_meta("plant_boots",true)
	library.set_meta("lower_sha256",lower_hash)
	library.set_meta("source_sha256",digest)
	library.set_meta("face_sha256",face_hash)
	library.set_meta("detail_sha256",detail_hash)
	library.set_meta("eye_sha256",eye_hash)
	library.set_meta("shader_sha256",shader_hash)
	library.set_meta("neck_sha256",neck_hash)
	check(ResourceSaver.save(library,destination,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)==OK,"save mesh library")
	print("SURVIVOR_BAKE ",meshes.size()," parts ",digest)

func run() -> void:
	if not ResourceLoader.exists(YARD):
		print("SKIP H01 calibration lab absent")
		quit()
		return
	if "--bake-survivor" in OS.get_cmdline_user_args():
		bake_survivor()
		print("CALIBRATION failures=", failures)
		quit(1 if failures else 0)
		return
	if "--t-pose" in OS.get_cmdline_user_args():
		await mannequin_photo()
		print("CALIBRATION failures=", failures)
		quit(1 if failures else 0)
		return
	var study := "--study-survivor" in OS.get_cmdline_user_args()
	var scene := load(YARD.get_base_dir().path_join("yard.study.tscn") if study else YARD) as PackedScene
	for native in [false, true]:
		var yard = scene.instantiate()
		if not yard.has_method("advance"):
			yard.free()
			quit(1)
			return
		yard.prefer_terraforest_motor = native
		check(yard.survivor_study == study, "inherited yard study selection")
		root.add_child(yard)
		if yard.survivor_study:
			check(yard.body.survivor_library==yard.body.STUDY,"local survivor study selected")
		yard.equip()
		for i in 24: await physics_frame
		check(not yard.interactive, "no desktop input")
		check((yard.player.native != null) == native, "requested motor")
		check(yard.body.name == "H01" and yard.body.vertex_count > 0, "articulated reference")
		check(yard.presentation.valid and is_equal_approx(yard.eye_actual, 1.68), "standing eye")
		for side in [-1, 1]:
			var wrist: Vector3 = yard.body.anchors["WristL" if side < 0 else "WristR"]
			var target := Vector3(.18 * side, 1.68 - .226, -.268)
			check(wrist.distance_to(target) < .001, "raised wrist " + str(side))
		if not native and "--survivor" in OS.get_cmdline_user_args():await survivor_review(yard)
		yard.keys[KEY_CTRL] = true
		for i in 12: await physics_frame
		check(yard.player.duck and is_equal_approx(yard.eye_actual, 1.0), "crouched eye")
		var trial:bool=not native and "--abilities" in OS.get_cmdline_user_args()
		var review:bool=not native and not trial and "--yard-review" in OS.get_cmdline_user_args() and "--isolated-render" in OS.get_cmdline_user_args()
		for station in 7:
			if station==6:
				check(not yard.course.has_node("CottageSteps"),"ordinary yard starts without optional geometry")
				if review:await yard_review(yard,2)
			yard.command(KEY_1+station)
			await physics_frame
			await physics_frame
			check(yard.selected == station and yard.view.global_position.is_finite(), "station " + str(station))
		if review:await yard_review(yard,6)
		if not native and ("--world-steps" in OS.get_cmdline_user_args() or "--yard-steps" in OS.get_cmdline_user_args()):
			await cottage_station(yard)
			for smooth in [true,false]:
				yard.soft=smooth
				yard.warp(2)
				for i in 6:await physics_frame
				yard.keys[KEY_W]=true
				for i in 72:await physics_frame
				yard.keys.clear()
				print("H01_YARD smooth=",smooth," end=",yard.player.position)
				check(absf(yard.player.position.y-3.0)<.1 and yard.player.supported,"lab stairs, smooth="+str(smooth))
		if trial:
			await abilities(yard)
			if "--yard-review" in OS.get_cmdline_user_args() and "--isolated-render" in OS.get_cmdline_user_args():
				for station in [7,8,9]:await yard_review(yard,station)
		print("LAB ", yard.player.backend, " vertices=", yard.body.vertex_count, " stations=",10 if trial else 7)
		yard.free()
		await process_frame
	if "--world-steps" in OS.get_cmdline_user_args():await world_steps()
	print("CALIBRATION failures=", failures)
	quit(1 if failures else 0)
