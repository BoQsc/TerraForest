# SPDX-License-Identifier: 0BSD
extends SceneTree

const QuestWorld=preload("res://addons/player_runtime/quest_world.gd")
const TraderPanel=preload("res://addons/player_runtime/trader_panel.gd")
const Rally=preload("res://addons/player_runtime/quest_rally.gd")
var checks:=0
var failures:=0

class Originals extends RefCounted:
	var revision:=1
	var queries:=0
	var keys: Array=[1]
	func state()->Dictionary:return {"owner":1,"revision":revision}
	func has_baseline_reference(key:int,_definition:PackedByteArray)->bool:
		queries+=1;return key in keys

class Ride extends RefCounted:
	var mine_rider:=0
	func book_shared_expedition(id:int,location:Dictionary)->Dictionary:
		mine_rider=id
		return {"ok":location.layout=="coal_mine"}
	func spawn_position()->Vector3:return Vector3(2,40,2)

class Merchant extends Node:
	var near:=true
	var ride:=Ride.new()
	var ui:Node
	func reachable()->bool:return near

class Guide extends Node:
	var last:Dictionary={}
	func track(value:Dictionary)->bool:last=value;return true
	func refresh()->void:pass

class Notices extends Node:
	var notices:Array=[]
	func quest_added(title:String)->void:notices.append(title)

class Population extends RefCounted:
	var cleared:=false
	func authored_identities(anchors:PackedInt64Array)->PackedInt64Array:return anchors
	func resident(id:int)->Dictionary:return {"anchor":id,"state":2 if cleared else 1}

class Blocks extends RefCounted:
	var blocked:=false
	func raycast_scene(from:Vector3,to:Vector3,_mask:int,_except:Array,_inside:bool=false)->Dictionary:
		if from.y-to.y>10:return {"position":from-Vector3.UP*6,"normal":Vector3.UP}
		return {"position":from.lerp(to,.1)} if blocked else {}

class Checkpoint extends RefCounted:
	var request:Dictionary={}
	func begin(transaction:Dictionary)->Dictionary:
		request=transaction
		return {"ok":true}

class PartyDomain extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var profiles:Dictionary={}
	func owners(id:int)->Dictionary:return profiles.get(id,{})
	func _principal_for_profile(actor:int)->int:
		for id:int in profiles:
			if profiles[id].profile==actor:return id
		return 0
	func actor_context(actor:int)->Dictionary:return owners(_principal_for_profile(actor))
	func _at_shop(actor:int)->Dictionary:return actor_context(actor)
	func choose(action:String,args:Array)->Dictionary:return visit_merchant(1,action,args[0] if not args.is_empty() else 0)

class Shared extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var player:Dictionary={}
	var received:=PackedByteArray()
	func _at_shop(actor:int)->Dictionary:return player if actor==5 and player.world.trader.near else {}
	func _install_shop(fields:Array)->bool:
		received=fields[3]
		return true
	func choose(action:String,args:Array)->Dictionary:return visit_merchant(5,action,args[0])

class Encounter extends RefCounted:
	var population:={"store":Population.new()}
	var store:RefCounted
	func retire_location(_ids:PackedInt64Array)->void:pass
	func invalidate_navigation(_bounds:AABB)->void:pass

class Preserved extends Originals:
	var sections:Dictionary={}
	func load_baseline(_key:int,_definition:PackedByteArray)->Dictionary:
		return {"ok":true,"sections":sections}

class Game extends Node:
	var zombies:=Encounter.new()
	var corpse_loot:=Encounter.new()
	var shutdown_requested:=false
	var structures:={"blocks":Blocks.new()}
	var player_hud:={"quests_notice":{"text":""}}
	func _actor_collision_ready(_bounds:AABB)->bool:return true
	var quests:Node
	var motion_driver:RefCounted
	var player:Dictionary={"global_position":Vector3.ZERO}
	var terrain:Dictionary={"backend":{"readonly_snapshot":false},"epoch":1,"changed_since_save":false,"pending_edit":false}
	var temporary_world:=false
	var persistence:Dictionary={"location_baselines":Originals.new()}
	var trader:=Merchant.new()
	var destination_guide:=Guide.new()
	var player_notices:=Notices.new()

class Island extends Game:
	var generated_region:=preload("res://addons/world_runtime/generated_region.gd").new()

func _initialize()->void:run.call_deferred()

func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)

func location(key:int)->Dictionary:
	var point:=Vector3((key%16)*20,40,100+(key>>4)*20)
	return {"key":key,"layout":"coal_mine" if key==1 else "mine_test","title":"Mine %d"%key,"origin":Vector3i(point),"rotation":0,"marker":point+Vector3(2,0,-1),"bounds":AABB(point,Vector3(8,5,8)),"residents":PackedInt64Array([100+key]),"containers":PackedInt64Array([200+key]),"coins":20,"xp":80}

func island_journals(inventory:RefCounted)->void:
	var domain:=Shared.new()
	var world:=domain._new_quest_log(inventory)
	var guest:=domain._new_quest_log(inventory)
	var returning:=domain._new_quest_log(inventory)
	var owed:=domain._new_quest_log(inventory)
	var old:=location(1)
	old.residents=PackedInt64Array(range(1,14));old.containers=PackedInt64Array(range(30,35))
	for journal:RefCounted in [world,guest,returning,owed]:
		check(journal.register_locations(1703,[old]).ok,"legacy island quest journal")
	for journal:RefCounted in [returning,owed]:
		check(QuestWorld.start_shared(journal,old.key).ok,"legacy quest activates before disconnect")
		for id:int in old.residents:
			journal.record_defeated(id,journal.snapshot().cycle)
			if journal==returning:break
	var entry:=QuestWorld.Blackridge.lower_entry(old,QuestWorld.Blackridge.layout(old))
	check(QuestWorld.Blackridge.upgrade_journal(world,entry,true) and world.snapshot().introduction==1,"upgraded world offers trader introduction")
	var island:=Island.new()
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	island.generated_region.store=region
	var mission:=QuestWorld.new();mission.store=world;mission.game=island
	var ui:=TraderPanel.new();ui.quests=mission;root.add_child(ui)
	ui.opened=true;ui.permitted=island.trader.reachable
	world.talk_to_trader(world.snapshot().revision)
	ui.refresh_quests()
	check(ui.upgrade_mine.visible and ui.upgrade_mine.text=="Preview Blackridge road stop" and mission.walking_expedition(),"existing lower workings offer a separate road stop upgrade")
	var stop:Dictionary={"id":249,"title":"Blackridge road stop","position":entry.marker+Vector3(80,0,0),"detail":"Return to the trader"}
	check(region.set_plan(1703,38,[stop],[]),"road stop publication")
	ui.refresh_quests()
	check(not mission.walking_expedition() and not ui.upgrade_mine.visible and ui.quest_text.text.contains("80 m") and ui.free_ride.visible and ui.free_ride.text.contains("on foot"),"updated stop offers the remaining distance and a walking fallback")
	ui.free();mission.resetter.free();mission.rally.free();mission.free()
	island.trader.free();island.destination_guide.free();island.player_notices.free();island.free()
	check(domain._prepare_expedition(guest,world) and guest.snapshot().introduction==1 and guest.get_locations()[0].residents==entry.residents,"returning friend imports all 16 objectives even with equal location counts")
	check(not domain._prepare_expedition(guest,world) and guest.snapshot().locations==1,"reconnection cannot duplicate the upgraded mine")
	check(domain._prepare_expedition(returning,world) and returning.snapshot().phase==3 and returning.snapshot().defeated==1 and returning.snapshot().target_count==16,"active guest retains progress and gains exactly three objectives")
	for id:int in old.residents.slice(1):returning.record_defeated(id,returning.snapshot().cycle)
	check(returning.snapshot().phase==3 and returning.snapshot().defeated==13,"station alone cannot complete Last Shift")
	for id:int in entry.residents.slice(13):returning.record_defeated(id,returning.snapshot().cycle)
	check(returning.snapshot().phase==4,"lower shift completes the encounter")
	check(domain._prepare_expedition(owed,world) and owed.snapshot().phase==4 and owed.snapshot().defeated==16,"already-earned reward remains claimable")

func shared_quests(game:Game,quest:Node,panel:Node,inventory:RefCounted)->void:
	island_journals(inventory)
	var domain:=Shared.new()
	game.quests=quest;game.motion_driver=domain
	var world:=domain._new_quest_log(inventory)
	var guest:=domain._new_quest_log(inventory)
	world.register_locations(1703,[location(1),location(2)])
	check(domain._prepare_expedition(guest,world) and guest.snapshot().locations==2,"shared worlds without an introduction publish location jobs")
	var progression:RefCounted=ClassDB.instantiate("NativePlayerProgression");progression.configure(PackedInt64Array([1,5,50]))
	domain.player={"world":game,"inventory":inventory,"profile":5,"quests":guest,"rewards":ClassDB.instantiate("NativeRewardInbox"),"progression":progression}
	quest.session_view=guest;panel.session_request=domain.choose;panel.refresh_quests()
	check(panel.quest_offers.visible and panel.quest_offers.item_count==2,"guest sees both offers in the trader panel")
	game.trader.near=false
	check(not domain.visit_merchant(5,"accept",2).ok,"host checks trader proximity for quest selection")
	game.trader.near=true
	check(not domain.visit_merchant(5,"accept",999).ok,"unknown quest key rejected")
	panel.quest_offers.select(1);panel.quest_button.pressed.emit()
	check(guest.snapshot().key==2 and guest.snapshot().phase==3 and panel.quest_abandon.visible and quest.marker().title.begins_with("Mine 2"),"guest selection starts the live encounter with guidance")
	check(not domain.visit_merchant(5,"abandon",1).ok,"stale abandonment cannot cancel the current job")
	panel.quest_abandon.pressed.emit()
	check(guest.snapshot().phase==0 and panel.quest_offers.visible,"abandon returns to the shared offers")
	game.zombies.population.store.cleared=true
	check(not domain.visit_merchant(5,"accept",2).ok,"already cleared sites do not award free jobs")
	game.zombies.population.store.cleared=false
	domain.visit_merchant(5,"accept",2)
	var loaded:=domain._new_quest_log(inventory)
	check(loaded.restore_storage_snapshot(guest.capture_storage_snapshot()) and loaded.snapshot().key==2,"guest reconnect restores the active encounter")
	game.zombies.population.store.cleared=true
	check(quest.advance_guest(guest,location(2).marker) and guest.snapshot().phase==4,"host population completes the private job")
	check(domain.visit_merchant(5,"claim",0).ok and not domain.visit_merchant(5,"claim",0).ok and world.snapshot().cycle==0,"private claim pays once and leaves world progress unchanged")
	game.zombies.population.store.cleared=false
	panel.refresh_quests()
	check(panel.quest_offers.item_count==2 and not domain.visit_merchant(5,"accept",2).ok,"repeat offers require an actual generation original before paying again")
	var catalog:Array=[]
	for id in range(1,129):catalog.append(location(id))
	check(world.register_locations(1703,catalog).ok,"full shared catalog uses valid in-world locations")
	check(domain._prepare_expedition(guest,world) and guest.get_locations()[1].completed==1,"catalog expansion retains the guest's completion")
	var bytes:PackedByteArray=guest.capture_storage_snapshot()
	var frames:=domain._shop_frames(1,PackedByteArray([1]),bytes)
	check(bytes.size()<=domain.QUEST_BUDGET and frames.size()>2,"large catalog respects the private profile budget")
	domain._receive_shop(1,frames[0]);domain._receive_shop(1,frames[-1])
	check(domain.received.is_empty(),"a missing part never installs partial progress")
	for frame:Array in frames:
		var decoded:Dictionary=domain.Wire.decode_value(domain.Wire.encode_value(frame))
		if decoded.ok:domain._receive_shop(2,decoded.value)
	check(domain.received==bytes and domain._merchant_sequence==2,"bounded private frames deliver the complete native log")
	panel.session_request=Callable();quest.session_view=null;game.motion_driver=null

func party_quests(game:Game,quest:Node,panel:Node)->void:
	var host:=preload("res://addons/addon_game_session/session_service.gd").new()
	host._server=true;host.mode="hosting";host.principal=1
	var domain:=PartyDomain.new();domain._session=weakref(host)
	game.motion_driver=domain;game.trader.ui=panel;game.zombies.population.store.cleared=false
	for id in [1,42,43]:
		host.social.admitted(id,id,1)
		var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
		for item in [6,8,223,601]:inventory.register_item(item,1000000)
		inventory.register_item(1,1)
		var logbook:=domain._new_quest_log(inventory)
		logbook.register_locations(1703,[location(1),location(2)])
		logbook.initialize_introduction(logbook.snapshot().revision)
		var progression:RefCounted=ClassDB.instantiate("NativePlayerProgression");progression.configure(PackedInt64Array([1,5,50]))
		var body:=CharacterBody3D.new();root.add_child(body)
		domain.profiles[id]={"ok":true,"input_ready":true,"principal":id,"profile":1 if id==1 else id+100,"inventory":inventory,"quests":logbook,"world":game,"body":body,"origin":Vector3.ZERO,"direction":Vector3.FORWARD,"progression":progression,"rewards":ClassDB.instantiate("NativeRewardInbox")}
	var owner:Dictionary=domain.profiles[1]
	var guest:Dictionary=domain.profiles[42]
	quest.store=owner.quests;quest.bind_party(host.social)
	panel.session_request=domain.choose;panel.opened=true
	host.social.party_action("invite",42);host.social._change_party(42,"accept",1)
	domain.visit_merchant(1,"visit",0);panel.refresh_quests()
	check(not panel.free_ride.visible and not domain.visit_merchant(1,"mine_ride",0).ok,"expedition ride requires an actual quest or reservation")
	check(panel.quest_button.text=="Reserve expedition for party","party trader offers a single expedition reservation")
	panel.quest_button.pressed.emit()
	var serial:int=host.social.reservation(42).serial
	check(panel.free_ride.visible and not domain.visit_merchant(143,"mine_ride",1).ok and domain.visit_merchant(142,"mine_ride",0).ok and game.trader.ride.mine_rider==42,"only a party member can request the free ride to the reserved mine")
	check(quest.current().phase==1 and quest.marker().title.contains("Start at ?") and not panel.quest_button.visible and owner.quests.snapshot().phase==0 and guest.quests.snapshot().phase==0,"reserving shares guidance without starting or creating solo reset jobs")
	check(not domain.visit_merchant(guest.profile,"expedition",0).ok and not domain.activate_party_quest(143,serial).ok,"neither a duplicate booking nor an outsider can start the quest")
	check(not domain.activate_party_quest(guest.profile,serial).ok,"a member cannot start a quest from across the map")
	aim_at_rally(guest,location(1))
	game.structures.blocks.blocked=true
	check(not domain.activate_party_quest(guest.profile,serial).ok,"server rejects a blocked rally interaction")
	game.structures.blocks.blocked=false
	guest.inventory.grant(1,32,guest.inventory.get_revision())
	var before:PackedByteArray=owner.inventory.capture_storage_snapshot()
	var blocked:=domain.activate_party_quest(guest.profile,serial)
	check(not blocked.ok and "Player 42" in blocked.reason and "supplies" in blocked.reason and host.social.messages[-1]==blocked.reason,"party readiness names the full pack to both members")
	check(owner.inventory.capture_storage_snapshot()==before and owner.quests.snapshot().phase==0 and quest.current().phase==1,"full guest inventory leaves all supplies and the reservation untouched")
	for slot in 3:guest.inventory.consume(slot,1,guest.inventory.get_revision())
	check(domain.activate_party_quest(guest.profile,serial).ok and not domain.activate_party_quest(1,serial).ok,"a different member starts the expedition exactly once")
	check(domain.visit_merchant(142,"mine_ride",0).ok and owner.quests.snapshot().phase==3,"an active expedition can book a ride without repeating activation")
	check(host.social.objective(42).left==1 and host.social.objective(1)==host.social.objective(42) and host.social.objective(43).is_empty(),"the objective count is shared with the party only")
	check(owner.quests.snapshot().phase==3 and guest.quests.snapshot().phase==3 and owner.quests.snapshot().arrived and guest.quests.snapshot().arrived and domain.profiles[43].quests.snapshot().phase==0,"both members receive active area guidance and outsider stays idle")
	game.zombies.population.store.cleared=true
	for profile:Dictionary in [owner,guest]:
		quest.advance_guest(profile.quests,Vector3.ZERO)
		domain._sync_objective(host.social,1)
		check(host.social.objective(1).left==0,"party objective moves to turn-in")
		var claim:Dictionary=domain.visit_merchant(profile.profile,"claim",0)
		var after:PackedByteArray=profile.inventory.capture_storage_snapshot()
		check(claim.ok and not domain.visit_merchant(profile.profile,"claim",0).ok and after==profile.inventory.capture_storage_snapshot() and profile.progression.snapshot().xp==80,"one completion and reward for member %d"%profile.principal)
	game.zombies.population.store.cleared=false
	check(domain.visit_merchant(guest.profile,"accept",2).ok and not domain.visit_merchant(1,"accept",2).ok,"guest can reserve a new location without a duplicate host copy")
	serial=quest.current().serial
	panel.quest_abandon.pressed.emit()
	check(quest.current().phase==0 and host.social.reservation(42).is_empty(),"leader can cancel a member's reservation at the trader")
	domain.visit_merchant(guest.profile,"accept",2)
	aim_at_rally(owner,location(2))
	check(not domain.activate_party_quest(1,serial).ok and domain.activate_party_quest(1,quest.current().serial).ok,"stale activation fails and the current reservation starts at its own rally")
	check(owner.quests.snapshot().key==2 and guest.quests.snapshot().key==2 and not domain.visit_merchant(1,"accept",2).ok,"one shared location stays active on both profiles")
	game.zombies.population.store.cleared=true
	for profile:Dictionary in [owner,guest]:
		quest.advance_guest(profile.quests,location(2).marker)
		check(domain.visit_merchant(profile.profile,"claim",0).ok,"member finishes the first regular job")
	var entry:=location(2)
	var originals:=Preserved.new();originals.keys=[2]
	var population:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	var corpses:RefCounted=ClassDB.instantiate("NativeCorpseStore")
	population.initialize(1703,Vector3.ZERO)
	population.register_sleepers([{"key":102,"position":Vector3(400,80,400),"yaw":0.0,"pose":1}])
	corpses.configure(owner.inventory,4096,8)
	var ids:PackedInt64Array=population.authored_identities(entry.residents)
	originals.sections={"residents":QuestWorld.Capture.envelope("residents",entry.bounds,[QuestWorld.Capture.patch(population,"resident",[ids])]),"corpses":QuestWorld.Capture.envelope("corpses",entry.bounds,[QuestWorld.Capture.patch(corpses,"corpse",[ids,entry.residents])])}
	var dead:PackedByteArray=population.resident(ids[0]).vitals.duplicate();dead.encode_float(0,0)
	population.update_resident(ids[0],Vector3(800,80,800),0.5,dead)
	game.persistence.location_baselines=originals
	game.zombies.population.store=population;game.corpse_loot.store=corpses
	var journals:=[owner.quests.capture_storage_snapshot(),guest.quests.capture_storage_snapshot()]
	check(domain.visit_merchant(guest.profile,"accept",2).ok,"a completed party can reserve a second visit")
	while quest._original_reader!=null and quest._original_reader.is_alive():await process_frame
	# The previous aim put the operator exactly on the inclusive near edge.
	# Keep them outside so this test isolates the third player's presence.
	owner.body.global_position=Rally.anchor(entry)+Vector3.BACK*1.5
	owner.origin=owner.body.global_position+Vector3.UP*1.4
	var outsider:CharacterBody3D=domain.profiles[43].body
	outsider.global_position=entry.bounds.get_center()
	serial=host.social.reservation(1).get("serial",0)
	var occupied:=domain.activate_party_quest(1,serial)
	check(not occupied.ok and "Player 43" in occupied.reason and population.resident(ids[0]).state==2,"an outsider inside the site blocks a reset without consuming the reservation")
	outsider.global_position=Vector3.ZERO
	var repeated:=domain.activate_party_quest(1,serial)
	check(repeated.ok and population.resident(ids[0]).state==1 and owner.quests.snapshot().phase==3 and guest.quests.snapshot().phase==3,"one party activation restores one encounter for both members · "+repeated.get("reason",""))
	owner.quests.restore_storage_snapshot(journals[0]);guest.quests.restore_storage_snapshot(journals[1])
	var live:Node=quest.resetter
	var checkpoint:=Checkpoint.new();quest.resetter=checkpoint
	check(not domain.visit_merchant(1,"restore_site",2).ok and host.social.reservation(1).is_empty(),"full replacement requires a world replay provider")
	host._world_source=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	panel.refresh_quests()
	check(panel.full_reset.visible and not panel.full_reset.button_pressed and not domain.visit_merchant(guest.profile,"restore_site",2).ok,"full replacement is opt-in and rejects an unauthorised guest")
	panel.full_reset.button_pressed=true;panel.quest_offers.select(1);panel.quest_button.pressed.emit()
	var job:Dictionary=host.social.reservation(42)
	check(job.get("restore_site",false) and "Full reset" in quest.description(),"a host can reserve a full reset and the whole party sees its warning")
	guest.body.global_position=owner.body.global_position
	guest.origin=owner.origin
	var accepted:=domain.activate_party_quest(guest.profile,job.get("serial",0))
	check(accepted.ok and owner.quests.snapshot().phase==0 and guest.quests.snapshot().phase==0,"teammate starts checkpoint without prematurely publishing either log · "+accepted.get("reason",""))
	if not checkpoint.request.is_empty():
		var old_job:Dictionary=host.social.reservation(1)
		var author:int=old_job.author
		old_job.author=42
		check(not checkpoint.request.valid.call(),"changed author blocks a staged full reset")
		old_job.author=author
		checkpoint.request.finish.call(false,"Simulated interruption")
		check(not host.social.reservation(42).is_empty() and owner.quests.snapshot().phase==0,"declined checkpoint preserves both the reservation and private quest")
		check(domain.activate_party_quest(guest.profile,job.serial).ok and checkpoint.request.valid.call() and checkpoint.request.activate.call(),"a fresh retry after interruption commits the staged party logs")
		checkpoint.request.finish.call(true,"")
		check(host.social.reservation(1).is_empty() and guest.quests.snapshot().phase==3 and owner.quests.snapshot().phase==3 and not checkpoint.request.valid.call(),"successful full reset shares one cycle and invalidates retries")
		checkpoint.request={}
	host.social.party_action("leave");host.social._change_party(42,"leave",0)
	owner.quests.restore_storage_snapshot(journals[0])
	check(domain.visit_merchant(1,"restore_site",2).ok and owner.quests.snapshot().phase==1,"the host can also reserve a personal full reset")
	check(not domain.activate_party_quest(1,0).ok,"another active quest at the site blocks a personal replacement")
	guest.quests.restore_storage_snapshot(journals[1])
	var personal:=domain.activate_party_quest(1,0)
	check(personal.ok and not checkpoint.request.is_empty() and checkpoint.request.valid.call() and checkpoint.request.activate.call() and owner.quests.snapshot().phase==3,"personal full reset requires the same valid rally and checkpoint · "+personal.get("reason",""))
	checkpoint.request={};quest.resetter=live
	quest.bind_party(null);panel.session_request=Callable();game.motion_driver=null
	for profile:Dictionary in domain.profiles.values():profile.body.free()
	domain.profiles.clear()

func aim_at_rally(profile:Dictionary,entry:Dictionary)->void:
	profile.body.global_position=Rally.anchor(entry)+Vector3.BACK*2
	profile.origin=profile.body.global_position+Vector3.UP*1.4

func repeat_encounter(inventory:RefCounted)->void:
	var population:RefCounted=ClassDB.instantiate("NativeZombiePopulation")
	var corpses:RefCounted=ClassDB.instantiate("NativeCorpseStore")
	var entry:=location(2)
	population.initialize(1703,Vector3.ZERO)
	population.register_sleepers([{"key":102,"position":Vector3(400,80,400),"yaw":0.0,"pose":1}])
	corpses.configure(inventory,4096,8)
	var ids:PackedInt64Array=population.authored_identities(entry.residents)
	var original:={"residents":QuestWorld.Capture.patch(population,"resident",[ids]),"corpses":QuestWorld.Capture.patch(corpses,"corpse",[ids,entry.residents])}
	var dead:PackedByteArray=population.resident(ids[0]).vitals.duplicate();dead.encode_float(0,0)
	population.update_resident(ids[0],Vector3(800,80,800),0.5,dead)
	corpses.create_corpse(Vector3(800,80,800),0.5,1703,ids[0],102)
	check(not QuestWorld.restore_encounter(entry,{"residents":original.residents},population,corpses) and population.resident(ids[0]).state==2,"an incomplete repeat cannot reset just one owner")
	check(QuestWorld.restore_encounter(entry,original,population,corpses) and population.resident(ids[0]).state==1,"repeat restores the native encounter and retires its previous remains")
	var logbook:RefCounted=ClassDB.instantiate("NativeQuestLog")
	logbook.configure(inventory,601);logbook.register_locations(1703,[entry])
	var inbox:RefCounted=ClassDB.instantiate("NativeRewardInbox")
	var progression:RefCounted=ClassDB.instantiate("NativePlayerProgression")
	progression.configure(PackedInt64Array([1,5,50]))
	for cycle in 2:
		check(QuestWorld.start_shared(logbook,2).ok and logbook.snapshot().cycle==cycle+1,"repeat starts a distinct claim cycle")
		logbook.advance_search(entry.marker,1000);logbook.record_defeated(102,logbook.snapshot().cycle)
		check(logbook.claim(inbox,progression,logbook.snapshot().revision).ok and not logbook.claim(inbox,progression,logbook.snapshot().revision).ok,"one reward in this cycle")

func run()->void:
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	for item:int in [6,8,223,601]:inventory.register_item(item,1000000)
	repeat_encounter(inventory)
	var quest:=QuestWorld.new();var game:=Game.new();quest.game=game
	quest.store=ClassDB.instantiate("NativeQuestLog");quest.store.configure(inventory,601)
	check(quest.store.register_locations(1703,[location(1),location(2)]).ok,"two native location definitions")
	var panel:=TraderPanel.new();panel.quests=quest;root.add_child(panel)
	panel.opened=true;panel.permitted=game.trader.reachable
	var legacy:=location(1)
	legacy.residents=PackedInt64Array(range(1,14));legacy.containers=PackedInt64Array(range(30,35))
	var prior:RefCounted=quest.store
	quest.store=Shared.new()._new_quest_log(inventory)
	quest.store.register_locations(1703,[legacy])
	panel.refresh_quests()
	check(panel.upgrade_mine.visible,"solo trader offers existing mine upgrade")
	panel.upgrade_mine.pressed.emit()
	check(panel.quest_text.text.contains("Permanent world update") and not panel.quest_button.visible and quest.mine_entry().residents.size()==13,"preview requires confirmation before any changes")
	panel.close();panel.opened=true
	check(panel.upgrade_preview.is_empty(),"leaving the counter cancels the upgrade preview")
	quest.store=prior;quest.offer_token=[];panel.offer_keys=PackedInt64Array()
	panel.refresh_quests()
	check(panel.quest_offers.item_count==1 and not panel.quest_button.disabled,"trader lists only locations with preserved originals")
	check(panel.quest_offers.get_item_text(0).contains(" m S") and panel.quest_offers.get_item_tooltip(0).contains("Map coordinates"),"offers identify distance, compass bearing and map position")
	var count:int=game.persistence.location_baselines.queries
	for repeat in 10:panel.refresh_quests()
	check(game.persistence.location_baselines.queries==count,"repeated UI refresh reuses metadata without rereading originals")
	game.trader.near=false
	check(not quest.accept(1).ok and quest.store.snapshot().phase==0,"remote acceptance rejected")
	game.trader.near=true
	check(not quest.accept(2).ok,"UI cannot accept a missing baseline through a stale selection")
	panel.quest_button.pressed.emit()
	check(quest.store.snapshot().phase==1 and quest.store.snapshot().key==1,"actual trader button reserves the selected native quest")
	check(game.player_notices.notices==["Mine 1"] and game.destination_guide.last.title.contains("Start at ?"),"reservation posts quest notice and map/compass destination")
	check(panel.quest_abandon.visible and not panel.quest_button.visible and quest.description().contains("replacing"),"reserved quest explains scoped replacement and exposes abandonment")
	var reserved:PackedByteArray=quest.store.capture_storage_snapshot()
	panel.quest_abandon.pressed.emit()
	check(quest.store.snapshot().phase==0 and panel.quest_offers.visible,"actual abandon button returns to offers")
	game.persistence.location_baselines.keys=[1,2];game.persistence.location_baselines.revision+=1
	panel.refresh_quests()
	check(panel.quest_offers.item_count==2,"new originals invalidate offer cache")
	check(quest.store.restore_storage_snapshot(reserved) and quest.marker().title.contains("Start at ?"),"saved reservation restores rally guidance")
	var reset:Dictionary=quest.store.begin_reset(quest.store.snapshot().revision)
	check(quest.store.finish_reset(reset.cycle,true,quest.store.snapshot().revision).ok,"native reset activates the reservation")
	quest.store.advance_search(location(1).marker,1000)
	check(quest.marker().get("area",false),"arrived active quest switches from waypoint to area")
	quest.store.record_defeated(101,reset.cycle);panel.refresh_quests()
	check(panel.quest_button.text=="Collect reward" and not panel.quest_button.disabled,"repeatable completion exposes reward without requiring a car")
	check(quest.marker().position==Vector3(2,40,2),"completed repeatable quest points back to trader")
	game.temporary_world=true
	quest.store.abandon(quest.store.snapshot().revision)
	check(quest.offers().is_empty(),"temporary worlds do not offer destructive resets")
	game.temporary_world=false;game.terrain.backend.readonly_snapshot=true
	check(quest.offers().is_empty(),"readonly worlds do not offer destructive resets")
	game.terrain.backend.readonly_snapshot=false
	quest.store=ClassDB.instantiate("NativeQuestLog");quest.store.configure(inventory,601)
	quest.store.register_locations(1703,[location(1),location(2)]);quest.offer_token=[]
	check(quest.store.initialize_introduction(quest.store.snapshot().revision).ok,"fixture starts ordinary trader introduction")
	quest.store.talk_to_trader(quest.store.snapshot().revision)
	quest.store.accept_first_visit(1,inventory,quest.store.snapshot().revision,inventory.snapshot().revision)
	quest.store.record_defeated(101,quest.store.snapshot().cycle)
	var inbox:RefCounted=ClassDB.instantiate("NativeRewardInbox")
	var progression:RefCounted=ClassDB.instantiate("NativePlayerProgression");progression.configure(PackedInt64Array([1,5,50]))
	check(quest.store.claim(inbox,progression,quest.store.snapshot().revision).ok and quest.store.snapshot().introduction==4,"fixture completes introductory coal quest through native rewards")
	check(quest.accept(2).ok and quest.description().begins_with("Mine 2") and quest.marker().title.begins_with("Mine 2"),"completed introduction no longer masks a later repeatable quest")
	for rotation in 4:
		var place:=location(1);place.rotation=rotation;place.marker=place.bounds.get_center()
		var point:=Rally.anchor(place)
		check(not place.bounds.grow(1.99).has_point(point),"rally is outside reset exclusion at rotation %d"%rotation)
	check(Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,-2),{}),"near unobstructed rally can be targeted")
	check(not Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,-2),{"position":Vector3(0,0,-1)}),"wall before rally prevents interaction")
	check(not Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,-4),{}) and not Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,2),{}) and not Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(1,0,-2),{}),"distant, behind-camera and off-aim rallies reject interaction")
	check(Rally.ray_matches(Vector3.ZERO,Vector3.FORWARD,Vector3(0,0,-2),{"position":Vector3(0,0,-2.5)}),"geometry behind rally does not hide its action")
	shared_quests(game,quest,panel,inventory)
	await party_quests(game,quest,panel)
	panel.free();quest.resetter.free();quest.rally.free();quest.free()
	game.trader.free();game.destination_guide.free();game.player_notices.free();game.free()
	print("QUEST_OFFERS checks=%d failures=%d"%[checks,failures]);quit(1 if failures else 0)
