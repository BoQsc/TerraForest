# SPDX-License-Identifier: 0BSD
extends "res://tests/window_session_flow.gd"
const Trade=preload("res://addons/player_runtime/trader_inventory.gd")
var stage:="full"
var samples:Array=[]
var frame_ms:Array[float]=[]
func _initialize()->void:
	root.set_flag(Window.FLAG_NO_FOCUS,true);ProjectSettings.set_setting("terraforest/offscreen_session",true)
	node_added.connect(func(node:Node):
		if node.scene_file_path=="res://demo/world.tscn":ProjectSettings.set_setting("terraforest/offscreen_session",true))
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--ride-stage="):stage=argument.trim_prefix("--ride-stage=")
	super._initialize()
func run()->void:
	var receipt:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("world.json")))
	if not check(str(receipt.slot).begins_with("TraderRide_"),"only this test's private generated-world copy opens"):await finish();return
	change_scene_to_file("res://demo/worlds.tscn");await scene_changed;await wait_for(browser_catalog_ready)
	# Only the shop test needs to opt its private legacy fixture into supplies.
	# The restore stage uses ordinary play and verifies the emptied chest.
	var update:Dictionary={}
	if stage=="shop":
		var preview:=preload("res://demo/world_library.gd").inspect_update(receipt.slot,current_scene.library.directory)
		update=preview.get("supplies",{}).get("request",{})
		if not update.is_empty():update["slot"]=receipt.slot
	if not check(await open_world(receipt.slot,false,1,1703,true,update),"generated world opens through normal browser lifecycle"):await finish();return
	var game:=current_scene;game.background_fps=30;game.app_focused=true;game.set_physics_process(false);game._clear_motion()
	if not check(await wait_for(func():return not game.player_view.entry.active,15),"entry camera finishes before player actions"):await finish();return
	var ride:Node=game.trader.ride
	check(ProjectSettings.get_setting("terraforest/offscreen_session",false) and not preload("res://addons/world_runtime/mouse_ownership.gd").set_mode(game,Input.MOUSE_MODE_CAPTURED),"offscreen policy rejects an explicit capture request")
	# Headless input ownership substitute only: retain all interaction gates
	# except pointer capture, so this offscreen check never steals user input.
	game.world_vehicle.interaction_available=func():return not game.player_view.entry.active and not game.loading_active and not game.shutdown_requested and game.app_focused and game.terrain.world_ready and not game.terrain.pending_edit and not game.player_hud.inventory_open
	if stage=="shop-restore":
		var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("expected.json")))
		check(await wait_for(func():return game.storage.town_loot.complete,10),"one-time chest pass restores and reconciles current paging")
		check(Trade.count(game.player_hud.inventory,601)==int(expected.coins),"shop wallet restores exactly")
		check(Trade.count(game.trader.trader.stock,102)==int(expected.stock),"finite trader stock restores exactly")
		for id in [224,225,226,227]:check(Trade.count(game.player_hud.inventory,id)==int(expected.scrap[str(id)]),"salvage inventory survives a fresh-process reload: "+str(id))
		var empty:=true
		for slot:Dictionary in game.storage.store.snapshot(int(expected.chest)).slots:empty=empty and slot.count==0
		check(empty,"emptied town chest stays empty after reopening")
		check(game.storage.town_loot.visited.has(int(expected.chest)),"emptied chest retains its one-time marker")
		await finish();return
	if stage=="return-recovery":
		if not check(ride.state.expedition and ride.state.phase in [ride.RETURN_STOPPED,ride.RETURNING],"copied save retains the interrupted expedition return"):await finish();return
		if not check(await wait_for(func():return is_instance_valid(ride.car),20),"same service car is admitted"):await finish();return
		var identity:int=ride.identity();var origin:Vector3=ride.car.position
		var coins:int=Trade.count(game.player_hud.inventory,Trade.CURRENCY)
		check(ride.board(),"ordinary passenger boarding resumes the stopped return")
		if not check(await watch(func():return ride.car.position.distance_to(origin)>20,35),"car physically rejoins the saved road and continues home"):await photograph("return-failure");await finish();return
		check(ride.identity()==identity and game.world_vehicle.passenger==ride,"same car and passenger retain ownership")
		check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==coins,"return recovery does not charge coins")
		check(ride.store.validate_snapshot(ride.capture()),"rejoined return route remains archive-valid")
		await photograph("return-recovered")
		if not check(await watch(func():return ride.state.phase==ride.HOME_ARRIVED,180),"recovered expedition reaches its home road stop"):await photograph("return-home-failure");await finish();return
		var parked:Vector3=ride.car.position
		for tick in 120:await physics_frame
		check(ride.car.freeze and ride.car.position.distance_to(parked)<.01,"waiting service parks the stopped chassis without rolling downhill")
		var message:String=game.world_vehicle.exit_vehicle(game)
		check(game.world_vehicle.passenger==null,"passenger gets out safely at home: "+message)
		check(await watch(func():return not ride.active(),90),"trader walks back to the shop and becomes available")
		check(ride.identity()==identity,"homecoming preserves the same service car")
		await photograph("return-home")
		await finish();return
	if stage=="return-resume":
		var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("expected.json")))
		if not check(ride.state.phase==ride.RETURNING and ride.identity()==int(expected.vehicle) and not ride.state.passenger,"fresh process restores the same unoccupied return after cancellation"):await finish();return
		if not check(await wait_for(func():return is_instance_valid(ride.car),20),"returning vehicle admits independently of the player"):await finish();return
		var origin:Vector3=ride.car.position;var player_origin:Vector3=game.player.position
		check(await watch(func():return ride.car.position.distance_to(origin)>20,30),"saved unoccupied return resumes real road travel")
		check(game.world_vehicle.passenger==null and not game.world_vehicle.driving and game.player.position.distance_to(player_origin)<.1,"return reload leaves the player on foot")
		check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==int(expected.coins) and ride.state.refund==0,"refund stays exact after return reload")
		await finish();return
	if stage in ["complete","paid-resume"]:
		var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("expected.json")))
		if not check(ride.state.paid and ride.identity()==int(expected.vehicle) and Trade.count(game.player_hud.inventory,Trade.CURRENCY)==int(expected.coins),"fresh process restores the paid journey, car identity and exact wallet"):await finish();return
		if not check(await watch(func():return game.world_vehicle.passenger==ride,25),"saved passenger reboards the same moving service without another purchase"):await finish();return
		check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==int(expected.coins),"automatic reboarding does not charge twice")
		if stage=="paid-resume":
			check(ride.state.phase==ride.OUTBOUND,"paid checkpoint resumes the outward trip")
			check(await wait_for(func():return game._vehicle_ui_active and game.help.text.begins_with("Trader ride"),3),"restored passenger receives the ride controls")
			check(is_instance_valid(ride.driver_view) and is_instance_valid(ride.passenger_view),"restored driver and passenger occupy the same car")
		await seat_photograph(game,ride)
		if stage=="paid-resume":
			var origin:Vector3=ride.car.position
			check(await watch(func():return ride.car.position.distance_to(origin)>20,30),"paid saved journey resumes real road travel")
			check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==int(expected.coins),"resumed travel retains the exact paid wallet")
			await finish();return
		await complete_journey(game,ride,ride.state.outbound[-1],int(expected.coins),ride.identity(),ride.state.home)
		return
	if stage=="resume":
		check(ride.active(),"saved journey restores in a fresh process")
		check(await wait_for(func():return is_instance_valid(ride.car),20),"saved service car admits")
		board_diagnostic(game,ride)
		if ride.state.phase==ride.BOARDING:
			check(game.world_vehicle.enter(game,ride.identity()),"saved boarding reservation enters without another car")
		else:check(await wait_for(func():return game.world_vehicle.passenger==ride,20),"saved passenger reboards without another charge")
		await finish();return
	var point:=Vector3.INF
	for place:Dictionary in game.generated_region.store.get_plan().get("places",[]):
		if place.id==game.trader.PLACE:point=place.position;break
	if not check(point.is_finite(),"published plan contains the resident trader"):await finish();return
	# Fixture setup only. Every service, boarding, ride and return movement below
	# uses the production bodies and motors without changing their transforms.
	game.teleport(point+Vector3(0,0,1.6))
	if not check(await wait_for(func():return not game.loading_active and is_instance_valid(game.trader.actor),90),"real loaded shop admits the trader"):await finish();return
	var reachable:=false
	for offset in [Vector3(0,0,1.6),Vector3(0,0,-1.6),Vector3(1.6,0,0),Vector3(-1.6,0,0)]:
		game.player.global_position=point+offset;game.camera.position=Vector3(0,1.65,0);game.camera.look_at(point+Vector3.UP*1.45)
		for i in 5:await physics_frame
		game.app_focused=true
		if game.trader.reachable():reachable=true;break
	if not check(reachable,"ordinary scene ray reaches the shopkeeper"):await finish();return
	game.world_vehicle.request_scene()
	check(await wait_for(func():return game.world_vehicle.scene_ready(),20),"service car asset available")
	var offers:Array=ride.destinations();offers.sort_custom(func(a:Dictionary,b:Dictionary):return a.distance_m<b.distance_m)
	var plan:Dictionary=game.generated_region.store.get_plan()
	FileAccess.open(folder.path_join("plan.json"),FileAccess.WRITE).store_string(JSON.stringify(plan,"  "))
	print("RIDE_OFFERS count=",offers.size()," anchor=",point," graph=",ride.graph_result)
	for place:Dictionary in plan.places:
		if int(place.id)<30 or int(place.id)>=200:continue
		var outward:Dictionary=ride.planner.route(point,place.position,80)
		var back:Dictionary={}
		if outward.get("ok",false):back=ride.planner.route(outward.points[-1],outward.points[0],1,outward.points[-1]-outward.points[-2])
		print("TOWN_ROUTE id=",place.id," title=",place.title," point=",place.position," outward=",outward.get("reason",outward.get("distance_m",0))," back=",back.get("reason",back.get("distance_m",0)))
	FileAccess.open(folder.path_join("offers.json"),FileAccess.WRITE).store_string(JSON.stringify(offers,"  "))
	if not check(not offers.is_empty(),"published roads offer a complete town trip and forward return"):await finish();return
	game.player_hud.inventory.grant_items(PackedInt64Array([Trade.CURRENCY,10000]),game.player_hud.inventory.snapshot().revision)
	if stage=="weapon":
		# A full belt puts the actual gift in the backpack, exercising the swap.
		for slot in 10:
			if game.player_hud.inventory.snapshot().slots[slot].count==0:game.player_hud.inventory.grant(1,1,game.player_hud.inventory.snapshot().revision)
		game.player_hud.inventory.grant(8,1,game.player_hud.inventory.snapshot().revision)
		game.player_hud.equip(0)
	check(game.trader.try_open({"collider":game.trader.actor}),"normal interaction opens travel and trade choices")
	await photograph("destination-menu")
	if stage=="weapon":await weapon_check(game);return
	if stage=="shop":
		await shop_check(game)
		return
	if stage=="inspect":await finish();return
	var offer:Dictionary=offers[0]
	var before:=Trade.count(game.player_hud.inventory,Trade.CURRENCY)
	for i in game.trader.ui.towns.item_count:
		if game.trader.ui.towns.get_item_metadata(i).id==offer.id:game.trader.ui.towns.select(i)
	game.trader.ui.reserve.pressed.emit()
	if not check(ride.state.phase==ride.BOARDING and not game.trader.ui.opened,"reserve button creates one service and closes the shop"):print("BOOK_NOTICE ",game.trader.ui.notice.text);await finish();return
	check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==before,"reservation does not charge before boarding")
	var identity:int=ride.identity()
	var private_door:Dictionary={};var entrance_door:Dictionary={}
	if stage=="doors":
		ride._shop_door_access()
		for door:Dictionary in ride.shop_doors:
			if door.position.distance_to(point+Vector3(3,0,-1.6))<.2:private_door=door
			if door.position.distance_to(point+Vector3(0,0,8.4))<.2:entrance_door=door
		if not check(not private_door.is_empty() and not entrance_door.is_empty(),"real shop has a private door and a separate entrance"):await finish();return
		for door:Dictionary in [private_door,entrance_door]:
			if door.entry.state.is_open(door.id):door.entry.state.toggle(door.entry.collection,door.id,AABB())
		check(not private_door.entry.state.is_open(private_door.id) and not entrance_door.entry.state.is_open(entrance_door.id),"both doors start closed in the private fixture")
	if not check(await watch(func():return ride.state.seated,45 if stage=="doors" else 120),"trader physically walks from counter to car"):await photograph("boarding-failure");await finish();return
	await photograph("driver-boarded")
	if stage=="doors":
		check(not private_door.entry.state.is_open(private_door.id) and not private_door.entry.state.is_moving(private_door.id),"boarding walk leaves the unrelated private-room door closed")
		check(entrance_door.entry.state.is_open(entrance_door.id),"boarding walk opens the closed entrance on its native route")
		check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==before,"walking to the car charges no fare")
		game.camera.position=Vector3.ZERO
		game.camera.global_position=point+Vector3(1,1.65,2)
		game.camera.look_at(private_door.position+Vector3(.5,1,0))
		await photograph("private-door-closed")
		game.camera.global_position=point+Vector3(2,1.65,5)
		game.camera.look_at(entrance_door.position+Vector3(.5,1,0))
		await photograph("entrance-open")
		await finish();return
	if not check(await walk_player_to_car(game,ride),"player physically walks to the parked service car"):await photograph("player-walk-failure");await finish();return
	var obstruction:=StaticBody3D.new();var obstacle_shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(2,2,1);obstacle_shape.shape=box;obstruction.add_child(obstacle_shape);game.add_child(obstruction)
	obstruction.global_position=ride.car.global_transform*Vector3(0,.8,2.6)
	for tick in 3:await physics_frame
	check(not game.world_vehicle.enter(game,identity) and not ride.state.paid and Trade.count(game.player_hud.inventory,Trade.CURRENCY)==before,"physical departure obstruction rejects boarding without charging")
	obstruction.free()
	for tick in 3:await physics_frame
	if not check(game.world_vehicle.enter(game,identity),"ordinary car interaction boards as passenger"):
		print("BOARD_DIAGNOSTIC ",{"active":ride.world_active(),"can_interact":game.world_vehicle.can_interact(),"reachable":game.world_vehicle.reachable(game,identity),"phase":ride.state.phase,"seated":ride.state.seated,"driving":game.world_vehicle.driving,"car_id":game.world_vehicle.car_identity,"parked":game.world_vehicle.activation.parked_status,"ready":ride.probe_ready,"clear":ride.probe_clear,"reason":ride.probe_reason})
		await finish();return
	check(game.world_vehicle.passenger==ride and ride.state.paid and Trade.count(game.player_hud.inventory,Trade.CURRENCY)==before-offer.fare,"one atomic payment seats the passenger")
	check(await wait_for(func():return game._vehicle_ui_active and game.help.text.begins_with("Trader ride"),3) and not game._walking_help.begins_with("Trader ride"),"passenger help keeps the ordinary walking instructions for exit")
	for tick in 2:await physics_frame
	check(is_instance_valid(ride.driver_view) and is_instance_valid(ride.passenger_view),"both existing humanoids have visible seat representations")
	await seat_photograph(game,ride)
	var departed:Vector3=ride.car.position
	if not check(await watch(func():return ride.car.position.distance_to(departed)>30,40),"native driver departs under real wheel and chassis physics"):await photograph("departure-failure");await finish();return
	# Freeze the world using the actual pause policy while capturing a compound
	# snapshot; this also checks that an occupied paid route validates for F5.
	game.session_menu.set_open(true)
	var saved:PackedByteArray=ride.capture()
	check(saved.size()>96 and ride.store.validate_snapshot(saved),"mid-ride paid route is archive-valid")
	var paused:Vector3=ride.car.position
	for tick in 30:await physics_frame
	check(ride.car.position.distance_to(paused)<.1,"pause holds the occupied car")
	game.session_menu.set_open(false);game.app_focused=true
	if stage=="cancel":
		check(game.world_vehicle.exit_vehicle(game).contains("stopping") and ride.state.phase==ride.STOPPING and game.world_vehicle.passenger==ride,"early exit requests a physical stop before releasing the passenger")
		if not check(await watch(func():return ride.car.linear_velocity.length()<.25,20),"cancellation brakes the actual car to a stop"):await finish();return
		check(await wait_for(func():return ride.status_text.begins_with("Stopped"),3),"stopped cancellation presents the safe exit and refund action")
		var exit_message:String=game.world_vehicle.exit_vehicle(game)
		check(game.world_vehicle.passenger==null and ride.state.phase==ride.RETURNING,"safe cancellation exit starts the forward return: "+exit_message)
		check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==before and ride.state.refund==0 and not ride.state.paid,"cancelled journey refunds exactly the original fare")
		var refund_bytes:PackedByteArray=ride.capture()
		check(ride.store.validate_snapshot(refund_bytes),"cancelled forward return and cleared refund remain saveable")
		FileAccess.open(folder.path_join("expected.json"),FileAccess.WRITE).store_string(JSON.stringify({"vehicle":identity,"coins":before,"fare":offer.fare},"  "))
		await photograph("cancelled-refunded");await finish();return
	if stage=="depart":
		FileAccess.open(folder.path_join("expected.json"),FileAccess.WRITE).store_string(JSON.stringify({"vehicle":identity,"coins":before-offer.fare,"fare":offer.fare},"  "))
		await finish();return
	await complete_journey(game,ride,offer.outbound[-1],before-offer.fare,identity,point)
func weapon_check(game:Node)->void:
	var hud:Node=game.player_hud;var combat:Node=game.combat;var human:Node=game.tool_view.human
	var reserve:int=Trade.count(hud.inventory,223)
	var tools:int=Trade.count(hud.inventory,1);var rifles:int=Trade.count(hud.inventory,8)
	var original_rifle_slot:=-1
	for slot in 32:
		if hud.inventory.snapshot().slots[slot].item==8:original_rifle_slot=slot;break
	if not check(game.quests.store.snapshot().introduction==2,"owned fixture can accept the trader's first expedition"):await finish();return
	game.trader.ui.select_mode("Quests");game.trader.ui.quest_button.pressed.emit()
	if not check(game.trader.ride.state.expedition and not game.trader.ui.opened,"ordinary quest button accepts supplies and closes the trader"):await finish();return
	check(hud.enabled and hud.active_item==8 and hud.active_slot==0 and game.equipped_tool==8,"gifted automatic rifle replaces the active slot on a full toolbelt")
	check(original_rifle_slot>=10 and hud.inventory.snapshot().slots[original_rifle_slot].item==8,"new gift is selected while an older rifle keeps its backpack slot")
	check(Trade.count(hud.inventory,1)==tools and Trade.count(hud.inventory,8)==rifles+1 and Trade.count(hud.inventory,223)==reserve+180,"belt swap preserves the displaced tool and exact gift counts")
	var owned:={"value":true};combat.action_input_owned=func():return owned.value
	if not check(await wait_for(func():return human.current==8 and human.action_remaining<=0 and combat.can_use(),8),"gifted rifle finishes its ordinary draw animation"):await finish();return
	game.camera.look_at(game.camera.global_position+Vector3(0,3,-8))
	var shots:int=combat.shots;reserve=combat.rounds_in_bag(8)
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_LEFT;click.pressed=true
	check(combat.handle_input(click) and combat.reload_slot==hud.active_slot and combat.state.get_rounds(8)==0,"empty shoot click starts the real reload instead of a dry-fire dead end")
	check(not combat.fire() and combat.shots==shots and combat.rounds_in_bag(8)==reserve,"repeated clicks neither restart reload nor consume ammunition early")
	for tick in 45:await physics_frame
	await photograph("automatic-reload")
	hud.equip_item(1)
	for tick in 3:await physics_frame
	check(combat.reload_slot<0 and combat.state.get_rounds(8)==0 and combat.rounds_in_bag(8)==reserve,"switching tools cancels the automatic reload without losing reserve")
	hud.equip_item(8)
	await wait_for(func():return human.current==8 and human.action_remaining<=0,8)
	game.session_menu.set_open(true)
	check(not combat.fire() and combat.reload_slot<0,"menu blocks an empty-trigger reload")
	game.session_menu.set_open(false);game.app_focused=true;owned.value=false
	check(not combat.fire() and combat.reload_slot<0,"missing action ownership blocks automatic reload")
	owned.value=true;combat.handle_input(click)
	check(await wait_for(func():return combat.reload_slot<0 and combat.state.get_rounds(8)==30,6) and combat.rounds_in_bag(8)==reserve-30,"animation completion loads exactly thirty matching rounds")
	var press:=InputEventMouseButton.new();press.button_index=MOUSE_BUTTON_LEFT;press.pressed=true;Input.parse_input_event(press);Input.flush_buffered_events()
	var depleted:bool=await wait_for(func():return combat.state.get_rounds(8)==0 and combat.reload_slot>=0,8)
	press.pressed=false;Input.parse_input_event(press);Input.flush_buffered_events()
	check(depleted and combat.shots-shots==30 and combat.state.get_rounds(8)==0 and combat.reload_slot>=0,"holding fire exhausts one magazine and automatically begins the next reload")
	check(await wait_for(func():return combat.reload_slot<0 and combat.state.get_rounds(8)==30,6) and combat.rounds_in_bag(8)==reserve-60,"automatic second reload conserves the exact reserve")
	check(combat.shots-shots==30,"releasing the trigger during reload does not fire a deferred shot")
	var remaining:int=combat.rounds_in_bag(8)
	hud.inventory.consume_items(PackedInt64Array([223,remaining]),hud.inventory.snapshot().revision)
	for round_index in 30:combat.state.take_round(8)
	check(not combat.fire() and combat.reload_slot<0 and combat.state.get_rounds(8)==0 and combat.rounds_in_bag(8)==0,"empty rifle with no matching reserve cannot manufacture ammunition")
	await photograph("gifted-rifle-equipped")
	await finish()

func shop_check(game:Node)->void:
	var ui:Node=game.trader.ui;ui.select_mode("Trade")
	check(await wait_for(func():return game.storage.town_loot.complete,10),"existing town chests complete their bounded one-time loot pass")
	var stocked:=0
	for id in game.storage.collection.get_ids():
		if game.storage.store.has_contents(id):stocked+=1
	check(stocked>10,"actual generated town contains stocked chests")
	game._show_lake_notice("Holding pickaxe")
	check(game.player_notices.general.text.is_empty(),"routine action does not enqueue an animated toolbelt notice")
	var wood:int=Trade.count(game.player_hud.inventory,102);var coins:int=Trade.count(game.player_hud.inventory,601)
	var index:=0
	for row in ui.rows.item_count:
		if ui.rows.get_item_metadata(row)==102:index=row
	ui.quantity.get_line_edit().text="3"
	ui.rows.select(index)
	var offer:Dictionary=ui.drag_offer("merchant",index)
	ui.rows.force_drag(offer,Label.new())
	check(root.gui_is_dragging(),"Godot GUI starts a real merchant-list drag")
	var target:Vector2=(ui.selling if ui.selling.is_visible_in_tree() else ui.buy_button).get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=target;motion.global_position=target;motion.button_mask=MOUSE_BUTTON_MASK_LEFT;Input.parse_input_event(motion)
	await process_frame
	var release:=InputEventMouseButton.new();release.position=target;release.global_position=target;release.button_index=MOUSE_BUTTON_LEFT;release.pressed=false;Input.parse_input_event(release)
	for tick in 3:await process_frame
	check(Trade.count(game.player_hud.inventory,102)==wood+3 and Trade.count(game.player_hud.inventory,601)==coins-12,"native GUI drop buys the chosen quantity at the visible price")
	for row in ui.selling.item_count:
		if ui.selling.get_item_metadata(row)==102:index=row
	ui.drop_offer("merchant",ui.drag_offer("player",index))
	check(Trade.count(game.player_hud.inventory,102)==wood and Trade.count(game.player_hud.inventory,601)==coins-6,"return drag sale pays the bid price without free items")
	await photograph("trade-lists")
	var expected:Dictionary={"coins":Trade.count(game.player_hud.inventory,601),"stock":Trade.count(game.trader.trader.stock,102)}
	ui.close()
	var chest:=0;var nearest:=INF
	for id in game.storage.collection.get_ids():
		if game.storage.store.is_locked(id) or not game.storage.store.has_contents(id):continue
		var values:PackedFloat32Array=game.storage.collection.get_instance(id)
		var point:=Vector3(values[3],values[7],values[11])
		var distance:float=point.distance_squared_to(game.player.position)
		if distance<nearest:nearest=distance;chest=id
	if not check(chest>0,"nearby town chest contains persistent loot"):await finish();return
	# Storage mutations retain the native transfer contract; fixture camera setup
	# is not movement/path acceptance. Original player saves are never opened.
	var box:Dictionary=game.storage.store.snapshot(chest)
	var had_scrap:=false
	for slot:Dictionary in box.slots:
		if slot.item in [224,225,226,227]:had_scrap=true
	check(had_scrap,"unlocked town storage offers newly authored salvage")
	for slot in int(box.get("capacity",16)):
		box=game.storage.store.snapshot(chest)
		if box.slots[slot].count>0:
			check(game.storage.store.withdraw(chest,game.player_hud.inventory,slot,box.slots[slot].count,game.player_hud.inventory.snapshot().revision,box.store_revision).ok,"town loot transfers through native storage")
	game.player_hud.refresh();expected.chest=chest;expected.scrap={}
	for id in [224,225,226,227]:expected.scrap[str(id)]=Trade.count(game.player_hud.inventory,id)
	check(game.trader.try_open({"collider":game.trader.actor}),"return to the trader with looted salvage")
	ui.select_mode("Trade")
	for row in ui.rows.item_count:
		if ui.rows.get_item_metadata(row)==227:ui.rows.select(row)
	ui.rows.ensure_current_is_visible()
	if ui.selling.item_count>0:ui.selling.select(ui.selling.item_count-1);ui.selling.ensure_current_is_visible()
	await photograph("salvage-listings")
	ui.close()
	FileAccess.open(folder.path_join("expected.json"),FileAccess.WRITE).store_string(JSON.stringify(expected,"  "))
	await finish()

func complete_journey(game:Node,ride:Node,stop:Vector3,coins:int,identity:int,home:Vector3)->void:
	if not check(await watch(func():return ride.state.phase==ride.ARRIVED,360),"car follows the published roads and stops at the selected town"):await photograph("outbound-failure");await finish();return
	check(ride.car.linear_velocity.length()<.25 and ride.car.position.distance_to(stop)<3,"arrival is stopped at the quoted road stop")
	await photograph("destination-arrival")
	var message:String=game.world_vehicle.exit_vehicle(game)
	if not check(game.world_vehicle.passenger==null and not game.world_vehicle.driving and ride.state.phase==ride.RETURNING,"getting out starts the trader's unoccupied return: "+message):await finish();return
	var player_at:Vector3=game.player.position
	check(Trade.count(game.player_hud.inventory,Trade.CURRENCY)==coins,"completed fare remains paid exactly once")
	await photograph("trader-leaving")
	if not check(await watch(func():return not ride.active(),420),"trader drives home while player stays in the destination town, then walks to the counter"):await photograph("return-failure");await finish();return
	check(game.player.position.distance_to(player_at)<.1 and game.terrain.focus.distance_to(player_at)<5,"remote return preserves the player's position and streaming focus")
	check(ride.identity()==identity and not ride.state.seated and ride.state.driver_position.distance_to(home)<.8,"same persistent trader and reserved car reach home, with the distant pedestrian eligible for normal culling")
	check(not game.world_vehicle.remove_vehicle(identity),"service car cannot be picked up or deleted through player vehicle action")
	check(not ride.destinations().is_empty(),"returned trader can quote another town without duplicating the car")
	await finish()
func seat_photograph(game:Node,ride:Node)->void:
	game.app_focused=false
	var camera:=Camera3D.new();game.add_child(camera)
	camera.global_position=ride.car.global_transform*Vector3(3,1.8,3.3)
	camera.look_at(ride.car.global_position+Vector3.UP*.65);camera.fov=55;camera.make_current()
	for frame in 3:await process_frame
	await photograph("both-boarded")
	camera.global_position=ride.car.global_transform*Vector3(0,1.0,.70)
	camera.look_at(ride.car.global_transform*Vector3(0,.85,.1));camera.fov=110
	for frame in 3:await process_frame
	await photograph("seated-interior")
	camera.free();game.camera.make_current();game.app_focused=true
func board_diagnostic(game:Node,ride:Node)->void:
	var session:Node=game.world_vehicle
	session.select_for_entry(game.player.position,ride.identity())
	var hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(game.player.position+Vector3.UP,ride.car.position,7,[game.player.get_rid(),ride.car.get_rid()]))
	print("BOARD_DIAGNOSTIC ",{"active":ride.world_active(),"can_interact":session.can_interact(),"reachable":session.reachable(game,ride.identity()),"phase":ride.state.phase,"seated":ride.state.seated,"player":game.player.position,"car":ride.car.position,"parked_views":session.activation.parked_views.size(),"selected":session.car_identity,"selected_body":session.car,"driving":session.driving,"ray":hit})
func watch(predicate:Callable,seconds:int)->bool:
	var deadline:=Time.get_ticks_msec()+seconds*1000;var next_log:=0
	var prior_frame:=Time.get_ticks_usec()
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		await process_frame
		var now:=Time.get_ticks_usec()
		if frame_ms.size()<30000:frame_ms.append((now-prior_frame)/1000.0)
		prior_frame=now
		if Time.get_ticks_msec()>=next_log:
			next_log=Time.get_ticks_msec()+5000
			var ride:Node=current_scene.trader.ride
			var item:Dictionary={"ms":Time.get_ticks_msec(),"phase":ride.state.phase,"driver":ride.state.driver_position,"status":ride.status_text,"walk":ride.navigator.status(1),"command":ride.command,"car":ride.car.position if is_instance_valid(ride.car) else Vector3.INF,"speed":ride.car.linear_velocity.length() if is_instance_valid(ride.car) else 0,"ready":ride.probe_ready,"clear":ride.probe_clear}
			item.probe_reason=ride.probe_reason
			samples.append(item);print("RIDE_SAMPLE ",item)
			FileAccess.open(folder.path_join("samples.json"),FileAccess.WRITE).store_string(JSON.stringify(samples,"  "))
	return predicate.call()
func walk_player_to_car(game:Node,ride:Node)->bool:
	var nav:Node3D=ClassDB.instantiate("NativeActorNavigator");game.add_child(nav);nav.configure(1);nav.set_exclusions([game.player.get_rid()])
	var goal:Vector3=game.world_vehicle.safe_exit_for(game,ride.car,game.player.get_rid())
	var deadline:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<deadline and game.player.position.distance_to(goal)>.6:
		await physics_frame
		var delta:=1.0/Engine.physics_ticks_per_second
		nav.set_agent(1,game.player.position,goal,0,true);nav.advance(delta,game._actor_collision_ready,Callable())
		var direction:Vector3=nav.steering_target(1)-game.player.position;direction.y=0
		var velocity:Vector3=direction.normalized()*2.8 if nav.state(1)=="following" else Vector3.ZERO
		if not nav.guard_motion(1,velocity,velocity.length()*delta):velocity=Vector3.ZERO
		game.player.velocity=Vector3(velocity.x,0 if game.player.is_on_floor() else game.player.velocity.y-20*delta,velocity.z)
		game.movement.move_grounded(game.player,delta)
		game.camera.look_at(ride.car.position+Vector3.UP*.6)
	print("PLAYER_WALK ",nav.status(1)," position=",game.player.position," goal=",goal)
	var ok:bool=game.player.position.distance_to(goal)<.7;nav.free();return ok
func finish()->void:
	if not frame_ms.is_empty():
		frame_ms.sort()
		FileAccess.open(folder.path_join("frames.json"),FileAccess.WRITE).store_string(JSON.stringify({"samples":frame_ms.size(),"p95_ms":frame_ms[mini(frame_ms.size()-1,int(frame_ms.size()*.95))],"worst_ms":frame_ms[-1],"fps_cap":Engine.max_fps,"measurement":"wall-clock process-frame intervals","scope":"Offscreen run under the world's active FPS policy; includes harness sampling and excludes startup/player fixture walking"},"  "))
	check(Input.mouse_mode!=Input.MOUSE_MODE_CAPTURED and preload("res://addons/world_runtime/mouse_ownership.gd").captures==0,"test never captures the user's pointer")
	if game_ready():
		current_scene.shutdown_requested=true;check(await current_scene.terrain.shutdown_after_edits(),"private copied world closes durably")
	if is_instance_valid(current_scene):current_scene.free()
	await process_frame
	print("TRADER_RIDE_WORLD checks=",checks," failures=",failures);quit(1 if failures else 0)

static func island_trip(test:SceneTree,world:Node)->void:
	test.check(world.temporary_world and world.terrain.backend.readonly_snapshot,"island trip uses the protected fixture")
	if not world.temporary_world or not world.terrain.backend.readonly_snapshot:return
	var mine:Dictionary=world.quests.mine_entry()
	var service:Node=world.trader.ride
	var plan:Dictionary=world.generated_region.store.get_plan()
	var anchor:=Vector3.INF
	for place:Dictionary in plan.places:
		if place.id==250:anchor=place.position
	world.app_focused=true;world.player_view.entry.finish()
	world.teleport(anchor+Vector3(0,0,1.6))
	var until:=Time.get_ticks_msec()+60000
	world.world_vehicle.request_scene()
	while (world.loading_active or not is_instance_valid(world.trader.actor) or not world.world_vehicle.scene_ready()) and Time.get_ticks_msec()<until:
		await test.process_frame
	world.app_focused=true;world.player_view.entry.finish()
	test.check(not world.loading_active and is_instance_valid(world.trader.actor) and world.world_vehicle.scene_ready(),"shop and service car loaded")
	if not is_instance_valid(world.trader.actor):return
	var shopper:Node3D=world.trader.human
	var shared:bool=world.player_view.selection.active=="lab"
	if shared:
		test.check(shopper.animating() and shopper.clothing.worn==PackedInt32Array([301,302,303]) and shopper.rig.body.parts.Torso.mesh==world.character_driver.body.parts.Torso.mesh,"live player and trader share the Survivor torso with separate clothing")
		var before:Node3D=shopper.rig
		test.check(world.player_view.switch_view("missing",false)==ERR_UNAVAILABLE and shopper.rig==before,"denied provider change leaves the shopkeeper intact")
		if world.player_view.switch_view("original",false)!=OK:
			test.check(false,"Original available at the shop")
			return
		test.check(shopper==world.trader.human and shopper.rig.clips.has("Walk") and shopper.animating() and shopper.clothing.worn[1]==302,"explicit Original keeps the same clothed resident")
		if world.player_view.switch_view("lab",false)!=OK:
			test.check(false,"Survivor available at the shop")
			return
		test.check(shopper.get_parent()==world.trader.actor and shopper.rig.body.parts.Torso.mesh==world.character_driver.body.parts.Torso.mesh,"live switch back restores the shared Survivor without respawning the trader")
	world.set_physics_process(false)
	world.player.global_position=anchor+Vector3(0,0,1.6)
	world.world_vehicle.interaction_available=func():return not world.loading_active and not world.shutdown_requested and world.terrain.world_ready and not world.terrain.pending_edit
	for tick in 5:await test.physics_frame
	const Mine=preload("res://addons/exploration/coal_mine.gd")
	var region:RefCounted=world.generated_region.store
	test.check(Mine.install_stop(region,mine) and not Mine.install_stop(region,mine),"one road stop on the existing island")
	var saved:PackedByteArray=region.capture_snapshot()
	test.check(region.restore_snapshot(saved) and region.get_plan().roads==plan.roads,"road stop reopens without moving any roads")
	var offer:Dictionary=service.expedition_offer(mine)
	test.check(not offer.is_empty(),"return ticket from the real trader")
	if offer.is_empty():return
	print("ISLAND_TICKET ",[offer.outbound[0],offer.outbound[-1],offer.outbound.size(),offer.return_route.size()])
	var blocked:Vector3=offer.outbound[0]
	var barrier:StaticBody3D
	if not "--island-full-trip" in OS.get_cmdline_user_args():
		barrier=StaticBody3D.new()
		var shape:=CollisionShape3D.new();var box:=BoxShape3D.new()
		box.size=Vector3(2,2,2);shape.shape=box;barrier.add_child(shape)
		world.add_child(barrier);barrier.global_position=blocked+Vector3.UP
		for frame in 3:await test.physics_frame
	var result:Dictionary=service._book_offer(offer,0,null,true)
	if is_instance_valid(barrier):
		test.check(result.ok and service.state.outbound[0].distance_to(blocked)>3,"occupied bay uses a different supported departure")
		# Leave the obstruction in the scene throughout the approach to the car.
	test.check(result.ok,"validated expedition parking "+str(result))
	if not result.ok:return
	until=Time.get_ticks_msec()+55000
	var log_at:=0
	while not service.state.seated and Time.get_ticks_msec()<until:
		await test.physics_frame
		if Time.get_ticks_msec()>log_at:
			print("ISLAND_WALK ",[service.state.driver_position,service.boarding_goal,service.walk_status,service.status_text,service.world_active(),service.navigator.steering_target(1)])
			log_at=Time.get_ticks_msec()+4500
	test.check(service.state.seated,"trader walked through the entrance and boarded")
	if not service.state.seated:return
	if shared:
		var driver:Node3D=service.driver_view
		test.check(not shopper.is_visible_in_tree() and driver.is_visible_in_tree() and not driver.animating() and driver.rig.body.parts.Torso.mesh==shopper.rig.body.parts.Torso.mesh and driver.clothing.worn==shopper.clothing.worn,"boarding transfers the visible outfit to one seated Survivor")
		# Exercise the saved state re-admission path without writing to the island.
		var identity:int=service.identity()
		var pose:Transform3D=driver.transform
		service._unbind_visuals()
		service._admit_car()
		await test.process_frame
		await test.process_frame
		var restored:Node3D=service.driver_view
		test.check(not is_instance_valid(driver) and service.identity()==identity and is_instance_valid(restored) and restored.transform==pose and restored.rig.body.parts.Torso.mesh==shopper.rig.body.parts.Torso.mesh and restored.clothing.worn==shopper.clothing.worn,"re-admission rebuilds exactly one seated driver with the same body and outfit")
		if "--passenger-check" in OS.get_cmdline_user_args() and not "--island-full-trip" in OS.get_cmdline_user_args():
			var nearby:Vector3=world.world_vehicle.safe_exit_for(world,service.car,world.player.get_rid())
			test.check(nearby.is_finite(),"clear boarding position")
			if not nearby.is_finite():return
			world.player.global_position=nearby
			for tick in 6:await test.physics_frame
			var boarded:bool=service.board()
			test.check(boarded,"player boards the same service after re-admission")
			if not boarded:return
			var passenger:Node3D=service.passenger_view
			test.check(passenger.get_parent()==service.car and not passenger.animating() and passenger.rig.body.parts.Torso.mesh==world.character_driver.body.parts.Torso.mesh and passenger.transform!=restored.transform,"player and seated driver have distinct sockets and the shared body")
	if "--island-full-trip" in OS.get_cmdline_user_args():
		# Only the passenger starts beside the car. All walking by the trader
		# and all vehicle motion use the live controllers and ordinary collision.
		var feet:Vector3=world.world_vehicle.safe_exit_for(world,service.car,world.player.get_rid())
		test.check(feet.is_finite(),"safe passenger boarding point")
		if not feet.is_finite():return
		world.player.global_position=feet
		for tick in 6:await test.physics_frame
		var began:=Time.get_ticks_msec()
		for target:int in [service.ARRIVED,service.HOME_ARRIVED]:
			var entered:bool=service.board()
			test.check(entered,"passenger boards for leg "+str(target)+" "+service.probe_reason)
			if not entered:return
			var last:Vector3=service.car.global_position
			var moving:=Time.get_ticks_msec()
			while Time.get_ticks_msec()-began<450000 and service.state.phase!=target:
				await test.physics_frame
				var now:=Time.get_ticks_msec()
				if service.car.global_position.distance_to(last)>1:
					moving=now;last=service.car.global_position
				if now>log_at or now-moving>18000:
					print("ISLAND_DRIVE ",[service.state.phase,service.state.cursor,service.car.global_position,service.car.global_basis.z,service.probe_reason,service.command.get("state",""),service.status_text])
					log_at=now+12000
				if now-moving>18000:break
			test.check(service.state.phase==target and service.car.linear_velocity.length()<.26,"parked at stop "+str(target))
			if service.state.phase!=target:return
			var exit_message:String=world.world_vehicle.exit_vehicle(world)
			test.check(world.world_vehicle.passenger==null,"safe exit "+exit_message)
			if world.world_vehicle.passenger!=null:return
			for tick in 15:await test.physics_frame
		until=Time.get_ticks_msec()+60000
		while service.active() and Time.get_ticks_msec()<until:await test.physics_frame
		test.check(not service.active() and world.trader.actor.global_position.distance_to(anchor)<.75,"trader walked home after the round trip")
	print("ISLAND_RIDE_OK")
