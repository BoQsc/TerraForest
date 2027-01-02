# SPDX-License-Identifier: 0BSD
extends Node3D
signal changed
signal item_collected(inventory: RefCounted)
## Scene orchestration only: native stores, spatial queries and batched rendering.
## Authored supplies stay static; player drops may use bounded native physics.
const ITEMS := {1:"Pickaxe",2:"Hatchet",3:"Repair hammer",4:"Assembly tool",5:"Shovel",6:"Wooden torch",101:"Brick",102:"Wood",103:"Concrete",104:"Metal",201:"Stone",202:"Iron ore",203:"Copper ore",204:"Plant",205:"Grass clump",206:"White wildflower",207:"Golden wildflower",208:"Violet wildflower",209:"Low bush",210:"Dry twigs",211:"Topsoil",301:"Woven hood",302:"Woven vest",303:"Woven footwraps",304:"Trail hat",305:"Trail jerkin",306:"Trail boots",401:"Water bucket",212:"Woody bush",213:"Lockpick",214:"Field manual",215:"Unsent letter",216:"Survey journal",217:"Tinned beans",218:"Trail bread",219:"Dried berries",224:"Metal offcuts",225:"Cloth scraps",226:"Copper wire",227:"Loose fasteners",501:"Vehicle"}
const COLORS := {101: Color("b57052"), 102: Color("b99563"), 103: Color("b4bec4"), 104: Color("729da9"), 201: Color("7f858c"), 202: Color("965e43"), 203: Color("bc7950"), 204: Color("557538"), 205: Color("677e3e")}
const ItemCatalog=preload("res://addons/player_runtime/item_catalog.gd")
# ITEMS retains the historical save-section/batch identities. All other carried
# items share one bounded batch, so new catalog entries add no save providers.
const GENERIC_ITEM:=0
var stores: Dictionary = {}
var stacks: Dictionary = {}
var renderers: Dictionary = {}
var meshes:Dictionary={}
var _presentation:=true
var render_status: Dictionary = {}
var _elapsed := 0.0
var _dirty := true
var _transferring := false
var _persistence: RefCounted
var _schema: RefCounted
var _aimed_identity:=0
var _aimed_batch:=0
var _aimed_carried:=0
var _shared_selection:=PackedInt64Array()
var _shared_mesh:ArrayMesh
const Places=preload("res://addons/addon_places/runtime/registry.gd")
var _wall_tools:Dictionary={}
var _wall_fits:Dictionary={}
var _profiles:Dictionary={}
var _mask_items:Array=[]
var _target_profiles:Dictionary={}
var _shared_extent:=0.0
var physics:RefCounted
var physics_enabled:=true
var full_size_enabled:=true
var size_layouts:Dictionary={}
var _ray_cache:Dictionary={}
var physics_settings_path:="user://item_drops.cfg"
var persist_physics_settings:=false

func configure_physics(excluded:RID,persist_settings:bool)->bool:
	persist_physics_settings=persist_settings
	if persist_settings and not physics_settings_path.is_empty():
		var config:=ConfigFile.new()
		if config.load(physics_settings_path)==OK:
			physics_enabled=bool(config.get_value("items","physical_drops",true))
			full_size_enabled=bool(config.get_value("items","original_size",true))
	_apply_size_layout(false)
	return physics!=null and physics.configure(get_world_3d().space,excluded,global_transform)

func set_physics_enabled(value:bool)->void:
	physics_enabled=value
	if persist_physics_settings and not physics_settings_path.is_empty():
		var config:=ConfigFile.new();config.load(physics_settings_path)
		config.set_value("items","physical_drops",value);config.save(physics_settings_path)

func set_full_size_enabled(value:bool)->void:
	if full_size_enabled==value:return
	full_size_enabled=value;_apply_size_layout(true)
	if persist_physics_settings and not physics_settings_path.is_empty():
		var config:=ConfigFile.new();config.load(physics_settings_path)
		config.set_value("items","original_size",value);config.save(physics_settings_path)

func _apply_size_layout(notify:bool)->void:
	_ray_cache.clear()
	for batch:int in meshes:
		var mesh:Mesh=meshes[batch]
		var scale:float=float(mesh.get_meta("authored_scale",1.0)) if full_size_enabled else 1.0
		if full_size_enabled and Assets.pickup_spans.has(batch):
			scale=Assets.pickup_spans[batch]/mesh.get_aabb().get_longest_axis_size()
		if not is_finite(scale) or scale<=0 or scale>64:scale=1.0
		var half:=Vector3.ONE*.17;var offset:=Vector3.ZERO
		if full_size_enabled and (mesh.has_meta("authored_scale") or Assets.pickup_spans.has(batch) or batch==401):
			half=(mesh.get_aabb().size*scale*.5+Vector3.ONE*.005).max(Vector3.ONE*.025)
			offset.y=half.y-.17
		size_layouts[batch]={"scale":scale,"half":half,"offset":offset,"radius":minf(1.0,maxf(.32,half.length()))}
		if renderers.has(batch):renderers[batch].set_instance_layout(scale,offset)
		physics.set_layout(batch,half,offset)
	_apply_shared_layout()
	_dirty=true
	if notify:changed.emit()

func _apply_shared_layout()->void:
	_profiles.clear()
	var active_profiles:Dictionary={}
	_target_profiles.clear()
	var base:Dictionary=size_layouts[GENERIC_ITEM]
	_shared_extent=base.half.length()
	base.radius=.32
	if _shared_mesh:
		renderers[GENERIC_ITEM].multimesh.mesh=_shared_mesh if full_size_enabled else _shared_mesh.get_meta("compact")
	for entry:Dictionary in Assets.entries().values():
		if not entry.has("drop_size"):continue
		var item:=int(entry.item)
		var half:Vector3=base.half
		var offset:=Vector3.ZERO
		var active:=full_size_enabled if entry.roles.has("pickup_parts") else Assets.key_for(item)!=""
		active_profiles[item]=item if active else 0
		if full_size_enabled and active:
			half=(entry.drop_size*.5+Vector3.ONE*.005).max(Vector3.ONE*.01)
			offset.y=half.y-.17
			_profiles[item]={"half":half,"offset":offset}
			var radius:=maxf(.32,half.length())
			_target_profiles[item]=Vector4(0,offset.y,0,radius)
			base.radius=maxf(base.radius,radius+absf(offset.y))
			_shared_extent=maxf(_shared_extent,half.length()+absf(offset.y))
		physics.set_layout(GENERIC_ITEM,half,offset,item)
	if _shared_mesh:
		_mask_items=[229]
		# Follow the baked shader's order even if the catalog is reordered.
		for id:int in _shared_mesh.surface_get_material(0).get_meta("item_ids"):
			_mask_items.append(active_profiles.get(id,id if Assets.key_for(id)!="" else 0))
	_shared_selection.clear()

func _layout(batch:int,handle:int)->Dictionary:
	if batch==GENERIC_ITEM and not _profiles.is_empty():
		return _profiles.get(_carried_item(batch,handle),size_layouts[batch])
	return size_layouts[batch]

func collision_half(batch:int)->Vector3:
	return size_layouts.get(batch,{}).get("half",Vector3.ONE*.17)

func visual_offset(batch:int)->Vector3:
	return size_layouts.get(batch,{}).get("offset",Vector3.ZERO)

func carried_layout(inventory:RefCounted,slot:int)->Dictionary:
	var state:Dictionary=inventory.snapshot()
	if slot<0 or slot>=state.slots.size():return {"half":Vector3.ONE*.17,"offset":Vector3.ZERO}
	var item:=int(state.slots[slot].item)
	return _profiles.get(item,size_layouts[store_item(item)])

func step_physics(delta:float,run:bool,ready:Callable)->Dictionary:
	var result:Dictionary=physics.step(delta,run,ready)
	if result.get("changed",false):_dirty=true;changed.emit()
	return result

var item_catalog:RefCounted
func item_name(item:int)->String:
	if item_catalog!=null:return item_catalog.item_name(item)
	return ItemCatalog.item_name(item)

func store_item(item:int)->int:
	if item>=401 and item<=411:return 401
	return item if ITEMS.has(item) else GENERIC_ITEM

func _carried_item(batch:int,handle:int)->int:
	if batch!=GENERIC_ITEM and batch!=401:return batch
	var identity:int=stores[batch].persistent_id(handle)
	# One derived label cache, invalidated by restore. Pickup contents only change
	# through drop/collect here; collection always reads the live native record.
	if _aimed_identity==identity and _aimed_batch==batch:return _aimed_carried
	var box:Dictionary=stacks[batch].snapshot(identity)
	_aimed_identity=identity;_aimed_batch=batch
	_aimed_carried=int(box.slots[0].item) if int(box.slots[0].count)>0 else batch
	return _aimed_carried

## One bounded placement path for local and admitted shared players. Inventory,
## physical body and readiness callbacks come from the trusted world owner.
func drop_carried(body:CharacterBody3D,inventory:RefCounted,slot:int,revision:int,count:int,terrain_ready:Callable,collision_ready:Callable,reachable:Callable)->Dictionary:
	var result:Dictionary={"ok":false,"reason":"No reachable clear ground in front of the player"}
	if body==null or not body.is_inside_tree() or body.get_world_3d()!=get_world_3d() or inventory==null or not terrain_ready.is_valid() or not collision_ready.is_valid() or not reachable.is_valid():return result
	var forward := -body.global_basis.z
	forward.y=0;forward=forward.normalized()
	var layout:Dictionary=carried_layout(inventory,slot)
	var half:Vector3=layout.half;var lift:Vector3=layout.offset
	var spacing:=maxf(.55,half.x*2+.05)
	for offset: float in [0.0,spacing,-spacing,spacing*2,-spacing*2]:
		var start := body.global_position+forward*1.2+Vector3.UP*1.5+body.global_basis.x*offset
		var query := PhysicsRayQueryParameters3D.create(start,start-Vector3.UP*3.0,3,[body.get_rid()])
		var hit := get_world_3d().direct_space_state.intersect_ray(query)
		result.reason="No reachable clear ground in front of the player"
		if not hit.is_empty() and Vector3(hit.normal).y>=0.7:
			var simulate:bool=physics_enabled
			var point: Vector3=hit.position+Vector3.UP*(0.85 if simulate else 0.2)
			var center:=point+lift
			var bounds:=AABB(center-half,half*2)
			if terrain_ready.call(point) and collision_ready.call(bounds) and reachable.call(center):
				var shape:=BoxShape3D.new();shape.size=half*2
				var overlap:=PhysicsShapeQueryParameters3D.new();overlap.shape=shape;overlap.transform=Transform3D(Basis.IDENTITY,center);overlap.collision_mask=7|(1<<21)
				var clear:=get_world_3d().direct_space_state.intersect_shape(overlap,1).is_empty()
				for batch:int in stores:
					var store:RefCounted=stores[batch]
					var other:Dictionary=size_layouts[batch]
					var extent:float=_shared_extent if batch==GENERIC_ITEM else other.half.length()
					var nearby:Dictionary=store.query_sphere(to_local(center)-other.offset,half.length()+extent+.02,16,64)
					clear=clear and nearby.ok and nearby.complete
					for handle:int in nearby.ids:
						var actual:=_layout(batch,handle)
						var other_half:Vector3=actual.half
						var other_center:Vector3=to_global(store.get_position(handle)+actual.offset)
						if bounds.grow(.01).intersects(AABB(other_center-other_half,other_half*2)):clear=false
				if clear: result=drop_stack(inventory,slot,revision,to_local(point),count,simulate,forward*0.8+Vector3.UP*0.25)
		if result.ok:break
	return result

func drop_one(inventory: RefCounted, slot: int, revision: int, point: Vector3) -> Dictionary:
	return drop_stack(inventory,slot,revision,point,1)

## The physical capsule owns this reach origin. Remote requests cannot choose
## an eye position or a ray through an obstacle. The fixed body child bound is
## independent of pickup counts and runs only on an explicit action.
func reachable_from(point:Vector3,body:CharacterBody3D)->bool:
	if body==null or not body.is_inside_tree() or not point.is_finite() or body.get_world_3d()!=get_world_3d():return false
	var height:=0.0
	for index in mini(32,body.get_child_count()):
		var child:Node=body.get_child(index)
		if child is CollisionShape3D and not child.disabled and child.shape is CapsuleShape3D:height=child.shape.height;break
	if height<.3:return false
	var eye:=body.global_position+Vector3.UP*(height-.12)
	return get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(eye,point,7,[body.get_rid()])).is_empty()

func drop_stack(inventory: RefCounted, slot: int, revision: int, point: Vector3, count: int, simulate:bool=false, velocity:Vector3=Vector3.ZERO) -> Dictionary:
	if _transferring or inventory == null or not point.is_finite():
		return {"ok":false,"reason":"Supply drop unavailable"}
	var state: Dictionary = inventory.snapshot()
	if state.revision != revision or slot < 0 or slot >= state.slots.size():
		return {"ok":false,"reason":"Inventory changed; select the supply again"}
	var carried: int = state.slots[slot].item
	var item:=store_item(carried)
	if carried<=0 or not stores.has(item) or count<1 or state.slots[slot].count < count:
		return {"ok":false,"reason":"Select a carried item to drop"}
	if simulate and (physics==null or not physics.can_launch()):return {"ok":false,"reason":"Too many moving drops; wait for them to settle"}
	# Native calls emit no callbacks. Reserve the world record before debiting;
	# capacity failure therefore leaves inventory contents AND revision intact.
	_transferring = true
	var handle: int = stores[item].spawn(point, Vector3.ZERO)
	if handle == 0:
		_transferring = false
		return {"ok":false,"reason":"Supply capacity reached"}
	var id: int = stores[item].persistent_id(handle)
	if simulate and not physics.launch(item,handle,velocity,carried):
		stores[item].despawn(handle);_transferring=false
		return {"ok":false,"reason":"Physical drop unavailable; item retained"}
	var consumed: Dictionary = stacks[item].deposit(id,inventory,slot,count,revision,stacks[item].snapshot(id).store_revision)
	if not consumed.ok:
		if simulate:physics.forget(item,id)
		stores[item].despawn(handle)
		_transferring = false
		return {"ok":false,"reason":"Inventory changed; drop cancelled"}
	_dirty = true
	changed.emit() # Observers see both sides committed; nested drops are rejected.
	_transferring = false
	return {"ok":true,"id":id,"item":carried,"store_item":item,"reason":"Dropped %d %s"%[count,item_name(carried)]}

func prepare(persistence: RefCounted, inventory_schema:RefCounted=null,presentation:bool=true) -> bool:
	if not stores.is_empty(): return persistence==_persistence and (inventory_schema==null or inventory_schema==_schema) and stores.size()==ITEMS.size()+1 and _presentation==presentation and renderers.size()==(ITEMS.size()+1 if presentation else 0)
	if persistence==null or not persistence.has_method("register_components"):return false
	if not ClassDB.class_exists("NativeEntityStore"):
		GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeEntityRenderer"): return false
	if not ClassDB.class_exists("NativePlayerInventory"):GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	var schema:RefCounted=ItemCatalog.create_inventory() if inventory_schema==null else inventory_schema
	if schema==null:return false
	var next_stacks:Dictionary={};var next_stores:Dictionary={};var next_renderers:Dictionary={}
	var next_meshes:Dictionary={}
	var next_physics:RefCounted=ClassDB.instantiate("NativePickupPhysics")
	var components:Array[Dictionary]=[]
	var batches:Array=ITEMS.keys();batches.append(GENERIC_ITEM)
	for item: int in batches:
		var stack: RefCounted=ClassDB.instantiate("NativeContainerStore")
		if not stack.configure(schema,4096):_discard_renderers(next_renderers);return false
		next_stacks[item]=stack
		components.append({"name":"pickup_stacks_%d"%item,"capture":stack.capture_storage_snapshot,"restore":stack.restore_storage_snapshot,"validator":stack,"empty":stack.capture_storage_snapshot()})
		var store: RefCounted = ClassDB.instantiate("NativeEntityStore")
		if not store.configure(4096): _discard_renderers(next_renderers);return false
		next_stores[item] = store
		if not next_physics.bind_store(item,store,stack if item==GENERIC_ITEM else null):_discard_renderers(next_renderers);return false
		components.append({"name":"pickups_%d"%item,"capture":store.capture_storage_snapshot,"restore":_restore.bind(item),"validator":store,"empty":store.capture_storage_snapshot()})
		var mesh:Mesh=preload("res://addons/player_runtime/item_models.gd").model(item)
		if mesh==null:_discard_renderers(next_renderers);return false
		next_meshes[item]=mesh
		if not presentation:continue
		var renderer: MultiMeshInstance3D = ClassDB.instantiate("NativeEntityRenderer")
		var display_mesh:=mesh
		if item==GENERIC_ITEM:
			_shared_mesh=preload("res://addons/player_runtime/item_models.gd").new().shared_pickup_mesh()
			display_mesh=_shared_mesh
		if not renderer.configure(store, display_mesh, 256):
			renderer.free(); _discard_renderers(next_renderers);return false
		renderer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		next_renderers[item] = renderer
	components.append({"name":"pickup_physics","capture":next_physics.capture_storage_snapshot,"restore":next_physics.restore_storage_snapshot,"validator":next_physics,"empty":next_physics.capture_storage_snapshot()})
	if not persistence.register_components(components):_discard_renderers(next_renderers);return false
	_persistence=persistence
	_schema=schema
	physics=next_physics
	stores=next_stores;stacks=next_stacks;renderers=next_renderers
	meshes=next_meshes;_presentation=presentation
	if presentation:_wall_tools=Places.wall_tools()
	for renderer:Node in renderers.values():add_child(renderer)
	Assets.preferences.changed.connect(_appearance_changed)
	_apply_size_layout(false)
	return true

func _discard_renderers(pending:Dictionary)->void:
	for renderer:Node in pending.values():renderer.free()

func _restore(data: PackedByteArray, item: int) -> bool:
	if physics!=null:physics.reset()
	if not stores[item].restore_storage_snapshot(data): return false
	_shared_selection.clear()
	_aimed_identity=0
	_dirty = true
	return true

func spawn(item: int, point: Vector3) -> int:
	if not ITEMS.has(item):
		# Native seeding validates against the same schema, including future items.
		if _transferring or not point.is_finite() or not stores.has(GENERIC_ITEM):return 0
		var handle:int=stores[GENERIC_ITEM].spawn(point,Vector3.ZERO)
		if handle==0:return 0
		var id:int=stores[GENERIC_ITEM].persistent_id(handle)
		if not stacks[GENERIC_ITEM].seed_contents(id,PackedInt64Array([item,1])):
			stores[GENERIC_ITEM].despawn(handle);return 0
		_transferring=true;_dirty=true;changed.emit();_transferring=false
		return id
	if not stores.has(item): return 0
	var handle: int = stores[item].spawn(point, Vector3.ZERO)
	if handle == 0: return 0
	_dirty = true
	changed.emit()
	return stores[item].persistent_id(handle)

const Assets=preload("res://addons/tf_content/asset_library.gd")
# Project a static single from the same authoritative pickup. The existing
# native query sphere encloses the whole tool in either size preference.
# The drop mesh is centred, blade up, with the working edge along -X.
func _wall_transform(item:int,position:Vector3,pose:Dictionary)->Transform3D:
	var key:=Vector3i(item,pose.lean,int(full_size_enabled))
	if not _wall_fits.has(key):
		var lean:=Basis(Vector3.RIGHT,-deg_to_rad(pose.lean))
		var upright:=Basis(Vector3.UP,-PI/2)*Basis(Vector3.BACK,PI)
		var orientation:Basis=(lean*upright).scaled(Vector3.ONE*size_layouts[item].scale)
		var low:=INF
		var back:=INF
		var mesh:Mesh=meshes[item]
		# Use the actual edge and grip once per size instead of an empty AABB corner.
		for surface in mesh.get_surface_count():
			for vertex:Vector3 in mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]:
				var v:=orientation*vertex
				low=minf(low,v.y)
				back=minf(back,v.z)
		_wall_fits[key]=Transform3D(orientation,Vector3(0,-low-.17,-back-.12))
	var facing:=Basis(Vector3.UP,-pose.turn*PI*.5)
	return Transform3D(facing,position)*_wall_fits[key]

func _project_tools(item:int,ids:PackedInt64Array,region:RefCounted)->void:
	var batch:MultiMesh=renderers[item].multimesh
	for i in ids.size():
		var handle:=ids[i]
		var at:Vector3=stores[item].get_position(handle)
		var pose:=Places.wall_tool_pose(region,_wall_tools[item],to_global(at))
		if not pose.is_empty():batch.set_instance_transform(i,_wall_transform(item,at,pose))

func update_view(delta: float, focus: Vector3, enabled: bool) -> void:
	if not _presentation:return
	visible = enabled
	if not enabled: return
	_elapsed += delta
	if not _dirty and _elapsed < 0.1: return
	_elapsed = 0; _dirty = false
	for item: int in stores:
		render_status[item] = renderers[item].refresh(to_local(focus), 64.0, 4096)
	for item:int in _wall_tools:
		if render_status[item].get("rendered",0)==0:continue
		var world:=get_parent()
		if world!=null and "generated_region" in world and world.generated_region!=null:
			_project_tools(item,render_status[item].ids,world.generated_region.store)
	var ids:PackedInt64Array=render_status[GENERIC_ITEM].get("ids",PackedInt64Array())
	if ids!=_shared_selection:
		_shared_selection=ids
		if not ids.is_empty():
			var material:ShaderMaterial=renderers[GENERIC_ITEM].multimesh.mesh.surface_get_material(0)
			var masks:Array=ClassDB.class_call_static("NativeEntityRenderer","pickup_masks",stores[GENERIC_ITEM],stacks[GENERIC_ITEM],ids,_mask_items)
			material.set_shader_parameter("apples",masks[0])
			var items:Array=material.get_meta("item_ids")
			for i in items.size():
				material.set_shader_parameter("bits%d"%items[i],masks[i+1])

func _appearance_changed()->void:
	_apply_shared_layout()
	projection_changed()

func projection_changed()->void:
	_shared_selection.clear()
	_dirty=true;_ray_cache.clear();_aimed_identity=0

func aimed(from: Vector3,to: Vector3,reachable: Callable) -> Dictionary:
	if _transferring or not from.is_finite() or not to.is_finite() or not reachable.is_valid():return {"ok":false,"reason":"Pickup unavailable"}
	var budget:=1024;var visited:=0;var queries:=0;var best:=1.0;var selected: Dictionary={"ok":false,"reason":"No aimed pickup"}
	var local_from:=to_local(from);var local_to:=to_local(to)
	# Fixed legacy batches plus one universal batch; native spatial queries.
	for item: int in stores:
		if budget<=0:return {"ok":false,"reason":"Pickup area is too crowded","visited":visited,"queries":queries}
		var revision:int=stores[item].get_spatial_revision()
		var cached:Variant=_ray_cache.get(item)
		var query:Dictionary
		# Size and appearance changes clear the cache. Reuse an unchanged
		# result read-only, with no visited candidates charged on a cache hit.
		if cached!=null and cached.revision==revision and cached.start==local_from and cached.end==local_to and cached.budget==budget:
			query=cached.result
		else:
			var layout:Dictionary=size_layouts[item]
			var offset:Vector3=layout.offset
			var start:Vector3=local_from-offset;var end:Vector3=local_to-offset
			if item==GENERIC_ITEM and not _target_profiles.is_empty():
				query=stores[item].query_pickup_segment(start,end,layout.radius,budget,stacks[item],_target_profiles)
			else:
				query=stores[item].query_segment(start,end,layout.radius,budget)
			queries+=1
			visited+=int(query.visited)
			if not query.ok or not query.complete:return {"ok":false,"reason":"Pickup area is too crowded","visited":visited,"queries":queries}
			_ray_cache[item]={"revision":revision,"start":local_from,"end":local_to,"budget":budget,"result":query}
			budget-=int(query.visited)
		if query.handle>0 and (not selected.ok or query.fraction<best):
			best=query.fraction;selected={"ok":true,"item":item,"store_item":item,"handle":query.handle,"position":from.lerp(to,best)}
	if selected.ok:
		var center: Vector3=to_global(stores[selected.store_item].get_position(selected.handle)+_layout(selected.store_item,selected.handle).offset)
		if not reachable.call(center):return {"ok":false,"reason":"Pickup obstructed","visited":visited,"queries":queries}
		selected.item=_carried_item(selected.store_item,selected.handle)
	selected.visited=visited;selected.queries=queries
	return selected

func collect_aimed(from: Vector3,to: Vector3,inventory: RefCounted,reachable: Callable) -> Dictionary:
	var candidate:=aimed(from,to,reachable)
	if not candidate.ok:return candidate
	return _collect(candidate.store_item,candidate.handle,inventory)

func collect_near(point: Vector3, inventory: RefCounted, reachable: Callable) -> Dictionary:
	# Explicit keypress only; at most ITEMS.size() x 64 candidates. Never a per-frame scan.
	var best_item := 0; var best_handle := 0; var best_distance := INF
	var local_point:=to_local(point)
	for item: int in stores:
		var margin:=.17 if item==GENERIC_ITEM and not _profiles.is_empty() else 0.
		var query: Dictionary = stores[item].query_sphere(local_point-visual_offset(item), 2.5+margin, 64, 256)
		if not query.ok or not query.complete: return {"ok": false, "reason": "Pickup area is too crowded"}
		for handle: int in query.ids:
			var position: Vector3 = to_global(stores[item].get_position(handle)+_layout(item,handle).offset)
			var distance := point.distance_squared_to(position)
			if distance <= 2.5*2.5 and distance < best_distance and reachable.call(position):
				best_item = item; best_handle = handle; best_distance = distance
	if best_handle == 0: return {"ok": false, "reason": "No reachable material within 2.5 m"}
	return _collect(best_item,best_handle,inventory)

func _collect(best_item: int,best_handle: int,inventory: RefCounted) -> Dictionary:
	if _transferring or inventory==null or not stores.has(best_item) or not stores[best_item].contains(best_handle):return {"ok":false,"reason":"Pickup unavailable"}
	_transferring=true
	var id: int=stores[best_item].persistent_id(best_handle)
	var box: Dictionary=stacks[best_item].snapshot(id)
	var carried:int=int(box.slots[0].item) if int(box.slots[0].count)>0 else best_item
	if carried<=0:_transferring=false;return {"ok":false,"reason":"Pickup contents unavailable"}
	var result: Dictionary
	if stacks[best_item].has_contents(id):
		result=stacks[best_item].withdraw(id,inventory,0,box.slots[0].count,inventory.snapshot().revision,box.store_revision)
	else:result=inventory.grant(best_item,1,inventory.snapshot().revision) # Legacy/authored single pickup.
	if not result.ok:
		_transferring=false;return {"ok": false, "reason": "Inventory full or unavailable"}
	# Single main-thread transaction: grant emits no callbacks; this handle is live.
	if physics!=null:physics.forget(best_item,id)
	stores[best_item].despawn(best_handle); _dirty = true
	# Emit after both halves commit so observers capture a consistent world.
	changed.emit()
	_transferring=false
	item_collected.emit(inventory)
	return {"ok": true, "item": carried, "reason": "Collected " + item_name(carried)}
