# SPDX-License-Identifier: 0BSD
extends SceneTree
## A disposable E2 interior. Use the actual shop body, UI, movement and
## navigator without loading an island or changing any saved preferences.
const ShopUI = preload("res://addons/player_runtime/trader_panel.gd")
const Trade = preload("res://addons/player_runtime/trader_inventory.gd")
const Civic = preload("res://addons/structures/civic_catalog.gd")

class Shop extends "res://addons/player_runtime/trader_world.gd":
	func _ready() -> void:
		set_process(false)

class Island extends Node3D:
	var terrain := {"world_ready":true,"pending_edit":false}
	var world_vehicle := {"driving":false,"passenger":null,"fleet_enabled":true}
	var player_view := {"selection":null,"entry":{"active":false}}
	var destination_guide := {"destination":{}}
	var player_hud := {"inventory_open":false,"inventory":Trade.make_inventory(),"enabled":true}
	var player := CharacterBody3D.new()
	var camera := Camera3D.new()
	var structures := preload("res://addons/structures/structures_world.gd").new()
	var motion_driver:RefCounted
	var session_menu = self
	var quests = self
	var store = self
	var loading_active := false
	var shutdown_requested := false
	var fly := false
	var app_focused := true
	var collision_ready := true
	func _actor_collision_ready(_bounds:AABB) -> bool: return collision_ready
	func _clear_motion() -> void: pass
	func visible_ui() -> bool: return false
	func pauses_world() -> bool: return false
	func talk() -> void: pass
	func snapshot() -> Dictionary: return {"introduction":0}

var game := Island.new()
var shop := Shop.new()
var checks := 0
var failures := 0
var folder := ""
var greeting := ShopUI.counter_enabled()

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	for arg:String in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
	run.call_deferred()

func check(ok:bool,what:String) -> bool:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",what)
	return ok

func setup() -> bool:
	root.add_child(game)
	var world := game.structures
	game.add_child(world)
	if not check(world.prepare(),"structure storage ready"):return false
	for module:String in ["furniture_catalog","pack_registry","storage_catalog","door_catalog","window_catalog"]:
		load("res://addons/structures/"+module+".gd").register(world)
	var asset:Resource=Civic.asset(0)
	var placer:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var result:Dictionary=placer.place(world.blocks,asset,Vector3i.ZERO,0,world.model_collections(),[])
	if not check(result.get("ok",false),"native shop placement"):return false
	shop.anchor=asset.get_meta("trader_anchor").origin
	world.blocks.set_focus(shop.anchor)
	world.blocks.set_collision_radius(45)
	world.blocks.flush_bakes()
	world.set_model_focus(shop.anchor)
	var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement")
	motor.configure_body(game.player)
	game.add_child(game.player)
	game.player.position=Vector3(6.0 if "--counter-centered" in OS.get_cmdline_user_args() else 7.10,1,11.02)
	game.player.add_child(game.camera)
	game.camera.position=Vector3.UP*1.68
	game.camera.look_at(shop.anchor+Vector3.UP*1.45)
	game.add_child(shop)
	shop.game=game
	shop.add_child(shop.ui)
	var ride=shop.ride
	ride.game=game
	ride.host=shop
	ride.store=ClassDB.instantiate("NativeTraderRideState")
	ride.state=ride.store.snapshot()
	ride.navigator=ClassDB.instantiate("NativeActorNavigator")
	game.add_child(ride.navigator)
	ride.navigator.configure(1)
	ride.motor=ClassDB.instantiate("NativePlayerMovement")
	ride.motor.set_step_radius(.34)
	if greeting:shop.ui.closed.connect(ride.leave_counter)
	shop._prepare_appearance()
	return true

func open() -> bool:
	game.player_hud.inventory_open=false
	var eye:=game.camera.global_position
	var ray:Dictionary=game.structures.blocks.raycast_scene(eye,eye-game.camera.global_basis.z*3,15,[game.player.get_rid()])
	return shop.try_open(ray)

func advance(ticks:int) -> void:
	for tick in ticks:
		await physics_frame
		shop.ride._physics_process(1.0/60)
		if tick%15==0:shop._process(.25)

func run() -> void:
	if not setup():finish();return
	await physics_frame
	await physics_frame
	shop._process(.25)
	await physics_frame
	await physics_frame
	if not check(is_instance_valid(shop.actor),"ordinary shopkeeper activates on supported floor"):finish();return
	var home:=shop.anchor
	var who:int=shop.actor.get_instance_id()
	var camera:=game.camera.global_transform
	var fov:=game.camera.fov
	var before:PackedByteArray=shop.ride.capture()
	var initial_memory:=OS.get_static_memory_usage()
	var initial_objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	shop.ride.navigator.set_query_profiling(true)
	if not check(open(),"a standing customer opens the counter with an ordinary three metre ray"):finish();return
	await advance(70)
	var position:Vector3=shop.actor.global_position
	print("GREETING ",home," -> ",position," separation ",game.player.position.distance_to(position))
	print("OPEN 70 ticks memory_delta=",OS.get_static_memory_usage()-initial_memory," peak=",OS.get_static_memory_peak_usage()," objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-initial_objects," motion=",shop.ride.navigator.take_motion_profile())
	check(shop.ui.opened and shop.reachable() and shop.actor.get_instance_id()==who,"same reachable body during the conversation")
	check(game.camera.global_transform==camera and game.camera.fov==fov,"conversation never moves the player or changes the lens")
	check(shop.anchor==home and shop.ride.capture()==before,"conversation does not change the stored home or ride snapshot")
	check(shop.ride._walk_profile==2,"full standing human clearance on the conversation and boarding walker")
	if greeting:
		var toward:Vector3=game.player.position-position
		toward.y=0
		check(toward.length()<2.05 and position.distance_to(home)>1.0,"approach reduces distance without entering the tables")
		check(shop.actor.global_basis.z.dot(toward.normalized())>.99,"clerk faces the customer")
	else:
		check(position==home,"original shop stays at the published anchor")
	shop.ui.close()
	await advance(100)
	check(shop.actor.global_position.distance_to(home)<.2 and not shop.ride.counter_origin.is_finite(),"return to the same counter after closing")
	if greeting:
		check(open(),"reopen from the same standing position")
		await advance(10)
		shop.ui.close()
		await advance(100)
		check(shop.actor.global_position.distance_to(home)<.2,"closing mid-step cancels approach and walks back")
		game.motion_driver=RefCounted.new()
		shop.ride.greet(game.player.position)
		check(not shop.ride.counter_origin.is_finite(),"shared world cannot be steered by a local conversation")
		game.motion_driver=null
		shop.ride.state.phase=shop.ride.BOARDING
		shop.ride.greet(game.player.position)
		check(not shop.ride.counter_origin.is_finite(),"an active ride retains movement ownership")
		shop.ride.state.phase=shop.ride.IDLE
		var point:=shop.actor.global_position
		game.collision_ready=false
		shop.ride.greet(game.player.position)
		for tick in 10:
			await physics_frame
			shop.ride._physics_process(1.0/60)
		check(shop.actor.global_position==point,"no movement while collision readiness is withheld")
		shop.ride.end_greeting()
		game.collision_ready=true
	check(not shop.reachable_from(Vector3(6,2.45,5.4),game.player),"the stockroom wall still blocks a nearby customer")
	await check_booking_route()
	finish()

func check_booking_route() -> void:
	# Keep the driving fixture separate. A reservation for an existing car
	# exercises the real handoff and the interior part of the boarding route.
	var ride = shop.ride
	var door := Vector3(6.5,1,15.2)
	var later := Vector3(6.5,1,31.5)
	var furnished:Resource=Civic.asset(0)
	var entrance:Vector3=furnished.get_meta("site_entrance")
	var shell:Resource=ride.shop_shell
	check(not shell.has_meta("homestead_furnishings") and shell==ride.shop_shell,"ride lookups reuse the unfurnished shell")
	check(shell.get_meta("site_entrance")==entrance and shell.get_meta("trader_anchor")==furnished.get_meta("trader_anchor") and shell.placement_bounds(Vector3i.ZERO,0)==furnished.placement_bounds(Vector3i.ZERO,0),"same authored entrance, anchor and door permission bounds")
	var offer:={"id":33,"title":"Hill","fare":7,
		"outbound":PackedVector3Array([entrance,later]),
		"return_route":PackedVector3Array([later,entrance])}
	if not check(open(),"open a conversation before booking"):return
	await advance(70)
	var start:=shop.actor.global_position
	check(not ride._book_offer(offer).ok and shop.ui.opened and shop.actor.global_position==start,"a denied booking keeps the conversation intact")
	var bag:RefCounted=game.player_hud.inventory
	bag.grant(601,24,bag.snapshot().revision)
	ride.state.vehicle=7
	if not check(ride._book_offer(offer).ok and ride.state.phase==ride.BOARDING,"book an existing vehicle through the counter"):return
	check(not ride.counter_origin.is_finite() and not shop.ui.opened and ride.state.driver_position==start and ride.state.home==shop.anchor,"boarding starts at the same body and keeps the home anchor")
	check(ride.shop_approach.is_equal_approx(entrance) and Trade.count(bag,601)==24,"booking preserves the published exit and collects no fare")
	# The interior has no generated ground beyond the door. Exercise the
	# same navigator in both directions, stopping just inside the entrance.
	for target:Vector3 in [door,shop.anchor]:
		ride.boarding_goal=target
		ride.shop_approach=target
		ride.last_walk_point=Vector3.INF
		ride.no_progress=0
		ride.navigator.take_motion_profile()
		var ticks:=0
		var micros:=0
		for i in 640:
			await physics_frame
			var t:=Time.get_ticks_usec()
			ride._walk(1./60)
			micros+=Time.get_ticks_usec()-t
			ticks+=1
			if not ride.shop_approach.is_finite():break
		print("COUNTER ROUTE ",target," reached ",shop.actor.position," state ",ride.walk_status," ticks ",ticks," us ",micros)
		print("MOTION ",ride.navigator.take_motion_profile())
		if not check(ride.walk_status=="arrived" and shop.actor.position.distance_to(target)<.38,"clear interior walk to "+str(target)):return
		ride.navigator.remove_agent(1)

func finish() -> void:
	shop.ui.close()
	if not shop.ui.is_inside_tree():shop.ui.free()
	shop.ride.free()
	if not shop.is_inside_tree():shop.free()
	game.free()
	print("TRADER_COUNTER_WALK checks=",checks," failures=",failures)
	quit(1 if failures else 0)
