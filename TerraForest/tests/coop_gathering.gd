# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real canonical native players, inventory, progression, durability and model
## identity. No world generation, filesystem or stand-in harvest algorithm.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Rules=preload("res://addons/player_runtime/progression_rules.gd")
const Context=preload("res://addons/player_runtime/world_action_context.gd")
const Attack=preload("res://addons/player_runtime/world_attack.gd")
const Tools=preload("res://addons/player_runtime/tool_view.gd")
const Durability=preload("res://addons/player_runtime/durability_catalog.gd")
var assertions:=0
var failures:=0
class TerrainFlags extends Node:
	var backend:Dictionary={"region_terrain":false}
	var changed_since_save:=false
	var world_ready:=true
	var pending_edit:=false
	var epoch:=1
	var edit_ticket:=0
	var density_revision:=0
	var last_edit_outcome:Dictionary={}
	signal message_changed(text:String)
class StorageReference extends RefCounted:
	var collection:=Node3D.new()
class BuildingOwners extends RefCounted:
	var blocks:Node3D
class WorldOwners extends Node:
	var structures:=BuildingOwners.new()
	var construction_inventory=preload("res://addons/player_runtime/construction_inventory.gd").new()
	var terrain:=TerrainFlags.new()
	var storage:=StorageReference.new()
	var combat:Node
	var world_attack:RefCounted
	var doors:RefCounted
	var material_deposits=preload("res://addons/world_runtime/material_deposits.gd")
	var persistence=preload("res://addons/world_runtime/world_persistence.gd").new()
class AimedAttack extends "res://addons/player_runtime/world_attack.gd":
	var aimed:Dictionary={}
	func target(_context:RefCounted=null)->Dictionary:return aimed.duplicate()
class BodyProbe extends RefCounted:
	var height:=.25
	func pick(_start:Vector3,_end:Vector3,_excluded:Array)->Dictionary:
		return {"kind":"zombie","position":Vector3.UP*height,"zombie":self}
class ExposedGrass extends RefCounted:
	var rock:=false
	func available()->bool:return true
	func collection_probe(_from:Vector3,_to:Vector3,_hit:Dictionary,mask:int=511)->Dictionary:
		if not mask&4 and not rock:return {"ok":false}
		return {"ok":true,"owner":null,"hit":{"species":2 if mask&4 else 0,"cell":Vector2i.ZERO,"id":5,"position":Vector3.UP*.1}}
class TargetWorld extends Node3D:
	var equipped_tool:=1
	var ground_interaction:=ExposedGrass.new()
	var zombies:RefCounted
	var terrain:=TerrainFlags.new()
	var structures:Dictionary={"blocks":ClassDB.instantiate("NativeBlockWorld"),"_models":{}}
	var vegetation:Dictionary={"trunk_collision":null}
	var world_vehicle=preload("res://addons/tf_vehicles/vehicle_world.gd").new()
	var ground_enabled:=false
class GuestMotor extends RefCounted:
	var state:={"view":4,"input_ready":true}
	func actor_state(_entity:int)->Dictionary:return state
func delayed_contact(world:Node)->void:
	var motor:=GuestMotor.new()
	var driver=preload("res://addons/player_runtime/player_driver.gd").new()
	driver._owner=weakref(motor);driver._entity=1
	driver.await_pickaxe_contact(8,4)
	driver.finish_pickaxe_contact(7,false)
	check(driver._tool_waiting(world),"a slow contact blocks only follow-up tool input and an older reply cannot release it")
	driver.finish_pickaxe_contact(8,true)
	check(driver._tool_waiting(world),"an excavation receipt still waits for the corresponding terrain view")
	motor.state.view=5;motor.state.input_ready=false
	check(driver._tool_waiting(world),"a new view alone cannot release a buffered dig without authoritative movement")
	motor.state.input_ready=true
	check(not driver._tool_waiting(world),"movement confirmation releases the next dig")
	driver.await_pickaxe_contact(9,5);motor.state.view=6
	check(driver._tool_waiting(world),"terrain arriving before feedback still waits for its own receipt")
	driver.finish_pickaxe_contact(9,true)
	check(not driver._tool_waiting(world),"late feedback on an installed view releases the next dig")
	driver.await_pickaxe_contact(10,6);driver.finish_pickaxe_contact(10,false)
	check(not driver._tool_waiting(world),"ordinary mining contacts need no new view")
	driver.await_pickaxe_contact(11,6);motor.state.view=7
	driver.finish_pickaxe_contact(11,true,400)
	driver.finish_pickaxe_contact(10,false)
	check(driver._tool_waiting(world) and motor.state.input_ready,"a fast terrain receipt leaves movement ready but holds the buffered dig through host recovery")
	driver._dig_recovered_at=Time.get_ticks_msec()
	check(not driver._tool_waiting(world),"the buffered dig is eligible after host recovery without another view change")
func data_targeting()->void:
	var world:=TargetWorld.new();root.add_child(world);world.add_child(world.terrain);world.add_child(world.structures.blocks);world.add_child(world.world_vehicle)
	var floor:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(8,1,8);shape.shape=box;floor.add_child(shape);floor.position.y=-.5;world.terrain.add_child(floor)
	var pawn:=CharacterBody3D.new();world.add_child(pawn);pawn.position=Vector3(0,2,0)
	await physics_frame;await physics_frame
	var context:=Context.new();context.world=world;context.body=pawn;context.origin=pawn.position;context.direction=Vector3.DOWN;context.item=1
	var attack:=Attack.new();attack.game=world
	delayed_contact(world)
	var hit:Dictionary=attack.target(context)
	check(hit.get("kind","")=="terrain" and hit.get("normal",Vector3.ZERO).dot(Vector3.UP)>.99,"actual native physics terrain targeting works with the data-only vehicle service and no local driving controller")
	world.ground_enabled=true
	check(attack.target(context).get("species")==2,"grass stays harvestable when first aiming at terrain")
	context.previous_dig={"origin":context.origin,"direction":context.direction,"point":Vector3.UP*.85}
	check(attack.target(context).get("kind")=="terrain","a second dig through exposed grass still reaches the new floor")
	world.ground_interaction.rock=true
	check(attack.target(context).get("species")==0,"a rock behind the grass still takes priority")
	context.previous_dig.direction=Vector3.RIGHT
	check(attack.target(context).get("species")==2,"turning away from the previous dig restores ordinary harvest")
	world.ground_enabled=false
	world.zombies=BodyProbe.new()
	check(attack.target(context).get("kind")=="zombie","an ordinary floor behind the zombie surface needs no limb owner metadata")
	world.zombies.height=-.25
	check(attack.target(context).get("kind")=="terrain","a closer floor still occludes the zombie surface")
	check(world.world_vehicle.hit_identity(floor)==0 and not world.world_vehicle.is_service(1),"data-only vehicle hit policy does not classify ordinary terrain as a vehicle or invent a reserved service")
	var client=preload("res://addons/tf_vehicles/vehicle_client.gd").new();var car:=RigidBody3D.new();client.car=car;client.car_identity=73
	check(client.hit_identity(car)==73 and client.hit_identity(floor)==0,"existing local active-car hit identity stays intact behind the shared vehicle API")
	client.car=null;car.free();client.free();world.free();await process_frame
class ActionDomain extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var states:Dictionary={}
	func actor_context(actor_id:int)->Dictionary:return states.get(actor_id,{"ok":false})
class DeliveryProbe extends ActionDomain:
	## Transport acceptance only; all harvesting above still uses native owners.
	var accepting:=false
	var sent:Array[Dictionary]=[]
	func deliver_private(actor_id:int,sequence:int,fields:Array)->bool:
		if not accepting:return false
		sent.append({"actor":actor_id,"sequence":sequence,"fields":fields.duplicate(true)});return true
class FeedbackSink extends "res://addons/addon_coop_gameplay/gather_feedback.gd":
	var received:Array[Dictionary]=[]
	func _present(result:Dictionary,identity:int)->void:received.append({"identity":identity,"result":result.duplicate(true)})
class NoiseProbe extends RefCounted:
	var heard:Array[Vector3]=[]
	func hear_noise(point:Vector3,radius:float)->int:
		if radius==12.0:heard.append(point)
		return 0
class HostScene extends WorldOwners:
	var zombies:=NoiseProbe.new()
	var tool_view:Node
	var player_hud:Node
	var camera:Camera3D
	var impact_effects:Node3D
	var notices:Array[String]=[]
	func _show_lake_notice(text:String)->void:notices.append(text)
class HostContext extends RefCounted:
	var scene:Node
class HostDomain extends ActionDomain:
	var local:=HostContext.new()
	func _context()->RefCounted:return local
	func native_owner()->RefCounted:return _players
class SoundCount extends Node:
	var hits:=0
	var last_kind:=""
	var positional:=false
	func tool_contact(target:Dictionary,_at:Vector3,local:bool)->void:
		hits+=1;last_kind=target.kind;positional=not local
class ObserverLink extends "res://addons/addon_game_session/session_service.gd":
	var observer:RefCounted
	var frames:Array=[]
	func _control(peer:int,value:Array)->bool:
		if peer!=42 or value[0]!="action_fx":return false
		var decoded:=Wire.decode_value(Wire.encode_value(value))
		if not decoded.ok:return false
		frames.append(decoded.value[1])
		observer._client_control(decoded.value)
		return true
func listen_host_contacts(schema:RefCounted)->void:
	# Real authority dispatch and damage. Only aim and contact time are fixed.
	var players:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	var inventory:RefCounted=Items.create_inventory();Items.grant_starter_loadout(inventory,true)
	check(players.configure("host contacts".sha256_buffer(),schema,Rules.create(),schema.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) and players.set_host_owners(inventory,ClassDB.instantiate("NativeRewardInbox"),Rules.create()),"bind the listen host's own inventory and progression before any player admission")
	var session:=ObserverLink.new()
	session.mode="hosting";session.principal=11;session._server=true
	var other:=HostScene.new();root.add_child(other)
	other.camera=Camera3D.new();other.add_child(other.camera)
	var heard:=SoundCount.new();heard.name="WorldAudio";other.add_child(heard)
	other.world_attack=AimedAttack.new();other.world_attack.game=other
	other.impact_effects=preload("res://addons/impact_effects/impact_effects.gd").new()
	other.add_child(other.impact_effects)
	session.observer=preload("res://addons/addon_game_session/session_service.gd").new()
	session.observer.mode="joined";session.observer.principal=42
	session.observer.activity=preload("res://addons/addon_game_session/world_activity.gd").new()
	session.observer.activity.game=other;session.observer.activity._session=weakref(session.observer)
	var host:=HostDomain.new();host._session=weakref(session);host._players=players
	var world:=HostScene.new();root.add_child(world);host.local.scene=world
	world.camera=Camera3D.new();world.add_child(world.camera)
	var body:=CharacterBody3D.new();world.add_child(body);world.add_child(world.terrain)
	var audio:=SoundCount.new();audio.name="WorldAudio";world.add_child(audio)
	var attack:=AimedAttack.new();world.world_attack=attack
	check(host.bind_host(11).ok and attack.prepare(world,false) and host.bind_attack(attack),"listen host has the native inventory and normal tool binding before any remote domain")
	var state:Dictionary=players.owners(11)
	state.merge({"principal":11,"world":world,"body":body,"origin":Vector3.UP,"direction":Vector3.DOWN,"generation":1,"input_ready":true})
	host.states[1]=state
	var effects:=preload("res://addons/impact_effects/impact_effects.gd").new()
	world.add_child(effects);attack.contact_effect.connect(effects.contact)
	var resolved:Array[int]=[]
	attack.impact_resolved.connect(func(id:int,landed:bool):
		if landed:resolved.append(id))
	for i in 8:
		# Six contacts before any guest has finished loading exceed the
		# four pending ticket limit if the host incorrectly waits for a port.
		if i==6:session._peers[42]={"principal":42,"state":"active"}
		var kind:="terrain" if i%2==0 else "block"
		attack.aimed={"kind":kind,"name":kind,"key":kind+":"+str(i),"position":Vector3(i,0,0),"normal":Vector3.UP,"health":120,"material":"stone","material_id":0}
		attack.pending={"identity":i+1}
		var started:Dictionary=attack.action_request.call(0,state.inventory.snapshot().revision,"FP_Pickaxe_Fresh_Swing",false)
		if not started.ok:break
		host._strikes[1].contact=0;host._strikes[1].finish=0
		host.advance_gather();host.advance_gather()
		check(effects.emitted_events==i+1 and effects.last_event.get("material","")==("soil" if kind=="terrain" else "brick") and effects.last_event.position==attack.aimed.position,"each listen-host "+kind+" hit immediately starts its own material burst")
		if i>=6:
			check(heard.hits==i-5 and other.impact_effects.emitted_events==i-5 and other.impact_effects.last_event==effects.last_event,"guest hears and sees the same host "+kind+" impact once")
	check(session.frames.size()==2 and session.frames.all(func(frame:Array):return frame[1]==11 and not frame[4].has("health") and not frame[4].has("damage") and not frame[4].has("key")) and other.notices.is_empty(),"observer receives no private target identity or damage notices")
	check(resolved==[1,2,3,4,5,6,7,8] and audio.hits==8 and world.notices.size()==8,"eight host contacts resolve in order with one sound and damage notice per hit across remote binding")
	check(host._feedback._waiting.is_empty() and host._feedback._outbox.is_empty() and host._feedback.fallback_queries==0,"host needs no network round trip, waiting tickets or result polling")
	check(world.zombies.heard.size()==8 and world.zombies.heard.back()==attack.aimed.position and other.zombies.heard.is_empty(),"each accepted shared hit alerts nearby zombies once, only on the authority")
	var ticket:String=host._feedback.reserve(1)
	host._feedback.complete(1,ticket,true,"",{},{"kind":"zombie","position":Vector3.UP,"normal":Vector3.RIGHT,"attacker_origin":Vector3.BACK,"local_hit":true})
	check(heard.hits==3 and heard.last_kind=="zombie" and heard.positional and other.impact_effects.emitted_events==3 and other.impact_effects.last_event.material=="flesh","observer hears and sees one host zombie contact at the shared position")
	check(session.frames.size()==3 and not session.frames.back()[4].has("attacker_origin") and not session.frames.back()[4].has("local_hit"),"the attacker's private context stays on the server")
	# The glass state carries the sound and debris. The swing still needs its receipt.
	ticket=host._feedback.reserve(1)
	host._feedback._track({"ok":true,"ticket":ticket},9)
	host._feedback.complete(1,ticket,true,"",{},{"kind":"model","material":"glass","position":Vector3.UP,"normal":Vector3.RIGHT,"stage":2})
	check(resolved.back()==9 and effects.emitted_events==8 and session.frames.size()==3,"glass confirms the swing without a second tool effect")
	shovel_contacts(host,state,session)
	host.end()
	check(not host._server and not host.ready(),"closing host play releases the local authority role")
	other.storage.collection.free();other.terrain.free();other.free()
	world.storage.collection.free();world.free()

func shovel_contacts(host:HostDomain,state:Dictionary,session:ObserverLink)->void:
	var world:HostScene=state.world
	var attack:AimedAttack=world.world_attack
	var inv:RefCounted=state.inventory
	check(inv.grant(5,1,inv.get_revision()).ok,"supply the host shovel")
	var slot:=-1
	for i in inv.snapshot().slots.size():
		if inv.snapshot().slots[i].item==5:slot=i;break
	if slot<0:return
	var player:=CharacterBody3D.new()
	var shape:=CollisionShape3D.new()
	shape.shape=CapsuleShape3D.new()
	player.add_child(shape)
	world.add_child(player)
	var lab=load("res://addons/addon_character_calibration/player_view.gd").new()
	lab.mount(player,false,15)
	lab.reset_pose()
	var tools:=Tools.new()
	world.tool_view=tools
	world.add_child(tools)
	var actions=lab.action_presenter()
	tools.bind_presenter(actions)
	tools.equip(5)
	preload("res://addons/player_runtime/held_supplies.gd").carry(lab,actions,5,null)
	for i in 48:
		lab.sample(1./60.)
		lab.present(1.,1./60.)
	var earth:=lab.held_visual.get_node_or_null("ShovelLoad") as MultiMeshInstance3D
	var public_view:=preload("res://addons/addon_coop_gameplay/actor_presentation.gd").new()
	public_view._authority=true
	check(public_view.bind_owner(ClassDB.instantiate("NativeReplicatedValues")) and public_view.admit_actor(11,83,1,false),"bind public shovel action")
	public_view._tick=73
	host.bind_presentation(public_view)
	var bridge:=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var guest:RefCounted=session.observer
	guest.activity._bridge=weakref(bridge)
	guest.social.players[11]={"entity":83,"generation":1}
	var avatar:=preload("res://addons/characters/runtime/remote_avatar.gd").new("lab")
	avatar.set_meta("player_generation",1)
	guest.activity.game.add_child(avatar)
	bridge._avatars[83]=avatar
	avatar.view.present_carried(5,73,0.)
	avatar.human.set_process(false)
	avatar.human._process(.32)
	var remote:=avatar.human.held_visual.get_node_or_null("ShovelLoad") as MultiMeshInstance3D
	check(tools.begin_attack(81),"host shovel windup")
	attack.pending={"identity":81,"item":5}
	attack.aimed={"kind":"terrain","name":"soil","key":"terrain:shovel","position":Vector3.ZERO,"normal":Vector3.UP,"health":120,"material":"stone"}
	var started:Dictionary=attack.action_request.call(slot,inv.get_revision(),"tool_5",false)
	check(started.ok,"host admits the equipped shovel")
	if started.ok:
		host._strikes[1].contact=0
		host.advance_gather()
		check(earth and remote and not earth.visible and not remote.visible,"early host confirmation waits for both blades")
		lab.present(1.,.96)
		avatar.human._process(.55)
		check(earth and earth.is_visible_in_tree() and remote and remote.is_visible_in_tree() and session.frames.back()[2]==73,"one host terrain confirmation loads the owner and matching remote shovel")
		avatar.human._process(.31)
		var debris:=avatar.human.get_node_or_null("ShovelSpill") as MultiMeshInstance3D
		check(debris and debris.is_visible_in_tree() and not remote.visible,"observer sees the shovel spill")
		avatar.human._process(.31)
		avatar.view.present_carried(5,74,0.)
		guest.activity.present_action(session.frames.back())
		avatar.human._process(.9)
		check(remote and not remote.visible and not debris.visible,"a prior cue cannot load a later remote swing")
		tools.cancel_attack()
		guest_shovel(world,tools,lab,earth)
	tools.bind_presenter(null,false)
	lab.unmount()
	bridge._avatars.clear()
	avatar.free()

func guest_shovel(world:HostScene,tools:Node,lab:Node,earth:MultiMeshInstance3D)->void:
	var guest:=HostDomain.new()
	guest.local.scene=world
	var feedback:=guest._contact_feedback()
	var wire=preload("res://addons/addon_network_peer/wire.gd")
	for serial in [82,83]:
		var ticket:=str(serial).sha256_text().left(32)
		feedback._track({"ok":true,"ticket":ticket},serial)
		world.world_attack.pending={"identity":serial,"item":5}
		check(tools.begin_attack(serial),"guest shovel windup")
		lab.present(1.,.65)
		var reply:={"ok":true,"status":"done","landed":serial==83,"damage":{},"reason":"","contact":{"kind":"terrain","material":"stone"}}
		var packet:Dictionary=wire.unframe(wire.frame(wire.Kind.CHANGE,9,serial,wire.encode_value(["contact.v1",ticket,reply])))
		feedback.receive_private(1,packet)
		feedback.receive_private(1,packet)
		lab.present(1.,.31)
		check(earth and earth.is_visible_in_tree()==reply.landed and feedback.presented_contacts==serial-81,"only accepted guest terrain receipts load the shovel once")
		tools.cancel_attack()
		check(earth and not earth.visible,"cancelling the shared shovel clears the blade")
	feedback.close()

func private_contact_events(domain:RefCounted,contact:Dictionary)->void:
	var wire=preload("res://addons/addon_network_peer/wire.gd")
	var sender:=DeliveryProbe.new();sender._server=true
	var producer:RefCounted=sender._contact_feedback();var ticket:String=producer.reserve(101)
	producer.complete(101,ticket,true,contact.reason,contact.damage,contact.contact,Time.get_ticks_usec()+500000)
	var recovery:int=producer.contact_result(101,ticket).get("recovery_ms",0)
	check(recovery>0 and recovery<=500,"contact reports remaining host recovery without sharing an absolute clock")
	check(sender.sent.is_empty() and producer._outbox.size()==1,"private event backpressure retains one completed native contact without another gameplay operation")
	sender.accepting=true;producer.advance(1)
	check(sender.sent.size()==1 and sender.sent[0].actor==101 and producer._outbox.is_empty(),"private contact sends immediately when the admitted actor delivery path accepts it")
	producer.complete(101,ticket,true);producer.advance(2)
	check(sender.sent.size()==1,"repeated native completion cannot enqueue a second private contact event")
	var packet:Dictionary=wire.unframe(wire.frame(wire.Kind.CHANGE,9,sender.sent[0].sequence,wire.encode_value(sender.sent[0].fields)))
	var sink:=FeedbackSink.new();sink.attach(domain);sink._track({"ok":true,"ticket":ticket},77)
	var credentials:Dictionary=wire.unframe(wire.frame(wire.Kind.CHANGE,9,1,wire.encode_value([PackedByteArray([1,2,3]),2,PackedByteArray([4,5,6])])))
	check(not sink.receive_private(1,credentials) and sink.received.is_empty(),"contact routing leaves the existing binary profile credential delivery to its canonical owner")
	check(not sink.receive_private(2,packet) and sink.received.is_empty(),"private contact receiver refuses a non-authority peer")
	check(sink.receive_private(1,packet) and sink.received.size()==1 and sink.received[0].identity==77 and sink.received[0].result.damage==contact.damage,"actual bounded private event decodes the canonical native hit and its initiating swing identity")
	check(sink.received.size()==1 and sink.received[0].result.get("recovery_ms",0)==recovery,"guest receives the recovery duration on the matching contact")
	var malformed:Dictionary=producer.contact_result(101,ticket)
	malformed.recovery_ms=6001
	check(not sink._valid_contact(malformed),"a bad recovery duration cannot hold guest tool input")
	sink.receive_private(1,packet);sink.advance(60)
	check(sink.received.size()==1 and sink.fallback_queries==0,"duplicate event cannot repeat presentation and normal delivery makes no result query")
	var early:=FeedbackSink.new();early.attach(domain);early._starts[8]=81
	check(early.receive_private(1,packet) and early.received.is_empty() and early._early.size()==1,"early private contact is bounded until the matching accepted-start receipt")
	early.receipt(8,{"ok":true,"ticket":ticket});early.receive_private(1,packet)
	check(early.received.size()==1 and early.received[0].identity==81 and early._early.is_empty(),"reordered accepted receipt and contact event still present exactly once")
	var invalid:=FeedbackSink.new();invalid.attach(domain);invalid._track({"ok":true,"ticket":ticket},91)
	var bad_fields:Array=sender.sent[0].fields.duplicate(true);bad_fields[2].damage={"target":"Broken packet","remaining":"wrong type","maximum":30}
	var bad_packet:Dictionary=wire.unframe(wire.frame(wire.Kind.CHANGE,9,99,wire.encode_value(bad_fields)))
	invalid.receive_private(1,bad_packet)
	check(invalid.received.is_empty() and invalid._waiting.has(ticket),"malformed private damage values cannot reach typed HUD presentation or consume the valid contact")
	bad_fields=sender.sent[0].fields.duplicate(true);bad_fields[2].contact.position="not a world point"
	bad_packet=wire.unframe(wire.frame(wire.Kind.CHANGE,9,100,wire.encode_value(bad_fields)))
	invalid.receive_private(1,bad_packet)
	check(invalid.received.is_empty() and invalid._waiting.has(ticket),"malformed contact geometry cannot reach native sound/effect presentation")
	sink.close();early.close();invalid.close();sender.end()
class BuildDomain extends ActionDomain:
	var selected:Dictionary={"target":Vector3i(100,50,100),"placement_ok":true,"reason":""}
	func _building_target(_state:Dictionary,_word:int)->Dictionary:return selected.duplicate()
func paid_construction(first:RefCounted,second:RefCounted,state:Dictionary,world:Node)->void:
	world.structures.blocks=ClassDB.instantiate("NativeBlockWorld");world.add_child(world.structures.blocks)
	world.construction_inventory.gameplay=true
	var domain:=BuildDomain.new();domain.states[101]=state
	check(first.inventory.grant(101,2,first.inventory.snapshot().revision).ok,"real initiating native inventory supplies fixture bricks for isolated transaction checks")
	var slot:=-1
	for index in 32:
		if first.inventory.snapshot().slots[index].item==101:slot=index;break
	var other:PackedByteArray=second.inventory.capture_storage_snapshot();var before:PackedByteArray=first.inventory.capture_storage_snapshot()
	var revision:int=first.inventory.snapshot().revision;var word:int=world.structures.blocks.encode_block(1,0,0)
	check(not domain.place_block(101,slot,word,revision).ok and first.inventory.capture_storage_snapshot()==before,"construction refuses a native actor whose current input view is not ready")
	state.input_ready=true
	check(not domain.place_block(101,slot,65536,revision).ok and not domain.place_block(101,slot,word,revision-1).ok and first.inventory.capture_storage_snapshot()==before,"invalid native shape and stale private revision reject before world or inventory mutation")
	domain.selected.placement_ok=false;domain.selected.reason="Native placement policy refused"
	check(not domain.place_block(101,slot,word,revision).ok and first.inventory.capture_storage_snapshot()==before,"actual geometry policy refusal cannot charge construction materials")
	domain.selected.placement_ok=true;domain.selected.target=Vector3i(2000000,0,0)
	check(not domain.place_block(101,slot,word,revision).ok and first.inventory.capture_storage_snapshot()==before,"native coordinate/preparation refusal preserves the entire inventory including its revision")
	domain.selected.target=Vector3i(100,50,100)
	check(domain._bind_commands(),"the actual reflected command list discovers paid block intent without another manual packet schema")
	var token:=RefCounted.new();domain._commands.bind_actor(token,101)
	var request=preload("res://addons/tf_runtime/api/command.gd").new(1,&"gameplay.place_block",[slot,word,revision],domain.schema_version)
	var count:int=amount(first.inventory,101);var result:Dictionary=domain._commands.execute(token,request)
	check(result.ok and amount(first.inventory,101)==count-1 and world.structures.blocks.get_cell(domain.selected.target)==word,"one original prepared native commit installs a block and debits exactly the initiating profile")
	var exact:PackedByteArray=first.inventory.capture_storage_snapshot()
	check(domain._commands.execute(token,request)==result and first.inventory.capture_storage_snapshot()==exact,"an exact dispatcher retry returns the prior paid-block receipt without debiting or placing twice")
	check(not domain.place_block(101,slot,word,first.inventory.snapshot().revision).ok and first.inventory.capture_storage_snapshot()==exact and second.inventory.capture_storage_snapshot()==other,"occupied placement refuses without charging either player or altering revisions")
	var removal:Dictionary=domain.place_block(101,slot,0,first.inventory.snapshot().revision)
	check(not removal.ok and world.structures.blocks.get_cell(domain.selected.target)==word and first.inventory.capture_storage_snapshot()==exact,"a paid placement command cannot bypass ordinary tool damage by requesting free block erasure")
	if world.structures.blocks.get_cell(domain.selected.target)==0:world.structures.blocks.set_cells(PackedInt32Array([100,50,100,word])) # Restore only this native unit fixture after a retained failed assertion.
	var owner=preload("res://addons/player_runtime/construction_inventory.gd").new()
	check(domain.bind_construction(owner) and owner.action_request.is_valid(),"ordinary construction binds one reusable authority request at the API boundary")
	domain.end();check(not owner.action_request.is_valid(),"construction authority teardown releases its optional binding without leaving stale callbacks")
	state.input_ready=false
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func amount(inventory:RefCounted,item:int)->int:
	var result:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==item:result+=row.count
	return result
func actor(players:RefCounted,principal:int,world:Node,body:CharacterBody3D)->RefCounted:
	var state:Dictionary=players.owners(principal)
	state.merge({"world":world,"body":body,"origin":Vector3(0,1.68,0),"direction":Vector3.FORWARD})
	return Context.from_actor(state,0)
func concurrent_contacts(domain:RefCounted,players:RefCounted,first:RefCounted,second:RefCounted,world:Node,second_body:CharacterBody3D,presentation:RefCounted,reward:int)->void:
	# Fixed aim/contact timing isolates real native transaction attribution;
	# physical input, reach and device timing remain separate.
	domain._strikes.clear()
	var state:Dictionary=players.owners(202)
	state.merge({"principal":202,"world":world,"body":second_body,"origin":second.origin,"direction":second.direction,"generation":1,"input_ready":true})
	domain.states[202]=state
	check(presentation.admit_actor(202,8,1,false),"second native gathering actor has a distinct actual public presentation binding")
	var owners:Dictionary={101:first,202:second};var before:Dictionary={};var tickets:Dictionary={}
	for identity:int in owners:
		var owner:RefCounted=owners[identity]
		before[identity]={"inventory":owner.inventory.capture_storage_snapshot(),"amount":amount(owner.inventory,reward),"xp":owner.progression.snapshot().xp,"wear":owner.inventory.snapshot().slots[0].wear}
		tickets[identity]=domain.begin_gather(identity,0,owner.inventory.snapshot().revision,"FP_Pickaxe_Fresh_Swing",false)
	check(tickets[101].ok and tickets[202].ok and domain._strikes.size()==2,"two native private profiles admit independent authored swings before either contact")
	check(first.inventory.capture_storage_snapshot()==before[101].inventory and second.inventory.capture_storage_snapshot()==before[202].inventory,"both exact native inventories remain unchanged throughout the shared windup")
	if not tickets[101].ok or not tickets[202].ok:return
	for identity:int in owners:domain._strikes[identity].contact=0
	domain.advance_gather()
	var a:Dictionary=domain._feedback.contact_result(101,tickets[101].ticket)
	var b:Dictionary=domain._feedback.contact_result(202,tickets[202].ticket)
	check(a.get("landed",false) and b.get("landed",false) and a.damage.remaining!=b.damage.remaining,"same authority contact advance applies two distinct native hits to the same actual model identity")
	for identity:int in owners:
		var owner:RefCounted=owners[identity]
		check(amount(owner.inventory,reward)>before[identity].amount and owner.progression.snapshot().xp>before[identity].xp and owner.inventory.snapshot().slots[0].wear==before[identity].wear+1,"each concurrent native contact credits only its retained profile and pays one canonical tool wear")
	check(not domain._feedback.contact_result(101,tickets[202].ticket).ok and not domain._feedback.contact_result(202,tickets[101].ticket).ok,"concurrent native feedback tickets never disclose the other profile's contact result")
	var exact_a:PackedByteArray=first.inventory.capture_storage_snapshot();var exact_b:PackedByteArray=second.inventory.capture_storage_snapshot()
	var xp_a:PackedByteArray=first.progression.capture_storage_snapshot();var xp_b:PackedByteArray=second.progression.capture_storage_snapshot()
	domain.advance_gather()
	check(first.inventory.capture_storage_snapshot()==exact_a and second.inventory.capture_storage_snapshot()==exact_b and first.progression.capture_storage_snapshot()==xp_a and second.progression.capture_storage_snapshot()==xp_b,"later authority advance cannot repeat either concurrent native yield, wear or progression")
	check(not domain.begin_gather(101,0,first.inventory.snapshot().revision,"FP_Pickaxe_Fresh_Swing",false).ok and not domain.begin_gather(202,0,second.inventory.snapshot().revision,"FP_Pickaxe_Fresh_Swing",false).ok,"both independent recovery clocks reject overlapping native swings without changing their inventories")
func shared_profiles()->void:
	const Original=preload("res://addons/characters/runtime/human_view.gd")
	var matching:=true
	for item in 7:
		var legacy:String="tool_swing" if item==4 else Original.authored_swing_clip(item)
		var cue:String="right_straight" if item==0 else "tool_"+str(item)
		var expected:=Tools.authored_attack_profile(item,legacy)
		matching=matching and not expected.is_empty() and Tools.authored_attack_profile(item,cue)==expected
		matching=matching and Tools.authored_attack_profile((item+1)%7,cue).is_empty()
	check(matching,"Survivor and Original use the same host contact and recovery for every supported item")
	check(Tools.authored_attack_profile(1,"tool_01").is_empty() and Tools.authored_attack_profile(7,"tool_7").is_empty()
			and Tools.authored_attack_profile(-1,"tool_6").is_empty() and Tools.authored_attack_profile(1,"tool_1_fast").is_empty(),
			"unknown and malformed cues cannot choose a host clock")

func profile_cost()->void:
	# Run only on request. Time synchronous resolution without rendering or
	# the deferred contact. Exercise the unchanged and newly admitted cases separately.
	for batch in [["FP_Pickaxe_Fresh_Swing","FP_Axe_Swing","FP_Hammer_Swing","tool_swing","FP_Shovel_Swing","FP_Torch_Swing"],
			["tool_1","tool_2","tool_3","tool_4","tool_5","tool_6"],["tool_2","tool_1","tool_5","tool_6","tool_4","tool_3"]]:
		for i in 6:Tools.authored_attack_profile(i+1,batch[i])
		var times:=PackedInt64Array()
		times.resize(7)
		var accepted:=0
		var sum_seconds:=0.
		var memory:=OS.get_static_memory_usage()
		var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
		for trial in 7:
			var start:=Time.get_ticks_usec()
			for j in 12000:
				var i:int=j%6
				var profile:=Tools.authored_attack_profile(i+1,batch[i])
				if not profile.is_empty():
					accepted+=1
					sum_seconds+=profile.contact+profile.duration
			times[trial]=Time.get_ticks_usec()-start
		times.sort()
		print("SWING_COST ",batch[0]," calls=84000 accepted=",accepted," seconds=",sum_seconds," median_us_per_12000=",times[3],
				" object_delta=",int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects," static_delta=",OS.get_static_memory_usage()-memory," peak=",OS.get_static_memory_peak_usage())

func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime","structures/structures"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	if "--swing-profile-cost" in OS.get_cmdline_user_args():profile_cost()
	shared_profiles()
	await data_targeting()
	var schema:RefCounted=Items.create_inventory();Items.grant_starter_loadout(schema,true)
	var players:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	check(players.configure("shared harvest owners".sha256_buffer(),schema,Rules.create(),schema.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) and players.register_component("equipment",Items.create_equipment.bind(schema),Items.create_equipment(schema)) and players.register_component("survival",preload("res://addons/player_runtime/consumables.gd").create,preload("res://addons/player_runtime/consumables.gd").create()) and players.create_profile(101).ok and players.create_profile(202).ok,"two real durable native profiles supply independent canonical gameplay owners")
	listen_host_contacts(schema)
	var world:=WorldOwners.new();var first_body:=CharacterBody3D.new();var second_body:=CharacterBody3D.new()
	world.add_child(world.terrain)
	var first:=actor(players,101,world,first_body);var second:=actor(players,202,world,second_body)
	check(first!=null and second!=null and first.inventory!=second.inventory and first.progression!=second.progression and first.item==1 and second.item==1,"operation contexts resolve the actual profile inventory, equipped item and progression without a HUD")
	check(Context.from_actor({"ok":false},0)==null and Context.from_actor(players.owners(101),32)==null,"unbound actor and invalid native slot refuse context creation")
	var attack:=AimedAttack.new();world.world_attack=attack;check(attack.prepare(world,false),"existing damage and harvest rules bind the real native durability owner without presentation nodes")
	var asset:String=Durability.RESOURCE_MODELS.keys()[0];var reward:int=Durability.RESOURCE_MODELS[asset]
	var collection:Node3D=ClassDB.instantiate("NativeStaticBatch");collection.configure_collision_only();collection.configure_asset(asset,BoxMesh.new())
	var transforms:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(0,0,-2))]
	check(collection.upsert_transforms(PackedInt64Array([7]),transforms),"resource target has an actual stable native model placement")
	var target:Dictionary={"kind":"model","key":"model:"+asset+":7","id":7,"collection":collection,"asset":asset,"health":10000,"material":"stone","name":"Resource","position":Vector3(0,0,-2)}
	first.progression.award(800,0);first.progression.spend(Rules.MINING,first.progression.snapshot().revision)
	var first_xp:int=first.progression.snapshot().xp;var first_wear:int=first.inventory.snapshot().slots[0].durability
	var second_before:PackedByteArray=second.inventory.capture_storage_snapshot();var second_xp:PackedByteArray=second.progression.capture_storage_snapshot()
	var damage:int=first.skill_damage(Rules.MINING,Attack.TOOLS[1].stone)
	check(attack.apply_target(target.duplicate(),first),"one existing native harvest operation accepts the initiating player's data context")
	check(amount(first.inventory,reward)>0 and second.inventory.capture_storage_snapshot()==second_before and second.progression.capture_storage_snapshot()==second_xp,"resource yield and earned XP never reach another player or a host HUD")
	check(first.feedback.remaining==10000-damage and first.progression.snapshot().xp>first_xp and first.inventory.snapshot().slots[0].durability==first_wear-1,"actual initiating proficiency, XP and native tool wear share the same unchanged harvest algorithm")
	var first_after:PackedByteArray=first.inventory.capture_storage_snapshot();var learned:PackedByteArray=first.progression.capture_storage_snapshot()
	check(attack.apply_target(target.duplicate(),second) and amount(second.inventory,reward)>0 and first.inventory.capture_storage_snapshot()==first_after and first.progression.capture_storage_snapshot()==learned,"another player continues the same native resource damage while receiving only their own yield and progression")
	var damage_before:PackedByteArray=attack.durability.capture_storage_snapshot();collection.remove_instances(PackedInt64Array([7]))
	check(not attack.apply_target(target.duplicate(),first) and attack.durability.capture_storage_snapshot()==damage_before and first.inventory.capture_storage_snapshot()==first_after,"a removed native identity rejects a stale harvest without rewards, wear or durability mutation")
	# Synthetic aim and contact clock isolate the real authority scheduling/rules.
	# Physical reach/normal input is qualified by the separate real session proof.
	collection.upsert_transforms(PackedInt64Array([8]),transforms);attack.aimed=target.duplicate();attack.aimed.id=8;attack.aimed.key="model:"+asset+":8"
	var domain:=ActionDomain.new();var state:Dictionary=players.owners(101)
	state.merge({"principal":101,"world":world,"body":first_body,"origin":first.origin,"direction":first.direction,"generation":1,"input_ready":false});domain.states[101]=state
	var presentation:=preload("res://addons/addon_coop_gameplay/actor_presentation.gd").new();presentation._authority=true
	check(presentation.bind_owner(ClassDB.instantiate("NativeReplicatedValues")) and presentation.admit_actor(101,7,1,false) and domain.bind_presentation(presentation),"actual gathering authority binds the real native public presentation provider")
	var untouched:PackedByteArray=second.inventory.capture_storage_snapshot();var untouched_xp:PackedByteArray=second.progression.capture_storage_snapshot()
	var craft=preload("res://addons/player_runtime/crafting.gd");var brick:=-1
	for index in craft.RECIPES.size():
		if craft.RECIPES[index].outputs==[101,1]:brick=index;break
	check(brick>=0 and first.inventory.grant(201,4,first.inventory.snapshot().revision).ok,"existing recipe and real native inputs prepare authority crafting")
	var materials:int=amount(first.inventory,201);var bricks:int=amount(first.inventory,101);var xp:int=first.progression.snapshot().xp
	var inv_revision:int=first.inventory.snapshot().revision;var xp_revision:int=first.progression.snapshot().revision
	check(not domain.craft_items(999,brick,1,inv_revision,xp_revision).ok and not domain.craft_items(101,brick,1,inv_revision,xp_revision-1).ok and first.inventory.snapshot().revision==inv_revision,"unbound profile and stale progression refuse before crafting costs")
	check(domain.craft_items(101,brick,1,inv_revision,xp_revision).ok and amount(first.inventory,201)==materials-2 and amount(first.inventory,101)==bricks+1 and first.progression.snapshot().xp==xp+Rules.crafting_xp(craft.RECIPES[brick]),"shared craft uses the original native exchange and original XP rule exactly once")
	check(not domain.craft_items(101,brick,1,inv_revision,first.progression.snapshot().revision).ok and amount(first.inventory,101)==bricks+1,"stale carried revision cannot repeat crafting or XP")
	check(second.inventory.capture_storage_snapshot()==untouched and second.progression.capture_storage_snapshot()==untouched_xp,"craft materials, output and XP remain private to the initiating native profile")
	xp_revision=first.progression.snapshot().revision;var rank:int=first.progression.snapshot().skills[Rules.WOODCRAFT]
	check(domain.spend_skill(101,Rules.WOODCRAFT,xp_revision).ok and first.progression.snapshot().skills[Rules.WOODCRAFT]==rank+1 and not domain.spend_skill(101,Rules.WOODCRAFT,xp_revision).ok,"original native skill spend commits once and refuses a stale retry")
	check(second.progression.capture_storage_snapshot()==untouched_xp and domain._bind_commands(),"skill ownership remains private and actual reflected command registration discovers crafting and skills")
	var dispatcher:RefCounted=domain._commands;var token:=RefCounted.new();var Command=preload("res://addons/tf_runtime/api/command.gd")
	check(dispatcher.bind_actor(token,101),"shared crafting binds through the same actual reflected actor boundary")
	var request=Command.new(1,&"gameplay.craft_items",[brick,1,first.inventory.snapshot().revision,first.progression.snapshot().revision],domain.schema_version)
	var receipt:Dictionary=dispatcher.execute(token,request);var exact_inventory:PackedByteArray=first.inventory.capture_storage_snapshot();var exact_xp:PackedByteArray=first.progression.capture_storage_snapshot()
	check(receipt.ok and dispatcher.execute(token,request)==receipt and first.inventory.capture_storage_snapshot()==exact_inventory and first.progression.capture_storage_snapshot()==exact_xp,"actual dispatcher retry returns the prior crafting receipt without consuming or awarding twice")
	check(not domain.craft_items(101,brick,1001,first.inventory.snapshot().revision,first.progression.snapshot().revision).ok and first.inventory.capture_storage_snapshot()==exact_inventory,"original bounded recipe quantities remain enforced by authority")
	var other:Dictionary=players.owners(202);var other_equipment:PackedByteArray=other.equipment.capture_storage_snapshot();var other_survival:PackedByteArray=other.survival.capture_storage_snapshot()
	first.inventory.grant(301,1,first.inventory.snapshot().revision);first.inventory.grant(218,1,first.inventory.snapshot().revision)
	var clothing_slot:=-1;var food_slot:=-1
	for i in 32:
		var row:Dictionary=first.inventory.snapshot().slots[i]
		if row.item==301:clothing_slot=i
		if row.item==218:food_slot=i
	check(clothing_slot>=0 and food_slot>=0,"actual native inventory supplies original clothing and food identities")
	inv_revision=first.inventory.snapshot().revision;var equipment_revision:int=state.equipment.container_patch_state().revision
	check(not domain.wear_clothing(101,false,clothing_slot,1,inv_revision,equipment_revision).ok and first.inventory.snapshot().revision==inv_revision,"authority refuses wrong clothing location before either owner changes")
	check(domain.wear_clothing(101,false,clothing_slot,0,inv_revision,equipment_revision).ok and state.equipment.snapshot(1).slots[0].item==301 and first.inventory.snapshot().slots[clothing_slot].count==0,"ordinary equipment transaction uses the initiating native inventory and equipment owners")
	check(not domain.wear_clothing(101,false,clothing_slot,0,inv_revision,equipment_revision).ok and domain.wear_clothing(101,true,0,clothing_slot,first.inventory.snapshot().revision,state.equipment.container_patch_state().revision).ok,"stale clothing request refuses and actual native reverse transfer returns the same item")
	inv_revision=first.inventory.snapshot().revision;var condition_revision:int=state.survival.snapshot().revision
	check(not domain.consume_item(101,food_slot,inv_revision,condition_revision).ok and first.inventory.snapshot().revision==inv_revision,"native full-food refusal retains the actual carried item")
	state.survival.advance(60000);condition_revision=state.survival.snapshot().revision
	check(domain.consume_item(101,food_slot,inv_revision,condition_revision).ok and first.inventory.snapshot().slots[food_slot].count==0 and state.survival.snapshot().food_ms==state.survival.snapshot().food_max_ms,"authority consumption uses the same native food, inventory and progression transaction")
	check(not domain.consume_item(101,food_slot,inv_revision,condition_revision).ok and other.equipment.capture_storage_snapshot()==other_equipment and other.survival.capture_storage_snapshot()==other_survival,"retry cannot consume twice and never mutates another player's equipment or survival")
	paid_construction(first,second,state,world)
	first_after=first.inventory.capture_storage_snapshot()
	var revision:int=first.inventory.snapshot().revision
	check(not domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false).ok,"authority refuses gathering before a real input pose is ready")
	state.input_ready=true
	check(not domain.begin_gather(101,0,revision-1,"FP_Pickaxe_Fresh_Swing",false).ok and not domain.begin_gather(101,0,revision,"FP_Hammer_Swing",false).ok,"stale carried revisions and another tool's authored clip reject before windup")
	check(not domain.begin_gather(101,0,revision,"tool_2",false).ok and not domain.begin_gather(101,0,revision-1,"tool_1",false).ok
			and not domain._strikes.has(101) and first.inventory.capture_storage_snapshot()==first_after,
			"mismatched and stale Survivor actions leave the host inventory and clock unchanged")
	var survivor:Dictionary=domain.begin_gather(101,0,revision,"tool_1",false)
	check(survivor.ok and not domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false).ok,
			"Survivor starts one host swing and cannot repeat it through Original")
	if survivor.ok:
		domain.cancel_gather(101)
		domain._strikes[101].contact=0
		domain.advance_gather()
		check(not domain.begin_gather(101,0,revision,"tool_1",false).ok and first.inventory.capture_storage_snapshot()==first_after,
				"cancelled Survivor swing keeps recovery without rewards or wear")
		domain._strikes[101].finish=0
	var windup:Dictionary=domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false)
	check(windup.ok and not domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false).ok,"authority admits one actual authored swing and rejects overlap")
	check(presentation.native_owner.get_value(14).value==state.inventory.snapshot().slots[0].item and presentation.native_owner.get_value(15).value>0,"accepted gathering resolves the canonical held slot and public action through the same actual presentation API")
	check(domain._feedback.contact_result(101,windup.ticket).status=="preparing" and not domain._feedback.contact_result(202,windup.ticket).ok,"actual contact result remains pending before windup and cannot be read by another actor")
	domain.advance_gather()
	check(first.inventory.capture_storage_snapshot()==first_after,"authority windup cannot mutate native harvest, carried items or tool wear early")
	domain.cancel_gather(101);domain._strikes[101].contact=0;domain.advance_gather()
	check(domain._feedback.contact_result(101,windup.ticket).status=="done" and not domain._feedback.contact_result(101,windup.ticket).landed,"cancelled windup completes private feedback without inventing a landed contact")
	check(first.inventory.capture_storage_snapshot()==first_after and not domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false).ok,"cancel prevents contact while retaining recovery so retries cannot accelerate a tool")
	domain._strikes[101].finish=0
	var next_swing:Dictionary=domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false)
	check(next_swing.ok,"a completed authoritative recovery admits the next swing immediately without waiting for periodic cleanup")
	if not next_swing.ok:domain.advance_gather();domain.begin_gather(101,0,revision,"FP_Pickaxe_Fresh_Swing",false)
	domain._strikes[101].contact=0;domain.advance_gather()
	check(domain.last_gather_result.get("ok",false) and domain.last_gather_result.profile==101 and first.inventory.snapshot().slots[0].wear>0,"authority contact executes the existing native owner harvest once")
	var contact:Dictionary=domain._feedback.contact_result(101,next_swing.ticket)
	check(contact.get("status","")=="done" and contact.get("landed",false) and contact.damage==domain.last_gather_result.feedback,"authoritative native contact supplies its actual target damage and outcome through the owner-private API")
	var encoded:PackedByteArray=preload("res://addons/addon_network_peer/wire.gd").encode_value(contact)
	check(not encoded.is_empty() and not contact.contact.has("collection") and not contact.contact.has("key") and not contact.has("inventory"),"existing bounded value codec carries contact presentation without scene nodes, private inventory or world mutation commands")
	private_contact_events(domain,contact)
	first_after=first.inventory.capture_storage_snapshot();domain.advance_gather()
	check(first.inventory.capture_storage_snapshot()==first_after,"another authority tick cannot repeat a contacted swing's rewards or tool wear")
	concurrent_contacts(domain,players,first,second,world,second_body,presentation,reward)
	domain._strikes.clear();domain.states.clear()
	presentation.stop()
	var strokes=preload("res://demo/brush_stroke.gd").new()
	strokes.push_sweep(Vector3.ZERO,Vector3(.1,0,0),.65,0,false,0,false,first)
	strokes.push_sweep(Vector3(.1,0,0),Vector3(.2,0,0),.65,0,false,0,false,second)
	check(strokes.samples.size()==2 and strokes.pop_batch().size()==1 and strokes.samples.front().actor==second,"adjacent players never coalesce or share a native accounting batch")
	var rewards=preload("res://addons/player_runtime/mining_rewards.gd").new();rewards.terrain=world.terrain
	var codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var packet:PackedByteArray=codec.brush(Vector3(4,4,4),Vector3(4,3.8,4),.65,codec.CONTACT_MINING_SHAPE,false,0)
	var first_stock:PackedByteArray=first.inventory.capture_storage_snapshot()
	var second_stock:PackedByteArray=second.inventory.capture_storage_snapshot()
	check(not rewards.admit([packet,packet],[{"actor":first},{"actor":second}]) and first.inventory.capture_storage_snapshot()==first_stock and second.inventory.capture_storage_snapshot()==second_stock,"mixed-owner terrain batches reject before any reward or world mutation")
	check(rewards.admit([packet],[{"actor":first}]),"queued terrain admission retains the initiating native owners without a HUD")
	players.release(101)
	var counts:=PackedInt64Array();counts.resize(16);counts[0]=7;counts[8]=3
	world.terrain.last_edit_outcome={"epoch":1,"ticket":1,"revision":1,"status":"published","removed_samples":counts}
	var stone_before:=amount(first.inventory,201);var iron_before:=amount(first.inventory,202)
	rewards.published(AABB(),1)
	check(amount(first.inventory,201)==stone_before+7 and amount(first.inventory,202)==iron_before+3 and second.inventory.capture_storage_snapshot()==second_stock,"delayed native publication after disconnect credits only its retained initiating profile")
	first_stock=first.inventory.capture_storage_snapshot();learned=first.progression.capture_storage_snapshot();rewards.published(AABB(),1)
	check(first.inventory.capture_storage_snapshot()==first_stock and first.progression.capture_storage_snapshot()==learned,"duplicate terrain publication cannot repeat yield or XP")
	players.release(202)
	var forest=preload("res://addons/vegetation/vegetation_world.gd").new();forest.collision_only=true;root.add_child(forest)
	check(forest.initialize()==OK and forest.upsert_chunk("harvest-owner",PackedInt64Array([1,2]),[Transform3D(Basis.IDENTITY,Vector3(10,0,10)),Transform3D(Basis.IDENTITY,Vector3(12,0,10))]),"actual collision-only forest publishes a canonical two-root owner")
	check(forest.remove_root(1) and not forest.remove_root(1),"actual harvested trunk retires once while its owner reservation awaits reconciliation")
	check(forest.upsert_chunk("harvest-owner",PackedInt64Array([2]),[Transform3D(Basis.IDENTITY,Vector3(12,0,10))]) and forest._collision_sync_ok and forest.has_root(2),"canonical owner reconciliation tolerates its already harvested trunk without latching collision readiness false")
	check(forest.remove_root(2),"remaining trunk follows the same immediate native harvest path")
	forest.remove_chunk("harvest-owner")
	check(forest._collision_sync_ok and forest.statistics().trees==0 and forest.statistics().owners==0,"owner retirement after harvesting does not repeat a native deletion or leave stale reservations")
	forest.queue_free();await process_frame
	collection.free();first_body.free();second_body.free();world.storage.collection.free();world.storage.collection=null;world.free()
	print("COOP_HARVEST assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
