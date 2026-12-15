# SPDX-License-Identifier: 0BSD
extends "res://tests/coop_addons.gd"
## The ordinary gameplay proof uses the actual impaired ENet connection first.
## Then exhaust input history, recover on that connection and retain private data.
func start_link(config:Dictionary)->void:
	if config.get("fault_phase","bootstrap")=="gameplay":
		if not publish_fault_control(config,"fault_profile_0.json",config.fault_settings):return
		# The shaper checks its bounded control files every20ms. No state grant
		# or protocol mutation: start ordinary input only after the link switches.
		await create_timer(.1).timeout

func verify_live_replay(config:Dictionary,service:RefCounted,game:Node)->void:
	await super.verify_live_replay(config,service,game)
	await recover_input(service,game,config)

func profile_proof(service:RefCounted,game:Node,config:Dictionary)->void:
	await start_link(config)
	if config.get("live_replay",false):
		var hud:Control=game.session_menu.server_hud
		check("RTT" in hud._command("net") and "installed" in hud._command("sync") and "FPS" in hud._command("perf") and "Pending" in hud._command("pending"),"joined guest can inspect real transport, view, frame and action state")
		check("Core matches" in hud._command("version"),"both independent game processes report matching libraries and gameplay scripts")
		check("queued" in hud._command("report shoreline check"),"a private diagnostic report queues on the real guest link")
	await super.profile_proof(service,game,config)

	if not config.get("live_replay",false):await recover_input(service,game,config)

func recover_input(service:RefCounted,game:Node,config:Dictionary)->void:
	if not config.get("fault_blackout",true):return
	if failures>0 or service.mode!="joined":return
	var inventory:PackedByteArray=game.player_hud.inventory.capture_storage_snapshot()
	var equipment:PackedByteArray=game.player_hud.equipment.capture_storage_snapshot()
	var progression:PackedByteArray=game.player_hud.progression.capture_storage_snapshot()
	var old_view:int=service.view;var identity:=Vector3i(service.principal,service.entity,service.generation)
	var adapter:RefCounted=service._adapter();var epoch:int=adapter.epoch
	if not publish_fault_control(config,"fault_blackout.json",{"up_msec":2700}):return
	game.session_menu.set_open(false);game.app_focused=true;Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	held_key(KEY_W,true)
	for tick in 180:await physics_frame
	held_key(KEY_W,false)
	var deadline:=Time.get_ticks_msec()+15000
	while adapter.connected() and not (service.mode=="joined" and service.view>old_view and service._view_ready) and Time.get_ticks_msec()<deadline:await process_frame
	check(service.mode=="joined" and service.view>old_view and service._view_ready and service._adapter()==adapter and adapter.epoch==epoch and Vector3i(service.principal,service.entity,service.generation)==identity,"actual input blackout recovers a fresh fenced view on the same connection, player generation and authority epoch")
	if service.mode=="joined":await movement_fence(game)
	check(game.player_hud.inventory.capture_storage_snapshot()==inventory and game.player_hud.equipment.capture_storage_snapshot()==equipment and game.player_hud.progression.capture_storage_snapshot()==progression,"world/input resynchronization retains exact private inventory, equipment and earned progression without starter refill")
	publish_fault_control(config,"fault_restore.json",{})

func publish_fault_control(config:Dictionary,name:String,value:Dictionary)->bool:
	# The UDP shaper reads concurrently; publish only a closed complete record.
	var path:=String(config.fault_control).path_join(name);var temporary:=path+".pending"
	var file:=FileAccess.open(temporary,FileAccess.WRITE)
	if file==null:check(false,"owned fault control can be prepared");return false
	file.store_string(JSON.stringify(value));file.close()
	var published:bool=DirAccess.rename_absolute(temporary,path)==OK
	check(published,"owned raw UDP fault control publishes atomically: "+name)
	return published
