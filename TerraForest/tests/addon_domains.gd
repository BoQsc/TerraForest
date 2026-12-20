# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
class Rig extends Node3D:
	var actors=preload("res://addons/world_runtime/actor_world.gd").new()
	var label:="metadata"
	var _hidden:=RefCounted.new()
var checks:=0
var failures:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	var context:=Context.new();var world:=Rig.new();root.add_child(world);world.add_child(world.actors)
	check(context.bind_scene(world) and not context.bind_scene(world) and context.scene==world,"world binds its actual scene once with weak ownership")
	check(context.component("actors")==world.actors and context.component("actors").has_method("spawn"),"actual public native-domain object and its defining methods are discovered without a duplicate service list")
	check(context.component("_hidden")==null and context.component("label")==null and context.component("name")==null and context.component("missing")==null,"discovery excludes private fields, scalar data and inherited engine properties")
	check(FileAccess.file_exists("res://addons/tf_actors/actor_population.gd") and world.actors.has_method("register_population"),"package-local actor definitions own native population batches and optional saved identities")
	await actor_profile_checks(context,world)
	population_lifecycle_checks()
	var second:=Context.new();check(second.component("actors")==null and second.scene==null,"standalone or other-world activation cannot resolve a different world's components")
	var actual:WeakRef=weakref(world);context.close();check(context.scene==null and context.component("actors")==null and not context.bind_scene(world),"closed context revokes scene and component access permanently")
	second.close();world.free();check(actual.get_ref()==null,"component discovery never retains the scene after its owner leaves")
	print("ADDON_DOMAINS checks=",checks," failures=",failures);quit(int(failures>0))

func actor_archive(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([65,67,84,79,82]);return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func stage_actor_modules(context:RefCounted,include_pack:bool)->bool:
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_actors/module.json"]:
		if not context.packages.stage(path,true).ok:return false
	return context.packages.stage("res://addons/addon_entity_profiles/module.json",true).ok if include_pack else true
func actor_profile_checks(context:RefCounted,world:Node3D)->void:
	check(preload("res://addons/tf_actors/actor_provider.gd").new().has_method("create_population"),"behavior subclasses replace population construction without copying package lifecycle")
	var host:RefCounted=context.packages
	check(stage_actor_modules(context,true) and host.activate("example.entity_profiles").ok,"independent actor pack admits its namespaced native profiles through ordinary package discovery")
	var entries:Array=host.entries("actor.profile")
	check(entries.size()==2 and world.actors.populations().size()==2,"actual actor domain registers additional definitions without numeric entity kinds or per-pack spawn branches")
	if entries.size()!=2:return
	var walker:RefCounted;var stationary:RefCounted
	for entry:Dictionary in entries:
		if entry.value.behavior=="orders":walker=entry.value
		else:stationary=entry.value
	check(walker!=null and stationary!=null and walker.pool==null and walker.renderer==null and stationary.pool==null,"definition-only activation allocates no physics proxies or render batches")
	check(context.saves.begin_restore({},1) and context.saves.advance_restore(0),"package actor data uses the existing ordinary world save boundary")
	var notices:Array=[];context.saves.state_changed.connect(func(identity:String):notices.append(identity))
	var first:Dictionary=walker.spawn(1,Vector3(0,0.9,0));var marker:Dictionary=stationary.spawn(1,Vector3(3,0.9,0))
	check(first.ok and marker.ok and walker.store.statistics().active==1 and stationary.store.statistics().active==1,"two actual native stores own independently namespaced persistent entity identities")
	check(notices.size()==2 and walker.identity in notices and stationary.identity in notices,"committed native entity additions notify the ordinary world save owner")
	var ordered:Dictionary=walker.order(1,first.identity,Vector3(4,0.9,0),true)
	check(ordered.ok and walker.orders.get_target(first.identity).patrol and not stationary.order(1,marker.identity,Vector3(5,0.9,0)).ok,"native patrol behavior and stationary capability choice come from local profile definitions")
	var unchanged:PackedByteArray=walker.capture_state();check(walker.get_script().resource_path.ends_with("/addon_entity_profiles/profile.gd") and not walker.order(1,first.identity,Vector3(40,0.9,0)).ok and walker.capture_state()==unchanged,"ordinary local subclass changes actual behavior without copying the native population or package lifecycle")
	var canonical:PackedByteArray=walker.capture_state();var invalid:PackedByteArray=canonical.duplicate();var offset:int=16+invalid.decode_u32(8)+16;invalid.encode_s64(offset,99999999)
	check(not walker.validate_state(invalid,1) and not walker.restore_state(invalid,1) and walker.capture_state()==canonical,"invalid cross-store order identity refuses atomically without changing canonical population data")
	world.actors.update_simulation(1.0/60,Vector3.ZERO,false,func(_bounds:AABB):return false)
	check(walker.pool==null and walker.capture_state()==canonical,"loading or unavailable simulation leaves dormant population data unchanged without creating bodies")
	world.actors.update_simulation(1.0/60,Vector3.ZERO,true,func(_bounds:AABB):return false)
	check(walker.pool!=null and walker.pool.get_child_count()==walker.active_capacity and walker.renderer!=null and walker.capture_state()==canonical,"shared update owns one bounded native body pool and mesh batch and holds unavailable collision")
	var native_nodes:int=walker.pool.get_child_count();world.actors.suspend()
	check(walker.pool.active_handles().is_empty() and native_nodes==walker.active_capacity,"ordinary world suspension retires optional actor interest without discarding saved actors")
	var actor:=RefCounted.new();var rival:=RefCounted.new();var bus:RefCounted=context.commands
	check(bus.bind_actor(actor,1) and bus.bind_actor(rival,2),"host admits actual actor identities to the existing command dispatcher")
	var commits:Array=[];bus.committed.connect(func(_actor:int,operation:StringName,id:int,_result:Dictionary):commits.append([operation,id]))
	const Request=preload("res://addons/tf_runtime/api/command.gd");var request:=Request.new(1,StringName(walker.identity+".spawn"),[Vector3(2,0.9,2)],walker.revision());var response:Dictionary=bus.execute(actor,request);var after:PackedByteArray=walker.capture_state()
	check(response.ok and response.changed and bus.execute(actor,request)==response and commits.size()==1 and walker.capture_state()==after,"the same actual actor operation serializes and duplicate retry mutates native arrays once")
	check(not bus.execute(rival,Request.new(1,StringName(walker.identity+".spawn"),[Vector3.ZERO],walker.revision())).ok and walker.capture_state()==after,"competing unauthorized actor cannot mutate a package population")
	var attempts:Array=[];walker.changed.connect(func():attempts.append(host.disable("example.entity_profiles")),CONNECT_ONE_SHOT)
	check(walker.spawn(1,Vector3(6,0.9,2)).ok and attempts.size()==1 and not attempts[0].ok and host.is_active("example.entity_profiles"),"reentrant lifecycle removal waits until native actor publication completes")
	const Population=preload("res://addons/tf_actors/actor_population.gd");var stress:=Population.new();var definition:={"id":"example.dormant_consumer","movement":"ground.walker.v1","behavior":"orders","capacity":100020,"active":2}
	check(stress.prepare_definition(definition,"res://addons/addon_entity_profiles") and stress.attach(world.actors),"an animal-shaped consumer can use the same native population/interest boundary without per-entity scripts")
	stress.role="server";var start:=Time.get_ticks_usec();var ids:PackedInt64Array=stress.store.spawn_grid(100000,Vector3(10000,0,10000),2,Vector3.ZERO);var elapsed:=Time.get_ticks_usec()-start
	world.actors.update_simulation(1.0/60,Vector3.ZERO,true,func(_bounds:AABB):return false)
	check(ids.size()==100000 and stress.pool.get_child_count()==2 and stress.pool.active_handles().is_empty() and stress.renderer==null,"100000 dormant native records do not create per-entity nodes or script loops; server creates no renderer")
	print("ACTOR_DORMANT_PROBE records=",ids.size()," spawn_grid_us=",elapsed," pool_bytes=",stress.store.statistics().pool_bytes," bodies=",stress.pool.get_child_count())
	stress.close();await process_frame
	var saved:=actor_archive(context);var old:WeakRef=weakref(walker.pool);var stable:int=first.identity;var state:PackedByteArray=walker.capture_state();var target:Dictionary=walker.orders.get_target(stable)
	check(not saved.is_empty() and host.disable("example.entity_profiles").ok and world.actors.populations().is_empty() and old.get_ref()==null and actor_archive(context)==saved,"live disable frees native proxies/batches and retains exact package actor envelopes")
	var restarted:Dictionary=host.activate("example.entity_profiles");check(restarted.ok,"same-host reactivation releases old command ownership before binding new actual handlers")
	if restarted.ok:
		var resumed:RefCounted
		for entry:Dictionary in host.entries("actor.profile"):
			if entry.value.behavior=="orders":resumed=entry.value
		check(resumed.capture_state()==state and host.disable("example.entity_profiles").ok and actor_archive(context)==saved,"same-host actor reactivation and repeated disable preserve exact native data and owned cleanup")
	check(not walker.spawn(1,Vector3.ZERO).ok and host.forget("example.entity_profiles"),"retired actor provider cannot mutate a later activation or retain executable package metadata")
	var fresh:=Context.new();var next:=Rig.new();root.add_child(next);next.add_child(next.actors);fresh.bind_scene(next);stage_actor_modules(fresh,false);fresh.packages.activate("terraforest.actors")
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(decoded.get("ok",false) and fresh.saves.begin_restore(decoded.sections,2) and fresh.saves.advance_restore(0) and actor_archive(fresh)==saved,"fresh host missing the actor pack roundtrips all native entity/order bytes opaquely")
	check(fresh.packages.stage("res://addons/addon_entity_profiles/module.json",true).ok and fresh.packages.activate("example.entity_profiles").ok,"reinstalling actor definitions reclaims the same package-owned native state")
	var restored:RefCounted
	for entry:Dictionary in fresh.packages.entries("actor.profile"):
		if entry.value.behavior=="orders":restored=entry.value
	check(restored.capture_state()==state and restored.store.resolve_identity(stable)!=0 and restored.orders.get_target(stable)==target and restored.pool==null,"restored profiles recover stable entities and native behavior orders before activating any bodies")
	fresh.close();next.free()
	var server:=Context.new("server");var server_rig:=Rig.new();root.add_child(server_rig);server_rig.add_child(server_rig.actors);server.bind_scene(server_rig);stage_actor_modules(server,true)
	check(server.packages.activate("example.entity_profiles").ok,"shared profile addon activates through the real server-role context")
	var server_profile:RefCounted=server.packages.entries("actor.profile")[0].value;server_profile.spawn(1,Vector3(0,0.9,0));server_rig.actors.update_simulation(1.0/60,Vector3.ZERO,true,func(_bounds:AABB):return false)
	check(server_profile.role=="server" and server_profile.pool!=null and server_profile.renderer==null,"server-role integration owns native actor physics without allocating presentation")
	server.close();server_rig.free()
	var unsupported:=Population.new();definition.id="example.unsupported";definition.movement="flight";check(not unsupported.prepare_definition(definition,"res://addons/addon_entity_profiles"),"unsupported movement primitives refuse explicitly rather than imply unqualified animal locomotion");unsupported.close()
	var malformed:=Population.new();definition.movement="ground.walker.v1";definition.active=17;check(not malformed.prepare_definition(definition,"res://addons/addon_entity_profiles"),"profile active-body budget rejects unbounded population admission");malformed.close()

class ObservedPopulation extends "res://addons/tf_actors/actor_population.gd":
	var suspensions := 0

	func suspend() -> void:
		suspensions += 1
		super.suspend()

func population_lifecycle_checks() -> void:
	var world := Rig.new()
	root.add_child(world)
	var actors = world.actors
	world.add_child(actors)
	var saves = preload("res://addons/world_runtime/world_persistence.gd").new()
	check(actors.prepare(saves) and actors.enable(2), "legacy and package actors can share a world")
	var definition := {"id":"example.lifetime","movement":"ground.walker.v1","behavior":"orders","capacity":8,"active":2}
	var pack := ObservedPopulation.new()
	var other := ObservedPopulation.new()
	check(pack.prepare_definition(definition,"") and pack.attach(actors), "attach a live profile")
	check(other.prepare_definition(definition,"") and not other.attach(actors), "reject a second live owner for this profile")
	var ready := func(_bounds:AABB):return false
	var position := Vector3(1,1,1)
	var original: int = actors.spawn(position)
	check(original != 0 and pack.spawn(1,position+Vector3.RIGHT*3).ok, "both stores contain actors")
	actors.update_simulation(1.0/60,position,true,ready)
	if pack.pool == null or actors.pool == null:
		check(false, "both pools were created")
	else:
		var legacy: PackedByteArray = actors.store.capture_storage_snapshot()
		var package := pack.capture_state()
		var selected: PackedInt64Array = pack.pool.active_handles()
		var live: PackedInt64Array = actors.pool.active_handles()
		check(selected.size()==1 and live.size()==1, "both populations are active before the edit")
		for i in 3:
			actors.update_simulation(1.0/60,position,false,ready)
		check(pack.suspensions==1 and pack.pool.active_handles().is_empty() and actors.pool.active_handles().is_empty(), "a pending edit retires both pools once")
		actors.update_simulation(1.0/60,position,true,ready)
		check(pack.pool.active_handles()==selected and actors.pool.active_handles()==live, "both populations resume on the first eligible turn")
		check(pack.capture_state()==package and actors.store.capture_storage_snapshot()==legacy, "suspension and resume preserve both stores")
		var prior := pack.suspensions
		check(actors._restore(legacy) and pack.suspensions==prior+1 and pack.pool.active_handles().is_empty() and actors.pool.active_handles().is_empty(), "a world restore still suspends the complete domain")
	pack.close()
	check(other.attach(actors), "a closed profile gives up its identity")
	var expired: WeakRef = weakref(other)
	other = null
	var next := ObservedPopulation.new()
	check(expired.get_ref()==null and next.prepare_definition(definition,"") and next.attach(actors), "an expired registration cannot block a replacement")
	check(actors.populations()==[next], "only the replacement is registered")
	next.close()
	world.free()
