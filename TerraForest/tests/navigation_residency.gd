# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func ticks(n:int)->void:
	for tick in n:await physics_frame
func _initialize()->void:run.call_deferred()
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")

# Compare oriented triangles, including duplicate faces, independently of
# vertex numbering and the order in which the four tiles are produced.
func terrain_surface(core:RefCounted,size:int)->Dictionary:
	var epoch:int=core.execute(Codec.command(13)).decode_u32(12)
	var faces:Dictionary={}
	var surfaces:Dictionary={}
	for x in range(992,1024,size):
		for z in range(992,1024,size):
			var reply:PackedByteArray=core.execute(Codec.command(44,[x,z,size,1,epoch]))
			if not Codec.reply_ok(reply):return {}
			var mesh:=Codec.decode_mesh(reply.slice(16))
			if mesh.has("error"):return {}
			var points:PackedVector3Array=mesh.faces
			for i in range(0,points.size(),3):
				var face:=points.slice(i,i+3).to_byte_array()
				faces[face]=faces.get(face,0)+1
			var arrays:Array=mesh.arrays
			var indices:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
			for i in range(0,indices.size(),3):
				var triangle:Array=[]
				for j in 3:
					var v:=indices[i+j]
					for channel in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_TEX_UV2,Mesh.ARRAY_COLOR]:
						triangle.append(arrays[channel][v])
				var surface:=var_to_bytes(triangle)
				surfaces[surface]=surfaces.get(surface,0)+1
	return {"faces":faces,"surfaces":surfaces}

func check_actor_mesh()->void:
	var core:RefCounted=ClassDB.instantiate("TerrainCore")
	check(Codec.reply_ok(core.execute(Codec.command(6,[1703,31]))),"initialize in-memory shoreline fixture")
	for stage:String in ["shoreline","edited shore"]:
		if stage=="edited shore":
			var center:=Vector3(1008,40,1008)
			check(Codec.reply_ok(core.execute(Codec.brush(center,center,5,0,true,2))),"edit crosses both quadrant boundaries")
		var parent:=terrain_surface(core,32)
		var children:=terrain_surface(core,16)
		check(not parent.get("faces",{}).is_empty() and parent.faces==children.get("faces"),stage+" collision triangles match at both tile sizes")
		check(not parent.get("surfaces",{}).is_empty() and parent.surfaces==children.get("surfaces"),stage+" rendered triangles match with all vertex attributes")

func check_actor_coverage(planner:RefCounted,focus:Vector3)->void:
	var points:=PackedVector3Array()
	for i in 8:points.append(focus+Vector3.RIGHT.rotated(Vector3.UP,TAU*i/8.0)*92.0)
	var empty:=PackedVector3Array()
	var travel:=Vector3(24,0,0)
	var target:=focus+Vector3(0,0,94)
	var view:=focus-Vector3(94,0,0)
	var player:Dictionary=planner.requests_navigation(focus,true,travel,target,empty,{},{},[],true,false,view)
	var local:Dictionary=planner.requests_navigation(focus,true,travel,target,points,{},{},[],true,false,view)
	var service:Dictionary=planner.requests_navigation(focus,true,travel,target,points,{},{},[],true,false,view,1.0,true)
	var expected:Dictionary=service.requested_keys.duplicate()
	for key:Vector3i in service.requested_keys:
		if key.z==16 and not player.requested_keys.has(key):expected.erase(key)
	check(local.requested_keys==expected and local.requests.size()==expected.size(),"local actors retain all player, view, travel, edit and one-metre terrain coverage")
	check(local.requests.size()<service.requests.size() and local.requests[0]==player.requests[0],"eight local actors avoid duplicate quadrant meshes without displacing player activation")
	print("ACTOR_TERRAIN_REQUESTS service=%d local=%d"%[service.requests.size(),local.requests.size()])
	var parent:=Vector3i(864,800,32)
	var child:=Vector3i(880,800,16)
	var nearby:=PackedVector3Array([focus+Vector3(80,0,0)])
	var body:=StaticBody3D.new()
	var tiles:={parent:{"triangles":2,"step":1,"body":body,"active":true}}
	var settled:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,nearby,tiles,{parent:true},[parent],true)
	check(not settled.split_state[parent] and settled.coverage["keys"].has(parent) and not settled.requests.has(child),"actor beyond player hysteresis uses its resident parent")
	var quadrants:Array[Vector3i]=[Vector3i(864,800,16),child,Vector3i(864,816,16),Vector3i(880,816,16)]
	var resident:=tiles.duplicate()
	for key in quadrants:resident[key]={"step":1,"active":true}
	var retained:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,nearby,resident,{parent:true},quadrants,true)
	check(retained.split_state[parent] and retained.coverage["keys"]==quadrants and not retained.requests.has(child),"returning to split actor terrain needs no recook")
	var released:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array(),resident,retained.split_state,quadrants,true)
	check(not released.split_state[parent] and released.coverage["keys"].has(parent) and not released.requested_keys.has(child),"normal coarsening resumes once the actor leaves")
	var summary:Dictionary=planner.summarize_cut(tiles,[parent])
	check(summary.active_leaves.size()==4 and planner.collision_region_ready(AABB(Vector3(879,50,815),Vector3(2,2,2)),summary.active_leaves),"one live parent covers the actor across both quadrant seams")
	tiles[parent].step=2
	var coarse:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,nearby,tiles,{parent:true},[parent],true)
	check(coarse.requests.has(parent) and planner.summarize_cut(tiles,[parent]).active_leaves.is_empty(),"a retained coarse parent requires reconstruction and cannot report collision readiness")
	body.free()
	var edge:Dictionary=planner.requests_navigation(Vector3(1910,50,800),true,Vector3.ZERO,Vector3.INF,PackedVector3Array([Vector3(1994,50,800)]),{},{},[])
	check(edge.requested_keys.has(Vector3i(1984,800,16)),"clipped world boundary keeps existing edge refinement")

func run()->void:
	var planner:RefCounted=ClassDB.instantiate("NativeTerrainPlanner")
	var focus:=Vector3(800,50,800)
	check_actor_mesh()
	check_actor_coverage(planner,focus)
	var base:Dictionary=planner.requests(focus,true,{},{},[])
	var interest:=PackedVector3Array([focus+Vector3(80,0,0)])
	var plan:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,interest,{},{},[])
	check(plan.ok and plan.requested_keys.size()>base.requested_keys.size(),"navigation adds bounded terrain detail beside the player's existing refinement")
	check(plan.requests[0]==base.requests[0],"navigation leaves primary player activation first")
	var excessive:=PackedVector3Array();excessive.resize(9);excessive.fill(focus)
	check(not planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,excessive,{},{},[]).ok,"terrain rejects more than eight interests")
	check(not planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array([focus+Vector3.RIGHT*129]),{},{},[]).ok,"terrain rejects interests beyond its declared input domain")
	var remote:Dictionary=planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array([Vector3(1600,50,1600)]),{},{},[],false,false,Vector3.INF,1.0,true)
	check(remote.ok and remote.requested_keys.has(Vector3i(1600,1600,16)) and remote.requested_keys.has(Vector3i(800,800,16)),"declared service adds distant collision detail while retaining the player's detail")
	check(remote.requests[0]==base.requests[0],"remote service keeps primary activation first")
	check(not planner.requests_navigation(focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array([Vector3(INF,0,0)]),{},{},[],false,false,Vector3.INF,1.0,true).ok,"remote service rejects nonfinite interests")
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld");root.add_child(blocks);blocks.set_collision_radius(4);blocks.set_focus(Vector3.ZERO)
	blocks.set_cells(PackedInt32Array([80,0,0,1]));blocks.flush_bakes();await ticks(5)
	var region:=AABB(Vector3(80,0,0),Vector3.ONE)
	check(not blocks.is_collision_region_ready(region),"distant authored block is not falsely reported as resident collision")
	check(blocks.set_navigation_interest(PackedVector3Array([Vector3(80,1,0)])),"bounded block interest admits")
	await ticks(8)
	check(blocks.is_collision_region_ready(region),"block interest publishes collision without changing player focus")
	blocks.set_navigation_interest(PackedVector3Array());await ticks(8)
	check(not blocks.is_collision_region_ready(region),"releasing interests retires distant block collision")
	var batch:Node3D=ClassDB.instantiate("NativeStaticBatch");root.add_child(batch);var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	batch.configure_asset("test/navigation/v1",mesh);batch.configure_collision(AABB(-Vector3.ONE*.5,Vector3.ONE),4,1,1)
	batch.upsert_transforms(PackedInt64Array([1,2]),[Transform3D(Basis.IDENTITY,Vector3.ZERO),Transform3D(Basis.IDENTITY,Vector3(80,0,0))])
	batch.set_collision_focus(Vector3.ZERO);await ticks(5)
	var snapshot:PackedByteArray=batch.capture_snapshot()
	var residency=preload("res://addons/world_runtime/navigation_residency.gd").new()
	batch.set_navigation_interest(PackedVector3Array([Vector3(80,0,0)]))
	check(not residency.model_capacity_blocked([batch],region),"pending interest must wait for collision publication")
	await ticks(5)
	check(batch.collision_body_for(1).is_valid() and not batch.collision_body_for(2).is_valid(),"player proxy keeps priority when navigation competes for a full body budget")
	check(batch.collision_stats().resident_bodies<=1,"navigation cannot exceed model proxy budget")
	check(residency.model_capacity_blocked([batch],region),"only the uncovered candidate defers on a settled full player budget")
	check(not residency.model_capacity_blocked([batch],AABB(Vector3.ZERO,Vector3.ONE)),"a saturated provider still admits covered residents")
	batch.set_collision_focus(Vector3(80,0,0));await ticks(5)
	check(batch.is_collision_region_ready(region) and not residency.model_capacity_blocked([batch],region),"approaching the building restores eligibility with the same body budget")
	check(not batch.set_navigation_interest(excessive) and batch.capture_snapshot()==snapshot,"rejected navigation interests cannot mutate authoritative model placements")
	batch.free();blocks.free();await process_frame
	print("NAVIGATION_RESIDENCY checks=",checks," failures=",failures);quit(1 if failures else 0)
