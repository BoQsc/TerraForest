# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real native profiles, prepared prefab/payment and canonical world journal.
## Prefabs use a fixed target. Carried objects and doors use live physics
## and serialized commands. A physical multi-computer run remains separate.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const JOURNAL_WORLD:="private building event journal"
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const Rules=preload("res://addons/player_runtime/progression_rules.gd")
var checks:=0
var failures:=0
class TerrainFlags extends Node3D:
	const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
	var edit_ticket:=0
	var density_revision:=0
	var edit_admission:Callable
	var target_ready:=true
	var member:RefCounted
	signal message_changed(text:String)
	func try_placement_target(point:Vector3,_normal:Vector3)->Dictionary:
		return {"status":"hit","cell":Vector3i(point.round())+Vector3i.UP} if target_ready else {}
	func edit(packet:PackedByteArray,_start:Vector3,_end:Vector3,_time:int,_commands:Array[PackedByteArray],members:Array[Dictionary])->bool:
		var commands:Array[PackedByteArray]=[packet]
		if not edit_admission.call(commands,members):return false
		member=members[0].actor;edit_ticket+=1;pending_edit=true
		return true
	var world_ready:=true
	var stopping:=false
	var pending_edit:=false
	var foreground_brush:=false
	var focus:=Vector3.INF
	var epoch:=1
	var changed_since_save:=false
	func is_collision_region_ready(_bounds:AABB)->bool:return true
class NativeWorld extends Node3D:
	var terrain:=TerrainFlags.new()
	var loading_active:=false
	var shutdown_requested:=false
	var persistence=preload("res://addons/world_runtime/world_persistence.gd").new()
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var construction_inventory=preload("res://addons/player_runtime/construction_inventory.gd").new()
	var package_context=preload("res://addons/tf_runtime/engine/world_context.gd").new()
	var structure_mode:=true
	var structure_prefab_index:=0
	var structure_prefabs:Array[Resource]=[]
	var allowed:=true
	var protected_bounds:Array=[]
	var entries:Array[Dictionary]=[]
	var model_tool:Dictionary={}
	var ground_cover:Node3D
	var ground_interaction=preload("res://addons/world_ecosystem/ground_interaction.gd").new()
	var mining_rewards=preload("res://addons/player_runtime/mining_rewards.gd").new()
	var doors:Node
	var ground_enabled:=true
	func model_entries()->Array[Dictionary]:return entries
	func construction_site_ready(_bounds:AABB)->bool:return allowed
	func construction_protections()->Array:return protected_bounds
	func construction_recipes()->Dictionary:return {"fixture.building.model":PackedInt64Array([102,1])}
class Actors extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var states:Dictionary={}
	func actor_context(actor:int)->Dictionary:return states.get(actor,{"ok":false})
class Builder extends "res://addons/addon_coop_gameplay/construction_actions.gd":
	var asset:Resource
	var replay:RefCounted
	var target:=Vector3i(810,52,912)
	var available:=true
	func _resolve(identity:String,fingerprint:String)->Resource:return asset if available and identity=="fixture" and fingerprint=="native" else null
	func _replay()->RefCounted:return replay
	func _target(_state:Dictionary)->Dictionary:return {"target":target,"placement_ok":true}
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func count(inventory:RefCounted,item:int)->int:
	var total:=0
	for row:Dictionary in inventory.snapshot().slots:
		if row.item==item:total+=int(row.count)
	return total
func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime","structures/structures","world_runtime/world_runtime","vegetation_runtime/vegetation_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var schema:RefCounted=Items.create_inventory();var players:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	check(players.configure("native private building owners".sha256_buffer(),schema,Rules.create(),schema.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) and players.create_profile(101).ok and players.create_profile(202).ok,"real native durable profiles configure independent building inventories")
	var first:Dictionary=players.owners(101);var other:Dictionary=players.owners(202)
	first.inventory.grant(101,4,first.inventory.snapshot().revision);first.inventory.grant(102,4,first.inventory.snapshot().revision)
	var before:PackedByteArray=first.inventory.capture_storage_snapshot();var untouched:PackedByteArray=other.inventory.capture_storage_snapshot()
	var world:=NativeWorld.new();world.structures.collision_only=true;world.add_child(world.structures);world.add_child(world.terrain);root.add_child(world)
	check(world.structures.prepare(),"actual native block facade and queries configure without generation or imported art")
	await adjacent_cells(world)
	var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	var model:Node3D=world.structures.register_model("fixture.building.model",mesh)
	var distant:Node3D=world.structures.register_model("fixture.streaming.model",mesh)
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	check(asset.configure_attachment_envelope(AABB(Vector3(-.5,0,-.5),Vector3(3,1,1))),"authored envelope includes the complete attached native model")
	check(model!=null and asset.configure(PackedInt32Array([0,0,0,1])) and asset.configure_model_attachments([{"model":"fixture.building.model","transform":Transform3D(Basis.IDENTITY,Vector3(2,.5,0))}]),"real native building contains a paid block and an attached native model")
	# Model asset registration publishes its deferred global initialization.
	# Production attaches journal observers after prepared-world readiness.
	await process_frame
	await process_frame
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure(JOURNAL_WORLD.sha256_buffer(),7)
	var replay=preload("res://addons/addon_coop_gameplay/world_source.gd").new();replay._native=ClassDB.instantiate("NativeWorldReplay");replay._authority=true;replay._key="fixture.world";replay._journal=journal;replay._blocks=weakref(world.structures.blocks)
	replay.failed.connect(func(reason:String)->void:print("CONSTRUCTION_SOURCE_FAILURE ",reason))
	var model_key:="fixture.world/model/"+"fixture.building.model".sha256_text();replay._models[model_key]=weakref(model)
	world.structures.blocks.cells_changed.connect(replay._blocks_published);model.obstacles_changed.connect(replay._model_published.bind(model_key))
	var published:={"blocks":AABB(),"models":AABB()}
	world.structures.blocks.cells_changed.connect(func(bounds:AABB):published.blocks=bounds)
	model.obstacles_changed.connect(func(bounds:AABB):published.models=bounds)
	var body:=CharacterBody3D.new();world.add_child(body);body.position=Vector3(810,52,910)
	first.merge({"world":world,"body":body,"origin":Vector3(810,53.6,910),"direction":Vector3.FORWARD,"generation":1,"input_ready":true})
	var actors:=Actors.new();actors.states[first.profile]=first;actors._server=true
	var builder:=Builder.new();builder.attach(actors);builder.asset=asset;builder.replay=replay;actors._building=builder
	asset.set_meta("tf_variant_id","a8231f5b5fdb4018bd2d602ae770138c");asset.set_meta("tf_variant_schema",1)
	world.structure_prefabs=[asset];world.construction_inventory.action_request=actors.build_from_controls;world.construction_inventory.prefab_request=builder.request
	var driver=preload("res://addons/player_runtime/player_driver.gd").new();driver._game=weakref(world)
	check(driver.shared_asset()==asset,"actual shared input admits a native saved addon variant through the per-player placement binding")
	world.construction_inventory.prefab_request=Callable();driver._catalog_changed(0)
	check(driver.shared_asset()==null,"without per-player binding the original M05 authoring-owner restriction remains enforced")
	world.construction_inventory.action_request=Callable();driver._game=null
	check(not builder.begin_variant(first.profile,"missing","native",0,first.inventory.snapshot().revision).ok and first.inventory.capture_storage_snapshot()==before,"unpublished definition cannot prepare or debit a private inventory")
	check(not builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision-1).ok and first.inventory.capture_storage_snapshot()==before,"stale private inventory refuses before native preparation")
	var started:Dictionary=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision)
	check(started.ok and not builder.quiesce() and first.inventory.capture_storage_snapshot()==before,"accepted native preparation retains all materials until its joint commit")
	check(not builder.outcome(other.profile,started.ticket).ok,"another stable actor cannot read an owner's private building outcome")
	builder.release(first.profile)
	check(builder.quiesce() and first.inventory.capture_storage_snapshot()==before and model.get_ids().is_empty(),"disconnect before prepared commit cancels without materials, models or block mutations")
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision);first.generation=2
	builder._advance_job()
	check(builder.outcome(first.profile,started.ticket).status=="refused" and first.inventory.capture_storage_snapshot()==before,"actor generation is revalidated after asynchronous native preparation")
	first.generation=1;world.allowed=false
	check(not builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision).ok and first.inventory.capture_storage_snapshot()==before,"original world placement policy refuses before any payment")
	world.allowed=true;builder.available=false
	check(not builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision).ok,"missing published content cannot silently place a different definition")
	builder.available=true
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision)
	first.inventory.grant(102,1,first.inventory.snapshot().revision)
	var revised:PackedByteArray=first.inventory.capture_storage_snapshot()
	builder._advance_job()
	check(builder.outcome(first.profile,started.ticket).status=="refused" and first.inventory.capture_storage_snapshot()==revised,"inventory mutation during native preparation refuses without a partial debit or overwrite")
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision);builder.available=false
	builder._advance_job()
	check(builder.outcome(first.profile,started.ticket).status=="refused" and first.inventory.capture_storage_snapshot()==revised,"definition withdrawal during native preparation refuses before payment")
	builder.available=true
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision)
	world.terrain.epoch+=1;builder._advance_job()
	check(builder.outcome(first.profile,started.ticket).status=="refused" and first.inventory.capture_storage_snapshot()==revised,"world epoch changes cannot pay against stale native preparation")
	check(actors._bind_commands(),"actual callable discovery registers building start and owner-only outcome APIs")
	check(distant.upsert_instances(PackedInt64Array([1]),PackedFloat32Array([1,0,0,1,0,1,0,1,0,0,1,1])),"prepare an unrelated model region far from the building")
	var cold:PackedByteArray=distant.capture_region(Vector3i.ZERO)
	var history:RefCounted=ClassDB.instantiate("NativeStaticHistory")
	check(history.configure([distant],1048576,256) and history.unload_region(distant,cold),"a distant collection pages out before construction")
	var admission:int=history.begin_region_admission(distant,cold)
	check(admission>0 and distant.region_admission_stats().active,"a native region upload overlaps the ordinary building request")
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision)
	if builder._jobs.has(first.profile):
		builder._jobs[first.profile].retry_at=0
		builder.target+=Vector3i.RIGHT
		builder._advance_job()
		builder.target-=Vector3i.RIGHT
	check(started.ok and builder.outcome(first.profile,started.ticket).get("status")=="refused" and first.inventory.capture_storage_snapshot()==revised,"changing aim while streaming cancels the queued site before any payment")
	started=builder.begin_variant(first.profile,"fixture","native",0,first.inventory.snapshot().revision)
	if builder._jobs.has(first.profile):
		builder._jobs[first.profile].wait_until=0
		builder._advance_job()
	check(started.ok and builder.outcome(first.profile,started.ticket).get("status")=="refused" and first.inventory.capture_storage_snapshot()==revised,"a region that stays busy times out cleanly without a late placement")
	var token:=RefCounted.new();actors._commands.bind_actor(token,first.profile)
	var request=preload("res://addons/tf_runtime/api/command.gd").new(1,&"construction.begin_variant",["fixture","native",0,first.inventory.snapshot().revision],actors.schema_version)
	started=actors._commands.execute(token,request)
	check(started.ok and actors._commands.execute(token,request)==started and builder._jobs.size()==1,"duplicate actual reflected intent returns the same preparation ticket and creates one native job")
	builder._advance_job()
	check(not builder.quiesce() and first.inventory.capture_storage_snapshot()==revised and model.get_ids().is_empty(),"a streaming collection delays preparation without losing the click or spending materials")
	for step in 32:
		if not distant.region_admission_stats().active:break
		history.advance_region_admission(distant,admission,1,65536,500)
	check(not distant.region_admission_stats().active,"the model owner can complete streaming independently")
	for frame in 64:
		builder._advance_job();replay.advance()
		if builder.quiesce():break
		await process_frame
	var outcome:Dictionary=builder.outcome(first.profile,started.get("ticket",""))
	print("CONSTRUCTION_NATIVE_OUTCOME ",JSON.stringify({"result":outcome,"jobs":builder._jobs.size(),"source_failed":replay._failed,"journal_sequence":journal.state().sequence}))
	check(outcome.get("status","")=="placed" and int(outcome.get("cursor",0))>0,"building finishes only after its complete structural commit reaches the actual native world journal")
	check(count(first.inventory,101)==3 and count(first.inventory,102)==4 and other.inventory.capture_storage_snapshot()==untouched,"original compiled block/model recipe charges exactly the initiating native inventory")
	check(world.structures.blocks.get_cell(builder.target)==1 and model.get_ids().size()==1,"the same native prepared commit installs both real block and model owners")
	check(published.blocks==asset.placement_bounds(builder.target,0) and published.models==published.blocks,"native paid publication reports the exact authored envelope for both owners at distant world coordinates")
	var exact:PackedByteArray=first.inventory.capture_storage_snapshot()
	check(actors._commands.execute(token,request)==started and first.inventory.capture_storage_snapshot()==exact and model.get_ids().size()==1,"late retry after committed publication cannot place or charge a second building")
	var encoded:Dictionary=journal.encode_after(0);var decoded:Dictionary=journal.decode_batch(encoded.bytes,0)
	check(decoded.ok and decoded.commits.size()==1 and decoded.commits[0].changes.size()==2,"paid native prefab publishes exactly one coherent block/model journal transaction")
	check(replay.publication_cursor(replay.last_structure_order)==decoded.through,"placement completion cursor identifies its own actual coherent journal publication")
	check(replay.begin_structure() and replay.last_structure_order==0 and replay.finish_structure() and replay.last_structure_order==0,"an empty native capture cannot inherit an earlier paid placement's publication")
	await competing_builders(actors,builder,replay,world,first,other,model,journal)
	await carried_objects(actors,builder,replay,world,first,other,model,journal)
	actors.end();replay.end();world.free();await process_frame
	print("COOP_CONSTRUCTION checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func adjacent_cells(world:Node3D)->void:
	var query=preload("res://addons/structures/construction_target.gd")
	var wall:=StaticBody3D.new();wall.collision_layer=2
	var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();wall.add_child(shape)
	wall.position=Vector3(10.5,10.5,10.5);world.add_child(wall)
	await physics_frame;await physics_frame
	for axis:Vector3 in [Vector3.UP,Vector3.RIGHT,Vector3.FORWARD]:
		var bounds:=AABB(Vector3(10,10,10)+axis,Vector3.ONE)
		check(query.clear(world,bounds),"shared block touching a support face can be placed "+str(axis))
		bounds.position-=axis*.05
		check(not query.clear(world,bounds),"real overlap with solid model remains blocked "+str(axis))
	wall.collision_layer=4
	await physics_frame;await physics_frame
	check(not query.clear(world,AABB(Vector3(10,10,10),Vector3.ONE)),"shared placement still protects a player")
	wall.free()

func round_trip(actors:RefCounted,token:RefCounted,request:RefCounted)->Dictionary:
	var received:=Wire.decode_command(Wire.unframe(Wire.encode_command(request,7)))
	if received==null:return {"ok":false,"reason":"Command encoding failed"}
	var receipt:Dictionary=actors._commands.execute(token,received)
	var decoded:=Wire.decode_value(Wire.encode_value(receipt))
	check(decoded.ok and decoded.value==receipt,"gameplay receipt round-trips through the network codec")
	return receipt

func carried_objects(actors:RefCounted,builder:RefCounted,replay:RefCounted,world:Node,first:Dictionary,other:Dictionary,model:Node3D,journal:RefCounted)->void:
	var floor_body:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new()
	box.size=Vector3(10,1,10);shape.shape=box;floor_body.add_child(shape);floor_body.position.y=-.5;world.terrain.add_child(floor_body)
	world.model_tool.history=ClassDB.instantiate("NativeStaticHistory")
	world.entries.append({"title":Items.Objects.TITLES[701],"mesh":BoxMesh.new(),"collection":model,"scale":Vector3.ONE})
	world.construction_inventory.gameplay=true;world.terrain.changed_since_save=false
	check(world.model_tool.history.configure([model],1048576,256),"shared furniture uses real persistent model history")
	other.body.position=Vector3(.32,0,2);other.origin=other.body.position+Vector3.UP*1.6;other.direction=Vector3(0,-1.6,-2).normalized()
	await physics_frame;await physics_frame
	var inventory:RefCounted=other.inventory
	check(inventory.grant(701,2,inventory.snapshot().revision).ok,"second profile carries two tables")
	var slot:=-1
	for index in inventory.snapshot().slots.size():
		if inventory.snapshot().slots[index].item==701:slot=index;break
	var revision:int=inventory.snapshot().revision
	var before:PackedByteArray=inventory.capture_storage_snapshot();var untouched:PackedByteArray=first.inventory.capture_storage_snapshot()
	var prior:int=model.get_ids().size();var cursor:int=journal.state().sequence
	check(not builder.place_object(other.profile,slot,701,1,false,revision-1).ok and not builder.place_object(other.profile,slot,702,1,false,revision).ok and not builder.place_object(other.profile,slot,701,4,false,revision).ok,"stale revision, different item and invalid rotation are refused")
	other.input_ready=false
	check(not builder.place_object(other.profile,slot,701,1,false,revision).ok,"unready actor cannot place an object")
	other.input_ready=true;other.direction=Vector3.UP
	check(not builder.place_object(other.profile,slot,701,1,false,revision).ok,"no nearby support under authoritative aim refuses the click")
	other.direction=Vector3(0,-1.6,-2).normalized()
	world.protected_bounds=[AABB(Vector3(-.4,0,-.4),Vector3(.8,1.8,.8))]
	var occupied:Dictionary=builder.place_object(other.profile,slot,701,1,false,revision)
	check(not occupied.ok and "Move clear" in occupied.reason,"another player's protected body blocks the actual fitted object")
	world.protected_bounds=[]
	check(inventory.capture_storage_snapshot()==before and model.get_ids().size()==prior and journal.state().sequence==cursor,"refusals keep materials, models and journal untouched")
	var token:=RefCounted.new();actors._commands.bind_actor(token,other.profile)
	var request=preload("res://addons/tf_runtime/api/command.gd").new(1,&"construction.place_object",[slot,701,1,true,revision],actors.schema_version)
	var result:=round_trip(actors,token,request)
	check(result.ok and actors._commands.execute(token,request)==result,"duplicate reflected free-placement command returns one receipt "+str(result))
	check(result.get("placement_slot",-1)==slot and result.get("placement_item",0)==701,"the placement gesture follows the paid table and belt slot")
	check(count(inventory,701)==1 and first.inventory.capture_storage_snapshot()==untouched and model.get_ids().size()==prior+1,"placement spends only one table from the initiating profile")
	check(world.terrain.changed_since_save and not replay.quiesce(),"successful insertion marks the save and waits for publication")
	replay.advance()
	var decoded:Dictionary=journal.decode_batch(journal.encode_after(cursor).bytes,cursor)
	check(decoded.ok and decoded.commits.size()==1 and decoded.commits[0].changes.size()==1 and replay.quiesce(),"one table produces one native model journal change")
	var remote:Node3D=ClassDB.instantiate("NativeStaticBatch");remote.configure_collision_only()
	var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	remote.configure_asset("fixture.building.model",mesh);root.add_child(remote)
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	receiver._native=ClassDB.instantiate("NativeWorldReplay");receiver._scene=weakref(world);receiver._key=replay._key
	receiver._models[replay._models.keys()[0]]=weakref(remote);receiver._cursor=cursor
	receiver.accept_batch(decoded);receiver.advance();receiver.advance()
	var ids:PackedInt64Array=remote.get_ids()
	check(ids.size()==1 and remote.get_instance(ids[0])==model.get_instance(ids[0]) and receiver.cursor()==decoded.through,"independent client installs the same stable table ID and rotated transform")
	check(not builder.place_object(other.profile,slot,701,1,true,inventory.snapshot().revision).ok and count(inventory,701)==1,"a second click at an occupied location keeps the remaining table")
	floor_body.position=Vector3(10,-.5,10)
	other.body.position=Vector3(10,0,12);other.origin=other.body.position+Vector3.UP*1.6
	await physics_frame;await physics_frame
	var host=preload("res://addons/world_ecosystem/ground_cover.gd").new()
	var client=preload("res://addons/world_ecosystem/ground_cover.gd").new()
	for cover:Node3D in [host,client]:
		cover.removed=ClassDB.instantiate("NativeGroundCoverState");cover.removed.bind_world(1703,1)
	host.terrain=world.terrain;host.picker=ClassDB.instantiate("NativeGroundCoverPicker");host.resident[Vector2i.ZERO]=[]
	world.ground_cover=host;world.ground_interaction.cover=host
	world.ground_interaction.scene_ray=func(from:Vector3,to:Vector3)->Dictionary:return world.structures.blocks.raycast_scene(from,to,7)
	replay._ground=weakref(host);receiver._ground=weakref(client);host.edits_changed.connect(replay._ground_published)
	check(inventory.grant(205,2,inventory.snapshot().revision).ok,"second profile carries grass clumps")
	for index in inventory.snapshot().slots.size():
		if inventory.snapshot().slots[index].item==205:slot=index;break
	revision=inventory.snapshot().revision
	check(not builder.place_ground(other.profile,slot,205,revision-1).ok and not builder.place_ground(other.profile,slot,206,revision).ok,"stale or substituted ground-cover requests are refused")
	request=preload("res://addons/tf_runtime/api/command.gd").new(2,&"construction.place_ground",[slot,205,revision],actors.schema_version)
	result=round_trip(actors,token,request)
	check(result.ok and actors._commands.execute(token,request)==result and count(inventory,205)==1 and first.inventory.capture_storage_snapshot()==untouched,"one shared planting consumes one clump only from its owner "+str(result))
	check(not builder.place_ground(other.profile,slot,205,inventory.snapshot().revision).ok and count(inventory,205)==1,"ground awaiting resampling refuses a duplicate planting without spending")
	replay.advance()
	decoded=journal.decode_batch(journal.encode_after(receiver.cursor()).bytes,receiver.cursor())
	receiver.accept_batch(decoded);receiver.advance();receiver.advance()
	check(client.removed.query(Vector2i.ZERO)[2].ids.size()==1 and client.removed.capture_storage_snapshot()==host.removed.capture_storage_snapshot() and receiver.quiesce(),"client replays the planted identity and pose with the same storage bytes")
	receiver._scene=null;receiver.end();host.free();client.free();remote.free()
	floor_body.position.y=9.5;other.body.position.y=10;other.origin.y=11.6
	await physics_frame;await physics_frame
	var terrain:Node=world.terrain;var rewards:RefCounted=world.mining_rewards
	rewards.terrain=terrain;replay._scene=weakref(world);replay._prior_edit_admission=rewards.admit;terrain.edit_admission=replay._admit_edit
	check(inventory.grant(211,2,inventory.snapshot().revision).ok,"second profile carries soil")
	for index in inventory.snapshot().slots.size():
		if inventory.snapshot().slots[index].item==211:slot=index;break
	revision=inventory.snapshot().revision
	terrain.target_ready=false
	check(not builder.place_ground(other.profile,slot,211,revision).ok and inventory.snapshot().revision==revision,"unavailable terrain selection cannot debit the player")
	terrain.target_ready=true
	request=preload("res://addons/tf_runtime/api/command.gd").new(3,&"construction.place_ground",[slot,211,revision],actors.schema_version)
	result=round_trip(actors,token,request)
	check(result.ok and actors._commands.execute(token,request)==result and count(inventory,211)==1 and terrain.member!=null and terrain.member.inventory==inventory,"shared terrain passes the initiating actor through ordinary edit admission "+str(result))
	check(not builder.place_ground(other.profile,slot,211,inventory.snapshot().revision).ok,"a pending stamp blocks a concurrent debit")
	terrain.pending_edit=false
	var denied:={"epoch":terrain.epoch,"ticket":terrain.edit_ticket,"status":"unchanged"}
	rewards.resolved(denied);rewards.resolved(denied)
	check(count(inventory,211)==2 and rewards.payment.is_empty() and other.rewards.get_pending().is_empty() and first.inventory.capture_storage_snapshot()==untouched,"an unchanged terrain outcome refunds the initiating player exactly once")
	replay._scene=null
	await shared_door(actors,builder,replay,world,other,journal,token)

func door_owner(world:Node,source:RefCounted,closed:PackedFloat32Array)->Dictionary:
	var catalog:Dictionary=preload("res://addons/structures/door_catalog.gd").register(world.structures)
	var batch:Node3D=catalog.collection
	world.doors=preload("res://addons/structures/door_interaction.gd").new()
	check(world.doors.prepare(world) and batch.upsert_instances(PackedInt64Array([7]),closed),"real wooden door has authored motion, collision and stable identity")
	batch.set_collision_focus(batch.to_global(Vector3(10,10,10)))
	var key:String=source._key+"/model/"+catalog.id.sha256_text()
	source._models[key]=weakref(batch)
	source._bind_doors(world)
	check(world.doors.is_physics_processing(),"shared doors tick even without a local editor or player")
	world.doors.set_physics_process(false) # Drive the two clocks independently.
	return world.doors.for_collection(batch)

func deliver_motion(journal:RefCounted,view:RefCounted)->void:
	var cursor:int=view.cursor()
	var batch:Dictionary=journal.decode_batch(journal.encode_after(cursor).bytes,cursor)
	view.accept_batch(batch)
	for tick in 16:
		view.advance()
		if view._failed or view.cursor()==batch.through:break
		await physics_frame;await process_frame
	check(not view._failed and view.cursor()==cursor+1,"one motion transition reaches collision readiness before the next batch")

func exchange_history(sender:RefCounted,receiver:RefCounted)->bool:
	for packet:PackedByteArray in sender.drain():
		if not receiver.receive(packet):return false
	return true

func guest_door_range(journal:RefCounted,cursor:int,key:String,closed:PackedFloat32Array,distance:int,crowded:bool)->void:
	var sender:RefCounted=ClassDB.instantiate("NativeSessionCatchup")
	var guest:RefCounted=ClassDB.instantiate("NativeSessionCatchup")
	var nonce:=JOURNAL_WORLD.sha256_buffer().slice(0,16)
	check(sender.configure_sender(journal,nonce,cursor) and guest.configure_receiver(JOURNAL_WORLD.sha256_buffer(),7,nonce,cursor),"guest receives the live door journal at %d m"%distance)
	for step in 16:
		if not exchange_history(sender,guest) or not exchange_history(guest,sender) or guest.state().pending:break
	check(guest.state().pending and sender.state().cursor==cursor and sender.state().inflight_bytes==1,"host waits for the guest scene after delivery with one byte in flight")
	if not guest.state().pending:
		guest.close();sender.close();return
	var decoded:Dictionary=guest.pending()
	var scene:=NativeWorld.new();scene.position=Vector3(256+distance,0,0)
	scene.structures.collision_only=true
	scene.add_child(scene.structures);scene.add_child(scene.terrain);root.add_child(scene)
	var view=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	view._native=ClassDB.instantiate("NativeWorldReplay");view._scene=weakref(scene)
	view._key=key;view._cursor=decoded.after
	var entry:=door_owner(scene,view,closed)
	var batch:Node3D=entry.collection
	var location:=scene.to_global(Vector3(10,10,10))
	scene.terrain.focus=location+Vector3.RIGHT*distance
	if crowded:
		# Fill the normal native selection budget with closer doors. No
		# changes to the radius or the number of bodies allowed per collection.
		var ids:=PackedInt64Array();var poses:=PackedFloat32Array()
		for i in batch.collision_stats().instance_limit:
			ids.append(i+100)
			var pose:=closed.duplicate();pose[3]+=distance-16+(i%16)*2;pose[11]+=4+(i/16)
			poses.append_array(pose)
		check(batch.upsert_instances(ids,poses),"closer doors fill the normal collision budget")
	batch.set_collision_focus(batch.to_local(scene.terrain.focus))
	for step in 48:await physics_frame
	var local:=distance<5
	if local:
		# Delay native selection for one nearby change.
		batch.set_collision_focus(batch.to_local(location)+Vector3.RIGHT*128)
		for step in 2:await physics_frame
	check(not batch.collision_body_for(7).is_valid(),"guest starts without the test leaf's collision body at %d m"%distance)
	var receipts:Array=[]
	view.batch_applied.connect(func(through:int):
		if guest.acknowledge_applied(through):receipts.append(through)
		else:check(false,"native history accepts the guest scene receipt"))
	view.accept_batch(decoded)
	view.advance();view.advance()
	var bounds:AABB=batch.instance_obstacle_bounds(7)
	print("GUEST_DOOR_RANGE ",JSON.stringify({"distance":distance,"waiting":view._waiting,"render":scene.structures.is_model_render_region_ready(bounds),"collision":scene.structures.is_collision_region_ready(bounds),"deferred":batch.collision_stats().budget_deferred,"cursor":view.cursor(),"target":decoded.through}))
	if local:
		check(view.cursor()==decoded.after and receipts.is_empty() and view._waiting=="model_collision" and sender.state().inflight_bytes==1,"nearby door waits for actual collision publication")
		check(not view._model_collision_ready(scene,bounds.expand(scene.terrain.focus+Vector3.RIGHT*96)),"a large changed region still requires collision for its nearby portion")
		batch.set_collision_focus(batch.to_local(scene.terrain.focus))
	for step in 20:
		if view.cursor()==decoded.through:break
		await physics_frame;view.advance()
	check(not view._failed and receipts==[decoded.through] and entry.state.is_open(7),"guest confirms the installed hinge once at %d m, including when outside local collision coverage"%distance)
	check(exchange_history(guest,sender) and sender.state().cursor==cursor+1 and sender.state().inflight_bytes==0,"host receives the guest confirmation before any approach at %d m"%distance)
	guest.close();sender.close()
	if not local:
		check(not batch.collision_body_for(7).is_valid(),"distant replay does not force a new physics body")
		scene.terrain.focus=location
		batch.set_collision_focus(batch.to_local(location))
		for step in 12:await physics_frame
	check(batch.collision_body_for(7).is_valid() and scene.structures.is_collision_region_ready(bounds),"approaching the leaf publishes collision for the installed pose")
	view._scene=null;view.end();scene.free()

func shared_door(actors:RefCounted,builder:RefCounted,replay:RefCounted,world:Node,actor:Dictionary,journal:RefCounted,token:RefCounted)->void:
	var fences:=[]
	var session=preload("res://addons/addon_game_session/session_service.gd").new()
	session._server=true;session._public_host=true;session._world_source=replay
	var input_view:int=session.view
	replay.changed.connect(session._world_source_changed)
	replay.motion_committed.connect(session._world_motion_committed)
	replay.placement_started.connect(session._world_placement_started)
	replay.changed.connect(func():fences.append("reset"))
	replay.motion_committed.connect(func():fences.append("motion"))
	var closed:=PackedFloat32Array([1,0,0,10,0,1,0,10,0,0,1,10])
	var entry:=door_owner(world,replay,closed)
	var asset:String=entry.id
	var batch:Node3D=entry.collection
	var remote:=NativeWorld.new();remote.position.x=32;remote.structures.collision_only=true
	remote.add_child(remote.structures);remote.add_child(remote.terrain);root.add_child(remote)
	var view=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	view._native=ClassDB.instantiate("NativeWorldReplay");view._scene=weakref(remote);view._key=replay._key
	view.failed.connect(func(reason:String)->void:print("DOOR_REPLAY_FAILURE ",reason))
	var replica:=door_owner(remote,view,closed)
	var client:Node3D=replica.collection
	actor.body.position=Vector3(10.5,10,12);actor.origin=actor.body.position+Vector3.UP*1.6;actor.direction=Vector3.FORWARD
	for tick in 12:await physics_frame;await process_frame
	var key:String=replay._key+"/model/"+asset.sha256_text()
	batch.obstacles_changed.connect(replay._model_published.bind(key))
	var cursor:int=journal.state().sequence;var stock:PackedByteArray=actor.inventory.capture_storage_snapshot()
	view._cursor=cursor
	var expected:=hash(closed)
	check(not builder.toggle_door(actor.profile,asset,8,expected,actor.inventory.get_revision()).ok,"wrong door identity cannot change the aimed leaf")
	world.protected_bounds=[AABB(Vector3(10.1,10,9.3),Vector3(.8,1.8,.8))]
	var occupied:Dictionary=builder.toggle_door(actor.profile,asset,7,expected,actor.inventory.get_revision())
	check(not occupied.ok and "clear" in occupied.reason and batch.get_instance(7)==closed and journal.state().sequence==cursor,"a second pawn in the swing blocks the door without publication "+str(occupied))
	world.protected_bounds=[]
	var request=preload("res://addons/tf_runtime/api/command.gd").new(4,&"construction.toggle_door",[asset,7,expected,actor.inventory.get_revision()],actors.schema_version)
	var result:=round_trip(actors,token,request)
	check(result.ok and actors._commands.execute(token,request)==result and entry.state.is_open(7) and entry.state.is_moving(7) and batch.get_instance(7)==closed,"one reflected request starts the handle before the leaf moves "+str(result))
	check(not builder.toggle_door(actor.profile,asset,7,expected,actor.inventory.get_revision()).ok and entry.state.is_open(7),"a stale second click does not close an already opened door")
	replay.advance()
	var decoded:Dictionary=journal.decode_batch(journal.encode_after(cursor).bytes,cursor)
	check(decoded.ok and decoded.commits.size()==1 and decoded.commits[0].changes[0].codec==replay.MOTION_CODEC and actor.inventory.capture_storage_snapshot()==stock,"one start reaches the journal without touching private items")
	await guest_door_range(journal,cursor,replay._key,closed,3,false)
	await guest_door_range(journal,cursor,replay._key,closed,37,true)
	await guest_door_range(journal,cursor,replay._key,closed,96,false)
	view.accept_batch(decoded);view.advance();view.advance()
	check(not view._failed and view.cursor()==decoded.through and entry.visuals.has(7) and replica.visuals.has(7) and client.is_instance_visual_hidden(7),"both owners replace the batched door with its moving hardware")
	if not replica.visuals.has(7):view._scene=null;view.end();remote.free();return
	var rig:Node3D=replica.visuals[7]
	var handle:Transform3D=rig.get_node("HandleFrontPivot").transform
	var latch:Transform3D=rig.get_node("LatchPivot").transform
	var body:RID=client.collision_body_for(7)
	world.doors._physics_process(.1);remote.doors._physics_process(.1)
	check(not rig.get_node("HandleFrontPivot").transform.is_equal_approx(handle) and not rig.get_node("LatchPivot").transform.is_equal_approx(latch) and client.get_instance(7)==closed,"guest sees the lever press and latch retract during the opening hold")
	for tick in 4:
		world.doors._physics_process(.1);remote.doors._physics_process(.1);replay.advance()
	var mid:PackedFloat32Array=batch.get_instance(7)
	check(mid!=closed and mid==client.get_instance(7) and body.is_valid() and body==client.collision_body_for(7) and replica.state.is_moving(7) and replica.state.motion_state(7).fraction<1,"host and guest reach an identical intermediate pose with a live collision body")
	check(journal.state().sequence==cursor+1 and replay.quiesce(),"intermediate collision updates never flood the world journal")
	check(fences==["motion"],"guest receives the door start without restarting player input during the swing")
	var saved:Dictionary=world.persistence.store.capture().sections
	var public_view:Dictionary=world.persistence.store.public_sections(saved)
	check(public_view.ok and public_view.sections.keys()==["door_hinges"] and public_view.sections.door_hinges==entry.state.capture_storage_snapshot(),"a joining guest receives mid-swing hinges without the private lock ledger")
	var blocker:=StaticBody3D.new();blocker.collision_layer=1<<16;blocker.collision_mask=0
	var shape:=CollisionShape3D.new();shape.shape=BoxShape3D.new();blocker.add_child(shape)
	blocker.position=Vector3(10.5,11,9.5);world.add_child(blocker)
	for tick in 3:await physics_frame;await process_frame
	world.doors._physics_process(.1);replay.advance()
	await deliver_motion(journal,view)
	for tick in 4:remote.doors._physics_process(.1)
	check(entry.state.is_blocked(7) and client.get_instance(7)==mid and replica.visuals.has(7),"a host-only obstacle holds the guest leaf at the same time")
	check(fences==["motion","motion"],"blocked door corrections keep the same guest movement stream")
	blocker.free()
	for tick in 3:await physics_frame;await process_frame
	world.doors._physics_process(.1);replay.advance()
	await deliver_motion(journal,view)
	check(replica.state.is_moving(7) and client.get_instance(7)==batch.get_instance(7) and client.get_instance(7)!=mid,"clearing the obstacle resumes the same clip on both sides")
	for tick in 14:world.doors._physics_process(.1);replay.advance()
	await deliver_motion(journal,view)
	check(journal.state().sequence==cursor+4 and not view._failed and client.get_instance(7)==batch.get_instance(7) and replica.state.is_open(7) and not replica.state.is_moving(7) and not client.is_instance_visual_hidden(7),"the final open pose corrects a lagging guest and retires its rig")
	actor.body.position=Vector3(12,10,9.5);actor.origin=actor.body.position+Vector3.UP*1.6;actor.direction=Vector3.LEFT
	for tick in 12:await physics_frame;await process_frame
	check(remote.doors.describe({"collider":client,"rid":client.collision_body_for(7)}).begins_with("E · Close"),"guest prompt now offers Close")
	check(builder.toggle_door(actor.profile,asset,7,expected,actor.inventory.get_revision()).reason=="Door position changed" and entry.state.is_open(7),"even a valid aim cannot replay an outdated door pose")
	var closing:Dictionary=builder.toggle_door(actor.profile,asset,7,hash(batch.get_instance(7)),actor.inventory.get_revision())
	check(closing.ok and entry.state.is_moving(7) and not entry.state.is_open(7),"aiming at the open door starts a closing swing "+str(closing))
	replay.advance()
	await deliver_motion(journal,view)
	for tick in 5:world.doors._physics_process(.1);remote.doors._physics_process(.1)
	check(replica.state.is_moving(7) and replica.state.motion_state(7).clip=="Close" and client.get_instance(7)==batch.get_instance(7) and batch.get_instance(7)!=closed,"the client plays the authored Close clip")
	for tick in 12:world.doors._physics_process(.1);remote.doors._physics_process(.1);replay.advance()
	await deliver_motion(journal,view)
	check(view.cursor()==cursor+6 and batch.get_instance(7)==closed and client.get_instance(7)==closed and not replica.state.is_open(7) and replica.visuals.is_empty(),"both doors close byte-exactly with one start and one finish")
	session._flush_views()
	check(session.view==input_view and fences.count("motion")==6 and not fences.has("reset"),"opening, blocking, resuming and closing preserve one movement view while the guest installs six poses")
	replay.changed.disconnect(session._world_source_changed)
	replay.motion_committed.disconnect(session._world_motion_committed)
	replay.placement_started.disconnect(session._world_placement_started)
	actor.body.position=Vector3(10.5,10,12);actor.origin=actor.body.position+Vector3.UP*1.6;actor.direction=Vector3.FORWARD
	for tick in 12:await physics_frame;await process_frame
	var locks:RefCounted=entry.locks
	cursor=journal.state().sequence
	var revision:int=actor.inventory.get_revision()
	check(locks.seed(7,180,1703) and not builder.toggle_door(actor.profile,asset,7,expected,revision).ok and locks.store.is_locked(7),"a reinforced door requires a lockpick in the acting player's inventory")
	actor.inventory.grant(213,8,revision)
	check(not builder.toggle_door(actor.profile,asset,7,expected,revision).ok and locks.store.is_locked(7) and count(actor.inventory,213)==8,"a stale door request cannot spend a newly acquired pick")
	for attempt in 8:
		if not locks.store.is_locked(7):break
		var pick=preload("res://addons/tf_runtime/api/command.gd").new(5+attempt,&"construction.toggle_door",[asset,7,expected,actor.inventory.get_revision()],actors.schema_version)
		var paid:=round_trip(actors,token,pick)
		var after:int=actor.inventory.get_revision()
		check(paid.ok and actors._commands.execute(token,pick)==paid and actor.inventory.get_revision()==after,"retrying a resolved door interaction cannot spend another pick")
	replay.advance();replay.advance()
	decoded=journal.decode_batch(journal.encode_after(cursor).bytes,cursor)
	check(decoded.ok and decoded.commits.size()==2 and decoded.commits[0].changes[0].codec==replay.UNLOCK_CODEC and entry.state.is_open(7) and not locks.store.is_locked(7),"removing reinforcement reaches the journal before the shared leaf opens")
	if decoded.ok and decoded.commits.size()==2:
		replica.locks.seed(7,180,1703)
		view.accept_batch(decoded)
		view.advance()
		check(not view._failed and not replica.locks.store.is_locked(7) and not replica.state.is_moving(7),"a separate client lock owner removes the reinforcement before motion without another attempt")
		view.advance();view.advance()
		check(replica.state.is_moving(7) and replica.visuals.has(7),"the guest sees the unlocked leaf start to swing")
		for tick in 4:world.doors._physics_process(.1);remote.doors._physics_process(.1)
		check(batch.remove_instances(PackedInt64Array([7])),"host removes the door during its swing")
		world.doors.forget(batch,7)
		replay.advance()
		await deliver_motion(journal,view)
		remote.doors._physics_process(.1)
		check(not view._failed and client.get_instance(7).is_empty() and not replica.state.is_moving(7) and replica.visuals.is_empty(),"removing a moving door leaves no blocked replay or orphan rig")
	view._scene=null;view.end();remote.free()

func competing_builders(actors:RefCounted,builder:RefCounted,replay:RefCounted,world:Node,first:Dictionary,other:Dictionary,model:Node3D,journal:RefCounted)->void:
	# Two real native private owners prepare before either may commit. Fixed
	# actor contexts isolate transaction ordering; actual network input remains
	# a separate multi-process/device proof.
	var second_body:=CharacterBody3D.new();world.add_child(second_body)
	builder.target+=Vector3i(8,0,0)
	first.origin=Vector3(builder.target)+Vector3(0,1.6,-2)
	other.merge({"world":world,"body":second_body,"origin":first.origin,"direction":Vector3.FORWARD,"generation":1,"input_ready":true})
	actors.states[other.profile]=other
	other.inventory.grant(101,4,other.inventory.snapshot().revision)
	other.inventory.grant(102,4,other.inventory.snapshot().revision)
	var inventories:Dictionary={};var amounts:Dictionary={};var tickets:Dictionary={}
	var prior_models:int=model.get_ids().size();var prior_cursor:int=journal.state().sequence
	for state:Dictionary in [first,other]:
		inventories[state.profile]=state.inventory.capture_storage_snapshot()
		amounts[state.profile]=[count(state.inventory,101),count(state.inventory,102)]
		tickets[state.profile]=builder.begin_variant(state.profile,"fixture","native",0,state.inventory.snapshot().revision)
	check(tickets[first.profile].ok and tickets[other.profile].ok and builder._jobs.size()==2,"two independent native profiles prepare the same building location before either pays")
	check(not builder.quiesce() and not actors.quiesce() and first.inventory.capture_storage_snapshot()==inventories[first.profile] and other.inventory.capture_storage_snapshot()==inventories[other.profile],"save quiescence refuses both pending preparations while both exact private inventories remain unchanged")
	if not tickets[first.profile].ok or not tickets[other.profile].ok:return
	var publication_observed:=false
	for frame in 128:
		builder._advance_job()
		for job:Dictionary in builder._jobs.values():
			if job.phase=="publication":publication_observed=publication_observed or (not builder.quiesce() and not replay.quiesce())
		replay.advance()
		if builder.quiesce():break
		await process_frame
	var outcomes:Dictionary={};var placed:Array[int]=[];var refused:Array[int]=[]
	for state:Dictionary in [first,other]:
		outcomes[state.profile]=builder.outcome(state.profile,tickets[state.profile].ticket)
		if outcomes[state.profile].get("status","")=="placed":placed.append(state.profile)
		if outcomes[state.profile].get("status","")=="refused":refused.append(state.profile)
	print("CONSTRUCTION_CONTENTION ",JSON.stringify({"outcomes":outcomes,"models":model.get_ids().size(),"cursor":journal.state().sequence,"publication_observed":publication_observed}))
	check(placed.size()==1 and refused.size()==1,"competing native preparations have exactly one paid winner and one refused owner")
	check(publication_observed and builder.quiesce() and actors.quiesce() and replay.quiesce(),"save quiescence remains closed through native journal publication and reopens only after both outcomes settle")
	check(model.get_ids().size()==prior_models+1 and world.structures.blocks.get_cell(builder.target)==1 and journal.state().sequence==prior_cursor+1,"contention installs one complete block/model building and one coherent journal commit")
	if placed.size()!=1 or refused.size()!=1:return
	var winner:Dictionary=actors.states[placed[0]];var loser:Dictionary=actors.states[refused[0]]
	check(count(winner.inventory,101)==amounts[winner.profile][0]-1 and count(winner.inventory,102)==amounts[winner.profile][1]-1,"only the winner pays the exact original block/model recipe")
	check(loser.inventory.capture_storage_snapshot()==inventories[loser.profile],"the competing loser retains its byte-exact quantity, wear and inventory revision without a partial debit")
	var winner_bytes:PackedByteArray=winner.inventory.capture_storage_snapshot()
	check(builder.outcome(winner.profile,tickets[winner.profile].ticket)==outcomes[winner.profile] and builder.outcome(loser.profile,tickets[loser.profile].ticket)==outcomes[loser.profile] and not builder.outcome(loser.profile,tickets[winner.profile].ticket).ok,"delayed outcome reads preserve exact terminal results and cannot disclose another player's ticket")
	# A refused player may make a new ordinary request at another valid site;
	# it must not inherit the winner's payment/publication or stay blocked.
	builder.target+=Vector3i(0,0,6);loser.origin=Vector3(builder.target)+Vector3(0,1.6,-2)
	var retried:Dictionary=builder.begin_variant(loser.profile,"fixture","native",0,loser.inventory.snapshot().revision)
	check(retried.ok and retried.ticket!=tickets[loser.profile].ticket,"the refused player can start a fresh request at a different valid site")
	if not retried.ok:return
	for frame in 128:
		builder._advance_job();replay.advance()
		if builder.quiesce():break
		await process_frame
	check(builder.outcome(loser.profile,retried.ticket).get("status","")=="placed" and count(loser.inventory,101)==amounts[loser.profile][0]-1 and count(loser.inventory,102)==amounts[loser.profile][1]-1,"a fresh valid request charges the former loser exactly once after contention")
	check(winner.inventory.capture_storage_snapshot()==winner_bytes and model.get_ids().size()==prior_models+2 and journal.state().sequence==prior_cursor+2 and actors.quiesce() and replay.quiesce(),"later publication leaves the first winner unchanged and restores the complete save barrier")
