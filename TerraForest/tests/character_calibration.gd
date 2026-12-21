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
		if key in ["ForearmL","ForearmR","Neck"]:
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
	var eye_hash:=FileAccess.get_sha256(eye_source)
	var shader_hash:=FileAccess.get_sha256(source)
	var neck_hash:=FileAccess.get_sha256(neck_source)
	if (digest.is_empty() or shader_hash.is_empty() or neck_hash.is_empty() or face_hash.is_empty()
			or eye_hash.is_empty() or detail_hash.is_empty()):
		check(false,"missing source GLB, portrait or shader")
		return
	var refresh:="--refresh-neck" in OS.get_cmdline_user_args()
	var matched:=false
	if ResourceLoader.exists(destination):
		var current:MeshLibrary=load(destination)
		if (current.get_meta("source_sha256","")==digest and current.get_meta("shader_sha256","")==shader_hash
				and current.get_meta("face_sha256","")==face_hash
				and current.get_meta("eye_sha256","")==eye_hash and current.get_meta("detail_sha256","")==detail_hash
				and current.get_meta("exact_head",false)):
			if current.get_meta("neck_sha256","")==neck_hash:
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
	check(meshes.size()==17,"survivor part count")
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
				blend.set_shader_parameter("bend_region",Vector2(-.047,.024) if wrist else Vector2(-.080,.120))
				blend.set_shader_parameter("sleeve",not wrist)
				bends[wrist]=blend
			mesh.surface_set_material(0,bends[wrist])
			# The proximal end can leave the imported bind-pose bounds.
			var radius:=.294 if wrist else .17
			mesh.custom_aabb=mesh.get_aabb().merge(AABB(-Vector3.ONE*radius,Vector3.ONE*radius*2.0))
		library.create_item(i)
		library.set_item_name(i,label)
		library.set_item_mesh(i,mesh)
	check(prepared.size()==4 and prepared.values().has("SurvivorFace") and prepared.values().has("SurvivorDetail")
			and library.find_item_by_name("GripR")>=0,"four textures and right hand")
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
