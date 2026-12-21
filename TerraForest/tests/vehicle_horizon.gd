# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
var drain_records:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func drain(view:Node3D)->bool:
	drain_records=0
	for tick in 10000:
		view.advance(128,3)
		var result:Dictionary=view.statistics()
		drain_records+=result.last_records
		if result.ready:return true
	return false
func check_arrivals(view:Node3D, fleet:RefCounted)->void:
	var ids:=PackedInt64Array()
	for i in 6:
		ids.append(fleet.spawn(Transform3D(Basis.IDENTITY, Vector3(8+i*12,20,8))))
	var restored:PackedByteArray=fleet.capture_storage_snapshot()
	check(fleet.restore_storage_snapshot(restored), "restore before the pending scan")
	view.advance(1,3)
	var arrival:int=fleet.spawn(Transform3D(Basis.IDENTITY, Vector3(600,20,700)))
	var moved:=Transform3D(Basis.IDENTITY, Vector3(610,20,711))
	check(fleet.set_pose(arrival,moved) and fleet.remove(ids[-1]), "new pose and removed end of restored range")
	ids.resize(5)
	ids.append(arrival)
	view.advance(2,3)
	check(view.represented_ids()==PackedInt64Array([ids[0],arrival]), "live changes keep priority over restored records")
	check(view.set_excluded(PackedInt64Array([ids[3]])) and drain(view) and drain_records==4, "scan stops before the new arrival even when the last restored identity was removed")
	check(not view.represented_ids().has(ids[3]) and view.set_excluded(PackedInt64Array()) and view.represented_ids()==ids, "near handoff during the initial scan has one owner")
	check(fleet.remove(arrival) and drain(view) and view.represented_ids()==ids.slice(0,5), "new arrivals stay editable after admission")
	check(fleet.restore_storage_snapshot(PackedByteArray()), "clear the overlapping arrival fixture")

func run()->void:
	if DisplayServer.get_name()=="headless":
		push_error("Vehicle buffers require an isolated render")
		quit(2)
		return
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	var fleet:RefCounted=ClassDB.instantiate("NativeVehicleFleet")
	var view:Node3D=ClassDB.instantiate("NativeVehicleHorizon");root.add_child(view)
	var mesh:=BoxMesh.new();var material:=StandardMaterial3D.new();material.albedo_color=Color.BLUE
	var local:=Transform3D(Basis.from_euler(Vector3(.1,.2,.3)).scaled(Vector3(2,3,4)),Vector3(1,2,3))
	check(not view.configure(fleet,[{}],"terraforest.ranger.v1"),"invalid prototype rejects atomically")
	check(view.configure(fleet,[{"mesh":mesh,"material":material,"transform":local}],"terraforest.ranger.v1"),"world renderer configures shared exact prototype")
	check_arrivals(view,fleet)
	var identities:=PackedInt64Array()
	for index in 4096:
		identities.append(fleet.spawn(Transform3D(Basis.from_euler(Vector3(0,index*.1,0)),Vector3(8+(index%64)*30,20,(index/64)*30+8))))
	check(fleet.first_of_kind("terraforest.ranger.v1")==identities[0] and fleet.first_of_kind("absent")==0,"kind index locates never-near saved vehicles")
	view.advance(128,3)
	check(view.statistics().last_records<=128 and view.statistics().last_uploads<=3 and not view.statistics().ready,"initial world publication is bounded")
	var initial:int=view.statistics().last_records
	check(drain(view) and view.represented_ids()==identities,"all 4096 records represented without a distance query")
	check(initial+drain_records==identities.size(),"each spawned vehicle admitted once")
	var stats:Dictionary=view.statistics()
	check(stats.pages<=96 and stats.instance_capacity_bytes<=96*128*48,"spatial pages stay compact and bounded")
	var first:MultiMeshInstance3D=view.get_child(0)
	var rendered:Transform3D=first.multimesh.get_instance_transform(0)
	check(rendered.is_equal_approx(fleet.get_record(identities[0]).pose*local) and first.material_override==material,"source transforms and material remain exact")
	check(first.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,"distant batches do not extend physics or shadow work")
	var before:int=stats.upload_bytes;view.advance()
	check(view.statistics().upload_bytes==before and view.statistics().last_records==0,"idle view has no fleet scan or transform upload")
	fleet.set_module_state(identities[0],PackedByteArray([1,2,3]));view.advance()
	check(view.statistics().upload_bytes==before,"opaque vehicle state does not rebuild unchanged render poses")
	check(not view.set_excluded(PackedInt64Array([-1])) and view.represented_ids()==identities,"invalid handoff rejects without changing representation")
	check(view.set_excluded(PackedInt64Array([identities[0],identities[1000]])) and not view.represented_ids().has(identities[0]) and view.statistics().rendered==4094,"near/full-body handoff removes duplicate far geometry immediately")
	check(view.set_excluded(PackedInt64Array()) and view.represented_ids()==identities,"near retirement restores far representation in the same handoff")
	for index in 512:fleet.remove(identities[index])
	for index in range(512,1024):fleet.set_pose(identities[index],Transform3D(Basis.IDENTITY,Vector3(1800+index%64,100,1800)))
	view.advance(1,3)
	check(view.statistics().last_records==1,"queued deletion cannot dereference removed authoritative records")
	var continuous:=true
	for tick in 10000:
		view.advance(128,3)
		var visible:PackedInt64Array=view.represented_ids()
		for index in range(1,visible.size()):continuous=continuous and visible[index]!=visible[index-1]
		for identity:int in identities.slice(512):continuous=continuous and visible.has(identity)
		continuous=continuous and view.statistics().last_uploads<=3
		if view.statistics().ready:break
	check(continuous and view.statistics().ready and view.represented_ids()==identities.slice(512),"bounded cross-cell transactions never lose or duplicate unchanged vehicles")
	check(view.statistics().pages<=92,"moving records compact donor pages rather than accumulating holes")
	var snapshot:PackedByteArray=fleet.capture_storage_snapshot()
	var unknown:int=fleet.spawn_module(Transform3D(Basis.IDENTITY,Vector3(1500,20,1500)),"test.other")
	check(drain(view) and not view.represented_ids().has(unknown),"other vehicle kinds never receive substitute visuals")
	check(fleet.restore_storage_snapshot(snapshot) and view.statistics().rendered==0 and drain(view) and view.represented_ids()==identities.slice(512),"snapshot restoration rebuilds derived coverage and kind index")
	var restored:int=fleet.first_of_kind("terraforest.ranger.v1")
	check(restored==identities[512] and fleet.first_of_kind("test.other")==0,"kind index resets atomically with canonical snapshot")
	check(fleet.restore_storage_snapshot(PackedByteArray()),"capacity fixture starts from an empty canonical fleet")
	var cell_counts:Dictionary={}
	for index in 65536:
		var at:=Vector3(8+index%64*30,20+index/4096*3,8+(index/64)%64*30)
		fleet.spawn(Transform3D(Basis.IDENTITY,at))
		var cell:=Vector2i(floori(at.x/256),floori(at.z/256));cell_counts[cell]=int(cell_counts.get(cell,0))+1
	var expected_pages:=0
	for count:int in cell_counts.values():expected_pages+=ceili(count/128.0)
	var maximum_us:=0;var pressure_ready:=false;var visits:=0
	for tick in 4096:
		view.advance(128,3)
		var pressure:Dictionary=view.statistics();maximum_us=maxi(maximum_us,pressure.last_us)
		visits+=pressure.last_records
		if pressure.ready:pressure_ready=true;break
	check(visits==65536,"full fleet admission does not rescan live arrivals")
	check(pressure_ready and view.statistics().rendered==65536,"entire supported fleet capacity has distant representation")
	check(view.statistics().pages==expected_pages and view.statistics().instance_capacity_bytes==expected_pages*128*48,"capacity pressure retains exactly packed spatial pages without per-vehicle nodes")
	print("HORIZON_PRESSURE ",JSON.stringify({"max_step_us":maximum_us,"state":view.statistics()}))
	view.free()
	check(fleet.get_signal_connection_list("presentation_changed").is_empty() and fleet.get_signal_connection_list("presentation_reset").is_empty(),"renderer teardown releases fleet observers")
	await check_parked_roles()
	var folder:="res://reports"
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):folder=argument.trim_prefix("--check-evidence-dir=")
		if argument.begins_with("--view-output="):folder=argument.trim_prefix("--view-output=")
	DirAccess.make_dir_recursive_absolute(folder)
	var report:=FileAccess.open(folder.path_join("vehicle_horizon.json"),FileAccess.WRITE)
	report.store_string(JSON.stringify({"checks":checks,"failures":failures,"maximum_native_step_us":maximum_us,"scope":"Rendered buffer API and native ownership/pressure tests; box stress and concurrent Ranger host/scene checks, excluding full-fleet GPU endurance."},"  "));report.close()
	print("VEHICLE_HORIZON checks=",checks," failures=",failures)
	quit(1 if failures else 0)

class TestTerrain extends Node:
	func is_collision_region_ready(_box: AABB) -> bool:
		return true

func build_pool(parent: Node3D, centre: Vector3, collision_only: bool) -> Node:
	var session := preload("res://addons/tf_vehicles/vehicle_world.gd").new()
	parent.add_child(session)
	var terrain := TestTerrain.new()
	parent.add_child(terrain)
	var queries := preload("res://addons/world_runtime/vehicle_world_queries.gd").new(terrain)
	var packages: RefCounted = session.packs.registry
	packages.role = "server"
	session.packs.collision_only = collision_only
	for addon in ["tf_runtime", "tf_vehicles", "tf_ranger"]:
		check(packages.stage("res://addons/"+addon+"/module.json",true).ok,"stage "+addon)
	check(packages.activate("terraforest.vehicles").ok and session.initialize_native(),"activate the real Ranger provider")
	session.request_scene()
	check(session.configure_pool(parent,queries,parent) and session.packs.take(session.Packs.DEFAULT)!=null,"shared parked vehicle pool")
	for offset in [0, 9, 400]:
		check(session.fleet.spawn(Transform3D(Basis.IDENTITY,centre+Vector3.RIGHT*offset))>0,"parked record")
	var pool: RefCounted = session.activation
	check(not pool.prepare_from_saved() and pool.prepare_from_saved() and pool.parked_view!=null,"staged Ranger preparation")
	pool.refresh_parked(centre)
	return session

func check_parked_roles() -> void:
	const Prototype = preload("res://addons/tf_ranger/parked_prototype_cache.gd")
	var sample: Node3D = ClassDB.instantiate("NativeParkedVehicleRenderer")
	var fleet: RefCounted = ClassDB.instantiate("NativeVehicleFleet")
	var shape := BoxShape3D.new()
	var kind := "terraforest.ranger.v1"
	check(not sample.configure_collision_only(fleet,0,kind,shape,Transform3D.IDENTITY)
			and not sample.configure_collision_only(fleet,257,kind,shape,Transform3D.IDENTITY)
			and not sample.configure_collision_only(fleet,1,kind,null,Transform3D.IDENTITY),"invalid capacity or missing shape leaves the pool unconfigured")
	check(sample.configure_collision_only(fleet,1,kind,shape,Transform3D.IDENTITY)
			and not sample.configure_collision_only(fleet,1,kind,shape,Transform3D.IDENTITY),"only one physical owner can be attached")
	sample.free()
	var parent := Node3D.new()
	root.add_child(parent)
	var origin := Vector3(770,80,900)
	var host := build_pool(parent,origin,true)
	check(not Prototype.checked and Prototype.worker==null,"camera-free preparation never requests the visual bake")
	var scene := build_pool(parent,origin+Vector3.FORWARD*200,false)
	var parked: RefCounted = host.activation
	var visible: RefCounted = scene.activation
	var proxy: Node3D = parked.parked_view
	var parts := [{"mesh": BoxMesh.new(),"transform": Transform3D.IDENTITY}]
	check(host.fleet.get_signal_connection_list("presentation_changed").is_empty() and host.fleet.get_signal_connection_list("presentation_reset").is_empty(),"no authority subscriptions to far updates")
	check(not proxy.enable_horizon(parts) and proxy.get_child_count()==0 and proxy.horizon_statistics().is_empty(),"a collision-only owner cannot subscribe to distant visual changes")
	check(Prototype.checked and visible.parked_view.get_child_count()>0,"a simultaneous scene retains the Ranger visuals")
	check(proxy.definition_identity().size()==32 and proxy.definition_identity()==visible.parked_view.definition_identity(),"the physical definition agrees in both roles")
	var ids := PackedInt64Array([1,2])
	check(parked.parked_status.ids==ids and visible.parked_status.ids==ids,"nearby identity and order agree across roles")
	check(parked.parked_status.rendered==0 and parked.parked_status.upload_bytes==0 and visible.parked_status.rendered==2,"only the scene submits transforms")
	var saved: PackedByteArray = host.capture_snapshot()
	var ray := PhysicsRayQueryParameters3D.create(origin+Vector3.UP*5,origin-Vector3.UP*5,4)
	var space := parent.get_world_3d().direct_space_state
	await physics_frame
	await physics_frame
	var hit := space.intersect_ray(ray)
	check(not hit.is_empty() and host.hit_identity(hit.collider,hit.rid)==1,"camera-free parking preserves the hittable chassis")
	check(not proxy.refresh(origin,128,PackedInt64Array(),1).complete,"overflow refuses an incomplete selection")
	await physics_frame
	await physics_frame
	check(space.intersect_ray(ray).is_empty(),"incomplete refresh removes stale collision")
	parked.refresh_parked(origin)
	check(parked.admit(1,true),"activate the same vehicle")
	parked.refresh_parked(origin)
	check(parked.parked_status.ids==PackedInt64Array([2]) and parked.retire(1),"active chassis excluded until release")
	parked.refresh_parked(origin)
	check(parked.parked_status.ids==ids and host.capture_snapshot()==saved,"release preserves parking and checkpoint")
	await physics_frame
	await physics_frame
	hit = space.intersect_ray(ray)
	check(not hit.is_empty() and hit.collider==proxy and host.hit_identity(hit.collider,hit.rid)==1,"the original parked owner is hittable again")
	check(host.restore_snapshot(PackedByteArray()),"clear host fleet")
	parked.refresh_parked(origin)
	await physics_frame
	await physics_frame
	check(space.intersect_ray(ray).is_empty() and parked.parked_status.ids.is_empty(),"old host chassis retired")
	await process_frame
	await process_frame
	check(visible.parked_status.ids==ids and visible.coverage_status().ready and visible.coverage_status().rendered==1,"the scene keeps both nearby cars and the distant car")
	for service: Node in [host,scene]:
		var packages: RefCounted = service.packs.registry
		service.free()
		packages.close()
	parent.free()
