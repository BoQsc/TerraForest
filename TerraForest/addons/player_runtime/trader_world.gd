# SPDX-License-Identifier: 0BSD
extends Node3D
## One shopkeeper; the ride service owns motion while away from the counter.
const Trade=preload("res://addons/player_runtime/trader_inventory.gd")
const Display=preload("human_display.gd")
const PanelUI=preload("res://addons/player_runtime/trader_panel.gd")
const Mouse=preload("res://addons/world_runtime/mouse_ownership.gd")
const PLACE=preload("res://addons/structures/civic_catalog.gd").MERCHANT_PLACE
var game:Node
var trader:=Trade.new()
var ui=PanelUI.create()
var actor:CharacterBody3D
var human:Node3D
var prepared_human:Node3D
var ride:=preload("res://addons/player_runtime/trader_ride.gd").new()
var anchor:=Vector3.INF
var remaining:=0.0
var prior_mouse:=Input.MOUSE_MODE_CAPTURED
var session_stock:RefCounted
var _introduced:WeakRef

func prepare(owner_game:Node,persistence:RefCounted)->bool:
	game=owner_game
	return trader.register_persistence(persistence) and ride.prepare(self,persistence)

func _ready()->void:
	add_child(ride);ui.ride=ride;ui.quests=game.quests;ui.hud=game.player_hud
	add_child(ui)
	ui.closed.connect(_closed)
	if PanelUI.counter_enabled():
		ui.closed.connect(ride.leave_counter)
	if ui.has_signal("looking"):
		ui.looking.connect(_counter_look)
		ui.look_motion.connect(_counter_motion)
	ui.traded.connect(func():game.terrain.changed_since_save=true;game.player_hud.refresh())
	game.generated_region.store.plan_changed.connect(_update_anchor)
	_update_anchor(game.generated_region.revision())
	_prepare_appearance()

func _prepare_appearance()->void:
	# One shopkeeper per world. Prepare its skin during loading and keep the
	# dormant visual owned by the world whenever the shop has no collision body.
	# Role appearance only. No goods are transferred from finite stock.
	prepared_human=Display.create(self,Display.WOVEN,game.player_view.selection)
	prepared_human.hide()
	prepared_human.process_mode=Node.PROCESS_MODE_DISABLED

func allowed()->bool:
	return game.app_focused and game.terrain.world_ready and not game.loading_active and not game.shutdown_requested and not game.terrain.pending_edit and not game.world_vehicle.driving and not game.fly and not game.session_menu.visible_ui()

func aimed(target:Dictionary)->bool:
	return is_instance_valid(actor) and actor.collision_layer!=0 and not target.is_empty() and target.get("collider")==actor

func reachable()->bool:
	if not allowed() or not is_instance_valid(actor):return false
	return reachable_from(game.camera.global_position,game.player)

func reachable_from(origin:Vector3,body:CharacterBody3D)->bool:
	if not is_instance_valid(actor) or not game.terrain.world_ready or game.terrain.pending_edit:return false
	var target:Vector3=actor.global_position+Vector3.UP*1.45
	var offset:=target-origin
	if offset.length_squared()<.000001:return false
	var hit:Dictionary=game.structures.blocks.raycast_scene(origin,origin+offset.normalized()*3,15,[body.get_rid()])
	return aimed(hit)

func try_open(target:Dictionary)->bool:
	if not aimed(target) or not allowed() or game.player_hud.inventory_open:return false
	if game.get("motion_driver")!=null and not ui.session_request.is_valid():return false
	if not ui.open_for(session_stock if session_stock!=null else trader,game.player_hud.inventory,reachable):return false
	if game.destination_guide.destination.get("meet_trader",false):game.destination_guide.clear()
	if not ui.session_request.is_valid():
		game.quests.talk();ui.refresh_quests()
		if PanelUI.counter_enabled() and ui.opened:ride.greet(game.player.global_position)
		if game.quests.store.snapshot().introduction in [2,3]:game.world_vehicle.request_scene()
	prior_mouse=Input.mouse_mode;game._clear_motion()
	game.player_hud.inventory_open=true;game.player_hud.enabled=false
	Mouse.set_mode(game,Input.MOUSE_MODE_VISIBLE)
	return true

func _counter_look(active:bool)->void:
	Mouse.set_mode(game,Input.MOUSE_MODE_CAPTURED if active else Input.MOUSE_MODE_VISIBLE)

func _counter_motion(event:InputEventMouseMotion)->void:
	if not allowed() or game.player_view.overview or game.player_view.editor_camera!=null:return
	if game._look_input(event) and game.character_driver!=null:
		game.character_driver.look_yaw=game.yaw
		game.character_driver.look_pitch=game.pitch

func _closed()->void:
	game.player_hud.inventory_open=false;game.player_hud.enabled=true;game.player_hud.refresh()
	game._clear_motion();Mouse.set_mode(game,prior_mouse)

func _update_anchor(_revision:int)->void:
	anchor=game.generated_region.store.get_place_position(PLACE)

func _offer_first_visit(at:Vector3)->void:
	var driver:RefCounted=game.get("motion_driver")
	if driver==null or (_introduced!=null and _introduced.get_ref()==driver):return
	if game.get_meta("session_view",false) and session_stock==null:return
	_introduced=weakref(driver)
	# Some saved islands have a merchant but no introductory expedition.
	# Give new party members directions without creating a quest, changing
	# their private journal or overriding an existing destination.
	var state:Dictionary=game.quests.current()
	if state.phase!=0 or state.introduction!=0 or state.cycle!=0:return
	if not game.destination_guide.destination.is_empty() or game.map_markers.active_id!=0:return
	game.destination_guide.track({"title":"Talk to trader","position":at,"meet_trader":true})

func _process(delta:float)->void:
	remaining-=delta
	if remaining>0:return
	remaining=.25
	var at:Vector3=ride.spawn_position()
	if ride.counter_origin.is_finite() and is_instance_valid(actor):at=actor.global_position
	var resident:bool=anchor.is_finite() and game.terrain.world_ready and not game.terrain.pending_edit and not game.loading_active and not game.shutdown_requested
	if resident and at.is_finite():_offer_first_visit(at)
	if resident and not ride.active():
		var nearby:bool=game.player.global_position.distance_squared_to(at)<72*72
		if not nearby and game.get("motion_driver")!=null:nearby=game.motion_driver.player_near(at,72)
		resident=nearby and game._actor_collision_ready(AABB(at-Vector3(.4,.3,.4),Vector3(.8,2.2,.8)))
	if resident and not ride.active():
		# Destructible floors remain authoritative; a removed shop floor suspends
		# the resident instead of leaving a floating collision/interaction proxy.
		var floor_hit:Dictionary=game.structures.blocks.raycast_scene(at+Vector3.UP*.12,at-Vector3.UP*.2,7,[game.player.get_rid()])
		resident=not floor_hit.is_empty() and floor_hit.normal.y>=.85
	if not resident:
		ui.close()
		if not ride.active():retire_actor()
		return
	if not is_instance_valid(actor):
		actor=CharacterBody3D.new();actor.name="Trader_civic_01";actor.collision_layer=8;actor.collision_mask=15|(1<<16)|(1<<18)
		actor.floor_snap_length=.3;actor.floor_max_angle=PI/4
		var shape:=CapsuleShape3D.new();shape.radius=.34;shape.height=1.8
		var collision:=CollisionShape3D.new();collision.shape=shape;collision.position.y=.9;actor.add_child(collision)
		add_child(actor);actor.global_position=at
		human=prepared_human
		human.reparent(actor,false)
		human.process_mode=Node.PROCESS_MODE_INHERIT
		human.show()
		human.walk(false)
		ride.actor_created()
	if ui.opened and not reachable():ui.close()
	if ui.opened and ui.session_request.is_valid() and ui.stock_revision!=ui.trader.stock.get_revision():ui.refresh(true)

func retire_actor()->void:
	if not is_instance_valid(actor):return
	if is_instance_valid(ride) and ride.counter_origin.is_finite():ride.end_greeting()
	human.hide()
	human.process_mode=Node.PROCESS_MODE_DISABLED
	human.reparent(self,false)
	actor.free();actor=null;human=null

func animate_walk(moving:bool)->void:
	if not is_instance_valid(human):return
	human.walk(moving)
