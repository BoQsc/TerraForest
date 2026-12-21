# SPDX-License-Identifier: 0BSD
extends SceneTree
const Extension=preload("res://addons/world_runtime/world_runtime.gdextension")
var failures:=0
func check(ok: bool,label: String) -> void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize() -> void:run.call_deferred()
func run() -> void:
	var store: RefCounted=ClassDB.instantiate("NativeEntityStore");store.configure(100020)
	store.spawn_grid(100000,Vector3(10000,0,10000),2,Vector3.ZERO)
	var local:=PackedInt64Array()
	for i in 6:local.append(store.spawn(Vector3(i*2,2,0),Vector3.ZERO))
	var pool: Node3D=ClassDB.instantiate("NativeEntityActivation");root.add_child(pool)
	check(not pool.configure(store,65) and pool.configure(store,3) and not pool.configure(store,3),"pool capacity bounded and immutable")
	var nodes:=PackedInt64Array()
	var capsule:=RID()
	var exact:=true
	for body in pool.get_children():
		nodes.append(body.get_instance_id())
		var rid:RID=body.get_rid()
		var owner:int=body.shape_find_owner(0)
		var shape:CapsuleShape3D=body.shape_owner_get_shape(owner,0)
		if not capsule.is_valid():capsule=shape.get_rid()
		exact=exact and body.shape_owner_get_owner(owner)==body and shape.get_rid()==capsule
		exact=exact and is_equal_approx(shape.radius,.35) and is_equal_approx(shape.height,1.8)
		exact=exact and PhysicsServer3D.body_get_shape_count(rid)==1 and PhysicsServer3D.body_get_shape(rid,0)==capsule
		exact=exact and PhysicsServer3D.body_get_shape_transform(rid,0)==Transform3D.IDENTITY
	check(exact,"each actor directly owns one upright instance of the pool capsule")
	var selected: Dictionary=pool.select(Vector3.ZERO,16,4096)
	check(selected.active==3 and selected.selection_complete and not selected.complete,"nearest three activate with explicit population truncation")
	check(pool.active_handles()==local.slice(0,3),"nearest identities selected deterministically")
	var targets:=PackedVector3Array([Vector3(10,2,0),Vector3(12,2,0),Vector3(14,2,0)])
	var snapshot: PackedByteArray=store.capture_storage_snapshot()
	var held: Dictionary=pool.settle(1.0/60,func(_bounds: AABB):return false)
	check(held.ok and held.visited==3 and held.held==3 and store.capture_storage_snapshot()==snapshot,"native readiness callback holds every unready actor")
	check(not pool.settle(1.0/60,Callable()).ok,"invalid readiness callback rejects simulation")
	check(pool.tick(targets,1.0/60,PackedByteArray([0,0,0])) and store.capture_storage_snapshot()==snapshot,"unready active entities remain unchanged")
	check(not pool.tick(targets,1.0/60,PackedByteArray([1,1])) and store.capture_storage_snapshot()==snapshot,"mismatched readiness rejects before mutation")
	var invalid:=targets.duplicate();invalid[2]=Vector3(NAN,0,0)
	check(not pool.tick(invalid,1.0/60,PackedByteArray([1,1,1])) and store.capture_storage_snapshot()==snapshot,"invalid last target rejects whole batch")
	check(pool.tick(targets,1.0/60,PackedByteArray([1,1,1])) and store.capture_storage_snapshot()==snapshot,"newly bound proxies wait for physics synchronization before movement")
	await physics_frame
	check(pool.tick(targets,1.0/60,PackedByteArray([1,1,1])),"native batch submits avoidance intent")
	# NavigationServer returns safe velocity on a subsequent physics update.
	for frame in 4:
		await physics_frame
		pool.tick(targets,1.0/60,PackedByteArray([1,1,1]))
	check(store.get_position(local[0]).x>0,"native batch advances after bounded avoidance warm-up")
	pool.select(Vector3(10,2,0),3,4096)
	check(pool.active_handles().has(local[5]) and not pool.active_handles().has(local[0]),"focus change retires distant actor and activates nearer identity")
	pool.select(Vector3(5000,0,0),16,4096)
	var disabled:=true
	for child in pool.get_children():disabled=disabled and child.collision_layer==0 and child.collision_mask==0
	check(pool.active_handles().is_empty() and disabled,"empty interest region disables every collision proxy")
	selected=pool.select(Vector3.ZERO,16,1)
	check(not selected.selection_complete and pool.active_handles().is_empty(),"exhausted candidate budget cannot activate uncertified nearest subset")
	pool.select(Vector3.ZERO,16,4096)
	store.restore_storage_snapshot(snapshot)
	check(not pool.tick(targets,1.0/60,PackedByteArray([1,1,1])),"restore invalidates old active handles")
	pool.select(Vector3.ZERO,16,4096)
	check(pool.active_handles().size()==3 and pool.active_handles()[0]!=local[0],"selection rebinds restored identities using fresh handles")
	var after:=PackedInt64Array()
	for child in pool.get_children():after.append(child.get_instance_id())
	check(after==nodes and pool.get_child_count()==3,"travel saturation and restore reuse fixed body allocation")
	pool.free();await process_frame
	var small: RefCounted=ClassDB.instantiate("NativeEntityStore");small.configure(2)
	var incumbent: int=small.spawn(Vector3(3,0,0),Vector3.ZERO)
	var challenger: int=small.spawn(Vector3(3.1,0,0),Vector3.ZERO)
	var retained: Node3D=ClassDB.instantiate("NativeEntityActivation");root.add_child(retained);retained.configure(small,1)
	retained.select(Vector3.ZERO,10,16);small.set_position(challenger,Vector3(2.9,0,0))
	retained.select(Vector3.ZERO,10,16)
	check(retained.active_handles()==PackedInt64Array([incumbent]),"small distance crossing retains incumbent")
	small.set_position(challenger,Vector3(0.5,0,0));retained.select(Vector3.ZERO,10,16)
	check(retained.active_handles()==PackedInt64Array([challenger]),"challenger more than2m closer replaces incumbent")
	small.set_position(challenger,Vector3(11,0,0));retained.select(Vector3.ZERO,10,16)
	check(retained.active_handles()==PackedInt64Array([incumbent]),"retention never keeps actors outside radius")
	retained.free();await process_frame
	var output:="res://reports/entity_activation.json"
	for argument in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):output=argument.trim_prefix("--check-evidence-dir=").path_join("result.json")
	DirAccess.make_dir_recursive_absolute(output.get_base_dir())
	print("ENTITY_ACTIVATION failures=",failures)
	var file:=FileAccess.open(output,FileAccess.WRITE);file.store_string(JSON.stringify({"failures":failures}));file.close();quit(1 if failures else 0)
