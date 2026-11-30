# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Vehicles=preload("res://addons/tf_vehicles/vehicle_world.gd")
class HostQueries extends "res://addons/tf_runtime/api/world_queries.gd":
	func collision_ready(bounds:AABB)->bool:return valid_bounds(bounds)
	func _collision(bounds:Array[AABB])->PackedByteArray:
		var values:=PackedByteArray();values.resize(bounds.size());values.fill(1);return values
const BOAT:="example.boats.rowboat.v1"
var failures:=0
var checks:=0
func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func saved(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([72,79,83,84]);return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func setup(disabled:PackedStringArray=PackedStringArray())->Dictionary:
	var context:=Context.new("server");var owner:=Node3D.new();root.add_child(owner)
	var queries:=HostQueries.new();context.queries=queries
	var vehicles:=Vehicles.new();owner.add_child(vehicles);vehicles.packs.registry=context.packages
	var discovered:Dictionary=context.packages.start_project(disabled);vehicles.request_scene(BOAT)
	var ok:bool=discovered.ok and vehicles.configure_pool(owner,queries)
	ok=context.saves.register_components([{"name":"vehicles","capture":vehicles.capture_snapshot,"restore":vehicles.restore_snapshot,"validator":vehicles.fleet,"empty":PackedByteArray()}]) and ok
	return {"context":context,"owner":owner,"vehicles":vehicles,"ok":ok}
func close_host(host:Dictionary)->void:host.context.close();host.owner.free()
func run()->void:
	check(not DirAccess.dir_exists_absolute("res://addons/tf_ranger") and not DirAccess.dir_exists_absolute("res://addons/player_runtime") and not FileAccess.file_exists("res://demo/world.gd"),"second Godot project contains no Ranger, player or game world source")
	var first:=setup();check(first.ok and first.context.packages.is_active("example.boat_fishing"),"same four-package dependency closure discovers and activates in the independent server host")
	check(first.context.saves.begin_restore({},1) and first.context.saves.advance_restore(0),"independent host admits the same generic native save boundary")
	var id:int=first.vehicles.fleet.spawn_module(Transform3D(Basis.IDENTITY,Vector3(4,4,4)),BOAT)
	first.vehicles.request_scene(BOAT);first.vehicles.packs.take(BOAT)
	check(id>0 and first.vehicles.activation.admit(id,true),"independent host creates the actual boat through shared native fleet and pool")
	if not first.vehicles.activation.residents.has(id):close_host(first);quit(1);return
	var body:RigidBody3D=first.vehicles.activation.residents[id]
	check(body.mass==180 and body.get_script().resource_path=="res://addons/addon_boats/boat_body.gd" and first.owner.find_children("*","Camera3D",true,false).is_empty(),"actual package scene and authored data work without a local player or camera")
	var fishing:RefCounted=first.context.packages.entries("boat.fishing")[0].value
	check(fishing.select_boat(id),"dependent addon retains the actual native boat identity")
	body.boat_name="Second host";body.set_paint(Color(.2,.6,.8,1));first.vehicles.activation.sync_records()
	var record:Dictionary=first.vehicles.fleet.get_record(id);var state:=saved(first.context);var weak:WeakRef=weakref(body)
	check(first.context.packages.disable("example.boats").ok and not first.context.packages.is_active("example.boat_fishing") and weak.get_ref()==null and saved(first.context)==state,"independent live disable cascades native body retirement and preserves exact saved state")
	close_host(first)
	var second:=setup(PackedStringArray(["example.boats"]));var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(state)
	check(second.ok and decoded.ok and second.context.saves.begin_restore(decoded.sections,2) and second.context.saves.advance_restore(0) and saved(second.context)==state,"fresh independent host retains unavailable boat and dependent state byte-exactly")
	check(second.context.packages.activate("example.boat_fishing").ok,"ordinary dependency activation reinstalls the same packages in the second host")
	second.vehicles.request_scene(BOAT);second.vehicles.packs.take(BOAT)
	check(second.vehicles.fleet.get_record(id)==record and second.vehicles.activation.admit(id,true),"independent reactivation restores native identity pose and module payload before creating a body")
	var restored:RigidBody3D=second.vehicles.activation.residents[id]
	check(restored.boat_name=="Second host" and restored.paint==Color(.2,.6,.8,1) and second.context.packages.entries("boat.fishing")[0].value.selected_boat==id,"independent addon consumer restores authored appearance and dependent references")
	close_host(second);await process_frame;await process_frame
	print("MINIMAL_ADDON_HOST checks=",checks," failures=",failures);quit(int(failures>0))
