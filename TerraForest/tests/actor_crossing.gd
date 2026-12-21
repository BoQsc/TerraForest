# SPDX-License-Identifier: 0BSD
extends SceneTree
const Extension=preload("res://addons/world_runtime/world_runtime.gdextension")
var failures:=0
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
# Avoidance reads neighboring velocities during each update. A new enrollment
# of the same population must consume the same answers on the same turns.
func crowd_path() -> PackedVector3Array:
 var scene:=Node3D.new()
 root.add_child(scene)
 var ground:=StaticBody3D.new()
 ground.position.y=-0.5
 var shape:=BoxShape3D.new()
 shape.size=Vector3(40,1,40)
 var collider:=CollisionShape3D.new()
 collider.shape=shape
 ground.add_child(collider)
 scene.add_child(ground)
 var store:RefCounted=ClassDB.instantiate("NativeEntityStore")
 var pool:Node3D=ClassDB.instantiate("NativeEntityActivation")
 scene.add_child(pool)
 var trace:=PackedVector3Array()
 if not store.configure(16) or not pool.configure(store,16):
  scene.free()
  return trace
 var handles:=PackedInt64Array()
 for i in 16:
  handles.append(store.spawn(Vector3(-5,0.93,(i-7.5)*1.5),Vector3.ZERO))
 var active:Dictionary=pool.select(Vector3.ZERO,30,16)
 check(active.active==16,"all sixteen neighbors enter the same world")
 var goals:=PackedVector3Array()
 var ready:=PackedByteArray()
 for handle in pool.active_handles():
  goals.append(store.get_position(handle)+Vector3.RIGHT*22)
  ready.append(1)
 await physics_frame
 await process_frame
 var moved:=true
 for turn in 144:
  await physics_frame
  moved=moved and pool.tick(goals,1.0/60,ready)
  for handle in handles:
   trace.append(store.get_position(handle))
 for handle in handles:
  moved=moved and store.get_position(handle).x>0.0
 check(moved,"each neighboring actor travels at least five metres")
 scene.free()
 await physics_frame
 await process_frame
 return trace
func _initialize()->void:run.call_deferred()
func run()->void:
 var scene:=Node3D.new();root.add_child(scene)
 var floor_body:=StaticBody3D.new();var collision:=CollisionShape3D.new()
 var shape:=BoxShape3D.new();shape.size=Vector3(20,1,20);collision.shape=shape
 floor_body.position.y=-0.5;floor_body.add_child(collision);scene.add_child(floor_body)
 var store=ClassDB.instantiate("NativeEntityStore");store.configure(100)
 var offset:=0.0 if "--head-on" in OS.get_cmdline_user_args() else 0.1
 var stationary:bool="--stationary" in OS.get_cmdline_user_args()
 var handles:=PackedInt64Array([store.spawn(Vector3(-3,0.93,0),Vector3.ZERO),store.spawn(Vector3(3,0.93,offset),Vector3.ZERO)])
 var pool=ClassDB.instantiate("NativeEntityActivation");scene.add_child(pool)
 check(pool.configure(store,2),"two-body pool configures")
 pool.select(Vector3(0,1,0),10,100)
 var goals:=PackedVector3Array()
 for handle in pool.active_handles():goals.append(Vector3(-3 if stationary else 3,0.93,0) if handle==handles[0] else Vector3(-5 if stationary else -3,0.93,offset))
 var minimum:=INF
 var drift:=0.0
 for frame in 480:
  await physics_frame
  pool.tick(goals,1.0/60,PackedByteArray([1,1]))
  minimum=minf(minimum,store.get_position(handles[0]).distance_to(store.get_position(handles[1])))
  if stationary:
   var position:Vector3=store.get_position(handles[0])
   drift=maxf(drift,Vector2(position.x+3,position.z).length())
 check(minimum>=0.69,"opposing routes retain capsule separation: %.3f m"%minimum)
 check(store.get_position(handles[0]).distance_to(Vector3(-3 if stationary else 3,0.93,0))<0.3 and store.get_position(handles[1]).distance_to(Vector3(-5 if stationary else -3,0.93,offset))<0.3,"both actors reach their destinations")
 if stationary:check(drift<0.001,"stationary actor holds its order throughout: %.4f m drift"%drift)
 scene.free();await process_frame
 var first:=await crowd_path()
 var second:=await crowd_path()
 check(first.size()==16*144 and first==second,"rebuilding the same crowd reproduces every position on every turn")
 var output:="res://reports"
 for argument in OS.get_cmdline_user_args():
  if argument.begins_with("--check-evidence-dir="):
   output=argument.trim_prefix("--check-evidence-dir=")
 DirAccess.make_dir_recursive_absolute(output)
 var report:=FileAccess.open(output.path_join("actor_crossing.json"),FileAccess.WRITE)
 if report==null:
  check(false,"crossing evidence can be written")
 else:
  report.store_string(JSON.stringify({"failures":failures,"minimum_separation":minimum,"offset":offset,"crowd_samples":first.size(),"repeated":first==second}))
  report.close()
 print("ACTOR_CROSSING failures=",failures);quit(1 if failures else 0)
