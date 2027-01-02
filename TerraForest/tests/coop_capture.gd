# SPDX-License-Identifier: 0BSD
extends RefCounted
## Shared test observations on the isolated island.
static func character(avatar:Node)->Node3D:
	# Survivor puts its display under the stable visibility anchor. Original
	# uses the display itself as that anchor.
	if not is_instance_valid(avatar) or not avatar.has_method("present_carried"):return null
	return avatar.get("human") as Node3D

static func character_ready(human:Node3D)->bool:
	if not is_instance_valid(human):return false
	if human.has_method("action_presenter"):
		return human.body.uses_current_survivor() and human.body_mesh.mesh!=null and human.action_presenter()!=null
	return not human.find_children("*","Skeleton3D",true,false).is_empty()

static func visible_tool(human:Node3D,item:int)->bool:
	if not is_instance_valid(human) or item not in [1,2] or human.current!=item:return false
	if human.has_method("action_presenter"):
		var held:MeshInstance3D=human.held_visual
		return human.held_item==item and is_instance_valid(held) and held.mesh!=null and held.is_visible_in_tree() and (held.layers&1)!=0
	for mesh:MeshInstance3D in human.meshes:
		var label:=String(mesh.name).to_lower()
		if not mesh.is_visible_in_tree() or not (mesh.layers&1) or not label.begins_with("equipment"):continue
		if (item==1 and label.contains("pickaxe")) or (item==2 and label.contains("axe") and not label.contains("pickaxe")):return true
	return false

static func action_playing(human:Node3D,cue:int)->bool:
	if not is_instance_valid(human) or cue==0:return false
	if human.has_method("action_presenter"):
		var motion=human.action_presenter().motion
		return motion.kind==(motion.Action.POINT if cue<0 else motion.Action.STRIKE)
	return human.action_remaining>0 and human.placement_active==(cue<0)

static func spatial_handle(host:Node, prefix:String, point:=Vector3.INF, tolerance:=.01)->int:
	if host==null or host.audio==null:return 0
	var latest:=0
	for slot in host.audio._channels:
		if not slot.handle or not slot.key.begins_with(prefix) or not slot.node is AudioStreamPlayer3D:continue
		if point.is_finite() and slot.node.global_position.distance_to(point)>tolerance:continue
		latest=maxi(latest,slot.handle)
	return latest

static func mining_handle(host:Node,point:=Vector3.INF)->int:
	if host==null or host.audio==null:return 0
	var latest:=0
	for slot in host.audio._channels:
		if not slot.handle or slot.key!="work/pick":continue
		if point.is_finite() and (not slot.node is AudioStreamPlayer3D or not slot.node.playing or slot.node.global_position.distance_to(point)>.01):continue
		latest=maxi(latest,slot.handle)
	return latest

static func shore_rock(at:Vector3)->int:
	# Natural ground IDs encode the owning 32 m cell. Use the last
	# extended slot of that cell, and reject an occupied fixture slot.
	return 63*63*64+(floori(at.z/32)*63+floori(at.x/32)+1)*960

static func shore_boulder(game:Node,path:String)->Vector3:
	# The saved beach can be bare. Give both processes the same intact
	# resident root. Only the game session can convey a strike or removal.
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path))
	var point:Array=fixture.point
	var probe:=Vector3(point[0],point[1],point[2])+Vector3(0,0,6)
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var backend=game.terrain.backend
	var floor_hit:Dictionary=codec.decode_density_ray(backend.native.execute(codec.density_ray_command(probe+Vector3.UP*18,probe-Vector3.UP*18,512,backend.build_epoch,true)))
	if floor_hit.status!="hit":return Vector3.INF
	var at:Vector3=floor_hit.position+Vector3.UP*.5
	var rocks=game.ground_cover.boulders
	var rock:=shore_rock(at)
	if rocks==null or game.ground_cover.removed.contains(rock):return Vector3.INF
	var key:=Vector2i(floori(at.x/32),floori(at.z/32))
	for row:Dictionary in game.ground_cover.resident.get(key,[]):
		if row.ids.has(rock):return Vector3.INF
	rocks.owner_available(key)
	var rows:Array=rocks.resident.get(key,rocks.empty_rows()).duplicate(true)
	if rows[0].ids.has(rock):return Vector3.INF
	rows[0].ids.append(rock)
	rows[0].transforms.append_array(PackedFloat32Array([7,0,0,at.x,0,7,0,at.y,0,0,7,at.z]))
	if not rocks._replace(key,rows) or game.ground_cover.fractures.stage(rock)!=0:return Vector3.INF
	return at

static func distant_door(game:Node,feet:Vector3)->Dictionary:
	for entry:Dictionary in game.doors.types.values():
		var batch:Node3D=entry.collection
		for id:int in batch.get_ids():
			var bounds:AABB=batch.instance_obstacle_bounds(id)
			var distance:=bounds.get_center().distance_to(feet)
			if distance<80 or distance>200 or not bounds.has_volume():continue
			if entry.state.is_open(id) or entry.state.is_moving(id) or game.doors.lock_for(batch,id)!=null:continue
			print("DISTANT_DOOR ",JSON.stringify({"distance":distance,"id":id,"model":entry.id}))
			return {"model":entry.id,"id":id}
	return {}

class GuestInputWatch extends RefCounted:
	var bridge:RefCounted
	var scene:Node
	var started:=0
	var last_step:=0
	var sequence:=0
	var longest:=0
	var last_frame:=0
	var frame_gap:=0
	var steps:=0
	var unavailable:=0
	func begin(game:Node)->void:
		scene=game
		for provider:Dictionary in game.package_context.packages.entries("replication.source"):
			if provider.value.has_method("local_action_ready"):bridge=provider.value
		started=Time.get_ticks_msec();last_step=started;last_frame=started;sequence=bridge._sequence
		game.get_tree().physics_frame.connect(sample)
	func sample()->void:
		var now:=Time.get_ticks_msec()
		frame_gap=maxi(frame_gap,now-last_frame);last_frame=now
		longest=maxi(longest,now-last_step)
		if not scene._movement_input_available():unavailable+=1
		if bridge._sequence!=sequence:
			steps+=1;sequence=bridge._sequence;last_step=now
	func finish(stage:String)->bool:
		sample()
		scene.get_tree().physics_frame.disconnect(sample)
		print("GUEST_INPUT ",JSON.stringify({"stage":stage,"ms":Time.get_ticks_msec()-started,"longest_ms":longest,"frame_gap_ms":frame_gap,"steps":steps,"blocked_frames":unavailable}))
		return steps>0 and longest<1000 and unavailable==0

class AvatarWatch extends RefCounted:
	# Only for the two-player fixture. Observe the same actor across real
	# edits, including frames between an accepted hit and new collision.
	var source:RefCounted
	var human:Node3D
	var first_view:=0
	var frames:=0
	var missing:=0
	var waiting:=0
	var walking:=false
	var crouching:=false
	var first_gap:Dictionary={}
	var maximum_motion_gap_ms:=0
	var moved:=0.0
	var last_position:=Vector3.INF
	var camera:Camera3D
	var framed:=0
	var culled:=0
	var session_ref:WeakRef
	var next_report:=0
	func begin(session:RefCounted)->void:
		session_ref=weakref(session)
		for row:Dictionary in session._sources.values():
			if not row.source.has_method("presentation_views"):continue
			var views:Dictionary=row.source.presentation_views()
			if views.size()!=1:return
			var avatar:Node=views.values()[0].node.get_parent()
			human=avatar.get("human") as Node3D
			if not is_instance_valid(human):return
			source=row.source;first_view=source._view
			RenderingServer.frame_pre_draw.connect(sample)
			return
	func sample()->void:
		frames+=1
		if source._awaiting_view_sample:waiting+=1
		var gap:int=(Time.get_ticks_usec()-source._last_received_us)/1000 if source._last_received_us>0 else 0
		maximum_motion_gap_ms=maxi(maximum_motion_gap_ms,gap)
		var session:RefCounted=session_ref.get_ref()
		if session!=null and session._world_source!=null and Time.get_ticks_msec()>=next_report and (not session._view_ready or gap>500 or (session._server and not session._world_source.quiesce())):
			next_report=Time.get_ticks_msec()+2000
			var world:RefCounted=session._world_source
			var state:Dictionary=world._world().lakes.water.runtime_state()
			print("EDIT_WAIT ",JSON.stringify({"view":source._view,"ready":session._view_ready,"gap":gap,"jobs":world._jobs.size(),"cursor":world.cursor(),"target":session._world_view_cursor,"install":world._installing.keys(),"settling":state.settling_regions,"batch":state.mesh_batch_active,"urgent":state.urgent_meshes}))
		if is_instance_valid(human) and human.is_visible_in_tree():
			observe_motion()
			if last_position.is_finite():moved=maxf(moved,last_position.distance_to(human.global_position))
			last_position=human.global_position
			var mesh:MeshInstance3D=human.body_mesh
			if camera!=null:
				framed+=1
				var chest:=last_position+Vector3.UP
				var nearby:=RenderingServer.instances_cull_aabb(AABB(chest-Vector3.ONE*.5,Vector3.ONE),camera.get_world_3d().scenario)
				if not camera.current or not camera.is_position_in_frustum(chest) or not (camera.cull_mask&mesh.layers) or not mesh.get_instance_id() in nearby:culled+=1
			if mesh.is_visible_in_tree() and mesh.layers&1 and mesh.mesh!=null:return
		if missing==0:first_gap={"view":source._view,"frame":frames,"waiting":source._awaiting_view_sample,"sample_gap_ms":gap,"last_tick":source._last_tick,"clock":source._clock_tick,"position":str(last_position)}
		missing+=1
	func observe_motion()->void:
		if human.has_method("action_presenter"):
			if human.motion_velocity.length()>.15 and human.body.stride>0.:walking=true
			if human.crouched and human.body.arm_state.x>.5:crouching=true
		else:
			if "Walk" in human.active_clip and human.motion_velocity.length()>.15:walking=true
			if "Crouch" in human.active_clip and human.crouched:crouching=true
	func finish()->bool:
		if not RenderingServer.frame_pre_draw.is_connected(sample):return false
		RenderingServer.frame_pre_draw.disconnect(sample)
		print("TERRAIN_AVATAR ",JSON.stringify({"frames":frames,"framed":framed,"culled":culled,"missing":missing,"first_gap":first_gap,"waiting":waiting,"first_view":first_view,"last_view":source._view,"max_motion_gap_ms":maximum_motion_gap_ms,"max_step":moved}))
		return frames>0 and source._view>first_view and missing==0 and culled==0

static func begin_shot_capture(bus_name:String="TerraForestWeapons")->AudioEffectCapture:
	var bus:=AudioServer.get_bus_index(bus_name)
	var capture:=AudioEffectCapture.new()
	capture.buffer_length=1.0
	if bus>=0:AudioServer.add_bus_effect(bus,capture)
	return capture

static func finish_shot_capture(capture:AudioEffectCapture,bus_name:String="TerraForestWeapons")->float:
	var bus:=AudioServer.get_bus_index(bus_name)
	if bus<0:return 0.0
	for index in AudioServer.get_bus_effect_count(bus):
		if AudioServer.get_bus_effect(bus,index)==capture:
			AudioServer.remove_bus_effect(bus,index)
			break
	var peak:=0.0
	for sample:Vector2 in capture.get_buffer(capture.get_frames_available()):
		peak=maxf(peak,maxf(absf(sample.x),absf(sample.y)))
	return peak

static func mark_picture(game:Node,hole:MeshInstance3D,path:String)->bool:
	var capture:=await collateral_capture(game,hole.global_position)
	var camera:Camera3D=capture.camera
	var normal:=hole.global_basis.z.normalized()
	camera.global_position=hole.global_position+normal*.38
	camera.look_at(hole.global_position,Vector3.FORWARD if absf(normal.y)>.99 else Vector3.UP)
	for frame in 4:await RenderingServer.frame_post_draw
	var image:Image=game.get_viewport().get_texture().get_image()
	var crop:=image.get_region(Rect2i(image.get_size()/2-Vector2i(128,128),Vector2i(256,256)))
	var jpg:=crop.save_jpg_to_buffer(.94)
	restore_collateral_capture(capture)
	if jpg.is_empty() or jpg.size()>65536:return false
	var file:=FileAccess.open(path,FileAccess.WRITE)
	return file!=null and file.store_buffer(jpg)

static func collateral_capture(world:Node,point:Vector3)->Dictionary:
	# Observe actual rendered geometry; no substitute meshes or image edits.
	world.player_view.entry.finish()
	var prior:Camera3D=world.get_viewport().get_camera_3d();var camera:=Camera3D.new()
	camera.cull_mask=(prior.cull_mask if is_instance_valid(prior) else camera.cull_mask)&~(1<<19)
	world.add_child(camera);camera.global_position=point+Vector3(8,12,8);camera.look_at(point-Vector3.UP)
	camera.make_current()
	var hold:Callable=camera.make_current;RenderingServer.frame_pre_draw.connect(hold)
	for frame in 30:await world.get_tree().process_frame
	await RenderingServer.frame_pre_draw;camera.make_current();await RenderingServer.frame_post_draw
	return {"camera":camera,"prior":prior,"hold":hold}

static func restore_collateral_capture(capture:Dictionary)->void:
	if capture.is_empty():return
	if capture.has("hold") and RenderingServer.frame_pre_draw.is_connected(capture.hold):RenderingServer.frame_pre_draw.disconnect(capture.hold)
	if is_instance_valid(capture.prior):capture.prior.make_current()
	if is_instance_valid(capture.camera):capture.camera.queue_free()


static func target_visible(world:Node,point:Vector3)->bool:
	var camera:Camera3D=world.get_viewport().get_camera_3d()
	if camera==null or camera.is_position_behind(point):return false
	var size:Vector2=world.get_viewport().get_visible_rect().size
	return Rect2(size*.05,size*.9).has_point(camera.unproject_position(point))
