# SPDX-License-Identifier: 0BSD
extends SceneTree
const Preparation=preload("res://addons/vegetation/startup_preparation.gd")
var checks:=0
var failures:=0
class Controlled:
	extends "res://addons/vegetation/startup_preparation.gd"
	var entered:=Semaphore.new()
	var release:=Semaphore.new()
	var succeeds:=true
	func _build()->Dictionary:
		entered.post();release.wait()
		return {"ok":succeeds,"finished_us":Time.get_ticks_usec()}
	func _publish()->bool:return true

func check(value:bool,label:String)->void:
	checks+=1
	if not value:failures+=1
	print("PASS " if value else "FAIL ",label)

func _initialize()->void:run.call_deferred()
func run()->void:
	var job:=Controlled.new()
	check(job.begin(),"one independent worker starts")
	job.entered.wait()
	check(job.busy() and not job.begin(),"owner can continue while preparation runs; duplicate start is refused")
	job.release.post()
	while job.busy():await process_frame
	job.request()
	check(job.take()!=null and job.stats.ready_before_needed,"completed private data is published only on consumption")
	check(job.worker==null and job.assets==null and job.take()==null,"consumption joins worker and transfers ownership exactly once")
	job.free()
	job=Controlled.new();job.succeeds=false
	check(job.begin(),"failure fixture starts")
	job.entered.wait();job.release.post()
	while job.busy():await process_frame
	check(job.take()==null and not job.stats.ok and job.worker==null,"failed preparation never publishes an asset")
	job.free()
	job=Controlled.new();job.begin();job.entered.wait();job.release.post();job.cancel()
	check(job.worker==null and job.assets==null and job.take()==null and not job.begin(),"cancellation joins submitted work and prevents later publication or restart")
	job.free()
	var real:=Preparation.new()
	check(real.begin(),"real forest assets start on private worker")
	while real.busy():await process_frame
	real.request()
	var assets:RefCounted=real.take()
	var reference:=Preparation.Assets.new()
	check(assets!=null and reference.build(),"threaded and original forest builds complete")
	if assets!=null:
		check(var_to_bytes(assets.source.arrays)==var_to_bytes(reference.source.arrays),"all source vertex/index data is unchanged")
		check(assets.meshes.size()==5 and assets.materials.size()==7 and assets.material_payload()==reference.material_payload(),"all mesh/material slots and exact source texture payload metadata are preserved")
		var same:=true
		for i in assets.meshes.size():
			var mesh:Mesh=assets.meshes[i];var other:Mesh=reference.meshes[i]
			same=same and mesh.get_aabb()==other.get_aabb() and mesh.get_surface_count()==other.get_surface_count()
			for surface in mesh.get_surface_count():same=same and var_to_bytes(mesh.surface_get_arrays(surface))==var_to_bytes(other.surface_get_arrays(surface))
		check(same,"all five prepared mesh surface buffers and bounds are identical")
	# Use the actual scene-owned coordinator; no partially initialized world with
	# unrelated preconstructed, not-yet-parented gameplay nodes is destroyed.
	var host:=Node.new();root.add_child(host)
	var owned:=Preparation.new();host.add_child(owned)
	check(owned.begin() and owned.is_inside_tree(),"real scene owner starts independent CPU preparation")
	host.remove_child(owned)
	check(owned.cancelled and owned.worker==null and owned.assets==null,"real scene exit joins and releases unpublished preparation")
	owned.free();host.free()
	var world:Script=load("res://demo/world.gd")
	check(world!=null and world.can_instantiate(),"production world bridge compiles with early preparation")
	print("FOREST_STARTUP checks=",checks," failures=",failures," build_ms=",real.stats.get("build_ms",0))
	real.free()
	quit(1 if failures else 0)
