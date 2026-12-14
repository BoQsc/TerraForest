# SPDX-License-Identifier: 0BSD
extends RefCounted
## One original placement/support query for scene previews and authoritative intent.
static func query(world:Node,origin:Vector3,end:Vector3,excluded:Array[RID],remove:bool,shape:int,rotation:int,prefab:bool=false,prefer_burial:bool=true)->Dictionary:
	var hit: Dictionary = world.structures.blocks.raycast_scene(origin,end,3,excluded)
	if hit.is_empty():
		return {}
	var building_hit: bool = hit.has("cell") and hit.collider==world.structures.blocks
	if remove and not building_hit:
		return {}
	var target := Vector3i((hit.position + hit.normal*0.001).floor())
	if building_hit:
		target = hit.cell
		if not remove:
			var normal: Vector3 = hit.cell_normal
			var axis := normal.abs().max_axis_index()
			target[axis] += 1 if normal[axis]>0 else -1
	var result:Dictionary={"target":target,"position":hit.position,"normal":hit.normal,"placement_ok":true,"reason":""}
	if remove or prefab:return result
	var mesh:Mesh=world.structures.blocks.preview_mesh(shape,rotation)
	if mesh==null:
		result.placement_ok=false;result.reason="Selected block shape is unavailable";return result
	var local_bounds:AABB=mesh.get_aabb()
	var bounds:=AABB(Vector3(target)+local_bounds.position,local_bounds.size)
	if not ready(world,bounds):
		result.placement_ok=false;result.reason="Placement area is still loading";return result
	var collider:Node=hit.get("collider")
	var terrain_hit:bool=collider==null or world.terrain.is_ancestor_of(collider)
	var fit:Dictionary=world.structures.blocks.placement_support(bounds,hit.position,true,building_hit or terrain_hit,excluded,prefer_burial and not building_hit and terrain_hit and shape==1)
	if building_hit:
		# Authored faces keep exact grid adjacency. Never silently detach a wall
		# from the block the player aimed at just to climb surrounding soil.
		var face_overlap:=.60 if prefer_burial and shape==1 else minf(.20,bounds.size.y*.25)
		result.placement_ok=int(fit.inside)==0 and (int(fit.hits)==0 or float(fit.maximum)-bounds.position.y<=face_overlap+.001)
		if not result.placement_ok:result.reason="Terrain covers this cell; aim higher or dig it clear"
		return result
	result.placement_ok=fit.ok;result.reason=fit.reason;result["support"]=fit
	if fit.ok:
		target.y+=roundi(float(fit.offset_y));result.target=target
		bounds.position.y+=float(fit.offset_y)
		if not ready(world,bounds):result.placement_ok=false;result.reason="Placement area is still loading"
	return result

static func ready(world:Node,bounds:AABB)->bool:
	# Cover the vertical support-ray envelope as well as the proposed object.
	bounds=AABB(bounds.position-Vector3(0,1.5,0),bounds.size+Vector3(0,3,0))
	return world.terrain.world_ready and not world.terrain.pending_edit and not world.terrain.foreground_brush and world.terrain.is_collision_region_ready(bounds.grow(.1)) and world.structures.is_collision_region_ready(bounds.grow(.1))

static func clear(world:Node,bounds:AABB)->bool:
	var shape:=BoxShape3D.new();shape.size=bounds.size.max(Vector3.ONE*.01)
	var probe:=PhysicsShapeQueryParameters3D.new();probe.shape=shape
	probe.transform=Transform3D(Basis.IDENTITY,bounds.get_center());probe.collision_mask=4
	var space:PhysicsDirectSpaceState3D=world.get_world_3d().direct_space_state
	if not space.intersect_shape(probe,1).is_empty():return false
	# Physics treats touching faces as contacts. Probe the interior against
	# buildings, retaining full-size player clearance and exact grid occupancy.
	shape.size-=Vector3.ONE*.004
	probe.collision_mask=2
	return space.intersect_shape(probe,1).is_empty()
