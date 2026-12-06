# SPDX-License-Identifier: 0BSD
extends "res://tests/water_player_world.gd"
const FieldCodec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
var source_control := false
var _container_history:RefCounted
var _gather_history:RefCounted
var _gather_host_inventory:=PackedByteArray()
var _gather_progression:RefCounted
var _gather_profiles:RefCounted
var _gather_diagnostics:Dictionary={}
var _gather_diagnostic_direction:=Vector3.INF
var _gather_diagnostic_us:=0
var _remote_tools:Dictionary={}
var _remote_swing_seen:=false
var _remote_place_seen:=false
var _remote_picture:=""
var _remote_capture_started:=false
var _remote_capture_done:=false
var _motion_observed_at:=0
var _primary_principal:=0
func check(ok: bool,label: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ",label)
func _initialize() -> void: call_deferred("run")
func run() -> void:
	var config_path := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--coop-fixture-config="): config_path = argument.trim_prefix("--coop-fixture-config=")
	if config_path.is_empty() or FileAccess.get_file_as_bytes(config_path).size() > 4096: quit(2); return
	var config: Variant = JSON.parse_string(FileAccess.get_file_as_string(config_path))
	if not config is Dictionary or not config.get("slot","").is_valid_identifier(): quit(2); return
	var owned: String = config.owned
	if config.get("dedicated",false):await run_dedicated(config);return
	source_control = config.get("source_control",false)
	ProjectSettings.set_setting("terraforest/session_arguments",PackedStringArray(["--world-slot="+config.slot,"--gameplay-construction","--ground-cover","--actors"]))
	# Keep normal gameplay, input and host pickup physics. Isolation is storage
	# ownership, never the existing offscreen flag that suppresses those paths.
	check(not ProjectSettings.get_setting("terraforest/offscreen_session",false),"normal gameplay is enabled for the rendered owned fixture")
	game = load("res://demo/world.tscn").instantiate()
	game.terrain.storage_directory = owned.path_join("worlds")
	game.terrain.storage_cache_path = owned.path_join("derived")
	game.terrain.backend.storage_base_path = config.source
	game.terrain.backend.storage_base_identity = String(config.identity).hex_decode()
	if source_control:
		game.temporary_world = true; game.terrain.backend.generation_view = true
		game.terrain.backend.generation_identity = String(config.identity).hex_decode()
		game.terrain.backend.storage_base_path = ""; game.terrain.backend.storage_base_identity = PackedByteArray()
		game.terrain.storage_directory = String(config.source).get_base_dir()
	game.terrain.backend.disk_cache.byte_limit = 8*1024*1024
	game.package_install_root = owned.path_join("addons"); game.package_staging_root = owned.path_join("package_work")
	game.object_mod_config = owned.path_join("mods.cfg"); game.record_interaction = false
	root.add_child(game); current_scene = game
	var deadline := Time.get_ticks_msec()+105000
	var capture_gate := false
	while is_instance_valid(game) and (not game.startup_complete or game.loading_active) and Time.get_ticks_msec() < deadline:
		if not source_control and not capture_gate and is_instance_valid(game.arrival_photograph):
			# Let the existing arrival owner capture normally, after queued entry
			# UI destruction has crossed a frame boundary. Do not remove its image
			# readback or replace normal gameplay with the offscreen path.
			var host: WeakRef = weakref(game)
			game.arrival_photograph.presentation_ready = func() -> bool:
				var world: Node = host.get_ref()
				return world != null and world._arrival_photograph_ready() and world.get_meta("coop_entry_settled",false)
			capture_gate = true
		await process_frame
	var loaded: bool = is_instance_valid(game) and game.startup_complete and not game.loading_active and game.terrain.world_ready and game.terrain.snapshot_restore_ok
	check(loaded,"existing protected island reaches normal rendered terrain/collision readiness through owned native overlay")
	if loaded:
		game.player_view.entry.finish(); game.app_focused = true
		check((game.terrain.backend.readonly_snapshot and game.temporary_world) if source_control else (not game.terrain.backend.readonly_snapshot and not game.temporary_world),"fixture uses explicit read-only source control" if source_control else "fixture owns a real writable save without changing source files")
		check(game.construction_inventory.gameplay and not game.session_menu.developer,"fixture uses ordinary paid gameplay controls rather than development authoring")
		check(game.terrain.backend.world_seed == 1703 and game.terrain.backend.native.residency_stats().active,"actual saved seed and native paged terrain are restored")
		check(game.arrival_photograph.directory == game.terrain.storage_directory,"arrival image and visit metadata use the owned world directory")
		for i in range(12): await process_frame
		game.set_meta("coop_entry_settled",true)
		if not source_control:
			var photo_deadline := Time.get_ticks_msec()+5000
			while not game.arrival_photograph.captured and Time.get_ticks_msec()<photo_deadline: await process_frame
			check(game.arrival_photograph.captured and not game.arrival_photograph.capturing,"normal owned arrival readback finishes before travel or another capture")
		if config.get("shoreline",false): await shoreline_roundtrip()
		if config.get("public_source",false): await public_source_proof()
		if config.get("production_host",false): await production_host(config)
		await RenderingServer.frame_post_draw
		var picture: Image = root.get_texture().get_image()
		if picture.get_width() > 1280: picture.resize(1280,roundi(picture.get_height()*1280.0/picture.get_width()),Image.INTERPOLATE_LANCZOS)
		var bytes := picture.save_jpg_to_buffer(0.65)
		if bytes.size() > 192*1024: bytes = picture.save_jpg_to_buffer(0.4)
		check(bytes.size() > 0 and bytes.size() <= 192*1024,"rendered baseline capture stays within its declared image bound")
		if bytes.size() <= 192*1024:
			var file := FileAccess.open(String(config.picture),FileAccess.WRITE); file.store_buffer(bytes); file.close()
		var facts := {"loaded":true,"seed":game.terrain.backend.world_seed,"generator":game.terrain.backend.world_generator,"source_copy":false,"offscreen_gameplay":false,"writable":not source_control,"source_control":source_control,"root_exists_before_shutdown":FileAccess.file_exists(game.terrain.backend.save_path),"cache_limit":game.terrain.backend.disk_cache.byte_limit,"player_position":str(game.player.position),"terrain":game.terrain.backend.native.residency_stats()}
		FileAccess.open(String(config.facts),FileAccess.WRITE).store_string(JSON.stringify(facts))
	if is_instance_valid(game):
		game.shutdown_requested = true; game._cancel_edit_input(); game._clear_motion(); game._close_journal()
		check(await game.terrain.shutdown_after_edits(),"normal owned fixture drains accepted work and performs real shutdown save")
		game.queue_free(); await process_frame; await process_frame
	print("COOP_FIXTURE failures=",failures)
	quit(0 if failures == 0 else 1)

func run_dedicated(config:Dictionary)->void:
	game=preload("res://addons/world_runtime/game_authority.gd").new();root.add_child(game)
	game.terrain.storage_directory=String(config.owned).path_join("worlds")
	game.terrain.backend.storage_base_path=config.source;game.terrain.backend.storage_base_identity=String(config.identity).hex_decode()
	game.package_install_root=String(config.owned).path_join("addons");game.package_staging_root=String(config.owned).path_join("package_work");game.object_mod_config=String(config.owned).path_join("mods.cfg")
	check(await game.open(config.slot,PackedByteArray(),false,String(config.owned).path_join("derived")),"actual dedicated authority opens only the admitted writable overlay over the protected island")
	var deadline:=Time.get_ticks_msec()+105000
	while not game.startup_complete and game.error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(game.startup_complete and game.terrain.world_ready and not game.temporary_world,"dedicated native terrain/model/forest owners reach writable gameplay readiness")
	check(root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty() and root.find_children("*","CharacterBody3D",true,false).is_empty(),"dedicated startup has no camera, HUD or phantom server player")
	if game.startup_complete:await production_host(config)
	game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"actual dedicated shutdown drains accepted native work and completes the owned compound save")
	game.close();game.queue_free();await process_frame;await process_frame
	print("COOP_DEDICATED failures=",failures);quit(0 if failures==0 else 1)

func public_source_proof() -> void:
	var saved: Dictionary={"received":false,"ok":false}
	var listener:=func(ok: bool): saved.received=true;saved.ok=ok
	game.terrain.save_completed.connect(listener);game.terrain.save_world()
	var deadline:=Time.get_ticks_msec()+30000
	while not saved.received and Time.get_ticks_msec()<deadline: await process_frame
	game.terrain.save_completed.disconnect(listener)
	check(saved.received and saved.ok,"full island source starts from an ordinary completed compound save")
	if not saved.ok: return
	var policy: RefCounted=game.package_context.saves.public_projection()
	var lineage: PackedByteArray=game.persistence.location_baselines.world_identity()
	if lineage.size()!=32: lineage=("legacy-checkpoint-v1:"+game.terrain.backend.snapshot_codec.checkpoint_identity().hex_encode()).sha256_buffer()
	var prepared: Dictionary={"received":false,"source":null,"reason":""}
	var ready_listener:=func(token: int,source: RefCounted,reason: String):
		if token==71: prepared.received=true;prepared.source=source;prepared.reason=reason
	game.terrain.public_source_ready.connect(ready_listener)
	check(game.terrain.prepare_public_source(policy,lineage,1,0,Vector3i(0,0,12),Vector3i(7,4,19),71),"normal facade queues the full-island source with the actual registered disclosure policy")
	deadline=Time.get_ticks_msec()+30000
	while not prepared.received and Time.get_ticks_msec()<deadline: await process_frame
	game.terrain.public_source_ready.disconnect(ready_listener)
	check(prepared.received and prepared.source!=null,"full-island public source returns through the existing scene result pump")
	if prepared.source==null: print("PUBLIC_ISLAND_REFUSED ",prepared.reason); return
	var source: RefCounted=prepared.source
	var manifest: Dictionary=source.native.inspect_manifest(source.native.source_manifest())
	check(manifest.get("ok",false) and manifest.count>1000 and manifest.bytes<=64*1024*1024,"full island native products fit the frozen record and64MiB cache profile")
	var raw: RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var public_root: Dictionary=raw.decode(source.native.read_source_record(manifest.root_digest))
	check(public_root.get("ok",false) and public_root.sections.has("terrain") and public_root.sections.has("structures") and public_root.sections.has("volumetric_water"),"real public root preserves actual terrain, structures and water references")
	check(not public_root.sections.has("player_loadout") and not public_root.sections.has("player_pose") and not public_root.sections.has("pending_rewards"),"actual registered private player state is excluded from the full-island root")
	var pinned:Dictionary=raw.decode(source._archive.read(game.terrain.backend.save_path))
	var declared:Dictionary=policy.select(pinned.sections)
	var published:Dictionary=public_root.sections.duplicate();published.erase("terrain")
	check(declared.ok and declared.sections==published,"every actual declared world owner is discovered without a duplicate public-section list")
	print("PUBLIC_ISLAND_SOURCE count=",manifest.count," bytes=",manifest.bytes," critical=",manifest.critical_bytes," public_sections=",public_root.sections.size())
	source.close()
	check(source.native==null,"full-island source releases its checkpoint pins before normal shutdown")

func production_host(config:Dictionary)->void:
	_remote_picture=String(config.picture).get_basename()+".remote.jpg"
	if config.get("profile_restart",false):
		var pack=preload("res://tests/coop_building_pack.gd")
		var exported:Dictionary=await pack.prepare(game,config.owned)
		check(exported.ok,"original bounded building addon exports through the actual native M03 serializer")
		if not exported.ok:print("COOP_BUILDING_EXPORT_REFUSED ",exported.get("reason",""));return
		var installed:Dictionary=await pack.install(game,exported.archive)
		check(installed.ok and game.package_context.packages.is_active(pack.PACKAGE),"host installs and activates the exported building through the ordinary addon lifecycle")
		if not installed.ok:print("COOP_BUILDING_INSTALL_REFUSED ",installed.get("reason",""));return
	if config.get("resume_profile",false):profile_checkpoint(config,true)
	if config.get("profile_restart",false) and not config.get("dedicated",false):game.player_hud.equip_item(1)
	var replay_point:=Vector3.INF
	if config.get("live_replay",false):
		replay_point=await prepare_replay_shore()
		if not replay_point.is_finite():return
	await public_source_proof()
	var session:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("game.session"):session=provider.value
	check(session!=null,"normal host scene discovers the installed game session addon")
	if session==null:return
	session.peer_refused.connect(func(_peer:int,reason:String):print("PRODUCTION_HOST_REFUSED ",reason.left(256)))
	session.connection_failed.connect(func(reason:String):print("PRODUCTION_HOST_ABORT ",reason.left(256)))
	game.terrain.public_source_ready.connect(func(_token:int,source:RefCounted,reason:String):
		if source==null:print("PRODUCTION_SOURCE_REFUSED ",reason.left(256)))
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var number:=probe.get_local_port();probe.close()
	var result:Dictionary=session.host_world(root,number,3)
	check(result.ok,"normal existing island starts the production public-world host")
	if not result.ok:print("PRODUCTION_HOST_REFUSED ",result.reason);return
	if config.get("cancel_preparing",false):
		var location_deadline:=Time.get_ticks_msec()+30000
		while not game.model_paging.hold_location() and Time.get_ticks_msec()<location_deadline:await process_frame
		check(game.model_paging.operation=="location" and game.structures.drain_model_paging(),"real location owner drains paging before checkpoint-preparation cancellation")
	var invite:Dictionary=session.grant_player()
	config["primary_principal"]=invite.get("principal",0)
	_primary_principal=int(config.primary_principal)
	check(invite.ok,"host reserves a remote player without spawning its body")
	if not invite.ok:session.stop();return
	var control:=PacketPeerUDP.new();control.bind(0,"127.0.0.1");control.set_dest_address("127.0.0.1",int(config.control_port))
	# Ephemeral loopback test orchestration. Never print or retain the invitation.
	var invitation:={"kind":"host_ready","port":number,"token":invite.token,"control":control.get_local_port()}
	if config.get("dedicated_pair",false):
		var second:Dictionary=session.grant_player()
		check(second.ok and second.principal!=invite.principal,"dedicated authority independently reserves two real remote players")
		if not second.ok:session.stop();return
		invitation["observer_token"]=second.token
	control.put_packet(JSON.stringify(invitation).to_utf8_buffer());invitation.clear()
	var deadline:=Time.get_ticks_msec()+300000;var done:=false
	var replay_phase:=0
	var container_ready:=false
	var pair_seen:=false
	var next_join_diagnostic:=Time.get_ticks_msec()+10000
	while not done and Time.get_ticks_msec()<deadline:
		if Time.get_ticks_msec()>=next_join_diagnostic:
			next_join_diagnostic=Time.get_ticks_msec()+10000
			var peers:Array=[]
			for peer:int in session._peers:
				var status:Dictionary=session._peers[peer]
				if status.state=="active":continue
				var state:={"peer":peer,"phase":status.state,"remaining_ms":status.expires-Time.get_ticks_msec()}
				if session._world_joins.has(peer) and session._world_joins[peer].get("flow")!=null:
					var flow:Dictionary=session._world_joins[peer].flow.status()
					for key:String in ["sent_bytes","received_bytes","completed","configured","error"]:state[key]=flow.get(key)
				peers.append(state)
			if not peers.is_empty():print("HOST_JOIN_FENCE ",JSON.stringify({"time_ms":Time.get_ticks_msec(),"view":session.view,"tick":session._tick,"peers":peers,"transport":session._adapter().session_stats()}))
		while control.get_available_packet_count()>0:
			var reply:Variant=JSON.parse_string(control.get_packet().get_string_from_utf8())
			if reply is Dictionary and reply.get("kind","")=="finish":done=true
		if config.get("profile_restart",false) and not container_ready:
			container_ready=await prepare_shared_container(session,config)
		if container_ready:_diagnose_gather()
		if config.get("dedicated_pair",false) and not pair_seen and FileAccess.file_exists(String(config.replay_oracle)+".observer_ready") and FileAccess.file_exists(String(config.replay_oracle)+".writer_ready"):
			pair_seen=true
			check(root.find_children("*","CharacterBody3D",true,false).size()==2 and _gather_profiles!=null and _gather_profiles.native_owner().statistics().active==2,"dedicated authority owns exactly two admitted remote physics players and private profile bindings")
		if replay_point.is_finite() and replay_phase==0:
			for peer:int in session._world_joins:
				var flow:Node=session._world_joins[peer].flow
				if flow!=null and session._peers[peer].state=="world_bootstrap" and flow.status().get("sent_bytes",0)>0:
					check(session._peers[peer].state!="active","actual shoreline edit begins during download before remote actor admission")
					await publish_replay_oracle(config,session,replay_point,1)
					replay_phase=1;break
		elif replay_point.is_finite() and replay_phase==1 and FileAccess.file_exists(String(config.replay_oracle)+".ack1"):
			await publish_replay_oracle(config,session,replay_point+Vector3(3,0,0),2)
			replay_phase=2
		await process_frame
	check(done,"client process completes production join validation within its declared watchdog")
	if config.get("dedicated_pair",false):check(pair_seen,"dedicated two-player admission assertion executes after both actual private baselines and before shutdown")
	if config.get("cancel_preparing",false):
		var cancel_deadline:=Time.get_ticks_msec()+5000
		while (not session._world_joins.is_empty() or session._leases.has(invite.principal)) and Time.get_ticks_msec()<cancel_deadline:await process_frame
		check(session._world_joins.is_empty() and not session._leases.has(invite.principal),"authenticated cancellation drains checkpoint work and releases the never-admitted player slot")
		check(game.model_paging.operation=="location" and game.model_paging._snapshot_requests.is_empty(),"cancelled join preserves the real independent location owner")
		game.model_paging.release_location()
		while game.model_paging.operation!="" and Time.get_ticks_msec()<cancel_deadline:await process_frame
		check(game.model_paging.operation=="","ordinary model paging resumes after the actual location owner releases it")
	if replay_point.is_finite():check(replay_phase==2 and FileAccess.file_exists(String(config.replay_oracle)+".ack2"),"both actual download catch-up and live replay complete before shutdown")
	if config.get("profile_restart",false) and not config.get("resume_profile",false) and not config.get("dedicated",false):
		check(_remote_tools.has(1) and _remote_tools.has(2),"listen host sees actual remote pickaxe and hatchet meshes selected through normal controls")
		check(_remote_swing_seen and _remote_place_seen,"listen host presents remote accepted gathering and paid-building action cues on the actual native player view")
		check(_remote_capture_done,"bounded diagnostic image captures the actual admitted remote held-tool view")
	if config.get("dedicated",false):
		check(session.principal==0 and root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty(),"actual networked gather/build never creates a local server player, camera or HUD")
	control.close();check(session.stop(),"host stops the shared session before normal owned shutdown")
	if config.get("profile_restart",false):profile_checkpoint(config,false)
	if replay_point.is_finite() and replay_phase==2:
		var prior:Dictionary=replay_oracle(replay_point+Vector3(3,0,0),0)
		var saved:={"done":false,"ok":false}
		var listener:=func(ok:bool):saved.done=true;saved.ok=ok
		game.terrain.save_completed.connect(listener);game.terrain.save_world()
		deadline=Time.get_ticks_msec()+30000
		while not saved.done and Time.get_ticks_msec()<deadline:await process_frame
		game.terrain.save_completed.disconnect(listener)
		check(saved.done and saved.ok,"replayed host shoreline completes its actual compound save")
		if saved.ok:
			game.terrain.reload_world();await process_frame;await process_frame
			check(await ready("replay_owned_reload"),"replayed host shoreline reloads through ordinary geometry and water publication")
			var restored:Dictionary=replay_oracle(replay_point+Vector3(3,0,0),0)
			check(restored.field==prior.field and restored.cubes==prior.cubes and restored.water==prior.water,"actual host save/reload preserves exact replayed terrain and edited water records")
			check(restored.trees==prior.trees and restored.ground==prior.ground,"actual compound save/reload retains exact terrain-caused tree and ground exclusions")

func _diagnose_gather()->void:
	if _gather_profiles==null:return
	var context_type=preload("res://addons/player_runtime/world_action_context.gd")
	for row:Dictionary in _gather_profiles._connections.values():
		if _primary_principal>0 and row.principal!=_primary_principal:continue
		var state:Dictionary=_gather_profiles.actor_context(row.profile)
		if not state.get("ok",false):continue
		if Time.get_ticks_msec()-_motion_observed_at>=1000:
			_motion_observed_at=Time.get_ticks_msec()
			var pawn:CharacterBody3D=state.body;var position:Vector3=pawn.global_position
			var ahead:Vector3=position-pawn.global_basis.z*.6
			var bounds:=AABB(position-Vector3(.45,.1,.45),Vector3(.9,2.1,.9));var next_bounds:=AABB(ahead-Vector3(.45,.1,.45),Vector3(.9,2.1,.9))
			var wet:float=game.lakes.depth_at(position);var next_wet:float=game.lakes.depth_at(ahead)
			var collisions:Array=[]
			for index in mini(3,pawn.get_slide_collision_count()):
				var collision:KinematicCollision3D=pawn.get_slide_collision(index);var collider:Object=collision.get_collider()
				collisions.append({"node":str(collider.get_path()) if collider is Node else collider.get_class() if is_instance_valid(collider) else "retired","normal":str(collision.get_normal()),"vehicle":game.world_vehicle.hit_identity(collider,collision.get_collider_rid())})
			var owners:={"startup":game.startup_complete,"terrain":game.terrain.is_collision_region_ready(bounds),"structures":game.structures.is_collision_region_ready(bounds),"forest":game.vegetation.is_collision_region_ready(bounds),"ground":game.ground_cover.rock_collision.is_collision_region_ready(bounds),"pending":game.terrain.pending_edit,"stage":game.stage if game.get_script().resource_path.ends_with("game_authority.gd") else "scene"}
			var collision_ready:Callable=game.collision_ready if game.has_method("collision_ready") else game._actor_collision_ready
			print("AUTHORITY_MOTION_OBSERVATION ",JSON.stringify({"position":str(position),"velocity":str(pawn.velocity),"current_ready":collision_ready.call(bounds),"ahead_ready":collision_ready.call(next_bounds),"owners":owners,"water_known":is_finite(wet),"ahead_water_known":is_finite(next_wet),"collisions":collisions}))
		var presentation:RefCounted=_gather_profiles.presentation()
		if presentation!=null and presentation._visuals.has(state.entity):
			var visual:Dictionary=presentation._visuals[state.entity];var carried:Node3D=visual.root.get_ref();var mesh:MeshInstance3D=visual.mesh.get_ref()
			var held:Dictionary=presentation.native_owner.get_value(state.entity*2);var cue:Dictionary=presentation.native_owner.get_value(state.entity*2+1)
			if carried!=null and mesh!=null and mesh.visible and held.get("ok",false):
				_remote_tools[int(held.value)]=true
				if cue.get("ok",false) and absf(carried.rotation.x)>.1:
					if cue.value>0:
						_remote_swing_seen=true
						if not _remote_capture_started:_remote_capture_started=true;_capture_remote_view.call_deferred(state.body)
					elif cue.value<0:_remote_place_seen=true
		var contact:Dictionary=_gather_profiles._strikes.get(row.profile,{})
		var contact_key:=str(row.profile)+":"+str(contact.get("contact",0))
		var contacted:bool=contact.get("contacted",false) and not _gather_diagnostics.has(contact_key)
		var moved_aim:bool=state.direction.distance_squared_to(_gather_diagnostic_direction)>.0001 and Time.get_ticks_usec()-_gather_diagnostic_us>500000
		if not contacted and not moved_aim:continue
		if contacted:_gather_diagnostics[contact_key]=true
		_gather_diagnostic_direction=state.direction;_gather_diagnostic_us=Time.get_ticks_usec()
		var context:RefCounted=context_type.from_actor(state,int(contact.get("context",null).active_slot) if contact.get("context")!=null else 0)
		var target:Dictionary=game.world_attack.target(context)
		var cover:Dictionary=game.ground_interaction.pickup_probe(state.origin,state.origin+state.direction*3.5)
		print("GATHER_AUTHORITY_OBSERVATION ",JSON.stringify({"contacted":contacted,"input_ready":state.input_ready,"view":state.view,"origin":str(state.origin),"direction":str(state.direction),"target_kind":target.get("kind","miss"),"target_id":target.get("id",0),"ground_id":cover.get("hit",{}).get("id",0),"ground_reason":cover.get("reason",""),"last_result":_gather_profiles.last_gather_result,"stroke_samples":game.stroke_buffer.samples.size(),"preparing":game.preparing_stroke.size(),"stroke_reason":game.last_stroke_rejection,"terrain_pending":game.terrain.pending_edit,"terrain_outcome":game.terrain.last_edit_outcome.get("status","")}))

func _capture_remote_view(body:Node3D)->void:
	if not is_instance_valid(body):return
	var previous:Camera3D=root.get_camera_3d();var camera:=Camera3D.new();camera.cull_mask&=~(1<<19);game.add_child(camera)
	camera.global_position=body.global_position+Vector3(2.6,1.9,2.6);camera.look_at(body.global_position+Vector3.UP)
	camera.make_current();await RenderingServer.frame_post_draw
	var image:Image=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	var bytes:=image.save_jpg_to_buffer(.55)
	if bytes.size()<=192*1024:
		var file:=FileAccess.open(_remote_picture,FileAccess.WRITE)
		if file!=null:file.store_buffer(bytes);file.close();_remote_capture_done=true
	if is_instance_valid(previous):previous.make_current()
	camera.queue_free()

func prepare_shared_container(session:RefCounted,config:Dictionary)->bool:
	var actor:Dictionary={}
	var principal:=0
	for participant:Dictionary in session.roster():
		if participant.state!="active" or participant.principal==session.principal:continue
		if config.get("dedicated_pair",false) and participant.principal!=config.primary_principal:continue
		for provider:Dictionary in game.package_context.packages.entries("replication.source"):
			if provider.value.has_method("authoritative_actor"):actor=provider.value.authoritative_actor(participant.principal)
		if actor.get("ok",false):principal=participant.principal;break
	if not actor.get("ok",false):return false
	var profile:Dictionary={}
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):
		_gather_profiles=provider.value;profile=provider.value.owners(principal)
	if not profile.get("ok",false):return false
	_gather_progression=profile.progression;_gather_host_inventory=game.package_context.state_owner("player_loadout").capture_storage_snapshot()
	var collection:Node3D=game.storage.collection
	if config.get("resume_profile",false):
		var prior:Variant=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".container"))
		if not prior is Dictionary:return false
		var restored:PackedFloat32Array=collection.get_instance(int(prior.identity))
		check(restored.size()==12 and game.storage.store.snapshot(int(prior.identity)).slots[0].item==102 and game.storage.store.snapshot(int(prior.identity)).slots[0].count==5,"fresh host restores the actual shared chest placement and exact saved contents")
		check(profile.progression.capture_storage_snapshot().hex_encode().sha256_text()==prior.progression,"fresh authority restores the remote profile's exact earned XP and allocated native skill ranks")
		check(prior.has("tree_id") and game.ecosystem.harvest_state.contains(int(prior.tree_id)),"fresh authority restores the real tree exclusion earned by remote hatchet input")
		return true
	check(profile.progression.award(800,profile.progression.snapshot().revision).ok and profile.progression.spend(1,profile.progression.snapshot().revision).ok,"owned integration fixture changes only the remote profile's actual native XP and skill rank before private projection")
	var forward:Vector3=-actor.body.global_basis.z;forward.y=0;forward=forward.normalized()
	var point:Vector3=actor.body.global_position+forward*1.8
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*3,3,[actor.body.get_rid()]))
	if hit.is_empty():return false
	point.y=hit.position.y
	_container_history=ClassDB.instantiate("NativeStaticHistory")
	if not _container_history.configure([collection],1048576,64):return false
	var pose:=PackedFloat32Array([1,0,0,point.x,0,1,0,point.y,0,0,1,point.z])
	var identity:int=_container_history.insert(collection,pose,AABB())
	check(identity>0 and game.storage.store.seed_contents(identity,PackedInt64Array([102,5])) and collection.set_removal_protected(identity,true),"owned fixture creates one actual grounded chest with native contents without changing the source island")
	if identity<=0:return false
	game.terrain.changed_since_save=true
	var bounds:AABB=collection.survey_prototype_bounds()
	var target:Vector3=point+bounds.get_center()
	var resource_asset:="resources/iron_outcrop/v1";var resource:Node3D=game.structures.model(resource_asset)
	var resource_point:Vector3=actor.body.global_position+forward*1.6+actor.body.global_basis.x*1.3
	var floor_hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(resource_point+Vector3.UP*2,resource_point-Vector3.UP*3,3,[actor.body.get_rid()]))
	if floor_hit.is_empty() or resource==null:return false
	resource_point.y=floor_hit.position.y+.25
	_gather_history=ClassDB.instantiate("NativeStaticHistory")
	if not _gather_history.configure([resource],1048576,64):return false
	var resource_id:int=_gather_history.insert(resource,PackedFloat32Array([1,0,0,resource_point.x,0,1,0,resource_point.y,0,0,1,resource_point.z]),AABB())
	check(resource_id>0,"owned fixture creates one real mineral placement for normal networked pickaxe input")
	if resource_id<=0:return false
	var resource_target:Vector3=resource_point+resource.survey_prototype_bounds().get_center()
	# Select an existing natural trunk with clear eye/knee rays. The client must
	# walk and harvest normally; no tree is inserted or replaced by this fixture.
	for frame in 2:await physics_frame
	var tree_id:=0;var tree_point:=Vector3.ZERO;var nearest:=48.0*48.0
	var tree_ids:=PackedInt64Array()
	for owner:Dictionary in game.ecosystem._samples.values():tree_ids.append_array(owner.active)
	for id:int in tree_ids:
		if id<1 or id>32*32*game.ecosystem.GRID*game.ecosystem.GRID or game.ecosystem.harvest_state.contains(id):continue
		var tree_pose:PackedFloat32Array=game.vegetation.trunk_collision.get_instance(id)
		if tree_pose.size()!=12:continue
		var candidate:=Vector3(tree_pose[3],tree_pose[7],tree_pose[11])
		var distance:float=actor.body.global_position.distance_squared_to(candidate)
		if distance>=nearest or absf(candidate.y-actor.body.global_position.y)>2:continue
		var visible:=true
		for height:float in [.45,1.2]:
			var obstruction:Dictionary=game.structures.blocks.raycast_scene(actor.body.global_position+Vector3.UP*height,candidate+Vector3.UP*height,7,[actor.body.get_rid()])
			if obstruction.is_empty() or obstruction.collider!=game.vegetation.trunk_collision or game.vegetation.trunk_collision.placement_for_body(obstruction.rid)!=id:visible=false;break
		if visible:tree_id=id;tree_point=candidate;nearest=distance
	check(tree_id>0,"existing saved island supplies a visible natural trunk for actual walking and hatchet controls")
	var file:=FileAccess.open(String(config.replay_oracle)+".container",FileAccess.WRITE)
	if file==null:return false
	# Targeting fixture only. Models and contents must arrive through actual
	# world replay and private native state; this file never supplies those bytes.
	file.store_string(JSON.stringify({"identity":identity,"target":[target.x,target.y,target.z],"progression":profile.progression.capture_storage_snapshot().hex_encode().sha256_text(),"resource_asset":resource_asset,"resource_id":resource_id,"resource_target":[resource_target.x,resource_target.y,resource_target.z],"tree_id":tree_id,"tree_target":[tree_point.x,tree_point.y,tree_point.z]}));file.close();return true

func profile_checkpoint(config:Dictionary,restore:bool)->void:
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var owner:RefCounted=profiles.native_owner() if profiles!=null else null
	var expected_profiles:int=2 if config.get("dedicated_pair",false) else 1 if config.get("dedicated",false) else 2
	check(owner!=null and owner.statistics().profiles==expected_profiles and owner.statistics().active==0,"saved dedicated checkpoint contains exactly the admitted remote profiles and no phantom local host profile" if config.get("dedicated",false) else "saved profile checkpoint contains exactly host and remote with no live connection bindings")
	if owner==null:return
	var gathering_path:String=String(config.replay_oracle)+".gathering"
	if FileAccess.file_exists(gathering_path):
		var observation:Variant=JSON.parse_string(FileAccess.get_file_as_string(gathering_path))
		if observation is Dictionary:
			var origin:=Vector3i(observation.origin[0],observation.origin[1],observation.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state()
			var field:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
			check(game.ground_cover.removed.contains(int(observation.ground_id)) and field.hex_encode().sha256_text()==observation.field,"fresh authority restores exact remotely collected cover and mined terrain" if restore else "authority owns the exact natural cover and terrain change observed by the initiating client")
	var building_path:String=String(config.replay_oracle)+".building"
	if FileAccess.file_exists(building_path):
		var building:Variant=JSON.parse_string(FileAccess.get_file_as_string(building_path))
		if building is Dictionary:
			var cell:=Vector3i(building.cell[0],building.cell[1],building.cell[2])
			check(game.structures.blocks.get_cell(cell)==building.word,"fresh authority restores the exact earned-material paid block" if restore else "authority owns the exact paid native block observed by its initiating player")
	if not restore and _gather_progression==null:return # Failed admission has no remote fixture/oracle to inspect.
	var variant_path:String=String(config.replay_oracle)+".variant"
	if FileAccess.file_exists(variant_path):
		var variant:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(variant_path))
		var bounds:=AABB(Vector3(variant.position[0],variant.position[1],variant.position[2]),Vector3(variant.size[0],variant.size[1],variant.size[2]))
		check(preload("res://tests/coop_building_pack.gd").observe(game,bounds)==variant.native,"fresh authority restores exact paid addon blocks and stable model IDs/transforms" if restore else "authority owns the exact complete paid addon building observed by its initiating player")
	var actual:Dictionary={"profiles":owner.capture_storage_snapshot().hex_encode().sha256_text(),"host_inventory":game.package_context.state_owner("player_loadout").capture_storage_snapshot().hex_encode().sha256_text()}
	if restore:
		var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string(config.profile_oracle))
		check(expected is Dictionary and actual==expected,"fresh authority process restores exact saved profile/inbox/progression records and legacy host inventory")
	else:
		check(_gather_host_inventory==game.package_context.state_owner("player_loadout").capture_storage_snapshot(),"remote normal gathering never changes the legacy host inventory")
		var fixture_path:String=String(config.replay_oracle)+".container"
		var fixture:Variant=JSON.parse_string(FileAccess.get_file_as_string(fixture_path))
		if fixture is Dictionary and _gather_progression!=null:
			fixture.progression=_gather_progression.capture_storage_snapshot().hex_encode().sha256_text()
			FileAccess.open(fixture_path,FileAccess.WRITE).store_string(JSON.stringify(fixture))
		var path:String=config.profile_oracle+(".restart" if config.get("resume_profile",false) else "")
		var file:=FileAccess.open(path,FileAccess.WRITE)
		check(file!=null,"owned profile checkpoint oracle opens without copying a world or credential")
		if file!=null:file.store_string(JSON.stringify(actual));file.close()

func prepare_replay_shore()->Vector3:
	game.fly=true;game.teleport(Vector3(20,40,1008),43)
	if not await ready("replay_saved_coast"):check(false,"saved shoreline is ready before hosting");return Vector3.INF
	var point:=Vector3.INF;var closest:=INF
	for x in range(4,1000,4):
		var hit:Dictionary=FieldCodec.decode_density_ray(game.terrain.backend.native.execute(FieldCodec.density_ray_command(Vector3(x,100,1008),Vector3(x,0,1008),1024,game.terrain.backend.build_epoch,true)))
		if hit.status=="hit" and absf(hit.position.y-40)<closest:closest=absf(hit.position.y-40);point=hit.position
	check(closest<2,"live replay uses the real protected island shoreline")
	if closest>=2:return Vector3.INF
	game.teleport(point,point.y+2)
	if not await ready("replay_shore_collision"):check(false,"saved shoreline collision is ready before hosting");return Vector3.INF
	return point

func replay_oracle(point:Vector3,cursor:int)->Dictionary:
	var native:RefCounted=game.terrain.backend.native;var state:Dictionary=native.field_patch_state()
	var origin:=Vector3i(point.floor())-Vector3i(8,8,8);var size:=Vector3i(20,20,20)
	origin=origin.max(Vector3i(1,4,1))
	var field:PackedByteArray=native.capture_field_patch(origin,size,state.revision,state.epoch)
	var cubes:PackedByteArray=native.capture_cube_patch(origin,size,state.revision,state.epoch)
	var water:Array=[];var region:=Vector3i((point/4).floor())
	for z in range(-1,2):
		for y in range(-1,2):
			for x in range(-1,2):
				var at:=region+Vector3i(x,y,z);var packet:PackedByteArray=game.lakes.water.capture_region_snapshot(at)
				if not packet.is_empty():water.append([at.x,at.y,at.z,packet.hex_encode().sha256_text(),packet.decode_u64(16)])
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*8,point-Vector3.UP*12,1))
	return {"cursor":cursor,"point":[point.x,point.y,point.z],"origin":[origin.x,origin.y,origin.z],"size":[size.x,size.y,size.z],"field":field.hex_encode().sha256_text(),"cubes":cubes.hex_encode().sha256_text(),"water":water,"floor":hit.get("position",Vector3.INF).y,"trees":game.ecosystem.harvest_state.capture_storage_snapshot().hex_encode().sha256_text(),"ground":game.ground_cover.removed.capture_storage_snapshot().hex_encode().sha256_text()}

func publish_replay_oracle(config:Dictionary,session:RefCounted,point:Vector3,phase:int)->void:
	var before:int=game.terrain.published_revision
	var prior:Dictionary=replay_oracle(point,session._world_journal.state().sequence)
	check(game.terrain.sculpt_sphere(point-Vector3.UP*.3,1.5),"actual terrain facade accepts shoreline replay edit "+str(phase))
	check(await ready("replay_shore_edit_"+str(phase)),"ordinary terrain/water/collider publication completes edit "+str(phase))
	var deadline:=Time.get_ticks_msec()+20000
	while not session._world_source.quiesce() and Time.get_ticks_msec()<deadline:await process_frame
	var cursor:int=session._world_journal.state().sequence
	check(game.terrain.published_revision>before and cursor>0 and session._world_source.quiesce(),"actual committed shoreline edit reaches the native journal "+str(phase))
	var oracle:Dictionary=replay_oracle(point,cursor);oracle.phase=phase
	var encoded:Dictionary=session._world_journal.encode_after(prior.cursor)
	var batch:Dictionary=session._world_journal.decode_batch(encoded.bytes,prior.cursor);var coherent:=true
	var tree_record:=false;var ground_record:=false
	for commit:Dictionary in batch.get("commits",[]):
		var field_record:=false;var companion:=false
		for change:Dictionary in commit.changes:
			field_record=field_record or change.key==session._world_source._key
			if String(change.key).ends_with("/trees"):tree_record=true;companion=true
			if String(change.key).ends_with("/ground"):ground_record=true;companion=true
		coherent=coherent and (not companion or field_record)
	check(batch.ok and coherent and (prior.trees==oracle.trees or tree_record) and (prior.ground==oracle.ground or ground_record),"actual shoreline collateral shares its field/water journal commit before exposure "+str(phase))
	print("LIVE_REPLAY_COLLATERAL phase=",phase," trees_changed=",prior.trees!=oracle.trees," ground_changed=",prior.ground!=oracle.ground)
	check(not oracle.water.is_empty(),"shoreline oracle contains actual edited water records "+str(phase))
	var data:=JSON.stringify(oracle)
	check(data.length()<8192,"read-only replay oracle stays within its declared bound")
	FileAccess.open(config.replay_oracle,FileAccess.WRITE).store_string(data)
	print("LIVE_REPLAY_HOST phase=",phase," cursor=",cursor," water_regions=",oracle.water.size())

func shoreline_roundtrip() -> void:
	# Reuse the original saved-water workload and its unchanged coverage oracle.
	# Only the base/delta ownership and actual compound save/reload are new here.
	game.fly = true; game.teleport(Vector3(20,40,1008),43)
	check(await ready("owned_coast"),"owned saved island reaches its real coastal collision/water view")
	var point := Vector3.INF; var closest := INF
	# Discover the target in the actual native saved field first. Physics only
	# contains nearby streamed colliders, so a ray beyond that local window is
	# not evidence that the island has no shoreline.
	for x in range(4,1000,4):
		var hit: Dictionary = FieldCodec.decode_density_ray(game.terrain.backend.native.execute(FieldCodec.density_ray_command(Vector3(x,100,1008),Vector3(x,0,1008),1024,game.terrain.backend.build_epoch,true)))
		if hit.status=="hit" and absf(hit.position.y-40)<closest: closest = absf(hit.position.y-40); point = hit.position
	check(closest<2,"original saved-water coastal target exists on the owned base view")
	print("COOP_COAST_TARGET point=",point," distance_from_sea_level=",closest)
	if not point.is_finite() or closest>=2: return
	game.teleport(point,point.y+2)
	check(await ready("owned_actual_shore"),"actual native shoreline target receives its ordinary collision view")
	var ground: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*8,point-Vector3.UP*8,1))
	check(not ground.is_empty() and ground.position.distance_to(point)<0.1,"rendered shoreline collider matches the real saved native surface")
	if ground.is_empty(): return
	point = ground.position
	var id: int = await gameplay_barrel(point)
	if id <= 0: return
	point = game.combat.barrel_position(id)
	var revision: int = game.terrain.published_revision
	await shoot_barrel(id)
	check(await ready("owned_coastal_blast"),"ordinary shoreline barrel publishes terrain, collision and water")
	check(not game.combat.barrels.get_ids().has(id) and game.terrain.published_revision>revision,"normal barrel detonation changes the actual owned terrain")
	check_crater_coverage(point,40,"sea owned before save")
	var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*8,point-Vector3.UP*12,1)
	var before: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	var quantity: int = owned_amount()
	if source_control:
		check(quantity>=0,"unchanged read-only source path completes the same actual-catalog water capture")
		return
	var saved := {"received":false,"ok":false}
	var listener := func(ok: bool): saved.received = true; saved.ok = ok
	game.terrain.save_completed.connect(listener); game.terrain.save_world()
	var deadline := Time.get_ticks_msec()+20000
	while not saved.received and Time.get_ticks_msec()<deadline: await process_frame
	game.terrain.save_completed.disconnect(listener)
	check(saved.received and saved.ok,"shoreline changes complete a real compound save")
	if not saved.ok: return
	game.terrain.reload_world()
	await process_frame; await process_frame
	check(await ready("owned_coastal_reload"),"normal compound reload republishes the owned shoreline")
	var after: Dictionary = game.get_world_3d().direct_space_state.intersect_ray(ray)
	check(not before.is_empty() and not after.is_empty() and before.position.distance_to(after.position)<0.001,"saved shoreline collision survives actual compound reload")
	check(owned_amount()==quantity,"compound shoreline reload preserves all owned water quantities")
	check_crater_coverage(point,40,"sea owned after reload")
	game.camera.global_position = point+Vector3(-4,3,6); game.camera.look_at(point-Vector3.UP)

func owned_amount() -> int:
	# Use this real world's catalog for the storage capture. The parent's
	# read-only diagnostic uses an empty catalog; retaining that separate large
	# frozen capture competes with the subsequent real save's snapshot budget.
	var captured: Variant = game.lakes.water.capture_storage_snapshot(game.lakes._save_catalog())
	var bytes: PackedByteArray = captured if captured is PackedByteArray else captured.serialize_snapshot()
	check(bytes.size()>=32 and bytes.decode_u32(0)==0x31575256,"owned quantity measurement uses the real save catalog")
	return bytes.decode_u64(16) if bytes.size()>=32 else -1
