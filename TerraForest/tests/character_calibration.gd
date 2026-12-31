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
	if yard.survivor_study:check_standing_hands(yard.course.survivor_datum)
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
	# Only the study human walks at 1.4 m/s. Keep the original route
	# deadlines for H01 and the installed human. Hang, descent, jump,
	# dive and surfacing use the same time and distance checks for all.
	var slow_walk:bool=yard.study_gait and yard.survivor_study and scene.survivor and yard.body.plant_boots
	yard.keys[KEY_W]=true
	for i in (160 if slow_walk else 72):await physics_frame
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
	for i in (300 if slow_walk else 165):
		await physics_frame
		if actor.position.z>13.65:yard.keys.clear()
	print("H01_DECK ",actor.position)
	check(actor.supported and absf(actor.position.y-3)<.03 and actor.position.z>13.5,"walk onto deck")
	yard.command(KEY_9)
	for tick in 15:await physics_frame
	check(yard.zone()==8,"9 selects swim lane")
	await preview(yard,"pool")
	yard.keys[KEY_W]=true
	for i in (240 if slow_walk else 130):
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
	for i in (215 if slow_walk else 155):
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

func anatomy_cost(stage:SubViewport,model:Node3D,control:bool,suit=null,portrait=null) -> void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	stage.size=Vector2i(640,640)
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for i in 12:
		if suit:suit.walk(i/60.)
		else:anatomy_pose(model,i%2==1,control)
		if portrait:portrait.orient(model)
		await RenderingServer.frame_post_draw
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var memory:=OS.get_static_memory_usage()
	var start:PackedInt64Array=meter.thread_work()
	for i in 600:
		if suit:suit.walk(i/60.)
		else:anatomy_pose(model,i%2==1,control)
		if portrait:portrait.orient(model)
	var end:PackedInt64Array=meter.thread_work()
	var retained:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for i in 48:
		if suit:suit.walk(i/60.)
		else:anatomy_pose(model,i%2==1,control)
		if portrait:portrait.orient(model)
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
		var gusset_drop:=0.
		var panel_samples:=0
		var web_flex:=0.
		var web_samples:=0
		var hand:=Transform3D.IDENTITY
		if not sleeve:
			var side:=part.get_slice("_",0).right(1)
			hand=rig.get_bone_global_pose(rig.joints["Hand_"+side]).affine_inverse()
		for i in positions.size():
			# The shared webs blend palm and both neighbors. The third
			# slot is unused everywhere else on the hand.
			var web:=not sleeve and weights[4*i+2]>.1 and weights[4*i+1]>.1
			if not sleeve and not web and absf(data[Mesh.ARRAY_CUSTOM0][4*i+3]-1.)>.0001:continue
			var point:=Vector3.ZERO
			for j in 4:
				var k:=4*i+j
				point+=(bones[ids[k]]*positions[i])*weights[k]
			if sleeve:
				var x:=absf(point.x)
				if x>.132 and x<.163:ridge=maxf(ridge,point.y)
				if x>.236 and x<.277:outside=maxf(outside,point.y)
				if point.y>1.382:width=maxf(width,x)
				var p:=positions[i].abs()
				if p.x>.194 and p.x<.233 and p.y<1.410 and p.z>.052 and p.z<.078:
					gusset_drop+=p.y-point.y
					panel_samples+=1
			elif web:
				web_flex+=positions[i].y-1.45-(hand*point).y
				web_samples+=1
			else:
				var digit:=rig.get_bone_name(ids[4*i+1]).get_slice("3",0)
				tips[digit]=hand*point
		if sleeve:
			if rest:
				var drop:=gusset_drop/maxi(panel_samples,1)
				print("GUSSET ",part," samples=",panel_samples," drop_mm=",drop*1000.)
				check(panel_samples>=4 and drop>.001 and drop<.018,"cloth descends with the arm "+part)
			print("FIT ",part," relaxed=",rest," outer_mm=" if rest else " slope_mm=",roundi((width if rest else ridge-outside)*1000.))
			if rest:check(width>.25 and width<.278,"relaxed shoulder width "+part)
			else:check(ridge-outside>.014 and ridge-outside<.038,"sleeve slope "+part)
		else:
			if rest:
				var flex:=web_flex/maxi(web_samples,1)
				print("WEB ",part," samples=",web_samples," flex_mm=",flex*1000.)
				check(web_samples>=9 and flex>.0006 and flex<.007,"mobile shared finger bases "+part)
			check(tips.size()==4,"four fingertip poles "+part)
			if tips.size()!=4:continue
			var span:float=tips.Little.z-tips.Index.z
			print("FIT ",part," relaxed=",rest," tip_span_mm=",roundi(span*1000.))
			if rest:
				check(span>.045 and span<.059 and tips.Little.y<tips.Index.y,"resting cascade "+part)
			else:
				check(span>.062 and absf(tips.Middle.x)>absf(tips.Index.x) and absf(tips.Ring.x)>absf(tips.Little.x),"finger arch "+part)

func contour_fit(vertices:PackedVector3Array)->void:
	# Measure the T-pose surface in small slices across the arm. Keep
	# the two sides separate so a missing mirrored feature fails too.
	for side in [-1.,1.]:
		var biceps:=0.
		var tendon:=0.
		var triceps:=0.
		var tip:=0.
		var ulna:=0.
		var hollow:=0.
		var fold:=0.
		for p in vertices:
			var x:float=p.x*side
			if x<.18 or x>.57:continue
			if absf(x-.385)<.01:biceps=maxf(biceps,-p.z)
			if absf(x-.475)<.008:tendon=maxf(tendon,-p.z)
			if absf(x-.36)<.009:triceps=maxf(triceps,p.z)
			if absf(x-.508)<.006:tip=maxf(tip,p.z)
			if absf(x-.555)<.008:ulna=maxf(ulna,p.z)
			if x<.209 and p.y<1.438:
				if absf(p.z)<.007:hollow=maxf(hollow,p.y)
				if absf(p.z+.043)<.005:fold=maxf(fold,p.y)
		print("CONTOUR side=",side," biceps/tendon_mm=",Vector2(biceps,tendon)*1000.,
			" triceps/tip/ulna_mm=",Vector3(triceps,tip,ulna)*1000.," hollow/fold_mm=",Vector2(hollow,fold)*1000.)
		check(biceps>tendon+.019 and tendon>.025,"biceps tapers into the elbow")
		check(triceps>tip+.006 and tip>ulna+.003 and ulna>.03,"triceps and olecranon profile")
		check(hollow>fold+.01 and fold>1.36,"front fold below the axillary hollow")

func rear_section(coords:PackedVector3Array)->void:
	# Posterior depth across the left latissimus, fold and triceps. Sample
	# the same ten 10 mm columns in model space when comparing sculpts.
	for height in [1360,1380,1400,1420]:
		var profile:=PackedInt32Array()
		profile.resize(10)
		for p in coords:
			if p.x>-.115 or p.x<=-.215 or p.z<=0. or absf(p.y*1000.-height)>5.:continue
			var j:=clampi(roundi(-p.x*100.)-12,0,9)
			profile[j]=maxi(profile[j],roundi(p.z*1000.))
		print("REAR y_mm=",height," depth_mm=",profile)
		if height==1380:
			# The original rounded pocket flattened out over 30 mm.
			# In this relaxed pose a local crease should separate both sides.
			var valley:=profile[5]
			check(valley>0 and profile[4]-valley>=8 and profile[6]-valley>=4,
				"rear fold separates the flank from the inner triceps")

func rear_ridge(coords:PackedVector3Array,indices:PackedInt32Array,mate:PackedInt32Array,normals:PackedVector3Array)->void:
	# Find the tightest change of plane where the lowered arm joins the
	# posterior fold. The neighbouring chest wall is outside this band.
	for side in [-1.,1.]:
		var worst:=1.
		var location:=Vector3.ZERO
		var count:=0
		for i in indices.size():
			if mate[i]<=i:continue
			var p:=(coords[indices[i]]+coords[indices[mate[i]]])*500.
			if p.x*side<155. or p.x*side>197. or p.y<1330. or p.y>1390. or p.z<18.:continue
			count+=1
			var dot:=normals[i/3].dot(normals[mate[i]/3])
			if dot<worst:
				worst=dot
				location=p
		var turn:=rad_to_deg(acos(clampf(worst,-1.,1.)))
		print("RIDGE edges=",count," max_turn_deg=",turn," at_mm=",location)
		# The original lip reached 34 degrees on both sides. Pair the
		# upper bound with rear_section's minimum fold separation.
		check(count>500 and turn<26.,"gradual turn across rear triceps "+str(side))

func deltoid_section(coords:PackedVector3Array,rig:Skeleton3D,t:float,triceps:bool)->void:
	# Follow the outer silhouette in the upper arm's own frame. Start
	# 20 mm below the joint and sample every 20 mm towards the elbow.
	for tag in ["UpperArm_R","UpperArm_L"]:
		var frame:=rig.get_bone_global_pose(rig.joints[tag]).affine_inverse()
		var sign_x:=1. if tag=="UpperArm_R" else -1.
		var section:=PackedFloat32Array()
		section.resize(11)
		var posterior:=PackedFloat32Array()
		if triceps:posterior.resize(11)
		for p in coords:
			var q:Vector3=frame*p*1000.
			var k:=roundi(q.x*sign_x/20.)-1
			if k<0 or k>=section.size():continue
			# The rear three-quarter silhouette projects onto a ray at
			# 55 degrees from the lateral axis in the upper arm frame.
			if triceps and q.y>0. and q.z>0.:
				posterior[k]=maxf(posterior[k],.573576*q.y+.819152*q.z)
			if absf(q.z)>37.:continue
			section[k]=maxf(section[k],snappedf(q.y,.1))
		if triceps:
			var profile:=PackedInt32Array()
			for value in posterior:profile.append(roundi(value*10.))
			print("TRICEPS ",tag," stance=",t," tenths_mm=",profile)
			check(not profile.has(0),"posterior arm surface "+tag)
			# The taper shifts about one sample as the shoulder turns.
			# Check the relief and guard against a pinched join in both poses.
			var saddle:=minf(posterior[4],posterior[5])
			var rise:=posterior[7]-saddle
			check(rise>2.8 and rise<9. and posterior[2]>saddle+6.,
				"rear deltoid rolls into outer triceps "+tag)
			for j in range(2,8):
				check(absf(posterior[j+1]-posterior[j])<10.,"posterior arm slope "+tag)
		print("DELTOID ",tag," stance=",t," outside_mm=",Vector3(section[2],section[4],section[7]))
		check(not section.has(0.),"continuous lateral shoulder profile "+tag)
		# Compare the silhouette at 60, 100 and 160 mm. The previous
		# shape lost most of its taper before it reached the insertion.
		check(section[2]>section[4]+3. and section[4]>section[7]+9.,
			"deltoid tapers to its insertion "+tag)
		for i in range(2,8):
			check(absf(section[i+1]-section[i])<9.,"smooth shoulder slope "+tag)

func outline_fit(bind:PackedVector3Array,coords:PackedVector3Array,indices:PackedInt32Array,t:float)->void:
	# Intersect edges with vertical sections over the shoulder, and
	# horizontal sections along the inside of the hanging arm. Raw vertex
	# bins miss extrema between rings when the arm rotates.
	for side in [-1.,1.]:
		var crest:=PackedFloat32Array()
		crest.resize(19)
		var inner:=PackedFloat32Array()
		inner.resize(16)
		inner.fill(400.)
		for i in indices.size():
			var j:=indices[i]
			var x:float=bind[j].x*side
			if x<.09 or x>.51 or bind[j].y<1.30:continue
			var a:=coords[j]*1000.
			var b:=coords[indices[i-2 if i%3==2 else i+1]]*1000.
			a.x*=side
			b.x*=side
			if a.y>1460. and b.x>a.x:
				for k in range(maxi(0,ceili((a.x-114.)/5.)),mini(19,ceili((b.x-114.)/5.))):
					crest[k]=maxf(crest[k],lerpf(a.y,b.y,(114.+5.*k-a.x)/(b.x-a.x)))
			if t==1. and x>.183 and a.y<b.y:
				for k in range(maxi(0,ceili((a.y-1180.)/10.)),mini(16,ceili((b.y-1180.)/10.))):
					inner[k]=minf(inner[k],lerpf(a.x,b.x,(1180.+10.*k-a.y)/(b.y-a.y)))
		var bump:=0.
		var change:=0.
		var low:=crest[0]
		for y in crest:
			low=minf(low,y)
			bump=maxf(bump,y-low)
		check(low>1460.,"shoulder crest sampled")
		if t==1.:
			for k in range(1,inner.size()-1):
				change=maxf(change,absf(inner[k-1]+inner[k+1]-2.*inner[k]))
			check(not inner.has(400.),"inside of upper arm sampled")
		print("OUTLINE side=",side," pose=",t," tip_rise_mm=",snappedf(bump,.01),
			" inner_change_mm=",snappedf(change,.01)," inner_x_mm=",PackedInt32Array(Array(inner)) if t==1. else [])
		if "--original-girdle" not in OS.get_cmdline_user_args():
			check(bump<.55,"no high point on outer shoulder")
			if t==1.:check(change<2.4,"gentle medial arm turn")

func girdle_fit(rig:Skeleton3D,coords:PackedVector3Array,t:float,original:bool)->void:
	# Sample the actual skinned outline in millimetres. Keep both sides
	# separate, with a fixed waist and no automatic camera rescaling.
	var width:=0.
	var waist:=0.
	var joints:float=rig.joint_position("UpperArm_R").distance_to(rig.joint_position("UpperArm_L"))*1000.
	for side in [-1.,1.]:
		var tag:="_L" if side<0. else "_R"
		var joint:Vector3=rig.joint_position("UpperArm"+tag)
		var elbow:Vector3=rig.joint_position("Forearm"+tag)
		var wrist:Vector3=rig.joint_position("Hand"+tag)
		check(absf(joint.distance_to(elbow)-.3)<.0001 and absf(elbow.distance_to(wrist)-.26)<.0001,"girdle preserves limb lengths "+tag)
		var outer:=0.
		var flank:=0.
		var crest:=PackedInt32Array()
		crest.resize(10)
		for v in coords:
			var x:float=v.x*side*1000.
			if x<0.:continue
			if v.y>1.335 and v.y<1.465:outer=maxf(outer,x)
			if v.y>1.06 and v.y<1.08 and x<170.:flank=maxf(flank,x)
			var k:=roundi(x/20.)-3
			if k>=0 and k<crest.size():crest[k]=maxi(crest[k],roundi(v.y*1000.))
		width+=outer
		waist+=flank
		print("CREST ",tag," stance=",t," top_y_mm=",crest)
	print("GIRDLE original=",original," stance=",t," joints_mm=",snappedf(joints,.1)," width_mm=",snappedf(width,.1) if t==1. else "extended"," waist_mm=",snappedf(waist,.1))
	check(waist>264. and waist<275.,"same waist reference")
	check(absf(joints-(408. if original else 360.))<1.,"joint spacing at both endpoints")
	if t==1.:
		check(width>540. and width<550. if original else width>480. and width<500.,"relaxed shoulder breadth")

func reference_sections(vertices:PackedVector3Array,raised:bool)->PackedVector3Array:
	# The prior contour and rear-fold probes use fixed lateral stations.
	# Invert the horizontal inset only for locating those samples. Depth,
	# height, triangles, rig-space tests and on-screen widths stay actual.
	var aligned:=vertices.duplicate()
	for i in vertices.size():
		var v:=vertices[i]
		if absf(v.x)<.09 or v.y<1.33:continue
		var x:=absf(v.x)*1000.
		var u:=x
		for step in 6:
			var amount:=smoothstep(82.,234.,u) if raised else .4*smoothstep(80.,172.,u)+.6*smoothstep(166.,228.,u)
			u=x+24.*amount
		aligned[i].x=signf(v.x)*u*.001
	return aligned

func upper_fit(rig:Skeleton3D)->void:
	var mesh:ArrayMesh=rig.upper_body
	check(mesh.get_surface_count()==1 and mesh.get_blend_shape_count()==1,"single anatomical surface and corrective")
	var rows:=mesh.surface_get_arrays(0)
	var v:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var f:PackedInt32Array=rows[Mesh.ARRAY_INDEX]
	var ids:PackedInt32Array=rows[Mesh.ARRAY_BONES]
	var weights:PackedFloat32Array=rows[Mesh.ARRAY_WEIGHTS]
	var lowered:PackedVector3Array=mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	var material:=mesh.surface_get_material(0) as StandardMaterial3D
	check(material!=null and material.albedo_texture==null and material.albedo_color.s==0.,"plain clay surface")
	var mate:=PackedInt32Array()
	mate.resize(f.size())
	mate.fill(-1)
	var edge:={}
	var valid:=true
	for i in f.size():
		var a:=f[i]
		var b:=f[i-2 if i%3==2 else i+1]
		var key:=Vector2i(a,b)
		if edge.has(key):valid=false
		if edge.has(Vector2i(b,a)):
			var j:int=edge[Vector2i(b,a)]
			mate[i]=j
			mate[j]=i
		edge[key]=i
	check(valid and not mate.has(-1) and v.size()-f.size()/6==2,"closed, consistently wound body including wrist joins")
	for i in v.size():
		var total:=0.
		for j in 4:total+=weights[4*i+j]
		valid=valid and absf(1.-total)<.0001 and lowered[i].is_finite()
	check(valid,"upper body bind weights and corrective")
	var flags:=OS.get_cmdline_user_args()
	var girdle:="--anatomy-girdle" in flags
	var axilla:="--anatomy-axilla" in flags
	var shoulder:="--anatomy-deltoid" in flags or axilla or girdle
	if "--anatomy-contours" in flags or "--anatomy-rear" in flags or shoulder:
		contour_fit(reference_sections(v,true) if rig.narrow_girdle else v)
	var coords:=PackedVector3Array()
	coords.resize(v.size())
	var normals:=PackedVector3Array()
	normals.resize(f.size()/3)
	for t in [0.,.25,.5,.75,1.]:
		rig.set_stance(t)
		rig.force_update_all_bone_transforms()
		var transforms:Array[Transform3D]=[]
		for id in rig.get_bone_count():transforms.append(rig.get_bone_global_pose(id)*rig.body.skin.get_bind_pose(id))
		var amount:float=rig.body.get_blend_shape_value(0)
		for i in v.size():
			var p:=v[i].lerp(lowered[i],amount)
			var q:=Vector3.ZERO
			for j in range(4*i,4*i+4):
				if weights[j]>0.:q+=transforms[ids[j]]*p*weights[j]
			coords[i]=q
		if t==1. and ("--anatomy-rear" in flags or shoulder):
			rear_section(reference_sections(coords,false) if rig.narrow_girdle else coords)
		if shoulder:deltoid_section(coords,rig,t,girdle or axilla or "--anatomy-triceps" in flags)
		if girdle and (t==0. or t==1.):
			girdle_fit(rig,coords,t,"--original-girdle" in flags)
			outline_fit(v,coords,f,t)
		var collapsed:=0
		var folds:=0
		var worst:=1.
		var location:=0
		for i in range(0,f.size(),3):
			var a:=coords[f[i]]
			var n:=(coords[f[i+2]]-a).cross(coords[f[i+1]]-a)
			if n.length_squared()<1e-18:collapsed+=1
			normals[i/3]=n.normalized()
		for i in f.size():
			if mate[i]<=i or absf(v[f[i]].x)>.705 or v[f[i]].y<.99 or v[f[i]].y>1.56:continue
			var dot:=normals[i/3].dot(normals[mate[i]/3])
			if dot<.5:folds+=1
			if dot<worst:
				worst=dot
				location=f[i]
		if t==1. and (girdle or "--anatomy-ridge" in flags):
			rear_ridge(coords,f,mate,normals)
		print("SCULPT ",t," collapsed=",collapsed," sharp=",folds," min_dot=",snappedf(worst,.001)," at ",v[location]," -> ",coords[location])
		check(collapsed==0,"no collapsed faces at "+str(t))
		check(folds==0,"no sharp reversals on torso or arm at "+str(t))

# Measure a 10 cm square around the inner fold in the uncompressed
# render. Exclude the blue background seen between arm and chest.
func axilla_shadow(image:Image,span:float)->Vector3i:
	var center:=image.get_size()/2
	var radius:=roundi(image.get_height()*.05/span)
	var count:=0
	var dark:=0
	var sum:=0
	for y in range(center.y-radius,center.y+radius):
		for x in range(center.x-radius,center.x+radius):
			var c:=image.get_pixel(x,y)
			if abs(c.b8-c.r8)>5:continue
			count+=1
			sum+=c.g8
			if c.g8<72:dark+=1
	check(count>radius*radius*2,"inner fold in frame")
	return Vector3i(count,dark,roundi(float(sum)/maxi(1,count)))

# At 122 and 139 degrees the rim catches a strip of light. Compare each
# row with both flanks 5 mm away to exclude the broad shadow behind it.
func ridge_contrast(image:Image,span:float,oblique:=false)->float:
	var center:=image.get_size()/2
	var pixels_per_mm:=image.get_height()/(1000.*span)
	var gap:=roundi(5.*pixels_per_mm)
	var start:=center.y-roundi((59. if oblique else 34.)*pixels_per_mm)
	var end:=center.y-roundi((14. if oblique else 5.)*pixels_per_mm)
	var left:=center.x+gap*(1 if oblique else -2)
	var right:=center.x+gap*(5 if oblique else 4)
	var total:=0
	for y in range(start,end):
		var peak:=0
		for x in range(left,right):
			var surround:=maxi(image.get_pixel(x-gap,y).g8,image.get_pixel(x+gap,y).g8)
			peak=maxi(peak,image.get_pixel(x,y).g8-surround)
		total+=peak
	return float(total)/(end-start)

func rim_cost(stage:SubViewport,rim:DirectionalLight3D)->float:
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for wait in 8:await RenderingServer.frame_post_draw
	var memory:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for frame in 24:
		await RenderingServer.frame_post_draw
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	print("RIM shadow=",rim.shadow_enabled," frames=24 cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," retained=",OS.get_static_memory_usage()-memory,
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
	check(draws>0 and gpu>0,"measured rear light")
	return ridge_contrast(stage.get_texture().get_image(),stage.get_camera_3d().size,true)

func posture_fit(suit,relaxed:bool)->void:
	var rig:Skeleton3D=suit.rig
	suit.relaxed_posture=relaxed
	suit.stand(1.)
	var forward:float=rig.joint_position("Neck").z-rig.joint_position("Head").z
	var contacts:=0
	var support:=0
	var max_pitch:=0.
	var minimum:=INF
	var maximum:=-INF
	var neck_front:=0.
	for i in 60:
		suit.walk(i*suit.PERIOD/60.)
		var hip:Vector3=rig.joint_position("Pelvis")
		var head:Transform3D=rig.get_bone_global_pose(rig.joints.Head)
		neck_front+=rig.joint_position("Neck").z-head.origin.z
		max_pitch=maxf(max_pitch,absf(rad_to_deg(asin(head.basis.z.y))))
		minimum=minf(minimum,head.origin.y)
		maximum=maxf(maximum,head.origin.y)
		if i==0 or i==30:
			var arms:float=rig.joint_position("Hand_L").z-rig.joint_position("Hand_R").z
			var feet:float=rig.joint_position("Foot_L").z-rig.joint_position("Foot_R").z
			if arms*feet<0.:contacts+=1
		if i==15 or i==45:
			var plant:Vector3=rig.joint_position("Foot_R" if i==15 else "Foot_L")
			if hip.x*plant.x>0.:support+=1
	print("POSTURE relaxed=",relaxed," opposite=",contacts," support=",support," neck_mm=",forward*1000.,
		" walk_neck_mm=",neck_front*1000./60.," head_travel_mm=",(maximum-minimum)*1000.," pitch_deg=",max_pitch)
	if relaxed:
		check(contacts==2 and support==2,"opposite arm leads and weight transfers to support")
		check(forward>.021 and forward<.042 and neck_front/60.>.021,"neck carries head forward")
		check(max_pitch<5. and maximum-minimum<.065,"limit gaze pitch and vertical travel")
	else:
		check(contacts==2 and support==2,"preserve original contralateral gait")
		check(forward<.010 and maximum-minimum>.06,"reproduce upright neck and vertical travel")

func joint_fit_check(old,suit)->void:
	var mesh:ArrayMesh=suit.arms.mesh
	check(mesh.get_blend_shape_count()==3 and mesh.get_surface_count()==2,"two independent elbow correctives")
	var head:Array=suit.clothes.surface_get_arrays(suit.clothes.surface_find_by_name("Head_0"))
	var earlier:Array=old.clothes.surface_get_arrays(old.clothes.surface_find_by_name("Head_0"))
	var chin:=[INF,INF]
	var throat:=[INF,INF]
	var moved:=0
	for i in head[Mesh.ARRAY_VERTEX].size():
		var p:Vector3=earlier[Mesh.ARRAY_VERTEX][i]
		var q:Vector3=head[Mesh.ARRAY_VERTEX][i]
		if p.y>1.623 and p.distance_to(q)>.00001:moved+=1
		if absf(p.x)>.008:continue
		if p.y>1.575 and p.y<1.594:
			chin[0]=minf(chin[0],p.z)
			chin[1]=minf(chin[1],q.z)
		if p.y>1.539 and p.y<1.561:
			throat[0]=minf(throat[0],p.z)
			throat[1]=minf(throat[1],q.z)
	var projection:float=throat[0]-chin[0]
	var revised:float=throat[1]-chin[1]
	print("JOINT_FIT chin_to_throat_mm=",projection*1000.," revised_mm=",revised*1000.," upper_face_changed=",moved)
	check(moved==0 and is_finite(revised) and revised>projection+.005,"jaw separates from throat without moving upper face")
	var cuff:={}
	var sewn:=0
	var drift:=0.
	var peak:=0.
	var inset:float=suit.rig.INSET
	var outline:=[Vector3.ZERO,Vector3.ZERO]
	for surface in 2:
		var rows:=mesh.surface_get_arrays(surface)
		var ref:Array=old.arms.mesh.surface_get_arrays(surface)
		var poses:=mesh.surface_get_blend_shape_arrays(surface)
		var points:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
		for i in points.size():
			var p:=points[i]
			var x:=absf(p.x)+inset
			if surface==1 and p.x>0. and absf(p.y-1.45)<.006:
				for k in 3:
					if absf(x-(.48+.028*k))<.003:
						outline[0][k]=maxf(outline[0][k],ref[Mesh.ARRAY_VERTEX][i].z)
						outline[1][k]=maxf(outline[1][k],p.z)
			if x>.735:drift=maxf(drift,p.distance_to(ref[Mesh.ARRAY_VERTEX][i]))
			if x>.442 and x<.481:
				var seam:=[p,rows[Mesh.ARRAY_BONES][4*i],rows[Mesh.ARRAY_WEIGHTS][4*i]]
				if surface==0:cuff[seam]=true
				elif cuff.has(seam):sewn+=1
			for j in [1,2]:
				var delta:float=poses[j][Mesh.ARRAY_VERTEX][i].distance_to(poses[0][Mesh.ARRAY_VERTEX][i])
				peak=maxf(peak,delta)
				if (j==1 and p.x>0.) or (j==2 and p.x<0.) or x<.462 or x>.655:drift=maxf(drift,delta)
	var heights:=PackedFloat32Array()
	for samples in outline:
		check(samples.x>0. and samples.y>0. and samples.z>0.,"sample elbow profile")
		heights.append((samples.y-.5*(samples.x+samples.z))*1000.)
	print("JOINT_FIT elbow_relief_mm=",heights)
	check(heights[1]>.5 and heights[1]<heights[0],"retain a softer elbow tip")
	var swing:=[0.,0.]
	var sum_error:=0.
	for tick in 60:
		suit.walk(tick*suit.PERIOD/60.)
		var total:float=suit.arms.get_blend_shape_value(0)
		for j in 2:
			var amount:float=suit.arms.get_blend_shape_value(j+1)
			total+=amount
			swing[j]=maxf(swing[j],amount)
		sum_error=maxf(sum_error,absf(total-1.))
	print("JOINT_FIT sewn=",sewn," correction_mm=",peak*1000.," drift_mm=",drift*1000.," bend=",swing," sum_error=",sum_error)
	check(sewn>=160 and drift<.00001,"shared cuffs and stationary wrist attachment")
	check(peak>.002 and peak<.006 and minf(swing[0],swing[1])>.5 and sum_error<.00001,"local elbow response")

# Textured study. Evaluate the same one-second cycle in studio space,
# then photograph the same instant from three directions before advancing.
func walk_study(stage:SubViewport,studio:Node3D,camera:Camera3D,receipt:String,proof:bool,combined:Dictionary={})->void:
	var rig:Skeleton3D=studio.model
	var posture:="--posture" in OS.get_cmdline_user_args()
	var joints:="--joint-fit" in OS.get_cmdline_user_args()
	var before:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	studio.show_workwear()
	var suit=studio.workwear
	if not suit or not is_instance_valid(suit.arms) or not suit.arms.mesh:
		check(false,"workwear construction")
		return
	print("WORKWEAR fit_us=",Time.get_ticks_usec()-start," bytes=",OS.get_static_memory_usage()-before,
		" sleeve=",suit.arms.mesh.surface_get_array_len(0)," arm=",suit.arms.mesh.surface_get_array_len(1))
	check(suit.clothes.get_surface_count()==7 and suit.arms.mesh.get_surface_count()==2,"replace earlier sleeves and hands")
	check(suit.arms.skin==rig.body.skin and suit.arms.mesh.get_blend_shape_count()==1,"same bones and corrective")
	if posture:
		check(rig.narrow_girdle,"posture on fitted skeleton")
		posture_fit(suit,joints)
		for trial in 2:await anatomy_cost(stage,rig,false,suit)
		if joints:
			var earlier=suit
			studio.joint_fit=true
			studio.relaxed_posture=true
			before=OS.get_static_memory_usage()
			start=Time.get_ticks_usec()
			studio.show_workwear()
			suit=studio.workwear
			print("JOINT_FIT fit_us=",Time.get_ticks_usec()-start," bytes=",OS.get_static_memory_usage()-before)
			joint_fit_check(earlier,suit)
		posture_fit(suit,true)
	var miss:=0.
	var slide:=0.
	var sole_error:=0.
	var floor_min:=1.
	var boots:=[]
	for i in suit.clothes.get_surface_count():
		if suit.clothes.surface_get_name(i).begins_with("Boot"):
			boots.append(suit.clothes.surface_get_arrays(i))
	check(boots.size()==2,"both study boots")
	var loop:=[]
	for tick in 61:
		var t:=tick/60.
		suit.walk(t*suit.PERIOD)
		for i in 2:
			var boot:Vector3=rig.joint_position("Foot_L" if i==0 else "Foot_R")
			miss=maxf(miss,boot.distance_to(suit.ankles[i]))
			var u:=fposmod(t+(.5 if i==0 else 0.),1.)
			var id:int=rig.joints.Foot_L if i==0 else rig.joints.Foot_R
			var transform:Transform3D=rig.get_bone_global_pose(id)*rig.body.skin.get_bind_pose(id)
			# Toe remains neutral on this level stride. Both bones have
			# the same skin transform, so test the complete leather sole.
			var low:=1.
			for point in boots[i][Mesh.ARRAY_VERTEX]:low=minf(low,(transform*point).y)
			floor_min=minf(floor_min,low)
			if u<.5:
				sole_error=maxf(sole_error,absf(low))
				slide=maxf(slide,absf(boot.z-1.4*(u-.25)))
				check(absf(boot.y-.09)<.001,"flat stance foot")
		if tick==0:
			for i in rig.get_bone_count():loop.append(rig.get_bone_global_pose(i))
		if tick==60:
			for i in rig.get_bone_count():check(rig.get_bone_global_pose(i).is_equal_approx(loop[i]),"walk loop")
	print("GAIT max_error_mm=",1000.*miss," slide_mm=",1000.*slide," sole_mm=",1000.*sole_error," floor_min_mm=",1000.*floor_min)
	check(sole_error<.001 and floor_min>-.001,"boot soles meet the ground without sinking")
	check(miss<.001 and slide<.001,"feet planted through support")
	if failures:return
	# Keep motion and framing identical for the earlier outfit and the
	# fitted one. The grey T-pose timing above has a different workload.
	for earlier in ([false] if combined or posture else [true,false]):
		if earlier:
			suit.arms.hide()
			rig.body.mesh=rig.geometry
		else:suit.dress()
		print("WORKWEAR same walk earlier=",earlier)
		for trial in 2:await anatomy_cost(stage,rig,false,suit)
	for lamp in stage.get_children():
		if lamp is DirectionalLight3D and lamp.position.z>0.:
			studio.configure_clay_rim(camera,lamp)
			lamp.light_energy=.72
		elif lamp is DirectionalLight3D and lamp.shadow_enabled:
			lamp.light_energy=1.13
			lamp.light_angular_distance=0.
	camera.environment.ambient_light_energy=.42
	studio.configure_clay_occlusion(camera.environment)
	var media:={}
	var bytes:=0
	var frames:=4 if proof else 30
	var shots:=["body","shoulders","profile"] if posture else ["body","shoulders"]
	if joints:shots=["jaw","forearm","jaw-pair","forearm-pair"]
	for label in shots:
		var close:bool=label=="shoulders"
		var comparison:bool=label=="profile" or label.ends_with("-pair")
		var jaw:bool=label.begins_with("jaw")
		var tile:=Vector2i(616,548) if close else Vector2i(508,808)
		if proof:tile=Vector2i(480,428) if close else Vector2i(344,548)
		var angles:=[0.,-52.,-122.] if close else [24.,90.,151.]
		if posture and close:angles=[12.,90.,-136.]
		if comparison:
			angles=[90.,90.]
			tile=Vector2i(380,548) if proof else Vector2i(578,864)
			studio.label.show()
			studio.label.position=Vector2(12,10)
			studio.label.add_theme_font_size_override("font_size",14 if proof else 20)
		if joints:
			tile=Vector2i(528,536) if jaw else Vector2i(470,620)
			if proof:tile=Vector2i(450,456) if jaw else Vector2i(382,504)
			if not comparison:angles=[32.,90.,139.] if jaw else [38.,90.,147.]
		var size:=Vector2i((tile.x+6)*angles.size()-6,tile.y)
		stage.size=tile
		var animation:=walk_header(size)
		for tick in range(-1,0 if joints and comparison else frames):
			var time:float=-1. if tick<0 else float(tick)*suit.PERIOD/frames
			var sheet:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
			sheet.fill(Color("19262e"))
			for col in angles.size():
				if comparison:
					if joints:
						studio.joint_fit=col==1
						studio.show_workwear()
					else:suit.relaxed_posture=col==1
					studio.label.text="Earlier" if col==0 else ("Rebuilt" if joints else "Relaxed")
				studio.walk_frame(camera,close,angles[col],time)
				if close:camera.size=.926
				if joints:studio.frame_joint(camera,jaw)
				for wait in 2:await RenderingServer.frame_post_draw
				var image:=stage.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image,Rect2i(Vector2i.ZERO,tile),Vector2i(col*(tile.x+6),0))
			var quality:=.69 if proof else (.94 if tick==-1 else .82)
			if joints:quality=.80 if proof else (.96 if tick==-1 else .87)
			var still:=sheet.save_webp_to_buffer(true,quality)
			if tick<0 or proof:media[label+("-stand" if tick<0 else "-"+str(tick))+".webp"]=still
			else:walk_frame(animation,still,size,tick,float(suit.PERIOD)/frames)
		if not proof and not (joints and comparison):media[label+"-walk.webp"]=webp_chunk("RIFF",animation)
		if comparison:studio.label.hide()
	for data in media.values():bytes+=data.size()
	print("WORKWEAR media_bytes=",bytes," proof=",proof)
	if combined:
		check(bytes<((384 if proof else 2880)*1024)-4096,"combined walk allowance")
		print("WORKWEAR narrow=",rig.narrow_girdle," skin_match=",suit.arms.skin==rig.body.skin)
		check(rig.narrow_girdle and suit.arms.skin==rig.body.skin,"walk keeps the narrower fit")
		check(absf(rig.joint_position("UpperArm_L").distance_to(rig.joint_position("UpperArm_R"))-.36)<.001,"walk joint width")
		combined.merge(media)
		suit.reset()
		return
	var cap_kib:=(512 if proof else 3520) if posture else (384 if proof else 7168)
	if joints and not proof:cap_kib=4480
	check(bytes<cap_kib*1024-4096,"textured study media limit")
	studio.open_studio()
	studio.select_view(KEY_W)
	check(studio.walking and suit.arms.visible,"start studio walk")
	if posture:
		studio._process(.27)
		if joints:
			studio.select_view(KEY_J)
			check(not suit.arms.visible and not studio.workwear.joint_fit,"restore earlier arm fit")
			studio.select_view(KEY_J)
			check(studio.workwear==suit and studio.walking and is_equal_approx(studio._seconds,.27),"refit while walking")
			studio.select_view(KEY_N)
			check(is_equal_approx(studio.camera.size,.388),"follow jaw")
			studio.select_view(KEY_E)
			var right_arm:Vector3=studio.camera.position
			studio.select_view(KEY_L)
			check(is_equal_approx(studio.camera.size,.495) and studio.camera.position.distance_to(right_arm)>.32,"follow either elbow")
			studio.select_view(KEY_P)
		studio.select_view(KEY_P)
		check(suit.relaxed_posture and studio.walking and is_equal_approx(studio._seconds,.27),"switch posture mid-stride")
		studio.select_view(KEY_P)
		check(not suit.relaxed_posture and studio.walking,"restore earlier walk")
	studio.select_view(KEY_C)
	studio.select_view(KEY_R)
	check(not studio.walking and suit.arms.visible,"stand with fitted sleeves")
	studio.select_view(KEY_5)
	check(not suit.arms.visible and rig.body.mesh==rig.upper_body,"return to grey")
	studio.select_view(KEY_1)
	check(rig.body.mesh==rig.geometry and rig.joint_position("Foot_L").y>.08,"restore dressed stance")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique workwear directory")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],7,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(rig.LIBRARY),
		"rig":FileAccess.get_sha256(rig.get_script().resource_path),"bones":rig.get_bone_count(),"cap":false,"proof":proof,
		"upper":FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/upper_body.gd")),
		"studio":FileAccess.get_sha256(studio.get_script().resource_path),
		"workwear":FileAccess.get_sha256(suit.get_script().resource_path),"period":suit.PERIOD,"frames":frames}
	if posture:record["posture"]="relaxed" if joints else "earlier / relaxed"
	if joints:record["joint_fit"]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/joint_fit.gd"))
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"study manifest limit")
	if not failures:arm_save(folder,"review.json",manifest,1,{})
	print("WORKWEAR ",folder)

# Sample the forward skin at a fixed horizontal and vertical coordinate.
# Both meshes use the same vertices, so compare against the original
# triangle locations rather than the nearest arbitrarily spaced loop.
func portrait_depth(rows:Array,x:float,y:float)->float:
	var target:=Vector2(x,1680.+y)*.001
	var v:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var ids:PackedInt32Array=rows[Mesh.ARRAY_INDEX]
	var depth:=-INF
	for i in range(0,ids.size(),3):
		var p:=v[ids[i]]
		var a:=v[ids[i+1]]-p
		var b:=v[ids[i+2]]-p
		var det:=a.x*b.y-a.y*b.x
		if absf(det)<1e-11:continue
		var d:=target-Vector2(p.x,p.y)
		var u:=(d.x*b.y-d.y*b.x)/det
		var w:=(a.x*d.y-a.y*d.x)/det
		if u>=-.0001 and w>=-.0001 and u+w<=1.0001:
			depth=maxf(depth,-1000.*(p.z+u*a.z+w*b.z))
	return depth

func portrait_fit(earlier:ArrayMesh,revised:ArrayMesh,refining:=false,restoring:=false)->void:
	var old:=earlier.surface_get_arrays(earlier.surface_find_by_name("Head_0"))
	var rows:=revised.surface_get_arrays(revised.surface_find_by_name("Head_0"))
	var v:PackedVector3Array=rows[Mesh.ARRAY_VERTEX]
	var src:PackedVector3Array=old[Mesh.ARRAY_VERTEX]
	var changed:=0
	var lid_error:=0.
	var lid_travel:=0.
	var seam:={}
	var shared:=0
	var moved:=0
	var scalp:=earlier.surface_get_arrays(earlier.surface_find_by_name("Head_1"))
	for p in scalp[Mesh.ARRAY_VERTEX]:seam[p]=true
	var max_shift:=0.
	for i in v.size():
		var delta:=v[i].distance_to(src[i])
		if seam.has(src[i]):
			shared+=1
			if delta>.000001:moved+=1
		if delta>.00001:changed+=1
		if old[Mesh.ARRAY_TEX_UV2][i].x>1.5:
			lid_travel=maxf(lid_travel,delta)
			var clearance:=[]
			for point in [src[i],v[i]]:
				var d:Vector3=point*1000.-Vector3(31.5*signf(point.x),1679.,-75.5)
				clearance.append(-d.z-sqrt(maxf(0.,196.-d.x*d.x-d.y*d.y)))
			lid_error=maxf(lid_error,absf(clearance[1]-clearance[0]))
		max_shift=maxf(max_shift,delta)
	var faces:PackedInt32Array=rows[Mesh.ARRAY_INDEX]
	var flipped:=0
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		var n:=(src[c]-src[a]).cross(src[b]-src[a])
		var q:=(v[c]-v[a]).cross(v[b]-v[a])
		if n.length_squared()>1e-16 and n.dot(q)<=0.:
			if flipped<3:print("FACE flipped triangle near ",src[a]," ",src[b]," ",src[c])
			flipped+=1
	print("FACE vertices=",v.size()," sculpted=",changed," lid_travel_mm=",lid_travel*1000.," clearance_error_mm=",lid_error," max_shift_mm=",max_shift*1000.," flipped=",flipped)
	print("FACE scalp_shared=",shared," moved=",moved)
	check(shared==96 and moved==0,"keep scalp and face joined at the temples")
	var lid_ok:=lid_travel==0. if refining or restoring else lid_travel>.0005
	check(flipped==0 and changed>500 and max_shift<(.011 if restoring else .009) and lid_ok and lid_error<.002,"sculpt preserves lid clearance and triangle orientation")
	check(old[Mesh.ARRAY_TEX_UV]==rows[Mesh.ARRAY_TEX_UV] and old[Mesh.ARRAY_BONES]==rows[Mesh.ARRAY_BONES] and old[Mesh.ARRAY_WEIGHTS]==rows[Mesh.ARRAY_WEIGHTS],"keep portrait registration and rig")
	if restoring:
		check(old[Mesh.ARRAY_INDEX]==faces and old[Mesh.ARRAY_TEX_UV2]==rows[Mesh.ARRAY_TEX_UV2],"retain blink loops and weights")
		# Independent triangular depth samples of the 8cc709fd survivor,
		# spanning the brow, cheeks, nose, lips and front of the chin.
		var error:=0.
		var prior:=0.
		var worst:=0.
		var samples:=[Vector3(14,17,97.4),Vector3(24,9,92.8),Vector3(34,-23,84.1),Vector3(0,-37,113.2),
			Vector3(14,-43,94.2),Vector3(7,-62,95.),Vector3(0,-70,94.9),Vector3(0,-92,88.)]
		for sample in samples:
			var d:=absf(portrait_depth(rows,sample.x,sample.y)-sample.z)
			prior+=absf(portrait_depth(old,sample.x,sample.y)-sample.z)
			error+=d
			worst=maxf(worst,d)
		print("LIKENESS samples=",samples.size()," jaw_fit_mean_mm=",prior/samples.size()," restored_mean_mm=",error/samples.size()," worst_mm=",worst)
		check(error<prior*.4 and worst<1.25,"restore historical facial landmarks")
		return
	if refining:
		check(old[Mesh.ARRAY_INDEX]==faces and old[Mesh.ARRAY_TEX_UV2]==rows[Mesh.ARRAY_TEX_UV2],"unchanged triangles and lid travel data")
		var samples:=[]
		for face in [old,rows]:
			var ridge:=portrait_depth(face,44.,18.)-.5*(portrait_depth(face,44.,9.)+portrait_depth(face,44.,27.))
			var orbit:=portrait_depth(face,26.,-13.)
			var tip:=portrait_depth(face,0.,-37.)
			var jaw:=portrait_depth(face,40.,-90.)
			var tip_curve:=tip-.5*(portrait_depth(face,0.,-32.)+portrait_depth(face,0.,-42.))
			print("FACE outer_brow_relief_mm=",ridge," orbit_mm=",orbit," tip_mm=",tip," tip_relief_mm=",tip_curve," jaw_mm=",jaw)
			samples.append(Vector4(ridge,orbit,tip,jaw))
		var diff:Vector4=samples[1]-samples[0]
		check(diff.is_finite() and diff.x<0. and diff.y>.4 and diff.z<-.4 and diff.w<-.4,"soften outer brow, support eye, round nose and lift jaw")
	var cheeks:=[]
	var chins:=[]
	for face in [old,rows]:
		var apex:=portrait_depth(face,34.,-23.)
		var hollow:=portrait_depth(face,34.,-43.)
		var lip:=portrait_depth(face,0.,-70.)
		var chin:=portrait_depth(face,0.,-92.)
		var groove:=portrait_depth(face,0.,-78.)
		print("FACE cheek_mm=",apex," hollow_mm=",hollow," lip_mm=",lip," groove_mm=",groove," chin_mm=",chin)
		cheeks.append(apex-hollow)
		chins.append(chin-lip)
	# A steep step below the cheek read as a horizontal shadow band in
	# the first proof. Distribute volume down to the lower cheek instead.
	var cheek_ok:bool=cheeks[1]<7.47 if refining else cheeks[1]<cheeks[0]
	check(cheeks[1]>3. and cheek_ok and chins[1]<-1. and chins[1]>-6.,"continuous cheek plane and chin setback")

func portrait_eyes(stage:SubViewport,studio:Node3D,camera:Camera3D,proof:bool)->PackedByteArray:
	var rig:Skeleton3D=studio.model
	studio.walk_frame(camera,false,0.,-1.)
	studio.FaceFit.frame(camera,rig,true)
	var tile:=stage.size
	var roi:=Rect2i(roundi(tile.x*.29),roundi(tile.y*.39),roundi(tile.x*.42),roundi(tile.y*.16))
	var strip:=Image.create_empty(4*roi.size.x,roi.size.y,false,Image.FORMAT_RGB8)
	var rest:Image
	var scores:=[]
	var eyes:=rig.get_node("Eyes").get_children()
	check(eyes.size()==2 and eyes[0].mesh!=eyes[1].mesh,"two separate 3D eyes")
	for i in 4:
		var direction:=Vector2(.23,-.08) if i==1 else Vector2.ZERO
		studio.Portrait.look(rig,direction,1. if i==2 else 0.)
		for eye in eyes:
			var pose:Vector4=eye.get_instance_shader_parameter(&"eye_pose")
			check(is_equal_approx(pose.z,1. if i==2 else studio.Portrait.REST) and is_equal_approx(eye.rotation.x,direction.y),"globe and lid tracking")
		for wait in 3:await RenderingServer.frame_post_draw
		var view:=stage.get_texture().get_image().get_region(roi)
		view.convert(Image.FORMAT_RGB8)
		strip.blit_rect(view,Rect2i(Vector2i.ZERO,roi.size),Vector2i(i*roi.size.x,0))
		if i==0:
			rest=view
			continue
		for side in 2:
			var diff:=0.
			var half:=roi.size.x/2
			for y in range(0,roi.size.y,2):
				for x in range(side*half,(side+1)*half,2):
					diff+=absf(view.get_pixel(x,y).get_luminance()-rest.get_pixel(x,y).get_luminance())
			scores.append(diff)
			check(diff>1. if i<3 else diff<.5,"visible eye movement, closure and neutral return")
	print("LIKENESS gaze blink return pixel differences=",scores)
	return strip.save_webp_to_buffer(true,.78 if proof else .91)

const GAZE_FPS:=30
const GAZE_TILE:=Vector2i(536,620)

# Compare the same 216 eye commands with the previous fixed skeleton
# and with the additional spine, chest, neck and head movement.
func torso_cost(stage:SubViewport,studio:Node3D,gaze,inputs:PackedVector3Array,follow:bool)->void:
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for i in 12:await RenderingServer.frame_post_draw
	var memory:=OS.get_static_memory_usage()
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var start:PackedInt64Array=meter.thread_work()
	for cycle in 3:
		for i in inputs.size():
			if follow:gaze.pose(float(i)/GAZE_FPS)
			else:studio.Portrait.look(studio.model,Vector2(inputs[i].x,inputs[i].y),inputs[i].z)
	var end:PackedInt64Array=meter.thread_work()
	var retained:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for i in range(0,inputs.size(),4):
		if follow:gaze.pose(float(i)/GAZE_FPS)
		else:studio.Portrait.look(studio.model,Vector2(inputs[i].x,inputs[i].y),inputs[i].z)
		await RenderingServer.frame_post_draw
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("GAZE_COST follow=",follow," poses=",3*inputs.size()," cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1],
		" retained=",retained," objects=",objects," frames=",inputs.size()/4," cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," peak=",OS.get_static_memory_peak_usage())
	check(gpu>0. and draws>0,"measure torso and animated eyes")
	RenderingServer.viewport_set_measure_render_time(viewport,false)

func torso_review(stage:SubViewport,studio:Node3D,camera:Camera3D,receipt:String,proof:bool)->void:
	var rig:Skeleton3D=studio.model
	var motion=studio.TorsoGaze
	var frames:=roundi(motion.DURATION*GAZE_FPS)
	var dt:=1./GAZE_FPS
	stage.size=GAZE_TILE
	for lamp in stage.get_children():
		if lamp is DirectionalLight3D:lamp.directional_shadow_max_distance=4.
	studio.show_restored()
	var restored:ArrayMesh=rig.body.mesh
	check(restored.surface_find_by_name("Cap")==-1 and rig.get_node("Eyes").visible,"uncapped restored head")
	var gaze=motion.new(rig)
	motion.frame(camera,0.)
	var inputs:=PackedVector3Array()
	var closed:=0
	var was_closed:=false
	var skull:int=rig.joints.Head
	var neutral:=rig.get_bone_global_pose(skull)
	var previous:=neutral
	var max_step:=0.
	var low:=0.
	var high:=0.
	for i in frames:
		gaze.pose(i*dt)
		inputs.append(Vector3(gaze.direction.x,gaze.direction.y,gaze.closure))
		if gaze.closure>.99 and not was_closed:closed+=1
		was_closed=gaze.closure>.99
		var current:=rig.get_bone_global_pose(skull)
		var forward:=-current.basis.z
		low=minf(low,forward.x)
		high=maxf(high,forward.x)
		if i==14:check(gaze.direction.x>.06 and absf(forward.x)<.01,"eyes lead head")
		max_step=maxf(max_step,previous.basis.get_rotation_quaternion().angle_to(current.basis.get_rotation_quaternion()))
		previous=current
	print("GAZE frames=",frames," blinks=",closed," extremes=",Vector2(low,high)," max_step_deg=",rad_to_deg(max_step))
	# The final encoded sample precedes the loop boundary by 1/30 s.
	# Breathing continues through that interval.
	gaze.pose(motion.DURATION)
	var endpoint:=rig.get_bone_global_pose(skull)
	print("GAZE seam_mm=",previous.origin.distance_to(endpoint.origin)*1000.," end_eye=",gaze.direction)
	check(gaze.direction.length()<.0001 and endpoint.is_equal_approx(neutral) and
		previous.origin.distance_to(endpoint.origin)<.0005 and inputs[-1].length()<.001,"close gaze loop at rest")
	check(closed==2 and low<-.42 and high>.4 and max_step<.105,"two blinks and smooth opposing head turns")
	if failures:return
	for follow in [false,true]:
		for trial in 2:
			gaze.pose(0.)
			await torso_cost(stage,studio,gaze,inputs,follow)
	var size:=Vector2i((GAZE_TILE.x+6)*3-6,GAZE_TILE.y)
	var panel:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
	panel.fill(Color("19262e"))
	var body:=walk_header(size)
	var media:={}
	# Pick a single quality using the first frame so the texture stays
	# consistent during motion. Leave room for the still and frame headers.
	var quality:=.83 if proof else .80
	var total:=0
	var largest:=0
	var started:=Time.get_ticks_usec()
	for n in frames:
		if proof and n not in [0,38,67,103,159]:continue
		gaze.pose(n*dt)
		for col in motion.ANGLES.size():
			motion.frame(camera,motion.ANGLES[col])
			check(camera.projection==Camera3D.PROJECTION_PERSPECTIVE,"torso perspective")
			for wait in 2:await RenderingServer.frame_post_draw
			var view:=stage.get_texture().get_image()
			view.convert(Image.FORMAT_RGB8)
			panel.blit_rect(view,Rect2i(Vector2i.ZERO,GAZE_TILE),Vector2i((GAZE_TILE.x+6)*col,0))
		var still:=panel.save_webp_to_buffer(true,quality)
		if not proof and n==0:
			while still.size()>32000 and quality>.65:
				quality-=.025
				still=panel.save_webp_to_buffer(true,quality)
		total+=still.size()
		largest=maxi(largest,still.size())
		if proof:media["frame_%03d.webp"%n]=still
		else:
			if n==0:media["standing.webp"]=panel.save_webp_to_buffer(true,.94)
			walk_frame(body,still,size,n,dt)
	if not proof:media["look-around.webp"]=webp_chunk("RIFF",body)
	var bytes:=0
	for file in media:bytes+=media[file].size()
	print("GAZE media_bytes=",bytes," quality=",quality," mean=",total/(5 if proof else frames)," largest=",largest,
		" capture_ms=",(Time.get_ticks_usec()-started)/1000," peak=",OS.get_static_memory_peak_usage())
	check(bytes<((512 if proof else 7168)*1024)-4096,"torso capture reservation")
	studio.open_studio()
	studio.select_view(KEY_U)
	check(studio.is_processing() and rig.body.mesh==restored,"start restored torso loop")
	var origin:Vector3=studio.camera.position
	studio._process(1.35)
	studio.select_view(KEY_LEFT)
	check(studio.camera.position.distance_to(origin)>.5 and is_equal_approx(studio._seconds,1.35),"orbit without restarting")
	studio.select_view(KEY_U)
	check(not studio.is_processing() and rig.body.mesh==restored and rig.get_bone_global_pose(skull).is_equal_approx(neutral),"return to restored portrait")
	studio.select_view(KEY_1)
	check(rig.body.mesh==rig.geometry and rig.body.material_override==null,"restore studio after torso playback")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique torso capture folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],7,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(rig.LIBRARY),
		"proof":proof,"angles":motion.ANGLES,"distance":motion.DISTANCE,"height":motion.HEIGHT,
		"projection":"Perspective","cap":false,"frames":frames,"fps":GAZE_FPS,"seconds":motion.DURATION,"blinks":closed,
		"quality":quality,"capture":FileAccess.get_sha256(get_script().resource_path)}
	for file in ["human","joint_fit","face_fit","workwear","studio","upper_body","survivor_portrait","torso_gaze"]:
		record[file]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/"+file+".gd"))
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"torso manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})

func portrait_review(stage:SubViewport,studio:Node3D,camera:Camera3D,receipt:String,proof:bool)->void:
	var rig:Skeleton3D=studio.model
	studio.joint_fit=true
	studio.relaxed_posture=true
	studio.show_workwear()
	var suit=studio.workwear
	var original:ArrayMesh=suit.clothes
	var fit=studio.FaceFit
	var refining:="--refine" in OS.get_cmdline_user_args()
	var restoring:="--restore-face" in OS.get_cmdline_user_args()
	var torso:="--torso-gaze" in OS.get_cmdline_user_args()
	if (refining or restoring) and not torso:
		studio.show_face(true,false,restoring)
		original=rig.body.mesh
	camera.cull_mask=1
	fit.background(camera.environment)
	studio.configure_clay_occlusion(camera.environment)
	for lamp in stage.get_children():
		if lamp is DirectionalLight3D:fit.light(lamp)
	suit.stand(1.)
	if torso:
		await torso_review(stage,studio,camera,receipt,proof)
		return
	fit.frame(camera,rig,true)
	for pass_id in 2:await anatomy_cost(stage,rig,false,suit)
	var before:=OS.get_static_memory_usage()
	var start:=Time.get_ticks_usec()
	if restoring:studio.show_restored()
	else:studio.show_face(true,false,refining)
	print("FACE build_us=",Time.get_ticks_usec()-start," bytes=",OS.get_static_memory_usage()-before)
	var revised:ArrayMesh=rig.body.mesh
	portrait_fit(suit.clothes if restoring else original,revised,refining,restoring)
	if failures:return
	for pass_id in 2:await anatomy_cost(stage,rig,false,suit,studio.Portrait if restoring else null)
	var tile:=Vector2i(390,426) if proof else Vector2i(612,670)
	if refining:tile=Vector2i(418,458) if proof else Vector2i(650,712)
	if restoring:tile=Vector2i(436,476) if proof else Vector2i(800,874)
	stage.size=tile
	var size:=Vector2i(fit.ANGLES.size()*(tile.x+6)-6,2*tile.y+6)
	var media:={}
	var bytes:=0
	var caption:=arm_label(stage,10 if proof else 16)
	caption.position.y=6 if proof else 11
	caption.add_theme_font_size_override("font_size",13 if proof else 21)
	var sheets:=["grey","textured"]
	if restoring:sheets=["comparison"]
	elif not refining:sheets.append("comparison")
	for name in sheets:
		var compare:bool=name=="comparison" or refining
		var sheet:=Image.create_empty(size.x,size.y,false,Image.FORMAT_RGB8)
		sheet.fill(Color("19262e"))
		for row in 2:
			var perspective:=compare or row==0
			if restoring:
				if row==0:studio.show_face(true,false,true)
				else:studio.show_restored()
				caption.text="Previous" if row==0 else "Restored"
				check(rig.body.mesh==(original if row==0 else revised),"compare restored portrait with last revision")
			elif refining:
				studio.show_face(true,name=="grey",row==1)
				caption.text="Previous" if row==0 else "Refined"
				check(rig.body.mesh==(original if row==0 else revised),"matched portrait revisions")
			else:
				studio.show_face(not compare or row==1,name=="grey")
				caption.text=("Earlier" if row==0 else "Rebuilt") if compare else ("Perspective" if perspective else "Orthographic")
			for col in fit.ANGLES.size():
				caption.visible=col==0 and not restoring
				studio.walk_frame(camera,false,fit.ANGLES[col],-1.)
				fit.frame(camera,rig,perspective)
				if restoring and row==1:studio.Portrait.look(rig,Vector2.ZERO,0.)
				check(camera.projection==(Camera3D.PROJECTION_PERSPECTIVE if perspective else Camera3D.PROJECTION_ORTHOGONAL),"portrait projection")
				var span:float=2.*fit.DISTANCE*tan(deg_to_rad(camera.fov)*.5) if perspective else camera.size
				check(is_equal_approx(span,fit.HEIGHT),"matched vertical coverage")
				for wait in 2:await RenderingServer.frame_post_draw
				var image:=stage.get_texture().get_image()
				image.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(image,Rect2i(Vector2i.ZERO,tile),Vector2i(col*(tile.x+6),row*(tile.y+6)))
		var quality:=.81 if proof else .945
		if refining:quality=.82 if proof else .94
		if restoring:
			var closeups:=Image.create_empty(tile.x*2+6,tile.y*2+6,false,Image.FORMAT_RGB8)
			closeups.fill(Color("19262e"))
			for col in 4:
				var rect:=Rect2i(col*(tile.x+6),tile.y+6,tile.x,tile.y)
				closeups.blit_rect(sheet,rect,Vector2i((col%2)*(tile.x+6),(col/2)*(tile.y+6)))
			media["textured.webp"]=closeups.save_webp_to_buffer(true,.82 if proof else .94)
			media["eyes.webp"]=await portrait_eyes(stage,studio,camera,proof)
			bytes+=media["textured.webp"].size()+media["eyes.webp"].size()
			sheet.resize(size.x/2,size.y/2,Image.INTERPOLATE_LANCZOS)
			quality=.79 if proof else .89
		var data:=sheet.save_webp_to_buffer(true,quality)
		media[name+".webp"]=data
		bytes+=data.size()
	caption.free()
	print("FACE media_bytes=",bytes," proof=",proof)
	var cap_kib:=384 if proof else 1792
	if refining:cap_kib=256 if proof else 896
	if restoring:cap_kib=160 if proof else 640
	check(bytes<cap_kib*1024-4096,"portrait capture reservation")
	studio.open_studio()
	var previous:Environment=studio.camera.environment
	var toggle:=KEY_S if restoring else (KEY_H if refining else KEY_F)
	studio.select_view(toggle)
	check(studio.camera.projection==Camera3D.PROJECTION_PERSPECTIVE and rig.body.mesh==revised,"start face comparison")
	if restoring:
		studio.select_view(KEY_I)
		for i in 60:studio._process(1./60.)
		var pose:Vector2=rig.body.get_instance_shader_parameter(&"lid_pose")
		check(not studio.is_processing() and pose.is_equal_approx(Vector2(studio.Portrait.REST,0.)),"studio returns to serious rest after blink")
	var fixed:Transform3D=studio.camera.transform
	studio.select_view(KEY_G)
	studio.select_view(KEY_O)
	check(studio.camera.transform.is_equal_approx(fixed),"same optical centre")
	check(rig.body.material_override!=null and studio.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"clay orthographic")
	studio.select_view(toggle)
	check(rig.body.mesh==original,"restore previous fit")
	if restoring:
		studio.select_view(KEY_H)
		studio.select_view(KEY_F)
		check(rig.body.mesh==suit.clothes,"keep the earlier jaw study selectable")
		studio.select_view(KEY_S)
		check(rig.body.mesh==revised and studio.camera.transform.is_equal_approx(fixed),"restore cached portrait at the same angle")
	if refining:
		studio.select_view(KEY_F)
		check(rig.body.mesh==suit.clothes,"restore jaw fit after refinement")
	studio.select_view(KEY_1)
	check(rig.body.mesh==rig.geometry and rig.body.material_override==null and not suit.arms.visible,"leave portrait review")
	check(studio.camera.environment==previous and studio._rim.visible and studio.camera.projection==Camera3D.PROJECTION_ORTHOGONAL,"restore studio lights and lens")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique portrait folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],2,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(rig.LIBRARY),
		"cap":false,"proof":proof,"angles":fit.ANGLES,"distance":fit.DISTANCE,"height":fit.HEIGHT,
		"rows":["Perspective","Orthographic"],"comparison":["Earlier","Rebuilt"]}
	if refining:
		record["rows"]=["Previous","Refined"]
		record["comparison"]=record["rows"]
		record["projection"]="Perspective"
	if restoring:
		record["rows"]=[[0,36],[90,-55]]
		record["comparison"]=["Previous","Restored"]
		record["eyes"]=["Rest","Glance","Blink","Rest"]
		record["projection"]="Perspective"
		record["reference_blob"]=studio.Portrait.REFERENCE
		record["survivor_portrait"]=FileAccess.get_sha256(studio.Portrait.resource_path)
	for file in ["human","joint_fit","face_fit","workwear","studio","upper_body"]:
		record[file]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/"+file+".gd"))
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"portrait manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})

func anatomy_review(stage:SubViewport,figure:Node3D,camera:Camera3D,receipt:String) -> void:
	remove_studio_cap(figure)
	figure.study_gait=true
	var upper:="--anatomy-upper" in OS.get_cmdline_user_args()
	var control_only:="--control-only" in OS.get_cmdline_user_args()
	if control_only and not upper:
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
	var joints:="--anatomy-joints" in OS.get_cmdline_user_args()
	var rear:="--anatomy-rear" in OS.get_cmdline_user_args() and upper
	var shoulder:="--anatomy-deltoid" in OS.get_cmdline_user_args() and upper
	var triceps:=shoulder and "--anatomy-triceps" in OS.get_cmdline_user_args()
	var axilla:="--anatomy-axilla" in OS.get_cmdline_user_args() and upper
	var rim_review:=axilla and "--anatomy-rim" in OS.get_cmdline_user_args()
	var girdle:=upper and "--anatomy-girdle" in OS.get_cmdline_user_args()
	var original_girdle:="--original-girdle" in OS.get_cmdline_user_args()
	var contours:=girdle or rear or shoulder or axilla or ("--anatomy-contours" in OS.get_cmdline_user_args() and upper)
	if upper:
		figure.visible=false
		if not control_only:
			studio.rebuilt=girdle and not original_girdle
			before=OS.get_static_memory_usage()
			start=Time.get_ticks_usec()
			studio.show_upper()
			if not rig.upper_body:
				check(false,"grey torso construction")
				return
			print("UPPER build_us=",Time.get_ticks_usec()-start," bytes=",OS.get_static_memory_usage()-before,
				" vertices=",rig.upper_body.surface_get_array_len(0)," triangles=",rig.upper_body.surface_get_array_index_len(0)/3)
		if girdle and "--face-fit" in OS.get_cmdline_user_args():
			await portrait_review(stage,studio,camera,receipt,proof)
			return
		if girdle and "--posture" in OS.get_cmdline_user_args():
			camera.cull_mask=1
			camera.environment.background_mode=Environment.BG_COLOR
			camera.environment.background_color=Color("314450")
			await walk_study(stage,studio,camera,receipt,proof)
			return
		for trial in 2:await anatomy_cost(stage,rig,false)
		if control_only:return
		upper_fit(rig)
		if failures:return
		if not girdle and "--anatomy-walk" in OS.get_cmdline_user_args():
			await walk_study(stage,studio,camera,receipt,proof)
			return
	elif details or joints:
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
	var rim:DirectionalLight3D
	var key_light:DirectionalLight3D
	var original_far:=camera.far
	var limit:=1048576 if proof else 3145728
	var sets:=[
		["t-pose",0,Vector2i(1170,1080),2,[0.,36.,90.,180.],[0.]],
		["standing",0,Vector2i(580,1160),4,[0.,40.,90.,180.],[1.]],
		["sleeves",1,Vector2i(1160,510),2,[0.,180.],[0.]],
		["arms",1,Vector2i(560,1140),4,[15.,66.,110.,154.],[1.]],
		["hands",2,Vector2i(554,840),4,[0.,-58.,74.,180.],[0.,1.]]]
	if upper:
		limit=(180 if proof else 960)*1024
		camera.cull_mask=1
		camera.environment.background_mode=Environment.BG_COLOR
		camera.environment.background_color=Color("314450")
		camera.environment.ambient_light_energy=.29
		studio.configure_clay_occlusion(camera.environment)
		for node in stage.get_children():
			if node is DirectionalLight3D:
				if node.position.z>0.:rim=node
				if node.shadow_enabled:
					key_light=node
					node.look_at_from_position(Vector3(4,5,-3.45),Vector3.ZERO)
					node.light_energy=.94
					node.light_color=Color("fffdfa")
				elif node.light_energy<.3:node.light_energy=.20
		sets=[
			["torso",4,Vector2i(1050,802),2,[0.,180.],[0.,1.]],
			["shoulders",5,Vector2i(856,750),3,[16.,48.,153.],[0.,1.]],
			["extended",7,Vector2i(1570,648),1,[0.,12.,172.],[0.]],
			["lowered",8,Vector2i(504,1272),4,[6.,51.,100.,161.],[1.]],
			["axilla",6,Vector2i(972,728),2,[21.,159.],[0.,1.]]]
		if contours:
			limit=(96 if proof else 476)*1024
			# Neutral, raking light across the muscle planes and elbow crease.
			camera.environment.ambient_light_color=Color.WHITE
			camera.environment.ambient_light_energy=.165
			for node in stage.get_children():
				if node is DirectionalLight3D:
					node.light_color=Color.WHITE
					if node.shadow_enabled:
						node.look_at_from_position(Vector3(4.5,4.6,-3.6),Vector3.ZERO)
						node.light_energy=1.
						node.light_angular_distance=4.
						node.directional_shadow_max_distance=4.5
					elif node.light_energy<.3:
						node.look_at_from_position(Vector3(-4,1,-2.),Vector3.ZERO)
						node.light_energy=.22
					else:
						node.look_at_from_position(Vector3(-3,2,4),Vector3.ZERO)
						node.light_energy=.76
			sets=[
				["upper-arms",9,Vector2i(902,728),3,[8.,65.,154.],[0.,1.]],
				["elbows",10,Vector2i(828,712),3,[14.,80.,153.],[0.,1.]],
				["abdomen",11,Vector2i(800,852),3,[0.,30.,-35.],[0.,1.]],
				["underarms",6,Vector2i(906,748),3,[26.,-6.,148.],[0.,1.]]]
			if girdle:
				limit=(128 if proof else 640)*1024
				sets=[
					["torso-t",4,Vector2i(1140,884),2,[0.,36.,144.,180.],[0.]],
					["torso-rest",4,Vector2i(1140,884),2,[0.,36.,144.,180.],[1.]],
					["span",4,Vector2i(2132,786),1,[0.,180.],[0.]],
					["profile",4,Vector2i(784,936),2,[85.,122.],[1.]]]
				if not original_girdle:sets.append(["breadth",4,Vector2i(948,920),2,[0.,0.],[1.]])
			elif axilla:
				limit=(24 if proof else 104)*1024
				if rim_review and not proof:limit=64*1024
				sets=[
					["inner-front",6,Vector2i(802,708),3,[32.,-4.,-35.],[0.,1.]],
					["inner-back",6,Vector2i(802,708),3,[122.,139.,174.],[0.,1.]]]
			elif rear:
				limit=(20 if proof else 68)*1024
				sets=[
					["arm-planes",9,Vector2i(756,614),3,[12.,67.,152.],[0.,1.]],
					["rear-fold",6,Vector2i(732,620),3,[178.,124.,148.],[0.,1.]]]
			elif triceps:
				limit=(24 if proof else 112)*1024
				sets=[
					["rear-shoulder",12,Vector2i(850,754),3,[90.,127.,165.],[0.,1.]],
					["triceps",12,Vector2i(808,734),3,[103.,139.,174.],[0.,1.]]]
			elif shoulder:
				limit=(32 if proof else 160)*1024
				sets=[
					["shoulder",12,Vector2i(930,802),3,[6.,39.,162.],[0.,1.]],
					["outer-arm",12,Vector2i(864,814),3,[62.,90.,121.],[0.,1.]]]
	elif details:
		limit=(240 if proof else 1280)*1024
		sets=[
			["shoulders",3,Vector2i(804,660),4,[0.,34.,149.,180.],[0.,1.]],
			["hands",2,Vector2i(636,872),4,[0.,-51.,68.,169.],[0.,1.]]]
	elif joints:
		limit=(68 if proof else 352)*1024
		sets=[
			["underarms",3,Vector2i(768,648),3,[0.,34.,149.],[0.,1.]],
			["knuckles",2,Vector2i(696,864),3,[0.,-46.,164.],[0.,1.]]]
	var original_rim_angle:=0.
	if upper:
		# Use the same single shadow source as the grey fitting studio.
		original_rim_angle=rim.light_angular_distance
		key_light.shadow_enabled=false
		studio.configure_clay_rim(camera,rim)
	studio.label.visible=true
	for spec in sets:
		var cell:Vector2i=spec[2]
		if spec[0] in ["outer-arm","triceps","inner-back"]:
			# Side light across the insertion makes the change in slope
			# visible on the near-horizontal surface in T-pose.
			var light_from:=Vector3(3.2,5.2,-2.4) if triceps or axilla else Vector3(5.,2.8,-1.7)
			key_light.look_at_from_position(light_from,Vector3.ZERO)
		if proof:cell=Vector2i(cell*.4) if joints or upper else (Vector2i(cell*.44) if details else cell/2)
		if proof and contours:cell=Vector2i(spec[2]*.36)
		if proof and (rear or axilla):cell=Vector2i(spec[2]*.30)
		if proof and shoulder:cell=Vector2i(spec[2]*(.30 if triceps else .34))
		var columns:int=spec[3]
		var rows:int=spec[4].size()*spec[5].size()/columns
		var sheet:=Image.create_empty(columns*(cell.x+6)-6,rows*(cell.y+6)-6,false,Image.FORMAT_RGB8)
		sheet.fill(Color("101d26"))
		stage.size=cell
		studio.label.add_theme_font_size_override("font_size",13 if proof else 20)
		studio.label.position=Vector2(9,8) if proof else Vector2(18,16)
		if rear or triceps or axilla:studio.label.add_theme_font_size_override("font_size",10 if proof else 17)
		var index:=0
		if upper and spec[1]==6 and not axilla:
			# Light from below to separate the front and back folds.
			studio_light(stage,Vector3(-2,-3,-2),Color.WHITE,.31 if contours else .33)
		for pose in spec[5]:
			for angle in spec[4]:
				var left:bool=spec[1]>0 and index%columns>=columns/2
				if upper:left=spec[1] not in [4,11] and columns>1 and index%columns>=(columns+1)/2
				if rear:left=true
				if shoulder:left=spec[0]=="triceps"
				if axilla:left=spec[0]=="inner-back"
				if spec[0]=="breadth":studio.rebuilt=index==1
				studio.frame(camera,spec[1],pose,angle,0.,left,joints)
				if spec[0]=="sleeves":camera.size=.47
				var title:="T-pose" if pose==0. else "Relaxed"
				if spec[1]>0 and spec[1]!=11:title+="   L" if left else "   R"
				if upper:
					if girdle:
						title="T-pose" if pose==0. else "Relaxed"
						if spec[0]=="breadth":
							title="Earlier" if index==0 else "Rebuilt"
							check(rig.narrow_girdle==(index==1),"matched comparison rig")
						# One orthographic scale across variants, including
						# negative space from the waist to the shoulders.
						var center:=Vector3(0.,1.023,0.)
						var pitch:=.03
						if angle==36. or angle==144.:pitch=.62 if pose==0. else .34
						camera.size=.762 if spec[0]=="span" else .737
						camera.look_at_from_position(center+Vector3(0.,pitch,-3.),center)
					elif axilla:
						# Center each pose on the same anatomical landmark and
						# keep the original triceps light and pitch at 139°.
						var side:float=-1. if left else 1.
						var aim:Vector3=rig.global_transform*Vector3(lerpf(.194,.162,pose)*side,
							lerpf(1.397,1.365,pose),.028 if left else -.028)
						var pitches:=[-1.42,-.48,-.43] if left else [-.98,-3.35,-1.65]
						camera.size=.241
						camera.look_at_from_position(aim+Vector3(0.,pitches[index%columns],-3.),aim)
					elif shoulder:
						# Use the studio's elevated side views. The wider front
						# sheet includes more chest and the whole shoulder cap.
						if spec[0]=="shoulder":camera.size*=1.08
						elif spec[0]=="triceps":
							# Look across the back of the left arm. Follow the
							# attachment down as the humerus rotates.
							var joint:Transform3D=rig.global_transform*rig.get_bone_global_pose(rig.joints.UpperArm_L)
							var aim:=joint*Vector3(-.105,0.,.019)
							var pitch:float=[lerpf(4.6,.18,pose),lerpf(2.,-.48,pose),-.43][index%columns]
							camera.size=lerpf(.237,.304,pose)
							camera.look_at_from_position(aim+Vector3(0.,pitch,-3.),aim)
					elif contours:
						# Pitch the middle view clear of the forearm in extension.
						var pitch:float={
							9:[-.31,lerpf(3.8,.3,pose),-.24],
							10:[-.29,lerpf(3.9,.15,pose),.53],
							11:[0.,.59,-.34],
							6:[-.98,-3.36,-1.92]}[spec[1]][index%columns]
						if rear and spec[1]==6:
							pitch=[-.32,lerpf(-2.51,-.85,pose),-1.92][index%columns]
							camera.size=.268
						var aim:=Vector3(0,.91,0)
						camera.look_at_from_position(aim+Vector3(0,pitch,-3.),aim)
					elif spec[1]==4:
						title="T-pose" if pose==0. else "Relaxed"
						camera.size=.692
						var center:=Vector3(0.,1.043,0.)
						camera.look_at_from_position(center+Vector3(0.,.03,-3.),center)
					elif spec[1] in [5,7]:
						var aim:=Vector3(0,.91,0)
						var elevation:float={16.:-.97,48.:1.8,153.:-.85,0.:.05,12.:2.1,172.:-.37}[angle]
						camera.look_at_from_position(aim+Vector3(0,elevation,-3.),aim)
				if spec[1]==3:
					if joints:
						var target:=Vector3(0,.91,0)
						camera.look_at_from_position(target+Vector3(0,.8 if angle==34. else -.51,-3.),target)
					elif angle==0. or angle==180.:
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
				if rim_review and angle==122. and pose==1.:
					var contrast:=ridge_contrast(image,camera.size,true)
					camera.far=original_far
					rim.shadow_enabled=false
					rim.light_angular_distance=original_rim_angle
					key_light.shadow_enabled=true
					var original:=0.
					for trial in 2:original=await rim_cost(stage,rim)
					key_light.shadow_enabled=false
					studio.configure_clay_rim(camera,rim)
					var revised:=0.
					for trial in 2:revised=await rim_cost(stage,rim)
					print("RIM original=",original," revised=",revised," saved=",contrast)
					check(contrast<12. and absf(contrast-revised)<3.,"soft inside edge at 122 degrees")
					check(original>contrast*2.,"reproduce the old rear light leak")
				if axilla and angle in [32.,139.] and pose==1.:
					if angle==139. and "--anatomy-ridge" in OS.get_cmdline_user_args():
						var peak:=ridge_contrast(image,camera.size)
						print("RIDGE mean_peak=",peak)
						check(peak<30.,"no narrow highlight along the relaxed rear fold")
					var lit:=axilla_shadow(image,camera.size)
					# Repeat the same view with the original wide occlusion
					# and then direct lighting only. Keep the saved view intact.
					var env:=camera.environment
					check(env.ssao_enabled,"clay contact shading enabled")
					env.ssao_radius=.107
					env.ssao_intensity=3.
					env.ssao_light_affect=.8
					for wait in 3:await RenderingServer.frame_post_draw
					var wide:=axilla_shadow(stage.get_texture().get_image(),camera.size)
					env.ssao_enabled=false
					for wait in 3:await RenderingServer.frame_post_draw
					var direct:=axilla_shadow(stage.get_texture().get_image(),camera.size)
					studio.configure_clay_occlusion(env)
					print("AXILLA ",angle," pixels,dark,mean lit=",lit," wide=",wide," no_ssao=",direct)
					check(lit.x==wide.x and lit.x==direct.x,"same inner fold coverage")
					if angle==139.:
						check(lit.y*2<wide.y and abs(lit.z-direct.z)<5,"local fold shadow without broad dark patch")
				sheet.blit_rect(image,Rect2i(Vector2i.ZERO,cell),Vector2i(index%columns,index/columns)*(cell+Vector2i(6,6)))
				index+=1
		var buffer:=PackedByteArray()
		if joints or upper:
			var qualities:=[.84,.77,.68,.55,.42] if proof else [.96,.94,.9,.86,.81,.76,.69]
			if proof and contours:qualities=[.77,.68,.56,.45,.36]
			if rear:qualities=[.62,.50,.42,.33,.23] if proof else [.90,.86,.82,.78,.74,.68,.60,.53,.45]
			if shoulder:qualities=[.64,.56,.47,.38] if proof else [.95,.92,.89,.86,.82,.78,.70,.60]
			if triceps or axilla:qualities=[.64,.55,.44,.33] if proof else [.93,.9,.87,.84,.80,.74,.66,.55]
			if rim_review and not proof:qualities=[.85,.80,.76,.72,.68,.64,.59,.54,.48,.42,.36,.29,.21]
			for quality in qualities:
				buffer=sheet.save_webp_to_buffer(true,quality)
				if buffer.size()<=(limit-4096)/sets.size():break
		elif details:
			for quality in ([.81,.75,.65,.55] if proof else [.94,.91,.88,.84]):
				buffer=sheet.save_jpg_to_buffer(quality)
				if buffer.size()<=(limit-4096)/2:break
		else:buffer=sheet.save_jpg_to_buffer(.87 if proof else .95)
		size+=buffer.size()
		media[spec[0]+(".webp" if joints or upper else ".jpg")]=buffer
	print("ANATOMY media_bytes=",size," proof=",proof)
	check(size<limit-4096,"anatomy media allowance")
	if failures:return
	var combined:=girdle and "--anatomy-walk" in OS.get_cmdline_user_args()
	if combined:
		# Return the stage to the outfit lighting before drawing the same
		# subject in motion. Keep both sets in one verified receipt.
		studio.label.hide()
		for node in stage.get_children():
			if node is DirectionalLight3D:node.free()
		studio_light(stage,Vector3(3,5,-4),Color("fff3dc"),.88,true)
		studio_light(stage,Vector3(-3,1,-2),Color("c4dfff"),.21)
		studio_light(stage,Vector3(-2,2,4),Color("c7ecff"),.82)
		camera.environment.ambient_light_color=Color("d4e5fc")
		camera.size=2.16
		camera.look_at_from_position(Vector3(0,1.09,-4),Vector3(0,.90,0))
		rig.transform=Transform3D.IDENTITY
		await walk_study(stage,studio,camera,receipt,proof,media)
		if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique anatomy review directory")
		return
	for file in media:arm_save(folder,file,media[file],3,files)
	var record:={"run":receipt,"images":files,"study":FileAccess.get_sha256(rig.LIBRARY),
		"rig":FileAccess.get_sha256(rig.get_script().resource_path),"bones":rig.get_bone_count(),"cap":false,"proof":proof,"details":details}
	if joints:record["joints"]=true
	if combined:
		record["workwear"]=FileAccess.get_sha256(studio.workwear.get_script().resource_path)
		record["period"]=studio.workwear.PERIOD
		record["frames"]=4 if proof else 30
		record["narrow_walk"]=rig.narrow_girdle
	if upper:record["upper"]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/upper_body.gd"))
	if contours:
		record["contours"]=true
		if girdle:record["girdle"]="original" if original_girdle else "revised"
		if rear:record["rear"]=true
		if shoulder:record["deltoid"]=true
		if triceps:record["triceps"]=true
		if axilla:record["axilla"]=true
		if "--anatomy-ridge" in OS.get_cmdline_user_args():record["ridge"]=true
		if rim_review:record["rim"]=true
		record["studio"]=FileAccess.get_sha256(studio.get_script().resource_path)
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"anatomy manifest limit")
	if not failures:arm_save(folder,"review.json",manifest,1,{})
	print("ANATOMY_REVIEW ",folder," files=",files.size())
	studio.open_studio()
	var dressed_environment:Environment=studio.camera.environment
	var dressed_far:float=studio.camera.far
	var dressed_angle:float=studio._rim.light_angular_distance
	if upper:
		for key in [KEY_8,KEY_9,KEY_0,KEY_D]:
			studio.select_view(key)
			var view_size:float={KEY_8:.437,KEY_9:.249,KEY_0:.435,KEY_D:.369}[key]
			var span:float=studio.camera.size*minf(1.,float(stage.size.x)/stage.size.y)
			check(rig.body.mesh==rig.upper_body and absf(span-view_size*1.12)<.001,"grey detail view "+str(key))
		for key in [KEY_5,KEY_T,KEY_6,KEY_7,KEY_LEFT,KEY_UP,KEY_L]:
			studio.select_view(key)
		check(rig.body.mesh==rig.upper_body and is_equal_approx(rig.body.get_blend_shape_value(0),.1),"rotate and blend grey study")
		check(studio.camera.environment!=dressed_environment and studio.camera.environment.ssao_enabled,"isolated clay shading")
		check(studio._rim.shadow_enabled and studio.camera.far==8.,"clay rear shadow")
		studio.select_view(KEY_L)
		if girdle:
			var selected:=rig.upper_body as ArrayMesh
			var selected_skin:=rig.body.skin as Skin
			studio.select_view(KEY_B)
			check(rig.narrow_girdle==original_girdle and rig.body.mesh!=selected,"compare the other shoulder study")
			studio.select_view(KEY_B)
			check(rig.body.mesh==selected and rig.body.skin==selected_skin and rig.narrow_girdle!=original_girdle,"return to selected shoulder study")
			studio.select_view(KEY_C)
			check(rig.narrow_girdle!=original_girdle and studio.workwear.arms.skin==selected_skin,"clay to fitted workwear")
			var outfit=studio.workwear
			studio.select_view(KEY_W)
			studio._process(.27)
			var phase:float=studio._seconds
			var ankle:Vector3=rig.joint_position("Foot_L")
			studio.select_view(KEY_B)
			check(rig.narrow_girdle==original_girdle and not outfit.arms.visible and studio.workwear.arms.visible,"only selected sleeves visible")
			check(studio.walking and studio._seconds==phase and rig.joint_position("Foot_L").is_equal_approx(ankle),"same stride during comparison")
			studio.select_view(KEY_B)
			check(studio.workwear==outfit and rig.body.skin==outfit.arms.skin,"return to cached outfit")
			studio.select_view(KEY_5)
			check(rig.body.mesh==selected and not studio.walking and not studio.workwear.arms.visible,"return from walk to selected torso")
	studio.select_view(KEY_4)
	if girdle:check(not rig.narrow_girdle,"restore dressed bind pose")
	check(studio.camera.environment==dressed_environment,"restore dressed lighting")
	check(not studio._rim.shadow_enabled and studio.camera.far==dressed_far,"restore dressed light and range")
	check(studio._rim.light_angular_distance==dressed_angle,"restore dressed rim angle")
	var shoulder_span:float=studio.camera.size*minf(1.,float(stage.size.x)/stage.size.y)
	check(rig.body.mesh==rig.geometry and absf(shoulder_span-.407*1.12)<.001,"studio shoulder close-up")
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

func bake_survivor(destination:=SURVIVOR_LIBRARY,finish:=Callable()) -> void:
	var study:="--study-survivor" in OS.get_cmdline_user_args()
	if study:
		destination=preload("res://addons/addon_character_calibration/mannequin.gd").STUDY
		if DirAccess.make_dir_recursive_absolute(destination.get_base_dir())!=OK:
			check(false,"create survivor study directory")
			return
	var packet:=preload("res://authoring/lab_survivor/construction.gd")
	var source_bytes:=packet.extract(FileAccess.get_file_as_bytes(SURVIVOR_SOURCE))
	if source_bytes.is_empty():
		check(false,"survivor construction integrity")
		return
	var digest:=packet.digest(source_bytes)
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
	if not knees and not finish.is_valid() and ResourceLoader.exists(destination):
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
	if doc.append_from_buffer(source_bytes,ProjectSettings.globalize_path(SURVIVOR_SOURCE.get_base_dir())+"/",state)!=OK:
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
	if finish.is_valid() and not finish.call(library):return
	check(ResourceSaver.save(library,destination,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)==OK,"save mesh library")
	print("SURVIVOR_BAKE ",meshes.size()," parts ",digest)

# First-person footage comes from the yard camera and the real motor.
# Two 60 Hz simulation ticks per output frame, regardless of encoder time.
const HAND_SIZE:=Vector2i(1152,648)
const HAND_DT:=1./60.

func hand_extent(yard:Node,tag:String)->Rect2:
	var hand:MeshInstance3D=yard.body.parts["Hand"+tag]
	var points:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var bounds:=Rect2()
	var first:=true
	for point in points:
		if point.y<.016:continue
		var uv:Vector2=yard.view.unproject_position(hand.global_transform*point)/Vector2(HAND_SIZE)
		bounds=Rect2(uv,Vector2.ZERO) if first else bounds.expand(uv)
		first=false
	return bounds

func hand_landmarks(yard:Node,source:Mesh,fit:Mesh)->void:
	var hand:MeshInstance3D=yard.body.parts.HandR
	var raw:=source.surface_get_arrays(0)
	var fitted:=fit.surface_get_arrays(0)
	var rest:PackedVector3Array=raw[Mesh.ARRAY_VERTEX]
	var posed:PackedVector3Array=fitted[Mesh.ARRAY_VERTEX]
	var colors:PackedColorArray=raw[Mesh.ARRAY_COLOR]
	var uv:PackedVector2Array=fitted[Mesh.ARRAY_TEX_UV]
	var index_count:=0
	var max_error:=0.
	var middle_count:=0
	var nail_count:=0
	var pad_count:=0
	var lifted:=false
	for i in rest.size():
		var p:=rest[i]
		if p.y<.054:continue
		if uv[i]!=raw[Mesh.ARRAY_TEX_UV][i]:
			if p.x<-.032 and colors[i].a>=.995:nail_count+=1
			elif p.x>-.0195 and p.x<.002 and colors[i].a<.995:pad_count+=1
			else:check(false,"only remap thumb and middle")
		if colors[i].a>=.995 or p.x>=.002:continue
		# Compare the actual 05B index vertex by vertex, including its web.
		var curl:=smoothstep(-.021,-.016,p.x)
		var q1:=Quaternion(Vector3.LEFT,(.22+.055*curl)*smoothstep(.093,.12,p.y))
		var q2:=Quaternion(Vector3.LEFT,(.03+.36*curl)*smoothstep(.114,.141,p.y))
		var q3:=Quaternion(Vector3.LEFT,.065*smoothstep(.143,.158,p.y))
		var tip:=Vector3(0,.15,-.021)
		var mid:=Vector3(0,.128,-.007)
		var base:=Vector3(0,.092,0)
		var old:=base+q1*(mid+q2*(tip+q3*(p-tip)-mid)-base)
		if p.x<-.0195:
			index_count+=1
			max_error=maxf(max_error,posed[i].distance_to(old))
		else:
			middle_count+=1
			if p.distance_to(Vector3(-.008,.1665,-.0458))<.0002:
				var a:Vector2=yard.view.unproject_position(hand.global_transform*old)
				var b:Vector2=yard.view.unproject_position(hand.global_transform*posed[i])
				print("HANDS middle vertex=",i," before=",a," after=",b)
				lifted=a.y-b.y>7. and a.y-b.y<17.
	print("HANDS index=",index_count," error_mm=",max_error*1000.," middle=",middle_count," thumb_uv=",nail_count," pad_uv=",pad_count)
	check(index_count==241 and max_error<.00001,"original index preserved")
	check(middle_count==241 and lifted,"small middle fingertip lift")
	check(nail_count>150 and pad_count>90,"middle pad and thumbnail fitted")

const StudyHands=preload("res://addons/addon_character_calibration/anatomy/survivor_hands.gd")

func check_default_hands(yard:Node)->void:
	var hands:StudyHands=yard.character.study_hands
	check(hands!=null and yard.body.empty_pose==hands.rest and hands.rest.right==hands.current,
		"revised index and thumb selected without comparison keys")
	check(yard.body.parts.HandR.mesh==hands.current and yard.body.parts.HandL.mesh==hands.rest.left,
		"both fitted hands visible on an empty slot")
	# One UV2 chart covers both hands. The primary UVs and vertex weights
	# still carry the fitted digits, nail splits and tongue of the web.
	var l:=hands.rest.left.surface_get_arrays(0)
	var r:=hands.current.surface_get_arrays(0)
	var skin:ShaderMaterial=hands.current.surface_get_material(0)
	check(hands.rest.left.surface_get_material(0)==skin and skin.get_shader_parameter("palm")!=null and skin.get_shader_parameter("free_fingers")==true,"shared palm material and free fingers")
	for slot in [Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
		check(l[slot]!=null and l[slot]==r[slot],"paired skin channel "+str(slot))
	var reflected:PackedVector3Array=Transform3D.FLIP_X*r[Mesh.ARRAY_VERTEX]
	var faces:PackedInt32Array=r[Mesh.ARRAY_INDEX]
	faces.reverse()
	check(l[Mesh.ARRAY_VERTEX]==reflected and l[Mesh.ARRAY_INDEX]==faces,"reflect fitted positions and winding once")
	var normals:PackedVector3Array=Transform3D.FLIP_X*r[Mesh.ARRAY_NORMAL]
	var error:=0.
	for i in normals.size():error=maxf(error,normals[i].distance_to(l[Mesh.ARRAY_NORMAL][i]))
	check(error<.0005,"mirrored normals")
	for key in [KEY_O,KEY_N,KEY_U]:yard.command(key)
	check(yard.body.empty_pose==hands.rest and hands.rest.right==hands.current,"retired shortcuts cannot replace the pair")

func check_support_skin(hands:StudyHands,mesh:Mesh)->void:
	var arrays:=mesh.surface_get_arrays(0)
	var posed:=mesh.surface_get_blend_shape_arrays(0)[0]
	var chart:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	var colors:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var layout:=hands._layout
	check(chart==layout.chart and mesh.surface_get_material(0)==layout.open_material,"support keeps fitted palm")
	# Equal endpoints and flex weights keep the seam welded throughout
	# the normalized blend and the additional wrist-dependent shader curl.
	var at:=colors.size()-layout.duplicates.size()-layout.index_sources.size()
	var broken:=0
	for v:int in layout.index_sources:
		if colors[at].a!=colors[v].a or arrays[Mesh.ARRAY_VERTEX][at]!=arrays[Mesh.ARRAY_VERTEX][v] or posed[Mesh.ARRAY_VERTEX][at]!=posed[Mesh.ARRAY_VERTEX][v]:broken+=1
		at+=1
	for v:int in layout.duplicates:
		var src:=v-IndexStudy.FREE if v>=layout.vertex_count-IndexStudy.Rest.DIGIT else v
		if colors[at].a!=colors[src].a or arrays[Mesh.ARRAY_VERTEX][at]!=arrays[Mesh.ARRAY_VERTEX][src] or posed[Mesh.ARRAY_VERTEX][at]!=posed[Mesh.ARRAY_VERTEX][src]:broken+=1
		at+=1
	print("PALM seams=",layout.index_sources.size()+layout.duplicates.size()," broken=",broken)
	check(broken==0,"flex weights, rest and target agree across nail and thumb seams")

func hand_controls(yard:Node)->void:
	var body:Node3D=yard.body
	var actor:Node3D=yard.character
	var hand:MeshInstance3D=body.parts.HandR
	var left:MeshInstance3D=body.parts.HandL
	var right_mesh:=hand.mesh
	var left_mesh:=left.mesh
	var before:Transform3D=yard.view.global_transform
	var foot:Transform3D=yard.player.global_transform
	var normal:Transform3D=hand.transform
	var profile:RefCounted=body.empty_pose
	for key in [KEY_O,KEY_N,KEY_U]:
		yard.command(key)
		check(body.empty_pose==profile and profile.right==right_mesh and profile.left==left_mesh,"no retired hand controls")
	var still:=Vector3.ZERO
	var eye:Transform3D=yard.view.transform
	var pitch:float=actor.look_pitch
	body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
	check(hand.mesh==profile.right and left.mesh==profile.left,"apply both poses on a stationary tick")

	hand_landmarks(yard,body.open_right_hand(),IndexStudy.Rest.fit(body.open_right_hand()))
	var expected:Transform3D=hand.transform
	check(normal.is_equal_approx(expected),"stationary wrist unchanged")
	for angle in [-1.4,-.7,0.,.66,1.36]:
		body.pose(0.,0.,still,true,true,angle,0.,eye.origin)
		for side in ["L","R"]:
			var top:Vector3=body.anchors["Shoulder"+side]
			var elbow:Vector3=body.anchors["Elbow"+side]
			var wrist:Vector3=body.anchors["Wrist"+side]
			check(absf(top.distance_to(elbow)-.30)<.0002 and absf(wrist.distance_to(elbow)-.26)<.0002,
				"05B fixed segment lengths")
	body.grip(true)
	body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
	check(hand.mesh!=profile.right and left.mesh==left_mesh and body.gripping,"keep item grip")
	body.grip(false)
	for special in ["swimming","climbing"]:
		body.set(special,true)
		body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
		check(hand.mesh==body.open_right_hand() and left.mesh==body.open_left_hand(),"traversal rig "+special)
		body.set(special,false)
	body.first_person(false)
	body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
	check(hand.mesh==body.open_right_hand() and left.mesh==body.open_left_hand(),"third person rig")
	body.first_person(true)
	body.pose(.21,0.,still,true,false,pitch,0.,eye.origin)
	check(hand.mesh==body.open_right_hand() and left.mesh==body.open_left_hand() and body.reach==0.,"lower hands")
	yard.command(KEY_P)
	body.pose(.21,0.,still,true,true,pitch,0.,eye.origin)
	check(not body.human and hand.mesh!=profile.right,"H01 unchanged")
	yard.command(KEY_P)
	body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
	check(hand.mesh==profile.right and expected.is_equal_approx(hand.transform),"restore human pose")
	yard.command(KEY_O)
	body.pose(0.,0.,still,true,true,pitch,0.,eye.origin)
	check(hand.mesh==right_mesh and left.mesh==left_mesh and normal.is_equal_approx(hand.transform),"restore paired hands")
	check(before==yard.view.global_transform and foot==yard.player.global_transform,"no camera or motor drift")

func hand_cost(stage:SubViewport,yard:Node,enabled:bool)->void:
	var body:Node3D=yard.body
	var eye:Transform3D=yard.view.transform
	body.pose(0.,0.,Vector3.ZERO,true,true,yard.character.look_pitch,0.,eye.origin)
	var hip:Vector3=body.parts.Pelvis.position
	var eyes:Vector3=body.parts.Head.position
	var inputs:=PackedVector4Array()
	for i in 60:inputs.append(Vector4(0.,sin(TAU*i/60.),.164,1.))
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for i in 8:await RenderingServer.frame_post_draw
	var memory:=OS.get_static_memory_usage()
	var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var start:PackedInt64Array=meter.thread_work()
	var usec:=Time.get_ticks_usec()
	for cycle in 24:
		for state in inputs:body.solve_hands(state,eye,hip,eyes)
	var elapsed:=Time.get_ticks_usec()-usec
	var end:PackedInt64Array=meter.thread_work()
	var retained:=OS.get_static_memory_usage()-memory
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
	var cpu:=0.
	var gpu:=0.
	var draws:=0
	var primitives:=0
	for i in range(0,60,2):
		body.solve_hands(inputs[i],eye,hip,eyes)
		body.fit_skin()
		await RenderingServer.frame_post_draw
		cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
		gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
		draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	print("HANDS cost 05B=",enabled," poses=1440 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1]," elapsed_us=",elapsed,
		" retained=",retained," objects=",objects," frames=30 cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," peak=",OS.get_static_memory_peak_usage())
	check(gpu>0. and draws>0,"measure 05B viewport and draws")
	RenderingServer.viewport_set_measure_render_time(viewport,false)


const IndexStudy=preload("res://addons/addon_character_calibration/anatomy/index_fit.gd")

func index_integrity(base:Mesh,candidate:Mesh)->void:
	var old:=base.surface_get_arrays(0)
	var a:=candidate.surface_get_arrays(0)
	var before:PackedVector3Array=old[Mesh.ARRAY_VERTEX]
	var p:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
	var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL]
	var uv:PackedVector2Array=a[Mesh.ARRAY_TEX_UV]
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	var ids:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var first:=before.size()-5*241
	var join:=first+IndexStudy.ROOT
	var next:=before.size()-IndexStudy.FREE
	var row:=next+IndexStudy.ROOT+1-IndexStudy.STRIDE
	var tip:=row+IndexStudy.STRIDE*IndexStudy.PROFILE.size()
	check(p.size()>tip and base.surface_get_material(0)==candidate.surface_get_material(0),"new digit, same skin and shader")
	if failures:return
	var other_changes:=0
	for i in next:
		var j:=i if i<join else i+IndexStudy.FREE
		if p[i]!=before[j] or uv[i]!=old[Mesh.ARRAY_TEX_UV][j] or colors[i]!=old[Mesh.ARRAY_COLOR][j]:other_changes+=1
	check(other_changes==0,"unchanged wrist, web, thumb and remaining digits")
	var path:=IndexStudy.centreline(before)
	var tip_shift:=p[tip].distance_to(path[-1])
	var drift:=0.
	var centres:=PackedVector3Array([path[0]])
	for k in range(1,IndexStudy.PROFILE.size()):
		var centre:=Vector3.ZERO
		for j in IndexStudy.SIDES:centre+=p[row+k*IndexStudy.STRIDE+j]
		centres.append(centre/IndexStudy.SIDES)
	# Compare at all original landmarks, even where the sculpt uses
	# different spacing around the bends.
	for b in range(1,path.size()-1):
		var t:float=IndexStudy.Rest.SECTIONS[b]
		var k:=1
		while IndexStudy.PROFILE[k].x<t:k+=1
		var weight:=inverse_lerp(IndexStudy.PROFILE[k-1].x,IndexStudy.PROFILE[k].x,t)
		drift=maxf(drift,centres[k-1].lerp(centres[k],weight).distance_to(path[b]))
	print("INDEX tip_mm=",tip_shift*1000.," centroid_mm=",drift*1000.," others=",other_changes)
	check(tip_shift<.00001 and drift<.0015,"restored index pose")
	# Weld the UV splits virtually. Each edge must be paired even when
	# the shader flexes the finger during a stride.
	var vertex:={}
	var welded:=PackedInt32Array()
	var split_errors:=0
	for i in p.size():
		if not vertex.has(p[i]):vertex[p[i]]=i
		var v:int=vertex[p[i]]
		welded.append(v)
		if colors[v].a!=colors[i].a or n[v].dot(n[i])<.999:split_errors+=1
	var boundary:={}
	var repeated:=0
	var inverted:=0
	var flat:=0
	for i in range(0,ids.size(),3):
		for j in 3:
			var edge:=Vector2i(welded[ids[i+j]],welded[ids[i+(j+1)%3]])
			if boundary.has(edge):repeated+=1
			if not boundary.erase(Vector2i(edge.y,edge.x)):boundary[edge]=true
		var x:=ids[i]
		var y:=ids[i+1]
		var z:=ids[i+2]
		if maxi(x,maxi(y,z))<next:continue
		var normal:=(p[z]-p[x]).cross(p[y]-p[x])
		if normal.length_squared()<1.e-19:flat+=1
		if normal.dot(n[x]+n[y]+n[z])<0.:inverted+=1
	print("INDEX open=",boundary.size()," split=",split_errors," inverted=",inverted," zero=",flat,
		" verts=",before.size(),"/",p.size()," tris=",base.surface_get_array_index_len(0)/3,"/",ids.size()/3)
	check(boundary.is_empty() and repeated==0 and split_errors==0 and flat==0 and inverted==0,
		"closed deformed hand with consistent normals")

func thumb_integrity(base:Mesh,candidate:Mesh,rest_size:int)->void:
	var before:=base.surface_get_arrays(0)
	var after:=candidate.surface_get_arrays(0)
	var a:PackedInt32Array=before[Mesh.ARRAY_INDEX]
	var b:PackedInt32Array=after[Mesh.ARRAY_INDEX]
	var last:=rest_size-IndexStudy.FREE
	var first:=last-IndexStudy.Rest.DIGIT
	var fan:=a.find(last-1)
	var band:=fan-fan%3-14*IndexStudy.ROOT*6
	check(a.size()==b.size() and candidate.surface_get_material(0).get_shader_parameter("palm")!=null,"same triangle count and fitted palm")
	if failures:return
	var changed:=0
	var outside:=0
	var shape:=0
	var attributes:=[Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TANGENT]
	var old_bands:=0
	var new_bands:=0
	for i in a.size():
		var x:=a[i]
		var y:=b[i]
		for attr in attributes:
			if attr==Mesh.ARRAY_TANGENT:
				for c in 4:
					if before[attr][4*x+c]!=after[attr][4*y+c]:shape+=1
			elif before[attr][x]!=after[attr][y]:shape+=1
		var original:Vector2=before[Mesh.ARRAY_TEX_UV][x]
		var revised:Vector2=after[Mesh.ARRAY_TEX_UV][y]
		var old_color:Color=before[Mesh.ARRAY_COLOR][x]
		var new_color:Color=after[Mesh.ARRAY_COLOR][y]
		if old_color.a!=new_color.a:shape+=1
		if original!=revised or old_color!=new_color:
			changed+=1
			var web:=i>=band-27 and i<band and x in [636,637,638,639,600]
			if (x<first or x>=last) and not web:outside+=1
		# The diagonal band of accordion folds on the source thumb.
		if x>=first+16 and x<last:
			var old_pixel:=original*IndexStudy.Rest.ATLAS
			var new_pixel:=revised*IndexStudy.Rest.ATLAS
			var normal:=Vector2(.46,.86)
			if old_pixel.x<230 and absf(normal.dot(old_pixel-Vector2(141,701)))<46:old_bands+=1
			if new_pixel.x<230 and absf(normal.dot(new_pixel-Vector2(141,701)))<46:new_bands+=1
	print("THUMB corners=",changed," other_uv=",outside," shape=",shape," bands=",old_bands,"/",new_bands,
		" verts=",base.surface_get_array_len(0),"/",candidate.surface_get_array_len(0))
	check(shape==0 and outside==0 and changed>0,"only thumb UV and tint change")
	check(old_bands>100 and new_bands==0,"keep the transverse folds off the thumb")
	# Check both sides in the rendered index buffer. Either strip can
	# look regular alone while the texture reverses at the shared edge.
	var old_uv:PackedVector2Array=before[Mesh.ARRAY_TEX_UV]
	var uv:PackedVector2Array=after[Mesh.ARRAY_TEX_UV]
	check(uv.slice(first,first+12)==old_uv.slice(first,first+12),"preserve the rest of the thumb root")
	var areas:=PackedFloat32Array()
	var shared:={}
	for start_slot in [band-27,band+66]:
		for slot in range(start_slot,start_slot+27,3):
			var origin:=uv[b[slot]]
			var u:=(uv[b[slot+1]]-origin)*IndexStudy.Rest.ATLAS
			var v:=(uv[b[slot+2]]-origin)*IndexStudy.Rest.ATLAS
			areas.append(u.cross(v))
			for j in range(slot,slot+3):
				if not shared.has(a[j]):shared[a[j]]=b[j]
				check(shared[a[j]]==b[j],"continuous thumb base UVs")
	areas.sort()
	print("THUMB base triangles=",areas.size()," signed areas=",areas[0],"/",areas[-1])
	check(shared.size()==16 and areas[0]*areas[-1]>0. and
		maxf(absf(areas[0]),absf(areas[-1]))<2.*minf(absf(areas[0]),absf(areas[-1])),
		"even thumb base with no fold across the web")

# The visible defect is a vertical light/dark pair. Scan across the full
# web so moving the streak a few pixels still fails. Coordinates refer
# to the stationary 75 degree crop at the native 1152 x 648 viewport.
func check_thumb_streak(crop:Image,scale:int)->void:
	var columns:=PackedFloat32Array()
	for x in range(187,257):
		var total:=0.
		for px in range(x*scale,(x+1)*scale):
			for py in range(89*scale,120*scale):
				total+=crop.get_pixel(px,py).get_luminance()
		columns.append(255.*total/(31*scale*scale))
	# Compare two five-pixel windows, seven pixels apart. The earlier
	# folded projection measured 8.3–8.9 levels on both capture scales.
	var peak:=0.
	for i in range(columns.size()-11):
		var delta:=0.
		for j in 5:delta+=columns[i+j]-columns[i+j+7]
		peak=maxf(peak,absf(delta)/5.)
	print("THUMB web contrast=",peak)
	check(peak<4.5,"no high-contrast vertical strip at the thumb base")

func index_controls(stage:SubViewport,yard:Node,thumb:bool=false)->void:
	# The intermediate arrays are construction checks only. They never
	# replace a live hand or appear on the belt.
	var open:Mesh=IndexStudy.Rest.fit(yard.body.open_right_hand())
	var fit:=IndexStudy.new()
	var index:=fit.build(open)
	var current:Mesh=yard.character.study_hands.current
	if not thumb:index_integrity(open,index)
	# Seam splits add vertices. Compare every indexed triangle corner,
	# including its normal, tangent and flex weight, through the final fit.
	thumb_integrity(index,current,open.surface_get_array_len(0))
	await hand_cost(stage,yard,true)

func little_pad_mm(points:PackedVector3Array,first:int)->float:
	var pad:=first+11*16
	var axis:=Vector3.ZERO
	for j in 16:axis+=points[pad+16+j]-points[pad-16+j]
	axis=axis.normalized()
	var width:=INF
	for j in 8:width=minf(width,(points[pad+j]-points[pad+8+j]).slide(axis).length())
	return width*1000.

# Both cameras draw the same yard and hand transforms on the same frame.
# Reverse viewport order on alternate passes to measure first-pass bias.
func paired_gpu(yard:Node,control:RefCounted)->void:
	var views:Array[SubViewport]=[]
	var hands:Array[MeshInstance3D]=[]
	var originals:=[yard.body.parts.HandL,yard.body.parts.HandR]
	for live in originals:live.hide()
	for i in 2:
		var view:=SubViewport.new()
		view.world_3d=yard.view.get_world_3d()
		view.size=HAND_SIZE
		view.msaa_3d=Viewport.MSAA_4X
		view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		root.add_child(view)
		views.append(view)
		var camera:=Camera3D.new()
		view.add_child(camera)
		camera.fov=yard.view.fov
		camera.near=yard.view.near
		camera.global_transform=yard.view.global_transform
		var layer:=1<<(18+i)
		camera.cull_mask=(yard.view.cull_mask & ~(3<<18)) | layer
		camera.environment=yard.view.environment
		for live in originals:
			var hand:=MeshInstance3D.new()
			view.add_child(hand)
			hand.mesh=live.mesh
			hand.layers=layer
			hand.cast_shadow=live.cast_shadow
			hand.global_transform=live.global_transform
			for key in [&"joint_turn",&"joint_end",&"first_person_depth_scale"]:hand.set_instance_shader_parameter(key,live.get_instance_shader_parameter(key))
			hands.append(hand)
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),true)
	# Use independent buffers for the control comparison too. Drawing
	# one shared mesh twice can hide the cost of switching buffers.
	var repeat_left:Mesh=control.left.duplicate()
	var repeat_right:Mesh=control.right if control.right==originals[1].mesh else control.right.duplicate()
	for pass_id in 6:
		var swap:=pass_id%2
		for i in 2:
			var left:Mesh=repeat_left if pass_id<2 else originals[0].mesh
			var right:Mesh=repeat_right if pass_id<2 else originals[1].mesh
			hands[2*i].mesh=control.left if i==swap else left
			hands[2*i+1].mesh=control.right if i==swap else right
			for side in 2:
				if originals[side].mesh.get_blend_shape_count():
					hands[2*i+side].set_blend_shape_value(0,originals[side].get_blend_shape_value(0))
		for j in 12:await RenderingServer.frame_post_draw
		var baseline:=PackedFloat64Array()
		var trial:=PackedFloat64Array()
		var delta:=PackedFloat64Array()
		var cpu_delta:=PackedFloat64Array()
		for j in 64:
			await RenderingServer.frame_post_draw
			baseline.append(RenderingServer.viewport_get_measured_render_time_gpu(views[swap].get_viewport_rid()))
			trial.append(RenderingServer.viewport_get_measured_render_time_gpu(views[1-swap].get_viewport_rid()))
			delta.append(trial[-1]-baseline[-1])
			var before:=RenderingServer.viewport_get_measured_render_time_cpu(views[swap].get_viewport_rid())
			cpu_delta.append(RenderingServer.viewport_get_measured_render_time_cpu(views[1-swap].get_viewport_rid())-before)
		cpu_delta.sort()
		baseline.sort()
		trial.sort()
		delta.sort()
		var counts:=[]
		for view in views:
			counts.append(Vector2i(view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),
				view.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)))
		print("PAIR_YARD draws_primitives=",counts)
		check(counts[0].y>10000 and counts[0]==counts[1],"matched yard draws and geometry")
		print("PAIR_GPU trial=",pass_id>=2," swap=",swap," frames=64 median_ms=",baseline[32],"/",trial[32]," p90_ms=",baseline[57],"/",trial[57]," paired_delta_ms=",delta[32]," p90_delta_ms=",delta[57]," cpu_delta_ms=",cpu_delta[32])
		check(baseline[0]>0. and trial[0]>0.,"paired viewport GPU timings")
	for view in views:
		RenderingServer.viewport_set_measure_render_time(view.get_viewport_rid(),false)
		view.free()
	for live in originals:live.show()

# Reconstruct the control's vertex format and its original joint shader.
# This is a throwaway measurement in the isolated test. Neither mesh is
# registered as a selectable hand or stored in the player.
func hand_control_surface(fitted:Mesh,source:Mesh)->Mesh:
	var a:=fitted.surface_get_arrays(0)
	a[Mesh.ARRAY_TEX_UV2]=null
	a[Mesh.ARRAY_TANGENT]=null
	var mesh:=ArrayMesh.new()
	if fitted.get_blend_shape_count():
		mesh.add_blend_shape("Support")
		mesh.blend_shape_mode=Mesh.BLEND_SHAPE_MODE_NORMALIZED
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a,fitted.surface_get_blend_shape_arrays(0))
	mesh.surface_set_material(0,source.surface_get_material(0))
	check(mesh.surface_get_array_len(0)==fitted.surface_get_array_len(0),"same hand vertex count")
	return mesh

# The wrist and elbow equations are shared. Isolate the meshes' effect
# on publishing the same transforms, without sampling a different host.
func paired_pose_cost(yard:Node,control:RefCounted)->void:
	var body:Node3D=yard.body
	var live:RefCounted=body.empty_pose
	var eye:Transform3D=yard.view.transform
	body.pose(0.,0.,Vector3.ZERO,true,true,yard.character.look_pitch,0.,eye.origin)
	var hip:Vector3=body.parts.Pelvis.position
	var eyes:Vector3=body.parts.Head.position
	var inputs:=PackedVector4Array()
	for i in 60:inputs.append(Vector4(0.,sin(TAU*i/60.),.164,1.))
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var reference:Array[Transform3D]=[]
	for profile in [control,live]:
		body.empty_pose=profile
		var at:=0
		for state in inputs:
			body.solve_hands(state,eye,hip,eyes)
			for key in body.UPPER_SHELLS:
				var result:Transform3D=body.parts[key].transform
				if profile==control:reference.append(result)
				else:check(result==reference[at],"identical paired pose "+str(at))
				at+=1
	check(reference.size()==480,"all 60 poses and eight upper-body parts")
	print("PAIR_POSE transforms=",reference.size()," hash=",hash(reference))
	# Each block starts and ends with the control. Alternate the order
	# within each pair so the same mesh never gets all the first runs.
	# First measure two identical controls, then repeat with the live pair.
	const PAIRS:=32
	for sample in 4*PAIRS:
		var fitted:=sample>=2*PAIRS and sample%4 in [1,2]
		body.empty_pose=live if fitted else control
		check(body.parts.HandL.mesh==body.empty_pose.left and body.parts.HandR.mesh==body.empty_pose.right,"both cost meshes bound")
		for state in inputs:body.solve_hands(state,eye,hip,eyes)
		var bytes:=OS.get_static_memory_usage()
		var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:PackedInt64Array=meter.thread_work()
		var begin:=Time.get_ticks_usec()
		for cycle in 24:
			for state in inputs:body.solve_hands(state,eye,hip,eyes)
		var elapsed:=Time.get_ticks_usec()-begin
		var end:PackedInt64Array=meter.thread_work()
		var retained:=OS.get_static_memory_usage()-bytes
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)-count
		print("PAIR_POSE fitted=",fitted," n=1440 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1]," elapsed_us=",elapsed," retained=",retained," objects=",objects," peak=",OS.get_static_memory_peak_usage())
	body.empty_pose=live

func paired_cost(stage:SubViewport,yard:Node)->void:
	var control:=IndexStudy.Rest.new()
	control.left=hand_control_surface(yard.body.empty_pose.left,yard.body.open_left_hand())
	control.right=hand_control_surface(yard.body.empty_pose.right,yard.body.open_right_hand())
	paired_pose_cost(yard,control)
	await paired_gpu(yard,control)
	await hand_build_cost(yard)
	await hand_cost(stage,yard,true)

func paired_studio(yard:Node,media:Dictionary)->void:
	var size:=Vector2i(264,300)
	var sheet:=Image.create(size.x*5,size.y*2,false,Image.FORMAT_RGB8)
	var stage:=SubViewport.new()
	stage.own_world_3d=true
	stage.size=size
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.224
	camera.near=.01
	camera.far=1.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("31424d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy=.42
	camera.environment=env
	studio_light(camera,Vector3(-.65,.92,.72),Color(1.,.945,.89),1.08)
	studio_light(camera,Vector3(.9,.2,.4),Color(.77,.86,1.),.45)
	var model:=MeshInstance3D.new()
	stage.add_child(model)
	for row in 2:
		var side:=-1. if row==0 else 1.
		var hand:MeshInstance3D=yard.body.parts.HandL if row==0 else yard.body.parts.HandR
		model.mesh=hand.mesh
		for key in [&"joint_turn",&"joint_end"]:model.set_instance_shader_parameter(key,hand.get_instance_shader_parameter(key))
		var source:Mesh=yard.body.open_left_hand() if row==0 else yard.body.open_right_hand()
		var raw:PackedVector3Array=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var posed:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var first:=raw.size()-2*IndexStudy.Rest.DIGIT
		var neutral:=little_pad_mm(raw,first)
		var width:=little_pad_mm(posed,first-IndexStudy.FREE)
		var flare:=side*(posed[695].x-posed[538].x)*1000.
		var relief:=side*(posed[695].x-posed[849].x)*1000.
		print("HAND_PAIR ",hand.name," pad_mm=",width," source_mm=",neutral," flare=",flare," relief=",relief)
		check(neutral>11. and absf(width-neutral)<.3,"retain little pad "+str(hand.name))
		check(flare>13. and flare<18. and relief>2. and relief<6.,"outer palm "+str(hand.name))
		# Only the right bind mesh feeds the fit. Compare both anchors
		# exactly with that input, independent of the left import's rounding.
		var bind:PackedVector3Array=yard.body.open_right_hand().surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var mirror:=Vector3(side,1.,1.)
		check(posed[498]==bind[498]*mirror and posed[849]==bind[849]*mirror,"fixed wrist and web "+str(hand.name))
		var drift:=maxf(posed[498].distance_to(raw[498]),posed[849].distance_to(raw[849]))
		check(drift<.000002,"imported wrist and web %s (%.9f mm)"%[hand.name,drift*1000.])
		var focus:=Vector3(-side*.006,.077,-.023)
		var directions:=[Vector3.BACK,Vector3.FORWARD,Vector3(-side,0,.24),Vector3(side,0,.24),Vector3(0,1,-.55)]
		for col in directions.size():
			camera.look_at_from_position(focus+directions[col]*.4,focus,Vector3.UP)
			for j in 3:await RenderingServer.frame_post_draw
			var frame:=stage.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,size),Vector2i(col,row)*size)
	media["paired.webp"]=sheet.save_webp_to_buffer(true,.91)
	stage.free()

func index_studio(hand:MeshInstance3D,proof:bool,media:Dictionary)->void:
	var stage:=SubViewport.new()
	stage.own_world_3d=true
	stage.size=Vector2i(516,320) if proof else Vector2i(936,578)
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.near=.002
	camera.far=1.
	camera.fov=22.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("31424d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color(.81,.87,.94)
	env.ambient_light_energy=.36
	camera.environment=env
	var model:=MeshInstance3D.new()
	stage.add_child(model)
	model.mesh=hand.mesh
	for uniform in [&"joint_turn",&"joint_end"]:model.set_instance_shader_parameter(uniform,hand.get_instance_shader_parameter(uniform))
	var light:=Node3D.new()
	stage.add_child(light)
	studio_light(light,Vector3(-.65,.92,.72),Color(1.,.945,.89),1.08)
	studio_light(light,Vector3(.9,.2,.4),Color(.77,.86,1.),.33)
	studio_light(light,Vector3(.4,.6,-1.),Color(.87,.94,1.),.62)
	# Drop all painted colour including baked tones, preserving passive
	# flexion, vertex normals, and the nail's actual topology.
	var grey:=ArrayMesh.new()
	var a:=hand.mesh.surface_get_arrays(0)
	var colors:PackedColorArray=a[Mesh.ARRAY_COLOR]
	for i in colors.size():colors[i]=Color(1.,1.,1.,colors[i].a)
	a[Mesh.ARRAY_COLOR]=colors
	grey.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
	var clay:ShaderMaterial=hand.mesh.surface_get_material(0).duplicate()
	var solid:=Image.create(4,4,false,Image.FORMAT_RGB8)
	solid.fill(Color(.64,.64,.64))
	clay.set_shader_parameter("cloth_or_skin",ImageTexture.create_from_image(solid))
	grey.surface_set_material(0,clay)
	var focus:=Vector3(-.03,.129,-.022)
	var axis:=Vector3(0,.82,-.572).normalized()
	var dorsal:=Vector3.RIGHT.cross(axis)
	var dirs:=[Vector3.LEFT+.06*dorsal,Vector3.LEFT*.33+dorsal,Vector3.LEFT*.60-dorsal,Vector3.LEFT*.65+dorsal*.48+axis*.92]
	var size:=stage.size
	for skin in [false,true]:
		model.mesh=hand.mesh if skin else grey
		var sheet:=Image.create(size.x*2+6,size.y*2+6,false,Image.FORMAT_RGB8)
		sheet.fill(Color("14212b"))
		for i in dirs.size():
			var outward:Vector3=dirs[i].normalized()
			var right:=(-axis).slide(outward).normalized()
			var aim:=focus if i<3 else focus+axis*.010
			camera.look_at_from_position(aim+outward*(.191 if i<3 else .156),aim,outward.cross(right))
			light.basis=camera.basis
			for j in 3:await RenderingServer.frame_post_draw
			var frame:=stage.get_texture().get_image()
			frame.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,size),Vector2i((size.x+6)*(i%2),(size.y+6)*(i/2)))
		media["index_skin.webp" if skin else "index_grey.webp"]=sheet.save_webp_to_buffer(true,.91 if proof else .955)
	stage.free()

func check_standing_hands(figure:Node3D)->void:
	# Check the actual exhibit before any pose calls can mask a stale
	# mannequin wrist rotation. The first-person 05B pose is independent.
	check(figure!=null and figure._relaxed_hands,"standing survivor with relaxed hand rig")
	if figure==null or not figure._relaxed_hands:return
	arm_pose_check(figure)
	for tag in ["L","R"]:
		var hand:MeshInstance3D=figure.parts["Hand"+tag]
		var points:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
		var side:=1 if tag=="R" else -1
		check((hand.basis*points[-1]).z<-.03,"thumb points forward "+tag)
		for i in range(1,5):
			var tip:=hand.basis*points[-1-i*IndexStudy.Rest.DIGIT]
			check(tip.x*side<-.01 and tip.y<-.12,"fingers hang down and curl toward thigh "+tag+str(i))

# Photograph the actual station 1 exhibit without calling pose() on it.
func standing_hands(stage:SubViewport,yard:Node,receipt:String)->void:
	var figure:Node3D=yard.course.survivor_datum
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.make_current()
	camera.fov=36.
	stage.size=Vector2i(992,760)
	yard.body.hide()
	for tag in ["L","R"]:
		var hand:Node3D=figure.parts["Hand"+tag]
		var side:=1 if tag=="R" else -1
		print("IDLE ",tag," wrist=",hand.position," palm=",side*hand.basis.z.x," forward=",side*hand.basis.x.z)
	var media:={}
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for label in ["rear","front"]:
		var target:=figure.global_position+Vector3.UP*1.01
		var offset:=Vector3(0,0,1.08) if label=="rear" else Vector3(.35,.03,-1.03)
		camera.look_at_from_position(target+figure.global_basis*offset,target)
		for j in 10:await RenderingServer.frame_post_draw
		var cpu:=0.
		var gpu:=0.
		var draws:=0
		var primitives:=0
		for j in 30:
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		print("IDLE ",label," frames=30 cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws," primitives=",primitives," peak=",OS.get_static_memory_peak_usage())
		check(gpu>0 and draws>0,"measure standing survivor")
		media[label+".webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.93)
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	check(media["rear.webp"].size()+media["front.webp"].size()<252*1024,"standing hand capture reservation")
	if failures:return
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique standing hand folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],1,files)
	var record:={"run":receipt,"images":files,"fov":camera.fov,"study":FileAccess.get_sha256(figure.survivor_library),
		"capture":FileAccess.get_sha256(get_script().resource_path)}
	for file in ["course","mannequin","yard","anatomy/yard_study"]:
		record[file]=FileAccess.get_sha256(YARD.get_base_dir().path_join(file+".gd"))
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"standing hand manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})


func check_punch_controls(yard:Node)->void:
	yard.equip()
	var hand:MeshInstance3D=yard.body.parts.HandR
	var open_hand:=hand.mesh
	# Only reached inside the isolated renderer. Deliver events directly to
	# the node and keep the player mounted with temporary settings.
	var old_mode:=Input.mouse_mode
	var click:=InputEventMouseButton.new()
	click.button_index=MOUSE_BUTTON_LEFT
	yard.interactive=true
	yard.pause_lab(true)
	click.pressed=true
	yard._input(click)
	check(not yard.paused and not yard._punch.active,"resume click cannot punch")
	click.pressed=false
	yard._input(click)
	check(not yard._punch.active,"no punch on release")
	click.pressed=true
	yard._input(click)
	check(yard._punch.active,"enabled bench outside the building zone allows a punch")
	# Repeated presses during recovery must leave the punch alone. Also
	# measure the placement path without submitting edits to the next tick.
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var place:=InputEventMouseButton.new()
	place.button_index=MOUSE_BUTTON_RIGHT
	place.pressed=true
	var memory:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var before:PackedInt64Array=meter.thread_work()
	var start:=Time.get_ticks_usec()
	for i in 4096:
		yard._input(click)
		yard._input(place)
	var us:=Time.get_ticks_usec()-start
	var after:PackedInt64Array=meter.thread_work()
	print("PUNCH buttons=",click.button_index,"/",place.button_index," presses=8192 cycles=",after[0]-before[0],
		" elapsed_us=",us," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects,
		" retained=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())
	check(yard.action=="place" and yard._punch.active,"placement stays independent of punch")
	yard.action=""
	yard.command(KEY_V)
	yard.request_straight()
	check(not yard._punch.active and hand.mesh==open_hand,"switch view cancels and blocks punch")
	yard.command(KEY_V)
	yard.command(KEY_F)
	yard.request_straight()
	check(not yard._punch.active,"lowered hands stay lowered")
	yard.command(KEY_F)
	yard.command(KEY_O)
	yard.request_straight()
	check(yard._punch.active,"standard empty hands can punch")
	yard.command(KEY_Y)
	yard.request_straight()
	check(yard.character.held_item!=0 and not yard._punch.active,"held item takes priority")
	yard._select_sample(0)
	yard.warp(5)
	for i in 16:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.)
	var cell:Vector3i=yard.bench.target
	check(cell!=yard.Bench.EMPTY,"bench floor available")
	yard.refresh_readouts()
	check("Right place" in yard.hud.text and "Del remove" in yard.hud.text and
		"Left click" in yard.hud.text and "Left place" not in yard.hud.text,"study bench hints")
	yard.pause_lab(true)
	yard._input(place)
	check(not yard.paused and yard.action.is_empty(),"resume click cannot place")
	place.pressed=false
	yard._input(place)
	check(yard.action.is_empty(),"no placement on release")
	place.pressed=true
	yard._input(place)
	check(yard.action=="place" and not yard._punch.active,"right click places blocks")
	for i in 3:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
	check(yard.bench.cells.has(cell) and yard.bench.remove_target==cell,"aim at placed block")
	yard._input(click)
	check(yard.action.is_empty() and yard._punch.active,"left click punches even when targeting a block")
	await physics_frame
	yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
	check(yard.bench.cells.has(cell),"punch leaves block intact")
	yard.command(KEY_DELETE)
	await physics_frame
	yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
	check(not yard.bench.cells.has(cell),"explicit block removal")
	yard.command(KEY_B)
	yard._input(place)
	check(yard.character.hands and yard.action.is_empty(),"disabled bench cannot change hand pose")
	yard.interactive=false
	Input.mouse_mode=old_mode

# Render the live yard from one fixed input sequence, one physics tick per
# frame. Time presentation before reading back or encoding any frames.
func punch_study(stage:SubViewport,yard:Node,receipt:String,proof:bool)->void:
	var no_captures:bool="--no-captures" in OS.get_cmdline_user_args()
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	stage.size=Vector2i(896,504)
	check_default_hands(yard)
	var hand:MeshInstance3D=yard.body.parts.HandR
	for i in 12:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.)
		await RenderingServer.frame_post_draw
	var at_rest:Transform3D=hand.transform
	var off_hand:Vector3=yard.body.parts.HandL.position
	var camera:Transform3D=yard.view.global_transform
	var feet:Transform3D=yard.player.global_transform
	var open_hand:=hand.mesh
	var media:={}
	var movie:=walk_header(stage.size)
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	for mode in ["idle","strike","stride"]:
		var moving:bool=mode=="stride"
		var cpu:=0.
		var gpu:=0.
		var cycles:=0
		var elapsed:=0
		var draws:=0
		var primitives:=0
		var before_drive:=Vector3.ZERO
		var peak_speed:=0.
		var peak_frame:=0
		var memory:=OS.get_static_memory_usage()
		var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
		for n in 60:
			await physics_frame
			yard.advance(HAND_DT,Vector3.FORWARD if moving else Vector3.ZERO,false,false,false)
			var before:PackedInt64Array=meter.thread_work()
			var start:=Time.get_ticks_usec()
			if n==10 and mode!="idle":yard.request_straight()
			yard.character.present(1.)
			if yard._punch.active:yard.animate_hands(HAND_DT)
			var cost:=Time.get_ticks_usec()-start
			elapsed+=cost
			var after:PackedInt64Array=meter.thread_work()
			cycles+=after[0]-before[0]
			if n==10 and mode!="idle":
				print("PUNCH start_us=",cost," cycles=",after[0]-before[0])
				check(yard._punch.active and hand.mesh!=open_hand,"start right straight")
				yard.request_straight()
				check(yard._punch.elapsed>0.,"no repeat during strike")
			if mode!="idle" and n>=10 and n<=20:
				var speed:=before_drive.distance_to(hand.position)/HAND_DT
				if n>10 and speed>peak_speed:
					peak_speed=speed
					peak_frame=n
				before_drive=hand.position
			if n==20 and mode!="idle":
				print("PUNCH peak_mps=",peak_speed," tick=",peak_frame-9)
				check(peak_speed>3. and peak_frame>=18,"late acceleration into strike")
				if not moving:
					var lift:=off_hand.distance_to(yard.body.parts.HandL.position)
					check(lift>.01 and lift<.04,"off hand counterbalances")
				var elbow:Vector3=yard.body.parts.ForearmR.position
				var shoulder:Vector3=yard.body.parts.UpperArmR.position
				var point:Vector3=yard.view.transform.affine_inverse()*(hand.transform*Vector3(0,.1,0))
				check(hand.mesh!=open_hand and hand.get_blend_shape_value(0)>.99,"closed at contact")
				check(absf(shoulder.distance_to(elbow)-.30)<.0001 and
					absf(hand.position.distance_to(elbow)-.26)<.0001,"arm lengths at contact")
				check(hand.basis.y.angle_to(hand.position-elbow)<deg_to_rad(5.),"wrist follows forearm")
				check(point.x>0. and point.x<.11 and absf(point.y)<.06 and point.z<-.40,"knuckles close to aim")
			await RenderingServer.frame_post_draw
			cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			if not moving:
				check(yard.view.global_transform.is_equal_approx(camera) and
					yard.player.global_transform.is_equal_approx(feet),"stationary camera and body")
			if mode=="idle" or no_captures:continue
			var label:String={0:"rest",13:"load",17:"drive",20:"strike",27:"retract",33:"recover"}.get(n,"")
			if not moving and label!="":
				var wrist:Transform3D=yard.view.transform.affine_inverse()*hand.transform
				print("PUNCH ",label," wrist=",wrist.origin," axis=",wrist.basis.y)
				media[label+".webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.92)
			if not proof:
				# Hold the unchanged bookends of the standing pass. The motion
				# and the entire walking pass retain every simulation frame.
				if not moving and ((n>0 and n<10) or n>45):continue
				var encoded:=stage.get_texture().get_image().save_webp_to_buffer(true,.73)
				if not moving and n in [0,45]:
					walk_frame(movie,encoded,stage.size,0,(10 if n==0 else 15)*HAND_DT)
				else:
					walk_frame(movie,encoded,stage.size,n,HAND_DT)
		print("PUNCH ",mode," frames=60 cycles=",cycles," elapsed_us=",elapsed," cpu_ms=",cpu," gpu_ms=",gpu,
			" draws=",draws," primitives=",primitives," retained=",OS.get_static_memory_usage()-memory,
			" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-count," peak=",OS.get_static_memory_peak_usage())
		check(gpu>0 and draws>0,"measure punch viewport")
		if not moving:
			check(hand.transform.is_equal_approx(at_rest),"same rest transform after punch")
			check(off_hand.is_equal_approx(yard.body.parts.HandL.position),"off hand returns to rest")
		check(not yard._punch.active and open_hand==hand.mesh and yard.body.empty_pose.right==open_hand,
			"restore the selected hand")
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	await check_punch_controls(yard)
	if no_captures:return
	if not proof:
		var file:="RIFF".to_ascii_buffer()
		file.resize(8)
		file.encode_u32(4,movie.size())
		file.append_array(movie)
		media["straight.webp"]=file
	var bytes:=0
	for data in media.values():bytes+=data.size()
	print("PUNCH bytes=",bytes)
	check(bytes<((256 if proof else 1664)-4)*1024,"punch media reservation")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique punch folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],3,files)
	var record:={"run":receipt,"images":files,"fps":60,"fov":yard.view.fov,"study":FileAccess.get_sha256(yard.body.STUDY),
		"capture":FileAccess.get_sha256(get_script().resource_path)}
	for file in ["mannequin","presentation","player_view","anatomy/yard_study","anatomy/survivor_hands","anatomy/hand_rest","anatomy/index_fit","anatomy/right_straight"]:
		var path:=YARD.get_base_dir().path_join(file+".gd")
		if FileAccess.file_exists(path):record[file]=FileAccess.get_sha256(path)
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"punch manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})

func check_study_belt(yard:Node)->void:
	var belt:CanvasLayer=yard.belt
	var tool:MeshInstance3D=yard.character.held_visual
	var fitted:Mesh=yard.body.parts.HandR.mesh
	var digit:=InputEventKey.new()
	digit.pressed=true
	digit.physical_keycode=KEY_2
	check(belt.strip.selected==1 and belt.belt[1].item_texture!=null,"real hatchet slot and icon")
	check(yard.body.parts.HandL.mesh==yard.character.study_hands.rest.left,"free hand stays relaxed with hatchet")
	yard.command(KEY_U)
	check(yard.body.empty_pose.right==yard.character.study_hands.current,"held item cannot change the next empty pose")
	for i in 10:
		digit.physical_keycode=KEY_0 if i==9 else KEY_1+i
		var expected:int=yard.ITEMS[i+1] if i<7 else 0
		check(yard.belt_input(digit) and belt.strip.selected==i and yard.character.held_item==expected,
			"number selects rack slot %d"%i)
		var uses_fit:bool=expected==2 or (expected!=0 and yard.character.study_hands.shared_carry)
		check(tool.visible==(expected!=0) and (yard.body.carry_pose!=null)==uses_fit,"equipped study tool uses requested carry")
		check((yard.body.parts.HandR.mesh==fitted)==uses_fit,"fitted tools use the very same right hand")
		if expected==1:
			var generic:Mesh=yard.body.grip_skin.generic(yard.body._survivor.GripR) if uses_fit else yard.body.parts.HandR.mesh
			check_shared_thumb(generic,yard.character.study_hands,true)
		if expected==0:check_default_hands(yard)
	var wheel:=InputEventMouseButton.new()
	wheel.pressed=true
	wheel.button_index=MOUSE_BUTTON_WHEEL_DOWN
	var lens:float=yard.view.fov
	yard.belt_input(wheel)
	check(belt.strip.selected==0 and yard.character.held_item==1 and yard.view.fov==lens,"wrap to pickaxe with same lens")
	yard.command(KEY_Y)
	check(belt.strip.selected==1 and yard.character.held_item==2,"Y and wheel share selection")
	wheel.alt_pressed=true
	digit.alt_pressed=true
	check(not yard.belt_input(wheel) and not yard.belt_input(digit),"modified controls stay with yard")
	digit.alt_pressed=false
	yard.paused=true
	check(not yard.belt_input(digit),"belt disabled while paused")
	yard.paused=false
	yard.command(KEY_H)
	check(not belt.visible and not yard.hud.visible,"hide belt with the meter")
	yard.command(KEY_H)
	check(belt.visible and yard.hud.visible,"show belt")
	yard.request_straight()
	check(not yard._punch.active,"no punch with an equipped hatchet")
	for flag in ["swimming","climbing"]:
		yard.player.set(flag,true)
		yard.character._update_grip()
		check(not tool.visible and not yard.body.gripping,"stow while "+flag)
		yard.player.set(flag,false)
		yard.character._update_grip()
		check(tool.visible and yard.body.gripping and belt.active_item==2,"recover from "+flag)
		check(yard.body.parts.HandR.mesh==fitted,"recover right-hand grip from "+flag)
	yard.command(KEY_P)
	check(not yard.body.human and not yard.body.carry_pose,"H01 keeps its own grip")
	yard.command(KEY_P)
	check(yard.body.human and yard.body.carry_pose!=null,"recover fitted grip")
	yard.belt_input(digit)
	check_default_hands(yard) # Before the next physics tick.
	for i in 3:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.)
	check_default_hands(yard)
	yard.request_straight()
	check(yard._punch.active,"punch from an empty slot")
	digit.physical_keycode=KEY_2
	yard.belt_input(digit)
	check(not yard._punch.active and tool.visible and yard.character.held_item==2,"equip cancels a punch")

# Verify the actual rendered triangle corners, including the duplicate
# vertices at the nail and web. GripR is mirrored, the hatchet undoes it.
func check_shared_thumb(grip:Mesh,hands:StudyHands,mirrored:bool)->void:
	var closed:=grip.surface_get_arrays(0)
	var open:=hands.current.surface_get_arrays(0)
	var source_count:int=hands._layout.vertex_count
	var splits:int=hands._layout.duplicates.size()
	var old_count:int=open[Mesh.ARRAY_VERTEX].size()-splits
	if closed[Mesh.ARRAY_VERTEX].size()!=source_count+splits:
		check(false,"same thumb seams as the current empty hand")
		return
	const Fit=StudyHands.IndexFit
	var thumb:=source_count-Fit.Rest.DIGIT
	var tip:=source_count-Fit.FREE-1
	var band:int=hands._layout.thumb_band
	band-=Fit.ROOT*6
	const CORNERS:=Fit.ROOT*(15*6+3)
	var faces:PackedInt32Array=closed[Mesh.ARRAY_INDEX]
	var differences:=0
	for i in CORNERS:
		var a:int=open[Mesh.ARRAY_INDEX][band+i]
		var b:=faces[faces.size()-1-i if mirrored else i]
		var expected:=a+Fit.FREE if a>=thumb-Fit.FREE else a
		if a>=old_count:expected=source_count+a-old_count
		if b!=expected or open[Mesh.ARRAY_TEX_UV][a]!=closed[Mesh.ARRAY_TEX_UV][b] or open[Mesh.ARRAY_COLOR][a]!=closed[Mesh.ARRAY_COLOR][b]:
			differences+=1
	print("HATCHET thumb corners=",CORNERS," differences=",differences," mirrored=",mirrored)
	check(differences==0,"current thumb texture, tint, cuticle and web on the equipped hand")

# Measure every link along the five digits. The 05B base mesh precedes
# the extra index and thumb seam vertices, so both hands use the same
# 15 bands and tip even though their exposed topology differs.
func check_grip_lengths(rest:PackedVector3Array,posed:PackedVector3Array)->void:
	var worst:=0.
	var lengths:=PackedFloat32Array()
	var centres:=PackedVector3Array()
	var deviation:=0.
	var shaft_error:=0.
	for digit in 5:
		var first:=rest.size()-(5-digit)*StudyHands.Rest.DIGIT
		var previous:=Vector3.ZERO
		var original:=Vector3.ZERO
		var length:=0.
		for k in 16:
			var a:=Vector3.ZERO
			var b:=Vector3.ZERO
			var count:=1 if k==15 else 16
			for i in range(first+k*16,first+k*16+count):
				a+=rest[i]/count
				b+=posed[i]/count
			if k:
				var segment:=previous.distance_to(b)
				length+=segment
				worst=maxf(worst,absf(original.distance_to(a)-segment))
			if k<15:centres.append(b)
			previous=b
			original=a
		lengths.append(snappedf(length*1000.,.01))
		# Preserving length still permits a rubbery arc. Sample the shafts
		# between the knuckle transitions, including each distal nail bed.
		const SHAFTS:=[Vector2i(0,2),Vector2i(4,7),Vector2i(10,15)]
		const THUMB:=[Vector2i(0,2),Vector2i(3,5),Vector2i(7,9),Vector2i(9,15)]
		for run:Vector2i in (THUMB if digit==4 else SHAFTS):
			var start:=centres[digit*15+run.x]
			var end:=previous if run.y==15 else centres[digit*15+run.y]
			var axis:=start.direction_to(end)
			for j in range(run.x+1,run.y):
				var error:=(centres[digit*15+j]-start).slide(axis).length()
				if run.y==15:deviation=maxf(deviation,error)
				else:shaft_error=maxf(shaft_error,error)
	print("LENGTH closed_mm=",lengths," max_link_error_mm=",worst*1000.,
		" shaft_deviation_mm=",shaft_error*1000.," tip_deviation_mm=",deviation*1000.)
	check(deviation<.00005 and shaft_error<.00005,"grip bends at the joints and keeps the shafts and nail beds straight")
	check(worst<.00005,"all 75 grip links keep their 05B lengths")
	# Wood clearance alone misses fingers clipping one another. Project
	# each pair of pad sections onto the line joining their centres.
	var root_index:=rest.size()-5*StudyHands.Rest.DIGIT
	var closest:=INF
	var thumb_gap:=INF
	for a in 75:
		for b in range((a/15+1)*15,75):
			var axis:=centres[a].direction_to(centres[b])
			var start_a:=root_index+a*16+a/15
			var start_b:=root_index+b*16+b/15
			var high:=-INF
			var low:=INF
			for j in 16:
				high=maxf(high,axis.dot(posed[start_a+j]))
				low=minf(low,axis.dot(posed[start_b+j]))
			closest=minf(closest,low-high)
			if b>=60:thumb_gap=minf(thumb_gap,low-high)
	print("HATCHET nearest_pad_mm=",closest*1000.," thumb_gap_mm=",thumb_gap*1000.)
	check(closest>-.00005 and thumb_gap<.0005,"separate finger pads with thumb resting on fingers")

# A pair of vertices can touch while almost the entire pad floats.
# Estimate the area of skin within 0.7 mm using equal-area triangle
# samples. These are geometric measurements, not pressure estimates.
const PAD_CLEARANCE_MM:=.7

func grip_face_distance(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->float:
	var projected:=Plane(a,b,c).project(p)
	var w:=Geometry3D.get_triangle_barycentric_coords(projected,a,b,c)
	if w.x>=0. and w.y>=0. and w.z>=0.:
		return p.distance_to(projected)
	return minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p,a,b)),
		minf(p.distance_to(Geometry3D.get_closest_point_to_segment(p,b,c)),
			p.distance_to(Geometry3D.get_closest_point_to_segment(p,c,a))))

func touches_grip_face(p:Vector3,a:Vector3,b:Vector3,c:Vector3)->bool:
	return grip_face_distance(p,a,b,c)<PAD_CLEARANCE_MM

func grip_pad_area(mm:PackedVector3Array,faces:PackedInt32Array,first:int,digit:int,other:int)->float:
	const STEP:=StudyHands.Rest.DIGIT
	const DIV:=4
	var start:=520 if other<0 else first+other*STEP
	var end:=first+(other+1)*STEP
	var pad:=first+digit*STEP+(7 if digit==4 else 9)*16
	var tip:=first+(digit+1)*STEP
	var support:Array[Vector3i]=[]
	var boxes:Array[AABB]=[]
	var skin:Array[Vector3i]=[]
	for f in range(0,faces.size(),3):
		var a:=faces[f]
		var b:=faces[f+1]
		var c:=faces[f+2]
		var low:=mini(a,mini(b,c))
		var high:=maxi(a,maxi(b,c))
		if low>=start and high<end:
			support.append(Vector3i(a,b,c))
			boxes.append(AABB(mm[a],Vector3.ZERO).expand(mm[b]).expand(mm[c]).grow(PAD_CLEARANCE_MM))
		if low>=pad and high<tip:skin.append(Vector3i(a,b,c))
	var area:=0.
	for face in skin:
		var a:=mm[face.x]
		var b:=mm[face.y]
		var c:=mm[face.z]
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c)
		var adjacent:=PackedInt32Array()
		for j in support.size():
			if boxes[j].intersects(box):adjacent.append(j)
		if adjacent.is_empty():continue
		var cell:=(b-a).cross(c-a).length()/(2.*DIV*DIV)
		for i in DIV:
			for j in DIV:
				var uv:=(Vector2(i,j)+Vector2.ONE/3.)/DIV
				if uv.x+uv.y>1.:uv=Vector2.ONE-uv
				var sample:=a+(b-a)*uv.x+(c-a)*uv.y
				for index in adjacent:
					if not boxes[index].has_point(sample):continue
					var t:=support[index]
					if touches_grip_face(sample,mm[t.x],mm[t.y],mm[t.z]):
						area+=cell
						break
	return area

# The skin can cave in under the tool even with straight, correctly
# sized bones. Measure each ring normal to the local bone direction.
func grip_cross_section(mm:PackedVector3Array,origin:int,k:int)->float:
	var area:=Vector3.ZERO
	var axis:=Vector3.ZERO
	var start:=origin+k*16
	var base:=mm[start]
	for j in 16:
		area+=(mm[start+j]-base).cross(mm[start+(j+1)%16]-base)
		axis+=mm[start+j+16]-mm[start+j-(16 if k>0 else 0)]
	return .5*absf(area.dot(axis.normalized()))

# Thumb and palm UV seams have coincident copies outside the original
# vertex ranges. Include their triangles in area and surface checks.
func grip_skin_indices(points:PackedVector3Array,faces:PackedInt32Array,first:int)->PackedInt32Array:
	var count:=first+5*StudyHands.Rest.DIGIT
	var welded:=faces.duplicate()
	for j in welded.size():
		if welded[j]<count:continue
		var shared:=points.find(points[welded[j]])
		check(shared>=0 and shared<count,"UV seam joins the original skin")
		welded[j]=shared
	return welded

func check_grip_hinges(mm:PackedVector3Array,faces:PackedInt32Array,first:int)->void:
	var adjacent:Dictionary[Vector2i,Vector3]={}
	var maximum:=0.
	var palm:=0.
	var saddle:=0.
	var nail:=0.
	var shortest:=INF
	var thinnest:=INF
	var thumb:=first+4*StudyHands.Rest.DIGIT
	for i in range(0,faces.size(),3):
		var a:=mm[faces[i]]
		var b:=mm[faces[i+1]]
		var c:=mm[faces[i+2]]
		var normal:=(b-a).cross(c-a)
		var direction:=normal.normalized()
		# A nearly flat sliver can pass the fold test. Inspect the skin
		# from the heel across the palm to the first loop of the thumb.
		var lo:=mini(faces[i],mini(faces[i+1],faces[i+2]))
		var hi:=maxi(faces[i],maxi(faces[i+1],faces[i+2]))
		if lo>=520 and lo<first and (hi<first or (hi>=thumb and hi<thumb+16)):
			var lengths:=Vector3(a.distance_squared_to(b),b.distance_squared_to(c),c.distance_squared_to(a))
			shortest=minf(shortest,sqrt(lengths[lengths.min_axis_index()]))
			thinnest=minf(thinnest,normal.length()/maxf(lengths[lengths.max_axis_index()],.00001))
		for j in 3:
			var u:=faces[i+j]
			var v:=faces[i+(j+1)%3]
			if mini(u,v)<520:continue
			var edge:=Vector2i(mini(u,v),maxi(u,v))
			if not adjacent.has(edge):
				adjacent[edge]=direction
				continue
			var bend:=rad_to_deg(direction.angle_to(adjacent[edge]))
			maximum=maxf(maximum,bend)
			if edge.y<770:palm=maxf(palm,bend)
			if edge.y>=thumb and edge.y<thumb+3*16:saddle=maxf(saddle,bend)
			if edge.x>=thumb+11*16:nail=maxf(nail,bend)
	print("HATCHET surface max turn degrees=",maximum," palm=",palm," thumb tip=",nail)
	print("HATCHET thumb web turn degrees=",saddle)
	print("HATCHET palm minimum edge mm=",shortest," height / longest edge=",thinnest)
	check(shortest>.75 and thinnest>.025,"palm and thumb web keep distinct rows under pressure")
	# The old 78 degree crease at the thumb root passed the hand-wide limit.
	check(saddle<62.,"thumb web rounds into the palm")
	check(maximum<80.,"no acute skin folds at the closed finger webs")
	check(palm<55. and nail<50.,"no sharp ledge across the thumb pad or nail tip")

# A broad patch can touch both fingers while the tip still hooks away.
# Check the end of the thumb independently, then the nail bed in both
# opposing views. Winding is clockwise on the skin.
const GRIP_PALM_VIEW:=Vector3(-.12,-.64,-.77)
const GRIP_THUMB_VIEW:=Vector3(-.26,1.,-.59)

func check_thumb_tip(mm:PackedVector3Array,faces:PackedInt32Array,first:int)->void:
	var frame:=StudyHands.Hatchet.Grip.seat()
	var middle:=first+StudyHands.Rest.DIGIT
	var thumb:=first+4*StudyHands.Rest.DIGIT
	var tip:=mm[thumb+240]
	var base:=Vector3.ZERO
	var joint:=Vector3.ZERO
	for j in 16:
		base+=mm[thumb+7*16+j]/16.
		joint+=mm[thumb+9*16+j]/16.
	# Contact alone also passes with the nail hooked across the middle finger.
	var bend:=rad_to_deg((joint-base).angle_to(tip-joint))
	check(bend<3.,"hatchet thumb stays straight through the last joint")
	var turn:=(tip-joint).dot(frame.z)
	var gap:=INF
	var plate:=Vector3.ZERO
	var area:=0.
	var min_height_ratio:=INF
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		var lo:=mini(a,mini(b,c))
		var hi:=maxi(a,maxi(b,c))
		if lo>=middle and hi<middle+StudyHands.Rest.DIGIT:
			gap=minf(gap,grip_face_distance(tip,mm[a],mm[b],mm[c]))
		# A raised knuckle can squash triangles at the base without
		# producing either a crossing or a sharp fold.
		if lo>=thumb and hi<thumb+StudyHands.Rest.DIGIT:
			var ab:=mm[b]-mm[a]
			var ac:=mm[c]-mm[a]
			var longest:=maxf(maxf(ab.length_squared(),ac.length_squared()),mm[b].distance_squared_to(mm[c]))
			min_height_ratio=minf(min_height_ratio,ab.cross(ac).length()/maxf(longest,.0001))
		if lo<thumb+9*16 or hi>=thumb+13*16:continue
		if mini((a-thumb)%16,mini((b-thumb)%16,(c-thumb)%16))<12:continue
		var normal:=(mm[c]-mm[a]).cross(mm[b]-mm[a])
		plate+=normal
		area+=normal.length()
	var palm:=plate.dot(frame*GRIP_PALM_VIEW.normalized())/maxf(area,.0001)
	var end:=plate.dot(frame*GRIP_THUMB_VIEW.normalized())/maxf(area,.0001)
	print("HATCHET thumb end bend_deg=",snappedf(bend,.01)," mm inward=",snappedf(turn,.01)," nearest middle=",snappedf(gap,.01),
		" nail projected fractions palm / end=",Vector2(palm,end))
	check(turn>.5,"terminal thumb bone inclines towards supporting fingers")
	check(gap<=2.6,"thumb end stays close to the middle finger")
	check(minf(palm,end)>.42,"nail bed faces both palm and thumb-end views")
	check(min_height_ratio>.03 and is_finite(min_height_ratio),"thumb bands keep their height through the grip")
	var section:=grip_cross_section(mm,thumb,7)
	for k in range(8,14):
		var next:=grip_cross_section(mm,thumb,k)
		check(next<=section*1.015,"thumb tapers from joint to nail edge")
		section=next

# The tip and shaft can both seat correctly while the base of the thumb
# folds into the hand. Check the actual skin between the two contacts.
func check_thumb_pad(mm:PackedVector3Array,faces:PackedInt32Array,first:int)->void:
	var frame:=StudyHands.Hatchet.Grip.seat().transposed()
	var origin:=StudyHands.Hatchet.SOCKET*1000.
	var thumb:=first+4*StudyHands.Rest.DIGIT
	var local:=PackedVector3Array()
	for p in mm:local.append(frame*(p-origin))
	# In the grip frame X follows the shaft. Trace the outer pad at a
	# fixed 32 mm offset from it, in 1 mm steps from the thumb to the heel.
	var depth:=PackedFloat32Array()
	depth.resize(20)
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		var hi:=maxi(a,maxi(b,c))
		if mini(a,mini(b,c))<440 or (hi>=first and hi<thumb):continue
		if minf(local[a].y,minf(local[b].y,local[c].y))> -32.:continue
		if maxf(local[a].y,maxf(local[b].y,local[c].y))< -32.:continue
		for j in depth.size():
			var start:=Vector3(j-13,-32.,-60.)
			var hit=Geometry3D.ray_intersects_triangle(start,Vector3.BACK,local[a],local[b],local[c])
			if hit!=null:depth[j]=maxf(depth[j],-hit.z)
	var jump:=0.
	for j in range(1,depth.size()):jump=maxf(jump,absf(depth[j]-depth[j-1]))
	var low:=depth[0]
	var high:=depth[0]
	for d in depth:
		low=minf(low,d)
		high=maxf(high,d)
	check(low>=26. and high<=39.,"thumb pad holds its volume between the shaft and wrist")
	check(jump<2.5,"no abrupt drop beneath the thumb root")
	# The web must also cover the small window between thumb and index
	# from below. Cast against the hand alone so the wood cannot hide a gap.
	var view:=Vector3(.66,.65,-.61).normalized()
	var down:=Vector3.RIGHT.slide(view).normalized()
	var across:=view.cross(down)
	var missed:=0
	for x in range(12,21):
		for y in range(-25,-18):
			var start:=Vector3(0.,-13.,-6.)+across*x+down*y+view*100.
			var covered:=false
			for i in range(0,faces.size(),3):
				var a:=local[faces[i]]
				var b:=local[faces[i+1]]
				var c:=local[faces[i+2]]
				if Geometry3D.ray_intersects_triangle(start,-view,a,b,c)!=null:
					covered=true
					break
			if not covered:missed+=1
	print("HATCHET thumb pad depth mm=",Vector2(low,high)," largest step mm=",snappedf(jump,.01),
		" open web rays=",missed,"/63")
	check(missed==0,"thumb web meets the index from below")

func check_grip_support(mm:PackedVector3Array,indices:PackedInt32Array,first:int)->void:
	var faces:=grip_skin_indices(mm,indices,first)
	check_grip_hinges(mm,faces,first)
	check_thumb_tip(mm,faces,first)
	check_thumb_pad(mm,faces,first)
	var areas:=PackedFloat64Array()
	var roots:=PackedFloat64Array()
	for digit in 4:
		var area:=grip_pad_area(mm,faces,first,digit,-1)
		areas.append(snappedf(area,.1))
		check(area>=20.,"each fingertip has a palm seat broader than isolated points")
		var ring_start:=first+digit*StudyHands.Rest.DIGIT
		var narrow:=minf(grip_cross_section(mm,ring_start,0),grip_cross_section(mm,ring_start,1))
		var ratio:=narrow/grip_cross_section(mm,ring_start,2)
		roots.append(snappedf(ratio,.01))
		check(ratio>=.55,"no collapsed finger base between knuckle and shaft")
		if digit==0:
			var middle:=minf(grip_cross_section(mm,ring_start,7),grip_cross_section(mm,ring_start,8))
			check(middle>.6*grip_cross_section(mm,ring_start,5),"index keeps its thickness under the thumb")
	# Compare the last complete section before the cap to the nail
	# bed. A cut-off cylinder and a pointed tip can both pass the
	# dihedral test with an otherwise smooth surface.
	var thumb:=first+4*StudyHands.Rest.DIGIT
	var taper:=grip_cross_section(mm,thumb,13)/grip_cross_section(mm,thumb,11)
	check(taper>.22 and taper<.45,"thumb pulp rounds away below the nail")
	for other in 2:
		var area:=grip_pad_area(mm,faces,first,4,other)
		areas.append(snappedf(area,.1))
		check(area>=30.,"thumb pad bears on both fingers over an area")
	print("HATCHET near area mm2 fingertips then thumb=",areas," base ratios=",roots," tip ratio=",snappedf(taper,.01))

# Verify actual skin contact, including the space between section planes.
# Work in mm. Only measure the surfaces facing each other.
func grip_contact_count(mm:PackedVector3Array,faces:PackedInt32Array,first:int,digit:int,other:int,
		proximal:bool=false)->int:
	const STEP:=StudyHands.Rest.DIGIT
	var begin:=first+digit*STEP
	var start:=520 if other<0 else first+other*STEP
	var end:=first+(other+1)*STEP
	# Distal pads toward palm, opposed thumb, or middle phalanges side by side.
	var band:=begin+(9 if other<0 else (7 if digit==4 else 3))*16
	var limit:=begin+(STEP if other<0 or digit==4 else 11*16)
	if proximal:
		band=begin+16
		limit=begin+3*16
	var hits:={}
	for f in range(0,faces.size(),3):
		var i:=faces[f]
		var j:=faces[f+1]
		var k:=faces[f+2]
		if mini(i,mini(j,k))<start or maxi(i,maxi(j,k))>=end:continue
		var a:=mm[i]
		var b:=mm[j]
		var c:=mm[k]
		var box:=AABB(a,Vector3.ZERO).expand(b).expand(c).grow(PAD_CLEARANCE_MM)
		for v in range(band,limit):
			var p:=mm[v]
			if not box.has_point(p) or hits.has(v):continue
			if touches_grip_face(p,a,b,c):hits[v]=true
	return hits.size()

func check_grip_contacts(points:PackedVector3Array,faces:PackedInt32Array,first:int)->void:
	var mm:=points.duplicate()
	for i in mm.size():mm[i]*=1000.
	var adjacent:=PackedInt32Array()
	var proximal:=PackedInt32Array()
	var tips:=PackedInt32Array()
	for digit in 4:
		tips.append(grip_contact_count(mm,faces,first,digit,-1))
		if digit<3:
			adjacent.append(grip_contact_count(mm,faces,first,digit,digit+1))
			proximal.append(grip_contact_count(mm,faces,first,digit,digit+1,true))
	var index:=grip_contact_count(mm,faces,first,4,0)
	var middle:=grip_contact_count(mm,faces,first,4,1)
	print("HATCHET contact samples within 0.7 mm tips=",tips," adjacent=",adjacent,
		" proximal=",proximal," thumb=",index,",",middle)
	for count in proximal:check(count>=2,"each pair touches near the web as well as over the shaft")
	for count in tips:check(count>=2,"each fingertip seats against the palm")
	for count in adjacent:check(count>=10,"pads close against adjacent fingers")
	check(index>=4 and middle>=4,"thumb rests on both index and middle")
	check_grip_support(mm,faces,first)

# Verify the published winding, independent of how the authoring
# surface and its seam copies are traversed.
func check_grip_normals(arrays:Array)->void:
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var normals:PackedVector3Array=arrays[Mesh.ARRAY_NORMAL]
	var faces:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	var flipped:=0
	var worst:=1.
	for i in range(0,faces.size(),3):
		var a:=faces[i]
		var b:=faces[i+1]
		var c:=faces[i+2]
		if mini(a,mini(b,c))<440:continue
		var face:=(points[c]-points[a]).cross(points[b]-points[a]).normalized()
		var alignment:=face.dot((normals[a]+normals[b]+normals[c]).normalized())
		if alignment<=0.:flipped+=1
		worst=minf(worst,alignment)
	print("HATCHET inward faces=",flipped," min_normal_dot=",worst)
	check(flipped==0,"palm, fingertips and wrist normals point outwards")

# Probe the interpolated chart, including the interiors of the triangles.
# The same warmth check as the primary thumb catches grey background.
func check_grip_ink(palm:Texture2D,chart:PackedVector2Array,faces:PackedInt32Array)->void:
	var skin:=palm.get_image()
	if skin.is_compressed():skin.decompress()
	var coords:=chart.duplicate()
	var weight:=PackedFloat32Array()
	for i in coords.size():
		var st:=coords[i].abs()
		coords[i]=(st-st.floor())*Vector2(skin.get_size())
		weight.append(floorf(st.y)/255.)
	var count:=0
	var outside:=0
	const SAMPLES:=[Vector3.RIGHT,Vector3.UP,Vector3.BACK,Vector3(.34,.33,.33),
		Vector3(.5,.5,0),Vector3(.5,0,.5),Vector3(0,.5,.5)]
	for f in range(0,faces.size(),3):
		var a:=faces[f]
		var b:=faces[f+1]
		var c:=faces[f+2]
		var amount:=Vector3(weight[a],weight[b],weight[c])
		if amount==Vector3.ZERO:continue
		for t:Vector3 in SAMPLES:
			if t.dot(amount)<.01:continue
			var sample:=coords[a]*t.x+coords[b]*t.y+coords[c]*t.z
			var color:=skin.get_pixelv(Vector2i(sample))
			if color.r-color.b<.11:outside+=1
			count+=1
	print("HATCHET skin samples=",count," background=",outside)
	check(count>9000 and outside==0,"palm, digit creases and nail stay inside skin")

# Equivalent diameter from a ring's oriented area. A straight skeleton
# alone cannot spot an inflated fingertip or a pinched middle phalanx.
func band_diameter(skin:PackedVector3Array,start:int,sides:int)->float:
	var area:=Vector3.ZERO
	for j in range(1,sides-1):
		area+=(skin[start+j]-skin[start]).cross(skin[start+j+1]-skin[start])
	return sqrt(2.*area.length()/PI)

func check_grip_profile(hands:StudyHands,source:Mesh,posed:PackedVector3Array)->void:
	const Fit=StudyHands.IndexFit
	var open:PackedVector3Array=source.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var index:PackedVector3Array=hands.current.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var root:=open.size()-5*Fit.Rest.DIGIT
	var hi_res:=open.size()-Fit.FREE+Fit.ROOT+1-Fit.STRIDE
	var ratios:=PackedFloat32Array()
	for digit in 5:
		var ratio:=0.
		var first:=root+digit*Fit.Rest.DIGIT
		# Compare the two joints, shafts and first half of the nail bed.
		# Exclude the compressed web and the tiny end loop of each pad.
		for k in range(3,12):
			var start:=first+16*k
			var width:=band_diameter(open,start,16)
			if digit==0:
				# Measure the visible, higher-density 05B index directly.
				var u:float=Fit.Rest.SECTIONS[k]
				var row:=1
				while Fit.PROFILE[row].x<u:row+=1
				var offset:int=hi_res+row*Fit.STRIDE
				width=lerpf(band_diameter(index,offset-Fit.STRIDE,Fit.SIDES),band_diameter(index,offset,Fit.SIDES),
					inverse_lerp(Fit.PROFILE[row-1].x,Fit.PROFILE[row].x,u))
			var relative:=band_diameter(posed,start,16)/width
			check(relative>.77 and relative<1.17,"05B phalanges retain individual girth under contact")
			ratio+=relative/9.
		ratios.append(snappedf(ratio,.001))
		check(ratio>.885 and ratio<1.11,"05B digit profile follows the open hand")
	# Width of the wrist and the two heel bands. A rotated palm can
	# change depth, but its sides should still be those of the same hand.
	for row in [480,520,560,600]:
		var before:=AABB(open[row],Vector3.ZERO)
		var after:=AABB(posed[row],Vector3.ZERO)
		for j in 40:
			before=before.expand(open[row+j])
			after=after.expand(posed[row+j])
		check(absf(after.size.x-before.size.x)<.006 and after.size.z<before.size.z*1.35,
			"wrist retains its breadth and the palm curves into the grip")
	print("HATCHET 05B mean diameter ratios=",ratios)

# A close point at the little finger can hide daylight along the entire
# thumb side. Cut the actual palm and tapered shaft at six levels per
# finger. Sample the facing arc every five degrees, including the return
# towards the thumb pad. These are geometric gaps, not contact forces.
func check_palm_wrap(points:PackedVector3Array,indices:PackedInt32Array,first:int,
		origin:Vector3,shaft:PackedVector3Array)->void:
	var frame:=StudyHands.Hatchet.Grip.seat()
	var skin:=grip_skin_indices(points,indices,first)
	var mm:=PackedVector3Array()
	for i in first:mm.append(frame.transposed()*(points[i]-origin)*1000.)
	# Non-planar quads taper slightly. Intersect the actual triangles so
	# that a plane from the other half cannot shorten the shaft radius.
	var wood:=Transform3D(frame.transposed(),Vector3.ZERO)*shaft
	var palm:Array[Vector3i]=[]
	for i in range(0,skin.size(),3):
		var face:=Vector3i(skin[i],skin[i+1],skin[i+2])
		if face[face.max_axis_index()]<first and face[face.min_axis_index()]>=520:
			palm.append(face)
	var patches:=PackedInt32Array()
	var web:=PackedInt32Array()
	var minima:=PackedFloat32Array()
	for level:int in [-28,-12,3,20]:
		var count:=0
		var inner:=0
		var worst:=0.
		for x in range(level-5,level+6,2):
			var start:=Vector3(x,0.,0.)
			var cut:Array[Vector3i]=[]
			for f in palm:
				if minf(mm[f.x].x,minf(mm[f.y].x,mm[f.z].x))>x:continue
				if maxf(mm[f.x].x,maxf(mm[f.y].x,mm[f.z].x))<x:continue
				cut.append(f)
			var best:=INF
			for angle in range(20,136,5):
				var a:=deg_to_rad(angle)
				var ray:=Vector3(0.,-cos(a),sin(a))
				var radius:=INF
				for i in range(0,wood.size(),3):
					var hit=Geometry3D.ray_intersects_triangle(start,ray,wood[i],wood[i+1],wood[i+2])
					if hit!=null:radius=minf(radius,start.distance_to(hit))
				if not is_finite(radius):
					check(false,"missing shaft section at "+str(x)+" mm")
					return
				var gap:=INF
				for f in cut:
					var hit=Geometry3D.ray_intersects_triangle(start,ray,mm[f.x],mm[f.y],mm[f.z])
					if hit!=null:gap=minf(gap,start.distance_to(hit)-radius)
				best=minf(best,gap)
				if gap>=0. and gap<=.7:
					count+=1
					if angle<=60:inner+=1
			check(best>=0.,"palm stays outside the shaft at "+str(x)+" mm")
			worst=maxf(worst,best)
		patches.append(count)
		web.append(inner)
		minima.append(snappedf(worst,.01))
		check(count>=30 and worst<=.7,"wood rests on a continuous palm patch at "+str(level)+" mm")
		if level<0:check(inner>=12,"thumb-side palm closes around the shaft at "+str(level)+" mm")
	print("HATCHET palm within 0.7 mm /144=",patches," inner arc /54=",web," worst slice minimum mm=",minima)

func check_grip_surface(hand:MeshInstance3D,tool:MeshInstance3D,eye:Camera3D,hands:StudyHands,raw:Mesh)->void:
	var baker:Script=load("res://authoring/lab_survivor/bake_hatchet.gd")
	var rest_mesh:Mesh=baker.shaft_bind(raw)
	check_shared_thumb(hand.mesh,hands,false)
	var source_count:int=hands._layout.vertex_count
	var arrays:=hand.mesh.surface_get_arrays(0)
	check_grip_normals(arrays)
	var points:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
	var uv:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV]
	var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
	const Rest=preload("res://addons/addon_character_calibration/anatomy/hand_rest.gd")
	check_grip_lengths(rest_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX],points)
	check_grip_profile(hands,rest_mesh,points)
	var palm:Texture2D=hand.mesh.surface_get_material(0).get_shader_parameter("palm")
	const POCKET:=Vector2(336,520)
	const ORIGIN:=Vector2(112,396)
	const ATLAS:=Vector2(288,512)
	const INNER:=Vector2(288,356)
	check(palm!=null and palm.get_size()==ATLAS,"dedicated inner palm and thumbnail texture")
	var weights:PackedColorArray=arrays[Mesh.ARRAY_COLOR]
	var chart:PackedVector2Array=arrays[Mesh.ARRAY_TEX_UV2]
	check_grip_ink(palm,chart,indices)
	var samples:=0
	var joined:=0
	var inner:=0
	var source:PackedVector3Array=rest_mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var shared:={}
	# Derive the palm side of the thumb hole from the original indices.
	var original_indices:PackedInt32Array=rest_mesh.surface_get_arrays(0)[Mesh.ARRAY_INDEX]
	var roots:=source_count-5*Rest.DIGIT
	var thumb:=source_count-Rest.DIGIT
	for j in range(0,original_indices.size(),3):
		if maxi(original_indices[j],maxi(original_indices[j+1],original_indices[j+2]))<thumb:continue
		for h in 3:
			var i:=original_indices[j+h]
			if i<roots:shared[points[i]]=chart[i]
	for i in range(400,roots):
		var coord:=chart[i].abs()
		var weight:=floorf(coord.y)/255.
		var original:=Vector2(clampf(279.-source[i].x*3860.,121.,437.),
			clampf(784.-source[i].y*4180.,406.,897.))
		original.x-=55.*smoothstep(269.,434.,original.x)*(1.-smoothstep(686.,768.,original.y))
		var expected:=smoothstep(-2.,14.,-source[i].z*1000.)*smoothstep(-33.,4.,source[i].y*1000.)
		expected*=1.-.5*smoothstep(710.4,846.4,original.y)
		check(absf(weight-expected)<.002,"grip keeps palm coverage after the 05B seam split")
		if shared.has(points[i]):
			joined+=1
			if weight>0.:inner+=1
			check((chart[i].x<0.)==(weight*255.>114.),"opposed palm covers both sides of the open seam")
		if weight==0.:continue
		var pixel:=(coord-coord.floor())*ATLAS/INNER*POCKET
		check((ORIGIN+pixel).distance_to(original)<.012,"palm chart tapers toward the opposed thumb")
		check(pixel.x>8. and pixel.y>8. and pixel.x<POCKET.x-8. and pixel.y<POCKET.y-8.,"palm chart bounds")
		if weight>.8 and i>=520:samples+=1
	for i in range(thumb,thumb+5*16):
		shared[points[i]]=chart[i]
	for i in range(source_count,points.size()):
		if shared.has(points[i]):check(shared[points[i]]==chart[i],"continuous light and palm on both sides of the UV seam")
	print("HATCHET thumb web=",joined," blended=",inner)
	check(joined==16 and inner==9,"shared thumb ring retains all nine palm weights")
	check(samples>60 and weights[686].a<.1,"palm skin covers the inner hand")
	# Fit the actual tapered faces either side of the socket. Moving
	# the hand along the handle changes its radius and local tangent.
	var origin:=tool.transform*StudyHands.Hatchet.GRIP
	var along:=(tool.basis*(StudyHands.Hatchet.UPPER-StudyHands.Hatchet.LOWER)).normalized()
	var blade_normal:=tool.basis.z.normalized()
	var edge_axis:=along.cross(blade_normal)
	var planes:Array[Plane]=[]
	var shaft:=PackedVector3Array()
	for surf in tool.mesh.get_surface_count():
		var wood:=tool.mesh.surface_get_arrays(surf)
		var xyz:PackedVector3Array=wood[Mesh.ARRAY_VERTEX]
		var ids=wood[Mesh.ARRAY_INDEX]
		if ids==null or ids.is_empty():ids=range(xyz.size())
		for i in range(0,ids.size(),3):
			var a:Vector3=(tool.transform*xyz[ids[i]]-origin)*1000.
			var b:Vector3=(tool.transform*xyz[ids[i+1]]-origin)*1000.
			var c:Vector3=(tool.transform*xyz[ids[i+2]]-origin)*1000.
			var axis:=Vector3(along.dot(a),along.dot(b),along.dot(c))
			if axis[axis.min_axis_index()]>=0. or axis[axis.max_axis_index()]<=0.:continue
			var face:=Plane(a,b,c)
			planes.append(face if face.d>0. else -face)
			shaft.append(a)
			shaft.append(b)
			shaft.append(c)
	check(planes.size()==20,"ten pairs of actual shaft triangles cross the grip")
	check_palm_wrap(points,indices,roots,origin,shaft)
	var gaps:=PackedFloat32Array()
	check_grip_contacts(points,indices,roots)
	# Each nail and its contact shadow travel with the original vertex.
	# UV splits for the shared 05B thumb are checked separately above.
	for digit in 5:
		var first:=roots+digit*Rest.DIGIT
		var nail_vertices:=0
		var lit:=true
		for i in range(first,first+Rest.DIGIT):
			var data:=chart[i]
			lit=lit and data.is_finite() and absf(data.x)>1. and absf(data.x)<512. and absf(data.y)<256.
			var at:=(data.abs()-data.abs().floor())*ATLAS
			var k:=(i-first)/16
			check((data.x<0.)==(digit==4 and floorf(absf(data.y))>114.),
				"closed thumb skin keeps a consistent tint across the open UV seam")
			if digit==4:
				if k<5:
					at=at/INNER*POCKET
					check(at.x>8. and at.y>8. and at.x<POCKET.x-8. and at.y<POCKET.y-8.,"thumb chart stays inside skin")
					if k==4:check(floorf(data.y)==0.,"complete blend before leaving the palm chart")
					elif (i-first)%16==1:check(floorf(data.y)>21.,"palm continues onto the thumb base")
				else:
					check(at.x>5. and at.x<177. and at.y>366. and at.y<508.,"thumbnail keeps a filtering margin")
					if k==5:check(floorf(data.y)==0.,"no blended samples between the two skin islands")
			if data.y<0.:
				nail_vertices+=1
				check(i>=first+9*16 and i<first+15*16,"nail stays beyond last knuckle")
		check(lit and nail_vertices>=6,"baked contact light and nail bed on digit "+str(digit))
	for digit in range(-1,4):
		var first:=roots+digit*Rest.DIGIT if digit>=0 else 520
		var end:=first+Rest.DIGIT if digit>=0 else roots
		var nearest:=INF
		for i in range(first,end):
			var radial:=points[i]-origin
			var gap:=-INF
			for face in planes:gap=maxf(gap,face.distance_to(radial*1000.))
			nearest=minf(nearest,gap)
		gaps.append(nearest)
		check(nearest>-.05 and nearest<.8,"palm and all four pads contact hatchet shaft")
		if digit>=0:
			var tip:=points[end-1]-origin
			check(tip.dot(edge_axis)<-.014 and tip.dot(blade_normal)>0.,
				"fingertip turns past the near rim toward the palm")
	# Detect collapsed texture coordinates on the thumbnail and web,
	# including the shared ring. Reject grey atlas background on the pad.
	var texture:Texture2D=hand.mesh.surface_get_material(0).get_shader_parameter("cloth_or_skin")
	var skin:=texture.get_image()
	if skin.is_compressed():skin.decompress()
	var bad_fingers:=0
	var finger_samples:=0
	const PROBES:=[Vector3.RIGHT,Vector3(.5,.5,0),Vector3(.34,.33,.33),Vector3(.5,0,.5)]
	var minimum:=INF
	var outside:=0
	var camera:=hand.to_local(eye.global_position)
	for i in range(0,indices.size(),3):
		var a:=indices[i]
		var b:=indices[i+1]
		var c:=indices[i+2]
		var furthest:=maxi(a,maxi(b,c))
		if furthest<roots:continue
		if furthest<thumb:
			# The narrow white edge of a nail is lighter than the surrounding skin.
			var distal:=(furthest-roots)%Rest.DIGIT>=12*16
			for t:Vector3 in PROBES:
				var pos:=(uv[a]*t.x+uv[b]*t.y+uv[c]*t.z)*Rest.ATLAS
				var col:=skin.get_pixelv(Vector2i(pos))
				var edge:=distal and col.r>.75 and col.r-col.b>.075
				if col.r-col.b<.11 and not edge:bad_fingers+=1
				finger_samples+=1
			continue
		var normal:Vector3=(points[c]-points[a]).cross(points[b]-points[a])
		var pixel:=uv[a]*Rest.ATLAS
		var u:=uv[b]*Rest.ATLAS-pixel
		var v:=uv[c]*Rest.ATLAS-pixel
		for sample:Vector2 in [pixel,pixel+(u+v)*.5,pixel+(u+v)/3.]:
			var color:=skin.get_pixelv(Vector2i(sample))
			if color.r-color.b<.11:outside+=1
		if normal.normalized().dot((camera-points[a]).normalized())>.28:
			minimum=minf(minimum,absf(u.cross(v))/(normal.length()*1e6))
	print("HATCHET grip clearance_mm=",gaps," min_visible_texels_per_mm2=",minimum," outside=",outside)
	print("HATCHET finger skin samples=",finger_samples," background=",bad_fingers)
	check(finger_samples>=7900 and bad_fingers==0,"four curled fingers stay inside the skin artwork")
	check(minimum>1. and outside==0,"continuous skin on the visible thumb and web")

func check_hatchet_wrist(yard:Node,hand:MeshInstance3D,tool:MeshInstance3D)->void:
	# The original motion test only looked slightly below the horizon.
	# Compare the actual forearm to the metacarpal axis across mouse pitch,
	# including full lowering where the old solve reverted to a generic grip.
	var upper:Node3D=yard.body.parts.UpperArmR
	var elbow:Node3D=yard.body.parts.ForearmR
	var attachment:=tool.transform
	var worst:=0.
	var longest:=0.
	var previous:=Vector3.ZERO
	var samples:=0
	yard.warp(0)
	for mode in ["stand","crouch","lower","third","raise","first"]:
		if mode in ["third","first"]:yard.command(KEY_V)
		yard.character.hands=mode not in ["lower","third"]
		var sweep:bool=mode in ["stand","crouch"]
		for i in (182 if sweep else 18):
			await physics_frame
			var pitch:=maxi(0,i-12)
			yard.character.look_pitch=deg_to_rad((pitch-86 if mode=="stand" else 83-pitch) if sweep else -8)
			yard.advance(HAND_DT,Vector3.ZERO,false,false,mode=="crouch")
			yard.character.present(1.,HAND_DT)
			var fore:=hand.position-elbow.position
			worst=maxf(worst,rad_to_deg(hand.basis.y.angle_to(fore)))
			check(absf(upper.position.distance_to(elbow.position)-.30)<.0001 and absf(fore.length()-.26)<.0001,
				"fixed arm lengths through look and carry transitions")
			check(tool.visible and tool.transform.is_equal_approx(attachment),"no grip slip through look or toggle")
			var wrist:Vector3=yard.view.to_local(hand.global_position)
			if sweep and i>12:longest=maxf(longest,wrist.distance_to(previous))
			previous=wrist
			samples+=1
		if not sweep:
			check(yard.character.third==(mode in ["third","raise"]),"hatchet view changed")
			check(yard.body.reach==(1. if yard.character.hands else 0.),"hatchet reached requested height")
			check(hand.basis.z.x>.5,"right palm faces inward when lowered and raised")
			if mode=="third" and "--pitch-study" in OS.get_cmdline_user_args():
				for sleeve:MeshInstance3D in [yard.body.parts.UpperArmL,upper]:
					var offset:float=sleeve.get_instance_shader_parameter(&"sleeve_root")
					check(is_zero_approx(offset),"third person clears the first-person sleeve adjustment")
	print("WRIST samples=",samples," max_bend_deg=",worst," max_mm_per_degree=",longest*1000.)
	check(worst<11. and longest<.012,"bounded wrist and continuous one-degree look sweep")

func wrist_views(stage:SubViewport,yard:Node,hand:MeshInstance3D,tool:MeshInstance3D,media:Dictionary)->void:
	# Show the same live mesh and skinning from outside the player camera.
	# Each row shows the palm, the thumb side and the knuckles.
	const SIZE:=Vector2i(480,300)
	var sheet:=Image.create_empty(SIZE.x*3,SIZE.y*2,false,Image.FORMAT_RGBA8)
	var lens:=Camera3D.new()
	stage.add_child(lens)
	lens.set_orthogonal(.225,.01,1.)
	lens.cull_mask=1<<18
	var saved:=Vector3i(hand.layers,tool.layers,stage.canvas_cull_mask)
	for row in 2:
		yard.character.look_pitch=deg_to_rad(-8. if row==0 else -65.)
		yard.character.reset_pose()
		for i in 12:
			await physics_frame
			yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
			yard.character.present(1.,HAND_DT)
		if row==1:
			stage.size=Vector2i(960,540)
			await RenderingServer.frame_post_draw
			media["down.webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.8)
		hand.layers=lens.cull_mask
		tool.layers=lens.cull_mask
		stage.canvas_cull_mask=0
		stage.size=SIZE
		lens.make_current()
		var axes:=hand.global_basis
		var centre:=hand.global_position-axes.y*.038
		for col in 3:
			var direction:Vector3=[-axes.z,(-axes.x-axes.y*.42).normalized(),(axes.y+axes.z*.65).normalized()][col]
			lens.look_at_from_position(centre+direction*.48,centre,axes.z if col==1 else -axes.x)
			await RenderingServer.frame_post_draw
			var view:=stage.get_texture().get_image()
			view.convert(sheet.get_format())
			sheet.blit_rect(view,Rect2i(Vector2i.ZERO,SIZE),Vector2i(col,row)*SIZE)
		hand.layers=saved.x
		tool.layers=saved.y
		stage.canvas_cull_mask=saved.z
		yard.view.make_current()
	lens.free()
	media["wrist.webp"]=sheet.save_webp_to_buffer(true,.89)

# Show the equipped mesh with the same vertex shader and joint inputs.
# A separate studio keeps its lighting and surface overrides out of play.
func grip_views(hand:MeshInstance3D,tool:MeshInstance3D,media:Dictionary)->void:
	const SIZE:=Vector2i(700,574)
	var stage:=SubViewport.new()
	stage.own_world_3d=true
	stage.size=SIZE
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("34383d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.21
	env.ssao_enabled=true
	env.ssao_radius=.031
	env.ssao_intensity=2.2
	camera.environment=env
	camera.make_current()
	var skin:=MeshInstance3D.new()
	skin.mesh=hand.mesh
	stage.add_child(skin)
	var mat:=ShaderMaterial.new()
	mat.shader=Shader.new()
	var source:=hand.mesh.surface_get_material(0) as ShaderMaterial
	mat.shader.code=source.shader.code.get_slice("void fragment()",0)+"""
void fragment() {
	ALBEDO = vec3(.33);
	ROUGHNESS = .65;
}
"""
	skin.material_override=mat
	for joint in [&"joint_turn",&"joint_end"]:
		skin.set_instance_shader_parameter(joint,hand.get_instance_shader_parameter(joint))
	var wood:=MeshInstance3D.new()
	wood.mesh=tool.mesh
	wood.transform=tool.transform
	stage.add_child(wood)
	var grey:=StandardMaterial3D.new()
	grey.albedo_color=Color("737373")
	grey.roughness=.8
	wood.material_override=grey
	var key:=DirectionalLight3D.new()
	key.light_energy=1.23
	# Shadow maps at hand scale leave dotted patterns over the knuckles.
	# Ambient occlusion shows the contact creases without that aliasing.
	stage.add_child(key)
	var rim:=DirectionalLight3D.new()
	rim.light_energy=.6
	stage.add_child(rim)
	var frame:=StudyHands.Hatchet.Grip.seat()
	var centre:=StudyHands.Hatchet.SOCKET+frame*Vector3(0,-.013,-.006)
	var sheet:=Image.create_empty(SIZE.x*3+8,SIZE.y*2+4,false,Image.FORMAT_RGBA8)
	sheet.fill(Color("191b1d"))
	var directions:=[GRIP_PALM_VIEW,Vector3(-.63,-.52,-.72),Vector3(.1,.27,-1.),
		Vector3(.44,-.64,-.76),GRIP_THUMB_VIEW,Vector3(-.2,.88,.72)]
	# Switch only the materials. Use the same posed hand, lens, light and
	# tool transform for each pair, separate from the live first-person crop.
	for textured in [false,true]:
		if textured:
			skin.material_override=null
			wood.material_override=null
		for i in directions.size():
			var dir:Vector3=frame*directions[i].normalized()
			var target:=centre
			if i==1:target+=frame*Vector3(-.015,-.002,-.009)
			camera.set_orthogonal(.124 if i==1 else .141,.01,.71)
			camera.look_at_from_position(target+dir*.39,target,-frame.x)
			key.basis=camera.basis*Basis.from_euler(Vector3(-.77,-.67,0.))
			rim.basis=camera.basis*Basis.from_euler(Vector3(-.48,2.1,0.))
			await RenderingServer.frame_post_draw
			var view:=stage.get_texture().get_image()
			view.convert(sheet.get_format())
			sheet.blit_rect(view,Rect2i(Vector2i.ZERO,SIZE),Vector2i(i%3,i/3)*(SIZE+Vector2i(4,4)))
		if textured:media["skin.webp"]=sheet.save_webp_to_buffer(true,.82)
		else:media["clay.webp"]=sheet.save_webp_to_buffer(true,.90)
	stage.free()

func check_hatchet_finger_positions(hand:MeshInstance3D,eye:Camera3D,crop:Vector2i,first:int)->void:
	# The marked crop was taken at -22 degrees before pitch was isolated.
	# Reproject the live mesh at that wrist origin for the shape check.
	# Separately require the real lens to match the original level view.
	const MARKED_ORIGIN:=Vector3(.255895,-.115335,-.222472)
	const MARKED_ROW:=1249
	const LEVEL_EDGES:=[341.9,480.3,604.5,687.7]
	var marked:=hand.global_transform
	marked.origin=eye.to_global(MARKED_ORIGIN)
	var p:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var edges:=PackedFloat32Array()
	var live:=PackedFloat32Array()
	for d in 4:
		var bottom:=-INF
		var actual:=-INF
		for i in StudyHands.Rest.DIGIT:
			var local:=p[first+d*StudyHands.Rest.DIGIT+i]
			bottom=maxf(bottom,eye.unproject_position(marked*local).y-MARKED_ROW)
			actual=maxf(actual,eye.unproject_position(hand.to_global(local)).y-crop.y)
		edges.append(snappedf(bottom,.1))
		live.append(snappedf(actual,.1))
		check(absf(actual-LEVEL_EDGES[d])<1.,"live finger %d matches level framing"%d)
	print("HATCHET projected finger edges px=",edges," live=",live)
	check(absf(edges[0]-288.)<5.,"index stays anchored in the carry view")
	check(edges[1]>400. and edges[1]<426.,"middle finger follows the grip down the shaft")
	check(edges[2]>515. and edges[2]<539.,"ring finger fills the previous little finger position")
	check(absf(edges[3]-608.)<7.,"little finger reaches the marked lower edge")
	# Measure the whole last segment in this camera. A straight joint
	# alone also passes when the thumb lies flat along the index.
	var thumb:=first+4*StudyHands.Rest.DIGIT
	var knuckle:=Vector3.ZERO
	for i in 16:knuckle+=p[thumb+7*16+i]/16.
	var tip:=p[thumb+StudyHands.Rest.DIGIT-1]
	var delta:=eye.unproject_position(hand.to_global(tip))-eye.unproject_position(hand.to_global(knuckle))
	var angle:=rad_to_deg(atan2(delta.y,-delta.x))
	print("HATCHET projected thumb angle_deg=",snappedf(angle,.01)," knuckle_to_tip_px=",delta)
	check(angle>26. and angle<42. and delta.x< -85.,"thumb crosses the fingers diagonally in first person")

# Check between physics samples too. The other belt tools share a
# carry pose, while the right straight overrides both resting wrists.
func check_action_pitch(yard:Node)->void:
	var c=yard.character
	var body=yard.body
	var nodes:Array[Node3D]=[body.parts.HandR,body.parts.HandL,body.parts.ForearmR,body.parts.ForearmL]
	var drift:=0.
	var turn:=0.
	for slot in [0,2,3,4,5,6,9]:
		yard.belt.select_belt_slot(slot)
		if slot==9:
			yard.request_straight()
			check(yard._punch.active,"empty slot starts the pitch test strike")
		for tick in (27 if slot==9 else 1):
			var level:Array[Transform3D]=[]
			for pitch in [0,-55,-86,83]:
				c.look_pitch=deg_to_rad(pitch)
				c.presentation.invalidate_pose()
				c.present(.67,0.)
				if slot==9:
					yard._punch.elapsed=tick*HAND_DT
					yard.animate_hands(HAND_DT)
				var lens:Transform3D=yard.view.global_transform.affine_inverse()
				for i in nodes.size():
					var pose:=lens*nodes[i].global_transform
					if pitch==0:level.append(pose)
					drift=maxf(drift,pose.origin.distance_to(level[i].origin))
					turn=maxf(turn,pose.basis.y.angle_to(level[i].basis.y))
					if i<2:turn=maxf(turn,pose.basis.x.angle_to(level[i].basis.x))
	yard._punch.cancel(body)
	print("PITCH rack tools and strike max_mm=",drift*1000.," angle_deg=",rad_to_deg(turn))
	check(drift<.00001 and turn<.0001,"interpolated tool and punch poses stay in the lens")

# Isolate view pitch from time. The same stride and breath must put both
# hands, the visible forearms and the tool in the same place in the lens.
func check_view_pitch(stage:SubViewport,yard:Node,media:Dictionary,proof:bool)->void:
	var c=yard.character
	var body=yard.body
	var eye:Camera3D=yard.view
	var tool:MeshInstance3D=c.held_visual
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	const SIZE:=Vector2i(960,540)
	const TILE:=Vector2i(736,414)
	const GAP:=6
	const ROWS:=[0,55,86]
	stage.size=SIZE
	c.eye_target=1.65
	c.vertical_fov=77.
	eye.fov=77.
	var sheet:Image
	var caption:Label
	if proof:
		sheet=Image.create_empty(TILE.x*2+GAP,TILE.y*3+2*GAP,false,Image.FORMAT_RGBA8)
		sheet.fill(Color("1d252a"))
		caption=Label.new()
		caption.add_theme_font_size_override("font_size",27)
		caption.add_theme_constant_override("outline_size",6)
		caption.add_theme_color_override("font_outline_color",Color("1d252a"))
		caption.position=Vector2(22,16)
		stage.add_child(caption)
	var viewport:=stage.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,not proof)
	for col in 2:
		yard.belt.select_belt_slot(9 if col==0 else 1)
		yard.warp(0)
		for i in 22:
			await physics_frame
			yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
			c.present(1.,0.)
		if col:body.carry_pose.reset()
		var hand:Node3D=body.parts.HandR
		var point:Vector3=StudyHands.Hatchet.SOCKET if col else Vector3.ZERO
		var item:=tool.transform
		var nodes:Array[Node3D]=[hand,body.parts.HandL,body.parts.ForearmR,body.parts.ForearmL]
		var level:Array[Transform3D]=[]
		var origin:=Vector2.ZERO
		var drift:=0.
		var shift:=0.
		var rotation:=0.
		var gap:=0.
		var compression:=0.
		var elapsed:=0
		var cycles:=0
		var cpu:=0.
		var gpu:=0.
		var draws:=0
		var primitives:=0
		var memory:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		for down in 170:
			# Start at level, then include every allowed degree in both directions.
			var angle:=down if down<=86 else 86-down
			await physics_frame
			c.look_pitch=deg_to_rad(-float(angle))
			var before:PackedInt64Array=meter.thread_work()
			var start:=Time.get_ticks_usec()
			yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
			c.present(1.,0.)
			elapsed+=Time.get_ticks_usec()-start
			var after:PackedInt64Array=meter.thread_work()
			cycles+=after[0]-before[0]
			check(body.local_view and body.reach==1. and eye.fov==77. and
				is_equal_approx(eye.rotation.x,c.look_pitch) and is_equal_approx(eye.position.y,1.65),
				"pitch moves the camera through the requested angle")
			check(tool.visible==bool(col) and tool.transform==item,"pitch preserves the belt selection and attachment")
			var pixel:=eye.unproject_position(hand.to_global(point))*2.
			if down==0:origin=pixel
			drift=maxf(drift,pixel.distance_to(origin))
			for sleeve:MeshInstance3D in [body.parts.UpperArmL,body.parts.UpperArmR]:
				var offset:float=sleeve.get_instance_shader_parameter(&"sleeve_root")
				var side:=1. if sleeve==body.parts.UpperArmR else -1.
				var seam:Vector3=body.parts.Neck.position+Vector3.RIGHT*(.21*side)
				gap=maxf(gap,seam.distance_to(sleeve.transform*Vector3(0,offset,0)))
				compression=maxf(compression,offset)
			for j in nodes.size():
				var relative:=eye.global_transform.affine_inverse()*nodes[j].global_transform
				if down==0:level.append(relative)
				shift=maxf(shift,relative.origin.distance_to(level[j].origin))
				# Forearm markers can roll around the bone. Its axis drives skinning.
				rotation=maxf(rotation,relative.basis.y.angle_to(level[j].basis.y))
				if j<2:rotation=maxf(rotation,relative.basis.x.angle_to(level[j].basis.x))
			if angle in ROWS:
				print("PITCH slot=",c.held_item," down=",angle," pixel=",pixel)
				if proof:caption.text=("Hatchet" if col else "Empty hands")+"   /   "+("Level" if angle==0 else str(angle)+"° down")
			await RenderingServer.frame_post_draw
			if not proof:
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
				draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
				primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			elif angle in ROWS:
				var data:=stage.get_texture().get_image()
				data.convert(Image.FORMAT_RGBA8)
				data.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
				sheet.blit_rect(data,Rect2i(Vector2i.ZERO,TILE),Vector2i(col,ROWS.find(angle))*(TILE+Vector2i(GAP,GAP)))
		print("PITCH item=",c.held_item," samples=170 max_px=",drift," arm_mm=",shift*1000.," deg=",rad_to_deg(rotation))
		print("PITCH sleeve seam_mm=",gap*1000.," max_compression_mm=",compression*1000.)
		check(gap<.00001 and compression<.255/1.5,"sleeve joins vest without folding back on itself")
		print("PITCH cost item=",c.held_item," cycles=",cycles," elapsed_us=",elapsed," cpu_ms=",cpu," gpu_ms=",gpu,
			" draws=",draws," primitives=",primitives," retained=",OS.get_static_memory_usage()-memory,
			" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
		check(drift<.05 and shift<.00001 and rotation<.0001,"raised hands and forearms stay fixed in camera space")
		if not proof:check(cpu>0 and gpu>0 and draws>0,"pitch sweep rendered and measured")
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	if proof:
		caption.free()
		media["pitch.webp"]=sheet.save_webp_to_buffer(true,.90)

func hatchet_study(stage:SubViewport,yard:Node,receipt:String,proof:bool)->void:
	var measure_only:bool="--no-captures" in OS.get_cmdline_user_args()
	var pitch_study:bool="--pitch-study" in OS.get_cmdline_user_args()
	var interval:=2 if "--compact" in OS.get_cmdline_user_args() else 1
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	stage.size=Vector2i(960,540)
	check_default_hands(yard)
	yard.mount_belt()
	if not yard.belt:
		check(false,"TerraForest toolbelt required for the hatchet study")
		return
	yard.belt.select_belt_slot(1)
	var hand:MeshInstance3D=yard.body.parts.HandR
	var tool:MeshInstance3D=yard.character.held_visual
	var attachment:=tool.transform
	check(yard.character.held_item==2 and tool.mesh==yard.sample_models[2],"existing rack hatchet")
	var socket:Vector3=attachment*StudyHands.Hatchet.GRIP
	check(socket.distance_to(StudyHands.Hatchet.SOCKET)<.0001,"shaft inside curled fingers")
	# The study hand has four fingers followed by the thumb. Measure
	# the grip against the fitted handle, independent of wrist bend.
	var points:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	# Seam copies follow the original grip vertices.
	var thumb_tip:int=yard.body.grip_skin.vertex_count-1
	var thumb:=points[thumb_tip]
	# The index tip now turns in to the palm. Check the outside of its
	# middle segment, which must stay between the camera and the wood.
	var index:=Vector3.ZERO
	for i in 16:index+=points[thumb_tip+1-5*StudyHands.Rest.DIGIT+8*16+i]/16.
	var shaft:=(attachment.basis*(StudyHands.Hatchet.UPPER-StudyHands.Hatchet.LOWER)).normalized()
	var elbow:Node3D=yard.body.parts.ForearmR
	var shoulder:Node3D=yard.body.parts.UpperArmR
	for i in 30:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.,HAND_DT)
		await RenderingServer.frame_post_draw
	var media:={}
	var movie:=walk_header(stage.size)
	var previous:=Vector3.ZERO
	var rest:=Vector3.ZERO
	var frame:=0
	check_grip_surface(hand,tool,yard.view,yard.character.study_hands,yard.body.open_right_hand())
	# Reading the viewport back every draw can suppress Godot's delayed
	# GPU timestamps. Profile only the matching run without readback.
	RenderingServer.viewport_set_measure_render_time(viewport,measure_only)
	for mode in ["stand","walk","sprint","stop"]:
		var moving:bool=mode in ["walk","sprint"]
		var cpu:=0.
		var gpu:=0.
		var cycles:=0
		var elapsed:=0
		var draws:=0
		var primitives:=0
		var memory:=OS.get_static_memory_usage()
		var count:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var lo:=Vector3.INF
		var hi:=-Vector3.INF
		var step:=0.
		var bend:=0.
		var edge:=1.
		for n in 90:
			await physics_frame
			var before:PackedInt64Array=meter.thread_work()
			var start:=Time.get_ticks_usec()
			yard.advance(HAND_DT,Vector3.FORWARD if moving else Vector3.ZERO,mode=="sprint",false,false)
			yard.character.present(1.,HAND_DT)
			elapsed+=Time.get_ticks_usec()-start
			var after:PackedInt64Array=meter.thread_work()
			cycles+=after[0]-before[0]
			var wrist:Vector3=yard.view.transform.affine_inverse()*hand.position
			if frame>0:step=maxf(step,wrist.distance_to(previous))
			previous=wrist
			lo=lo.min(wrist)
			hi=hi.max(wrist)
			check(tool.visible and tool.transform.is_equal_approx(attachment) and tool.get_parent()==hand,"fixed grip")
			var toward_eye:=hand.to_local(yard.view.global_position)-socket
			toward_eye=toward_eye.slide(shaft).normalized()
			check((thumb-socket).dot(toward_eye)>.012 and (index-socket).dot(toward_eye)>.012,
				"thumb and curled index on camera side of shaft")
			check(hand.global_basis.determinant()>0.99 and hand.global_basis.x.y<-.8,
				"right-handed wrist with index above little finger")
			if frame==0:rest=wrist
			bend=maxf(bend,rad_to_deg(hand.basis.y.angle_to(hand.position-elbow.position)))
			check(absf(shoulder.position.distance_to(elbow.position)-.30)<.0001 and
				absf(elbow.position.distance_to(hand.position)-.26)<.0001,"preserve arm lengths")
			var tip:Vector3=tool.to_global(Vector3(.06359,.081,0))
			edge=minf(edge,yard.view.unproject_position(tip).x/stage.size.x)
			if mode=="stop" and n>=60:check(wrist.distance_to(rest)<.007,"return to breathing after stop")
			await RenderingServer.frame_post_draw
			if measure_only:
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			draws+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
			primitives+=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			if not measure_only and not pitch_study:
				var label:String=mode if n==64 else ("brake" if mode=="stop" and n==6 else "")
				if label!="":media[label+".webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.80 if proof else .93)
				if not proof and frame%interval==0:
					var encoded:=stage.get_texture().get_image().save_webp_to_buffer(true,.75)
					walk_frame(movie,encoded,stage.size,frame/interval,HAND_DT*interval)
			frame+=1
		print("HATCHET ",mode," ticks=90 end=",yard.player.position," range_mm=",(hi-lo)*1000.," step_mm=",step*1000.,
			" bend_deg=",bend," edge_x=",edge,
			" cycles=",cycles," elapsed_us=",elapsed,
			(" cpu_ms=%f gpu_ms=%f"%[cpu,gpu]) if measure_only else " readback", " draws=",draws,
			" primitives=",primitives," retained=",OS.get_static_memory_usage()-memory,
			" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-count," peak=",OS.get_static_memory_peak_usage())
		check(draws>0,"hatchet rendered")
		if measure_only:check(cpu>0 and gpu>0,"measure hatchet viewport")
		check(edge>.6 and edge<.9 and bend<25. and step<.012,"clear aim and smooth wrist")
		if mode=="stand":check((hi-lo).length()<.007,"restrained idle")
		if mode=="walk":check((hi-lo).length()>.02 and (hi-lo).length()<.05,"walking swing")
		if mode=="sprint":check((hi-lo).length()>.055,"stronger sprint swing")
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	await check_study_belt(yard)
	await check_hatchet_wrist(yard,hand,tool)
	if measure_only:
		if pitch_study:
			await check_view_pitch(stage,yard,media,false)
			check_action_pitch(yard)
			yard.warp(3)
			yard.player.reset_at(Vector3(1.35,yard.course.ground(1.35,23.)+.025,23.),PI)
			yard.character.reset_pose()
			await punch_study(stage,yard,receipt,false)
		return
	if proof:
		# A matching high-resolution view of the grip against the yard floor.
		# Use the actual first-person lens, lighting, skin shader and wrist.
		stage.size=Vector2i(3840,2160)
		yard.warp(0)
		yard.character.look_pitch=deg_to_rad(-22.)
		yard.character.reset_pose()
		for i in 12:
			await physics_frame
			yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
			yard.character.present(1.,HAND_DT)
		await RenderingServer.frame_post_draw
		var centre:=Vector2i(yard.view.unproject_position(hand.to_global(socket.lerp(Vector3.ZERO,.32))))
		var size:=Vector2i(1056,832)
		var crop:=(centre-size/2).clamp(Vector2i.ZERO,stage.size-size)
		check_hatchet_finger_positions(hand,yard.view,crop,thumb_tip+1-5*StudyHands.Rest.DIGIT)
		var detail:=stage.get_texture().get_image().get_region(Rect2i(crop,size))
		media["grip.webp"]=detail.save_webp_to_buffer(true,.95)
		if pitch_study:
			var settings:={"eye":1.65,"angles":[0,55,86],"grip_fov":yard.view.fov,
				"grip_pitch":-22,"grip_eye":yard.view.position.y,
				"joint.gdshader":FileAccess.get_sha256(yard.body.STUDY_JOINT)}
			await check_view_pitch(stage,yard,media,true)
			save_hatchet_review(yard,tool,receipt,media,settings,512)
			return
		await grip_views(hand,tool,media)
		await wrist_views(stage,yard,hand,tool,media)
	if not proof:
		var file:="RIFF".to_ascii_buffer()
		file.resize(8)
		file.encode_u32(4,movie.size())
		file.append_array(movie)
		media["hatchet.webp"]=file
	save_hatchet_review(yard,tool,receipt,media,{"fps":60/interval},512 if proof else 8192/interval)

# Two independent physics spaces in the same render frame. Leave player
# preferences alone and select both poses through the live yard toolbelt.
func compare_05b(left:SubViewport,empty:Node,receipt:String,proof:bool)->void:
	const IDLE:=120
	const FRAMES:=330
	const SAMPLES:=[78,253]
	var right:=SubViewport.new()
	var equipped:=hand_stage(right)
	# The bottom row is an unscaled crop of these same renders.
	# Halve the full views once for the top row, with no second camera.
	var size:=Vector2i(1920,1080) if proof else Vector2i(1792,1008)
	var half:=size/2
	var detail:=Vector2i(half.x,456 if proof else 428)
	var crop:=Rect2i(size-detail,detail)
	var pair_size:=Vector2i(size.x+4,half.y+4+detail.y)
	var stages:=[left,right]
	var labs:=[empty,equipped]
	var labels:Array[Label]=[]
	for i in 2:
		var yard:Node=labs[i]
		var stage:SubViewport=stages[i]
		stage.size=size
		yard.warp(3)
		yard.character.eye_target=1.65
		yard.character.vertical_fov=77.
		yard.view.fov=yard.character.vertical_fov
		yard.player.reset_at(Vector3(1.35,yard.course.ground(1.35,23.)+.025,23.),PI)
		yard.mount_belt()
		if not yard.belt or yard.interactive or not yard.character.settings_path.is_empty():
			check(false,"matched views need isolated yard toolbelts")
			right.free()
			return
		yard.belt.select_belt_slot(9 if i==0 else 1)
		yard.belt.visible=false
		yard.character.reset_pose()
		var label:=arm_label(stage,30)
		label.position.y=28.
		label.add_theme_font_size_override("font_size",34)
		var bar:=StyleBoxFlat.new()
		bar.bg_color=Color("0e1e25cf")
		bar.border_width_left=6
		bar.border_color=Color("82ddc4" if i==0 else "ffbe69")
		bar.content_margin_left=22.
		bar.content_margin_right=20.
		bar.content_margin_top=8.
		bar.content_margin_bottom=8.
		label.add_theme_stylebox_override("normal",bar)
		labels.append(label)
	var hand:MeshInstance3D=equipped.body.parts.HandR
	var tool:MeshInstance3D=equipped.character.held_visual
	var attachment:=tool.transform
	var media:={}
	var pair:=Image.create_empty(pair_size.x,pair_size.y,false,Image.FORMAT_RGB8)
	pair.fill(Color("13212b"))
	var full:Image
	if proof:
		full=Image.create_empty(2*size.x+4,size.y,false,Image.FORMAT_RGB8)
		full.fill(Color("13212b"))
	var movie:=walk_header(pair_size)
	# Compare the depth of the same palm landmark, allowing the
	# silhouette to shorten naturally when the fingers fold.
	const PALM:=Vector3(0.,.043,-.004)
	var near:=Vector2(INF,INF)
	var far:=-near
	var sum:=Vector2.ZERO
	var depths:=Vector2.ZERO
	var start:Vector3=empty.player.position
	var travel:=0.
	var peak:=0.
	var lens_error:=0.
	var lo:=Vector2.INF
	var hi:=-Vector2.INF
	var wood:PackedVector3Array=tool.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var blade:=PackedVector3Array()
	for v in wood:
		if v.y>.05:blade.append(v)
	check(not blade.is_empty(),"hatchet head samples")
	for n in range(-40,FRAMES):
		await physics_frame
		var moving:=n>=IDLE
		for i in 2:
			var yard:Node=labs[i]
			if n==-40 or n==IDLE:
				labels[i].text=("05B empty hand" if i==0 else "Hatchet grip")+"    /    "+("Walking" if moving else "Standing")
			yard.advance(HAND_DT,Vector3.FORWARD if moving else Vector3.ZERO,false,false,false)
			yard.character.present(1.,HAND_DT)
			check(not yard.character.third and yard.body.human and yard.character.hands and is_equal_approx(yard.view.fov,77.),"matched first person")
			if n<0:continue
			var wrist:Node3D=yard.body.parts.HandR
			var pose:Transform3D=yard.view.global_transform.affine_inverse()*wrist.global_transform
			check(pose.basis.get_scale().is_equal_approx(Vector3.ONE),"unscaled hand")
			depths[i]=-(pose*PALM).z
		if n==0:
			check_default_hands(empty)
			check(equipped.character.held_item==2 and tool.mesh==equipped.sample_models[2],"paired rack hatchet")
			check_grip_surface(hand,tool,equipped.view,equipped.character.study_hands,equipped.body.open_right_hand())
		if n>=0:
			var segment:=int(moving)
			var ratio:=depths.x/depths.y
			sum[segment]+=ratio
			near[segment]=minf(near[segment],ratio)
			far[segment]=maxf(far[segment],ratio)
			check(depths.x>0. and depths.y>0. and ratio>.89 and ratio<1.11,"matched palm scale")
			check(is_equal_approx(empty.player.stride_speed,equipped.player.stride_speed),"same walking speed")
			if not moving:check(empty.player.stride_speed<.001,"stationary comparison")
			elif n>=IDLE+30:check(absf(empty.player.stride_speed-1.4)<.13,"ordinary walk")
			lens_error=maxf(lens_error,empty.view.global_position.distance_to(equipped.view.global_position))
			check(empty.view.global_transform.is_equal_approx(equipped.view.global_transform) and
				empty.player.position.is_equal_approx(equipped.player.position),"matched camera and footfalls")
			check(empty.character.held_item==0 and empty.body.parts.HandR.mesh==empty.character.study_hands.current and
				equipped.character.held_item==2 and tool.visible and tool.get_parent()==hand and
				tool.transform.is_equal_approx(attachment),"same two loadouts")
			peak=maxf(peak,empty.player.stride_speed)
			if not moving:start=empty.player.position
			for v in blade:
				var p:Vector2=equipped.view.unproject_position(tool.to_global(v))/Vector2(size)
				lo=lo.min(p)
				hi=hi.max(p)
		await RenderingServer.frame_post_draw
		if n<0 or (proof and not n in SAMPLES):continue
		for i in 2:
			var image:Image=stages[i].get_texture().get_image()
			image.convert(Image.FORMAT_RGB8)
			if proof:full.blit_rect(image,Rect2i(Vector2i.ZERO,size),Vector2i(i*(size.x+4),0))
			var x:=i*(half.x+4)
			pair.blit_rect(image,crop,Vector2i(x,half.y+4))
			image.resize(half.x,half.y,Image.INTERPOLATE_BILINEAR)
			pair.blit_rect(image,Rect2i(Vector2i.ZERO,half),Vector2i(x,0))
		if proof:
			var key:="walk" if moving else "stand"
			media[key+".webp"]=pair.save_webp_to_buffer(true,.93)
			media[key+"_full.webp"]=full.save_webp_to_buffer(true,.92)
		else:
			# Preserve every 60 Hz frame. Bound the total size by reducing
			# compression quality on complex views, never the playback rate.
			var quality:=.72
			var still:=pair.save_webp_to_buffer(true,quality)
			var allowance:=(16*1024*1024-8192-movie.size())/(FRAMES-n)-32
			while still.size()>allowance and quality>.48:
				quality-=.055
				still=pair.save_webp_to_buffer(true,quality)
			walk_frame(movie,still,pair_size,n,HAND_DT)
	travel=empty.player.position.distance_to(start)
	var means:=sum/Vector2(IDLE,FRAMES-IDLE)
	check(absf(means.x-1.)<.06 and absf(means.y-1.)<.06,"05B projected palm scale at rest and in motion")
	print("MATCHED ticks=",FRAMES," camera_delta_mm=",lens_error*1000.," scale=",near," / ",means," / ",far,
		" blade=",lo," to ",hi," max_mps=",peak," travel_m=",travel," bytes=",movie.size())
	check(lens_error<.0001 and travel>4. and peak>1.3 and peak<1.6,"normal lab walking pace")
	check(lo.x>.57 and lo.y>.005 and hi.x<.995 and hi.y<1.,"hatchet head in frame")
	if not proof:
		var file:="RIFF".to_ascii_buffer()
		file.resize(8)
		file.encode_u32(4,movie.size())
		file.append_array(movie)
		media["comparison.webp"]=file
	var metadata:={"panes":["05B","hatchet"],"fps":60,"idle":IDLE,"ticks":FRAMES,"eye_m":1.65,
		"walk_m":travel,"speed_mps":peak,"camera_delta_m":lens_error,"samples":SAMPLES if proof else [],
		"view_px":[size.x,size.y],"lower_crop_px":[crop.position.x,crop.position.y,detail.x,detail.y],
		"pitch_deg":rad_to_deg(empty.character.look_pitch),"blade_bounds":[lo.x,lo.y,hi.x,hi.y],
		"palm_scale_stand":[near.x,means.x,far.x],"palm_scale_walk":[near.y,means.y,far.y]}
	save_hatchet_review(equipped,tool,receipt,media,metadata,1024 if proof else 16384)
	right.free()

func save_hatchet_review(yard:Node,tool:MeshInstance3D,receipt:String,media:Dictionary,metadata:Dictionary,kib:int)->void:
	var bytes:=0
	for data in media.values():bytes+=data.size()
	print("HATCHET bytes=",bytes)
	check(bytes<(kib-4)*1024,"hatchet media reservation")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique hatchet folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],ceili(kib/1024.),files)
	var record:={"run":receipt,"images":files,"fov":yard.view.fov,"study":FileAccess.get_sha256(yard.body.STUDY),
		"capture":FileAccess.get_sha256(get_script().resource_path),"hatchet":tool.mesh.get_meta("source_model_sha256")}
	record.merge(metadata)
	record["hand_mesh"]=FileAccess.get_sha256(StudyHands.Hatchet.Grip.MESH)
	for file:String in ["bake_hatchet.gd","grip_light.gd","grip.gdshader","hand_reference.png"]:
		var input:="res://authoring/lab_survivor/"+file
		if FileAccess.file_exists(input):record[file]=FileAccess.get_sha256(input)
	for file in ["mannequin","presentation","player_view","anatomy/yard_study","anatomy/survivor_hands","anatomy/hand_rest","anatomy/index_fit","anatomy/hatchet","anatomy/hatchet_grip","anatomy/study_belt"]:
		var path:=YARD.get_base_dir().path_join(file+".gd")
		if FileAccess.file_exists(path):record[file]=FileAccess.get_sha256(path)
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"hatchet manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})

func hand_stage(stage:SubViewport)->Node:
	stage.size=HAND_SIZE
	stage.own_world_3d=true
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var yard=load(YARD.get_base_dir().path_join("yard.study.tscn")).instantiate()
	stage.add_child(yard)
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.hud.get_parent().visible=false
	yard.command(KEY_P)
	return yard

# Rehearse on the disposable yard belt. Observe copies in wrist space so
# the camera cannot drive the solver or disturb first-person depth.
func support_fit(hand:MeshInstance3D,part:MeshInstance3D,bucket:bool)->void:
	var v:PackedVector3Array=hand.mesh.surface_get_blend_shape_arrays(0)[0][Mesh.ARRAY_VERTEX]
	var local:=part.global_transform.affine_inverse()*hand.global_transform
	var half:=part.mesh.get_aabb().size*.5
	var gaps:=[]
	var lengths:=[]
	var colors:PackedColorArray=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var bind:PackedVector3Array=hand.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var turn:Vector4=hand.get_instance_shader_parameter(&"joint_turn")
	var trail:=absf((Quaternion(turn.x,turn.y,turn.z,turn.w)*Vector3.UP).x)
	var drift:=clampf((.235-trail)*.26,-.05,.05)
	var painted:=[]
	var planes:Array[Plane]=[]
	if not bucket:
		var faces:=part.mesh.get_faces()
		for i in range(0,faces.size(),3):
			var plane:=Plane(faces[i],faces[i+1],faces[i+2])
			if plane.normal.length_squared()>.99:planes.append(plane if plane.d>=0. else -plane)
	for digit in 5:
		var count:=2126-IndexStudy.FREE
		var rebuilt:=digit==0
		var first:=count+IndexStudy.ROOT+1 if rebuilt else count-(5-digit)*241
		var rings:=IndexStudy.PROFILE.size()-1 if rebuilt else 15
		var stride:=IndexStudy.STRIDE if rebuilt else 16
		var distance:=INF
		var shown:=INF
		var length:=0.
		var reference:=0.
		var previous:=Vector3.ZERO
		var prior:=Vector3.ZERO
		for k in rings+1:
			var n:=1 if k==rings else (IndexStudy.SIDES if rebuilt else 16)
			var centre:=Vector3.ZERO
			var original:=Vector3.ZERO
			for j in n:
				var p:=v[first+stride*k+j]
				original+=bind[first+stride*k+j]
				centre+=p
				var q:=local*p
				var after:=p
				if colors[first+stride*k+j].a<1. and p.y>.08:
					var half_angle:=drift*(1.-colors[first+stride*k+j].a)
					var hinge:=Vector3(0,.092,0)
					after=hinge+Quaternion(half_angle,0,0,1).normalized()*(p-hinge)
				var actual:=local*after
				if bucket:
					if Vector2(q.x,q.z).length()<.103:distance=minf(distance,(-.437-q.y)/local.basis.y.length())
					if Vector2(actual.x,actual.z).length()<.103:shown=minf(shown,(-.437-actual.y)/local.basis.y.length())
				else:
					distance=minf(distance,((q/half).length()-1.)*half.x)
					if digit in [0,4]:
						var outside:=-INF
						for plane in planes:outside=maxf(outside,plane.distance_to(actual))
						shown=minf(shown,outside)
			centre/=float(n)
			original/=float(n)
			if k:reference+=previous.distance_to(original)
			previous=original
			if k:length+=centre.distance_to(prior)
			prior=centre
		check(absf(length-reference)<.0001,"left digit length "+str(digit))
		gaps.append(snappedf(distance*1000.,.01))
		painted.append(snappedf(shown*1000.,.01) if is_finite(shown) else null)
		lengths.append(snappedf(length*1000.,.01))
		if digit in [0,4]:print("LEFT_TIP ",digit," ",prior)
	print("LEFT_FIT ",part.name," gap_mm=",gaps," shader_mm=",painted," lengths_mm=",lengths," drift=",drift)
	for gap in painted:
		if gap!=null:check(absf(gap)<.8,"support surface within 0.8 mm "+str(gap))

func support_sheet(stage:SubViewport,yard:Node,part:MeshInstance3D,bucket:bool)->PackedByteArray:
	var hand:MeshInstance3D=yard.body.parts.HandL
	support_fit(hand,part,bucket)
	var size:=Vector2i(444,330)
	var sheet:=Image.create(size.x*3,size.y*2,false,Image.FORMAT_RGB8)
	var view:=SubViewport.new()
	view.own_world_3d=true
	view.size=size
	view.msaa_3d=Viewport.MSAA_4X
	view.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(view)
	var camera:=Camera3D.new()
	view.add_child(camera)
	camera.near=.002
	camera.far=2.
	camera.fov=27.
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("31424d")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_energy=.55
	camera.environment=env
	studio_light(camera,Vector3(-.6,.9,.7),Color(1.,.945,.89),1.1)
	studio_light(camera,Vector3(.9,.2,.4),Color(.77,.86,1.),.55)
	var model:=MeshInstance3D.new()
	view.add_child(model)
	model.mesh=hand.mesh
	model.set_blend_shape_value(0,hand.get_blend_shape_value(0))
	for key in [&"joint_turn",&"joint_end"]:model.set_instance_shader_parameter(key,hand.get_instance_shader_parameter(key))
	var object:=MeshInstance3D.new()
	view.add_child(object)
	object.mesh=part.mesh
	object.transform=hand.global_transform.affine_inverse()*part.global_transform
	var centre:=Vector3(0,.098,-.018) if bucket else Vector3(.012,.098,-.026)
	var dirs:=[Vector3.BACK,Vector3(.98,.12,.20),Vector3(-.98,.12,.20),Vector3(.1,1,.22),Vector3.FORWARD]
	for i in 5:
		object.visible=not bucket or i!=4
		var focus:=centre if i!=3 or bucket else object.position
		var dist:=.44 if bucket else (.18 if i==3 else .37)
		camera.look_at_from_position(focus+dirs[i].normalized()*dist,focus,Vector3.BACK if i==3 else Vector3.UP)
		for j in 3:await RenderingServer.frame_post_draw
		var frame:=view.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		sheet.blit_rect(frame,Rect2i(Vector2i.ZERO,size),Vector2i(i%3,i/3)*size)
	var eye:=stage.get_texture().get_image()
	eye.convert(Image.FORMAT_RGB8)
	eye.resize(size.x,250,Image.INTERPOLATE_LANCZOS)
	sheet.blit_rect(eye,Rect2i(Vector2i.ZERO,eye.get_size()),Vector2i(size.x*2,size.y+40))
	view.free()
	return sheet.save_webp_to_buffer(true,.92)

func hand_build_cost(yard:Node)->void:
	var body:Node3D=yard.body
	var original:RefCounted=body.empty_pose
	var layout:RefCounted=body.grip_skin
	var open:Mesh=body.parts.HandL.mesh
	body.parts.HandL.mesh=body.open_left_hand()
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	const Straight=preload("res://addons/addon_character_calibration/anatomy/right_straight.gd")
	var count:int=body.open_left_hand().surface_get_array_len(0)
	for batch in 5:
		var memory:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:PackedInt64Array=meter.thread_work()
		for j in 4:
			var pair:=StudyHands.new(body)
			var grip:=pair.right_hand()
			check(grip.posed(StudyHands.HandStandard.Form.CYLINDER)!=null,"fitted palm")
			for gesture in 3:
				var shape:int=Straight.Shape.PINCH if gesture==1 else Straight.Shape.SUPPORT
				var sample:=Straight.make_gesture(pair.rest.left,count,shape,gesture==2)
				check(sample.get_blend_shape_count()==1,"support shape built")
		var end:PackedInt64Array=meter.thread_work()
		print("HAND_BUILD pairs=4 grips=4 gestures=12 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1]," retained=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
		await RenderingServer.frame_post_draw
	body.empty_pose=original
	body.grip_skin=layout
	body.parts.HandL.mesh=open

func support_review(stage:SubViewport,yard:Node,receipt:String)->void:
	var c=yard.character
	yard.mount_belt()
	yard.warp(0)
	c.third=false
	c.hands=true
	c.look_pitch=deg_to_rad(-12.)
	c.reset_pose()
	var media:={}
	var timing:=OS.get_environment("TF_ARM_REVIEW")=="3"
	var sequence:=OS.get_environment("TF_ARM_REVIEW")=="2"
	var compare:=OS.get_environment("TF_ARM_REVIEW")=="4"
	var eye_review:=compare or timing or sequence or OS.get_environment("TF_ARM_REVIEW")=="1"
	if eye_review:
		yard.hud.hide()
		yard.belt.hide()
	var left:Mesh=c.study_hands.rest.left
	var straight=preload("res://addons/addon_character_calibration/anatomy/right_straight.gd")
	var meter:Object=ClassDB.instantiate("NativeResourceUsage")
	var viewport:=stage.get_viewport_rid()
	if timing:
		RenderingServer.viewport_set_measure_render_time(viewport,true)
		await hand_build_cost(yard)
		await hand_cost(stage,yard,true)
		RenderingServer.viewport_set_measure_render_time(viewport,true)
	for shape in ([] if eye_review else [straight.Shape.SUPPORT,straight.Shape.PINCH]):
		for batch in 3:
			var memory:=OS.get_static_memory_usage()
			var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
			var start:PackedInt64Array=meter.thread_work()
			for k in 32:
				var sample:Mesh=straight.make_gesture(left,c.body.open_left_hand().surface_get_array_len(0),shape,shape==straight.Shape.SUPPORT)
				if sample.get_blend_shape_count()!=1:check(false,"gesture target")
			var end:PackedInt64Array=meter.thread_work()
			print("LEFT_BUILD ",shape," batches=32 cycles=",end[0]-start[0]," cpu_us=",end[1]-start[1]," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," bytes=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())
			await RenderingServer.frame_post_draw
	for slot in [6,6,3,4]:
		var bucket:bool=not yard.supplies
		yard.belt.select_belt_slot(slot)
		for n in 55:
			c.sample(HAND_DT)
			c.present(1.,HAND_DT)
		var rev:int=yard.belt.inventory.get_revision()
		var move=yard._motion.bucket
		var label:String=("pour" if move.next_pour else "scoop") if bucket else str(c.held_item)
		var frames:=[1,16,30,50,80,105,127,144,169] if bucket else [1,12,22,28,40,47,55,66,79]
		var strip:=Image.create(960,540,false,Image.FORMAT_RGB8) if sequence else null
		if bucket:yard._motion.start(c,false)
		else:check(c.action_presenter().begin_use(1,c.held_item),"serve "+label)
		if failures:return
		var cycles:=0
		var gpu:=0.
		var cpu:=0.
		var draws:=0
		var primitives:=0
		var peak_bend:=0.
		var step:=0.
		var last:Vector3=c.body.parts.HandL.position
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var bytes_start:=OS.get_static_memory_usage()
		for n in range(1,176 if bucket else 92):
			var t0:PackedInt64Array=meter.thread_work() if timing else PackedInt64Array()
			c.sample(HAND_DT)
			c.present(1.,HAND_DT)
			if timing:
				cycles+=meter.thread_work()[0]-t0[0]
				var h:Node3D=c.body.parts.HandL
				var fore:Vector3=h.position-c.body.parts.ForearmL.position
				check(absf(fore.length()-.26)<.0002 and h.transform.is_finite(),"fixed left forearm "+label)
				peak_bend=maxf(peak_bend,rad_to_deg(fore.angle_to(h.basis.y)))
				step=maxf(step,last.distance_to(h.position))
				last=h.position
				await RenderingServer.frame_post_draw
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
				cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
				draws+=stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
				primitives+=stage.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
				continue
			if compare:
				if n==((84 if move.pouring else 63) if bucket else 40):
					var held:Mesh=c.body.parts.HandL.mesh
					check(held.get_blend_shape_count()==1,"support active "+label)
					check_support_skin(c.study_hands,held)
					print("PAIR_CONTACT ",label," tick=",n)
					var control:=IndexStudy.Rest.new()
					control.left=hand_control_surface(held,c.body.open_left_hand())
					control.right=c.body.parts.HandR.mesh
					await paired_gpu(yard,control)
				continue
			if eye_review:
				if sequence:
					if n in frames:
						for j in 3:await RenderingServer.frame_post_draw
						var snap:=stage.get_texture().get_image()
						snap.convert(Image.FORMAT_RGB8)
						snap.resize(320,180,Image.INTERPOLATE_LANCZOS)
						var idx:=frames.find(n)
						strip.blit_rect(snap,Rect2i(0,0,320,180),Vector2i(idx%3*320,idx/3*180))
					continue
				if (bucket and n==(84 if move.pouring else 63)) or (not bucket and n in [28,40,47]):
					var palm:MeshInstance3D=c.body.parts.HandL
					var elbow:Node3D=c.body.parts.ForearmL
					var fore:Vector3=(palm.global_position-elbow.global_position).normalized()
					var optical:Transform3D=yard.view.global_transform.affine_inverse()
					print("LEFT_ARM ",label," tick=",n," bend=",rad_to_deg(fore.angle_to(palm.global_basis.y))," fore=",optical.basis*fore," aim=",optical.basis*palm.global_basis.y," wrist=",optical*palm.global_position," elbow=",optical*elbow.global_position)
					for j in 3:await RenderingServer.frame_post_draw
					var image:=stage.get_texture().get_image()
					image.resize(960,540,Image.INTERPOLATE_LANCZOS)
					media[label+"-"+str(n)+".webp"]=image.save_webp_to_buffer(true,.83)
				continue
			if (bucket and n==(84 if move.pouring else 63)) or (not bucket and n in [28,40]):
				var part:MeshInstance3D=move.pail if bucket else c.action_presenter().supplies.details._portion
				check(part!=null and part.is_visible_in_tree() and c.body.parts.HandL.mesh.get_blend_shape_count()==1,"support visible "+label)
				if failures:return
				print("LEFT_FRAME ",label," tick=",n)
				check_support_skin(c.study_hands,c.body.parts.HandL.mesh)
				media[label+"-"+str(n)+".webp"]=await support_sheet(stage,yard,part,bucket)
		if timing:
			print("SUPPORT_ACTION ",label," ticks=",175 if bucket else 91," cycles=",cycles," cpu_ms=",cpu," gpu_ms=",gpu," draws=",draws," primitives=",primitives," max_bend_deg=",peak_bend," step_mm=",step*1000.," retained=",OS.get_static_memory_usage()-bytes_start," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
			check(draws>0 and gpu>0. and step<.05,"continuous support "+label)
		if sequence:media[label+".webp"]=strip.save_webp_to_buffer(true,.84)
		check(c.study_hands.rest.left==left and c.body.parts.HandL.mesh==left,"left restored "+label)
		check(rev==yard.belt.inventory.get_revision(),"unchanged belt "+label)
		if label=="pour":yard.switch_rack()
	if compare:return
	if timing:
		RenderingServer.viewport_set_measure_render_time(viewport,false)
		return
	check(media.size()==(4 if sequence else (8 if eye_review else 6)),"support review coverage")
	var bytes:=0
	for file in media:bytes+=media[file].size()
	print("LEFT_REVIEW bytes=",bytes," peak=",OS.get_static_memory_peak_usage())
	check(bytes<508*1024,"support proof budget")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique support proof folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],1,files)
	var record:={"run":receipt,"images":files,"capture":FileAccess.get_sha256(get_script().resource_path)}
	record["mirrored"]=true
	record["camera"]=OS.get_environment("TF_ARM_REVIEW")
	for file in ["right_straight","bucket_pose","item_gesture","supply_details","hand_rest"]:
		record[file]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/"+file+".gd"))
	arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})

# Capture the active pair and a food gesture. Only inspection instances move.
func palm_poses(yard:Node,receipt:String)->void:
	var hands:StudyHands=yard.character.study_hands
	var stage:=SubViewport.new()
	stage.own_world_3d=true
	stage.size=Vector2i(1160,1040)
	stage.msaa_3d=Viewport.MSAA_4X
	stage.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	root.add_child(stage)
	var camera:=Camera3D.new()
	stage.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.near=.01
	camera.far=1.5
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("2a3943")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_sky_contribution=0.
	env.ambient_light_energy=.35
	camera.environment=env
	studio_light(camera,Vector3(-.86,.75,.66),Color("ffefdd"),.92)
	studio_light(camera,Vector3(.9,.26,.54),Color("e1ecff"),.64)
	studio_light(camera,Vector3(0.,-.84,.41),Color("ffe7d4"),.35)
	studio_light(camera,Vector3(.5,.8,-.7),Color("d4ebff"),.72)
	camera.look_at_from_position(Vector3(0.,0.,-.6),Vector3.ZERO,Vector3.UP)
	var models:Array[MeshInstance3D]=[]
	for i in 2:
		var model:=MeshInstance3D.new()
		stage.add_child(model)
		models.append(model)
	var paired:Array[Mesh]=[hands.rest.left,hands.current]
	const Straight=preload("res://addons/addon_character_calibration/anatomy/right_straight.gd")
	var food:Array[Mesh]=[Straight.make_gesture(paired[0],yard.body.open_left_hand().surface_get_array_len(0),Straight.Shape.PINCH),
			hands.right_hand().posed(StudyHands.HandStandard.Form.CYLINDER,217)]
	check_support_skin(hands,food[0])
	var media:={}
	# Source, roll, pitch, inward tilt, wrist turn, distance to midline,
	# wrist height and camera span. Frame both forearms at the same scale.
	var poses:={
		"01-front":[paired,0.,0.,4.,4.,.071,-.034,.318],
		"02-rest":[paired,-9.,12.,8.,8.,.073,-.038,.306],
		"03-web":[paired,-32.,-11.,14.,7.,.077,-.046,.298],
		"04-thumb":[paired,58.,2.,2.,12.,.085,-.034,.3],
		"05-food":[food,-23.,18.,7.,8.,.072,-.034,.29]}
	for name in poses:
		var pose:Array=poses[name]
		camera.size=pose[7]
		for i:int in 2:
			var model:=models[i]
			var s:=1. if i==0 else -1.
			model.mesh=pose[0][i]
			if model.mesh.get_blend_shape_count():model.set_blend_shape_value(0,1.)
			model.position=Vector3(s*pose[5],pose[6],0.)
			model.basis=Basis(Vector3.BACK,s*deg_to_rad(pose[3]))*Basis(Vector3.RIGHT,deg_to_rad(pose[2]))*Basis(Vector3.UP,s*deg_to_rad(pose[1]))
			var local_arm:Vector3=Basis(Vector3.BACK,s*deg_to_rad(pose[4]))*model.basis.y
			var turn:=Quaternion(Vector3.UP,model.basis.inverse()*local_arm)
			for key in [&"joint_turn",&"joint_end"]:model.set_instance_shader_parameter(key,Vector4(turn.x,turn.y,turn.z,turn.w))
		for j in 4:await RenderingServer.frame_post_draw
		var frame:=stage.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		media[name+".webp"]=frame.save_webp_to_buffer(true,.93)
	stage.free()
	check(hands.rest.left==paired[0] and hands.current==paired[1],"unchanged 05B hands")
	check(media.size()==5,"paired pose coverage")
	save_palm_study(receipt,media)

func save_palm_study(receipt:String,media:Dictionary)->void:
	var bytes:=0
	for file in media:bytes+=media[file].size()
	print("PALM bytes=",bytes)
	check(bytes<1000*1024,"palm sheet budget")
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique palm proof folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],1,files)
	var record:={"run":receipt,"images":files,"capture":FileAccess.get_sha256(get_script().resource_path)}
	arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})

func hand_review()->void:
	var args:=OS.get_cmdline_user_args()
	var receipt:=""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):receipt=arg.trim_prefix("--check-evidence-dir=")
	var proof:="--proof" in args
	var thumb_review:="--thumb-study" in args
	var index_review:="--index-study" in args or thumb_review
	if receipt.is_empty() or "--isolated-render" not in args or "--yard-review" not in args:
		check(false,"05B needs the isolated yard runner")
		return
	var stage:=SubViewport.new()
	var yard:=hand_stage(stage)
	check_standing_hands(yard.course.survivor_datum)
	if "--compare-05b" in args and "--hatchet-study" in args:
		if not failures:await compare_05b(stage,yard,receipt,proof)
		stage.free()
		return
	if "--standing-hands" in args:
		if not failures:await standing_hands(stage,yard,receipt)
		stage.free()
		return
	yard.warp(3)
	yard.player.reset_at(Vector3(1.35,yard.course.ground(1.35,23.)+.025,23.),PI)
	yard.character.reset_pose()
	check(yard.body.human and yard.body.survivor_library==yard.body.STUDY and yard.body.plant_boots,"study human")
	check(not yard.interactive and yard.player.native==null and yard.character.settings_path.is_empty(),"isolated lab motor")
	for i in 20:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.)
	for i in 5:await RenderingServer.frame_post_draw
	if "--tool-study" in args:
		var review=load("res://tests/study_tool_actions.gd")
		check(review!=null and review.can_instantiate(),"tool motion review loaded")
		if not failures:
			var playback=review.new()
			await playback.run(self,stage,yard,receipt,args)
		stage.free()
		return
	if "--hatchet-study" in args:
		await hatchet_study(stage,yard,receipt,proof)
		stage.free()
		return
	if "--punch-study" in args:
		await punch_study(stage,yard,receipt,proof)
		stage.free()
		return
	check_default_hands(yard)
	var media:={}
	if proof and OS.get_environment("TF_PALM_REVIEW")=="poses":
		await palm_poses(yard,receipt)
		stage.free()
		return
	if proof and not index_review and OS.get_environment("TF_SUPPORT_REVIEW")=="1":
		await support_review(stage,yard,receipt)
		stage.free()
		return
	if proof and not index_review:
		media["current_eye.webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.88)
		await paired_studio(yard,media)
		if OS.get_environment("TF_PAIRED_COST_ONLY")=="1":
			await paired_cost(stage,yard)
			stage.free()
			return
	hand_controls(yard)
	if failures:
		stage.free()
		return
	if index_review:await index_controls(stage,yard,thumb_review)
	else:await hand_cost(stage,yard,true)
	if failures:
		stage.free()
		return
	yard.character.reset_pose()
	for i in 16:
		await physics_frame
		yard.advance(HAND_DT,Vector3.ZERO,false,false,false)
		yard.character.present(1.)
	var movie:=walk_header(HAND_SIZE)
	var count:=180
	var origin:Vector3=yard.player.position
	var initial:Transform3D=yard.body.parts.HandR.transform
	var low:=INF
	var high:=-INF
	var path_length:=0.
	var max_travel:=0.
	var prior:Vector3=yard.body.parts.HandR.position
	var started:=Time.get_ticks_usec()
	for n in count:
		var walking:=n>=30 and n<150
		for i in 2:
			await physics_frame
			var last:Vector3=yard.player.position
			yard.advance(HAND_DT,Vector3.FORWARD if walking else Vector3.ZERO,false,false,false)
			path_length+=last.distance_to(yard.player.position)
		yard.character.present(1.)
		var wrist:Vector3=yard.body.parts.HandR.position
		low=minf(low,wrist.y)
		high=maxf(high,wrist.y)
		max_travel=maxf(max_travel,prior.distance_to(wrist))
		prior=wrist
		if n==0:
			var left:=hand_extent(yard,"L")
			var right:=hand_extent(yard,"R")
			check(absf(left.position.y-.945)<.018 and left.end.x<.18,"05B left edge")
			check(absf(right.position.x-.58)<.015 and absf(right.position.y-.725)<.015,"05B right silhouette")
		if index_review and proof and n!=0:continue
		if (index_review or proof) and n not in [0,37,52]:continue
		# Keep every motor sample and coalesce the two stationary holds.
		if (n>0 and n<30) or (n>156 and n<179):continue
		await RenderingServer.frame_post_draw
		var image:=stage.get_texture().get_image()
		if n in [0,37,52,149,179]:
			print("HANDS frame=",n," ",hand_extent(yard,"L")," ",hand_extent(yard,"R")," speed=",yard.player.stride_speed)
			media["standing.webp" if n==0 else "frame_%03d.webp"%n]=image.save_webp_to_buffer(true,.94)
		if index_review:
			if thumb_review:
				if n==0:
					stage.size=HAND_SIZE*(3 if proof else 4)
					for j in 3:await RenderingServer.frame_post_draw
					var scale:=3 if proof else 4
					var box:=Rect2i(Vector2i(652,488)*scale,Vector2i(279,155)*scale)
					var crop:=stage.get_texture().get_image().get_region(box)
					check_thumb_streak(crop,scale)
					media["thumb.webp"]=crop.save_webp_to_buffer(true,.96)
					stage.size=HAND_SIZE
					for j in 3:await RenderingServer.frame_post_draw
				continue
			if n==0:
				yard.view.fov=63.
				for j in 3:await RenderingServer.frame_post_draw
				media["first_person_63.webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.95)
				stage.size=HAND_SIZE*3
				for j in 3:await RenderingServer.frame_post_draw
				var close:=Rect2i(673*3,482*3,247*3,148*3)
				media["index.webp"]=stage.get_texture().get_image().get_region(close).save_webp_to_buffer(true,.97)
				stage.size=HAND_SIZE
				yard.view.fov=75.
				await index_studio(yard.body.parts.HandR,proof,media)
			continue
		if n==0:
			# Render the same field of view at higher resolution for inspection.
			stage.size=HAND_SIZE*3
			for j in 3:await RenderingServer.frame_post_draw
			var detail:=stage.get_texture().get_image().get_region(Rect2i(640*3,450*3,315*3,178*3))
			media["detail.webp"]=detail.save_webp_to_buffer(true,.95)
			stage.size=HAND_SIZE
			for j in 3:await RenderingServer.frame_post_draw
		if not proof and n<=156:
			var encoded:=image.save_webp_to_buffer(true,.86)
			if n==0:walk_frame(movie,encoded,HAND_SIZE,0,1.)
			elif n==156:walk_frame(movie,encoded,HAND_SIZE,0,.8)
			else:walk_frame(movie,encoded,HAND_SIZE,n,1./30.)
	if not proof and not index_review:media["walk.webp"]=webp_chunk("RIFF",movie)
	var bytes:=0
	for file in media:bytes+=media[file].size()
	var distance:=origin.distance_to(yard.player.position)
	print("HANDS travel=",distance," path=",path_length," wrist_y_mm=",(high-low)*1000.," max_step_mm=",max_travel*1000.,
		" bytes=",bytes," capture_ms=",(Time.get_ticks_usec()-started)/1000,
		" peak=",OS.get_static_memory_peak_usage())
	check(high-low>.004 and max_travel<.006,"05B subtle stride response")
	check(absf(path_length-5.6)<.2 and yard.body.stride==0.,"four seconds at study pace and stop")
	check(initial.is_equal_approx(yard.body.parts.HandR.transform),"05B settles back to the original rest")
	var full_kib:=1024 if index_review else 5632
	var kib:=512 if proof else full_kib
	if thumb_review:kib=256 if proof else 640
	check(bytes<kib*1024-4096,"05B media reservation")
	stage.free()
	if failures:return
	var folder:="res://.build/survivor-anatomy/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		check(false,"unique hand capture folder")
		return
	var files:={}
	for file in media:arm_save(folder,file,media[file],6,files)
	var record:={"run":receipt,"images":files,"proof":proof,"metres":path_length,
		"paired":true,
		"fov":75,"size":[HAND_SIZE.x,HAND_SIZE.y],"walk_seconds":4,"physics_hz":60,
		"study":FileAccess.get_sha256("res://.build/survivor-study.res"),
		"frames":0 if proof or index_review else 128,"samples":count,"fps":30,"capture":FileAccess.get_sha256(get_script().resource_path)}
	if index_review:
		if thumb_review:record["thumb_fov"]=75
		else:record["index_fov"]=63
		record["anatomy/index_fit"]=FileAccess.get_sha256(YARD.get_base_dir().path_join("anatomy/index_fit.gd"))
	for file in ["mannequin","presentation","player_view","yard","motor","anatomy/hand_rest","anatomy/survivor_hands","anatomy/index_fit","anatomy/yard_study"]:
		record[file]=FileAccess.get_sha256(YARD.get_base_dir().path_join(file+".gd"))
	var manifest:=JSON.stringify(record,"  ").to_utf8_buffer()
	check(manifest.size()<=4096,"05B manifest")
	if not failures:arm_save(folder,"review.json",manifest,1,{})


func run() -> void:
	if "--third-actions" in OS.get_cmdline_user_args():
		var third_review=load("res://tests/third_person_actions.gd")
		if third_review and third_review.can_instantiate():
			await third_review.new().run(self)
		else:
			check(false,"third-person actions could not load")
		print("CALIBRATION failures=", failures)
		quit(1 if failures else 0)
		return
	if "--crouch-study" in OS.get_cmdline_user_args():
		await load("res://tests/crouch_study.gd").new().run(self)
		print("CALIBRATION failures=", failures)
		quit(1 if failures else 0)
		return
	if "--hands-05b" in OS.get_cmdline_user_args():
		await hand_review()
		print("CALIBRATION failures=", failures)
		quit(1 if failures else 0)
		return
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
