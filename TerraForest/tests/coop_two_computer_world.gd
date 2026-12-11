# SPDX-License-Identifier: 0BSD
extends SceneTree
## Human-operated physical-device harness. It observes normal controls, never
## grants inventory, generates islands or supplies gameplay/network outcomes.
var config:Dictionary={}
var game:Node
var loader:Node
var service:RefCounted
var closing:=false
var capture_count:=0
var last_sample:=0
var events:Array=[]
var saves:Array=[]
var frame_count:=0
var frame_max_usec:=0
var frame_hist:=PackedInt32Array()
var last_frame:=0
var last_f9:=false
var observed_scene:Node
var observed_port:RefCounted
var last_cursor:=-1
var last_request:=0
var request_started:Dictionary={}
var seen_routes:Array=[]
var seen_worlds:Array=[]
var pending_input:Dictionary={}
var pending_body:Dictionary={}
var input_sequence:=0
var drawn_cursor:=-1
var last_snapshot:Dictionary={}
var control:PacketPeerUDP
var control_nonce:=""
var last_phase:=""

class InputProbe extends Node:
	var tree:WeakRef
	func _input(input:InputEvent)->void:
		var target:MainLoop=tree.get_ref()
		if target!=null:target.note_input(input)

func _initialize()->void:call_deferred("run")
func event(kind:String,facts:Dictionary={})->void:
	if JSON.stringify(facts).to_utf8_buffer().size()>512:facts={"request":facts.get("request",0),"principal":facts.get("principal",0),"fields_truncated":true}
	if events.size()>=48:events.pop_front()
	events.append({"kind":kind,"local_usec":Time.get_ticks_usec(),"facts":facts})
func sha(bytes:PackedByteArray)->String:
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish().hex_encode()
func atomic_json(path:String,value:Dictionary)->bool:
	var bytes:=JSON.stringify(value).to_utf8_buffer()
	if bytes.size()>48*1024:return false
	var file:=FileAccess.open(path+".next",FileAccess.WRITE)
	if file==null:return false
	file.store_buffer(bytes);file.close()
	return DirAccess.rename_absolute(path+".next",path)==OK
func fail(reason:String)->void:
	closing=true
	atomic_json(String(config.get("facts","")),{"schema":1,"error":reason,"closed":false})
	push_error(reason);quit(2)
func run()->void:
	var path:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--physical-config="):path=argument.trim_prefix("--physical-config=")
	if path.is_empty() or FileAccess.get_file_as_bytes(path).size()>4096:quit(2);return
	var value:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not value is Dictionary:quit(2);return
	config=value
	config.owned=OS.get_environment("APPDATA").replace("\\","/")
	if config.role!="client":config.source=OS.get_environment("TF_PHYSICAL_SOURCE");OS.set_environment("TF_PHYSICAL_SOURCE","")
	if not OS.get_user_data_dir().replace("\\","/").begins_with(String(config.owned).replace("\\","/")):fail("Independent userdata was not established before startup");return
	if config.role not in ["host","client","dedicated"]:fail("Unknown physical-test role");return
	frame_hist.resize(4097);frame_hist.fill(0)
	root.title="M07 physical check — "+String(config.role)
	auto_accept_quit=false;root.close_requested.connect(finish)
	process_frame.connect(observe_frame)
	var probe:=InputProbe.new();probe.tree=weakref(self);root.add_child(probe)
	RenderingServer.frame_post_draw.connect(observe_draw)
	loader=preload("res://addons/world_runtime/world_session.gd").obtain(self)
	loader.session_cache_directory=String(config.owned).path_join("cache")
	node_added.connect(configure_cache)
	if config.role=="client":
		if DirAccess.dir_exists_absolute("user://worlds"):fail("Client userdata unexpectedly contains personal worlds");return
		if change_scene_to_file("res://demo/worlds.tscn")!=OK:fail("Normal world browser could not open")
		return
	if config.role=="dedicated":
		game=preload("res://addons/world_runtime/game_authority.gd").new();root.add_child(game);current_scene=game
	else:
		ProjectSettings.set_setting("terraforest/session_arguments",PackedStringArray(["--world-slot="+String(config.slot),"--gameplay-construction","--ground-cover","--actors"]))
		game=load("res://demo/world.tscn").instantiate()
	game.terrain.storage_directory=String(config.owned).path_join("worlds")
	game.terrain.storage_cache_path=String(config.owned).path_join("derived")
	game.terrain.backend.storage_base_path=config.source
	game.terrain.backend.storage_base_identity=String(config.identity).hex_decode()
	game.terrain.backend.disk_cache.byte_limit=8*1024*1024
	game.package_install_root=String(config.owned).path_join("addons")
	game.package_staging_root=String(config.owned).path_join("package_work")
	game.object_mod_config=String(config.owned).path_join("mods.cfg")
	if config.role=="dedicated":
		if not await game.open(config.slot,PackedByteArray(),false,String(config.owned).path_join("derived")):fail("Data authority could not open the admitted overlay");return
	else:root.add_child(game);current_scene=game
	var deadline:=Time.get_ticks_msec()+120000
	while is_instance_valid(game) and (not game.startup_complete or game.loading_active) and Time.get_ticks_msec()<deadline:await process_frame
	if not is_instance_valid(game) or not game.startup_complete or game.loading_active or not game.terrain.world_ready:fail("Protected fixture did not reach ordinary world readiness");return
	if config.role=="dedicated":
		bind_scene(game)
		if service==null:fail("Data authority has no installed game session service");return
		var hosted:Dictionary=service.host_world(root,int(config.port),3,String(config.bind))
		if not hosted.get("ok",false):fail("Data authority could not bind its requested address");return
		var invites:Array=[]
		for i in 2:
			var granted:Dictionary=service.grant_player()
			if not granted.get("ok",false):fail("Data authority could not reserve its two player slots");return
			invites.append(granted.token)
		# Only the local controller receives invitations. They are never printed,
		# written to facts, screenshots, logs or retained config files.
		control=PacketPeerUDP.new();control.bind(0,"127.0.0.1");control.set_dest_address("127.0.0.1",int(config.control_port))
		control_nonce=OS.get_environment("TF_PHYSICAL_CONTROL")
		control.put_packet(JSON.stringify({"nonce":control_nonce,"invites":invites}).to_utf8_buffer())
		invites.clear();OS.set_environment("TF_PHYSICAL_CONTROL","")
	event("fixture_ready",{"writable_overlay":true,"generated":false})
	if int(config.get("smoke_seconds",0))>0:
		await create_timer(int(config.smoke_seconds)).timeout;await finish()

func configure_cache(node:Node)->void:
	if node.scene_file_path=="res://demo/world.tscn":node.terrain.backend.disk_cache.byte_limit=8*1024*1024

func bind_scene(scene:Node)->void:
	if scene!=observed_scene:observed_scene=scene;service=null;observed_port=null
	if scene==null or scene.get("package_context")==null or scene.get("terrain")==null:
		if loader!=null and loader._joining_service!=null:service=loader._joining_service
		return
	for provider:Dictionary in scene.package_context.packages.entries("game.session"):service=provider.value
	if not scene.terrain.save_completed.is_connected(save_completed):scene.terrain.save_completed.connect(save_completed)
	if service!=null and service._commands!=null and not service._commands.committed.is_connected(authority_committed):service._commands.committed.connect(authority_committed)
	for provider:Dictionary in scene.package_context.packages.entries("gameplay.profiles"):
		var profiles:RefCounted=provider.value
		if profiles._port!=null:
			observed_port=profiles._port
			if not observed_port.receipt.is_connected(receipt):observed_port.receipt.connect(receipt)
func scalars(value:Dictionary)->Dictionary:
	var result:Dictionary={}
	for key:Variant in value:
		if value[key] is int or value[key] is float or value[key] is bool:result[String(key)]=value[key]
	return result
func authority_committed(actor:int,operation:StringName,request:int,result:Dictionary)->void:
	event("authority_committed",{"principal":actor,"operation":String(operation),"request":request,"result":scalars(result)})
func receipt(request:int,result:Dictionary)->void:
	var facts:={"request":request,"result":scalars(result)}
	if request_started.has(request):facts.observed_request_to_receipt_usec=Time.get_ticks_usec()-int(request_started[request]);request_started.erase(request)
	event("private_receipt",facts)
func save_completed(ok:bool)->void:
	var facts:={"ok":ok,"local_usec":Time.get_ticks_usec()}
	if ok and is_instance_valid(observed_scene):
		var path:String=observed_scene.terrain.backend.save_path
		if FileAccess.file_exists(path):facts.root_sha256=sha(FileAccess.get_file_as_bytes(path))
	if saves.size()>=16:saves.pop_front()
	saves.append(facts)
func note_input(input:InputEvent)->void:
	var scene:Node=current_scene
	if closing or scene==null or scene.scene_file_path!="res://demo/world.tscn" or scene.loading_active or scene.session_menu.visible_ui() or scene.player_hud.inventory_open:return
	var movement:=false;var label:=""
	if input is InputEventKey and input.pressed and not input.echo:
		if input.physical_keycode in [KEY_W,KEY_A,KEY_S,KEY_D,KEY_SPACE,KEY_SHIFT,KEY_CTRL]:movement=true;label="movement"
		elif input.physical_keycode in [KEY_E,KEY_G]:label="interaction"
	elif input is InputEventMouseButton and input.pressed and input.button_index==MOUSE_BUTTON_LEFT:label="primary_action"
	if label.is_empty():return
	input_sequence+=1
	pending_input={"sequence":input_sequence,"software_entry_usec":Time.get_ticks_usec(),"kind":label}
	if movement:pending_body={"sequence":input_sequence,"software_entry_usec":pending_input.software_entry_usec,"position":scene.player.position}
func observe_draw()->void:
	if closing:return
	if not pending_input.is_empty():
		event("software_input_next_draw",{"sequence":pending_input.sequence,"kind":pending_input.kind,"elapsed_usec":Time.get_ticks_usec()-int(pending_input.software_entry_usec)})
		pending_input={}
	if service!=null and service._world_view_cursor!=drawn_cursor:
		drawn_cursor=service._world_view_cursor;event("committed_cursor_first_draw",{"cursor":drawn_cursor,"view":service.view,"last_request_observed":last_request})
func observe_frame()->void:
	if config.is_empty() or closing:return
	var now:=Time.get_ticks_usec()
	if last_frame>0:
		var elapsed:=now-last_frame;frame_count+=1;frame_max_usec=maxi(frame_max_usec,elapsed)
		var bucket:=mini(4096,elapsed/500);frame_hist[bucket]+=1
	last_frame=now
	var scene:Node=current_scene
	if scene!=observed_scene:bind_scene(scene)
	if not pending_body.is_empty():
		if scene!=null and scene.get("player")!=null and scene.player.position.distance_squared_to(pending_body.position)>.000001:
			event("software_input_first_body_change",{"sequence":pending_body.sequence,"elapsed_usec":now-int(pending_body.software_entry_usec)});pending_body={}
		elif now-int(pending_body.software_entry_usec)>500000:pending_body={}
	if observed_port!=null and observed_port.last_request!=last_request:
		last_request=observed_port.last_request
		if request_started.size()<64:request_started[last_request]=now
	if service!=null and service._world_view_cursor!=last_cursor:
		last_cursor=service._world_view_cursor;event("world_cursor",{"cursor":last_cursor,"view":service.view})
	if service!=null:
		var phase:String=str(service.get_instance_id())+":"+String(service.mode)
		if phase!=last_phase:last_phase=phase;event("session_phase",{"instance":str(service.get_instance_id()),"mode":service.mode})
	var f9:=Input.is_physical_key_pressed(KEY_F9)
	if f9 and not last_f9:capture()
	last_f9=f9
	if Time.get_ticks_msec()-last_sample>=1000:
		last_sample=Time.get_ticks_msec();bind_scene(current_scene);write_facts(false)
		if FileAccess.file_exists(String(config.stop)):finish.call_deferred()
		if config.role=="client" and int(config.get("smoke_seconds",0))>0 and Time.get_ticks_msec()>int(config.smoke_seconds)*1000:finish.call_deferred()
		if control!=null and control.get_available_packet_count()>0:
			var packet:=control.get_packet();var peer:=control.get_packet_ip()
			if peer=="127.0.0.1" and packet.size()<=4096:
				var request:Variant=JSON.parse_string(packet.get_string_from_utf8())
				if request is Dictionary and request.get("nonce","")==control_nonce and request.get("operation","")=="grant" and request.get("principal",-1) is int:
					var granted:Dictionary=service.grant_player(int(request.principal))
					control.put_packet(JSON.stringify({"nonce":control_nonce,"invitation":granted.get("token",""),"ok":granted.get("ok",false)}).to_utf8_buffer())
func snapshot()->Dictionary:
	var result:={"schema":1,"role":config.role,"local_usec":Time.get_ticks_usec(),"events":events.duplicate(true),"saves":saves.duplicate(true),"capture_count":capture_count,"frame_count":frame_count,"frame_max_usec":frame_max_usec,"frame_histogram_500usec":Array(frame_hist),"timing_scope":"Local software observations; request first seen within one process frame. World cursor/draw causality must be reviewed. No hardware-input or cross-device one-way latency claim."}
	var scene:Node=current_scene
	result.browser=scene!=null and scene.scene_file_path=="res://demo/worlds.tscn"
	result.personal_client_worlds=DirAccess.dir_exists_absolute("user://worlds") if config.role=="client" else false
	if service!=null:
		result.session={"service_instance":str(service.get_instance_id()),"mode":service.mode,"world":service.world_identity().hex_encode(),"epoch":str(service._adapter().epoch) if service._adapter()!=null else "0","principal":service.principal,"entity":service.entity,"generation":service.generation,"view":service.view,"cursor":service._world_view_cursor,"statistics":scalars(service._stats),"routes":[]}
		if not String(result.session.world).is_empty() and not result.session.world in seen_worlds:seen_worlds.append(result.session.world)
		var adapter:RefCounted=service._adapter()
		if adapter!=null and adapter._socket!=null:
			var peers:Array=adapter._peers.keys() if adapter._server else ([1] if adapter._socket.get_connection_status()==MultiplayerPeer.CONNECTION_CONNECTED else [])
			for peer:int in peers:
				var native:ENetPacketPeer=adapter._socket.get_peer(peer)
				if native!=null and native.is_active():
					var route:={"address":native.get_remote_address(),"port":native.get_remote_port()};result.session.routes.append(route)
					if not route in seen_routes and seen_routes.size()<16:seen_routes.append(route)
	if scene!=null and scene.get("terrain")!=null and scene.get("startup_complete") and scene.terrain.backend.native!=null:
		result.world={"ready":scene.terrain.world_ready,"readonly":scene.terrain.backend.readonly_snapshot,"temporary":scene.temporary_world,"loading":scene.loading_active,"terrain":scalars(scene.terrain.backend.native.residency_stats())}
		if scene.get("lakes")!=null:result.world.water=scalars(scene.lakes.statistics())
		if scene.get("player")!=null:
			result.body={"position":[scene.player.position.x,scene.player.position.y,scene.player.position.z],"grounded":scene.player.is_on_floor()}
			var inventory:RefCounted=scene.player_hud.inventory
			if inventory!=null:result.self_inventory_sha256=sha(inventory.capture_storage_snapshot())
	result.seen_worlds=seen_worlds.duplicate();result.seen_routes=seen_routes.duplicate(true)
	return result
func write_facts(closed:bool)->void:
	var result:Dictionary=last_snapshot.duplicate(true) if closed and not last_snapshot.is_empty() else snapshot()
	result.closed=closed;result.events=events.duplicate(true);result.saves=saves.duplicate(true)
	if not closed:last_snapshot=result.duplicate(true)
	if not atomic_json(config.facts,result):root.title="M07 observation output limit reached"
func capture()->void:
	var scene:Node=current_scene
	# A menu/browser can display invitations: capture only active gameplay.
	var budget:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(config.capture_budget))
	if int(budget.get("count",4))>=4 or scene==null or scene.scene_file_path!="res://demo/world.tscn" or scene.loading_active or scene.session_menu.visible_ui():return
	await RenderingServer.frame_post_draw
	if closing or not is_instance_valid(scene) or scene!=current_scene or scene.loading_active or scene.session_menu.visible_ui():return
	var picture:Image=root.get_texture().get_image()
	if picture.get_width()>1280:picture.resize(1280,roundi(picture.get_height()*1280.0/picture.get_width()),Image.INTERPOLATE_LANCZOS)
	var bytes:=picture.save_jpg_to_buffer(.55)
	if bytes.size()>192*1024:bytes=picture.save_jpg_to_buffer(.35)
	if bytes.size()>192*1024:return
	budget.count+=1;budget.bytes+=bytes.size()
	if int(budget.bytes)>768*1024 or not atomic_json(config.capture_budget,budget):return
	capture_count+=1;var prefix:=String(config.capture_prefix)+str(budget.count)
	FileAccess.open(prefix+".jpg",FileAccess.WRITE).store_buffer(bytes)
	atomic_json(prefix+".json",snapshot());event("capture",{"index":capture_count})
func finish()->void:
	if closing:return
	last_snapshot=snapshot()
	closing=true
	var scene:Node=current_scene
	if loader!=null and loader._joining_service!=null:
		await loader._cancel_public_join("Physical validation finished")
	elif scene!=null and scene.get("terrain")!=null:
		scene.shutdown_requested=true
		if scene.has_method("_cancel_edit_input"):scene._cancel_edit_input();scene._clear_motion();scene._close_journal()
		if not await scene.terrain.shutdown_after_edits():
			var codec:RefCounted=scene.terrain.backend.snapshot_codec
			event("shutdown_save_failed",{"publication_profile":scalars(codec.publication_profile()) if codec!=null and codec.has_method("publication_profile") else {}})
			write_facts(true)
			push_error("Physical validation shutdown save failed; owned evidence retained")
			quit(2);return
	write_facts(true)
	quit(0)
