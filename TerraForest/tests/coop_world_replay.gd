# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real canonical native owners; no scene, save folder, renderer or simulation
## substitute. Production publication/transport qualification is separate.
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
var assertions:=0
var failures:=0
var catalog:=PackedByteArray()
class ReplayScene extends Node3D:
	var startup_complete:=true
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var terrain=preload("res://addons/volumetric_terrain/terrain_world.gd").new()
	var lakes=preload("res://addons/volumetric_water/lake_world.gd").new()
	func _init()->void:
		add_child(terrain);add_child(lakes);add_child(structures)
		lakes.water=ClassDB.instantiate("NativeRegionalWater")
func _initialize()->void:call_deferred("run")
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func core()->RefCounted:
	var value:RefCounted=ClassDB.instantiate("TerrainCore");value.execute(Codec.command(6,[1703,19]));return value
func water_fixture(coordinate:Vector3i,amount:int)->PackedByteArray:
	# Same strict native v13 fixture layout as the unchanged water_patch control.
	var records:=PackedByteArray()
	for i in 2:
		var r:=PackedByteArray();r.resize(9076);r.fill(0)
		var p:=coordinate+Vector3i(i*10,0,0)
		r.encode_u64(0,(p.x<<24)|(p.y<<12)|p.z);r.encode_u32(8,1);r.encode_u32(12,1)
		for sample in 512:r.encode_u16(18+sample*12,500)
		for sample in 729:r.encode_float(6160+sample*4,1.0)
		r.encode_u64(20,amount if i==0 else 500);records.append_array(r)
	var bytes:=PackedByteArray();bytes.resize(32);bytes.fill(0)
	bytes.encode_u32(0,0x31575256);bytes.encode_u32(4,13);bytes.encode_u32(8,catalog.size());bytes.encode_u32(12,2);bytes.encode_u64(16,amount+500);bytes.encode_u64(24,24)
	bytes.append_array(catalog);bytes.append_array(records)
	var tail:=PackedByteArray();tail.resize(24);tail.fill(0);bytes.append_array(tail);return bytes
func field(owner:RefCounted,origin:Vector3i,size:Vector3i)->PackedByteArray:
	var s:Dictionary=owner.field_patch_state();return owner.capture_field_patch(origin,size,s.revision,s.epoch)
func cubes(owner:RefCounted,origin:Vector3i,size:Vector3i)->PackedByteArray:
	var s:Dictionary=owner.field_patch_state();return owner.capture_cube_patch(origin,size,s.revision,s.epoch)
func water_snapshot(owner:RefCounted)->PackedByteArray:return owner.capture_snapshot(catalog)
func model_replay()->void:
	var host:Node3D=ClassDB.instantiate("NativeStaticBatch");var client:Node3D=ClassDB.instantiate("NativeStaticBatch")
	for owner:Node3D in [host,client]:
		owner.configure_collision_only();var mesh:=BoxMesh.new();mesh.size=Vector3.ONE*2
		owner.configure_asset("fixture.object",mesh);root.add_child(owner)
	var edits:Array=[]
	host.obstacles_changed.connect(func(bounds:AABB):edits.append(host.capture_changed_placement_patch(bounds)))
	var transforms:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(.4,2,.4))]
	check(host.upsert_transforms(PackedInt64Array([7]),transforms) and edits.size()==1 and not edits[0].is_empty(),"live native object event captures exact bounded placement bytes across integer boundaries")
	var state:Dictionary=client.placement_patch_state();var receipt:Dictionary=client.restore_placement_patch(edits[0],state.revision,state.owner)
	check(receipt.ok and client.get_instance(7)==host.get_instance(7),"independent native model projection installs the authoritative stable identity and exact transform")
	host.upsert_transforms(PackedInt64Array([8]),[Transform3D(Basis.IDENTITY,Vector3(2.2,2,.4))])
	var closure:PackedByteArray=host.capture_changed_placement_patch(host.instance_obstacle_bounds(7))
	var members:Dictionary=host.placement_patch_members(closure)
	check(members.ok and members.ids==PackedInt64Array([7,8]),"regional scope closes over adjacent boundary-straddling placements instead of truncating a neighbour")
	host.remove_instances(PackedInt64Array([7]));state=client.placement_patch_state()
	receipt=client.restore_placement_patch(edits.back(),state.revision,state.owner)
	check(receipt.ok and client.get_instance(7).is_empty() and client.get_instance(8)==host.get_instance(8),"removal publishes canonical empty space and retains exact neighbouring ownership")
	var unchanged:PackedByteArray=client.capture_snapshot()
	check(host.capture_changed_placement_patch(AABB(Vector3.ZERO,Vector3.ONE*129)).is_empty() and client.capture_snapshot()==unchanged,"oversized change refuses bounded replay without touching the receiver")
	var damaged:PackedByteArray=closure.duplicate();damaged[damaged.size()-1]^=1;state=client.placement_patch_state()
	check(not client.restore_placement_patch(damaged,state.revision,state.owner).ok and client.capture_snapshot()==unchanged,"damaged model product refuses before any receiver mutation")
	host.free();client.free()
	var bridge:RefCounted=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	var retired:=Node3D.new();bridge._models["fixture"]=weakref(retired);retired.free()
	bridge.end();bridge.end()
	check(bridge._models.is_empty() and bridge.quiesce(),"repeated source teardown tolerates model nodes already retired by scene shutdown")
func place_harvest(host:Node,client:Node,source:RefCounted,receiver:RefCounted,history:RefCounted,decoder:RefCounted)->void:
	# Use a planted identity beyond the wild grid. Publish through the real
	# harvest signal, journal and receiver, with a second root in the same cell.
	var house=preload("res://addons/addon_places/next/bracken_house/site.gd")
	var stem:=int(house.DATA.marker)*256+int(house.DATA.landscape.trees[0][0])
	var ids:=PackedInt64Array([3,stem])
	var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(10,20,10)),Transform3D(Basis.IDENTITY,Vector3(20,20,10))]
	var standing=preload("res://addons/vegetation/vegetation_world.gd").new()
	standing.collision_only=true
	root.add_child(standing)
	check(standing.initialize()==OK,"host Place trunk collision ready")
	host.vegetation=standing
	for owner:Node in [host,client]:
		owner._stand_owners[stem]=Vector2i.ZERO
		owner._replace_samples(Vector2i.ZERO,ids,poses)
	check(standing.has_root(stem) and client.vegetation.has_root(stem),"both owners start with the planted tree")
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	inventory.register_item(102,999)
	var before:PackedByteArray=inventory.capture_storage_snapshot()
	var harvested:Dictionary=host.harvest_root(stem,inventory,Vector3.RIGHT)
	var paid:PackedByteArray=inventory.capture_storage_snapshot()
	check(harvested.ok and before!=paid and not host.harvest_root(stem,inventory).ok
			and inventory.capture_storage_snapshot()==paid,"Bracken House harvest pays once and rejects a repeated request")
	source.advance()
	var cursor:int=receiver.cursor()
	var encoded:Dictionary=history.encode_after(cursor)
	var batch:Dictionary=decoder.decode_batch(encoded.bytes,cursor)
	check(batch.ok and batch.commits.size()==1 and client.vegetation.has_root(stem),"one harvest awaits the guest with a single journal entry")
	if batch.ok and batch.commits.size()==1:
		receiver.accept_batch(batch)
		for frame in 8:
			receiver.advance()
			if receiver.cursor()==batch.through:break
			await process_frame
		check(receiver.cursor()==batch.through and receiver.quiesce() and client.harvest_state.contains(stem)
				and not client.vegetation.has_root(stem) and client.vegetation.has_root(3)
				and client.vegetation.trunk_collision.get_instance(stem).is_empty(),
				"guest removes the matching Place trunk and keeps its wild neighbour")
		var restored:RefCounted=ClassDB.instantiate("NativeHarvestState")
		check(restored.restore_storage_snapshot(client.harvest_state.capture_storage_snapshot())
				and restored.capture_storage_snapshot()==host.harvest_state.capture_storage_snapshot()
				and restored.contains(stem) and not restored.contains(3),"restored guest retains the host tree exclusions")
	host.vegetation=null
	standing.free()

func tree_replay()->void:
	var host=preload("res://addons/world_ecosystem/world_ecosystem.gd").new()
	var client=preload("res://addons/world_ecosystem/world_ecosystem.gd").new()
	host.harvest_state=ClassDB.instantiate("NativeHarvestState");client.harvest_state=ClassDB.instantiate("NativeHarvestState")
	var vegetation=preload("res://addons/vegetation/vegetation_world.gd").new();vegetation.collision_only=true;root.add_child(vegetation)
	check(vegetation.initialize()==OK,"tree replay uses the actual data-only native trunk owner")
	vegetation.falling_trees=ClassDB.instantiate("NativeTreeFall")
	vegetation.add_child(vegetation.falling_trees)
	check(vegetation.falling_trees.configure(BoxMesh.new()),"guest tree fall presentation is ready")
	client.vegetation=vegetation
	var ids:=PackedInt64Array([1]);var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(10,20,10))]
	check(vegetation.upsert_chunk(client._owner(Vector2i.ZERO),ids,poses),"client starts with an actual native standing trunk")
	client._samples[Vector2i.ZERO]={"ids":ids,"transforms":poses,"surface_roots":PackedVector3Array([poses[0].origin]),"published":true,"active":ids,"active_transforms":poses}
	var history:RefCounted=ClassDB.instantiate("NativeSessionJournal");var decoder:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	var world:="native tree replay owner".sha256_buffer();history.configure(world,7);decoder.configure(world,7)
	var source=preload("res://addons/addon_coop_gameplay/world_source.gd").new();source._native=ClassDB.instantiate("NativeWorldReplay");source._authority=true;source._key="fixture.world";source._journal=history;source._trees=weakref(host)
	host.roots_changed.connect(source._trees_published)
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new();receiver._native=ClassDB.instantiate("NativeWorldReplay");receiver._key="fixture.world";receiver._trees=weakref(client)
	var scene:=ReplayScene.new();receiver._scene=weakref(scene)
	host.harvest_state.mark(1);host.harvest_fall=Vector3.RIGHT;host.roots_changed.emit(ids);host.harvest_fall=Vector3.ZERO;source.advance()
	var encoded:Dictionary=history.encode_after(0);var batch:Dictionary=decoder.decode_batch(encoded.bytes,0)
	check(batch.ok and batch.commits.size()==1 and batch.commits[0].changes[0].codec==source.TREE_CODEC,"real tree owner event publishes the canonical native packet through the actual journal")
	receiver.accept_batch(batch);receiver.advance()
	check(receiver.cursor()==0 and client.harvest_state.contains(1) and vegetation.trunk_collision.get_instance(1).is_empty() and client._samples[Vector2i.ZERO].active.is_empty(),"native tree flags reconcile only their actual owner and remove the native trunk before journal acknowledgement")
	check(vegetation.falling_trees.count()==1 and batch.commits[0].changes[0].payload.decode_float(0)==1.0,"guest plays a single fall from the removed trunk in the host harvest direction")
	for frame in 8:
		receiver.advance()
		if receiver.cursor()==batch.through:break
		await process_frame
	check(receiver.cursor()==batch.through and receiver.quiesce(),"tree publication acknowledges only after the actual collision/reconciliation fence")
	if receiver.cursor()!=batch.through:print("TREE_REPLAY_FENCE ",{"cursor":receiver.cursor(),"installing":receiver._installing,"reconcile":client._reconcile,"resample":client._resample,"pending":client._pending_cells,"collision":vegetation.trunk_collision.is_collision_region_ready(receiver._installing.trees.bounds) if receiver._installing.has("trees") else false})
	var saved:PackedByteArray=client.harvest_state.capture_storage_snapshot();var restored:RefCounted=ClassDB.instantiate("NativeHarvestState")
	check(restored.restore_storage_snapshot(saved) and restored.contains(1),"the same native save codec preserves the replicated tree exclusion")
	var host_ground=preload("res://addons/world_ecosystem/ground_cover.gd").new();var client_ground=preload("res://addons/world_ecosystem/ground_cover.gd").new()
	host_ground.removed=ClassDB.instantiate("NativeGroundCoverState");client_ground.removed=ClassDB.instantiate("NativeGroundCoverState")
	host_ground.removed.bind_world(1703,1);client_ground.removed.bind_world(1703,1)
	source._ground=weakref(host_ground);receiver._ground=weakref(client_ground)
	host.harvest_state.mark(2);host_ground.removed.mark(1)
	var ground_bounds:=AABB(Vector3(9,19,9),Vector3.ONE*2)
	var tree_product:Dictionary=source._tree_product(PackedInt64Array([2]));var ground_product:Dictionary=source._ground_product(ground_bounds,PackedInt64Array([1]))
	# A host-side damaged companion is still checksummed by the journal. Native
	# owner preflight, rather than transport integrity alone, must reject it.
	var invalid_history:RefCounted=ClassDB.instantiate("NativeSessionJournal");invalid_history.configure(world,7)
	var corrupt:PackedByteArray=ground_product.payload.duplicate();corrupt[corrupt.size()-1]^=1
	invalid_history.publish([{"key":tree_product.key,"codec":source.TREE_CODEC,"version":tree_product.version,"expected":0,"revision":1,"removed":false,"payload":tree_product.payload},{"key":ground_product.key,"codec":source.GROUND_CODEC,"version":ground_product.version,"expected":0,"revision":1,"removed":false,"payload":corrupt}])
	var rejected=preload("res://addons/addon_coop_gameplay/world_source.gd").new();rejected._native=ClassDB.instantiate("NativeWorldReplay");rejected._key="fixture.world";rejected._scene=weakref(scene);rejected._trees=weakref(client);rejected._ground=weakref(client_ground)
	encoded=invalid_history.encode_after(0);rejected.accept_batch(decoder.decode_batch(encoded.bytes,0));rejected.advance()
	check(rejected._failed and rejected.cursor()==0 and not client.harvest_state.contains(2) and not client_ground.removed.contains(1),"a damaged compound ground companion rejects before the otherwise valid tree flags or acknowledgement change")
	rejected.end()
	check(source._publish_products([tree_product,ground_product]),"one real native journal commit groups canonical tree and ground consequences")
	encoded=history.encode_after(receiver.cursor());batch=decoder.decode_batch(encoded.bytes,receiver.cursor())
	check(batch.ok and batch.commits.size()==1 and batch.commits[0].changes.size()==2,"compound depletion has one sequence rather than independently visible owner revisions")
	var prior_cursor:int=receiver.cursor();receiver.accept_batch(batch);receiver.advance()
	check(client.harvest_state.contains(2) and client_ground.removed.contains(1) and receiver.cursor()==prior_cursor,"all preflighted native companion owners install on one owner-thread turn before acknowledgement")
	client_ground._reset_active=true;receiver.advance()
	check(receiver.cursor()==prior_cursor and not receiver.quiesce(),"a still-publishing ground owner blocks acknowledgement of the entire compound tree transaction")
	client_ground._reset_active=false;receiver.advance()
	check(receiver.cursor()==batch.through and receiver.quiesce(),"compound acknowledgement advances only after every affected owner fence is ready")
	await place_harvest(host,client,source,receiver,history,decoder)
	host_ground.free();client_ground.free()
	scene.free();receiver.end();source.end();host.free();client.free();vegetation.free()
	check(receiver.quiesce() and source.quiesce(),"tree replay callbacks and retired owners drain through ordinary source teardown")

func block_replay()->void:
	var host:Node3D=ClassDB.instantiate("NativeBlockWorld");var client:Node3D=ClassDB.instantiate("NativeBlockWorld")
	host.configure_collision_only();client.configure_collision_only();root.add_child(host);root.add_child(client)
	var point:=Vector3i(4,4,4);var bounds:=AABB(Vector3(point),Vector3.ONE)
	host.set_focus(Vector3(point));client.set_focus(Vector3(point))
	var history:RefCounted=ClassDB.instantiate("NativeSessionJournal");var decoder:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	var world:="native block replay owner".sha256_buffer();history.configure(world,7);decoder.configure(world,7)
	var source=preload("res://addons/addon_coop_gameplay/world_source.gd").new();source._native=ClassDB.instantiate("NativeWorldReplay");source._authority=true;source._key="fixture.world";source._journal=history;source._blocks=weakref(host)
	host.cells_changed.connect(source._blocks_published)
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new();receiver._native=ClassDB.instantiate("NativeWorldReplay");receiver._key="fixture.world";receiver._blocks=weakref(client)
	var scene:=ReplayScene.new();receiver._scene=weakref(scene)
	var word:int=host.encode_block(1,0,0)
	check(host.set_cells(PackedInt32Array([point.x,point.y,point.z,word])),"block replay begins with an actual native authored cell")
	source.advance();var encoded:Dictionary=history.encode_after(0);var batch:Dictionary=decoder.decode_batch(encoded.bytes,0)
	receiver.accept_batch(batch);receiver.advance()
	check(client.get_cell(point)==word and receiver.cursor()==0 and not client.is_publication_region_ready(bounds),"native block bytes arrive before publication and cannot acknowledge an unfinished mesh/collider")
	var deadline:=Time.get_ticks_msec()+3000
	while receiver.cursor()!=batch.through and Time.get_ticks_msec()<deadline:receiver.advance();await process_frame
	check(receiver.cursor()==batch.through and receiver.quiesce() and client.is_publication_region_ready(bounds),"block journal acknowledges only after actual native derived publication")
	check(host.erase_cells(PackedInt32Array([point.x,point.y,point.z,word]),host.survey_revision_id()),"host removes the real native cell with its expected identity/revision")
	source.advance();encoded=history.encode_after(receiver.cursor());batch=decoder.decode_batch(encoded.bytes,receiver.cursor());receiver.accept_batch(batch);receiver.advance()
	check(client.get_cell(point)==0 and client.is_collision_region_ready(bounds) and not client.is_publication_region_ready(bounds) and receiver.cursor()<batch.through,"empty occupancy cannot acknowledge demolition while its old mesh is still pending")
	deadline=Time.get_ticks_msec()+3000
	while receiver.cursor()!=batch.through and Time.get_ticks_msec()<deadline:receiver.advance();await process_frame
	check(receiver.cursor()==batch.through and receiver.quiesce() and client.is_publication_region_ready(bounds),"native demolition retires its old geometry/collision before world acknowledgement")
	scene.free();receiver.end();source.end();host.free();client.free()

func compound_structure_replay()->void:
	var host:Node3D=ClassDB.instantiate("NativeBlockWorld");var client:Node3D=ClassDB.instantiate("NativeBlockWorld")
	host.configure_collision_only();client.configure_collision_only();root.add_child(host);root.add_child(client)
	var host_models:Dictionary={};var client_models:Dictionary={};var keys:Dictionary={}
	for index in 2:
		var asset:="fixture.compound."+str(index);var key:="fixture.world/model/"+asset.sha256_text();keys[asset]=key
		for owners:Dictionary in [host_models,client_models]:
			var batch:Node3D=ClassDB.instantiate("NativeStaticBatch");batch.configure_collision_only()
			var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
			batch.configure_asset(asset,mesh);root.add_child(batch);owners[asset]=batch
		var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,Vector3(6+index*2,4,6))]
		host_models[asset].upsert_transforms(PackedInt64Array([7+index]),poses)
	var captured:RefCounted=ClassDB.instantiate("NativeSessionJournal");captured.configure("native structural event capture".sha256_buffer(),7)
	var authority=preload("res://addons/addon_coop_gameplay/world_source.gd").new();authority._native=ClassDB.instantiate("NativeWorldReplay");authority._authority=true;authority._key="fixture.world";authority._journal=captured;authority._blocks=weakref(host)
	host.cells_changed.connect(authority._blocks_published)
	for asset:String in host_models:
		authority._models[keys[asset]]=weakref(host_models[asset]);host_models[asset].obstacles_changed.connect(authority._model_published.bind(keys[asset]))
	check(authority.begin_structure() and not authority.quiesce(),"actual structural capture reserves one bounded journal scope and blocks lifecycle completion")
	for asset:String in host_models:
		var identity:int=7+int(asset.get_slice(".",2));var pose:PackedFloat32Array=host_models[asset].get_instance(identity);pose[3]+=.25
		host_models[asset].upsert_instances(PackedInt64Array([identity]),pose)
	var point:=Vector3i(4,4,4);var word:int=host.encode_block(1,0,0);host.set_cells(PackedInt32Array([point.x,point.y,point.z,word]))
	check(captured.state().sequence==0 and authority._model_products.is_empty(),"native block/model notifications cannot publish half of an active structural scope")
	check(authority.finish_structure(),"native structural scope closes over canonical model selection and matching cell bounds")
	authority.advance()
	var frozen:Dictionary=captured.encode_after(0);var combined:Dictionary=captured.decode_batch(frozen.bytes,0)
	check(combined.ok and combined.commits.size()==1 and combined.commits[0].changes.size()==3,"actual native events produce one journal commit for the block and both model owners")
	authority.end()
	var state:Dictionary=host.cell_patch_state();var cell_bytes:PackedByteArray=host.capture_cell_patch(Vector3i.ZERO,Vector3i.ONE*16,state.revision,state.epoch)
	var changes:Array=[{"key":"fixture.world/blocks","codec":"native_block_world.cell_patch","version":1,"expected":0,"revision":1,"removed":false,"payload":cell_bytes}]
	for asset:String in host_models:
		var batch:Node3D=host_models[asset];state=batch.placement_patch_state()
		changes.append({"key":keys[asset],"codec":"native_static_batch.placement_patch","version":1,"expected":0,"revision":1,"removed":false,"payload":batch.capture_placement_patch(Vector3i.ZERO,Vector3i.ONE*16,state.revision,state.owner)})
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure("compound structural replay".sha256_buffer(),7)
	check(journal.publish(changes).ok,"real native journal freezes one block and two model owners in one structural commit")
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new();receiver._native=ClassDB.instantiate("NativeWorldReplay");receiver._key="fixture.world";receiver._blocks=weakref(client)
	for asset:String in client_models:receiver._models[keys[asset]]=weakref(client_models[asset])
	var scene:=ReplayScene.new();scene.structures.blocks=client;scene.structures._models=client_models
	scene.structures._queries=ClassDB.instantiate("NativeStructureQueries");scene.structures._model_list=client_models.values();scene.structures._all_model_list=client_models.values();receiver._scene=weakref(scene)
	var observations:Array[bool]=[]
	var observe:=func()->void:
		var coherent:bool=client.get_cell(point)==word
		for asset:String in client_models:
			var identity:int=7+int(asset.get_slice(".",2));coherent=coherent and client_models[asset].get_instance(identity)==host_models[asset].get_instance(identity)
		observations.append(coherent)
	client.cells_changed.connect(func(_bounds:AABB):observe.call())
	for owner:Node3D in client_models.values():owner.obstacles_changed.connect(func(_bounds:AABB):observe.call())
	var encoded:Dictionary=journal.encode_after(0);var decoded:Dictionary=journal.decode_batch(encoded.bytes,0)
	receiver.accept_batch(decoded);receiver.advance()
	var installed:bool=client.get_cell(point)==word and not receiver._failed
	for asset:String in client_models:
		var identity:int=7+int(asset.get_slice(".",2));installed=installed and client_models[asset].get_instance(identity)==host_models[asset].get_instance(identity)
	check(installed,"compound journal replay installs every actual native block/model member before any publication")
	check(not observations.is_empty() and observations.all(func(ok:bool)->bool:return ok),"actual native block/model observers never see a partially installed structural transaction")
	if installed:
		var deadline:=Time.get_ticks_msec()+3000
		while receiver.cursor()!=decoded.through and Time.get_ticks_msec()<deadline:receiver.advance();await process_frame
		check(receiver.cursor()==decoded.through and receiver.quiesce(),"compound structural acknowledgement waits for every native collider/publication fence")
	var before:PackedByteArray=client.capture_snapshot();var before_models:Dictionary={}
	for asset:String in client_models:before_models[asset]=client_models[asset].capture_snapshot()
	var before_observers:=observations.size();var malformed:Array=changes.duplicate(true)
	var damaged:PackedByteArray=malformed.back().payload.duplicate();damaged[damaged.size()-1]^=1;malformed.back().payload=damaged
	var invalid:RefCounted=ClassDB.instantiate("NativeSessionJournal");invalid.configure("malformed compound structural replay".sha256_buffer(),7);invalid.publish(malformed)
	var refused=preload("res://addons/addon_coop_gameplay/world_source.gd").new();refused._native=ClassDB.instantiate("NativeWorldReplay");refused._key="fixture.world";refused._blocks=weakref(client);refused._scene=weakref(scene)
	for asset:String in client_models:refused._models[keys[asset]]=weakref(client_models[asset])
	encoded=invalid.encode_after(0);decoded=invalid.decode_batch(encoded.bytes,0);refused.accept_batch(decoded);refused.advance()
	var preserved:bool=client.capture_snapshot()==before and observations.size()==before_observers
	for asset:String in client_models:preserved=preserved and client_models[asset].capture_snapshot()==before_models[asset]
	check(refused._failed and preserved,"one damaged compound model refuses every native member before mutation or observer notification")
	refused.end()
	receiver.end();scene.free();host.free();client.free()
	for owner:Node3D in host_models.values():owner.free()
	for owner:Node3D in client_models.values():owner.free()

func ground_replay()->void:
	var host=preload("res://addons/world_ecosystem/ground_cover.gd").new();var client=preload("res://addons/world_ecosystem/ground_cover.gd").new()
	host.removed=ClassDB.instantiate("NativeGroundCoverState");client.removed=ClassDB.instantiate("NativeGroundCoverState");host.removed.bind_world(1703,1);client.removed.bind_world(1703,1)
	var history:RefCounted=ClassDB.instantiate("NativeSessionJournal");var decoder:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	var world:="native ground replay owner".sha256_buffer();history.configure(world,7);decoder.configure(world,7)
	var source=preload("res://addons/addon_coop_gameplay/world_source.gd").new();source._native=ClassDB.instantiate("NativeWorldReplay");source._authority=true;source._key="fixture.world";source._journal=history;source._ground=weakref(host)
	host.edits_changed.connect(source._ground_published)
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new();receiver._native=ClassDB.instantiate("NativeWorldReplay");receiver._key="fixture.world";receiver._ground=weakref(client)
	var scene:=ReplayScene.new();receiver._scene=weakref(scene)
	var bounds:=AABB(Vector3(9.5,19.5,9.5),Vector3.ONE)
	var session=preload("res://addons/addon_game_session/session_service.gd").new()
	session._world_source=source;session._server=true;session._public_host=true
	source.changed.connect(session._world_source_changed);source.motion_committed.connect(session._world_motion_committed)
	var input_view:int=session.view
	var material:ShaderMaterial=preload("res://addons/world_ecosystem/boulder_material.tres").duplicate()
	var geometry:Mesh=preload("res://addons/world_ecosystem/woodland_mesh.gd").build(0)
	for cover:Node3D in [host,client]:
		cover.rock_damage=ClassDB.instantiate("NativeWorldDurability")
		cover.fractures=ClassDB.instantiate("NativeBoulderFracture");cover.add_child(cover.fractures)
		check(cover.fractures.configure(geometry,material,cover.rock_damage) and cover.fractures.upsert_rows(PackedInt64Array([1,2]),PackedFloat32Array([1,0,0,10,0,1,0,20,0,0,1,10,1,0,0,12,0,1,0,20,0,0,1,10])),"resident boulder pair starts intact")
	var effects:Array=[]
	host.boulder_struck.connect(func(id:int,at:Vector3,damage:int):effects.append([id,at,damage]))
	for stage in [1,2]:
		host.rock_damage.hit("cover:1",240,80);host.damage_boulder(1,Vector3(10,21,11))
		if effects.size()==stage:client.present_boulder_hit.callv(effects.back())
		check(client.fractures.stage(1)==stage and not client.removed.contains(1),"guest sees incremental crack stage "+str(stage)+" before exclusion")
	client.present_boulder_hit(1,Vector3.ZERO,80)
	client.present_boulder_hit(2,Vector3.INF,160)
	check(client.fractures.stage(1)==2 and client.fractures.stage(2)==0,"older or invalid fracture cues cannot rewind or damage another boulder")
	host.fractures.finish(1)
	host.removed.mark(1);host.edits_changed.emit(bounds,PackedInt64Array([1]));source.advance()
	var encoded:Dictionary=history.encode_after(0);var batch:Dictionary=decoder.decode_batch(encoded.bytes,0);receiver.accept_batch(batch);receiver.advance()
	check(client.removed.contains(1) and receiver.cursor()==0,"ground owner event installs canonical native flags before journal acknowledgement")
	check(client.fractures.stage(1)==3 and client.fractures.stage(2)==0,"guest sees the mined boulder fracture without animating its neighbour")
	client.present_boulder_hit(1,Vector3.ZERO,160)
	check(client.fractures.stage(1)==3 and client.rock_damage.record_count()==0,"late impact cannot undo a finished boulder or restore its transient damage")
	check(session.view==input_view,"host harvesting the boulder keeps guest movement on the current view")
	receiver.advance()
	check(receiver.cursor()==batch.through and receiver.quiesce() and client.resident.is_empty(),"an offscreen ground owner retains canonical depletion without inventing render instances")
	var saved:PackedByteArray=client.removed.capture_storage_snapshot();var restored:RefCounted=ClassDB.instantiate("NativeGroundCoverState")
	check(restored.restore_storage_snapshot(saved) and restored.contains(1),"existing native ground save codec retains the replicated exclusion")
	var identity:int=host.removed.add(8,Transform3D(Basis.IDENTITY,Vector3(10,20,10)))
	host.edits_changed.emit(bounds,PackedInt64Array());source.advance();encoded=history.encode_after(receiver.cursor());batch=decoder.decode_batch(encoded.bytes,receiver.cursor());receiver.accept_batch(batch);receiver.advance();receiver.advance()
	check(identity>0 and client.removed.capture_storage_snapshot()==host.removed.capture_storage_snapshot() and receiver.cursor()==batch.through,"the same native ground patch installs exact authored identities and transforms without another definition or packet layout")
	host.removed.erase(identity);host.edits_changed.emit(bounds,PackedInt64Array());source.advance();encoded=history.encode_after(receiver.cursor());batch=decoder.decode_batch(encoded.bytes,receiver.cursor());receiver.accept_batch(batch);receiver.advance();receiver.advance()
	check(client.removed.capture_storage_snapshot()==host.removed.capture_storage_snapshot() and receiver.quiesce(),"scoped authored removal preserves native natural tombstones and outside ownership")
	scene.free();receiver.end();source.end();host.free();client.free()

func ordered_ground_publication(host:RefCounted,water:RefCounted,field_delta:PackedByteArray,regions:PackedInt32Array,archive:RefCounted,point:Vector3)->void:
	var owner=preload("res://addons/world_ecosystem/ground_cover.gd").new();owner.removed=ClassDB.instantiate("NativeGroundCoverState");owner.removed.bind_world(1703,1)
	var planted:int=owner.removed.add(2,Transform3D(Basis.IDENTITY,point))
	var projection:RefCounted=ClassDB.instantiate("NativeGroundCoverState");projection.bind_world(1703,1)
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure("ordered ground publication".sha256_buffer(),9)
	var bridge=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	bridge._authority=true;bridge._key="fixture.world";bridge._codec="native_world_replay";bridge._version=1;bridge._journal=journal;bridge._ground=weakref(owner)
	bridge._native=ClassDB.instantiate("NativeWorldReplay");bridge._native.configure(host,water,archive)
	var job=preload("res://addons/addon_coop_gameplay/world_source.gd").PackJob.new()
	job.native=bridge._native;job.field=field_delta;job.snapshot=water.freeze_replay_delta(regions)
	var bounds:=AABB(point-Vector3.ONE,Vector3.ONE*2)
	job.companions=[bridge._ground_product(bounds,PackedInt64Array())]
	job.task=WorkerThreadPool.add_task(job.run);bridge._jobs.append(job)
	# A later real action changes the same owner while field/water encoding is
	# pending. Publication priority must never reinstall the older authored row.
	owner.removed.erase(planted);bridge._ground_published(bounds,PackedInt64Array())
	for frame in 60:
		bridge.advance()
		if journal.state().sequence==2:break
		await process_frame
	var encoded:Dictionary=journal.encode_after(0);var decoded:Dictionary=journal.decode_batch(encoded.bytes,0)
	check(decoded.ok and decoded.commits.size()==2,"pending native field encoding and later direct ground action both publish within the original bounded journal")
	if decoded.ok and decoded.commits.size()==2:
		check(decoded.commits[0].changes.size()==2 and decoded.commits[1].changes.size()==1,"canonical capture order keeps the compound field edit ahead of its later direct ground action")
		for commit:Dictionary in decoded.commits:
			for change:Dictionary in commit.changes:
				if change.codec!=bridge.GROUND_CODEC:continue
				var state:Dictionary=projection.ground_patch_state()
				check(change.version==2 and change.payload.decode_s64(0)==0 and projection.restore_ground_patch(change.payload.slice(8),state.revision,state.owner).ok,"ordered native ground consequence installs through the unchanged canonical codec")
		check(projection.profile().placed==0,"an earlier queued terrain companion cannot resurrect a plant collected by a later action")
	bridge.end();job.snapshot=null;owner.free()

class DelayedReceipt extends RefCounted:
	var cursor:=0
	var wakes:=0
	func wake_source()->void:wakes+=1
	func status()->Dictionary:return {"cursor":cursor}
func ordered_block_publication(host:RefCounted,water:RefCounted,field_delta:PackedByteArray,regions:PackedInt32Array,archive:RefCounted)->void:
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld");blocks.configure_collision_only()
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure("ordered paid construction".sha256_buffer(),9)
	var bridge=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	bridge._authority=true;bridge._key="fixture.world";bridge._codec="native_world_replay";bridge._version=1;bridge._journal=journal;bridge._blocks=weakref(blocks)
	bridge._native=ClassDB.instantiate("NativeWorldReplay");bridge._native.configure(host,water,archive)
	var job=preload("res://addons/addon_coop_gameplay/world_source.gd").PackJob.new()
	job.native=bridge._native;job.field=field_delta;job.snapshot=water.freeze_replay_delta(regions)
	job.task=WorkerThreadPool.add_task(job.run);bridge._jobs.append(job)
	var session=preload("res://addons/addon_game_session/session_service.gd").new()
	session._world_source=bridge;session._server=true;session._public_host=true
	bridge.changed.connect(session._world_source_changed)
	bridge.terrain_committed.connect(session._world_terrain_committed)
	var previous:int=session.view
	blocks.cells_changed.connect(bridge._blocks_published)
	check(blocks.set_cells(PackedInt32Array([10,60,10,1])),"real native construction publishes while an earlier field/water encoding job is queued")
	var ordered:bool=bridge._model_products.size()==1 and bridge._model_products[0].has("capture_order") and bridge._model_products[0].capture_order>job.capture_order
	check(ordered,"native block signal retains canonical capture order alongside earlier asynchronous world work")
	session._flush_views()
	check(session.view==previous and not session._publication_waiting,"queued edits do not invalidate guest input before a journal cursor exists")
	if ordered:
		for frame in 60:
			bridge.advance()
			session._flush_views()
			if journal.state().sequence==2:break
			await process_frame
		check(session.view==previous+1 and not session._publication_waiting,"only one committed movement baseline for overlapping world captures")
		var encoded:Dictionary=journal.encode_after(0);var decoded:Dictionary=journal.decode_batch(encoded.bytes,0)
		check(decoded.ok and decoded.commits.size()==2 and decoded.commits[0].changes[0].key==bridge._key and decoded.commits[1].changes[0].codec==bridge.BLOCK_CODEC,"existing field/water and paid-block products reach the actual native journal in mutation order")
	var delayed:=DelayedReceipt.new()
	bridge.motion_committed.connect(session._world_motion_committed)
	previous=session.view
	for step in 4:
		blocks.set_cells(PackedInt32Array([11+step,60,10,1]))
		bridge.advance();session._flush_views()
	check(session.view==previous and journal.state().sequence==6,"four successive block placements publish without restarting guest input")
	session._peers[2]={"state":"active"}
	session._world_joins[2]={"history":delayed}
	previous=session.view
	bridge.terrain_committed.emit(3)
	session._flush_views()
	check(delayed.wakes==1 and session.view==previous and session._publication_waiting,"terrain delivery starts before interrupting the last confirmed guest input stream")
	delayed.cursor=3
	session._flush_views()
	check(session.view==previous+1 and not session._publication_waiting,"the installed scene receipt releases the usual movement and collision fence")
	bridge.terrain_committed.emit(4)
	var deadline:int=session._terrain_deadline
	bridge.terrain_committed.emit(5)
	check(session._terrain_deadline==deadline,"successive digs do not extend the wait for a slow guest")
	session._terrain_deadline=0
	session._flush_views()
	check(session.view==previous+2 and session._terrain_through<0,"a stalled guest falls back to the full confirmed view without holding up other players")
	session._world_joins.clear();session._peers.clear()
	bridge.end();job.snapshot=null;blocks.free()

func paged_water_replay(coordinate:Vector3i)->void:
	var source:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	var old:=water_fixture(coordinate,1000);var record:=32+catalog.size()
	old.encode_u32(record+12,9) # Existing canonical density plus edited ownership.
	check(source.restore_snapshot(old),"paged replay source has canonical edited ownership")
	var old_record:PackedByteArray=source.capture_region_snapshot(coordinate)
	var updated:=old.duplicate();updated.encode_u64(record+20,75000);updated.encode_u64(16,75500)
	check(source.restore_snapshot(updated),"paged replay source installs its later authoritative quantity")
	var delta:PackedByteArray=source.capture_replay_delta(PackedInt32Array([coordinate.x,coordinate.y,coordinate.z]))
	var expected:PackedByteArray=source.capture_region_snapshot(coordinate)
	var deferred:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(old_record)
	check(deferred.register_deferred_regions(PackedInt32Array([coordinate.x,coordinate.y,coordinate.z]),hash.finish()),"receiver has an unloaded immutable old water record")
	var old_revision:int=deferred.survey_revision_id()
	var prepared:RefCounted=deferred.prepare_replay_delta(delta)
	check(prepared!=null and prepared.commit().ok and deferred.statistics().deferred_regions==0 and deferred.capture_region_snapshot(coordinate)==expected,"authoritative replay replaces deferred baseline ownership with the exact newer resident record")
	var before:PackedByteArray=water_snapshot(deferred)
	check(not deferred.restore_region_snapshot(coordinate,old_record,old_revision,true) and water_snapshot(deferred)==before,"a delayed old baseline read cannot overwrite replayed water")
	var cached:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	old.encode_u32(record+12,5) # Valid pristine occupancy follows normal cache retirement.
	check(cached.restore_snapshot(old),"cached replay source starts with valid pristine occupancy")
	for i in 12:cached.update_ocean_residency(Vector3(1700,40,1700),1)
	check(cached.statistics().ocean_cache_regions==1,"ordinary distant residency places the pristine region in its bounded native cache")
	prepared=cached.prepare_replay_delta(delta)
	check(prepared!=null and prepared.commit().ok and cached.statistics().ocean_cache_regions==0 and cached.capture_region_snapshot(coordinate)==expected,"authoritative replay supersedes cached pristine ownership without regenerating or double-counting it")
	check(cached.statistics().water_ml==75500,"cached replay accounts only resident quantities and retains the unrelated region")
func shared_bucket_exchange()->void:
	var center:=Vector3(42,42,42)
	# Replay needs a current region with density samples. Leave a second
	# region holding 500 ml untouched to verify that the exchange is local.
	var lake:=water_fixture(Vector3i(10,10,10),0)
	var base:=32+catalog.size()
	for z in range(1,7):
		for x in range(1,7):
			for y in range(2,4):lake.encode_u64(base+20+(x+8*y+64*z)*12,125000)
	lake.encode_u64(16,9000500)
	var host:=ReplayScene.new();host.lakes.terrain=host.terrain
	var other:=ReplayScene.new();other.lakes.terrain=other.terrain
	var bag:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	for item in range(401,412):bag.register_item(item,1)
	bag.grant(401,1,0)
	check(host.lakes.water.restore_snapshot(lake) and other.lakes.water.restore_snapshot(lake),"bucket test starts two independent lakes with matching quantities")
	host.lakes.water.set_replay_capture(true)
	var start:=center+Vector3.UP*1.5;var target:=center-Vector3.UP*.75
	var revision:int=bag.get_revision()
	var filled:Dictionary=host.lakes.shared_bucket(start,target,false,bag,0,revision)
	check(filled.ok and bag.snapshot().slots[0].water_ml==1000000 and host.lakes.water.statistics().water_ml==8000500,"shared scoop pays the exact full bucket from the authoritative lake · "+str(filled.reason))
	check(not host.lakes.shared_bucket(start,target,false,bag,0,revision).ok and bag.snapshot().slots[0].water_ml==1000000,"retry during water publication leaves the paid bucket unchanged")
	var frozen:RefCounted=host.lakes.water.freeze_replay_delta(PackedInt32Array())
	var product:RefCounted=other.lakes.water.prepare_replay_delta(frozen.serialize_replay_delta()) if frozen!=null else null
	check(product!=null and product.can_commit() and product.commit().ok and other.lakes.water.statistics().water_ml==8000500,"a real scoop records its changed regions for another water owner")
	var poured:Dictionary=other.lakes.shared_bucket(start,target,true,bag,0,bag.get_revision())
	check(poured.ok and bag.snapshot().slots[0].water_ml==0 and other.lakes.water.statistics().water_ml==9000500,"a pour into the replayed vacancy conserves the original combined quantity · "+str(poured.reason))
	host.free();other.free()

func fallback_replay(host:RefCounted,delta:PackedByteArray,coordinate:Vector3i,origin:Vector3i,size:Vector3i)->void:
	# Nonresident recuts use ordinary settlement. No prepared transaction
	# supplies explicit coordinates, even though water owns a real change.
	var scene:=ReplayScene.new();scene.lakes.terrain=scene.terrain
	var lake=scene.lakes;var water:RefCounted=lake.water
	water.restore_snapshot(water_fixture(coordinate,75000));water.set_replay_capture(true)
	var selected:=PackedInt32Array([coordinate.x,coordinate.y,coordinate.z,coordinate.x+10,coordinate.y,coordinate.z])
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var bridge=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	bridge._scene=weakref(scene);bridge._authority=true;bridge._key="fixture.world";bridge._codec="native_world_replay";bridge._version=1
	bridge._native=ClassDB.instantiate("NativeWorldReplay");bridge._native.configure(host,water,archive)
	bridge._journal=ClassDB.instantiate("NativeSessionJournal");bridge._journal.configure("lake fallback".sha256_buffer(),9)
	var area:=AABB(Vector3(coordinate)*4,Vector3.ONE*4)
	scene.terrain.edit_ticket=19;scene.terrain.committed_replay_delta=delta;scene.terrain.world_ready=true
	lake._replay_required_ticket=19
	check(lake.committed_replay_regions(19)==null,"wet edit before any settlement cannot be mistaken for dry terrain")
	lake._settle_committed_edit(area,19)
	bridge._published(area,19);bridge.advance()
	check(not bridge._failed and bridge._jobs.size()==1 and bridge._jobs[0].task<0,"lake edit with ordinary settlement waits for water instead of aborting the connected guest")
	if not bridge._failed and bridge._jobs.size()==1:
		# Isolate packing from simulation time. The live shoreline test also
		# exercises the actual equilibrium, publication and transport barriers.
		var job=bridge._jobs[0]
		job.snapshot=water.freeze_replay_delta(job.regions)
		job.task=WorkerThreadPool.add_task(job.run)
		for frame in 90:
			bridge.advance()
			if bridge._jobs.is_empty():break
			await process_frame
		var batch:Dictionary=bridge._journal.decode_batch(bridge._journal.encode_after(0).bytes,0)
		var guest:=core();var projected:RefCounted=ClassDB.instantiate("NativeRegionalWater")
		projected.restore_snapshot(water_fixture(coordinate,1000))
		var view:RefCounted=ClassDB.instantiate("NativeWorldReplay");view.configure(guest,projected,archive)
		check(batch.ok and batch.commits.size()==1 and view.apply(batch.commits[0].changes[0].payload).ok,"guest accepts the fallback journal product")
		check(field(guest,origin,size)==field(host,origin,size),"guest installs the lake bed field")
		var expected:PackedByteArray=water.capture_replay_delta(selected)
		check(not expected.is_empty() and projected.capture_replay_delta(selected)==expected and projected.statistics().water_ml==75500,"guest installs the changed lake including untouched neighbour")
		check(bridge.quiesce() and bridge._admit_edit([]),"subsequent dig admitted after fallback publication")
		view.close()
	bridge.end();scene.free()

func bucket_replay(snapshot:RefCounted,coordinate:Vector3i)->void:
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal");journal.configure("bucket water".sha256_buffer(),9)
	var bridge=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	bridge._authority=true;bridge._key="fixture.world";bridge._journal=journal
	bridge._native=ClassDB.instantiate("NativeWorldReplay")
	var job=preload("res://addons/addon_coop_gameplay/world_source.gd").PackJob.new()
	job.snapshot=snapshot;job.water_only=true;job.task=WorkerThreadPool.add_task(job.run);bridge._jobs.append(job)
	for frame in 60:
		bridge.advance()
		if journal.state().sequence==1:break
		await process_frame
	var encoded:Dictionary=journal.encode_after(0);var decoded:Dictionary=journal.decode_batch(encoded.bytes,0)
	check(decoded.ok and decoded.commits.size()==1 and decoded.commits[0].changes[0].codec==bridge.WATER_CODEC,"standalone water change reaches the ordered journal without a terrain edit")
	var scene:=ReplayScene.new();scene.lakes.water.restore_snapshot(water_fixture(coordinate,1000))
	var view=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	view._key=bridge._key;view._native=ClassDB.instantiate("NativeWorldReplay")
	view.accept_batch(decoded)
	if not view._failed and not view._commits.is_empty():view._install_commit(scene,view._commits[0])
	check(view._installing.get("water",false) and water_snapshot(scene.lakes.water).decode_u64(16)==7500,"bucket replay installs the exact changed quantity and preserves the other region")
	view._scene=weakref(scene)
	view.advance()
	check(view.cursor()==0 and view._waiting=="water_publish","water changed by a replay still blocks confirmation until published")
	view.end();bridge.end();scene.free()

func terrain_acknowledgement()->void:
	var scene:=ReplayScene.new()
	scene.terrain.planner=ClassDB.instantiate("NativeTerrainPlanner")
	scene.terrain.world_ready=true
	scene.terrain.focus=Vector3(808,32,808)
	var receiver=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	receiver._native=ClassDB.instantiate("NativeWorldReplay")
	receiver._scene=weakref(scene)
	var receipts:Array=[]
	receiver.batch_applied.connect(func(through:int):receipts.append(through))
	var bounds:=AABB(Vector3(804,30,804),Vector3(8,8,8))
	receiver._commits=[{"sequence":1}];receiver._through=1
	receiver._installing={"sequence":1,"world":true,"bounds":bounds}
	receiver.advance()
	check(receipts.is_empty(),"a nearby dig still needs the guest's actual terrain collider")
	scene.terrain.active_leaves[Vector2i(50,50)]=true
	scene.terrain.pending_edit=true
	receiver.advance()
	check(receipts.is_empty(),"terrain publication cannot be acknowledged mid-edit")
	scene.terrain.pending_edit=false
	var water:RefCounted=scene.lakes.water
	check(water.restore_snapshot(water_fixture(Vector3i(405,8,405),1000)),"load a distant pool unrelated to the dig")
	water.next_mesh_batch(true,true,false,false)
	var status:Dictionary=water.runtime_state()
	check((status.mesh_batch_active or status.mesh_publish_pending) and not status.urgent_batch,"an ordinary distant water mesh is still in progress")
	for frame in 5:receiver.advance()
	check(receipts==[1] and receiver.quiesce(),"a nearby dry dig is acknowledged once during unrelated water work")
	check(not receiver._can_install(scene) and scene.lakes.replay_waiting,"a second edit waits for the current immutable mesh batch to finish")
	receiver.end()
	check(not scene.lakes.replay_waiting,"leaving releases the pending water installation")
	scene.free()

func run()->void:
	for extension in ["tf_runtime/tf_runtime","volumetric_terrain/terrain_core","volumetric_water/volumetric_water","world_runtime/world_runtime","structures/structures","player_runtime/player_runtime","vegetation_runtime/vegetation_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	if not ClassDB.class_exists("NativeWorldReplay"):check(false,"paired native world replay registers");quit(1);return
	model_replay()
	await tree_replay()
	await block_replay()
	await compound_structure_replay()
	ground_replay()
	catalog=ClassDB.instantiate("NativeLakeCatalog").encode([])
	terrain_acknowledgement()
	shared_bucket_exchange()
	paged_water_replay(Vector3i(202,9,202))
	var host:=core();var client:=core();var point:=Vector3(808,0,808)
	point.y=host.execute(Codec.point_command(point)).decode_float(12)-.5
	var origin:=Vector3i(point.floor())-Vector3i(8,8,8);var size:=Vector3i(17,17,17)
	var coordinate:=Vector3i(point/4);var selected:=PackedInt32Array([coordinate.x,coordinate.y,coordinate.z])
	var host_water:RefCounted=ClassDB.instantiate("NativeRegionalWater");var client_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	check(host_water.restore_snapshot(water_fixture(coordinate,1000)) and client_water.restore_snapshot(water_fixture(coordinate,1000)),"independent source/receiver restore the same actual native water baseline")
	var initial_field:=field(client,origin,size);var initial_cubes:=cubes(client,origin,size);var initial_water:=water_snapshot(client_water)
	var remote_origin:=origin+Vector3i(40,0,0);var untouched:=field(client,remote_origin,Vector3i(3,3,3))
	var empty_delta:PackedByteArray=host_water.capture_replay_delta(PackedInt32Array())
	check(not empty_delta.is_empty(),"zero water consequences have an explicit bounded canonical product")
	check(host_water.restore_snapshot(water_fixture(coordinate,75000)),"authoritative native water owner changes its real quantities while preserving the other region")
	var before:int=host.field_patch_state().revision
	check(Codec.reply_ok(host.execute(Codec.brush(point,point,.7,0,false,1))),"authoritative density edit uses the actual terrain algorithm")
	var block:=origin+Vector3i(3,3,3)
	check(Codec.reply_ok(host.execute(Codec.command(3,[block.x,block.y,block.z,2]))),"authoritative cube change uses the actual canonical block owner")
	var state:Dictionary=host.field_patch_state()
	var terrain_delta:PackedByteArray=host.capture_replay_delta(origin,size,before,state.revision,state.epoch)
	var wet_delta:PackedByteArray=host_water.capture_replay_delta(selected)
	check(not terrain_delta.is_empty() and host.validate_replay_delta(terrain_delta) and not wet_delta.is_empty(),"native owners capture bounded canonical terrain/cube and changed-water products")
	var frozen:RefCounted=host_water.freeze_replay_delta(selected)
	check(frozen!=null and host_water.freeze_replay_delta(PackedInt32Array([coordinate.x,coordinate.y,coordinate.z,coordinate.x,coordinate.y,coordinate.z]))==null,"committed water capture owns a bounded snapshot and refuses duplicate coordinates")
	host_water.restore_snapshot(water_fixture(coordinate,4000))
	var encode:=Thread.new();encode.start(frozen.serialize_replay_delta)
	var frozen_bytes:PackedByteArray=encode.wait_to_finish()
	check(frozen_bytes==wet_delta,"worker serialization preserves the frozen committed water after the live owner changes")
	check(host_water.restore_snapshot(water_fixture(coordinate,75000)),"authoritative owner restores the frozen generation for the paired application controls")
	frozen=null
	var consequences:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	consequences.restore_snapshot(water_fixture(coordinate,7000));consequences.set_replay_capture(true)
	consequences.settle_after_edit(AABB(Vector3(coordinate)*4,Vector3(4,4,4)))
	var ownership_capture:RefCounted=consequences.freeze_replay_delta(PackedInt32Array())
	check(ownership_capture!=null and ownership_capture.serialize_replay_delta().decode_u32(12)==1,"native footprint captures later water-settlement ownership without a caller-maintained region list")
	await bucket_replay(ownership_capture,coordinate)
	ownership_capture=null;consequences.set_replay_capture(false)
	var raw:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var source:RefCounted=ClassDB.instantiate("NativeWorldReplay");var receiver:RefCounted=ClassDB.instantiate("NativeWorldReplay")
	check(source.configure(host,host_water,raw) and receiver.configure(client,client_water,raw) and not receiver.configure(client,client_water,raw),"paired source and receiver bind the real native owners exactly once")
	var product:PackedByteArray=source.pack(terrain_delta,wet_delta)
	await fallback_replay(host,terrain_delta,coordinate,origin,size)
	check(not product.is_empty() and product.size()<1024*1024,"one paired world change fits the journal's real product budget")
	await ordered_ground_publication(host,host_water,terrain_delta,selected,raw,point)
	await ordered_block_publication(host,host_water,terrain_delta,selected,raw)
	var damaged:=wet_delta.duplicate();damaged[damaged.size()-1]^=1
	var bad:PackedByteArray=source.pack(terrain_delta,damaged)
	check(not receiver.apply(bad).ok and field(client,origin,size)==initial_field and cubes(client,origin,size)==initial_cubes and water_snapshot(client_water)==initial_water,"damaged water fails before either terrain or quantities change")
	damaged=terrain_delta.duplicate();damaged[damaged.size()-1]^=1
	bad=raw.encode({"terrain":damaged,"volumetric_water":wet_delta})
	check(not receiver.apply(bad).ok and water_snapshot(client_water)==initial_water and field(client,origin,size)==initial_field,"damaged terrain cannot install its otherwise valid water consequences")
	bad=raw.encode({"terrain":terrain_delta,"volumetric_water":wet_delta,"private_fixture":PackedByteArray([31])})
	check(not receiver.apply(bad).ok,"unrecognized owner sections cannot enter the paired world mutation")
	var thread:=Thread.new();thread.start(receiver.apply.bind(product));var foreign:Dictionary=thread.wait_to_finish()
	check(not foreign.ok and field(client,origin,size)==initial_field,"foreign thread cannot mutate the live water owner or install half a world change")
	var result:Dictionary=receiver.apply(product)
	check(result.ok and result.has("water") and result.water.regions==1,"one native owner-thread call installs the complete paired world change")
	check(field(client,origin,size)==field(host,origin,size) and cubes(client,origin,size)==cubes(host,origin,size),"received canonical density/material and cube bytes exactly match authority")
	check(client.field_patch_state().revision==host.field_patch_state().revision,"native replay keeps the authoritative revision instead of counting its two codecs as two edits")
	check(water_snapshot(client_water)==water_snapshot(host_water),"received native water state exactly preserves quantities, density and untouched regions")
	check(field(client,remote_origin,Vector3i(3,3,3))==untouched,"regional replay leaves distant terrain unchanged")
	var after_field:=field(client,origin,size);var after_water:=water_snapshot(client_water)
	check(not receiver.apply(product).ok and field(client,origin,size)==after_field and water_snapshot(client_water)==after_water,"duplicate/reordered delta rejects without applying or rewarding twice")
	var prepared:RefCounted=client_water.prepare_replay_delta(wet_delta)
	check(prepared!=null and prepared.can_commit(),"valid water replacement can be fully prepared without a live mutation")
	client_water.restore_snapshot(water_fixture(coordinate,4000))
	check(not prepared.can_commit() and not prepared.commit().ok,"a changed water generation invalidates its prepared replacement before install")
	var restored:=core();var terrain_save:PackedByteArray=client.execute(Codec.command(4,[3])).slice(12)
	var command:=Codec.command(5);command.append_array(terrain_save)
	var restored_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
	check(Codec.reply_ok(restored.execute(command)) and field(restored,origin,size)==after_field and cubes(restored,origin,size)==cubes(client,origin,size),"native save/reload retains replayed density and cubes through the original codec")
	check(restored_water.restore_snapshot(after_water) and water_snapshot(restored_water)==after_water,"native water save/reload retains the exact authoritative replay result")
	var too_big:=PackedByteArray();too_big.resize(1024*1024+1)
	check(not receiver.apply(too_big).ok and not source.pack(too_big,wet_delta).size(),"product admission rejects oversized input before decode or owner mutation")
	receiver.close();source.close();prepared=null
	check(not receiver.apply(product).ok,"closed replay ownership refuses further state")
	print("COOP_WORLD_REPLAY assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
