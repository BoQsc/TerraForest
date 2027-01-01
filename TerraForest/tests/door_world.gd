# SPDX-License-Identifier: 0BSD
extends "res://tests/combined_resource_route.gd"
var motion_captures:=0
var capture_output:="res://reports/door_animation_world/"+str(int(Time.get_unix_time_from_system()))
var captured_clips:Array[Dictionary]=[]
func run() -> void:
	game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;game.background_fps=60;root.add_child(game)
	if not check(await wait_for(func():return not game.loading_active,100),"normal world loads with door component"):await finish();return
	game.player_view.entry.finish()
	game.set_physics_process(false);game._clear_motion()
	game.zombies.population_enabled=false
	game.zombies.clear()
	game.zombies.enabled=true
	game.player.collision_mask|=game.zombies.CHARACTER_LAYER
	game.session_menu.set_open(false)
	if game.session_menu.developer:game.session_menu.toggle_developer()
	var door: Node3D=game.doors.collection
	var origin: Vector3=game.player.position+Vector3(0,8,-3)
	var pose:=Transform3D(Basis.IDENTITY,origin)
	if "--capture-door-animation" in OS.get_cmdline_user_args():
		# Reference jamb stays fixed, exactly as the surrounding wall does.
		for center: Vector3 in [Vector3(-.055,1.1,0),Vector3(1.055,1.1,0),Vector3(.5,2.25,0)]:
			var frame := MeshInstance3D.new()
			var member := BoxMesh.new()
			member.size = Vector3(1.21,.1,.18) if center.y>2.2 else Vector3(.1,2.2,.18)
			frame.mesh = member
			game.add_child(frame)
			frame.transform = pose.translated_local(center)
	var id: int=door.insert_instance(game.model_tool.records(pose,door),AABB())
	check(id>0,"door inserted in normal model collection")
	door.set_collision_focus(origin)
	aim(origin+Vector3(0.5,0,2),origin+Vector3(0.5,1,0))
	for i in 15:await physics_frame;await process_frame
	check(game.player_hud.interaction_hint.visible and game.player_hud.interaction_hint.text=="E · Open wooden door","main-world HUD shows aimed door action")
	use();await finish_motion()
	check(game.doors.state.is_open(id),"normal E input opens targeted door")
	check(game.terrain.changed_since_save,"interaction marks world dirty")
	var components: Dictionary=game.persistence._capture().sections
	check(components.has("door_hinges") and game.doors.state.validate_snapshot(components.door_hinges),"compound capture includes valid native door state")
	var model: PackedByteArray=door.capture_snapshot()
	game.doors.state.forget(id)
	check(game.doors.state.restore_storage_snapshot(components.door_hinges) and door.restore_snapshot(model),"captured open door restores")
	aim(origin+Vector3(2,0,-0.5),origin+Vector3(0,1,-0.5))
	for i in 15:await physics_frame;await process_frame
	if not game.player_hud.interaction_hint.visible:print("DOOR_RESTORE_DIAGNOSTIC ",{"pose":door.get_instance(id),"stats":door.collision_stats(),"camera":game.camera.global_transform,"ray":game.structures.blocks.raycast_scene(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3,7,[game.player.get_rid()],true),"hint":game.player_hud.interaction_hint.text})
	check(game.player_hud.interaction_hint.visible and game.player_hud.interaction_hint.text=="E · Close wooden door","main-world HUD reflects restored open hinge")
	use();await finish_motion()
	check(not game.doors.state.is_open(id),"normal E input closes restored door")
	check(door.get_instance(id)==game.model_tool.records(pose,door),"closed door returns to original placed transform")
	for side: float in [-1.0,1.0]:
		aim(origin+Vector3(0.5,0,side*0.38),origin+Vector3(0.5,1.62,0))
		for frame in 12:await physics_frame;await process_frame
		use();await finish_motion()
		check(game.doors.state.is_open(id),"E opens while pressed against the closed door from side "+str(side))
		aim(origin+Vector3(0.38,0,-0.5),origin+Vector3(0,1.62,-0.5))
		for frame in 12:await physics_frame;await process_frame
		use();await finish_motion()
		check(not game.doors.state.is_open(id),"E closes while the player occupies the swing from side "+str(side))
	check(game.doors.state.toggle(door,id,AABB()).ok,"prepare open leaf for player-overlap check")
	aim(origin+Vector3(0.02,0,-0.5),origin+Vector3(-1,1.62,-0.5))
	for frame in 12:await physics_frame;await process_frame
	check(game.player_hud.interaction_hint.text=="E · Close wooden door" and game.player_hud.interaction_hint.visible,"close hint remains available with the camera inside the open leaf")
	use();await finish_motion()
	check(not game.doors.state.is_open(id),"E closes from inside the open leaf")
	aim(origin+Vector3(0.5,0,0.02),origin+Vector3(0.5,1.62,-1))
	for frame in 12:await physics_frame;await process_frame
	check(game.player_hud.interaction_hint.text=="E · Open wooden door" and game.player_hud.interaction_hint.visible,"open hint remains available with the camera inside the closed leaf")
	use();await finish_motion()
	check(game.doors.state.is_open(id),"E opens from inside the closed leaf")
	aim(origin+Vector3(0.2,0,-0.2),origin+Vector3(0,1.62,-0.5))
	for frame in 12:await physics_frame;await process_frame
	use();await finish_motion()
	check(not game.doors.state.is_open(id),"player overlap with the final closed leaf does not veto closing")
	game.player.velocity=Vector3(0,0,-2)
	for frame in 30:
		await physics_frame
		game.player.velocity=Vector3(0,0,-2);game.movement.move_grounded(game.player,1.0/Engine.physics_ticks_per_second)
	check(game.player.position.is_finite() and game.player.position.z<origin.z-0.6,"native player movement can leave the door after overlapping closure")
	aim(origin+Vector3(0.5,0,4),origin+Vector3(0.5,1.62,0))
	for frame in 12:await physics_frame;await process_frame
	use();await finish_motion()
	check(not game.doors.state.is_open(id),"close-range allowance does not extend the three-metre use range")
	var wall:=StaticBody3D.new();wall.collision_layer=1;wall.collision_mask=0
	var wall_shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(2,2.2,0.2);wall_shape.shape=box;wall.add_child(wall_shape);game.add_child(wall);wall.position=origin+Vector3(0.5,1.1,0.6)
	for feet: Vector3 in [Vector3(0.5,0,1.2),Vector3(0.5,0,0.6)]:
		aim(origin+feet,origin+Vector3(0.5,1.62,0))
		for frame in 12:await physics_frame;await process_frame
		use();await finish_motion()
		check(not game.doors.state.is_open(id) and not game.player_hud.interaction_hint.text.contains("wooden door"),"solid wall still occludes the door, including from inside the wall")
	wall.free()
	await armed_interaction(origin,id)
	await occupied_swing(origin,id)
	# Encode only after interaction assertions; preserve a responsive game clock
	# between use/restore checks. The recorder samples at most 30 rendered FPS.
	for clip:Dictionary in captured_clips:
		for index in clip.frames.size():clip.frames[index].save_jpg(clip.folder.path_join("%03d.jpg"%index),.96)
		FileAccess.open(clip.folder.path_join("times.json"),FileAccess.WRITE).store_string(JSON.stringify(clip.times))
		print("DOOR_CAPTURE ",clip.folder," frames=",clip.frames.size())
	captured_clips.clear()
	await finish()

func armed_interaction(origin:Vector3,id:int)->void:
	var hud:Node=game.player_hud
	var initial:String=game.player_view.selection.active
	check(initial=="lab","fresh player starts in Survivor")
	for view:String in [initial,"original"]:
		check(game.player_view.switch_view(view,false)==OK,"select "+view+" without changing saved preferences")
		for item:int in [9,8]:
			if not hud.equip_item(item):
				hud.inventory.grant(item,1,hud.inventory.get_revision())
				hud.equip_item(item)
			var label:String=view+(" pistol" if item==9 else " rifle")
			aim(origin+Vector3(.5,0,2),origin+Vector3(.5,1.62,0))
			for tick in 8:await physics_frame
			check(game.equipped_tool==item and game.doors.aimed_id(game.world_interaction.hit(game))==id,"aim at door with "+label)
			var ammo:int=game.combat.state.get_rounds(item)
			var revision:int=hud.inventory.get_revision()
			game.fly=true;use();game.fly=false
			hud.set_open(true);use();hud.set_open(false)
			aim(origin+Vector3(.5,0,2),origin+Vector3(.5,1.62,0))
			check(not game.doors.state.is_open(id),"flight and inventory deny E with "+label)
			if view=="lab":check(not game._model_edit_available(),"firearm still denies model editing")
			use()
			if not check(game.doors.state.is_open(id),"E opens with "+label):continue
			await finish_motion()
			aim(origin+Vector3(2,0,-.5),origin+Vector3(0,1.62,-.5))
			use();await finish_motion()
			check(not game.doors.state.is_open(id) and game.equipped_tool==item and game.combat.state.get_rounds(item)==ammo and hud.inventory.get_revision()==revision,"E closes without firing or unequipping "+label)
	check(game.player_view.switch_view(initial,false)==OK,"live return to Survivor")

func solid(at:Vector3,size:Vector3)->StaticBody3D:
	var body:=StaticBody3D.new()
	var collider:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=size;collider.shape=box
	body.add_child(collider);game.add_child(body);body.global_position=at
	return body

func occupied_swing(origin:Vector3,id:int)->void:
	var floor_body:=solid(origin-Vector3.UP*.1,Vector3(6,.2,6))
	var stop:=solid(origin+Vector3(0,1,-.95),Vector3(4,2,.2))
	var jamb:=solid(origin+Vector3(-.2,1,-.4),Vector3(.2,2,1.2))
	aim(origin+Vector3(.5,0,2),origin+Vector3(.5,1.62,0))
	for tick in 6:await physics_frame
	var point:=origin+Vector3(.46,.06,-.48)
	var actor:CharacterBody3D=game.zombies.spawn_at(point)
	if actor==null:print("ADMISSION ",game.zombies.enabled," supported=",game.zombies.supported_point(point)," ready=",game._actor_collision_ready(game.zombies._support_probe_bounds(point,4.0)))
	if not check(actor!=null,"live zombie stands behind the door"):return
	actor.set_behavior(false)
	for tick in 8:await physics_frame
	var start:=actor.global_position
	var body:RID=game.doors.collection.collision_body_for(id)
	var mask:=actor.collision_mask
	var entry:Dictionary=game.doors.for_collection(game.doors.collection)
	var state:RefCounted=entry.state
	game.player_hud.equip(0)
	check(entry.locks.seed(id,180,1703),"reinforce occupied door")
	use()
	for tick in 6:await physics_frame
	check(not state.is_moving(id) and actor.global_position.distance_to(start)<.02,"locked door never pushes the zombie")
	entry.locks.forget(id)
	aim(origin+Vector3(.5,0,2),origin+Vector3(.5,1.62,0))
	use()
	var clearance:=INF
	for tick in 100:
		await physics_frame
		clearance=minf(clearance,leaf_distance(entry,id,actor))
	print("DOOR_PIN ",state.motion_state(id)," offset=",actor.global_position-origin)
	check(state.is_moving(id) and state.is_blocked(id) and actor.global_position.z>origin.z-.63,"a pinned zombie holds the swing without passing through the wall")
	stop.free()
	for tick in 180:
		await physics_frame
		clearance=minf(clearance,leaf_distance(entry,id,actor))
		if not state.is_moving(id):break
	print("DOOR_PUSH offset=",actor.global_position-origin)
	check(state.is_open(id) and not state.is_moving(id) and actor.global_position.distance_to(start)>.25,"opening pushes a live zombie clear after the obstruction leaves")
	print("DOOR_CLEARANCE ",clearance)
	check(clearance>=actor.capsule.shape.radius-.005,"the leaf never sweeps through the zombie capsule")
	check(actor.alive and actor.collision_mask==mask and actor.collision_layer==1<<16 and body.is_valid() and body==entry.collection.collision_body_for(id),"zombie and leaf retain collision")
	jamb.free();floor_body.free()

func leaf_distance(entry:Dictionary,id:int,actor:CharacterBody3D)->float:
	# Unit-scale fixture. Measure the live capsule axis against the moving box.
	var pose:Transform3D=entry.collection.global_transform*game.doors._pose(entry.collection.get_instance(id))
	var center:Vector3=pose.affine_inverse()*actor.capsule.global_position
	var bounds:AABB=entry.definition.bounds
	return center.distance_to(center.clamp(bounds.position,bounds.end))

func finish_motion()->void:
	var capturing:bool="--capture-door-animation" in OS.get_cmdline_user_args() and motion_captures<2 and game.doors.state.moving_count()>0
	var deadline:=Time.get_ticks_msec()+(8000 if capturing else 3000)
	var frames:Array[Image]=[]
	var times:Array[float]=[]
	var ticks:=0
	var folder:=capture_output.path_join("open" if motion_captures==0 else "close")
	if capturing:DirAccess.make_dir_recursive_absolute(folder)
	while game.doors.state.moving_count()>0 and Time.get_ticks_msec()<deadline:
		await physics_frame
		if capturing:
			await RenderingServer.frame_post_draw
			if ticks%2==0:
				frames.append(root.get_texture().get_image());times.append(Time.get_ticks_usec()/1000000.0)
			ticks+=1
	check(game.doors.state.moving_count()==0,"authored door clip completes in the normal world")
	if capturing:
		await RenderingServer.frame_post_draw
		frames.append(root.get_texture().get_image());times.append(Time.get_ticks_usec()/1000000.0)
		captured_clips.append({"folder":folder,"frames":frames,"times":times});motion_captures+=1
