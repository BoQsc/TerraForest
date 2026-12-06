# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var assertions:=0
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func join_status(message:String)->void:
	print("PUBLIC_JOIN_PHASE ",message)
	if "timed out" not in message:return
	var game:Node=current_scene
	if game==null or game.scene_file_path!="res://demo/world.tscn" or not game.startup_complete:return
	print("PUBLIC_JOIN_STAGE ",game.loading_stage_text," · ",game.loading_work_text)
	var snapshot:Dictionary=preload("res://addons/world_runtime/loading_diagnostics.gd").snapshot(game)
	snapshot.world.erase("save_path");snapshot.world.erase("derived_cache_path")
	print("PUBLIC_JOIN_READINESS ",JSON.stringify(snapshot))
func run()->void:
	var path:=""
	for value:String in OS.get_cmdline_user_args():
		if value.begins_with("--coop-client-config="):path=value.trim_prefix("--coop-client-config=")
	var config:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary:quit(2);return
	var owned:String=config.owned
	# This process must have independent empty userdata, like computer B.
	check(OS.get_user_data_dir().replace("\\","/").begins_with(owned.replace("\\","/")),"client userdata is isolated before opening the normal browser")
	if failures:quit(1);return
	check(not DirAccess.dir_exists_absolute("user://worlds"),"empty client has no personal world or host save copy")
	var loader:=preload("res://addons/world_runtime/world_session.gd").obtain(self)
	var observation:={"status":""}
	loader.public_join_changed.connect(func(message:String):observation.status=message)
	loader.public_join_changed.connect(join_status)
	await process_frame
	loader.session_cache_directory=owned.path_join("cache")
	check(change_scene_to_file("res://demo/worlds.tscn")==OK,"client opens the actual normal world browser")
	await scene_changed;await process_frame
	if config.get("local_view_control",false):
		OS.set_environment("TF_M07_INVITATION","")
		await local_view_control(loader,config)
		return
	var joined:Dictionary=loader.begin_public_join("127.0.0.1",int(config.port),OS.get_environment("TF_M07_INVITATION"))
	OS.set_environment("TF_M07_INVITATION","")
	check(joined.ok,"normal browser starts production join without a local world")
	if loader._joining_service!=null:loader._joining_service.connection_failed.connect(func(reason:String):print("PRODUCTION_CLIENT_ABORT ",reason.left(256)))
	if config.get("cancel_preparing",false):
		await cancel_download(loader,true)
		return
	if config.get("cancel_download",false):
		await cancel_download(loader)
		return
	var deadline:=Time.get_ticks_msec()+240000
	var next_diagnostic:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline and loader._joining_service!=null and loader._joining_service.mode!="joined" and loader.last_error.is_empty():
		if Time.get_ticks_msec()>=next_diagnostic:
			next_diagnostic=Time.get_ticks_msec()+15000
			var pending:RefCounted=loader._joining_service
			var facts:={"mode":pending.mode,"view":pending.view,"view_received":pending._view_received,"world_fence":pending._world_view_cursor,"view_ready":pending._view_ready}
			if pending._world_source!=null:facts.source=pending._world_source.status()
			if pending._world_joins.has(1) and pending._world_joins[1].get("history")!=null:facts.history=pending._world_joins[1].history.status()
			if pending._adapter()!=null:facts.transport=pending._adapter().session_stats()
			print("LIVE_REPLAY_FENCE ",JSON.stringify(facts))
		await process_frame
	var service:RefCounted=loader._joining_service
	check(service!=null and service.mode=="joined","same connection reaches shared play after downloaded scene preparation")
	if service==null or service.mode!="joined":print("PRODUCTION_JOIN_REFUSED ",observation.status," mode=",service.mode if service!=null else "closed")
	else:
		var game:Node=current_scene
		check(game!=null and game.scene_file_path=="res://demo/world.tscn" and game.terrain.backend.public_cache!=null,"client enters the actual game scene on the verified session cache")
		check(game.terrain.backend.readonly_snapshot and game.terrain.backend.generation_view and game.terrain.backend.world_seed==1703,"client restores authoritative saved terrain and read-only ownership")
		check(not game.persistence.location_baselines.state().ok,"public client has no private reset-baseline filesystem capability")
		check(service.entity>0 and service._adapter().connected() and service._view_ready,"player admission follows native world and collision fences")
		if config.get("observer",false):await observe_peer(service,game,config)
		else:
			if config.get("dedicated_pair",false):
				deadline=Time.get_ticks_msec()+90000
				while not FileAccess.file_exists(String(config.replay_oracle)+".observer_ready") and Time.get_ticks_msec()<deadline:await process_frame
				check(FileAccess.file_exists(String(config.replay_oracle)+".observer_ready"),"second independent client is playable before the first client's shared mutations")
			await profile_proof(service,game,config)
			if config.get("dedicated_pair",false):FileAccess.open(String(config.replay_oracle)+".client_completed",FileAccess.WRITE).store_8(1)
		if not is_instance_valid(game) or loader._joining_service==null or service.mode!="joined":
			check(false,"shared gameplay keeps its scene and authenticated connection through completion")
			print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures);quit(1);return
		if config.get("live_replay",false):await verify_live_replay(config,service,game)
		await RenderingServer.frame_post_draw
		if not config.get("live_replay",false):
			await movement_fence(game)
			entry_player_proof(service,game,bool(config.get("dedicated",false)) and not config.get("dedicated_pair",false))
		if config.get("profile_restart",false) and not game.get_meta("coop_paid_block_capture",false):
			play_key(KEY_TAB);await process_frame
			if game.player_hud.inventory_open:game.player_hud.show_side("Character")
			await RenderingServer.frame_post_draw
		var image:Image=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		var bytes:=image.save_jpg_to_buffer(.6)
		if bytes.size()<=192*1024:FileAccess.open(config.picture,FileAccess.WRITE).store_buffer(bytes)
		check(bytes.size()<=192*1024,"client evidence stays within its declared image bound")
		if config.get("dedicated_pair",false):
			if config.get("observer",false):FileAccess.open(String(config.replay_oracle)+".observer_presented",FileAccess.WRITE).store_8(1)
			else:
				deadline=Time.get_ticks_msec()+30000
				while not FileAccess.file_exists(String(config.replay_oracle)+".observer_presented") and Time.get_ticks_msec()<deadline:await process_frame
				check(FileAccess.file_exists(String(config.replay_oracle)+".observer_presented"),"initiating client stays connected until its peer finishes the actual public-view proof")
		await loader._cancel_public_join("Validation completed")
		await process_frame;await process_frame
		check(loader._public_cache==null,"leaving closes the backend before its owned public cache")
	print("COOP_JOIN_CLIENT assertions=",assertions," failures=",failures)
	await process_frame;await process_frame
	quit(0 if failures==0 else 1)

func observe_peer(service:RefCounted,game:Node,config:Dictionary)->void:
	var pack=preload("res://tests/coop_building_pack.gd")
	var installed:Dictionary=await pack.install(game,String(config.building_archive))
	check(installed.ok,"second actual client independently installs the same exported building addon")
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+20000
	while profiles!=null and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()) and Time.get_ticks_msec()<deadline:await process_frame
	check(profiles!=null and profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"second connection receives its own admitted private profile and native inventory")
	if profiles==null or not profiles.ready():return
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var learned:PackedByteArray=game.player_hud.progression.capture_storage_snapshot()
	var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	FileAccess.open(String(config.replay_oracle)+".observer_ready",FileAccess.WRITE).store_8(1)
	deadline=Time.get_ticks_msec()+150000
	var tools:Dictionary={};var action:=false
	while not FileAccess.file_exists(String(config.replay_oracle)+".client_completed") and service.mode=="joined" and Time.get_ticks_msec()<deadline:
		var carried:RefCounted=profiles.presentation()
		if carried!=null:
			for entity:Variant in carried._visuals:
				var held:Dictionary=carried.native_owner.get_value(int(entity)*2);var cue:Dictionary=carried.native_owner.get_value(int(entity)*2+1)
				if held.get("ok",false):tools[int(held.value)]=true
				action=action or (cue.get("ok",false) and int(cue.value)!=0)
		await process_frame
	check(FileAccess.file_exists(String(config.replay_oracle)+".client_completed") and service.mode=="joined","both independent clients remain on the same live dedicated session through shared gather/build completion")
	check(game.player_hud.inventory.capture_storage_snapshot()==inventory and game.player_hud.progression.capture_storage_snapshot()==learned and game.player_hud.equipment.capture_storage_snapshot()==equipment,"another player's gathering, crafting and building never mutate the second private inventory, progression or equipment")
	check(tools.has(1) and tools.has(2) and action,"second client receives the other player's actual pickaxe, hatchet and accepted action cues")
	var gathering_path:=String(config.replay_oracle)+".gathering";var building_path:=String(config.replay_oracle)+".building";var variant_path:=String(config.replay_oracle)+".variant"
	check(FileAccess.file_exists(gathering_path) and FileAccess.file_exists(building_path) and FileAccess.file_exists(variant_path),"second-client comparison has bounded observations of the completed real public mutations")
	if not FileAccess.file_exists(gathering_path) or not FileAccess.file_exists(building_path) or not FileAccess.file_exists(variant_path):return
	var gathering:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(gathering_path));var building:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(building_path));var variant:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(variant_path))
	var bounds:=AABB(Vector3(variant.position[0],variant.position[1],variant.position[2]),Vector3(variant.size[0],variant.size[1],variant.size[2]));var cell:=Vector3i(building.cell[0],building.cell[1],building.cell[2])
	deadline=Time.get_ticks_msec()+20000
	while (pack.observe(game,bounds)!=variant.native or not game.structures.is_collision_region_ready(bounds) or not game.structures.is_model_render_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	var origin:=Vector3i(gathering.origin[0],gathering.origin[1],gathering.origin[2]);var state:Dictionary=game.terrain.backend.native.field_patch_state();var field:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	check(game.ground_cover.removed.contains(int(gathering.ground_id)) and field.hex_encode().sha256_text()==gathering.field,"second actual network client receives exact natural-ground depletion and changed terrain bytes")
	check(game.structures.blocks.get_cell(cell)==building.word,"second actual network client receives the paid native block")
	check(pack.observe(game,bounds)==variant.native and game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"second actual network client receives exact addon block/model identities, transforms and collision/view publication")

func profile_proof(service:RefCounted,game:Node,config:Dictionary)->void:
	if config.get("profile_restart",false):
		var pack=preload("res://tests/coop_building_pack.gd")
		check(game.package_context.downloads!=null and game.package_context.downloads._root==ProjectSettings.globalize_path("user://addons").simplify_path() and not game.package_context.downloads._root.begins_with(game.terrain.backend.public_cache.root_archive_path().get_base_dir()),"joined addon installation owns only local userdata, outside the immutable host-world cache")
		var installed:Dictionary=await pack.install(game,String(config.building_archive))
		check(installed.ok and game.package_context.packages.is_active(pack.PACKAGE),"joined client independently installs the same exported building through the ordinary addon lifecycle")
		if not installed.ok:print("COOP_BUILDING_INSTALL_REFUSED ",installed.get("reason",""));return
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	check(profiles!=null,"normal shared scene discovers its gameplay profile provider")
	if profiles==null:return
	var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline and (not profiles.ready() or profiles._source()==null or not profiles._source().baseline_ready()):await process_frame
	check(profiles.ready() and profiles._source()!=null and profiles._source().baseline_ready(),"actual same-connection profile admission confirms and delivers a private native inventory baseline")
	if not profiles.ready() or not profiles._source().baseline_ready():print("PROFILE_ADMISSION_REFUSED ",profiles.last_error," · ",service.last_error);return
	if config.get("dedicated_pair",false):FileAccess.open(String(config.replay_oracle)+".writer_ready",FileAccess.WRITE).store_8(1)
	if config.get("profile_restart",false) and not config.get("dedicated",false):
		var carried:RefCounted=profiles.presentation();deadline=Time.get_ticks_msec()+10000
		while carried!=null and (not carried.native_owner.get_value(2).get("ok",false) or not carried._visuals.has(1)) and Time.get_ticks_msec()<deadline:await process_frame
		var held:Dictionary=carried.native_owner.get_value(2) if carried!=null else {}
		var visible:MeshInstance3D=carried._visuals[1].mesh.get_ref() if carried!=null and carried._visuals.has(1) else null
		check(held.get("ok",false) and held.value==1 and visible!=null and visible.visible,"actual downloaded client receives and draws the host's normally equipped pickaxe through the native public carried family")
		check(carried!=null and not carried._visuals.has(service.entity),"shared carried projection never adds a second held mesh to the local first-person player")
	check(profiles.native_owner()==null,"public client never creates an authoritative profile table or imports its offline inventory")
	check(profiles._port.actor>=2 and profiles._port.is_domain_port() and profiles._port.epoch==service._adapter().epoch,"durable gameplay actor is admitted on the original connection and authority epoch")
	var key:String="user://player_profiles/"+service.world_identity().hex_encode()+".key"
	var file:=FileAccess.open(key,FileAccess.READ)
	check(file!=null and file.get_length()==40,"resumable credential is atomically persisted only in isolated client private userdata")
	if file!=null:file.close()
	var inventory:RefCounted=game.player_hud.inventory;var before:Dictionary=inventory.snapshot();var source:=-1;var target:=-1
	if config.get("resume_profile",false):
		var expected:Variant=JSON.parse_string(FileAccess.get_file_as_string(config.profile_oracle))
		check(expected is Dictionary and expected.profile==profiles._port.actor and expected.inventory==inventory.capture_storage_snapshot().hex_encode().sha256_text(),"fresh client resumes the same saved profile and exact inventory without refilling starter items")
		check(expected is Dictionary and expected.get("equipment")==game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text(),"fresh client restores its exact saved equipment through the same private canonical component source")
	for index in before.slots.size():
		if before.slots[index].count>0 and source<0:source=index
		elif before.slots[index].count==0 and target<0:target=index
	check(source>=0 and target>=0,"new remote profile receives canonical starters once with room for a real transfer")
	if source<0 or target<0:return
	check(game.player_hud.transfer_request.is_valid(),"normal inventory controls bind once to the discovered gameplay authority")
	# Use the actual drag destination, rather than a test-only gameplay sender.
	game.player_hud.inventory_open=true
	game.player_hud.drop_stack("player",target,{"owner":game.player_hud.get_instance_id(),"side":"player","slot":source,"count":1,"revision":before.revision})
	game.player_hud.inventory_open=false
	check(inventory.snapshot().revision==before.revision and not game.player_hud._pending_transfer.is_empty(),"normal drag queues a reflected owner action without optimistically changing private inventory")
	while inventory.snapshot().revision==before.revision and Time.get_ticks_msec()<deadline:await process_frame
	var after:Dictionary=inventory.snapshot()
	check(after.revision==before.revision+1 and after.slots[target].item==before.slots[source].item and after.slots[target].count==1 and after.slots[target].wear==before.slots[source].wear and after.slots[target].water_ml==before.slots[source].water_ml,"host commits the real metadata-preserving inventory transfer and only its owner receives the result")
	if after.revision!=before.revision+1:return
	check(game.player_hud._pending_transfer.is_empty(),"private component publication completes the actual normal drag's inventory fence")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	game.player_hud.inventory_open=true;game.player_hud.equip_inventory(target);game.player_hud.inventory_open=false
	deadline=Time.get_ticks_msec()+15000
	while (not game.player_hud._pending_transfer.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	var equipped_slot:int=game.player_hud.active_slot
	check(equipped_slot>=0 and equipped_slot<10 and game.player_hud.active_item==before.slots[source].item,"actual backpack equip converges into an owned belt slot through the same authoritative transfer")
	if equipped_slot<0:return
	after=inventory.snapshot();target=equipped_slot
	var unchanged:PackedByteArray=inventory.capture_storage_snapshot()
	var submitted_before:int=profiles._port.pending_request();var queued_before:Dictionary=profiles._queued_action.duplicate()
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	play_key(KEY_G,true);play_key(KEY_G,false,true)
	check(inventory.capture_storage_snapshot()==unchanged and profiles._port.pending_request()==submitted_before and profiles._queued_action==queued_before,"shared gameplay rejects G key repeat and Ctrl+G before queuing any owner mutation")
	game.player_hud.inventory_open=true;play_key(KEY_G);game.player_hud.inventory_open=false
	check(inventory.capture_storage_snapshot()==unchanged and profiles._port.pending_request()==submitted_before and profiles._queued_action==queued_before,"shared G cannot drop an inventory selection while its panels are open")
	var observation:={"received":false,"result":{},"request":-1,"receipts":[]}
	var listener:=func(request:int,result:Dictionary):
		if observation.receipts.size()<16:observation.receipts.append({"request":request,"ok":result.get("ok",false),"reason":String(result.get("reason","")).left(128)})
		if request==int(observation.request) and not observation.received:observation.received=true;observation.result=result.duplicate(true)
	profiles._port.receipt.connect(listener)
	play_key(KEY_G)
	check(profiles._world_requests.size()==1,"normal G exposes its actual tracked intent identity after bounded local arbitration")
	if profiles._world_requests.size()==1:observation.request=profiles._world_requests.keys()[0]
	check(not profiles._port._pending.is_empty(),"normal G input requests the equipped owner's drop without supplying a body, position or profile")
	deadline=Time.get_ticks_msec()+15000
	while not observation.received and Time.get_ticks_msec()<deadline:await process_frame
	check(observation.received and observation.result.get("ok",false),"actual host validates physical placement and accepts the initiating profile's native drop")
	if not observation.result.get("ok",false):print("SHARED_DROP_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return
	while inventory.snapshot().revision==after.revision and Time.get_ticks_msec()<deadline:await process_frame
	var dropped:Dictionary=inventory.snapshot()
	check(dropped.revision==after.revision+1 and dropped.slots[target].count==0,"only the initiating private inventory receives the committed world-drop debit")
	var drop_id:int=observation.result.id;var batch:int=observation.result.store_item
	deadline=Time.get_ticks_msec()+15000
	while game.pickups.stores[batch].resolve_identity(drop_id)==0 and Time.get_ticks_msec()<deadline:await process_frame
	var handle:int=game.pickups.stores[batch].resolve_identity(drop_id)
	check(handle>0 and game.pickups.stacks[batch].snapshot(drop_id).slots[0]==after.slots[target],"actual public pickup component displays the host's dropped stable entity and exact native stack metadata")
	check(game.pickups.physics.statistics().active==0,"joined game displays shared drops without creating a client physics proxy")
	if handle>0:
		var first_point:Vector3=game.pickups.stores[batch].get_position(handle)
		deadline=Time.get_ticks_msec()+1500
		while game.pickups.stores[batch].get_position(handle).distance_squared_to(first_point)<.000001 and Time.get_ticks_msec()<deadline:await process_frame
		var point:Vector3=game.pickups.stores[batch].get_position(handle)
		var floor_hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*2,point-Vector3.UP*3,3,[game.player.get_rid()]))
		check(point.y<first_point.y-.001 or (not floor_hit.is_empty() and absf(point.y-floor_hit.position.y-.17)<.08),"client receives actual host gravity/settling or an already-resting canonical pickup")
		await RenderingServer.frame_post_draw
		var picture:Image=root.get_texture().get_image();picture.resize(1280,720,Image.INTERPOLATE_LANCZOS)
		var bytes:=picture.save_jpg_to_buffer(.6)
		check(bytes.size()<=192*1024,"shared pickup image remains within the declared capture bound")
		if bytes.size()<=192*1024:FileAccess.open(String(config.picture).get_basename()+".pickup.jpg",FileAccess.WRITE).store_buffer(bytes)
	# Ground-cover E has its original aimed priority over nearby loose items.
	# Fence an ordinary upward look before recollection, so this control selects
	# the nearby physical drop rather than an unrelated plant under a stale aim.
	await aim_gather(game,game.camera.global_position+Vector3.UP*2-game.camera.global_basis.z)
	var ground_probe:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
	check(not ground_probe.get("ok",false),"physical recollection uses acknowledged ordinary aim without an unrelated natural ground target")
	observation.received=false;observation.result={};observation.request=-1
	play_key(KEY_E)
	check(profiles._world_requests.size()==1,"normal E exposes its actual tracked intent identity after bounded local arbitration")
	if profiles._world_requests.size()==1:observation.request=profiles._world_requests.keys()[0]
	check(not profiles._port._pending.is_empty(),"normal E input recollects through actual host-body reach rather than a client target coordinate")
	deadline=Time.get_ticks_msec()+15000
	var terminal_observed:=false
	while not observation.received and Time.get_ticks_msec()<deadline:
		await process_frame
		if not terminal_observed and not observation.received and not profiles._world_requests.has(observation.request):
			terminal_observed=true
			print("SHARED_RECOLLECTION_LOCAL_TERMINAL ",JSON.stringify({"request":observation.request,"last_request":profiles._port.last_request,"pending_request":profiles._port.pending_request(),"queued":not profiles._queued_action.is_empty(),"view":service.view,"notice":String(game._lake_notice).left(160)}))
	print("SHARED_RECOLLECTION_RESULT ",JSON.stringify({"ok":observation.result.get("ok",false),"item":observation.result.get("item",-1),"expected_item":after.slots[target].item,"reason":String(observation.result.get("reason","")).left(128),"request":observation.request,"last_request":profiles._port.last_request,"pending_request":profiles._port.pending_request(),"queued":not profiles._queued_action.is_empty(),"world_request_tracked":profiles._world_requests.has(observation.request),"notice":String(game._lake_notice).left(160),"receipts":observation.receipts}))
	check(observation.received and observation.result.get("ok",false) and observation.result.get("item",-1)==after.slots[target].item,"host performs the canonical pickup-to-owner transaction on the same connection")
	while inventory.snapshot().revision==dropped.revision and Time.get_ticks_msec()<deadline:await process_frame
	var recovered:Dictionary=inventory.snapshot();var exact:=false
	for row:Dictionary in recovered.slots:
		if row==after.slots[target]:exact=true
	check(recovered.revision==dropped.revision+1 and exact,"shared recollection restores exact item quantity, wear and bucket metadata through owner-private native records")
	deadline=Time.get_ticks_msec()+15000
	while (game.pickups.stores[batch].resolve_identity(drop_id)!=0 or game.pickups.stacks[batch].has_contents(drop_id)) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.pickups.stores[batch].resolve_identity(drop_id)==0 and not game.pickups.stacks[batch].has_contents(drop_id),"actual shared collection retires both the public dropped entity and its projected metadata")
	profiles._port.receipt.disconnect(listener)
	if config.get("profile_restart",false):await container_proof(profiles,game,config)
	if profiles._port==null or not is_instance_valid(game):return
	if config.get("profile_restart",false):
		var path:String=config.profile_oracle+(".restart" if config.get("resume_profile",false) else "")
		var oracle:=FileAccess.open(path,FileAccess.WRITE)
		check(oracle!=null,"private inventory result oracle contains only profile ID and content hash")
		if oracle!=null:oracle.store_string(JSON.stringify({"profile":profiles._port.actor,"inventory":inventory.capture_storage_snapshot().hex_encode().sha256_text(),"equipment":game.player_hud.equipment.capture_storage_snapshot().hex_encode().sha256_text()}));oracle.close()

func play_key(code:int,echo:bool=false,ctrl:bool=false)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.unicode=103 if code==KEY_G else 101
	event.pressed=true;event.echo=echo;event.ctrl_pressed=ctrl;Input.parse_input_event(event);Input.flush_buffered_events()
	var release:=InputEventKey.new();release.physical_keycode=code;release.keycode=code;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()

func shared_container_count(game:Node)->int:
	var slots:Array=game.storage.box_state.get("slots",[])
	return int(slots[0].count) if game.storage.opened and not slots.is_empty() else -1
func container_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".container";var deadline:=Time.get_ticks_msec()+30000;var fixture:Dictionary={}
	while Time.get_ticks_msec()<deadline:
		if FileAccess.file_exists(path):
			var decoded:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
			if decoded is Dictionary:fixture=decoded
		if not fixture.is_empty() and game.storage.collection.get_instance(int(fixture.identity)).size()==12:break
		await process_frame
	check(not fixture.is_empty() and game.storage.collection.get_instance(int(fixture.get("identity",0))).size()==12,"actual live world replay publishes the host's new chest before private storage admission")
	if fixture.is_empty():return
	deadline=Time.get_ticks_msec()+15000
	while game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()!=fixture.progression and Time.get_ticks_msec()<deadline:await process_frame
	check(game.player_hud.progression.capture_storage_snapshot().hex_encode().sha256_text()==fixture.progression,"actual owner-private canonical source delivers exact remote XP and skill ranks without including them in the public world")
	check(profiles.state_revision("progression",game.player_hud.progression.snapshot().revision)>=0,"joined controls obtain the real authoritative progression revision through the generic source")
	var bounds:AABB=game.storage.collection.instance_obstacle_bounds(int(fixture.identity))
	deadline=Time.get_ticks_msec()+15000
	while (not game.structures.is_collision_region_ready(bounds) or not game.structures.is_model_render_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"live model publication completes actual collider and render fences before the storage gesture")
	var target:=Vector3(fixture.target[0],fixture.target[1],fixture.target[2])
	var direction:Vector3=(target-game.camera.global_position).normalized()
	game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	for frame in 8:await physics_frame
	var session:RefCounted=profiles._session.get_ref();var pose_source:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.native_owner!=null and provider.value.native_owner.is_class("NativePlayerReplica"):pose_source=provider.value
	var sampled:int=pose_source._sequence if pose_source!=null else -1
	deadline=Time.get_ticks_msec()+15000
	while pose_source!=null and Time.get_ticks_msec()<deadline:
		var pose:Dictionary=pose_source.native_owner.actor_state(session.entity)
		if session.stats().view_ready and pose.get("baseline",false) and pose.get("ack",-1)>=sampled and sampled>0:break
		await process_frame
	var acknowledged:Dictionary=pose_source.native_owner.actor_state(session.entity) if pose_source!=null else {}
	check(session.stats().view_ready and sampled>0 and acknowledged.get("ack",-1)>=sampled,"actual authoritative player snapshot acknowledges the aimed input after the live collision-view transition")
	print("SHARED_CONTAINER_POSE ",JSON.stringify({"sampled":sampled,"acknowledged":acknowledged,"view":session.view,"view_ready":session.stats().view_ready,"pitch":game.pitch,"yaw":game.yaw}))
	check((-game.camera.global_basis.z).dot(direction)>.999,"normal input pose aims the real camera at the chest without an inverted vertical angle")
	var observation:={"received":false,"result":{},"request":profiles._port.last_request+1}
	var listener:=func(request:int,result:Dictionary):
		if request==int(observation.request) and not observation.received:observation.received=true;observation.result=result.duplicate(true)
	profiles._port.receipt.connect(listener);play_key(KEY_E)
	deadline=Time.get_ticks_msec()+15000
	while (not observation.received or not game.storage.opened) and Time.get_ticks_msec()<deadline:await process_frame
	check(observation.received and observation.result.get("ok",false) and game.storage.opened and game.storage.identity==int(fixture.identity),"normal E opens actual host-validated chest UI through its scoped private native snapshot")
	if not game.storage.opened:print("SHARED_CONTAINER_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return
	check(game.storage.box_state.slots[0].item==102 and game.storage.box_state.slots[0].count==5,"actual client storage panel receives exact saved native chest contents")
	var before:int=game.player_hud.inventory.snapshot().revision
	game.storage.storage_list.select(0);game.storage.quantity.value=1;observation.received=false;observation.request=profiles._port.last_request+1
	check(game.storage.move_selected(false),"normal Take items button queues an authoritative container transaction")
	deadline=Time.get_ticks_msec()+15000
	while (not observation.received or game.player_hud.inventory.snapshot().revision==before or shared_container_count(game)!=4) and Time.get_ticks_msec()<deadline:await process_frame
	var withdrawn:bool=observation.received and observation.result.get("ok",false) and game.player_hud.inventory.snapshot().revision==before+1 and shared_container_count(game)==4
	check(withdrawn,"actual chest and initiating private inventory converge after native withdrawal")
	if not withdrawn:print("SHARED_WITHDRAW_REFUSED ",observation.result.get("reason","missing receipt"));profiles._port.receipt.disconnect(listener);return
	var slot:=-1
	for index in range(10,32):
		if game.player_hud.inventory.snapshot().slots[index].item==102:slot=index;break
	# Carried grants can merge onto a belt stack. Move it through the same HUD
	# action into a real backpack slot if the panel cannot select it directly.
	if slot<0:
		var source:=-1;var destination:=-1;var inventory:Dictionary=game.player_hud.inventory.snapshot()
		for index in range(32):
			if inventory.slots[index].item==102 and source<0:source=index
			if index>=10 and inventory.slots[index].count==0 and destination<0:destination=index
		if source>=0 and destination>=0:
			profiles.request_move_stack(source,destination,1,inventory.revision)
			while game.player_hud.inventory.snapshot().revision==inventory.revision and Time.get_ticks_msec()<deadline:await process_frame
			slot=destination
	check(slot>=10,"owned withdrawn item is selectable through the normal carried-storage grid")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	if slot>=10:
		game.storage.refresh();game.storage.player_list.select(slot);game.storage.quantity.value=1;before=game.player_hud.inventory.snapshot().revision;observation.received=false;observation.request=profiles._port.last_request+1
		check(game.storage.move_selected(true),"normal Store items button returns the actual owned stack through the host")
		deadline=Time.get_ticks_msec()+15000
		while (not observation.received or game.player_hud.inventory.snapshot().revision==before or shared_container_count(game)!=5) and Time.get_ticks_msec()<deadline:await process_frame
		check(observation.received and observation.result.get("ok",false) and game.player_hud.inventory.snapshot().revision==before+1 and shared_container_count(game)==5,"native deposit restores exact shared contents without refilling either player")
	while not profiles._port._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	play_key(KEY_E);deadline=Time.get_ticks_msec()+15000
	while (game.storage.opened or not profiles.containers()._views.is_empty() or not profiles._port._pending.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.storage.opened and profiles.containers()._expected.is_empty(),"normal E closes the private storage view and restores shared gameplay input")
	profiles._port.receipt.disconnect(listener)
	await gathering_proof(profiles,game,fixture,bool(config.get("resume_profile",false)))
	await ground_terrain_proof(game,config)
	await normal_hud_proof(profiles,game,config)
	await normal_building_proof(profiles,game,config)
	await normal_variant_proof(profiles,game,config)

func normal_variant_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var pack=preload("res://tests/coop_building_pack.gd");var path:String=String(config.replay_oracle)+".variant"
	if not config.get("resume_profile",false) and not FileAccess.file_exists(String(config.replay_oracle)+".building"):
		check(false,"addon placement requires the preceding earned-material block proof to complete");return
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client retains bounded coordinates for its paid addon building")
		if saved is Dictionary:
			var bounds:=AABB(Vector3(saved.position[0],saved.position[1],saved.position[2]),Vector3(saved.size[0],saved.size[1],saved.size[2]))
			var observed:Dictionary=pack.observe(game,bounds);var collision:bool=game.structures.is_collision_region_ready(bounds);var rendered:bool=game.structures.is_model_render_region_ready(bounds)
			if observed!=saved.native or not collision or not rendered:print("COOP_VARIANT_RESTORE_OBSERVATION ",JSON.stringify({"expected":saved.native,"actual":observed,"collision":collision,"rendered":rendered}))
			check(observed==saved.native and collision and rendered,"fresh downloaded client restores exact paid addon blocks, stable model IDs/transforms and real collider/view fences")
		return
	var hud:Node=game.player_hud;var inventory:RefCounted=hud.inventory;var index:=-1;var slot:=-1
	for at in game.structure_prefabs.size():
		if game.structure_prefabs[at].get_meta("tf_variant_id","")==pack.ID:index=at;break
	for at in 32:
		if inventory.snapshot().slots[at].item==101:slot=at;break
	check(index>=0 and slot>=0,"ordinary construction catalog discovers the installed addon definition without another network registration")
	if index<0 or slot<0:return
	hud.equip_inventory(slot);var deadline:=Time.get_ticks_msec()+15000
	while (hud.active_item!=101 or not hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	held_key(KEY_ALT,true);await process_frame
	var details:Button
	for button:Node in game.session_menu.developer_hud.content.find_children("*","Button",true,false):
		if button.text=="Prefabs / detailed settings":details=button;break
	if details==null:check(false,"normal Building settings remain available for the addon");held_key(KEY_ALT,false);return
	details.pressed.emit();held_key(KEY_ALT,false);await process_frame
	game.construction_palette.prefab.select(index+1);game.construction_palette.prefab.item_selected.emit(index+1)
	check(game.session_menu.current_page=="Building" and game.structure_prefab_index==index and not game.session_menu.developer,"normal visible Building dropdown selects the installed addon without developer authoring")
	play_key(KEY_ESCAPE);await process_frame;game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var block:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(String(config.replay_oracle)+".building"))
	var cell:=Vector3i(block.cell[0],block.cell[1],block.cell[2])
	await aim_gather(game,Vector3(cell)+Vector3(.5,1,.5))
	var response:={"result":{}}
	var listener:=func(_request:int,result:Dictionary):
		if not result.get("ok",false) or result.get("status","") in ["placed","refused","resync"]:response.result=result
	var port:RefCounted=profiles._port;port.receipt.connect(listener)
	var before:PackedByteArray=inventory.capture_storage_snapshot();var brick:=inventory_amount(inventory,101);var wood:=inventory_amount(inventory,102)
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_RIGHT;Input.parse_input_event(release);Input.flush_buffered_events()
	check(inventory.capture_storage_snapshot()==before,"normal addon right click retains all private materials while native preparation is pending")
	check(profiles._building._starting>=0 or not profiles._building._ticket.is_empty(),"ordinary addon right click reaches the same reflected authority binding as native unit controls")
	deadline=Time.get_ticks_msec()+25000
	while response.result.is_empty() and profiles._port==port and is_instance_valid(game) and Time.get_ticks_msec()<deadline:await process_frame
	port.receipt.disconnect(listener)
	var placed:bool=response.result.get("status","")=="placed"
	check(placed,"actual authoritative addon placement completes original native preparation, private payment and coherent journal publication")
	if not placed:print("COOP_VARIANT_REFUSED ",response.result.get("reason","No completed placement receipt"));return
	var bounds:AABB=response.result.bounds
	deadline=Time.get_ticks_msec()+15000
	while (not profiles._building._ticket.is_empty() or inventory_amount(inventory,101)!=brick-1 or inventory_amount(inventory,102)!=wood-2) and Time.get_ticks_msec()<deadline:await process_frame
	var observed:Dictionary=pack.observe(game,bounds)
	check(inventory_amount(inventory,101)==brick-1 and inventory_amount(inventory,102)==wood-2 and not observed.is_empty() and observed.models.size()==1 and game.structures.is_collision_region_ready(bounds) and game.structures.is_model_render_region_ready(bounds),"same client receives exact private block/model recipe debit, stable native instance and collider/view fences before success feedback")
	var value:=JSON.stringify({"position":[bounds.position.x,bounds.position.y,bounds.position.z],"size":[bounds.size.x,bounds.size.y,bounds.size.z],"native":observed})
	check(value.length()<4096,"addon observation contains only bounded geometry identities and no profile or world copy")
	if value.length()<4096:FileAccess.open(path,FileAccess.WRITE).store_string(value)
	game.structure_prefab_index=-1;game.structure_mode=false;play_key(KEY_1)
	await aim_gather(game,bounds.get_center());game.set_meta("coop_paid_block_capture",true)

func normal_hud_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var hud:Node=game.player_hud
	check(hud.enabled and hud.craft_request.is_valid() and hud.skill_request.is_valid() and hud.equipment_request.is_valid() and hud.use_request.is_valid(),"normal joined scene enables the complete HUD only with authority-bound player operations")
	var developer_hidden:=true
	for child:Node in hud.side_tabs.get_children():
		if child is Button and hud.developer_pages.has(child.text) and child.visible:developer_hidden=false
	check(developer_hidden,"actual shared HUD hides unported developer inventory pages")
	hud.show_side("Dev Bag",false)
	check(hud.active_tab!="Dev Bag" and not hud.developer_panel.visible,"actual shared HUD refuses direct unported developer navigation")
	if not config.get("resume_profile",false):await gather_recipe_fibre(game,2)
	play_key(KEY_TAB);await process_frame
	check(hud.inventory_open and hud.modal.visible,"normal Tab opens the actual shared backpack")
	if not hud.inventory_open:return
	var inventory:RefCounted=hud.inventory
	if not config.get("resume_profile",false):
		var craft=preload("res://addons/player_runtime/crafting.gd");var recipe:=-1
		for i in craft.RECIPES.size():
			if craft.RECIPES[i].outputs==[301,1]:recipe=i;break
		var before:PackedByteArray=inventory.capture_storage_snapshot();var fiber:int=inventory_amount(inventory,204);var xp:int=hud.progression.snapshot().xp
		check(recipe>=0 and fiber>=2,"normal ground gathering supplies actual fibre for the original hood recipe without an inventory grant")
		if recipe<0 or fiber<2:play_key(KEY_TAB);return
		hud.recipe_buttons[recipe].pressed.emit()
		check(inventory.capture_storage_snapshot()==before and hud._pending_profile.get("kind","")=="craft","normal recipe button queues costs/output/XP without local mutation")
		var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,301)!=1 or hud.progression.snapshot().xp<=xp or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory_amount(inventory,301)==1 and inventory_amount(inventory,204)==fiber-2 and hud.progression.snapshot().xp==xp+preload("res://addons/player_runtime/progression_rules.gd").crafting_xp(craft.RECIPES[recipe]),"actual host crafting consumes gathered fibre once and privately delivers original output and XP")
		hud.show_side("Character");var slot:=-1
		for i in 32:
			if inventory.snapshot().slots[i].item==301:slot=i;break
		check(slot>=0,"crafted clothing remains an actual carried native item before equipping")
		if slot>=0:
			var data:Dictionary=hud.drag_data("player",slot);before=inventory.capture_storage_snapshot()
			hud.character_panel.drop_stack("equipment",0,data)
			check(inventory.capture_storage_snapshot()==before and hud._pending_profile.get("kind","")=="equipment","normal Character drag requests its own clothing transaction without optimistic debit")
			deadline=Time.get_ticks_msec()+15000
			while (hud.equipment.snapshot(1).slots[0].item!=301 or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
			check(hud.equipment.snapshot(1).slots[0].item==301 and inventory_amount(inventory,301)==0 and hud._pending_profile.is_empty(),"actual private inventory/equipment publication completes the normal clothing gesture")
			check(hud.resource_feed.active.all(func(entry:Dictionary)->bool:return entry.item!=301 or entry.count<=1),"actual shared clothing feedback never counts one crafted hood again when worn")
		hud.show_side("Skills");var progression:Dictionary=hud.progression.snapshot();var rank:int=progression.skills[2]
		check(progression.points>0,"actual native profile has a skill point for the normal Skills control")
		if progression.points>0:
			hud.skills_panel.buttons[1].pressed.emit();deadline=Time.get_ticks_msec()+15000
			print("SHARED_SKILL_QUEUED ",JSON.stringify({"before":progression,"shown_revision":hud.skills_panel.shown_revision,"pending":hud._pending_profile,"transport_pending":not profiles._port._pending.is_empty(),"message":hud.message.text.left(128)}))
			check(hud._pending_profile.get("kind","")=="skill" and hud.progression.snapshot().skills[2]==rank,"normal Skills button queues the current private projection without an optimistic local rank change")
			while (hud.progression.snapshot().skills[2]==rank or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
			print("SHARED_SKILL_RESULT ",JSON.stringify({"before":progression,"after":hud.progression.snapshot(),"pending":hud._pending_profile,"transport_pending":not profiles._port._pending.is_empty(),"message":hud.message.text.left(128)}))
			check(hud.progression.snapshot().skills[2]==rank+1 and hud.progression.snapshot().points==progression.points-1,"normal Skills button spends exactly one authoritative point in the initiating native profile")
	else:
		hud.show_side("Character")
		check(hud.equipment.snapshot(1).slots[0].item==301 and inventory_amount(inventory,301)==0,"fresh normal Character view retains crafted/worn clothing without duplication or a new grant")
	play_key(KEY_TAB);await process_frame
	check(not hud.inventory_open and profiles.ready(),"normal Tab closes shared HUD and returns to the same playable profile")

func walk_ground_target(game:Node,point:Vector3)->bool:
	# Like the existing tree-walk adapter, restore gameplay capture on the
	# non-input test desktop after ordinary UI owners have released the mouse.
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	await physics_frame
	var deadline:=Time.get_ticks_msec()+12000
	var progress_at:=Time.get_ticks_msec();var previous:Vector3=game.player.global_position
	var detour_until:=0;var jump_until:=0;var detours:=0
	held_key(KEY_W,true)
	while Time.get_ticks_msec()<deadline:
		if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=.95:
			# Predicted arrival is provisional. Release normally and observe the
			# acknowledged authority pose before deciding whether we arrived.
			held_key(KEY_W,false);held_key(KEY_A,false);held_key(KEY_D,false);held_key(KEY_SPACE,false)
			detour_until=0;jump_until=0
			await movement_fence(game)
			if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=1.8:break
			held_key(KEY_W,true)
		var now:=Time.get_ticks_msec()
		if now-progress_at>=900:
			if game.player.global_position.distance_squared_to(previous)<.04:
				detours+=1;detour_until=now+1100;jump_until=now+180
				print("GROUND_WALK_DETOUR ",JSON.stringify({"attempt":detours,"position":str(game.player.global_position),"goal":str(point),"slide_collisions":game.player.get_slide_collision_count()}))
			previous=game.player.global_position;progress_at=now
		# Bounded human-input manoeuvres around a blocking trunk/stone or small
		# excavation edge. This makes no AI/global route qualification claim.
		held_key(KEY_D,now<detour_until and detours%4<3);held_key(KEY_A,now<detour_until and detours%4>=3);held_key(KEY_SPACE,now<jump_until)
		var toward:Vector3=point-game.player.global_position;game.yaw=atan2(-toward.x,-toward.z);game.pitch=0;game.camera.rotation.x=0;await process_frame
	var available:bool=game._movement_input_available();var observed_key:bool=game.controls.held.has(KEY_W)
	held_key(KEY_W,false);held_key(KEY_A,false);held_key(KEY_D,false);held_key(KEY_SPACE,false);await movement_fence(game)
	var landing_deadline:=Time.get_ticks_msec()+3000
	while not game.player.is_on_floor() and Time.get_ticks_msec()<landing_deadline:await physics_frame
	var distance:float=Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()
	print("GROUND_WALK_OBSERVATION ",JSON.stringify({"remaining_horizontal":distance,"height_difference":point.y-game.player.global_position.y,"input_available":available,"key_observed":observed_key,"position":str(game.player.global_position),"goal":str(point),"detours":detours,"grounded":game.player.is_on_floor()}))
	return distance<=1.8 # Native E probe and authority still enforce actual reach.
func gather_building_stone(game:Node)->void:
	var inventory:RefCounted=game.player_hud.inventory
	var blocked:Dictionary={};var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
	for attempt in 12:
		if inventory_amount(inventory,201)>=2:return
		var selected:Dictionary={};var nearest:=40.0*40.0
		for rows:Array in game.ground_cover.resident.values():
			var row:Dictionary=rows[0]
			for index in row.ids.size():
				if row.ids[index]>=4294967296 or blocked.has(int(row.ids[index])) or game.ground_cover.removed.contains(int(row.ids[index])):continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])
				var distance:float=game.player.global_position.distance_squared_to(point)
				if distance>=nearest or absf(point.y-game.player.global_position.y)>2:continue
				var obstruction:Dictionary=game.structures.blocks.raycast_scene(game.player.global_position+Vector3.UP*.5,point+Vector3.UP*.5,7,[game.player.get_rid()])
				if not obstruction.is_empty():continue
				selected={"id":row.ids[index],"point":point};nearest=distance
		check(not selected.is_empty(),"existing natural stone is available for the original brick recipe without a grant")
		if selected.is_empty():return
		var point:Vector3=selected.point
		check(await walk_ground_target(game,point),"normal replicated walking reaches the undepleted stone inside conservative E reach")
		await aim_gather(game,point+Vector3.UP*.1)
		var aimed:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
		if not aimed.get("ok",false) or aimed.hit.get("large",false) or int(aimed.hit.id)>=4294967296:
			blocked[int(selected.id)]=true;continue
		# Normal E can meet a nearer flower/fern before the stone. Observe that
		# actual target and its canonical reward; never reinterpret it as stone.
		var actual:Dictionary=aimed.hit;var item:int=catalog.REWARDS[int(actual.species)]
		print("STONE_E_TARGET ",JSON.stringify({"selected":selected.id,"actual":actual.id,"species":actual.species,"reward":item}))
		var before:int=inventory_amount(inventory,item);play_key(KEY_E);var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,item)<=before or not game.ground_cover.removed.contains(int(actual.id))) and Time.get_ticks_msec()<deadline:await process_frame
		var collected:bool=inventory_amount(inventory,item)>before and game.ground_cover.removed.contains(int(actual.id))
		check(collected,"normal E depletes its actual natural target and delivers the original native reward while gathering building stone")
		if not collected:return

func normal_building_proof(profiles:RefCounted,game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".building"
	var blocks:Node3D=game.structures.blocks;var hud:Node=game.player_hud;var inventory:RefCounted=hud.inventory
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client retains bounded coordinates for its previous paid building")
		if saved is Dictionary:
			var cell:=Vector3i(saved.cell[0],saved.cell[1],saved.cell[2]);var bounds:=AABB(Vector3(cell),Vector3.ONE)
			check(blocks.get_cell(cell)==saved.word and blocks.is_publication_region_ready(bounds),"fresh downloaded scene restores the exact earned-material paid block and its native mesh/collider")
			game.set_meta("coop_paid_block_capture",true)
		return
	await gather_building_stone(game)
	var stone:int=inventory_amount(inventory,201);var brick_before:int=inventory_amount(inventory,101)
	check(stone>=2,"real normal gathering funds the original two-stone brick recipe")
	if stone<2:return
	play_key(KEY_TAB);await process_frame
	var craft=preload("res://addons/player_runtime/crafting.gd");var recipe:=-1
	for index in craft.RECIPES.size():
		if craft.RECIPES[index].outputs==[101,1]:recipe=index;break
	check(hud.inventory_open and recipe>=0,"ordinary backpack exposes the original brick recipe during shared play")
	if not hud.inventory_open or recipe<0:return
	hud.recipe_buttons[recipe].pressed.emit();var deadline:=Time.get_ticks_msec()+15000
	while (inventory_amount(inventory,101)!=brick_before+1 or not hud._pending_profile.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(inventory_amount(inventory,201)==stone-2 and inventory_amount(inventory,101)==brick_before+1,"actual authoritative recipe converts exactly two earned stones into one private brick")
	var slot:=-1
	for index in 32:
		if inventory.snapshot().slots[index].item==101:slot=index;break
	if slot<0:return
	hud.equip_inventory(slot);deadline=Time.get_ticks_msec()+15000
	while (hud.active_item!=101 or not hud._pending_transfer.is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	play_key(KEY_TAB);await process_frame
	check(game.motion_driver.construction_available() and game.structure_mode and game.equipped_tool==101,"normal native belt equip enables material construction through the authority binding")
	held_key(KEY_ALT,true);await process_frame
	var details:Button
	for button:Node in game.session_menu.developer_hud.content.find_children("*","Button",true,false):
		if button.text=="Prefabs / detailed settings":details=button;break
	check(game.session_menu.developer_hud.mouse_access and details!=null and details.is_visible_in_tree() and not details.disabled,"ordinary held-material Alt controls expose the actual Building settings button")
	if details==null:held_key(KEY_ALT,false);return
	details.pressed.emit();held_key(KEY_ALT,false);await process_frame
	check(game.session_menu.workspace and game.session_menu.current_page=="Building" and not game.session_menu.developer,"ordinary Building workspace opens during shared gameplay without enabling the developer mode")
	play_key(KEY_ESCAPE);await process_frame
	game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	var selected:Dictionary={};var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	for offset:Vector3 in [Vector3(0,0,-2.2),Vector3(2.2,0,0),Vector3(0,0,2.2),Vector3(-2.2,0,0),Vector3(1.7,0,1.7),Vector3(-1.7,0,-1.7)]:
		var point:Vector3=game.player.global_position+offset
		var probe:Dictionary=codec.decode_density_ray(game.terrain.backend.native.execute(codec.density_ray_command(point+Vector3.UP*3,point-Vector3.UP*3,128,game.terrain.backend.build_epoch,true)))
		if probe.status!="hit":continue
		await aim_gather(game,probe.position)
		var candidate:Dictionary=game._structure_target(false)
		if candidate.get("placement_ok",false) and game._block_player_clear(candidate.target):selected=candidate;break
	check(not selected.is_empty(),"actual ordinary construction preview finds nearby supported clearance for the earned brick")
	if selected.is_empty():return
	var response:={"result":{}}
	var listener:=func(_request:int,result:Dictionary)->void:
		if result.has("cell"):response.result=result
	profiles._port.receipt.connect(listener)
	var before:PackedByteArray=inventory.capture_storage_snapshot();var count:int=inventory_amount(inventory,101)
	var world_revision:int=blocks.cell_patch_state().revision
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_RIGHT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_RIGHT;Input.parse_input_event(release);Input.flush_buffered_events()
	check(inventory.capture_storage_snapshot()==before and blocks.cell_patch_state().revision==world_revision,"normal right click queues paid construction without local inventory or geometry mutation")
	deadline=Time.get_ticks_msec()+20000
	while response.result.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	profiles._port.receipt.disconnect(listener)
	check(response.result.get("ok",false),"host accepts the normal construction intent using its current authoritative aim and native private inventory")
	if not response.result.get("ok",false):return
	var cell:Vector3i=response.result.cell;var word:int=response.result.word;var bounds:=AABB(Vector3(cell),Vector3.ONE)
	deadline=Time.get_ticks_msec()+20000
	while (blocks.get_cell(cell)!=word or inventory_amount(inventory,101)!=count-1 or not blocks.is_publication_region_ready(bounds)) and Time.get_ticks_msec()<deadline:await process_frame
	check(blocks.get_cell(cell)==word and inventory_amount(inventory,101)==count-1 and blocks.is_publication_region_ready(bounds),"same session publishes the paid native block, exact initiating debit and actual mesh/collider before acceptance")
	var text:=JSON.stringify({"cell":[cell.x,cell.y,cell.z],"word":word})
	check(text.length()<256,"paid building observation contains only bounded coordinates and native block identity")
	if text.length()<256:FileAccess.open(path,FileAccess.WRITE).store_string(text)
	game.structure_mode=false;play_key(KEY_1)
	await aim_gather(game,Vector3(cell)+Vector3.ONE*.5)
	game.set_meta("coop_paid_block_capture",true)

func gather_recipe_fibre(game:Node,required:int)->void:
	var inventory:RefCounted=game.player_hud.inventory
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd");var species:int=catalog.REWARDS.find(204)
	for attempt in 3:
		if inventory_amount(inventory,204)>=required:return
		await aim_gather(game,game.player.global_position+Vector3.FORWARD)
		var selected:Dictionary={};var goal:=Vector3.ZERO;var nearest:=16.0*16.0
		for rows:Array in game.ground_cover.resident.values():
			var row:Dictionary=rows[species]
			for index in row.ids.size():
				if row.ids[index]>=4294967296 or game.ground_cover.removed.contains(int(row.ids[index])):continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])+Vector3.UP*.15
				var distance:float=point.distance_squared_to(game.player.global_position)
				if distance>=nearest or absf(point.y-game.player.global_position.y)>2:continue
				var obstruction:Dictionary=game.structures.blocks.raycast_scene(game.player.global_position+Vector3.UP*.5,point+Vector3.UP*.5,7,[game.player.get_rid()])
				if not obstruction.is_empty():continue
				selected={"id":row.ids[index]};goal=point;nearest=distance
		check(not selected.is_empty(),"existing undepleted natural fern is available for the actual recipe ingredient")
		if selected.is_empty():return
		check(await walk_ground_target(game,goal),"normal replicated walking reaches the actual recipe fern inside conservative E reach")
		await aim_gather(game,goal)
		var aimed:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position-game.camera.global_basis.z*3.5)
		check(aimed.get("ok",false) and int(aimed.hit.species)==species,"actual normal E probe identifies recipe fibre after the acknowledged walk")
		if not aimed.get("ok",false) or int(aimed.hit.species)!=species:return
		selected=aimed.hit
		var before:=inventory_amount(inventory,204);play_key(KEY_E)
		var deadline:=Time.get_ticks_msec()+15000
		while (inventory_amount(inventory,204)<=before or not game.ground_cover.removed.contains(int(selected.id))) and Time.get_ticks_msec()<deadline:await process_frame
		check(inventory_amount(inventory,204)>before and game.ground_cover.removed.contains(int(selected.id)),"normal E supplies the remaining recipe fibre through actual native depletion and private inventory delivery")
		if inventory_amount(inventory,204)<=before:return

func gathering_proof(profiles:RefCounted,game:Node,fixture:Dictionary,resumed:bool=false)->void:
	profiles._port.receipt.connect(func(request:int,result:Dictionary):print("GATHER_COMMAND_RECEIPT ",JSON.stringify({"request":request,"ok":result.get("ok",false),"reason":String(result.get("reason","")).left(256)})))
	if not fixture.has("resource_id"):check(false,"normal gathering fixture supplies a real resource identity");return
	var resource:Node3D=game.structures.model(str(fixture.resource_asset));var identity:int=fixture.resource_id
	check(resource!=null and resource.get_instance(identity).size()==12,"actual shared world journal delivers the gatherable resource placement")
	if resource==null or resource.get_instance(identity).size()!=12:return
	var target:=Vector3(fixture.resource_target[0],fixture.resource_target[1],fixture.resource_target[2]);var direction:Vector3=(target-game.camera.global_position).normalized()
	game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
	var service:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("game.session"):service=provider.value
	var bridge:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("authoritative_actor"):bridge=provider.value
	var deadline:=Time.get_ticks_msec()+15000;var sequence:int=bridge._sequence if bridge!=null else -1
	while bridge!=null and Time.get_ticks_msec()<deadline:
		var pose:Dictionary=bridge.native_owner.actor_state(service.entity)
		if service.stats().view_ready and pose.get("ack",-1)>=sequence+2:break
		await process_frame
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_2)
	check(game.equipped_tool==2,"normal belt key changes to the carried hatchet through the shared driver")
	play_key(KEY_1)
	var inventory:RefCounted=game.player_hud.inventory;var before:Dictionary=inventory.snapshot();var slot:int=game.player_hud.active_slot
	check(slot>=0 and before.slots[slot].item==1 and game.equipped_tool==1 and game.tool_view.visible,"normal belt key equips the actual carried pickaxe and visible authored tool")
	if slot<0 or before.slots[slot].item!=1:return
	var earned:int=game.player_hud.progression.snapshot().xp;var ore_before:=0
	for row:Dictionary in before.slots:
		if row.item==202:ore_before+=int(row.count)
	var feedback_before:int=profiles._feedback.presented_contacts if profiles._feedback!=null else 0
	var contact:={"count":0,"target":{}}
	var contact_listener:=func(value:Dictionary):contact.count+=1;contact.target=value.duplicate()
	game.world_attack.contact_effect.connect(contact_listener)
	var audio:Node=game.get_node_or_null("WorldAudio");var sound_before:int=audio.last_event_ms.get("world.break.stone",-1) if audio!=null else -1
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
	check(not game.world_attack.pending.is_empty() and inventory.snapshot().revision==before.revision,"normal left click starts authored windup without local wear, resources or world mutation")
	deadline=Time.get_ticks_msec()+15000
	while inventory.snapshot().revision==before.revision and Time.get_ticks_msec()<deadline:await process_frame
	var after:Dictionary=inventory.snapshot();var ore_after:=0
	for row:Dictionary in after.slots:
		if row.item==202:ore_after+=int(row.count)
	check(ore_after>ore_before and int(after.slots[slot].wear)==int(before.slots[slot].wear)+1,"host live aim and authored contact grant real mining yield and exactly one tool wear through private native records")
	while (profiles._feedback==null or profiles._feedback.presented_contacts==feedback_before) and Time.get_ticks_msec()<deadline:await process_frame
	game.world_attack.contact_effect.disconnect(contact_listener)
	check(profiles._feedback!=null and profiles._feedback.presented_contacts==feedback_before+1 and profiles._feedback.last_contact.landed and contact.count==1 and contact.target.get("kind","")=="model","actual owner-private contact reaches the normal client effects exactly once after authoritative hit resolution")
	check(profiles._feedback!=null and profiles._feedback.fallback_queries==0,"ordinary contact feedback arrives as a private event without result polling or an extra request round trip")
	if profiles._feedback!=null and profiles._feedback.last_contact.get("damage",{}).has("target"):
		var damage:Dictionary=profiles._feedback.last_contact.damage;var panel:Control=game.player_hud.damage_feedback
		check((damage.remaining<=0 and not panel.visible) or (panel.visible and panel.remaining==damage.remaining and panel.maximum==damage.maximum and panel.name_label.text==damage.target),"normal client target display uses the exact authoritative remaining/maximum values and original destruction clearing")
	check(audio!=null and int(audio.last_event_ms.get("world.break.stone",-1))>sound_before,"actual initiating client dispatches the original material-specific impact sound through WorldAudio")
	while game.player_hud.progression.snapshot().xp==earned and Time.get_ticks_msec()<deadline:await process_frame
	check(game.player_hud.progression.snapshot().xp>earned,"normal shared gathering earns initiating native progression through its owner-private source")
	while not game.world_attack.pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(game.world_attack.pending.is_empty(),"normal visible swing finishes its authored recovery")
	check(inventory.snapshot().slots[slot].wear==before.slots[slot].wear+1,"one ordinary click cannot create a second hidden hit during recovery")
	await tree_gathering_proof(profiles,game,fixture,resumed)

func inventory_amount(inventory:RefCounted,item:int)->int:
	var count:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==item:count+=int(row.count)
	return count
func terrain_yield_count(inventory:RefCounted)->int:
	var total:=0
	for row:Dictionary in inventory.snapshot().slots:
		if preload("res://addons/player_runtime/mining_rewards.gd").TERRAIN_ITEMS.has(int(row.item)):total+=int(row.count)
	return total
func movement_fence(game:Node)->void:
	var bridge:RefCounted;var service:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("replication.source"):
		if provider.value.has_method("local_action_ready"):bridge=provider.value
	for provider:Dictionary in game.package_context.packages.entries("game.session"):service=provider.value
	if bridge==null or service==null:return
	var view:int=bridge._view;var sequence:int=bridge._sequence+1;var deadline:=Time.get_ticks_msec()+15000
	while Time.get_ticks_msec()<deadline:
		if bridge._view!=view:view=bridge._view;sequence=bridge._sequence+1
		var state:Dictionary=bridge.native_owner.actor_state(service.entity)
		if service._view_ready and bridge.local_action_ready() and state.get("ack",-1)>=sequence and Vector2(game.player.velocity.x,game.player.velocity.z).length()<.1:break
		await physics_frame
	var state:Dictionary=bridge.native_owner.actor_state(service.entity)
	check(service._view_ready and bridge.local_action_ready() and state.get("ack",-1)>=sequence,"normal stationary pose waits for authority acknowledgement of the released movement in the current world view")
func aim_gather(game:Node,point:Vector3)->void:
	var direction:Vector3=(point-game.camera.global_position).normalized()
	for frame in 15:
		direction=(point-game.camera.global_position).normalized()
		game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		await physics_frame
	var profiles:RefCounted
	for provider:Dictionary in game.package_context.packages.entries("gameplay.profiles"):profiles=provider.value
	var deadline:=Time.get_ticks_msec()+15000
	while profiles!=null and not profiles.action_ready() and Time.get_ticks_msec()<deadline:
		direction=(point-game.camera.global_position).normalized()
		game.yaw=atan2(-direction.x,-direction.z);game.pitch=asin(direction.y);game.camera.rotation.x=game.pitch
		await physics_frame
	check(profiles!=null and profiles.action_ready(),"normal gathering waits for actual new-view input acknowledgement after world publication")
	await movement_fence(game)
func ground_terrain_proof(game:Node,config:Dictionary)->void:
	var path:String=String(config.replay_oracle)+".gathering"
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	if config.get("resume_profile",false):
		var saved:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
		check(saved is Dictionary,"fresh client has bounded observation metadata for its previous natural gathering")
		if not saved is Dictionary:return
		var origin:=Vector3i(saved.origin[0],saved.origin[1],saved.origin[2]);var size:=Vector3i(5,5,5)
		var state:Dictionary=game.terrain.backend.native.field_patch_state()
		var packet:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,size,state.revision,state.epoch)
		check(game.ground_cover.removed.contains(int(saved.ground_id)) and packet.hex_encode().sha256_text()==saved.field,"fresh downloaded client preserves its collected natural ground identity and exact mined terrain without a local save copy")
		return
	var catalog=preload("res://addons/world_ecosystem/ground_catalog.gd");var selected:Dictionary={};var goal:=Vector3.ZERO
	for rows:Array in game.ground_cover.resident.values():
		for species in catalog.COUNT:
			if catalog.HARVEST_ONLY[species]:continue
			var row:Dictionary=rows[species]
			for index in row.ids.size():
				if row.ids[index]>=4294967296:continue
				var point:=Vector3(row.transforms[index*12+3],row.transforms[index*12+7],row.transforms[index*12+11])+Vector3.UP*.15
				if point.distance_squared_to(game.camera.global_position)>9:continue
				var direction:Vector3=(point-game.camera.global_position).normalized()
				var probe:Dictionary=game.ground_interaction.pickup_probe(game.camera.global_position,game.camera.global_position+direction*3.5)
				if probe.ok and probe.hit.id<4294967296:selected=probe.hit;goal=point;break
			if not selected.is_empty():break
		if not selected.is_empty():break
	check(not selected.is_empty(),"existing natural cover supplies an actually reachable normal E target after tree gathering")
	if selected.is_empty():return
	await aim_gather(game,goal)
	var inventory:RefCounted=game.player_hud.inventory;var item:int=catalog.REWARDS[selected.species];var count:=inventory_amount(inventory,item)
	print("GROUND_INPUT_POSE ",JSON.stringify({"origin":str(game.camera.global_position),"direction":str(-game.camera.global_basis.z),"goal":str(goal),"expected":selected.id}))
	play_key(KEY_E);var deadline:=Time.get_ticks_msec()+15000
	while (not game.ground_cover.removed.contains(selected.id) or inventory_amount(inventory,item)<=count) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.ground_cover.removed.contains(selected.id) and inventory_amount(inventory,item)>count,"normal E collects actual natural cover once through live host aim, canonical native ground flags and initiating private inventory")
	play_key(KEY_1)
	await aim_gather(game,goal)
	var floor_hit:Dictionary={}
	for opening in 10:
		var context=preload("res://addons/player_runtime/world_action_context.gd").local(game);var blocker:Dictionary={}
		for offset:Vector3 in [Vector3(0,0,-.8),Vector3(.8,0,0),Vector3(0,0,.8),Vector3(-.8,0,0),Vector3(0,0,-1.6),Vector3(1.6,0,0),Vector3(0,0,1.6),Vector3(-1.6,0,0)]:
			var probe:Dictionary=codec.decode_density_ray(game.terrain.backend.native.execute(codec.density_ray_command(game.player.global_position+offset+Vector3.UP*3,game.player.global_position+offset-Vector3.UP*3,128,game.terrain.backend.build_epoch,true)))
			if probe.status!="hit":continue
			context.direction=(probe.position-context.origin).normalized()
			var target:Dictionary=game.world_attack.target(context)
			if target.get("kind")=="terrain":floor_hit=target;break
			if target.get("kind")=="cover" and blocker.is_empty():blocker=target
		if not floor_hit.is_empty() or blocker.is_empty():break
		# Natural cover legitimately occludes terrain. Use normal pickaxe input;
		# never remove it through a fixture mutation or bypass the target policy.
		await aim_gather(game,blocker.position)
		var clear_revision:int=inventory.get_revision()
		var clear_press:=InputEventMouseButton.new();clear_press.button_index=MOUSE_BUTTON_LEFT;clear_press.pressed=true;Input.parse_input_event(clear_press);Input.flush_buffered_events()
		var clear_release:=InputEventMouseButton.new();clear_release.button_index=MOUSE_BUTTON_LEFT;Input.parse_input_event(clear_release);Input.flush_buffered_events()
		var clear_deadline:=Time.get_ticks_msec()+5000
		while (inventory.get_revision()==clear_revision or not game.world_attack.pending.is_empty()) and Time.get_ticks_msec()<clear_deadline:await process_frame
		print("TERRAIN_COVER_CONTACT ",JSON.stringify({"identity":blocker.id,"wear_published":inventory.get_revision()>clear_revision,"opening":opening}))
		if inventory.get_revision()==clear_revision:break
	check(not floor_hit.is_empty(),"normal terrain mining identifies an exposed actual scene surface inside tool reach")
	if floor_hit.is_empty():return
	await aim_gather(game,floor_hit.position)
	print("TERRAIN_INPUT_POSE ",JSON.stringify({"kind":game.world_attack.target().get("kind","miss"),"origin":str(game.camera.global_position),"direction":str(-game.camera.global_basis.z),"goal":str(floor_hit.position)}))
	var origin:=Vector3i(floor_hit.position.floor())-Vector3i(2,2,2);var state:Dictionary=game.terrain.backend.native.field_patch_state()
	var before:PackedByteArray=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
	var excavated:=terrain_yield_count(inventory);var slot:int=game.player_hud.active_slot;var wear:int=inventory.snapshot().slots[slot].wear
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;Input.parse_input_event(release);Input.flush_buffered_events()
	deadline=Time.get_ticks_msec()+25000;var after:=before
	while Time.get_ticks_msec()<deadline:
		state=game.terrain.backend.native.field_patch_state();after=game.terrain.backend.native.capture_field_patch(origin,Vector3i(5,5,5),state.revision,state.epoch)
		if after!=before and not game.terrain.pending_edit and terrain_yield_count(inventory)>excavated:break
		await process_frame
	print("TERRAIN_NATIVE_RESULT ",JSON.stringify({"field_changed":after!=before,"pending":game.terrain.pending_edit,"yield_before":excavated,"yield_after":terrain_yield_count(inventory),"wear_before":wear,"wear_after":inventory.snapshot().slots[slot].wear}))
	check(after!=before and not game.terrain.pending_edit and terrain_yield_count(inventory)>excavated and inventory.snapshot().slots[slot].wear==wear+1,"normal pickaxe contact changes actual shared terrain and rewards only its initiating profile after asynchronous native publication")
	if after==before or terrain_yield_count(inventory)<=excavated:return
	var facts:={"ground_id":selected.id,"origin":[origin.x,origin.y,origin.z],"field":after.hex_encode().sha256_text()}
	var text:=JSON.stringify(facts);check(text.length()<1024,"natural gathering observation contains only bounded identity, coordinates and hash")
	if text.length()<1024:FileAccess.open(path,FileAccess.WRITE).store_string(text)

func held_key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.keycode=code;event.pressed=pressed;Input.parse_input_event(event);Input.flush_buffered_events()
func tree_gathering_proof(profiles:RefCounted,game:Node,fixture:Dictionary,resumed:bool)->void:
	var identity:int=fixture.get("tree_id",0)
	check(identity>0,"normal hatchet proof identifies an existing natural tree")
	if identity<=0:return
	if resumed:
		check(game.ecosystem.harvest_state.contains(identity) and not game.vegetation.renderer.roots.has(identity) and game.vegetation.trunk_collision.get_instance(identity).is_empty(),"fresh downloaded client preserves the harvested tree's exact native exclusion without regrowing its mesh or collider")
		return
	var point:=Vector3(fixture.tree_target[0],fixture.tree_target[1],fixture.tree_target[2]);var deadline:=Time.get_ticks_msec()+12000
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED;play_key(KEY_2)
	for attempt in 4:
		deadline=Time.get_ticks_msec()+12000
		held_key(KEY_W,true)
		while Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()>2.0 and Time.get_ticks_msec()<deadline:
			var toward:Vector3=point-game.player.global_position;game.yaw=atan2(-toward.x,-toward.z);game.pitch=0;game.camera.rotation.x=0;await process_frame
		held_key(KEY_W,false)
		await movement_fence(game)
		if Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=2.8:break
	check(Vector2(game.player.global_position.x-point.x,game.player.global_position.z-point.z).length()<=2.8,"normal replicated movement reaches actual settled hatchet range after authority acknowledges its release")
	await aim_gather(game,point+Vector3.UP*1.2)
	var aimed:Dictionary=game.world_attack.target()
	print("HATCHET_INPUT_TARGET ",JSON.stringify({"kind":aimed.get("kind","miss"),"id":aimed.get("id",0),"expected":identity,"position":str(game.player.global_position)}))
	check(aimed.get("kind")=="tree" and aimed.get("id")==identity,"normal hatchet input actually aims at the intended live trunk after movement settles")
	if aimed.get("kind")!="tree" or aimed.get("id")!=identity:return
	var inventory:RefCounted=game.player_hud.inventory;var wood_before:=0;var slot:int=game.player_hud.active_slot;var wear_before:int=inventory.snapshot().slots[slot].wear
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==102:wood_before+=int(row.count)
	check(game.equipped_tool==2 and inventory.snapshot().slots[slot].item==2,"normal belt equips the initiating profile's actual hatchet")
	for strike in 6:
		if game.ecosystem.harvest_state.contains(identity):break
		await aim_gather(game,point+Vector3.UP*1.2)
		var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
		var release:=InputEventMouseButton.new();release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
		deadline=Time.get_ticks_msec()+4000
		while not game.world_attack.pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
		for frame in 4:await physics_frame
	deadline=Time.get_ticks_msec()+15000
	while (not game.ecosystem.harvest_state.contains(identity) or game.vegetation.renderer.roots.has(identity) or not game.vegetation.trunk_collision.get_instance(identity).is_empty()) and Time.get_ticks_msec()<deadline:await process_frame
	check(game.ecosystem.harvest_state.contains(identity) and not game.vegetation.renderer.roots.has(identity) and game.vegetation.trunk_collision.get_instance(identity).is_empty(),"normal host-authoritative hatchet depletion reaches the actual client forest mesh and collider through the native journal")
	var wood_after:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==102:wood_after+=int(row.count)
	check(wood_after>wood_before and inventory.snapshot().slots[slot].wear>wear_before,"actual initiating inventory receives wood and native hatchet wear without a host grant")

func entry_player_proof(service:RefCounted,game:Node,dedicated:bool=false)->void:
	var baseline:=false;var avatars:=0;var separated:=true;var poses:Array=[]
	for row:Dictionary in service._sources.values():
		var source:RefCounted=row.source
		if source.native_owner==null or not source.native_owner.is_class("NativePlayerReplica"):continue
		baseline=source.native_owner.actor_state(service.entity).get("baseline",false)
		poses.append({"kind":"local","position":str(game.player.global_position),"baseline":baseline})
		for avatar:Node3D in source._avatars.values():
			var visual:Node3D=instance_from_id(avatar.get_meta("_tf_player_visual",0))
			if visual==null:continue
			avatars+=1
			poses.append({"kind":"remote","position":str(visual.global_position)})
			if Vector2(visual.global_position.x-game.player.global_position.x,visual.global_position.z-game.player.global_position.z).length()<.8 and absf(visual.global_position.y-game.player.global_position.y)<1.8:separated=false
	print("PRODUCTION_ENTRY_POSES ",JSON.stringify(poses))
	check(baseline,"normal Join reaches playable state with the actual authoritative local player baseline")
	if dedicated:check(avatars==0,"one-client dedicated proof has no phantom local authority avatar")
	else:check(avatars>0 and separated,"normal entry shows a distinct remote player outside the local camera/body capsule")

func verify_live_replay(config:Dictionary,service:RefCounted,game:Node)->void:
	# This file contains expected hashes only. It never supplies installable world
	# records: actual native state arrives solely over the original game connection.
	for phase in [1,2]:
		var deadline:=Time.get_ticks_msec()+90000;var oracle:Dictionary={}
		while Time.get_ticks_msec()<deadline and service.mode=="joined":
			if FileAccess.file_exists(config.replay_oracle):
				var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(config.replay_oracle))
				if value is Dictionary and value.get("phase")==phase:oracle=value
			if not oracle.is_empty() and service._view_ready and service._world_source.cursor()>=int(oracle.cursor) and service._world_joins[1].history.status().get("cursor",-1)>=int(oracle.cursor):break
			await process_frame
		check(not oracle.is_empty() and service.mode=="joined" and service._view_ready and service._world_source.cursor()>=int(oracle.get("cursor",2147483647)) and service._world_joins[1].history.status().get("cursor",-1)>=int(oracle.get("cursor",2147483647)),"actual world publication and same-stream acknowledgment complete replay phase "+str(phase))
		if oracle.is_empty() or service.mode!="joined":return
		var native:RefCounted=game.terrain.backend.native;var state:Dictionary=native.field_patch_state()
		var origin:=Vector3i(int(oracle.origin[0]),int(oracle.origin[1]),int(oracle.origin[2]));var size:=Vector3i(int(oracle.size[0]),int(oracle.size[1]),int(oracle.size[2]))
		var field:PackedByteArray=native.capture_field_patch(origin,size,state.revision,state.epoch)
		var cubes:PackedByteArray=native.capture_cube_patch(origin,size,state.revision,state.epoch)
		check(not field.is_empty() and field.hex_encode().sha256_text()==oracle.field,"actual client density and material bytes match the edited host "+str(phase))
		check(not cubes.is_empty() and cubes.hex_encode().sha256_text()==oracle.cubes,"actual client block bytes match the edited host "+str(phase))
		check(game.ecosystem.harvest_state.capture_storage_snapshot().hex_encode().sha256_text()==oracle.trees and game.ground_cover.removed.capture_storage_snapshot().hex_encode().sha256_text()==oracle.ground,"actual client tree and ground exclusions match the same committed host terrain consequences "+str(phase))
		var water_ok:bool=not oracle.water.is_empty()
		for row:Array in oracle.water:
			var packet:PackedByteArray=game.lakes.water.capture_region_snapshot(Vector3i(int(row[0]),int(row[1]),int(row[2])))
			var matches:bool=not packet.is_empty() and packet.hex_encode().sha256_text()==row[3] and packet.decode_u64(16)==int(row[4])
			if not matches:print("LIVE_REPLAY_WATER_DIFFERENCE ",JSON.stringify({"phase":phase,"coordinate":row.slice(0,3),"expected_ml":row[4],"actual_ml":packet.decode_u64(16) if not packet.is_empty() else -1,"expected_hash":row[3],"actual_hash":packet.hex_encode().sha256_text() if not packet.is_empty() else "unowned_or_unavailable"}))
			water_ok=water_ok and matches
		check(water_ok,"actual client edited water records and quantities match the host "+str(phase))
		var point:=Vector3(oracle.point[0],oracle.point[1],oracle.point[2])
		var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*8,point-Vector3.UP*12,1))
		check(not hit.is_empty() and absf(hit.position.y-float(oracle.floor))<.001,"actual client shoreline collider matches the published host "+str(phase))
		check(game.lakes.session_projection and not game.terrain.pending_edit,"downloaded client stays a non-simulating water projection after replay "+str(phase))
		check(game.lakes.water.runtime_state().settling_regions==0 and not game.lakes._local_response_pending,"projection publication never queues a local quantity settlement "+str(phase))
		FileAccess.open(String(config.replay_oracle)+".ack"+str(phase),FileAccess.WRITE).store_string("observed")
		print("LIVE_REPLAY_CLIENT phase=",phase," cursor=",service._world_source.cursor())

func cancel_download(loader:Node,preparing:bool=false)->void:
	var browser:Node=current_scene
	var deadline:=Time.get_ticks_msec()+120000
	var partial:=false
	while loader._joining_service!=null and Time.get_ticks_msec()<deadline:
		var service:RefCounted=loader._joining_service
		if preparing and service._adapter()!=null and service._adapter().actor>0:
			partial=true
			check(service.entity==0 and service._sources.is_empty() and loader._public_cache==null,"authenticated preparing join has no actor, scene sources or public cache")
			break
		if service.mode=="world_downloading" and service._world_joins.has(1):
			var flow:Node=service._world_joins[1].flow
			if flow!=null and flow.status().get("received_bytes",0)>0:
				partial=true
				check(service.entity==0 and service._sources.is_empty(),"partial download has no native player or scene simulation binding")
				break
		if loader._public_cache!=null or not loader.last_error.is_empty():break
		await process_frame
	check(partial,"cancellation occurs after authentication while checkpoint preparation waits" if preparing else "cancellation occurs after actual public bytes arrive and before cache/scene admission")
	loader.cancel_public_join()
	deadline=Time.get_ticks_msec()+20000
	while (loader._joining_context!=null or loader._public_closing) and Time.get_ticks_msec()<deadline:await process_frame
	check(loader._joining_context==null and loader._joining_service==null and loader._public_cache==null and not loader._public_closing,"normal Cancel drains the transfer/context and releases cache ownership")
	for i in 8:await process_frame
	check(current_scene==browser and current_scene.scene_file_path=="res://demo/worlds.tscn" and not loader.transitioning,"a cancelled background operation cannot open an unowned scene after returning to the browser")
	check(not DirAccess.dir_exists_absolute("user://worlds"),"cancelled transfer creates no personal world or host-save copy")
	print("COOP_CANCEL_CLIENT assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func local_view_control(loader:Node,config:Dictionary)->void:
	# Attribution only: the original local generation-view branch, no public
	# cache or session. The source remains an explicit immutable fixture.
	var configure:=func(node:Node):
		if node.scene_file_path!="res://demo/world.tscn":return
		node.terrain.storage_directory=String(config.source).get_base_dir()
		node.terrain.storage_cache_path=String(config.owned).path_join("local_derived")
		node.terrain.backend.generation_view=true
		node.terrain.backend.generation_identity=String(config.identity).hex_decode()
		node.terrain.backend.disk_cache.byte_limit=8*1024*1024
		node.package_install_root=String(config.owned).path_join("addons")
		node.package_staging_root=String(config.owned).path_join("package_work")
	node_added.connect(configure)
	var opened:bool=await loader.open_world(PackedStringArray(["--","--world-slot="+config.slot,"--snapshot-readonly","--session-view","--gameplay-construction","--ground-cover","--actors"]))
	node_added.disconnect(configure)
	check(opened,"baseline opens the actual local readonly scene through the persistent loader")
	var game:Node=current_scene;var deadline:=Time.get_ticks_msec()+120000
	while is_instance_valid(game) and game.loading_active and game.terrain.latest_error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	check(is_instance_valid(game) and not game.loading_active and game.terrain.backend.public_cache==null and loader._joining_service==null,"baseline reaches ordinary local play without transfer/cache/session ownership")
	if is_instance_valid(game):
		game.player_view.entry.finish();game.shutdown_requested=true;game._cancel_edit_input();game._clear_motion()
		check(await game.terrain.shutdown_after_edits(),"baseline drains original readonly terrain lifecycle")
		loader._return_to_world_browser()
	await process_frame;await process_frame;await process_frame;await process_frame
	print("LOCAL_VIEW_CONTROL assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
