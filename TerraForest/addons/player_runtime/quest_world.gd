# SPDX-License-Identifier: 0BSD
extends Node
var store:RefCounted
var session_view:RefCounted
var roster:RefCounted
var pending_party:Dictionary={}
var party_location:Dictionary={}
var game:Node
var elapsed:=0.0
var tracked_key:=0
var tracked_cycle:=-1
var identities:=PackedInt64Array()
var contacts:Array=[]
var resetter=preload("res://addons/world_runtime/location_reset_live.gd").new()
var rally=preload("res://addons/player_runtime/quest_rally.gd").new()
var offer_token: Array=[]
var cached_offers: Array=[]
const Blackridge=preload("res://addons/exploration/coal_mine.gd")
const Capture=preload("res://addons/world_runtime/location_capture.gd")
var _original_reader:Thread
var _reading:=0
var _original:Dictionary={}
var _shift:Node3D
var _mine:Dictionary={}
var _mine_token:Array=[]

func _update_shift()->void:
	if not "structures" in game or not game.player is Node3D:return
	var logbook:RefCounted=session_view if session_view!=null else store
	var token:=[logbook.get_instance_id(),logbook.snapshot().revision,game.terrain.epoch]
	if token!=_mine_token:
		_mine_token=token;_mine=mine_entry()
		if _shift!=null and (_mine.get("key",0)!=_shift.entry.key or not Blackridge.extended(_mine)):
			_shift.queue_free();_shift=null
	if not Blackridge.extended(_mine):return
	var nearby:bool=_mine.bounds.grow(12).has_point(game.player.global_position)
	if nearby and _shift==null:
		_shift=Blackridge.Shift.new();add_child(_shift);_shift.prepare(_mine)
		var stage:=game.get_node_or_null("WorldAudio")
		if stage!=null:stage.prepare_shift_bell()
	if _shift!=null:
		_shift.visible=nearby
		if nearby:_shift.refresh(game.structures.blocks)

func at_shift_gate(point:Vector3)->bool:
	if not Blackridge.extended(_mine):return false
	var hinge:=Vector3(_mine.origin)+preload("res://addons/exploration/cave_layouts.gd").turn(Vector3(10,-6,50.5),_mine.rotation)
	return point.distance_squared_to(hinge)<1.5

func ring_shift_bell(point:Vector3,authority:bool)->void:
	if not at_shift_gate(point):return
	if is_instance_valid(_shift) and _shift.visible and _shift.ring():
		var stage:=game.get_node_or_null("WorldAudio")
		if stage!=null:stage.shift_bell(_shift.bell.global_position)
	if authority:game.zombies.hear_noise(point,30.0)

func _exit_tree()->void:
	if _original_reader!=null:_original_reader.wait_to_finish();_original_reader=null

# Read the generation original off the simulation thread. Hold only the
# encounter records, never a second copy of the live world.
static func _read_encounter(owner:RefCounted,entry:Dictionary)->Dictionary:
	var loaded:Dictionary=owner.load_baseline(entry.key,Capture.definition(entry))
	if not loaded.get("ok",false):return {}
	var result:Dictionary={}
	for name:String in ["residents","corpses"]:
		var records:Array=Capture.unpack(loaded.sections.get(name,PackedByteArray()),name,entry.bounds).get("records",[])
		if records.size()!=1 or not records[0] is PackedByteArray:return {}
		result[name]=records[0]
	return result

func _prepare_encounter(entry:Dictionary)->Dictionary:
	var owner:RefCounted=game.persistence.location_baselines
	if owner==null or not owner.has_method("load_baseline") or not owner.has_baseline_reference(entry.key,Capture.definition(entry)):
		return {"ok":false,"reason":"This location has no saved original for a repeat."}
	if _original_reader!=null and not _original_reader.is_alive():
		_original=_original_reader.wait_to_finish();_original_reader=null
	if _reading!=entry.key and _original_reader==null:
		var reader:=Thread.new()
		if reader.start(_read_encounter.bind(owner,entry.duplicate(true)))!=OK:return {"ok":false,"reason":"Location reader unavailable."}
		_reading=entry.key;_original={};_original_reader=reader
	if _original_reader==null and _original.is_empty():
		_reading=0
		return {"ok":false,"reason":"The original encounter could not be verified."}
	return {"ok":true,"reset":true}

static func restore_encounter(entry:Dictionary,original:Dictionary,population:RefCounted,corpses:RefCounted)->bool:
	var ids:PackedInt64Array=population.authored_identities(entry.residents)
	if ids.is_empty() or ids.size()!=entry.residents.size():return false
	ids.sort()
	var anchors:=PackedInt64Array()
	for id:int in ids:anchors.append(population.resident(id).get("anchor",0))
	var batch:=preload("res://addons/world_runtime/location_reset_batch.gd").new()
	var operations:=[
		{"target":population,"kind":"resident","arguments":[ids],"original":original.get("residents")},
		{"target":corpses,"kind":"corpse","arguments":[ids,anchors],"original":original.get("corpses")}]
	if batch.prepare(operations).phase!="prepared":return false
	while not batch.status().terminal:batch.advance()
	return batch.status().phase=="restored"

func reset_shared(entry:Dictionary)->Dictionary:
	if _reading!=entry.key or _original_reader!=null:return {"ok":false,"reason":"Preparing the location. Try again in a moment."}
	if game.terrain.pending_edit or game.shutdown_requested or resetter.busy:return {"ok":false,"reason":"Wait for world changes to finish."}
	var population:RefCounted=game.zombies.population.store
	var ids:PackedInt64Array=population.authored_identities(entry.residents)
	game.corpse_loot.retire_location(ids);game.zombies.retire_location(ids)
	if not restore_encounter(entry,_original,population,game.corpse_loot.store):return {"ok":false,"reason":"Could not restore the original encounter."}
	game.zombies.invalidate_navigation(entry.bounds)
	return {"ok":true}

func _ready()->void:
	resetter.game=game;add_child(resetter)
	rally.quests=self;add_child(rally)
	resetter.completed.connect(_reset_completed)

func _reset_completed(result:Dictionary)->void:
	if result.get("upgrade",false):return
	game._show_lake_notice("Quest started. Clear the location." if result.get("ok",false) else str(result.get("reason","Location could not be restored.")))
	game.destination_guide.refresh()

func offers()->Array:
	var state:Dictionary=store.snapshot()
	if state.phase!=0 or state.introduction in [1,2,3] or game.temporary_world or game.terrain.backend.readonly_snapshot:return []
	var originals:RefCounted=game.persistence.location_baselines
	var manifest:Dictionary=originals.state()
	var token:Array=[state.revision,manifest.owner,manifest.revision,game.terrain.epoch]
	if token==offer_token:return cached_offers
	offer_token=token;cached_offers=[]
	for location:Dictionary in store.get_locations():
		if originals.has_baseline_reference(location.key,preload("res://addons/world_runtime/location_capture.gd").definition(location)):cached_offers.append(location)
	return cached_offers

func shared_offers()->Array:
	var logbook:RefCounted=session_view if session_view!=null else store
	return logbook.get_locations()

func bind_party(service:RefCounted)->void:
	if roster!=null:roster.roster_changed.disconnect(_party_changed)
	roster=service
	if roster!=null:roster.roster_changed.connect(_party_changed)
	_party_changed()

func _party_changed()->void:
	var job:Dictionary=roster.reservation(roster.local_id()) if roster!=null else {}
	if job==pending_party:
		game.destination_guide.refresh()
		return
	var previous:=current()
	pending_party=job.duplicate()
	party_location={}
	shared_update(previous)
	if game.trader.ui.opened:game.trader.ui.refresh_quests()

func in_party()->bool:return roster!=null and roster.party(roster.local_id())!=0

static func location_for(logbook:RefCounted,key:int)->Dictionary:
	for entry:Dictionary in logbook.get_locations():
		if entry.key==key:return entry
	return {}

func can_restore_site(entry:Dictionary)->bool:
	var originals:RefCounted=game.persistence.location_baselines
	return not game.temporary_world and not game.terrain.backend.readonly_snapshot and originals!=null and originals.has_baseline_reference(entry.key,Capture.definition(entry))

func check_shared(entry:Dictionary)->Dictionary:
	var available:=false
	if not entry.is_empty():
		var population:RefCounted=game.zombies.population.store
		var subjects:PackedInt64Array=population.authored_identities(entry.residents)
		if subjects.size()!=entry.residents.size():return {"ok":false,"reason":"Location unavailable"}
		for index in subjects.size():
			var resident:Dictionary=population.resident(subjects[index])
			if resident.get("anchor",0)!=entry.residents[index]:return {"ok":false,"reason":"Location unavailable"}
			if resident.get("state",0)==1:available=true
	if entry.is_empty():return {"ok":false,"reason":"Location unavailable."}
	if not available or entry.completed>0:return _prepare_encounter(entry)
	return {"ok":true}

func accept_shared(logbook:RefCounted,key:int)->Dictionary:
	var check:=check_shared(location_for(logbook,key))
	if not check.ok:return check
	if check.get("reset",false):
		var restored:=reset_shared(location_for(logbook,key))
		if not restored.ok:return restored
	return start_shared(logbook,key)

static func start_shared(logbook:RefCounted,key:int)->Dictionary:
	var state:Dictionary=logbook.snapshot()
	# Each participating profile has one claim for the new cycle.
	if not logbook.accept(key,state.revision).ok:return {"ok":false,"reason":"Check your current quest"}
	var cycle:Dictionary=logbook.begin_reset(logbook.snapshot().revision)
	if not cycle.ok:
		logbook.abandon(logbook.snapshot().revision)
		return {"ok":false,"reason":"Could not start this quest"}
	return logbook.finish_reset(cycle.cycle,true,cycle.revision)

func shared_update(previous:Dictionary)->void:
	if not pending_party.is_empty() and party_location.is_empty():
		party_location=location_for(session_view if session_view!=null else store,pending_party.key)
	var state:=current()
	if state.phase==1 and not state.get("party",false) and previous.phase!=1:
		game.destination_guide.track(marker())
		game.player_notices.quest_added(state.location.title)
	elif state.get("party",false) and previous.get("serial",0)!=state.serial:
		game.destination_guide.track(marker())
		game.player_notices.quest_added("Party · "+state.location.title)
	elif state.phase==3 and (previous.phase!=3 or previous.cycle!=state.cycle):
		game.destination_guide.track(marker())
		game.player_notices.quest_added(state.location.title)
	else:
		if state.phase==4 and previous.phase!=4:game.player_notices.notify("Quest complete · Return to the trader","quest")
		game.destination_guide.refresh()
	game.player_hud.quests_notice.text=description()

func accept(key:int)->Dictionary:
	if not game.trader.reachable():return {"ok":false,"reason":"Approach the trader first."}
	var eligible:=false
	for location:Dictionary in offers():
		if location.key==key:eligible=true;break
	if not eligible:return {"ok":false,"reason":"This location has no preserved generation original for a repeatable quest."}
	var result:Dictionary=store.accept(key,store.snapshot().revision)
	if result.ok:
		game.terrain.changed_since_save=true
		game.destination_guide.track(marker())
		game.player_notices.quest_added(store.snapshot().location.title)
	return result

func abandon()->Dictionary:
	if not game.trader.reachable():return {"ok":false,"reason":"Approach the trader first."}
	var result:Dictionary=store.abandon(store.snapshot().revision)
	if result.ok:
		contacts.clear();game.terrain.changed_since_save=true;game.destination_guide.refresh()
	return result

func prepare(owner_game:Node,persistence:RefCounted)->bool:
	game=owner_game
	store=ClassDB.instantiate("NativeQuestLog")
	if store==null or not store.configure(game.player_hud.inventory,preload("res://addons/player_runtime/trader_inventory.gd").CURRENCY):return false
	return persistence.register_component("player_quests",store.capture_storage_snapshot,restore,store,PackedByteArray())

func restore(bytes:PackedByteArray)->bool:
	var state:Dictionary=store.snapshot()
	if state.phase==2:
		if not resetter.busy or resetter.phase!="recovering" or not store.validate_snapshot(bytes):return false
		if not store.finish_reset(state.cycle,false,state.revision).ok:return false
	return store.restore_storage_snapshot(bytes)

func _process(delta:float)->void:
	elapsed-=delta
	if elapsed>0 or game.loading_active or game.shutdown_requested:return
	var milliseconds:=mini(1000,maxi(0,roundi((.5-elapsed)*1000)))
	elapsed=.5
	_update_shift()
	if session_view!=null:
		game.player_hud.quests_notice.text=description()
		return
	var state:Dictionary=store.snapshot()
	contacts.clear()
	if state.phase==3:
		if tracked_key!=state.key or tracked_cycle!=state.cycle:
			tracked_key=state.key;tracked_cycle=state.cycle
			identities=game.zombies.population.store.authored_identities(state.location.residents)
		for index in identities.size():
			var resident:Dictionary=game.zombies.population.store.resident(identities[index])
			if resident.get("anchor",0)!=state.location.residents[index]:continue
			if resident.get("state",0)==2:store.record_defeated(resident.anchor,state.cycle)
		if game.app_focused and not game.session_menu.pauses_world() and not game.player_hud.inventory_open:
			store.advance_search(game.player.global_position,milliseconds)
		var current:Dictionary=store.snapshot()
		if current.phase==3 and current.arrived:
			for index in identities.size():
				var resident:Dictionary=game.zombies.population.store.resident(identities[index])
				if resident.get("anchor",0)!=state.location.residents[index] or resident.get("state",2)!=1:continue
				var sleep:PackedByteArray=resident.sleep
				var sleeping:=not sleep.is_empty() and sleep.size()>=36 and sleep.decode_u32(32)==1
				if not sleeping or current.reveal_sleepers:contacts.append({"position":resident.position,"sleeping":sleeping,"id":resident.id})
		if store.snapshot().revision!=state.revision:game.terrain.changed_since_save=true
	if state.phase!=store.snapshot().phase and store.snapshot().phase==4:game.player_notices.notify("Quest complete · Return to the trader","quest")
	game.player_hud.quests_notice.text=description()
	game.destination_guide.refresh()
	if game.trader.ui.opened:game.trader.ui.refresh_quests()

func current()->Dictionary:
	var state:Dictionary=(session_view if session_view!=null else store).snapshot()
	if state.phase==0 and not party_location.is_empty():
		# Present a reservation without writing a solo reset into any save.
		state.merge({"party":true,"serial":pending_party.serial,"phase":1,"introduction":0,"key":pending_party.key,"location":party_location},true)
	return state

func advance_guest(log:RefCounted,position:Vector3)->bool:
	var before:Dictionary=log.snapshot()
	if before.phase!=3:return false
	var population:RefCounted=game.zombies.population.store
	var subjects:PackedInt64Array=population.authored_identities(before.location.residents)
	for index in subjects.size():
		var resident:Dictionary=population.resident(subjects[index])
		if resident.get("anchor",0)==before.location.residents[index] and resident.get("state",0)==2:
			log.record_defeated(resident.anchor,before.cycle)
	log.advance_search(position,500)
	return before.revision!=log.snapshot().revision

func description()->String:
	var state:=current()
	if state.get("party",false):
		var title:String=state.location.title
		var taken_by:String=roster.players.get(pending_party.owner,{}).get("name","Party member")
		var reward:="Collect one reward at the trader for this run."
		if pending_party.get("restore_site",false):reward="Full reset replaces terrain, buildings and stored items inside this site."
		return "Party · %s\nReserved by %s. Any member can press E at the gold ? to start for everyone.\n%s"%[title,taken_by,reward]
	if state.introduction==2 and walking_expedition():
		return "Blackridge · Last Shift\nTake supplies from the trader and follow the gold marker on foot. The road ends well short of this mine."
	if state.phase==3 and Blackridge.extended(state.location):
		return "Blackridge · %d / %d cleared\nFollow the rails. Cross the weigh house or walk the dry slope. Look for the bell below."%[state.defeated,state.target_count]
	if state.phase==4 and Blackridge.extended(state.location):return "Blackridge cleared\nReturn to the trader for your reward."
	if game!=null and game.get("motion_driver")!=null:
		if state.introduction==2:return "Coal-mine expedition\nAccept supplies from the trader, then travel to the mine marked on your map."
		if state.introduction==3:
			if state.phase==4:return "Coal-mine expedition complete\nReturn to the trader for your reward."
			return "Coal-mine expedition\nClear the mine · %d / %d zombies"%[state.defeated,state.target_count]
		if state.phase==0 and state.introduction!=1:return "No active quest. Ask the trader for a location to clear."
		if state.phase==1:return "Full reset reserved. Press E at the gold ? to replace terrain, buildings and stored items inside this site."
	match int(state.introduction):
		1:return "A friendly face\nTalk to the trader. Follow the gold quest marker on your map and compass."
		2:return "Coal-mine expedition\nAsk the trader about Quests. He provides a torch, automatic rifle, ammunition and a return ride."
		3:
			return "Coal-mine expedition\nClear the mine: %d / %d zombies.\nThe trader waits at the car. Return whenever you want, even with the quest unfinished."%[state.defeated,state.target_count] if state.phase==3 else "Coal-mine expedition complete\nReturn to the trader to collect your reward. The car is waiting."
	if state.phase==1:return "%s\nGo to the gold question mark and press E to start.\nStarting restores this location, replacing terrain, buildings and contents inside its boundary. Changes outside stay untouched."%state.location.title
	if state.phase==3:return "%s\n%d / %d zombies cleared."%[state.location.title,state.defeated,state.target_count]
	if state.phase==4:return "%s complete\nReturn to the trader to collect your reward."%state.location.title
	return "No active quest.\nAsk the trader for another location to clear."

func marker()->Dictionary:
	var state:=current()
	if state.introduction in [1,2] or state.phase==4:
		var point:Vector3=game.trader.ride.spawn_position()
		if point.is_finite():return {"position":point,"title":"Talk to trader" if state.introduction==1 else "Trader · quests","quest":true}
	if state.phase in [1,3]:
		if state.phase==1:return {"position":rally.global_position if rally.ready_key==state.key else rally.anchor(state.location),"title":state.location.title+" · Start at ?","quest":true}
		if state.phase==3 and state.arrived:
			var bounds:AABB=state.location.bounds
			return {"position":bounds.get_center(),"radius":Vector2(bounds.size.x,bounds.size.z).length()*.5+3,"area":true,"title":"%s · Active · %d / %d cleared"%[state.location.title,state.defeated,state.target_count],"quest":true}
		return {"position":state.location.marker,"title":"%s · %d / %d"%[state.location.title,state.defeated,state.target_count],"quest":true}
	return {}

func talk()->void:
	var state:Dictionary=store.snapshot()
	if state.introduction==1 and store.talk_to_trader(state.revision).ok:game.terrain.changed_since_save=true

func mine_entry()->Dictionary:
	for entry:Dictionary in (session_view if session_view!=null else store).get_locations():
		if entry.layout=="coal_mine":return entry
	return {}

var _route_token:Array=[]
var _on_foot:=false
func walking_expedition()->bool:
	if game==null or not "generated_region" in game:return false
	var logbook:RefCounted=session_view if session_view!=null else store
	var token:=[game.generated_region.revision(),logbook.get_instance_id(),logbook.snapshot().revision]
	if _route_token!=token:
		_route_token=token;_on_foot=Blackridge.on_foot(game,mine_entry())
	return _on_foot

func start_expedition(on_foot:bool=false)->Dictionary:
	if not game.trader.reachable():return {"ok":false,"reason":"Approach the trader first."}
	var state:Dictionary=store.snapshot()
	if state.introduction not in [2,3]:return {"ok":false,"reason":"No expedition is available."}
	for location:Dictionary in store.get_locations():
		if location.layout!="coal_mine" or (state.introduction==3 and state.key!=location.key):continue
		if on_foot or Blackridge.on_foot(game,location):
			if state.introduction!=2:return {"ok":false,"reason":"Follow the quest marker on foot."}
			var bag:RefCounted=game.player_hud.inventory
			var granted:Dictionary=store.accept_first_visit(location.key,bag,state.revision,bag.snapshot().revision)
			if not granted.ok:return {"ok":false,"reason":"Make room in your backpack for expedition supplies."}
			game.player_hud.refresh();game.terrain.changed_since_save=true
			game.player_notices.quest_added("Coal-mine expedition")
			return {"ok":true}
		var offer:Dictionary=game.trader.ride.expedition_offer(location)
		if offer.is_empty():continue
		var booked:Dictionary=game.trader.ride.book_expedition(offer,location.key)
		if booked.get("ok",false) and state.introduction==2:game.player_notices.quest_added("Coal-mine expedition")
		return booked
	return {"ok":false,"reason":"No safe connected road stop near a coal-mine entrance is available."}

func claim()->Dictionary:
	if not game.trader.reachable():return {"ok":false,"reason":"Approach the trader first."}
	var hud:Node=game.player_hud
	var result:Dictionary=store.claim(hud.reward_inbox,hud.progression,store.snapshot().revision)
	if result.ok:
		hud.deliver_mining_rewards();hud.refresh();hud.progression_changed.emit()
		game.player_notices.notify("Quest reward collected","quest")
		if hud.resource_feed!=null:hud.resource_feed.gain_experience(result.gained,result.level)
		game.terrain.changed_since_save=true
	return result
