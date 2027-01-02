# SPDX-License-Identifier: 0BSD
extends "res://tests/water_player_world.gd"
const FieldCodec = preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Capture=preload("res://tests/coop_capture.gd")
const Command = preload("res://addons/tf_runtime/api/command.gd")
var source_control := false
var _container_history:RefCounted
var _gather_history:RefCounted
var _gather_host_inventory:=PackedByteArray()
var _loot_id:=0
var _loot_count:=0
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
var _contention_owners:Dictionary={}
var _contention_complete:=false
var _moving_view:Dictionary={}
var _unsaved_capture_attempted:=false
var _old_epoch_probe:Dictionary={}
var _old_epoch_refused:=false
var _gather_race:Dictionary={}
var _gather_race_complete:=false
var _tool_race:Dictionary={}
var _tool_race_complete:=false
var _tool_overlap:=false
var _collateral_probe:Dictionary={}
var _prepublication_intercepted:=false
var _building_refusal_hooked:=false
var _building_refusal:Dictionary={}
var _building_refusal_save:Dictionary={"done":false,"ok":false}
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
	if config.get("partial_water_source",false):ProjectSettings.set_setting("terraforest/test_partial_water_source",true)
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
	if config.get("profile_restart",false):root.get_node("WorldSession")._attach_optional_audio()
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
		check(game.zombies.population_enabled and game.zombies.population.initial_complete,"the rendered world owner completes resident admission before play")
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
		var capture:Dictionary={}
		var capture_point:=Vector3.INF
		if config.get("terrain_collateral",false) and not _collateral_probe.is_empty():
			capture=await Capture.collateral_capture(game,Vector3(_collateral_probe.point[0],_collateral_probe.point[1],_collateral_probe.point[2])+Vector3(1.5,0,0))
		elif config.get("live_replay",false):
			var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.replay_oracle))
			var at:Array=fixture.point;capture_point=Vector3(at[0],at[1],at[2])
			capture=await Capture.collateral_capture(game,capture_point)
		await RenderingServer.frame_post_draw
		if capture_point.is_finite():check(Capture.target_visible(game,capture_point),"host existing evidence camera frames the actual saved/reloaded shoreline edit")
		var picture: Image = root.get_texture().get_image()
		if picture.get_width() > 1280: picture.resize(1280,roundi(picture.get_height()*1280.0/picture.get_width()),Image.INTERPOLATE_LANCZOS)
		var bytes := picture.save_jpg_to_buffer(0.65)
		if bytes.size() > 192*1024: bytes = picture.save_jpg_to_buffer(0.4)
		check(bytes.size() > 0 and bytes.size() <= 192*1024,"rendered baseline capture stays within its declared image bound")
		if bytes.size() <= 192*1024:
			var file := FileAccess.open(String(config.picture),FileAccess.WRITE); file.store_buffer(bytes); file.close()
		Capture.restore_collateral_capture(capture)
		var facts := {"loaded":true,"seed":game.terrain.backend.world_seed,"generator":game.terrain.backend.world_generator,"source_copy":false,"offscreen_gameplay":false,"writable":not source_control,"source_control":source_control,"root_exists_before_shutdown":FileAccess.file_exists(game.terrain.backend.save_path),"cache_limit":game.terrain.backend.disk_cache.byte_limit,"player_position":str(game.player.position),"terrain":game.terrain.backend.native.residency_stats()}
		FileAccess.open(String(config.facts),FileAccess.WRITE).store_string(JSON.stringify(facts))
	if is_instance_valid(game):
		game.shutdown_requested = true; game._cancel_edit_input(); game._clear_motion(); game._close_journal()
		if config.get("crash_unsaved",false) and not config.get("resume_profile",false):
			if failures==0:await await_saved_crash(config,"unsaved")
		else:
			check(await game.terrain.shutdown_after_edits(),"normal owned fixture drains accepted work and performs real shutdown save")
			if config.get("crash_after_save",false) and not config.get("resume_profile",false) and failures==0:await await_saved_crash(config)
		game.queue_free(); await process_frame; await process_frame
	print("COOP_FIXTURE failures=",failures)
	quit(0 if failures == 0 else 1)

func await_saved_crash(config:Dictionary,phase:String="saved")->void:
	# Fault injection belongs only to the owned test process. The ordinary
	# native compound Save above has completed; keep its actual owners alive
	# so the orchestrator must terminate this process instead of closing them.
	var bytes:=FileAccess.get_file_as_bytes(game.terrain.backend.save_path)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	var record:={"phase":phase,"pid":OS.get_process_id(),"bytes":bytes.size(),"sha256":digest.finish().hex_encode()}
	if phase=="unsaved":
		var baseline:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_baseline))
		var profiles:RefCounted
		for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
		check(record.sha256==baseline.root_sha256 and profiles.native_owner().capture_storage_snapshot().hex_encode().sha256_text()!=baseline.profiles,"real unsaved gameplay changed live native owners while retaining the exact earlier completed compound checkpoint")
		if record.sha256!=baseline.root_sha256 or failures>0:return
	var path:=String(config.unsaved_crash_marker if phase=="unsaved" else config.saved_crash_marker);var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	check(file!=null and not bytes.is_empty(),"intentional crash checkpoint observes the actual closed native compound root before graceful owner teardown")
	if file==null or bytes.is_empty():return
	file.store_string(JSON.stringify(record));file.close()
	check(DirAccess.rename_absolute(path+".next",path)==OK,"owned crash checkpoint publishes its PID and exact saved-root hash atomically")
	var deadline:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<deadline:await process_frame
	check(false,"orchestrator terminates the owned host at its explicit saved checkpoint")

func run_dedicated(config:Dictionary)->void:
	game=preload("res://addons/world_runtime/game_authority.gd").new();root.add_child(game)
	game.terrain.storage_directory=String(config.owned).path_join("worlds")
	game.terrain.backend.storage_base_path=config.source;game.terrain.backend.storage_base_identity=String(config.identity).hex_decode()
	game.package_install_root=String(config.owned).path_join("addons");game.package_staging_root=String(config.owned).path_join("package_work");game.object_mod_config=String(config.owned).path_join("mods.cfg")
	check(await game.open(config.slot,PackedByteArray(),false,String(config.owned).path_join("derived")),"actual dedicated authority opens only the admitted writable overlay over the protected island")
	var deadline:=Time.get_ticks_msec()+105000
	while not game.startup_complete and game.error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(game.startup_complete and game.terrain.world_ready and not game.temporary_world,"dedicated native terrain/model/forest owners reach writable gameplay readiness")
	if not game.startup_complete:print("DEDICATED_STARTUP_FAILURE ",JSON.stringify(game.diagnostics()))
	check(root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty() and root.find_children("*","CharacterBody3D",true,false).is_empty(),"dedicated startup has no camera, HUD or phantom server player")
	if game.startup_complete:await production_host(config)
	game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"actual dedicated shutdown drains accepted native work and completes the owned compound save")
	game.close();game.queue_free();await process_frame;await process_frame
	print("COOP_DEDICATED failures=",failures);quit(0 if failures==0 else 1)

func public_source_proof() -> bool:
	var saved: Dictionary={"received":false,"ok":false}
	var listener:=func(ok: bool): saved.received=true;saved.ok=ok
	game.terrain.save_completed.connect(listener);game.terrain.save_world()
	var deadline:=Time.get_ticks_msec()+30000
	while not saved.received and Time.get_ticks_msec()<deadline: await process_frame
	game.terrain.save_completed.disconnect(listener)
	check(saved.received and saved.ok,"full island source starts from an ordinary completed compound save")
	if not saved.received or not saved.ok:
		print("PUBLIC_CHECKPOINT_FAILURE ",JSON.stringify({"received":saved.received,"ok":saved.ok,"requested":game.terrain._manual_save_requested,"world_ready":game.terrain.world_ready,"terrain_error":game.terrain.latest_error.left(256),"publication_pending":game.terrain.backend.publication_pending(),"save_profile":game.terrain.backend.save_profile()}))
		return false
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
	if prepared.source==null: print("PUBLIC_ISLAND_REFUSED ",prepared.reason); return false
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
	return failures==0

func production_host(config:Dictionary)->void:
	_remote_picture=String(config.picture).get_basename()+".remote.jpg"
	var refusal:String=config.get("compatibility_refusal","")
	if not refusal.is_empty():
		var required_pack=preload("res://tests/coop_source_pack.gd")
		var exported:Dictionary=required_pack.prepare(config.owned)
		var alternate:Dictionary=required_pack.prepare(config.owned,true) if refusal=="incompatible" else {"ok":true}
		check(exported.get("ok",false) and alternate.get("ok",false),"owned original required-source fixtures export within their declared tiny ZIP bound")
		if not exported.get("ok",false) or not alternate.get("ok",false):return
		var installed:Dictionary=await required_pack.install(game.package_context,game,exported.archive)
		check(installed.get("ok",false) and game.package_context.packages.is_active(required_pack.PACKAGE),"host normally installs the required simulation addon before opening its session")
		if not installed.get("ok",false):return
		var actual:RefCounted
		for provider:Dictionary in game.package_context.packages.entries("replication.source"):
			if provider.id==required_pack.SOURCE:actual=provider.value
		check(actual!=null and actual.required and actual.native_owner.is_class("NativeReplicatedValues") and actual.description()==actual.native_owner.replication_description(),"required addon exposes the actual native owner's reflected codec without another field definition")
		if actual==null:return
	if config.get("optional_items",false):
		var items=preload("res://tests/coop_item_pack.gd");var exported:Dictionary=items.prepare(config.owned)
		check(exported.get("ok",false),"owned original data-only item package exports without executable code or project writes")
		if not exported.get("ok",false):return
		if not config.get("resume_profile",false):
			var installed:Dictionary=await items.install(game,exported.archive)
			check(installed.get("ok",false) and items.catalog(game).contracts.has(items.TOOL),"host normally installs the item definitions before public contract discovery and profile admission")
			if not installed.get("ok",false):return
		else:check(not game.package_context.packages.contains(items.PACKAGE) and items.catalog(game).item_name(items.native_id(items.TOOL)).begins_with("Unavailable:"),"fresh host restores historical item contracts with the package absent")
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
		replay_point=await prepare_replay_forest() if config.get("terrain_collateral",false) else await prepare_replay_shore()
		if not replay_point.is_finite():return
		if not config.get("terrain_collateral",false):
			# Model missing resident metadata at the settlement boundary only.
			# All actual water owners, publication, controls and transport stay live.
			var lake=game.lakes
			game.terrain.region_changed.disconnect(lake._settle_committed_edit)
			game.terrain.region_changed.connect(func(_bounds:AABB,_revision:int):
				if game.get_meta("exercise_shore_fallback",false) and lake.requires_water_replay(game.terrain.edit_ticket):
					lake._replay_ticket=-1;lake._replay_coordinates=PackedInt32Array()
					print("SHORE_FALLBACK ticket=",game.terrain.edit_ticket))
			game.terrain.region_changed.connect(lake._settle_committed_edit)
	if not await public_source_proof():return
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
	# Observe the existing disconnect signal at its call site. A pending world
	# download must distinguish an application rejection from an ENet event;
	# retain only function names/lines, never packets or invitation contents.
	session._adapter().peer_left.connect(func(peer:int):
		var frames:Array=[]
		for frame:Dictionary in get_stack():
			if frames.size()>=12:break
			frames.append({"function":frame.function,"line":frame.line})
		print("PRODUCTION_PEER_LEFT ",JSON.stringify({"peer":peer,"time_ms":Time.get_ticks_msec(),"frames":frames})))
	var session_probe:WeakRef=weakref(session)
	var control_kind:int=session._adapter().session_constants().SESSION
	session._adapter().session_packet.connect(func(peer:int,packet:Dictionary):
		var observed:RefCounted=session_probe.get_ref()
		if observed==null or packet.kind!=control_kind:return
		var decoded:Dictionary=preload("res://addons/addon_network_peer/wire.gd").decode_value(packet.body)
		if not decoded.get("ok",false) or not decoded.value is Array or decoded.value.is_empty() or decoded.value[0] not in ["world_mounted","ready"]:return
		var row:Dictionary=observed._peers.get(peer,{})
		print("PRODUCTION_ADMISSION_CONTROL ",JSON.stringify({"control":decoded.value[0],"peer":peer,"time_ms":Time.get_ticks_msec(),"phase":row.get("state","closed"),"remaining_ms":int(row.get("expires",0))-Time.get_ticks_msec()})))
	if config.get("cancel_preparing",false):
		var location_deadline:=Time.get_ticks_msec()+30000
		while not game.model_paging.hold_location() and Time.get_ticks_msec()<location_deadline:await process_frame
		check(game.model_paging.operation=="location" and game.structures.drain_model_paging(),"real location owner drains paging before checkpoint-preparation cancellation")
	var invite:Dictionary=session.grant_player()
	config["primary_principal"]=invite.get("principal",0)
	_primary_principal=int(config.primary_principal)
	var player_source:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("authoritative_actor"):player_source=provider.value
	if not refusal.is_empty():
		check(player_source!=null,"required-source refusal observes the actual authoritative player-body owner")
	var refused_actor_admitted:=false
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
	var moving_gameplay_started:=-1
	var replay_phase:=0
	var struck_boulder:=false
	var container_ready:=false
	var shot_check:=false
	var pair_seen:=false
	var next_join_diagnostic:=Time.get_ticks_msec()+10000
	var described_sources:Dictionary={}
	var motion_before:Dictionary={};var motion_started:=0
	var observe_host:bool=config.get("profile_restart",false) and not config.get("dedicated",false) and not config.get("cancel_water",false)
	var host_profiles:RefCounted
	var effect_count:int=game.impact_effects.emitted_events if observe_host and game.impact_effects!=null else 0
	var audio:Node=game.get_node_or_null("WorldAudio")
	var last_stone:=Capture.mining_handle(audio)
	var guest_mining_seen:=false
	if observe_host:
		for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):host_profiles=provider.value
	var host_input:Dictionary={}
	var heard_steps:=false
	var torch_check:=false
	var heard_torch:=false
	var host_dug:=false
	var avatar_watch=Capture.AvatarWatch.new()
	var walks:Dictionary={}
	var party_invited:=false
	while not done and Time.get_ticks_msec()<deadline:
		if config.get("shot_feedback",false) and not party_invited and session.social.players.has(invite.principal):
			party_invited=session.social.party_action("invite",invite.principal).is_empty()
		if motion_started==0 and player_source!=null:
			for status:Dictionary in session._peers.values():
				if observe_host and status.state in ["world_bootstrap","world_preparing"]:
					# Observe the real local driver, without injecting input into
					# another window or treating a remote actor as playable early.
					if not host_input.has(status.state):host_input[status.state]={"first":player_source._sequence,"advanced":false}
					var sample:Dictionary=host_input[status.state]
					if not sample.advanced and player_source._sequence!=sample.first and player_source.local_action_ready():
						sample.advanced=host_profiles!=null and host_profiles.ready() and host_profiles.action_ready() and game.motion_driver==player_source._driver and not game.shutdown_requested and game.motion_driver.inventory_available() and not player_source.authoritative_actor(invite.principal).get("ok",false)
				if status.state=="active":motion_before=player_source.native_owner.stats();motion_started=Time.get_ticks_msec();break
		if config.get("moving_views",false) and moving_gameplay_started<0:
			var all_active:bool=session._peers.size()==(2 if config.get("dedicated_pair",false) else 1)
			for status:Dictionary in session._peers.values():all_active=all_active and status.state=="active"
			if all_active:
				moving_gameplay_started=Time.get_ticks_msec();deadline=moving_gameplay_started+300000
				# The orchestration still enforces360s for the entire ensemble.
				# Give traversal/gameplay its original bound after real admission;
				# never restart this clock on a view, movement leg or reconnect.
				print("MOVING_VIEW_PHASE ",JSON.stringify({"phase":"admitted_gameplay","time_ms":moving_gameplay_started,"phase_limit_ms":300000,"outer_limit_ms":360000}))
		if not refusal.is_empty():
			if player_source!=null and player_source.authoritative_actor(invite.principal).get("ok",false):refused_actor_admitted=true
			if session._leases.has(invite.principal) and session._leases[invite.principal].get("state","")=="active":refused_actor_admitted=true
		if Time.get_ticks_msec()>=next_join_diagnostic:
			next_join_diagnostic=Time.get_ticks_msec()+10000
			var peers:Array=[]
			for peer:int in session._peers:
				var status:Dictionary=session._peers[peer]
				if status.state=="active":continue
				var state:={"peer":peer,"phase":status.state,"remaining_ms":status.expires-Time.get_ticks_msec()}
				var adapter:RefCounted=session._adapter()
				if adapter!=null and adapter._socket!=null and adapter._peers.has(peer):
					var link:ENetPacketPeer=adapter._socket.get_peer(peer)
					if link!=null and link.is_active():
						var metrics:Dictionary={}
						# Discover the installed engine's actual statistics;
						# do not copy another API/enum definition or reset counters.
						for label:String in ClassDB.class_get_enum_constants("ENetPacketPeer","PeerStatistic"):
							metrics[label]=link.get_statistic(ClassDB.class_get_integer_constant("ENetPacketPeer",label))
						state["enet_peer"]=metrics
				if session._world_joins.has(peer) and session._world_joins[peer].get("flow")!=null:
					var flow:Dictionary=session._world_joins[peer].flow.status()
					for key:String in ["sent_bytes","received_bytes","verified_bytes","inflight_bytes","pending_records","manifest_received","manifest_bytes","input_frame_window","input_wire_window","configured","error"]:state[key]=flow.get(key)
					var source:RefCounted=session._world_joins[peer].get("source")
					if source!=null and source.native!=null and not described_sources.has(peer):
						described_sources[peer]=true
						var manifest:Dictionary=source.native.decode_manifest(source.native.source_manifest());var codecs:Dictionary={}
						for product:Dictionary in manifest.get("records",[]):
							if not codecs.has(product.codec):codecs[product.codec]={"count":0,"bytes":0,"critical_bytes":0}
							var aggregate:Dictionary=codecs[product.codec];aggregate.count+=1;aggregate.bytes+=product.bytes
							if product.flags&1:aggregate.critical_bytes+=product.bytes
						print("PUBLIC_PRODUCT_DISTRIBUTION ",JSON.stringify({"peer":peer,"codecs":codecs}))
				peers.append(state)
			if not peers.is_empty():print("HOST_JOIN_FENCE ",JSON.stringify({"time_ms":Time.get_ticks_msec(),"view":session.view,"tick":session._tick,"peers":peers,"transport":session._adapter().session_stats()}))
		while control.get_available_packet_count()>0:
			var reply:Variant=JSON.parse_string(control.get_packet().get_string_from_utf8())
			if reply is Dictionary and reply.get("kind","")=="finish":done=true
			elif reply is Dictionary and reply.get("id") is String and reply.id.length()<=64 and player_source!=null:
				if reply.get("kind","")=="walk_start" and walks.size()<4:
					walks[reply.id]={"started":Time.get_ticks_msec(),"stats":player_source.native_owner.stats()}
				elif reply.get("kind","")=="walk_finish" and walks.has(reply.id):
					var observation:Dictionary=walks[reply.id];walks.erase(reply.id)
					var after:Dictionary=player_source.native_owner.stats();var poses:Array=[]
					for actor:Dictionary in player_source._actors.values():poses.append(player_source.native_owner.actor_state(actor.entity))
					print("HOST_WALK_MEASURE ",JSON.stringify({"id":reply.id,"elapsed_ms":Time.get_ticks_msec()-observation.started,"steps":after.steps-observation.stats.steps,"missing_inputs":after.missing_inputs-observation.stats.missing_inputs,"peak_pending":after.peak_pending,"rejected":after.rejected-observation.stats.rejected,"poses":poses,"scope":"Test-only loopback boundary markers; actual authority counters for the client's walk, aggregate when multiple clients are walking."}))
		if config.get("profile_restart",false) and not container_ready:
			if config.get("crash_unsaved",false) and config.get("resume_profile",false):container_ready=true
			else:container_ready=await prepare_shared_container(session,config)
		if container_ready:_diagnose_gather()
		# The mixer can reuse a finished voice long before the guest leaves.
		# Pair a fresh particle burst with the spatial pick at that guest contact.
		if observe_host and container_ready and not guest_mining_seen and game.impact_effects!=null and game.impact_effects.emitted_events>effect_count:
			effect_count=game.impact_effects.emitted_events
			var impact:Dictionary=game.impact_effects.last_event
			var point:Vector3=impact.position
			var sound:=Capture.mining_handle(audio,point)
			var gathering:Dictionary=_gather_profiles.last_gather_result
			var actor:int=gathering.get("profile",0)
			var strike:Dictionary=_gather_profiles._strikes.get(actor,{})
			if gathering.get("ok",false) and strike.get("contacted",false) and _gather_profiles._principal_for_profile(actor)==_primary_principal:
				var receipt:Dictionary=_gather_profiles._feedback.contact_result(actor,strike.ticket)
				var hit:Dictionary=receipt.get("contact",{})
				guest_mining_seen=(sound>last_stone and receipt.get("landed",false) and hit.has("position")
						and hit.position.distance_to(point)<=.01 and not impact.firearm and impact.count>0)
				print("HOST_MINING_EFFECT ",JSON.stringify({"kind":hit.get("kind",""),"sound":sound,"particles":impact.count,"matched":guest_mining_seen}))
			last_stone=maxi(last_stone,sound)
		if config.get("shot_feedback",false) and not heard_steps and audio!=null and audio.initialized:
			heard_steps=audio.audio._channels.any(func(row):return row.handle>0 and row.node is AudioStreamPlayer3D and row.key.begins_with("sole/") and row.node.global_position.distance_to(game.player.global_position)>1.0)
		if config.get("shot_feedback",false) and not torch_check and FileAccess.file_exists(String(config.replay_oracle)+".torch"):
			torch_check=true
			avatar_watch.begin(session)
			session.social.admin("add",str(_primary_principal))
		if torch_check and not heard_torch and audio!=null and audio.fire_handles.keys().any(func(key):return String(key).begins_with("torch:")):
			heard_torch=true
			session.social.admin("remove",str(_primary_principal))
		if heard_torch and not host_dug and FileAccess.file_exists(String(config.replay_oracle)+".watching"):
			host_dug=true
			check(_gather_host_inventory==game.package_context.state_owner("player_loadout").capture_storage_snapshot(),"guest actions before host mining preserve the host inventory")
			var drop:Dictionary=await host_excavation(session,player_source)
			_gather_host_inventory=game.package_context.state_owner("player_loadout").capture_storage_snapshot()
			var done_file:=FileAccess.open(String(config.replay_oracle)+".dug",FileAccess.WRITE)
			done_file.store_64(drop.get("id",0));done_file.store_32(drop.get("store_item",0))
			done_file.store_var(drop.get("world",{}));done_file.close()
		if config.get("shot_feedback",false) and not shot_check and FileAccess.file_exists(String(config.replay_oracle)+".building"):
			shot_check=true
			check(avatar_watch.finish(),"guest character stays visible to the host on every frame through gathering and terrain edits")
			await observe_guest_shots(session,config)
		if config.get("moving_views",false):_observe_moving_view(session,config)
		if config.get("crash_unsaved",false) and not config.get("resume_profile",false) and container_ready and not _unsaved_capture_attempted and FileAccess.file_exists(config.unsaved_client_baseline):
			_unsaved_capture_attempted=true;await capture_unsaved_baseline(config)
		if config.get("container_contention",false) and container_ready:_advance_container_contention(session,config)
		if config.get("gathering_contention",false) and container_ready:_advance_gather_contention(session,config)
		if config.get("tool_contention",false) and container_ready:_advance_tool_contention(session,config)
		if config.get("crash_unacknowledged",false) and config.get("resume_profile",false):_advance_old_epoch_probe(session,config)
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
			game.set_meta("exercise_shore_fallback",true)
			await publish_replay_oracle(config,session,replay_point+Vector3(3,0,0),2)
			replay_phase=2
		elif replay_phase==2 and not struck_boulder and FileAccess.file_exists(String(config.replay_oracle)+".rock_ready"):
			struck_boulder=true
			await strike_shared_boulder(String(config.replay_oracle))
		await process_frame
	check(done,"client process completes production join validation within its declared watchdog")
	if config.get("shot_feedback",false):
		check(shot_check,"the two-player shot check ran")
		check(heard_steps,"listen host hears spatial footsteps during the guest walk")
		check(heard_torch,"listen host hears the nearby guest's equipped torch")
		check(host_dug,"the host mining sequence ran")
	if observe_host:
		if config.get("check_zombie_loot",false):
			check(_loot_id>0 and game.corpse_loot.store.snapshot(_loot_id).slots[1].count==_loot_count-1,"the host retains exactly one debit from the guest's private zombie search")
		if not config.get("resume_profile",false) and FileAccess.file_exists(String(config.replay_oracle)+".gathering"):
			check(guest_mining_seen,"listen host presents spatial sound and impact particles during the other player's normal mining sequence")
		for phase:String in ["world_bootstrap","world_preparing"]:
			check(host_input.get(phase,{}).get("advanced",false),"listen host samples input and retains action and inventory access while the client is in "+phase)
	if motion_started>0 and player_source!=null:
		print("HOST_MOTION_MEASURE ",JSON.stringify({"elapsed_ms":Time.get_ticks_msec()-motion_started,"before":motion_before,"after":player_source.native_owner.stats(),"scope":"Test-only actual authority counters from first active peer to client exit; includes gameplay pauses and teardown wait, not per-walk missing-input attribution."}))
	if not refusal.is_empty():check(not refused_actor_admitted and player_source!=null and not player_source.authoritative_actor(invite.principal).get("ok",false),"missing or incompatible required simulation addon never admits an authoritative remote player body")
	if config.get("dedicated_pair",false):check(pair_seen,"dedicated two-player admission assertion executes after both actual private baselines and before shutdown")
	if config.get("container_contention",false):check(_contention_complete,"both ordinary chest contenders complete before the actual authority save")
	if config.get("gathering_contention",false):check(_gather_race_complete,"both normal ground contenders complete before the real authority save")
	if config.get("tool_contention",false):check(_tool_race_complete,"both normal pickaxe contenders complete before the actual authority save")
	if config.get("crash_unacknowledged",false) and config.get("resume_profile",false):check(_old_epoch_refused,"fresh authority executes the actual remote old-command refusal proof before saving")
	if config.get("cancel_preparing",false):
		var cancel_deadline:=Time.get_ticks_msec()+5000
		while (not session._world_joins.is_empty() or session._leases.has(invite.principal)) and Time.get_ticks_msec()<cancel_deadline:await process_frame
		check(session._world_joins.is_empty() and not session._leases.has(invite.principal),"authenticated cancellation drains checkpoint work and releases the never-admitted player slot")
		check(game.model_paging.operation=="location" and game.model_paging._snapshot_requests.is_empty(),"cancelled join preserves the real independent location owner")
		game.model_paging.release_location()
		while game.model_paging.operation!="" and Time.get_ticks_msec()<cancel_deadline:await process_frame
		check(game.model_paging.operation=="","ordinary model paging resumes after the actual location owner releases it")
	if config.get("cancel_water",false):
		var cancel_deadline:=Time.get_ticks_msec()+5000
		while (not session._world_joins.is_empty() or session._leases.has(invite.principal)) and Time.get_ticks_msec()<cancel_deadline:await process_frame
		check(session._world_joins.is_empty() and not session._leases.has(invite.principal),"actual water-load cancellation releases the source work and never-admitted remote player slot")
	if replay_point.is_finite():check(replay_phase==2 and FileAccess.file_exists(String(config.replay_oracle)+".ack2"),"both actual download catch-up and live replay complete before shutdown")
	if config.get("profile_restart",false) and not config.get("resume_profile",false) and not config.get("dedicated",false):
		check(_remote_tools.has(1) and _remote_tools.has(2),"listen host sees actual remote pickaxe and hatchet meshes selected through normal controls")
		check(_remote_swing_seen and _remote_place_seen,"listen host presents remote accepted gathering and paid-building action cues on the actual native player view")
		check(_remote_capture_done,"bounded diagnostic image captures the actual admitted remote held-tool view")
	if config.get("dedicated",false):
		check(session.principal==0 and root.find_children("*","Camera3D",true,false).is_empty() and root.find_children("*","CanvasLayer",true,false).is_empty(),"actual networked gather/build never creates a local server player, camera or HUD")
	control.close();check(session.stop(),"host stops the shared session before normal owned shutdown")
	if config.get("optional_items",false):await retire_optional_items()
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

func open_distant_door(feet:Vector3)->Dictionary:
	# Drive the host hinge owner directly so the host can dig beside the
	# guest immediately afterwards. Both changes use the live journal.
	var leaf:=Capture.distant_door(game,feet)
	if leaf.is_empty() or not game.doors.start_swing(game.doors.types[leaf.model],leaf.id,AABB()).ok:return {}
	return leaf

func host_excavation(session:RefCounted,bridge:RefCounted)->Dictionary:
	# Mine twice with the ordinary host controls while the guest watches
	# from the adjacent spawn. Stay clear of their footing and the chest.
	var guest:CharacterBody3D=bridge.authoritative_body(_primary_principal)
	var feet:=guest.global_position
	var watch=Capture.AvatarWatch.new()
	watch.begin(session)
	game.app_focused=true;game.session_menu.set_open(false);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var hud:Node=game.player_hud
	var stock:Dictionary=hud.inventory.snapshot()
	# The fixture is a normal player. Drop a real spare starter item without
	# assuming the developer bag is available or the save contains bricks.
	var material:int=stock.slots.find_custom(func(row):return row.item==2 and row.count>0)
	if material<0:material=stock.slots.find_custom(func(row):return row.item!=1 and row.count>0)
	var drop:Dictionary={"ok":false,"reason":"No spare item"}
	var facing:float=game.yaw
	if material>=0:
		for turn in 4:
			if turn>0:
				game.yaw=facing+turn*PI*.5
				for frame in 5:await physics_frame
			drop=hud.supply_drop_request.call(material,stock.revision,1)
			if drop.ok or drop.get("reason")!="No reachable clear ground in front of the player":break
		game.yaw=facing
	print("HOST_DROP ",JSON.stringify({"slot":material,"ok":drop.ok,"reason":drop.get("reason",""),"id":drop.get("id",0),"store":drop.get("store_item",0)}))
	check(drop.get("ok",false) and drop.has("id"),"listen host drops one carried item beside the watching guest")
	var slot:int=hud.inventory.snapshot().slots.find_custom(func(row):return row.item==1 and row.count>0)
	if slot<0:
		game.session_menu.dev_bag.give(1)
		slot=hud.inventory.snapshot().slots.find_custom(func(row):return row.item==1 and row.count>0)
	hud.equip_inventory(slot)
	# Exercise a real host gait and crouch on the watching client, returning
	# to the same footing before the two stationary digs.
	for code:int in [KEY_A,KEY_D,KEY_CTRL]:
		for down:bool in [true,false]:
			var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=down
			Input.parse_input_event(event);Input.flush_buffered_events()
			for frame in (18 if code==KEY_CTRL else 10) if down else 6:await physics_frame
	var world:=open_distant_door(feet)
	check(not world.is_empty(),"host starts a real distant hinge before mining")
	var initial_view:int=session.view
	var edits:=0
	var deadline:=Time.get_ticks_msec()+22000
	for offset:Vector3 in [Vector3(2.4,0,-1.25),Vector3(1.75,0,1.45),Vector3(2.55,0,.95),Vector3(1.4,0,1.8)]:
		if edits>=2 or Time.get_ticks_msec()>=deadline:break
		var point:Vector3=game.player.global_position+offset
		var floor_hit:Dictionary=FieldCodec.decode_density_ray(game.terrain.backend.native.execute(FieldCodec.density_ray_command(point+Vector3.UP*3,point-Vector3.UP*3,128,game.terrain.backend.build_epoch,true)))
		if floor_hit.status!="hit":continue
		var start:int=game.terrain.backend.native.field_patch_state().revision
		for attempt in 4:
			var direction:Vector3=(floor_hit.position-game.camera.global_position).normalized()
			game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
			for frame in 15:await physics_frame
			if Time.get_ticks_msec()>=deadline:break
			if game.world_attack.target().get("kind","") not in ["terrain","cover"]:break
			watch.camera=game.camera
			for down:bool in [true,false]:
				var button:=InputEventMouseButton.new();button.button_index=MOUSE_BUTTON_LEFT;button.pressed=down
				Input.parse_input_event(button);Input.flush_buffered_events()
			var saved:=false
			for frame in 64:
				await physics_frame
				if not saved and game.terrain.backend.native.field_patch_state().revision>start:
					saved=true
					await RenderingServer.frame_post_draw
					var image:Image=root.get_texture().get_image()
					image.resize(800,450,Image.INTERPOLATE_LANCZOS)
					var bytes:=image.save_jpg_to_buffer(.63)
					if bytes.size()<=80*1024:
						var file:=FileAccess.open(_remote_picture.get_basename()+".dig"+str(edits)+".jpg",FileAccess.WRITE)
						if file!=null:file.store_buffer(bytes);file.close()
			while Time.get_ticks_msec()<deadline and (not game.world_attack.pending.is_empty() or game.terrain.pending_edit):await process_frame
			if game.terrain.backend.native.field_patch_state().revision>start:
				edits+=1;break
		if edits==2:
			# Keep the host looking at the guest beyond the former two-second
			# timeout, including the idle pause after the last hole appears.
			for frame in 180:await physics_frame
		watch.camera=null
	check(edits==2 and session.view>initial_view,"two normal host pickaxe excavations change shared terrain")
	if not world.is_empty():
		var entry:Dictionary=game.doors.types[world.model]
		check(entry.state.is_open(world.id) and not entry.state.is_moving(world.id),"host finishes the distant swing")
		world.pose=entry.collection.get_instance(world.id)
		world.origin=Vector3i(game.player.global_position.floor())-Vector3i(5,5,5)
		var native:RefCounted=game.terrain.backend.native
		var state:Dictionary=native.field_patch_state()
		var field:PackedByteArray=native.capture_field_patch(world.origin,Vector3i(11,11,11),state.revision,state.epoch)
		check(not field.is_empty(),"host captures the excavated region for the guest comparison")
		world.field=field.hex_encode().sha256_text()
		world.cursor=session._world_journal.state().sequence
		drop.world=world
	check(guest==bridge.authoritative_body(_primary_principal) and feet.distance_to(guest.global_position)<.3,"stationary guest retains the original physical body and footing after host excavation")
	check(watch.finish() and watch.framed>0 and watch.moved<.3,"host camera keeps the actual guest body in frame and in the renderer throughout both edits")
	print("HOST_DIG ",JSON.stringify({"edits":edits,"first_view":initial_view,"view":session.view,"item":game.equipped_tool,"guest_start":str(feet),"guest_end":str(guest.global_position),"result":_gather_profiles.last_gather_result}))
	return drop

func observe_guest_shots(session:RefCounted,config:Dictionary)->void:
	var combat:Node=game.combat
	var baseline_shots:int=combat.shots
	var reload_peak:=-200.0
	var baseline:int=combat.holes.holes.size()
	var contacts:Array=[]
	var record:=func(target:Dictionary):contacts.append(target)
	combat.firearm_impact.connect(record)
	var bus:=AudioServer.get_bus_index("TerraForestWeapons")
	var peak:=-200.0
	var deadline:=Time.get_ticks_msec()+40000
	var done_path:=String(config.replay_oracle)+".shots"
	session.social.admin("add",str(_primary_principal))
	while not FileAccess.file_exists(done_path) and Time.get_ticks_msec()<deadline:
		if bus>=0:
			var level:=maxf(AudioServer.get_bus_peak_volume_left_db(bus,0),AudioServer.get_bus_peak_volume_right_db(bus,0))
			if combat.shots==baseline_shots:reload_peak=maxf(reload_peak,level)
			else:peak=maxf(peak,level)
		await process_frame
	session.social.admin("remove",str(_primary_principal))
	combat.firearm_impact.disconnect(record)
	check(reload_peak> -70,"guest reload reaches the host mixer before any shots, peak dB "+str(reload_peak))
	check(peak> -60,"guest shots reach the listen host mixer, peak dB "+str(peak))
	check(contacts.size()==2 and contacts[0].kind=="block" and contacts[1].kind=="terrain" and combat.holes.holes.size()==baseline+2,"host resolves one mark each on the guest's paid block and island terrain")
	if contacts.size()!=2:return
	# Return one scripted host shot at the block from its exposed side.
	# The temporary magazine never enters either private inventory.
	var context=preload("res://addons/player_runtime/world_action_context.gd").local(game)
	context.origin=contacts[0].position+contacts[0].normal*.6
	context.direction=-contacts[0].normal
	context.item=7
	var magazine:RefCounted=ClassDB.instantiate("NativeCombatState")
	magazine.load_rounds(1,7)
	check(combat.launch_shared(context,magazine,session.principal,false),"host publishes a return shot at the exposed block face")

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
			var owners:={"startup":game.startup_complete,"terrain":game.terrain.is_collision_region_ready(bounds),"structures":game.structures.is_collision_region_ready(bounds),"forest":game.vegetation.is_collision_region_ready(bounds),"ground":game.ground_cover.rock_collision.is_collision_region_ready(bounds),"pending":game.terrain.pending_edit,"terrain_error":game.terrain.latest_error.left(256),"stage":game.stage if game.get_script().resource_path.ends_with("game_authority.gd") else "scene"}
			var collision_ready:Callable=game.collision_ready if game.has_method("collision_ready") else game._actor_collision_ready
			print("AUTHORITY_MOTION_OBSERVATION ",JSON.stringify({"position":str(position),"velocity":str(pawn.velocity),"current_ready":collision_ready.call(bounds),"ahead_ready":collision_ready.call(next_bounds),"owners":owners,"water_known":is_finite(wet),"ahead_water_known":is_finite(next_wet),"collisions":collisions}))
		var presentation:RefCounted=_gather_profiles.presentation()
		var avatar:Node3D=instance_from_id(state.body.get_meta("_tf_player_pose",0))
		if presentation!=null and avatar!=null and avatar.has_method("present_carried"):
			var human:Node3D=Capture.character(avatar)
			var held:Dictionary=presentation.native_owner.get_value(state.entity*2)
			var cue:Dictionary=presentation.native_owner.get_value(state.entity*2+1)
			var tool_visible:bool=held.get("ok",false) and Capture.visible_tool(human,held.value)
			if tool_visible:_remote_tools[int(held.value)]=true
			if cue.get("ok",false) and avatar.get("_action")==cue.value and Capture.action_playing(human,cue.value):
				if cue.value>0 and tool_visible:
					_remote_swing_seen=true
					if not _remote_capture_started:_remote_capture_started=true;_capture_remote_view.call_deferred(state.body)
				elif cue.value<0:_remote_place_seen=true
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

func _observe_moving_view(session:RefCounted,config:Dictionary)->void:
	if _moving_view.get("returned",false):return
	var source:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("authoritative_actor"):source=provider.value
	if source==null:return
	var actor:Dictionary=source.authoritative_actor(int(config.primary_principal))
	if not actor.get("ok",false):return
	var point:Vector3=actor.body.global_position
	if _moving_view.is_empty():_moving_view={"origin":point,"far":false,"returned":false}
	var origin:Vector3=_moving_view.origin;var distance:=Vector2(point.x-origin.x,point.z-origin.z).length()
	var prefix:String=String(config.replay_oracle)+".moving"
	var suffix:=""
	if not _moving_view.far and distance>=int(config.get("moving_distance",128))-16:_moving_view.far=true;suffix="_far"
	elif _moving_view.far and distance<=2.5 and FileAccess.file_exists(prefix+"_returning"):_moving_view.returned=true;suffix="_returned"
	if suffix.is_empty():return
	var observation:={"entity":actor.entity,"epoch":str(session._adapter().epoch),"distance":distance,"origin":[origin.x,origin.y,origin.z],"position":[point.x,point.y,point.z]}
	var file:=FileAccess.open(prefix+suffix,FileAccess.WRITE)
	check(file!=null,"actual host publishes bounded remote-body moving-view observation "+suffix)
	if file!=null:file.store_string(JSON.stringify(observation))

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
	if config.get("construction_refusal",false) and not _building_refusal_hooked:
		_building_refusal_hooked=true
		_gather_profiles._port.polled.connect(_advance_build_refusal.bind(config))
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
	var stock:=PackedInt64Array([102,5])
	if config.get("container_contention",false):stock.append_array(PackedInt64Array([201,1]))
	if config.get("optional_items",false):
		var items=preload("res://tests/coop_item_pack.gd");stock.append_array(PackedInt64Array([items.native_id(items.MATERIAL),17,items.native_id(items.TOOL),1]))
	check(identity>0 and game.storage.store.seed_contents(identity,stock) and collection.set_removal_protected(identity,true),"owned fixture creates one actual grounded chest with native contents without changing the source island")
	if identity<=0:return false
	if config.get("optional_items",false):
		var inventory:RefCounted=game.package_context.state_owner("player_loadout").clone_schema();var state:Dictionary=game.storage.store.snapshot(identity)
		var moved:Dictionary=game.storage.store.withdraw(identity,inventory,2,1,inventory.get_revision(),state.store_revision)
		check(moved.get("ok",false) and inventory.wear_tool(0,17,inventory.get_revision()).get("ok",false),"owned item fixture uses native transactions to prepare a genuinely worn optional tool without granting player resources")
		if not moved.get("ok",false):return false
		state=game.storage.store.snapshot(identity)
		check(game.storage.store.deposit(identity,inventory,0,1,inventory.get_revision(),state.store_revision).get("ok",false) and game.storage.store.snapshot(identity).slots[2].wear==17,"actual shared chest retains the optional tool's nonzero native wear")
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
	if config.get("check_zombie_loot",false):
		# Use the saved corpse path here. Live death is covered separately by
		# the rendered controls and does not require a free spawn slot here.
		var anchor:Vector3=actor.body.global_position-actor.body.global_basis.x*1.15
		var surface:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(anchor+Vector3.UP*2,anchor-Vector3.UP*3,3,[actor.body.get_rid()]))
		if not surface.is_empty():
			_loot_id=game.corpse_loot.store.create_corpse(surface.position+Vector3.UP*.06,actor.body.global_rotation.y,game.ecosystem.seed)
			if _loot_id>0:
				_loot_count=game.corpse_loot.store.snapshot(_loot_id).slots[1].count
				game.terrain.changed_since_save=true
		check(_loot_id>0 and _loot_count>0,"owned fixture rolls native corpse contents once beside the guest")
	var file:=FileAccess.open(String(config.replay_oracle)+".container",FileAccess.WRITE)
	if file==null:return false
	# Targeting fixture only. Models and contents must arrive through actual
	# world replay and private native state; this file never supplies those bytes.
	file.store_string(JSON.stringify({"identity":identity,"loot_id":_loot_id,"target":[target.x,target.y,target.z],"progression":profile.progression.capture_storage_snapshot().hex_encode().sha256_text(),"resource_asset":resource_asset,"resource_id":resource_id,"resource_target":[resource_target.x,resource_target.y,resource_target.z],"tree_id":tree_id,"tree_target":[tree_point.x,tree_point.y,tree_point.z]}));file.close();return true

func _build_refusal_saved(ok:bool)->void:
	_building_refusal_save.done=true;_building_refusal_save.ok=ok
func _advance_build_refusal(config:Dictionary)->void:
	# Existing post-dispatch/pre-simulation fence: the client request and native
	# preparation are real. Withdraw its optional definition through the real
	# lifecycle; never replace the job, save callback or native commit.
	var builder:RefCounted=_gather_profiles._building
	if builder==null or _building_refusal.get("complete",false):return
	var pack=preload("res://tests/coop_building_pack.gd")
	if _building_refusal.is_empty():
		if builder._jobs.is_empty():return
		var actor:int=builder._jobs.keys()[0];var job:Dictionary=builder._jobs[actor]
		check(builder._jobs.size()==1 and job.phase=="preparing" and not builder.quiesce() and not _gather_profiles.quiesce(),"real remote addon preparation closes gameplay Save quiescence before payment")
		_building_refusal={"actor":actor,"ticket":job.ticket,"bounds":job.bounds,"inventory":job.inventory.capture_storage_snapshot(),"native":pack.observe(game,job.bounds),"cursor":job.replay._journal.state().sequence,"deadline":Time.get_ticks_msec()+30000,"verified":false,"complete":false}
		var disabled:Dictionary=game.package_context.packages.disable(pack.PACKAGE)
		check(disabled.get("ok",false) and not game.package_context.packages.is_active(pack.PACKAGE),"authority really withdraws the optional building definition while the native preparation is pending")
		game.terrain.save_completed.connect(_build_refusal_saved)
		game.terrain.save_world()
		check(game.terrain._manual_save_requested and not _building_refusal_save.done,"ordinary Save remains queued behind actual unpaid building preparation")
		return
	if Time.get_ticks_msec()>int(_building_refusal.deadline):
		check(false,"asynchronous refusal and actual queued Save finish within the original bounded observation")
		_building_refusal.complete=true;return
	var outcome:Dictionary=builder.outcome(_building_refusal.actor,_building_refusal.ticket)
	if outcome.get("status","")=="preparing":return
	if not _building_refusal.verified:
		var principal:int=_gather_profiles._principal_for_profile(int(_building_refusal.actor))
		var state:Dictionary=_gather_profiles.owners(principal)
		check(outcome.get("status","")=="refused" and builder.quiesce(),"withdrawn definition produces an actual terminal refused outcome and releases native preparation")
		check(state.get("ok",false) and state.inventory.capture_storage_snapshot()==_building_refusal.inventory and pack.observe(game,_building_refusal.bounds)==_building_refusal.native,"asynchronous refusal preserves exact private materials and prior block/model geometry")
		check(builder._replay()._journal.state().sequence==int(_building_refusal.cursor),"refused unpaid preparation publishes no structural world-journal transaction")
		_building_refusal.verified=true
	if not _building_refusal_save.done:return
	game.terrain.save_completed.disconnect(_build_refusal_saved)
	check(_building_refusal_save.ok and FileAccess.file_exists(game.terrain.backend.save_path),"queued ordinary Save completes a real compound checkpoint after the rejected preparation drains")
	var enabled:Dictionary=game.package_context.packages.activate(pack.PACKAGE)
	check(enabled.get("ok",false) and game.package_context.packages.is_active(pack.PACKAGE),"real optional-definition reactivation permits another ordinary paid request")
	var facts:={"status":outcome.get("status",""),"saved":_building_refusal_save.ok,"reactivated":enabled.get("ok",false),"inventory":_building_refusal.inventory.hex_encode().sha256_text(),"cursor":_building_refusal.cursor}
	var text:=JSON.stringify(facts);var path:=String(config.replay_oracle)+".build_refusal"
	check(text.length()<=1024,"refusal/Save observation contains only bounded non-secret facts")
	var file:=FileAccess.open(path+".next",FileAccess.WRITE) if text.length()<=1024 else null
	if file!=null:file.store_string(text);file.close()
	check(file!=null and DirAccess.rename_absolute(path+".next",path)==OK,"bounded factual refusal/Save observations release the client's ordinary retry without installing state")
	_building_refusal.complete=true

func retire_optional_items()->void:
	var items=preload("res://tests/coop_item_pack.gd");var host:RefCounted=game.package_context.packages
	var profiles:RefCounted
	for provider:Dictionary in host.entries("gameplay.profiles"):profiles=provider.value
	var before:PackedByteArray=profiles.native_owner().capture_storage_snapshot()
	var containers:PackedByteArray=game.storage.store.capture_storage_snapshot()
	if host.is_active(items.PACKAGE):
		var disabled:Dictionary=await items.operate(game,game.package_context.downloads.disable.bind(items.PACKAGE))
		check(disabled.get("ok",false),"quiescent host disables optional item behavior before its real save")
	if host.contains(items.PACKAGE):
		var removed:Dictionary=await items.operate(game,game.package_context.downloads.remove.bind(items.PACKAGE))
		check(removed.get("ok",false),"quiescent host removes only its owned item package files")
	check(not host.contains(items.PACKAGE) and profiles.native_owner().capture_storage_snapshot()==before and game.storage.store.capture_storage_snapshot()==containers,"host package absence preserves exact saved native profiles and chest metadata")

func _contention_amount(inventory:RefCounted)->int:
	var amount:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==201:amount+=int(row.count)
	return amount

func _advance_container_contention(session:RefCounted,config:Dictionary)->void:
	var path:=String(config.replay_oracle)+".contend"
	if _contention_complete or not FileAccess.file_exists(path+".open.writer") or not FileAccess.file_exists(path+".open.observer"):return
	if _contention_owners.is_empty():
		for participant:Dictionary in session.roster():
			if participant.state!="active":continue
			var state:Dictionary=_gather_profiles.owners(participant.principal)
			if state.get("ok",false):_contention_owners[participant.principal]={"inventory":state.inventory,"amount":_contention_amount(state.inventory)}
		check(_contention_owners.size()==2,"both normal chest viewers bind distinct actual authoritative native inventories before contention")
		if _contention_owners.size()!=2:return
		FileAccess.open(path+".authority",FileAccess.WRITE).store_8(1)
	if not FileAccess.file_exists(path+".done.writer") or not FileAccess.file_exists(path+".done.observer"):return
	var exact:=true
	for state:Dictionary in _contention_owners.values():exact=exact and _contention_amount(state.inventory)==state.amount
	var fixture:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".container"))
	var chest:Dictionary=game.storage.store.snapshot(int(fixture.identity))
	check(exact and chest.get("ok",false) and chest.slots[0].item==102 and chest.slots[0].count==5 and chest.slots[1].item==201 and chest.slots[1].count==1,"actual native authority confirms last-item contention and ordinary Store restore both private totals and exact shared chest stock")
	_contention_complete=true

func _advance_gather_contention(session:RefCounted,config:Dictionary)->void:
	var path:=String(config.replay_oracle)+".ground_race"
	if _gather_race_complete or not FileAccess.file_exists(path+".ready.writer") or not FileAccess.file_exists(path+".ready.observer"):return
	var target:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(path+".target"))
	if _gather_race.is_empty():
		var owners:Dictionary={}
		for participant:Dictionary in session.roster():
			if participant.state!="active":continue
			var state:Dictionary=_gather_profiles.owners(participant.principal)
			if state.get("ok",false):owners[state.profile]={"inventory":state.inventory,"progression":state.progression,"before":state.inventory.capture_storage_snapshot(),"xp":state.progression.capture_storage_snapshot(),"amount":_ground_race_amount(state.inventory,int(target.item))}
		check(owners.size()==2 and not game.ground_cover.removed.contains(int(target.id)),"two actual private native owners arm against one existing undepleted natural resource")
		if owners.size()!=2:return
		_gather_race={"owners":owners,"host_inventory":game.package_context.state_owner("player_loadout").capture_storage_snapshot()}
		FileAccess.open(path+".authority",FileAccess.WRITE).store_8(1)
		# Only the owned test host pauses polling, so both normal E commands
		# queue before either depletion is processed. This is no timing claim.
		var deadline:=Time.get_ticks_msec()+2000
		while (not FileAccess.file_exists(path+".queued.writer") or not FileAccess.file_exists(path+".queued.observer")) and Time.get_ticks_msec()<deadline:OS.delay_msec(10)
		check(FileAccess.file_exists(path+".queued.writer") and FileAccess.file_exists(path+".queued.observer"),"both normal E requests queue before the controlled host resumes network processing")
		OS.delay_msec(50)
	if not FileAccess.file_exists(path+".done.writer") or not FileAccess.file_exists(path+".done.observer"):return
	var winners:=0;var exact:=true
	for state:Dictionary in _gather_race.owners.values():
		var delta:int=_ground_race_amount(state.inventory,int(target.item))-int(state.amount)
		if delta==1:winners+=1
		elif delta!=0:exact=false
		if delta==0:exact=exact and state.inventory.capture_storage_snapshot()==state.before and state.progression.capture_storage_snapshot()==state.xp
	check(exact and winners==1 and game.ground_cover.removed.contains(int(target.id)),"actual native host conserves one natural yield and one depletion with byte-exact losing inventory and progression")
	check(game.package_context.state_owner("player_loadout").capture_storage_snapshot()==_gather_race.host_inventory,"concurrent remote natural gathering never credits the legacy host inventory")
	_gather_race_complete=true
	FileAccess.open(path+".authority_done",FileAccess.WRITE).store_8(1)

func _tool_observation(path:String,required:Array=["profile","ore","wear","xp"])->Dictionary:
	# A marker can become visible before its reader obtains a usable handle.
	# Retry incomplete observations without emitting an engine parse error.
	var file:=FileAccess.open(path,FileAccess.READ)
	if file==null:return {}
	var length:=file.get_length()
	if length<2 or length>2048:file.close();return {}
	var text:=file.get_as_text();file.close();var parser:=JSON.new()
	if parser.parse(text)!=OK or not parser.data is Dictionary:return {}
	var value:Dictionary=parser.data
	for key:String in required:
		if not value.has(key):return {}
	return value

func _advance_tool_contention(session:RefCounted,config:Dictionary)->void:
	var path:=String(config.replay_oracle)+".tool_race"
	if _tool_race_complete or not FileAccess.file_exists(path+".ready.writer") or not FileAccess.file_exists(path+".ready.observer"):return
	if _tool_race.is_empty():
		var observations:Dictionary={};var armed:Dictionary={}
		for role:String in ["writer","observer"]:
			var observed:=_tool_observation(path+".ready."+role)
			if observed.is_empty() or not observed.has("slot"):return
			observations[role]=observed
		for role:String in ["writer","observer"]:
			var observed:Dictionary=observations[role]
			for participant:Dictionary in session.roster():
				if participant.state!="active":continue
				var state:Dictionary=_gather_profiles.owners(participant.principal)
				if state.get("ok",false) and state.profile==int(observed.profile):
					armed[role]={"inventory":state.inventory,"progression":state.progression,"slot":int(observed.slot),"ore":_ground_race_amount(state.inventory,202),"wear":state.inventory.snapshot().slots[int(observed.slot)].wear,"xp":state.progression.snapshot().xp}
		check(armed.size()==2,"actual authority arms distinct native private owners for both normal pickaxe contacts")
		if armed.size()!=2:return
		_tool_race=armed
		FileAccess.open(path+".authority",FileAccess.WRITE).store_8(1)
	var windups:=0
	for strike:Dictionary in _gather_profiles._strikes.values():
		if not strike.get("contacted",false):windups+=1
	_tool_overlap=_tool_overlap or windups==2
	if not FileAccess.file_exists(path+".done.writer") or not FileAccess.file_exists(path+".done.observer"):return
	var exact:=true
	var outcomes:Dictionary={}
	for role:String in ["writer","observer"]:
		var observed:=_tool_observation(path+".done."+role)
		if observed.is_empty():return
		outcomes[role]=observed
	for role:String in ["writer","observer"]:
		var observed:Dictionary=outcomes[role];var state:Dictionary=_tool_race[role]
		exact=exact and _ground_race_amount(state.inventory,202)==int(observed.ore) and int(observed.ore)>int(state.ore) and state.inventory.snapshot().slots[state.slot].wear==int(observed.wear) and int(observed.wear)==int(state.wear)+1 and state.progression.snapshot().xp==int(observed.xp) and int(observed.xp)>int(state.xp)
	# The original next sequence compares this native progression hash before
	# its own mutations. Both new real mining hits precede that observation.
	var fixture_path:=String(config.replay_oracle)+".container"
	var fixture:=_tool_observation(fixture_path,["progression"])
	if fixture.is_empty() or _gather_progression==null:return
	fixture.progression=_gather_progression.capture_storage_snapshot().hex_encode().sha256_text()
	var file:=FileAccess.open(fixture_path+".tool.next",FileAccess.WRITE)
	if file==null:return
	file.store_string(JSON.stringify(fixture));file.flush();var written:bool=file.get_error()==OK;file.close()
	if not written or DirAccess.rename_absolute(fixture_path+".tool.next",fixture_path)!=OK:return
	check(_tool_overlap,"two normal remote authored windups overlap before either authority contact")
	check(exact,"both actual native owner totals match independent client reward, progression and exactly one wear")
	_tool_race_complete=true;FileAccess.open(path+".authority_done",FileAccess.WRITE).store_8(1)

func _ground_race_amount(inventory:RefCounted,item:int)->int:
	var amount:=0
	for slot:Dictionary in inventory.snapshot().slots:
		if slot.item==item:amount+=slot.count
	return amount

func _advance_old_epoch_probe(session:RefCounted,config:Dictionary)->void:
	var path:=String(config.unacknowledged_marker)+".remote"
	if _old_epoch_refused or not FileAccess.file_exists(path+".ready"):return
	if _gather_profiles==null:
		for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):_gather_profiles=provider.value
	var port:RefCounted=_gather_profiles._port if _gather_profiles!=null else null
	if port==null:return
	if _old_epoch_probe.is_empty():
		var peer:=0
		for identity:int in port._peers:
			if port._peers[identity].actor==_gather_profiles.native_owner().profile_for(_primary_principal):peer=identity
		var marker:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unacknowledged_marker))
		check(peer>0 and port.epoch!=int(marker.epoch),"old-frame probe starts with an admitted current native actor and a distinct actual authority epoch")
		if peer<=0:return
		var owners:Dictionary=_gather_profiles.native_owner().owners(_primary_principal)
		check(owners.get("ok",false),"remote stale-frame probe binds the actual current private native owners")
		if not owners.get("ok",false):return
		_old_epoch_probe={"peer":peer,"owners":owners,"inventory":owners.inventory.capture_storage_snapshot(),"equipment":owners.equipment.capture_storage_snapshot(),"progression":owners.progression.capture_storage_snapshot(),"profiles":_gather_profiles.native_owner().statistics().profiles,"applied":0}
		port.command_applied.connect(func(_peer:int,_request:Command,_result:Dictionary):_old_epoch_probe.applied+=1)
		FileAccess.open(path+".authority",FileAccess.WRITE).store_8(1)
	if not FileAccess.file_exists(path+".sent") or port._peers.has(_old_epoch_probe.peer):return
	var owners:Dictionary=_old_epoch_probe.owners
	var unchanged:bool=owners.inventory.capture_storage_snapshot()==_old_epoch_probe.inventory and owners.equipment.capture_storage_snapshot()==_old_epoch_probe.equipment and owners.progression.capture_storage_snapshot()==_old_epoch_probe.progression and _gather_profiles.native_owner().statistics().profiles==_old_epoch_probe.profiles
	check(unchanged and _old_epoch_probe.applied==0,"fresh real host refuses the received old-epoch command before dispatch or any native profile mutation")
	check(session._adapter()._peers.has(_old_epoch_probe.peer),"old inner command is refused by its actual gameplay domain on the retained physical connection")
	_old_epoch_refused=true
	FileAccess.open(path+".refused",FileAccess.WRITE).store_8(1)

func capture_unsaved_baseline(config:Dictionary)->void:
	# The admitted client is waiting without gameplay mutations. Save through
	# the ordinary native owner, then decode its actual State envelope; do not
	# define another profile or compound-save representation in this test.
	# Hold only this owned fault window through the existing per-scene control.
	# Manual Save remains real; fresh writable hosts keep the normal default.
	game.terrain.autosave_paused=true
	check(game.terrain.autosave_paused,"owned unsaved-crash fixture pauses automatic saves only for its controlled fault window")
	var completion:={"submitted":false,"done":false,"ok":false,"profiles":"","profile_count":0}
	var submitted:=func():
		completion.submitted=true
		completion.profiles=_gather_profiles.native_owner().capture_storage_snapshot().hex_encode().sha256_text()
		completion.profile_count=_gather_profiles.native_owner().statistics().profiles
	var listener:=func(ok:bool):
		if completion.submitted:completion.done=true;completion.ok=ok
	game.terrain.backend.snapshot_save_submitted.connect(submitted)
	game.terrain.save_completed.connect(listener);game.terrain.save_world()
	var deadline:=Time.get_ticks_msec()+20000
	while not completion.done and Time.get_ticks_msec()<deadline:await process_frame
	game.terrain.save_completed.disconnect(listener)
	game.terrain.backend.snapshot_save_submitted.disconnect(submitted)
	check(completion.done and completion.ok,"ordinary Save durably captures the already admitted profile before unsaved gameplay is released")
	if not completion.ok:return
	var bytes:=FileAccess.get_file_as_bytes(game.terrain.backend.save_path)
	var decoded:Dictionary=game.terrain.backend.snapshot_codec.decode(bytes);var state=preload("res://addons/tf_runtime/api/state_provider.gd")
	var section:String=state.section_name(_gather_profiles.identity)
	var record:Dictionary=state.decode_record(decoded.sections.get(section,PackedByteArray())) if decoded.get("ok",false) else {"ok":false}
	check(record.get("ok",false) and record.identity==_gather_profiles.identity,"baseline native profile expectation comes from the real committed StateProvider envelope")
	if not record.get("ok",false):return
	check(record.payload.hex_encode().sha256_text()==completion.profiles,"completed baseline belongs to the actual newly submitted native profile capture rather than an earlier save completion")
	if record.payload.hex_encode().sha256_text()!=completion.profiles:return
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	var value:={"root_sha256":digest.finish().hex_encode(),"profiles":record.payload.hex_encode().sha256_text(),"profile_count":completion.profile_count,"host_inventory":decoded.sections.player_loadout.hex_encode().sha256_text()}
	var path:=String(config.unsaved_baseline);var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	if file==null:check(false,"bounded committed baseline observation opens");return
	file.store_string(JSON.stringify(value));file.close()
	if config.get("crash_unacknowledged",false):_gather_profiles._port.command_applied.connect(hold_unacknowledged.bind(config))
	if config.get("crash_before_publication",false):_gather_profiles._port.polled.connect(hold_prepublication.bind(config))
	check(DirAccess.rename_absolute(path+".next",path)==OK,"completed checkpoint observations release ordinary client actions atomically")

func hold_prepublication(config:Dictionary)->void:
	var builder:RefCounted=_gather_profiles._building
	if _prepublication_intercepted or builder==null or builder._jobs.is_empty():return
	_prepublication_intercepted=true
	var profile:int=builder._jobs.keys()[0];var job:Dictionary=builder._jobs[profile]
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_client_baseline))
	check(builder._jobs.size()==1 and job.phase=="preparing" and profile==int(expected.profile) and not builder.quiesce() and not _gather_profiles.quiesce(),"actual normal addon request has one native preparing job and closed save quiescence before publication")
	check(job.inventory.capture_storage_snapshot().hex_encode().sha256_text()==expected.inventory,"native prepared addon retains the exact checkpointed private materials before payment")
	var baseline:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_baseline))
	var bytes:=FileAccess.get_file_as_bytes(game.terrain.backend.save_path)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	var bounds:AABB=job.bounds
	var record:={"phase":"prepublication","pid":OS.get_process_id(),"bytes":bytes.size(),"sha256":digest.finish().hex_encode(),"profile":profile,"position":[bounds.position.x,bounds.position.y,bounds.position.z],"size":[bounds.size.x,bounds.size.y,bounds.size.z],"native":preload("res://tests/coop_building_pack.gd").observe(game,bounds)}
	check(record.sha256==baseline.root_sha256,"native preparing placement leaves the actual completed pre-placement checkpoint unchanged")
	var text:=JSON.stringify(record)
	check(text.length()<=1024,"pre-publication observation stays within the existing bounded crash marker")
	if failures>0 or text.length()>1024:return
	var path:=String(config.prepublication_marker);var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	if file==null:check(false,"owned pre-publication checkpoint opens");return
	file.store_string(text);file.close()
	check(DirAccess.rename_absolute(path+".next",path)==OK,"actual native pre-publication checkpoint publishes atomically for only the owned host")
	# Domain polling follows request dispatch but precedes source simulation,
	# which advances the real prepared job and commits its payment/geometry.
	OS.delay_msec(20000)
	check(false,"owned host is terminated before native preparation can publish or charge")

func hold_unacknowledged(_peer:int,request:Command,result:Dictionary,config:Dictionary)->void:
	var dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
	if request.operation!=dispatch.operation_for(_gather_profiles.move_stack,&"gameplay"):return
	var baseline:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_baseline))
	var bytes:=FileAccess.get_file_as_bytes(game.terrain.backend.save_path)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	var epoch:int=_gather_profiles._port.epoch
	var wire:PackedByteArray=preload("res://addons/addon_network_peer/wire.gd").encode_command(request,epoch)
	var record:={"phase":"unacknowledged","pid":OS.get_process_id(),"bytes":bytes.size(),"sha256":digest.finish().hex_encode(),"epoch":str(epoch),"request_id":request.request_id,"wire":wire.hex_encode()}
	check(result.get("ok",false) and result.get("changed",false) and record.sha256==baseline.root_sha256 and _gather_profiles.native_owner().capture_storage_snapshot().hex_encode().sha256_text()!=baseline.profiles,"actual command-applied event observes committed native inventory and unchanged saved checkpoint before receipt send")
	var text:=JSON.stringify(record)
	check(text.length()<=1024 and not wire.is_empty(),"unacknowledged observation retains only a bounded actual command frame and checkpoint metadata")
	if failures>0 or text.length()>1024:return
	var path:=String(config.unacknowledged_marker);var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	if file==null:check(false,"owned unacknowledged checkpoint opens");return
	file.store_string(text);file.close()
	check(DirAccess.rename_absolute(path+".next",path)==OK,"actual pre-receipt checkpoint publishes atomically for only the owned host")
	# This existing signal runs synchronously before _send(RECEIPT). Hold this
	# owned fault process at that exact boundary until its handle is terminated.
	OS.delay_msec(20000)
	check(false,"owned host is terminated before the intercepted receipt can be sent")

func verify_unsaved_rollback(config:Dictionary,owner:RefCounted)->void:
	check(not game.terrain.autosave_paused,"fresh writable host restores ordinary autosave after the isolated unsaved fault window")
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_baseline))
	check(owner.capture_storage_snapshot().hex_encode().sha256_text()==expected.profiles and game.package_context.state_owner("player_loadout").capture_storage_snapshot().hex_encode().sha256_text()==expected.host_inventory,"fresh authority restores exact earlier saved native profiles and legacy inventory after unsaved actions are discarded")
	if config.get("crash_unacknowledged",false):return
	if config.get("crash_before_publication",false):
		var marker:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.prepublication_marker))
		var bounds:=AABB(Vector3(marker.position[0],marker.position[1],marker.position[2]),Vector3(marker.size[0],marker.size[1],marker.size[2]))
		check(preload("res://tests/coop_building_pack.gd").observe(game,bounds)==marker.native,"fresh native authority restores exact checkpointed geometry without the interrupted prepared addon")
		var gathered:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".gathering"))
		var origin:=Vector3i(gathered.origin[0],gathered.origin[1],gathered.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state()
		check(game.ground_cover.removed.contains(int(gathered.ground_id)) and game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch).hex_encode().sha256_text()==gathered.field,"pre-publication recovery retains the earlier saved gathering and native terrain")
		var built:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
		check(game.structures.blocks.get_cell(Vector3i(built.cell[0],built.cell[1],built.cell[2]))==built.word,"pre-publication recovery retains the earlier saved paid block and its native profile checkpoint")
		return
	var observation:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".gathering"))
	var origin:=Vector3i(observation.origin[0],observation.origin[1],observation.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state()
	var field:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	check(not game.ground_cover.removed.contains(int(observation.ground_id)) and field.hex_encode().sha256_text()==observation.before_field,"fresh native terrain and cover return to the pre-action checkpoint together with private inventory")
	var building:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
	var cell:=Vector3i(building.cell[0],building.cell[1],building.cell[2])
	check(game.structures.blocks.get_cell(cell)!=building.word,"an unsaved paid block does not survive without its checkpointed inventory payment")
	var variant:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".variant"))
	var bounds:=AABB(Vector3(variant.position[0],variant.position[1],variant.position[2]),Vector3(variant.size[0],variant.size[1],variant.size[2]))
	check(preload("res://tests/coop_building_pack.gd").observe(game,bounds)!=variant.native,"unsaved addon block/model publication rolls back with its native private debit")

func profile_checkpoint(config:Dictionary,restore:bool)->void:
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var owner:RefCounted=profiles.native_owner() if profiles!=null else null
	var expected_profiles:int=2 if config.get("dedicated_pair",false) else 1 if config.get("dedicated",false) else 2
	if config.get("crash_unsaved",false) and config.get("resume_profile",false):expected_profiles=int(JSON.parse_string(FileAccess.get_file_as_string(config.unsaved_baseline)).get("profile_count",expected_profiles))
	if owner!=null and (owner.statistics().profiles!=expected_profiles or owner.statistics().active!=0):print("PROFILE_CHECKPOINT_STATE ",JSON.stringify({"restore":restore,"expected_profiles":expected_profiles,"actual":owner.statistics()}))
	check(owner!=null and owner.statistics().profiles==expected_profiles and owner.statistics().active==0,"saved dedicated checkpoint contains exactly the admitted remote profiles and no phantom local host profile" if config.get("dedicated",false) else "saved profile checkpoint contains exactly host and remote with no live connection bindings")
	if owner==null:return
	if config.get("crash_unsaved",false) and config.get("resume_profile",false):
		if restore:verify_unsaved_rollback(config,owner)
		return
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

func prepare_replay_forest()->Vector3:
	# Select real saved-island residents. Only the terrain edit may remove them.
	var ground:Array=[];var focus:Vector3=game.player.global_position
	for rows:Array in game.ground_cover.resident.values():
		for row:Dictionary in rows:
			for index in row.ids.size():
				var id:int=row.ids[index]
				if game.ground_cover.removed.contains(id):continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])
				if point.distance_squared_to(focus)<64*64:ground.append({"id":id,"point":point})
	var best:=INF
	for owner:Dictionary in game.ecosystem._samples.values():
		for id:int in owner.active:
			if game.ecosystem.harvest_state.contains(id):continue
			var pose:PackedFloat32Array=game.vegetation.trunk_collision.get_instance(id)
			if pose.size()!=12:continue
			var point:=Vector3(pose[3],pose[7],pose[11]);var distance:=point.distance_squared_to(focus)
			if distance>=best or distance>64*64:continue
			for candidate:Dictionary in ground:
				if point.distance_squared_to(candidate.point)>2*2:continue
				_collateral_probe={"tree":id,"ground":candidate.id,"point":[point.x,point.y,point.z]};best=distance;break
	check(not _collateral_probe.is_empty(),"existing saved forest supplies one supported tree and nearby unremoved ground identity without inserting either")
	if _collateral_probe.is_empty():return Vector3.INF
	var at:=Vector3(_collateral_probe.point[0],_collateral_probe.point[1],_collateral_probe.point[2])
	game.fly=true;game.teleport(at,at.y+2)
	check(await ready("replay_existing_forest"),"existing forest terrain and collision are ready before hosting and native support probing")
	check(not game.ecosystem.harvest_state.contains(int(_collateral_probe.tree)) and not game.ground_cover.removed.contains(int(_collateral_probe.ground)),"both actual selected identities remain present before the terrain edit")
	print("LIVE_REPLAY_FOREST ",JSON.stringify(_collateral_probe))
	return at

func strike_shared_boulder(path:String)->void:
	var at:=Capture.shore_boulder(game,path)
	check(at.is_finite(),"host installs the intact shoreline boulder fixture")
	if not at.is_finite():return
	var rock:=Capture.shore_rock(at)
	game.player_hud.equip_item(1)
	var actor=preload("res://addons/player_runtime/world_action_context.gd").local(game)
	# Approach the exposed top first. Nearby plants can cover a side of
	# the boulder, and the real closest-hit picker must still win.
	var found:=false
	for axis:Vector3 in [Vector3.UP,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.FORWARD]:
		actor.origin=at+axis*2.7+Vector3.UP*.45
		actor.direction=-axis
		var contact:Dictionary=game.world_attack.target(actor)
		if contact.get("kind")=="cover" and contact.get("id")==rock:
			found=true;break
	check(found,"ordinary host picker finds an exposed boulder face")
	if not found:return
	for stage in [1,2,3]:
		for swing in 3:
			if game.ground_cover.fractures.stage(rock)==stage:break
			var target:Dictionary=game.world_attack.target(actor)
			if target.get("id")!=rock or not game.world_attack.apply_target(target,actor):
				print("HOST_BOULDER target=",target.get("kind")," id=",target.get("id")," point=",at," reason=",actor.message," available=",game.ground_interaction.available()," pick=",game.ground_cover.boulders.picker.pick(actor.origin,actor.origin+actor.direction*3.5))
				check(false,"host lands pickaxe on the same resident boulder")
				return
		check(game.ground_cover.fractures.stage(rock)==stage,"host boulder fracture stage "+str(stage))
		var deadline:=Time.get_ticks_msec()+6500
		while not FileAccess.file_exists(path+".rock_seen"+str(stage)) and Time.get_ticks_msec()<deadline:await process_frame
		if not FileAccess.file_exists(path+".rock_seen"+str(stage)):return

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
	var started:=Time.get_ticks_msec()
	var before:int=game.terrain.published_revision
	var prior:Dictionary=replay_oracle(point,session._world_journal.state().sequence)
	check(game.terrain.sculpt_sphere(point-Vector3.UP*.3,3.2 if config.get("terrain_collateral",false) else 1.5),"actual terrain facade accepts replay edit "+str(phase))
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
	if config.get("terrain_collateral",false):
		oracle.collateral=_collateral_probe.duplicate()
		check(game.ecosystem.harvest_state.contains(int(_collateral_probe.tree)) and game.ground_cover.removed.contains(int(_collateral_probe.ground)),"actual terrain publication retains both selected tree and ground consequences "+str(phase))
		if phase==1:check(prior.trees!=oracle.trees and prior.ground!=oracle.ground and tree_record and ground_record,"first actual terrain edit publishes nonempty tree AND ground consequences in the same journal commit")
	else:
		check(not oracle.water.is_empty(),"shoreline oracle contains actual edited water records "+str(phase))
		oracle.surface=[]
		for z in range(-2,3):
			for x in range(-2,3):
				var sample:=point+Vector3(x,0,z)
				var surface:Dictionary=game.lakes.water.raycast_surface(sample+Vector3.UP*2,sample-Vector3.UP*3)
				oracle.surface.append(surface.point.y if surface.hit else null)
		print("SHORE_CAPTURE phase=",phase," wet=",game.lakes.requires_water_replay(game.terrain.edit_ticket)," resident_coords=",game.lakes._replay_coordinates.size()/3," hits=",25-oracle.surface.count(null)," ms=",Time.get_ticks_msec()-started)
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
