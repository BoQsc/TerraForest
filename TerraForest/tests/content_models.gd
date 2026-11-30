# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Request=preload("res://addons/tf_runtime/api/command.gd")
const Recipe=preload("res://addons/world_runtime/world_recipe.gd")
const Fixture=preload("res://tests/outdoor_support_batches.gd")
class Rig extends Node3D:
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var terrain=Fixture.Terrain.new()
	var ecosystem=Fixture.Ecosystem.new()
	var lakes=Fixture.Lakes.new()
	var world_vehicle=Fixture.Vehicles.new()
	var quests=Fixture.Quests.new()
	var world_recipe=Recipe.new()
	var _initial_generation_spawn:=Vector3.ZERO
	var shutdown_requested:=false
var checks:=0
var failures:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func stage(context:RefCounted,pack:bool)->bool:
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_content/module.json"]:
		if not context.packages.stage(path,true).ok:return false
	return context.packages.stage("res://addons/addon_sparse_content/module.json",true).ok if pack else true
func saved(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([77,79,68,69,76]);return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func rig()->Node3D:
	var owner:=Rig.new();root.add_child(owner);owner.add_child(owner.structures);owner.add_child(owner.terrain);owner.terrain.flat_world=true;owner.world_recipe.store=Recipe.codec();return owner
func run()->void:
	var context:=Context.new();var owner:=rig();context.bind_scene(owner)
	check(owner.structures.prepare() and owner.structures.seal(),"actual native structures prepare and seal the original catalog before optional content arrives")
	var legacy:PackedByteArray=owner.structures.capture_snapshot()
	check(stage(context,true) and context.packages.activate("example.sparse_content").ok,"independent content folder compiles its actual prepared mesh and native model state")
	var invalid:RefCounted=preload("res://addons/tf_content/model_state.gd").new()
	check(not invalid.prepare_definition({"id":"example.invalid","mesh":"models/stone.tres","biome":7},"res://addons/addon_sparse_content") and invalid.collection==null,"malformed biome reference refuses before allocating native state")
	invalid.close()
	var entries:Array=context.packages.entries("world.model")
	check(entries.size()==1 and owner.structures.model_collections().is_empty() and owner.structures.all_model_collections().size()==1,"package batch joins real world ownership after sealing without entering the legacy codec")
	if entries.size()!=1:context.close();owner.free();quit(1);return
	var model:RefCounted=entries[0].value;var native:Node3D=model.collection;var pose:=Transform3D(Basis.IDENTITY,Vector3(20,1,20))
	check(context.saves.begin_restore({},1) and context.saves.advance_restore(0),"optional native model participates in the ordinary shared save boundary")
	var alien:Node3D=ClassDB.instantiate("NativeStaticBatch");alien.configure_collision_only();alien.configure_asset("example.alien",model.mesh)
	var initial:PackedByteArray=model.capture_state();var wrong:PackedByteArray=alien.capture_snapshot()
	check(not model.validate_state(wrong,1) and not model.restore_state(wrong,1) and model.capture_state()==initial,"different asset identity refuses through the native validator before touching live package state")
	alien.free()
	var changed:Array=[];context.saves.state_changed.connect(func(identity:String):changed.append(identity))
	var adapter:RefCounted=preload("res://addons/addon_loopback/loopback.gd").new();adapter.activate();check(adapter.attach(context.commands) and adapter.admit(1,1) and adapter.admit(2,2),"unchanged generic transport addon binds this new domain without another method schema")
	var request:=Request.new(1,StringName(model.identity+".place"),[pose],model.revision());var packet:PackedByteArray=request.snapshot().encoded
	var reply:Dictionary=adapter.receive(1,packet);var state:PackedByteArray=model.capture_state()
	check(reply.ok and reply.changed and reply.identity>0 and native.stats().instances==1 and model.capture_state()==state and not changed.is_empty(),"serialized actual placement owns a native persistent identity and dirties its package save state")
	check(adapter.receive(1,packet)==reply and model.capture_state()==state,"duplicate authoritative retry leaves exact native model bytes unchanged")
	check(not adapter.receive(2,Request.new(1,StringName(model.identity+".erase"),[reply.identity],model.revision()).snapshot().encoded).ok and model.capture_state()==state,"competing actor without edit authority cannot remove another actor's model")
	var poses:Array[Transform3D]=[pose]
	check(owner.structures.overlap_mask(poses,model.mesh.get_aabb())==PackedByteArray([1]) and owner.structures.model(model.identity)==native,"actual shared native overlap queries include optional model batches")
	owner.structures.set_model_focus(pose.origin)
	for frame in 4:await physics_frame
	check(native.collision_stats().resident_bodies==1 and native.collision_stats().resident_shapes==1,"native focus builds bounded compound collision from the prepared resource")
	check(owner.structures.capture_snapshot()==legacy,"optional instance edits leave every legacy structure snapshot byte unchanged")
	var attempts:Array=[];model.changed.connect(func():attempts.append(context.packages.disable("example.sparse_content")),CONNECT_ONE_SHOT)
	check(model.place(1,Transform3D(Basis.IDENTITY,Vector3(24,1,20))).ok and attempts.size()==1 and not attempts[0].ok and context.packages.is_active("example.sparse_content"),"reentrant removal refuses until the actual native model publication has completed")
	var definitions:Array=preload("res://addons/tf_content/biome_catalog.gd").choices(context.packages)
	check(definitions.size()==1 and definitions[0].field.size()==40,"the same package's authoring descriptor compiles to a bounded native biome input")
	var asset:Resource=preload("res://addons/structures/furniture_catalog.gd").enclosed_cottage()
	var lot:Dictionary={"asset":asset,"origin":Vector3i(700,0,620),"rotation":0,"label":"Optional native proof"};var meshes:Dictionary={model.identity:model.mesh}
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration");var proposals:Array=job.propose_models(lot,1703,[],meshes)
	check(not proposals.is_empty() and proposals[0].model==model.identity and not proposals[0].has("item") and job.propose_models(lot,1703,[],meshes)==proposals,"native candidate generation consumes stable model keys without fixed legacy item numbers")
	check(job.propose_models(lot,-1,[],meshes).is_empty() and job.propose_models(lot,1703,[],{}).is_empty(),"invalid seed or empty prepared catalog refuses before native generation")
	job=ClassDB.instantiate("NativeOutdoorGeneration");var admitted:bool=job.start_models(owner,[lot],[],1703,meshes,preload("res://addons/volumetric_terrain/surface_tokens.gd").allocate())
	check(admitted,"actual package-native batch enters the existing bounded asynchronous outdoor job")
	if admitted:
		while not job.advance():await process_frame
		var result:Dictionary=job.get_result()
		check(result.get("ok",false) and not result.placements.is_empty() and native.stats().instances>2,"native filters, support probes and insertion publish actual package objects with saved native poses")
		check(result.profile.implementation=="native-v1" and result.target_per_lot==16 and owner.terrain.requests.all(func(count:int):return count<=4096),"optional generation preserves native job ownership and original bounded sample/placement policy")
	state=model.capture_state();var archive:=saved(context);var weak:WeakRef=weakref(native)
	check(context.packages.disable("example.sparse_content").ok and weak.get_ref()==null and owner.structures.all_model_collections().is_empty() and saved(context)==archive,"live disable releases native rendering/collision/query ownership while retaining exact optional archive data")
	check(not model.place(1,pose).ok and context.packages.activate("example.sparse_content").ok,"old provider cannot mutate a later activation and command ownership is released for reinstall")
	var resumed:RefCounted=context.packages.entries("world.model")[0].value
	check(resumed.capture_state()==state and resumed.collection.get_instance(reply.identity).size()==12,"same-host reactivation restores every native pose and stable identity before publication")
	context.packages.disable("example.sparse_content");adapter.deactivate();context.close();owner.free()
	var fresh:=Context.new();var next:=rig();fresh.bind_scene(next);stage(fresh,false);fresh.packages.activate("terraforest.content")
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(archive)
	check(decoded.ok and fresh.saves.begin_restore(decoded.sections,2) and fresh.saves.advance_restore(0) and saved(fresh)==archive,"fresh host without the pack roundtrips unknown model state byte-exactly")
	check(fresh.packages.stage("res://addons/addon_sparse_content/module.json",true).ok and fresh.packages.activate("example.sparse_content").ok and fresh.packages.entries("world.model")[0].value.capture_state()==state,"fresh reinstall reclaims the same native state without changing the original legacy catalog")
	fresh.close();next.free()
	var menu:Control=load("res://demo/worlds.gd").new();menu.preview_mode=true;root.add_child(menu)
	var index:=-1
	for choice in menu.biome.item_count:
		var metadata:Variant=menu.biome.get_item_metadata(choice)
		if metadata is Dictionary and metadata.get("id")=="example.sparse_content.vegetation":index=choice
	check(index>=3,"normal world creation exposes the prepared addon biome without a developer content switch")
	if index>=3:
		menu.biome.select(index);var options:Dictionary=menu.selected_options();var bytes:PackedByteArray=Recipe.encode(options)
		check(options.get("biome_id")=="example.sparse_content.vegetation" and not bytes.is_empty() and Recipe.codec().decode(bytes)==options,"normal Generate options carry the exact native biome field in the ordinary versioned recipe")
	menu.free();await process_frame
	print("CONTENT_MODELS checks=",checks," failures=",failures);quit(int(failures>0))
