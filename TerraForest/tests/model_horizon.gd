# SPDX-License-Identifier: 0BSD
extends SceneTree
const ASSET:="test/model_horizon"
var checks:=0
var failures:=0
var output:="res://reports/model_horizon"
func _initialize()->void:
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	run.call_deferred()
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func pose(point:Vector3)->PackedFloat32Array:
	return PackedFloat32Array([1,0,0,point.x,0,1,0,point.y,0,0,1,point.z])
func drain(horizon:Node,record_budget:int=1024,upload_budget:int=3)->bool:
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		horizon.advance(record_budget,upload_budget,10000)
		var state:Dictionary=horizon.statistics()
		if not state.error.is_empty():print("HORIZON_ERROR ",state);return false
		if state.ready:return true
		await process_frame
	return false
func run()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--view-output="):output=argument.trim_prefix("--view-output=")
		if argument.begins_with("--check-evidence-dir="):output=argument.trim_prefix("--check-evidence-dir=")
	DirAccess.make_dir_recursive_absolute(output)
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(batch)
	var mesh:=BoxMesh.new();mesh.size=Vector3(.4,.6,.8)
	check(batch.configure_asset(ASSET,mesh) and batch.configure_render_streaming(true,16,128,1048576,2,49152),"ordinary model source configures bounded local rendering")
	var ids:=PackedInt64Array();var values:=PackedFloat32Array()
	for index in 600:
		ids.append(index+1);values.append_array(pose(Vector3((index%20)*.8,1,(index/20)*.8)))
	ids.append(10001);values.append_array(pose(Vector3(2050,2,-8)))
	check(batch.upsert_instances(ids,values),"fixture includes dense near region and never-near distant prop")
	var original:PackedByteArray=batch.capture_snapshot()
	var near_packet:PackedByteArray=batch.capture_region(Vector3i.ZERO)
	var far_packet:PackedByteArray=batch.capture_region(Vector3i(64,0,-1))
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	var codec:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot");codec.configure_assets(PackedStringArray([ASSET]))
	var raw:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var archive:RefCounted=ClassDB.instantiate("NativeRegionWorldArchive");archive.configure(raw,codec,true)
	var path:=ProjectSettings.globalize_path(output.path_join("fixture.trw"))
	check(archive.acquire(path) and archive.publish(path,archive.encode({"terrain":PackedByteArray([1]),"structures":codec.encode(blocks.capture_snapshot(),{ASSET:original})}))==OK and archive.start_region_reads(8,64*1024*1024),"isolated archived fixture starts existing shared reader")
	var pin:PackedByteArray=archive.published_model_index(ASSET).checkpoint
	var horizon:Node=ClassDB.instantiate("NativeModelHorizon");root.add_child(horizon)
	check(not horizon.configure(archive,[batch,batch],{ASSET:pin}),"duplicate collection rejects without claiming renderer")
	check(horizon.configure(archive,[batch],{ASSET:pin}),"persistent visual owner replaces distance-limited representation")
	horizon.set_process(false)
	check(not batch.unload_region(near_packet),"retirement cannot erase the only unseeded transform source")
	horizon.advance(3,1,10000)
	check(horizon.statistics().last_records<=3 and horizon.statistics().last_uploads<=1 and not horizon.statistics().ready,"initial publication respects record and upload budgets")
	var near_bounds:=AABB(Vector3(-2,-2,-2),Vector3(32,8,32))
	var far_bounds:=AABB(Vector3(2040,-2,-16),Vector3(24,8,24))
	var spatial_api:=horizon.has_method("is_region_ready")
	check(spatial_api,"native model owner exposes reflected spatial readiness")
	while horizon.statistics().records<600 and horizon.statistics().error.is_empty():
		horizon.advance(600-int(horizon.statistics().records),3,10000)
	check(spatial_api and horizon.call("is_region_ready",near_bounds) and not horizon.statistics().ready,"complete nearby pages are ready while unrelated distant seeds remain")
	check(horizon.represented_ids(batch).size()==600 and batch.is_render_region_ready(near_bounds),"nearby partial page publishes through the existing visual owner before distant bootstrap")
	check(spatial_api and not horizon.call("is_region_ready",far_bounds),"unseeded distant geometry remains explicitly unavailable")
	check(await drain(horizon) and horizon.represented_ids(batch)==ids,"all canonical models acquire visible ownership without a distance cutoff")
	check(spatial_api and horizon.call("is_region_ready",far_bounds) and not horizon.call("is_region_ready",AABB()),"completed distant bounds become ready and invalid bounds are rejected")
	check(batch.render_stats().resident_batches==0 and horizon.statistics().pages==4,"no duplicate near renderer or per-instance scene nodes remain")
	check(horizon.statistics().uploads==4 and horizon.statistics().uploaded_bytes==601*48,"bootstrap uploads each completed page once, including deferred partial pages")
	var first:MultiMeshInstance3D=batch.get_child(0)
	check(first.multimesh.mesh==mesh and first.multimesh.instance_count<=256,"draw pages share the exact source mesh in bounded batches")
	if DisplayServer.get_name()!="headless":check(first.multimesh.get_instance_transform(0).origin.is_equal_approx(Vector3.ZERO+Vector3(0,1,0)),"native GPU buffer retains first canonical transform")
	horizon.set_process(true)
	await process_frame;await process_frame
	horizon.set_process(false)
	var callback_profile:Dictionary=horizon.process_frame_profile()
	check(callback_profile.available and callback_profile.ended_us>=callback_profile.started_us and callback_profile.process_us==callback_profile.ended_us-callback_profile.started_us,"configured model horizon retains one complete process interval")
	horizon.advance()
	check(horizon.process_frame_profile()==callback_profile and horizon.represented_ids(batch)==ids,"manual model advance preserves callback attribution and canonical representation")
	var before:Dictionary=horizon.statistics()
	for iteration in 12:horizon.advance()
	check(horizon.statistics().uploaded_bytes==before.uploaded_bytes and horizon.statistics().last_records==0,"idle scene does not rescan model records or upload transforms")
	batch.set_render_focus(Vector3(100000,10,100000))
	for frame in 4:await process_frame
	horizon.advance()
	check(horizon.represented_ids(batch)==ids and batch.render_stats().resident_batches==0,"arbitrarily distant player focus does not evict world visuals")
	check(batch.set_instance_visual_hidden(1,true) and batch.capture_snapshot()==original,"active door rig masks only its GPU visual")
	if DisplayServer.get_name()!="headless":check(is_zero_approx(first.multimesh.get_instance_transform(0).basis.determinant()),"active leaf has no duplicate persistent visual")
	check(batch.unload_region(far_packet) and batch.unload_region(near_packet),"canonical model regions retire while persistent visual pages remain")
	check(batch.set_instance_visual_hidden(1,false),"retiring rig reveals unloaded canonical horizon pose")
	if DisplayServer.get_name()!="headless":check(first.multimesh.get_instance_transform(0).basis.is_equal_approx(Basis.IDENTITY),"unloaded leaf remains visible after rig removal")
	check(await drain(horizon),"visual-only transition drains without gameplay hydration")
	before=horizon.statistics()
	before=horizon.statistics();horizon.advance()
	check(batch.stats().instances==0 and horizon.represented_ids(batch)==ids and horizon.statistics().uploaded_bytes==before.uploaded_bytes,"cold retirement has no visual rebuild or gameplay hydration")
	check(batch.restore_region(near_packet),"near canonical region rehydrates independently of visuals")
	horizon.advance()
	check(horizon.represented_ids(batch)==ids and horizon.statistics().uploaded_bytes==before.uploaded_bytes,"near readmission does not duplicate or republish visual ownership")
	var history:RefCounted=ClassDB.instantiate("NativeStaticHistory");history.configure([batch],65536,32)
	check(history.erase(batch,2),"authoritative prop removal enters ordinary history")
	horizon.advance(8,1,10000)
	var remaining:=ids.duplicate();remaining.remove_at(1)
	check(horizon.represented_ids(batch)==remaining,"removing one prop never hides its unchanged page neighbors")
	check(history.undo() and await drain(horizon) and horizon.represented_ids(batch)==ids,"undo restores one identity without duplicate far instances")
	var moved:=pose(Vector3(-2048,5,512))
	check(batch.upsert_instances(PackedInt64Array([1]),moved),"canonical prop can move across distant owner regions")
	check(spatial_api and not horizon.call("is_region_ready",near_bounds),"unpublished authoritative changes cannot claim current nearby visuals")
	horizon.advance(8,1,10000)
	check(horizon.represented_ids(batch)==ids and horizon.statistics().last_uploads==1,"cross-region move updates its stable visual page without a two-page handoff")
	check(batch.remove_instances(PackedInt64Array([1])) and batch.upsert_instances(PackedInt64Array([1]),pose(Vector3(3,2,3))) and await drain(horizon) and horizon.represented_ids(batch)==ids,"remove and reinsert before publication keeps one GPU identity")
	check(batch.restore_region(far_packet),"far canonical source can be restored for checkpoint parity")
	check(batch.restore_snapshot(original),"whole-collection snapshot reset succeeds")
	check(await drain(horizon) and horizon.represented_ids(batch)==ids,"snapshot generation reset discards stale visuals and reconstructs exact IDs")
	check(batch.capture_snapshot()==original,"visual ownership never changes canonical snapshot bytes")
	var patch_state:Dictionary=batch.placement_patch_state()
	var patch:PackedByteArray=batch.capture_placement_patch(Vector3i(-1,0,-1),Vector3i(32,8,32),patch_state.revision,patch_state.owner)
	check(not patch.is_empty(),"location baseline captures resident models without distant visual records")
	check(batch.remove_instances(PackedInt64Array([1,2])) and batch.upsert_instances(PackedInt64Array([3,20000]),pose(Vector3(28,2,20))+pose(Vector3(20,2,20))) and await drain(horizon),"location fixture publishes removals moves and added props")
	patch_state=batch.placement_patch_state()
	check(batch.restore_placement_patch(patch,patch_state.revision,patch_state.owner).ok and await drain(horizon) and horizon.represented_ids(batch)==ids,"bounded location reset updates persistent near and far visual identities")
	check(batch.capture_snapshot()==original and is_equal_approx(float(horizon.visual_record(batch,3).transform.origin.x),1.6) and horizon.visual_record(batch,20000).is_empty(),"reset publishes exact baseline transforms without added ghost visuals")
	var door:RefCounted=ClassDB.instantiate("NativeHingedDoors")
	check(door.configure(mesh.get_aabb(),Vector3.ZERO,90) and door.toggle(batch,1,AABB()).get("ok",false) and await drain(horizon),"native door interaction updates the shared visual owner")
	var door_visual:Dictionary=horizon.visual_record(batch,1)
	check(not door_visual.transform.basis.is_equal_approx(Basis.IDENTITY),"opened door has the authored rotation in its persistent page")
	check(door.toggle(batch,1,AABB()).get("ok",false) and await drain(horizon) and batch.capture_snapshot()==original,"closing door restores exact legacy placement without duplicate nodes")
	var prefab:Resource=ClassDB.instantiate("NativeBlockPrefab")
	var placement:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	check(prefab.configure(PackedInt32Array([0,0,0,1,0,2,0,1])) and prefab.configure_model_attachments([{"model":ASSET,"transform":Transform3D(Basis.IDENTITY,Vector3(.5,1.5,.5))}]),"isolated block prefab includes one canonical model attachment")
	var placed:Dictionary=placement.place(blocks,prefab,Vector3i(100,10,100),0,{ASSET:batch},[])
	check(placed.get("ok",false) and await drain(horizon) and horizon.represented_ids(batch).size()==602,"direct native prefab commit publishes its attached model: "+str(placed))
	check(batch.restore_snapshot(original) and await drain(horizon) and horizon.represented_ids(batch)==ids,"prefab rollback fixture leaves original visual identities")
	horizon.clear()
	check(batch.unload_region(near_packet) and batch.unload_region(far_packet),"metadata-only fresh bootstrap retires both source regions")
	check(horizon.configure(archive,[batch],{ASSET:pin}),"fresh renderer binds immutable unloaded model checkpoint")
	horizon.set_process(false);check(await drain(horizon) and horizon.represented_ids(batch)==ids,"never-near archive reads reconstruct all exact world visuals")
	check(batch.stats().instances==0 and batch.collision_stats().resident_bodies==0 and horizon.statistics().reads==2,"archived visual bootstrap does not load editable instances or physics")
	check(archive.region_read_stats().outstanding==0 and archive.region_read_stats().retained_checkpoint_keys==0,"completed bootstrap releases archive requests and checkpoint leases")
	var archived_stats:Dictionary=horizon.statistics()
	var transformed:=Transform3D(Basis.from_euler(Vector3(.1,.3,.2)).scaled(Vector3(1.2,.8,1.4)),Vector3(100,20,-200))
	batch.transform=transformed
	check(batch.get_child(0).get_parent()==batch and batch.get_child(0).global_transform.is_equal_approx(transformed*batch.get_child(0).transform),"collection transforms apply once through native page parenting")
	check(spatial_api and horizon.call("is_region_ready",transformed*near_bounds),"archived ready geometry remains queryable through the collection transform")
	batch.scale=Vector3(0,1,1)
	check(spatial_api and not horizon.call("is_region_ready",near_bounds),"singular collection transforms never claim spatial readiness")
	horizon.clear();batch.transform=Transform3D.IDENTITY
	check(horizon.configure(archive,[batch],{ASSET:pin}),"in-flight mutation fixture binds archived source")
	horizon.set_process(false);horizon.advance(1,1,10000)
	check(batch.restore_region(near_packet) and batch.remove_instances(PackedInt64Array([2])) and batch.upsert_instances(PackedInt64Array([3]),pose(Vector3(3,9,3))),"canonical admission and edits can overlap archived visual reads")
	check(await drain(horizon) and horizon.represented_ids(batch)==remaining and is_equal_approx(float(horizon.visual_record(batch,3).transform.origin.y),9.0),"older archive payload cannot resurrect removal or overwrite a newer pose")
	horizon.clear()
	check(batch.restore_snapshot(original) and batch.unload_region(near_packet) and batch.unload_region(far_packet) and horizon.configure(archive,[batch],{ASSET:pin}),"cancellation fixture queues fresh archived seeds")
	horizon.set_process(false);horizon.advance(1,1,10000);horizon.clear()
	for frame in 8:await process_frame
	check(archive.region_read_stats().outstanding==0 and archive.region_read_stats().retained_checkpoint_keys==0,"clearing pending bootstrap discards native requests and checkpoint pins")
	archive.join_region_reads()
	check(batch.restore_snapshot(original) and batch.clear_instances(),"many-region startup fixture clears canonical source")
	var scattered_ids:=PackedInt64Array();var scattered_poses:=PackedFloat32Array();var packets:Array[PackedByteArray]=[]
	for index in 64:
		scattered_ids.append(index+1);scattered_poses.append_array(pose(Vector3((index%8)*64+1,1,(index/8)*64+1)))
	check(batch.upsert_instances(scattered_ids,scattered_poses) and archive.publish(path,archive.encode({"terrain":PackedByteArray([1]),"structures":codec.encode(blocks.capture_snapshot(),{ASSET:batch.capture_snapshot()})}))==OK,"64 archived visual regions use one immutable checkpoint")
	for index in 64:packets.append(batch.capture_region(Vector3i((index%8)*2,0,(index/8)*2)))
	var unloaded:=true
	for packet:PackedByteArray in packets:unloaded=batch.unload_region(packet) and unloaded
	pin=archive.published_model_index(ASSET).checkpoint
	check(unloaded and archive.start_region_reads(8,64*1024*1024) and horizon.configure(archive,[batch],{ASSET:pin}),"startup reader binds metadata-only regions")
	horizon.set_process(false);horizon.set_preparing(true)
	var startup_before:Dictionary=horizon.statistics()
	# The final region in storage order must be drawable without reading all 63
	# other regions. Keep the two-slot reader and verify the full drain below.
	var arrival:=AABB(Vector3(445,-3,445),Vector3(8,8,8))
	if horizon.has_method("prioritize_region"):horizon.call("prioritize_region",arrival)
	# A checkpoint read may be temporarily unavailable while another owner
	# uses the shared archive. Retry the arrival page before distant regions.
	var occupied_reads:=0
	for index in 8:
		var packet:=packets[index]
		if archive.request_model_region_read(ASSET,Vector3i(index*2,0,0),packet.slice(packet.size()-32),pin,1)>0:occupied_reads+=1
	horizon.advance(1,1,10000)
	check(occupied_reads==8 and horizon.statistics().pending_regions==64 and horizon.statistics().reads==startup_before.reads and not horizon.is_region_ready(arrival),"a stalled initial read keeps every visual region pending")
	var release_deadline:=Time.get_ticks_msec()+5000
	var completed_reads:=0
	while completed_reads<occupied_reads and Time.get_ticks_msec()<release_deadline:
		for row:Dictionary in archive.poll_model_region_reads(8):
			if row.ok:completed_reads+=1
		await process_frame
	check(completed_reads==8 and archive.region_read_stats().outstanding==0,"competing archive reads finish and release their reservations")
	horizon.advance(1,1,10000)
	check(horizon.statistics().preparing and horizon.statistics().read_slots<=2 and horizon.statistics().charged_bytes<=horizon.statistics().byte_limit,"startup retains the two-read window and byte bound")
	var arrival_deadline:=Time.get_ticks_msec()+5000
	while not horizon.is_region_ready(arrival) and horizon.statistics().reads-startup_before.reads<=4 and Time.get_ticks_msec()<arrival_deadline:
		await process_frame
		horizon.advance(1,1,10000)
	check(horizon.is_region_ready(arrival) and not horizon.statistics().ready and horizon.represented_ids(batch).has(64),"arrival page draws while unrelated archive pages are still pending")
	check(await drain(horizon) and horizon.represented_ids(batch)==scattered_ids,"startup batching preserves every never-near archived identity")
	var startup:Dictionary=horizon.statistics()
	check(startup.reads-startup_before.reads==64 and startup.uploads-startup_before.uploads==64 and startup.uploaded_bytes-startup_before.uploaded_bytes==64*48,"startup reads and uploads each tiny source page exactly once")
	var exact_startup:=true
	for index in 64:
		var visual:Dictionary=horizon.visual_record(batch,index+1)
		exact_startup=exact_startup and visual.has("transform") and visual.transform.origin==Vector3((index%8)*64+1,1,(index/8)*64+1)
	check(exact_startup and batch.stats().instances==0 and archive.region_read_stats().retained_checkpoint_keys==0,"startup leaves exact poses, no editable hydration and no checkpoint leases")
	horizon.clear();horizon.set_preparing(false)
	# Live replay can create a previously empty group after entry, while this
	# asset still has dozens of unrelated, never-near archive pages to seed.
	check(horizon.configure(archive,[batch],{ASSET:pin}),"live placement binds the existing metadata-only collection")
	horizon.set_process(false)
	var fresh:=Vector3(545,1,65)
	var local_bounds:=AABB(fresh-Vector3.ONE*2,Vector3.ONE*4)
	check(batch.upsert_instances(PackedInt64Array([65]),pose(fresh)) and not horizon.is_region_ready(local_bounds),"new placement cannot be acknowledged before publication")
	horizon.advance(1,1,10000)
	check(horizon.represented_ids(batch).has(65) and horizon.is_region_ready(local_bounds) and not horizon.is_region_ready(arrival) and not horizon.statistics().ready,"published live placement does not wait for unrelated distant seeds")
	check(await drain(horizon) and horizon.represented_ids(batch)==scattered_ids+PackedInt64Array([65]),"full archive drain preserves the live placement exactly once")
	horizon.clear()
	check(batch.restore_snapshot(original) and batch.clear_instances(),"dense pressure starts from clean canonical source")
	ids.resize(100000);values.resize(1200000)
	for index in 100000:
		ids[index]=index+1
		var value:=pose(Vector3((index%100)*.25,1+(index/10000)*.25,((index/100)%100)*.25))
		for component in 12:values[index*12+component]=value[component]
	check(batch.upsert_instances(ids,values) and horizon.configure(archive,[batch],{}),"100000 model instances configure without a global gameplay expansion")
	horizon.set_process(false)
	check(await drain(horizon,2048,8) and horizon.represented_ids(batch)==ids,"dense fixture reaches complete representation within bounded publications")
	var dense:Dictionary=horizon.statistics()
	check(dense.pages==391 and dense.gpu_transform_bytes==4800000 and dense.charged_bytes<64*1024*1024,"100000 props use 391 pages and 4.8 MB of transform buffers")
	var deleted:=PackedInt64Array([1,257,513,99999])
	check(batch.remove_instances(deleted),"multi-page deletion is accepted")
	var first_deletion_started:=Time.get_ticks_usec()
	horizon.advance(4,1,10000)
	print("MODEL_FIRST_DELETION_US ",Time.get_ticks_usec()-first_deletion_started)
	check(horizon.statistics().rendered==99996 and horizon.statistics().last_uploads<=1,"bounded deletion removes exact GPU identities before deferred page compaction")
	var actual:PackedInt64Array=horizon.represented_ids(batch);var expected:=PackedInt64Array()
	for identity:int in ids:
		if not deleted.has(identity):expected.append(identity)
	check(actual==expected and await drain(horizon),"all 99996 unchanged dense records remain visible through single-upload budget")
	horizon.clear()
	check(horizon.configure(archive,[batch],{},16*1024*1024),"small explicit visual budget configures")
	horizon.set_process(false)
	for tick in 1000:
		horizon.advance(4096,32,10000)
		if not horizon.statistics().error.is_empty():break
	check(not horizon.statistics().ready and not horizon.statistics().error.is_empty() and horizon.statistics().charged_bytes<=16*1024*1024,"insufficient visual budget is explicit rather than silently pretending full coverage")
	var trim:=PackedInt64Array()
	for index in 99000:
		if not deleted.has(index+1001):trim.append(index+1001)
	check(batch.remove_instances(trim),"authoritative removals remain accepted under visual capacity pressure")
	var deadline:=Time.get_ticks_msec()+30000
	while not horizon.statistics().ready and Time.get_ticks_msec()<deadline:
		horizon.advance(4096,32,10000)
		await process_frame
	check(horizon.statistics().ready and horizon.represented_ids(batch)==batch.get_ids(),"capacity pressure recovers after removals without a world reload or missing identities")
	batch.free();horizon.advance()
	check(horizon.statistics().collections==0 and horizon.statistics().rendered==0 and horizon.statistics().gpu_transform_bytes==0,"destroying a source before the visual owner releases all of its draw pages")
	horizon.clear()
	var wide:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(wide)
	var wide_mesh:=BoxMesh.new();wide_mesh.set_meta("world_render_region_span",4)
	check(wide.configure_asset("test/wide_pages",wide_mesh) and wide.configure_render_streaming(true,384,128,1048576,2,49152),"wide-page source configures independently of canonical regions")
	var wide_ids:=PackedInt64Array();var wide_poses:=PackedFloat32Array()
	var positions:=[-129.0,-127.0,-96.0,-1.0,0.0,64.0,127.0,128.0]
	for index in positions.size():wide_ids.append(index+1);wide_poses.append_array(pose(Vector3(positions[index],1,1)))
	check(wide.upsert_instances(wide_ids,wide_poses),"wide-page fixture crosses positive and negative 32/128 m boundaries")
	var wide_snapshot:PackedByteArray=wide.capture_snapshot()
	var expected_pages:=4
	if OS.get_cmdline_user_args().has("--model-render-page-span=1"):expected_pages=8
	if OS.get_cmdline_user_args().has("--model-render-page-span=2"):expected_pages=6
	var wide_configured:bool=horizon.configure(archive,[wide],{})
	horizon.set_process(false)
	if wide_configured and expected_pages==4:
		horizon.advance(2,4,10000)
		check(spatial_api and not horizon.call("is_region_ready",AABB(Vector3(-128,0,0),Vector3(2,2,2))),"shared wide page waits for every canonical source region in that page")
		while horizon.statistics().records<4 and horizon.statistics().error.is_empty():horizon.advance(4-int(horizon.statistics().records),4,10000)
		check(spatial_api and horizon.call("is_region_ready",AABB(Vector3(-128,0,0),Vector3(2,2,2))) and not horizon.statistics().ready,"negative-coordinate shared page completes without waiting for unrelated positive pages")
	check(wide_configured and await drain(horizon) and horizon.statistics().pages==expected_pages and horizon.represented_ids(wide)==wide_ids,"signed boundary fixture has exact page membership for the selected spatial policy")
	var exact:=true
	for index in positions.size():
		var visual:Dictionary=horizon.visual_record(wide,index+1)
		exact=exact and visual.transform.origin.is_equal_approx(Vector3(positions[index],1,1)) and visual.node.multimesh.instance_count<=256
	check(exact and wide.capture_snapshot()==wide_snapshot,"wider pages preserve exact world poses, page capacity and save bytes")
	check(wide.remove_instances(PackedInt64Array([3])) and await drain(horizon) and horizon.represented_ids(wide)==PackedInt64Array([1,2,4,5,6,7,8]),"removing one wide-page object preserves all cross-region neighbors")
	horizon.clear();wide.free()
	if OS.get_cmdline_user_args().has("--model-individual-draws"):
		var sparse:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(sparse)
		var sparse_mesh:=BoxMesh.new()
		sparse.configure_asset("test/sparse_draws",sparse_mesh);sparse.configure_render_streaming(true,384,128,1048576,2,49152)
		var sparse_ids:=PackedInt64Array();var sparse_poses:=PackedFloat32Array()
		for index in 9:sparse_ids.append(index+1);sparse_poses.append_array(pose(Vector3(index*.2,1,1)))
		sparse.upsert_instances(sparse_ids,sparse_poses)
		check(horizon.configure(archive,[sparse],{}) and await drain(horizon),"hybrid draw fixture publishes all nine exact identities")
		var dense_node:MultiMeshInstance3D=horizon.visual_record(sparse,1).node
		check(dense_node.get_child_count()==0 and dense_node.multimesh.visible_instance_count==-1,"dense draw page retains ordinary MultiMesh")
		sparse.remove_instances(PackedInt64Array([9]));await drain(horizon)
		var sparse_node:MultiMeshInstance3D=horizon.visual_record(sparse,1).node
		var sparse_exact:=sparse_node.multimesh.visible_instance_count==0 and sparse_node.get_child_count()==8
		for index in 8:
			var child:MeshInstance3D=sparse_node.get_child(index)
			sparse_exact=sparse_exact and child.mesh==sparse_mesh and child.global_position.is_equal_approx(Vector3(index*.2,1,1))
		check(sparse_exact,"sparse page renders eight exact meshes with no duplicate MultiMesh draw")
		sparse.set_instance_visual_hidden(1,true)
		check(is_zero_approx((sparse_node.get_child(0) as Node3D).basis.determinant()),"active rig hiding immediately masks the corresponding individual visual")
		sparse.set_instance_visual_hidden(1,false)
		check((sparse_node.get_child(0) as Node3D).basis.is_equal_approx(Basis.IDENTITY),"revealing the rig restores the exact individual visual")
		sparse.upsert_instances(PackedInt64Array([9]),pose(Vector3(2,1,1)));await drain(horizon)
		check(sparse_node.get_child_count()==0 and sparse_node.multimesh.visible_instance_count==-1 and horizon.represented_ids(sparse)==sparse_ids,"growing sparse page restores dense drawing without ghost children or missing identities")
		var unsupported:=BoxMesh.new();var custom:=ShaderMaterial.new();var shader:=Shader.new()
		shader.code="shader_type spatial; void vertex(){ VERTEX.x += float(INSTANCE_ID)*0.00001; }";custom.shader=shader;unsupported.material=custom
		sparse.configure_asset("test/sparse_draws",unsupported);await drain(horizon)
		sparse.remove_instances(PackedInt64Array([9]));await drain(horizon)
		var fallback:MultiMeshInstance3D=horizon.visual_record(sparse,1).node
		check(fallback.get_child_count()==0 and fallback.multimesh.visible_instance_count==-1,"instance-dependent custom shaders retain their original rendering semantics")
		horizon.clear();sparse.free()
	if "--shadow-proof" in OS.get_cmdline_user_args():await shadow_proof(horizon,archive)
	if "--startup-pressure" in OS.get_cmdline_user_args():await startup_pressure(horizon,archive,codec,blocks,path,mesh)
	horizon.free();blocks.free();archive.join_region_reads();archive.release()
	var counter:RefCounted=ClassDB.instantiate("NativeModelRenderPage")
	check(counter.live_pages()==0,"renderer teardown releases all native archived pages")
	FileAccess.open(output.path_join("result.json"),FileAccess.WRITE).store_string(JSON.stringify({"checks":checks,"failures":failures,"archived":archived_stats,"dense":dense},"  "))
	print("MODEL_HORIZON checks=",checks," failures=",failures)
	quit(1 if failures else 0)

func shadow_proof(horizon:Node,archive:RefCounted)->void:
	check(horizon.has_method("set_shadow_batching_enabled"),"optional native shadow path available")
	if not horizon.has_method("set_shadow_batching_enabled"):return
	var source:=ArrayMesh.new()
	var material:=StandardMaterial3D.new()
	for i in 2:
		var arrays:=BoxMesh.new().get_mesh_arrays()
		var vertices:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX]
		for v in vertices.size():vertices[v].x+=i*2.0
		arrays[Mesh.ARRAY_VERTEX]=vertices
		source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays,[],{.01*(i+1):arrays[Mesh.ARRAY_INDEX].slice(0,12)})
		source.surface_set_material(i,material if i==0 else StandardMaterial3D.new())
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(batch)
	check(batch.configure_asset("test/shadow",source) and batch.configure_render_streaming(true,384,128,1048576,2,49152),"two rigid surfaces with independent LOD thresholds")
	var transforms:=pose(Vector3(1,1,1));transforms.append_array(pose(Vector3(6,1,1)))
	batch.set_render_focus(Vector3.ZERO);batch.set_shadow_distance(48)
	check(batch.upsert_instances(PackedInt64Array([1,2]),transforms) and horizon.configure(archive,[batch],{}) and await drain(horizon),"two placements enter one page")
	var saved:PackedByteArray=batch.capture_snapshot()
	var page:MultiMeshInstance3D=horizon.visual_record(batch,1).node
	check(page.cast_shadow==1 and page.get_child_count()==0,"ordinary rendering remains the default")
	check(horizon.set_shadow_batching_enabled(true) and page.cast_shadow==0 and page.get_child_count()==1,"one shadow-only child replaces both caster submissions")
	if page.get_child_count()==1:
		var caster:MultiMeshInstance3D=page.get_child(0)
		var mesh:ArrayMesh=caster.multimesh.mesh
		check(caster.cast_shadow==3 and caster.global_transform==page.global_transform and caster.multimesh.buffer==page.multimesh.buffer and caster.multimesh.custom_aabb==page.multimesh.custom_aabb,"shadow transforms and culling bounds remain identical")
		var data:=RenderingServer.mesh_get_surface(mesh.get_rid(),0)
		var lods:Array=data.get("lods",[])
		check(mesh.get_surface_count()==1 and mesh.surface_get_array_index_len(0)==72 and lods.size()==2 and is_equal_approx(lods[0].edge_length,.01) and is_equal_approx(lods[1].edge_length,.02) and lods[0].index_data.size()==96 and lods[1].index_data.size()==48,"merged indices preserve both independent thresholds and triangle counts")
		var positions:=PackedVector3Array()
		var indices:=PackedInt32Array()
		var first_lod:=PackedInt32Array()
		var second_lod:=PackedInt32Array()
		for i in 2:
			var original:=source.surface_get_arrays(i)
			var base:=positions.size()
			positions.append_array(original[Mesh.ARRAY_VERTEX])
			for j in original[Mesh.ARRAY_INDEX].size():
				var index:int=base+original[Mesh.ARRAY_INDEX][j]
				indices.append(index)
				if i==1 or j<12:first_lod.append(index)
				if j<12:second_lod.append(index)
		var combined:=mesh.surface_get_arrays(0)
		var identical:bool=combined[Mesh.ARRAY_VERTEX]==positions and combined[Mesh.ARRAY_INDEX]==indices and lods.size()==2
		for i in lods.size():
			var expected:=first_lod if i==0 else second_lod
			var bytes:PackedByteArray=lods[i].index_data
			identical=identical and bytes.size()==expected.size()*2
			for j in expected.size():identical=identical and expected[j]==bytes.decode_u16(j*2)
		check(identical,"all positions and indices including winding match at every tier")
		check(page.multimesh.mesh==source and batch.capture_snapshot()==saved and horizon.statistics().charged_bytes<=horizon.statistics().byte_limit,"color, ownership, snapshot and budget preserved")
		batch.set_instance_visual_hidden(1,true)
		check(page.cast_shadow==1 and page.get_child_count()==0 and is_zero_approx(page.multimesh.get_instance_transform(0).basis.determinant()),"opening a door restores the masked canonical caster immediately")
		batch.set_instance_visual_hidden(1,false);await drain(horizon)
		check(page.get_child_count()==1 and page.get_child(0).multimesh.buffer==page.multimesh.buffer,"settled door reuses one caster")
		batch.set_render_focus(Vector3(1000,0,0));horizon.advance()
		check(page.cast_shadow==0 and page.get_child_count()==0,"leaving shadow range retires the caster")
		batch.set_render_focus(Vector3.ZERO);horizon.advance()
		check(page.cast_shadow==0 and page.get_child_count()==1,"returning restores both shadows")
		check(batch.remove_instances(PackedInt64Array([1])) and await drain(horizon) and page.get_child_count()==1 and page.get_child(0).multimesh.instance_count==1 and page.get_child(0).multimesh.buffer==page.multimesh.buffer,"removal compacts shadow and visible transforms together")
		material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA;horizon.advance()
		check(page.cast_shadow==1 and page.get_child_count()==0,"a transparent material edit immediately restores ordinary rendering")
		check(horizon.set_shadow_batching_enabled(false) and horizon.set_shadow_batching_enabled(true) and page.cast_shadow==1 and page.get_child_count()==0,"a mixed transparent mesh cannot batch")
		material.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
		material.cull_mode=BaseMaterial3D.CULL_DISABLED
		horizon.set_shadow_batching_enabled(false);horizon.set_shadow_batching_enabled(true)
		check(page.get_child_count()==0 and page.cast_shadow==1,"mixed culling retains the original mesh")
		horizon.set_shadow_batching_enabled(false)
		source.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,BoxMesh.new().get_mesh_arrays())
		source.surface_set_material(2,StandardMaterial3D.new())
		horizon.set_shadow_batching_enabled(true)
		var grouped:ArrayMesh=page.get_child(0).multimesh.mesh if page.get_child_count() else null
		check(grouped!=null and grouped.get_surface_count()==2 and grouped.surface_get_material(0).cull_mode==BaseMaterial3D.CULL_BACK and grouped.surface_get_material(1).cull_mode==BaseMaterial3D.CULL_DISABLED,"three surfaces group into two distinct culling policies")
	check(horizon.set_shadow_batching_enabled(false) and page.cast_shadow==1 and page.get_child_count()==0,"disabling restores the original caster")
	horizon.clear();batch.free()

func startup_pressure(horizon:Node,archive:RefCounted,codec:RefCounted,blocks:Node3D,path:String,mesh:Mesh)->void:
	archive.join_region_reads()
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(batch)
	check(batch.configure_asset(ASSET,mesh) and batch.configure_render_streaming(true,16,128,1048576,2,49152),"startup pressure uses ordinary native model ownership")
	var ids:=PackedInt64Array();var values:=PackedFloat32Array()
	for index in 100000:
		ids.append(index+1);values.append_array(pose(Vector3((index%16)*64+1,1,1+(index/16)*.001)))
	check(batch.upsert_instances(ids,values) and archive.publish(path,archive.encode({"terrain":PackedByteArray([1]),"structures":codec.encode(blocks.capture_snapshot(),{ASSET:batch.capture_snapshot()})}))==OK,"100000 archived records span sixteen regions")
	var packets:Array[PackedByteArray]=[]
	for index in 16:packets.append(batch.capture_region(Vector3i(index*2,0,0)))
	var unloaded:=true
	for packet:PackedByteArray in packets:unloaded=batch.unload_region(packet) and unloaded
	var pin:PackedByteArray=archive.published_model_index(ASSET).checkpoint
	check(unloaded and archive.start_region_reads(8,64*1024*1024) and horizon.configure(archive,[batch],{ASSET:pin},64*1024*1024),"bounded pressure fixture binds its archived records")
	horizon.set_process(false);horizon.set_preparing(true)
	var reads_before:int=horizon.statistics().reads
	check(await drain(horizon,8192,16) and horizon.represented_ids(batch)==ids and horizon.statistics().reads-reads_before==16,"startup reads fitting world visuals once within the original memory reservation")
	check(horizon.statistics().charged_bytes<=64*1024*1024 and horizon.statistics().rendered==100000 and batch.stats().instances==0,"startup pressure preserves the memory bound and avoids gameplay hydration")
	horizon.clear()
	check(horizon.configure(archive,[batch],{ASSET:pin}),"startup cancellation rebinds the same exact archive")
	horizon.set_process(false);horizon.set_preparing(true);horizon.advance(1,1,10000)
	var in_flight:int=horizon.statistics().read_slots
	horizon.set_preparing(false);horizon.advance(1,1,10000)
	check(horizon.statistics().read_slots<=maxi(2,in_flight),"returning to gameplay does not expand the admitted read window")
	horizon.clear()
	for frame in 8:await process_frame
	check(archive.region_read_stats().outstanding==0 and archive.region_read_stats().retained_checkpoint_keys==0,"cancelling startup releases every read and checkpoint lease")
	batch.free()
