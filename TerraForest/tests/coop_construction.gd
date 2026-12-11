# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real native profiles, prepared prefab/payment and canonical world journal.
## Fixed target isolates actor policy/transactions; physical input/aim is tested
## in the separately admitted normal host/client scene, never claimed here.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Rules=preload("res://addons/player_runtime/progression_rules.gd")
var checks:=0
var failures:=0
class TerrainFlags extends Node:
	var world_ready:=true
	var pending_edit:=false
	var epoch:=1
	var changed_since_save:=false
class NativeWorld extends Node3D:
	var terrain:=TerrainFlags.new()
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var construction_inventory=preload("res://addons/player_runtime/construction_inventory.gd").new()
	var package_context=preload("res://addons/tf_runtime/engine/world_context.gd").new()
	var structure_mode:=true
	var structure_prefab_index:=0
	var structure_prefabs:Array[Resource]=[]
	var allowed:=true
	func construction_site_ready(_bounds:AABB)->bool:return allowed
	func construction_protections()->Array:return []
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
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime","structures/structures","world_runtime/world_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var schema:RefCounted=Items.create_inventory();var players:RefCounted=ClassDB.instantiate("NativeSessionPlayers")
	check(players.configure("native private building owners".sha256_buffer(),schema,Rules.create(),schema.capture_storage_snapshot(),ClassDB.instantiate("NativeWorldArchive")) and players.create_profile(101).ok and players.create_profile(202).ok,"real native durable profiles configure independent building inventories")
	var first:Dictionary=players.owners(101);var other:Dictionary=players.owners(202)
	first.inventory.grant(101,4,first.inventory.snapshot().revision);first.inventory.grant(102,4,first.inventory.snapshot().revision)
	var before:PackedByteArray=first.inventory.capture_storage_snapshot();var untouched:PackedByteArray=other.inventory.capture_storage_snapshot()
	var world:=NativeWorld.new();world.structures.collision_only=true;world.add_child(world.structures);world.add_child(world.terrain);root.add_child(world)
	check(world.structures.prepare(),"actual native block facade and queries configure without generation or imported art")
	var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	var model:Node3D=world.structures.register_model("fixture.building.model",mesh)
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	check(asset.configure_attachment_envelope(AABB(Vector3(-.5,0,-.5),Vector3(3,1,1))),"authored envelope includes the complete attached native model")
	check(model!=null and asset.configure(PackedInt32Array([0,0,0,1])) and asset.configure_model_attachments([{"model":"fixture.building.model","transform":Transform3D(Basis.IDENTITY,Vector3(2,.5,0))}]),"real native building contains a paid block and an attached native model")
	# Model asset registration publishes its deferred global initialization.
	# Production attaches journal observers after prepared-world readiness.
	await process_frame
	await process_frame
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure("private building event journal".sha256_buffer(),7)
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
	var token:=RefCounted.new();actors._commands.bind_actor(token,first.profile)
	var request=preload("res://addons/tf_runtime/api/command.gd").new(1,&"construction.begin_variant",["fixture","native",0,first.inventory.snapshot().revision],actors.schema_version)
	started=actors._commands.execute(token,request)
	check(started.ok and actors._commands.execute(token,request)==started and builder._jobs.size()==1,"duplicate actual reflected intent returns the same preparation ticket and creates one native job")
	for frame in 64:
		builder._advance_job();replay.advance()
		if builder.quiesce():break
		await process_frame
	var outcome:Dictionary=builder.outcome(first.profile,started.ticket)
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
	actors.end();replay.end();world.free();await process_frame
	print("COOP_CONSTRUCTION checks=",checks," failures=",failures)
	quit(1 if failures else 0)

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
