extends Node
signal harvested
signal tree_toppled(point:Vector3)
signal roots_changed(ids:PackedInt64Array)
var harvest_fall:=Vector3.ZERO
const TREE_REWARD=4
## Optional coordinator; neither rendering addon imports this module.
## Candidate IDs and transforms depend only on world seed and cell, never visit order.
const CELL_SIZE: float = 64.0
const GRID: int = 6
var road_regions:RefCounted
@export var terrain: Node3D
@export var vegetation: Node3D
@export var camera: Camera3D
## A data host supplies a focus directly; ordinary clients keep their camera.
var focus_source:Callable
@export var structures: Node3D
@export var water: Node3D
@export var seed: int = 1703
@export var world_coverage: bool = false
@export_range(64.0, 768.0, 64.0) var stream_radius: float = 640.0
@export_range(9, 625, 1) var max_resident_cells: int = 441
@export_range(0.0, 1.0, 0.05) var density: float = 0.82
@export_range(0.0, 60.0, 1.0) var max_slope_degrees: float = 32.0
var resident: Dictionary = {}
var _wanted: Dictionary = {}
var _requests: Dictionary = {}
var _pending_cells: Dictionary = {}
const SurfaceTokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
var _token: int = 0
var _last_radius: float = -1.0
var _last_limit: int = -1
var _last_cell := Vector2i(-9999, -9999)
var _connected: bool = false
var stale_results: int = 0
var rejected_batches: int = 0
var _samples: Dictionary = {}
var _exclusion_index:RefCounted
var _reconcile: Dictionary = {}
var _resample: Dictionary = {}
var last_process_us: int = 0
var harvest_state: RefCounted
var _harvesting:=false
var _native_scatter: RefCounted
var _terrain_support:RefCounted
# Optional Place rows share the native owner, surface query, exclusion,
# collision, rendering and harvest channels with the ordinary wild grid.
var place_stands:Callable
var _stand_cells:Dictionary={}
var _stand_owners:Dictionary={}
var _stands_ready:=false
const WILD_LIMIT:=32*32*GRID*GRID
var additional_surface_candidates:Callable
var additional_surface_ready:Callable
# Host may defer distant startup work; normal streaming retains all owners.
var admit_owner:Callable
var loading_active:Callable

func coverage_status()->Dictionary:
	return {"enabled":world_coverage,"ready":not world_coverage or (_wanted.size()==1024 and resident.size()==1024 and _reconcile.is_empty() and _resample.is_empty() and _pending_cells.is_empty()),"owners":resident.size(),"total":1024 if world_coverage else _wanted.size(),"pending":_pending_cells.size(),"reconcile":_reconcile.size(),"resample":_resample.size(),"rejected":rejected_batches}

func local_coverage_status(point:Vector3,radius:float=640.0)->Dictionary:
	var result:=coverage_status()
	var window:=preload("res://addons/world_runtime/coverage_window.gd").inspect(point,radius,resident,[_reconcile,_resample,_pending_cells])
	# Outside the owner grid retain full coverage (e.g. developer flight).
	if world_coverage and window.total>0:result.merge(window,true)
	return result

func surface_owner_ready(key:Vector2i)->bool:
	return resident.has(key) and not _pending_cells.has(key) and not _resample.has(key) and not _reconcile.has(key)

func _tree_owner(id:int)->Vector2i:
	if id>0 and id<=WILD_LIMIT:
		var index:int=(id-1)/(GRID*GRID)
		return Vector2i(index%32,index/32)
	return _stand_owners.get(id,Vector2i(-1,-1))

func harvest_root(id: int, inventory: RefCounted,fall_direction:Vector3=Vector3.FORWARD) -> Dictionary:
	if terrain!=null and (not terrain.world_ready or terrain.pending_edit or terrain.closing or terrain.stopping):
		return {"ok":false,"reason":"World updating; try again"}
	if _harvesting or harvest_state==null or vegetation==null or not vegetation.has_root(id) or harvest_state.contains(id):
		return {"ok":false,"reason":"Tree unavailable"}
	var key:=_tree_owner(id)
	if key.x<0:return {"ok":false,"reason":"Tree unavailable"}
	if not _samples.has(key) or not _samples[key].active.has(id): return {"ok":false,"reason":"Tree unavailable"}
	if _resample.has(key) or _pending_cells.has(key) or _reconcile.has(key):
		return {"ok":false,"reason":"Vegetation updating; try again"}
	var before: Dictionary=inventory.snapshot()
	var felled_pose:Transform3D=_samples[key].active_transforms[_samples[key].active.find(id)]
	var wood:=PackedInt64Array([102,TREE_REWARD])
	if not inventory.can_receive(wood,before.revision).ok: return {"ok":false,"reason":"Make room for 4 wood"}
	_harvesting=true
	if not harvest_state.mark(id):
		_harvesting=false;return {"ok":false,"reason":"Harvest storage full"}
	var grant: Dictionary=inventory.grant_items(wood,before.revision)
	if not grant.ok:
		harvest_state.unmark(id);_harvesting=false
		return {"ok":false,"reason":"Inventory changed; try again"}
	if not vegetation.remove_root(id):
		harvest_state.unmark(id)
		if not inventory.restore(before,grant.revision).ok: push_error("Harvest inventory rollback failed")
		_harvesting=false;return {"ok":false,"reason":"Tree removal failed"}
	_reconcile[key]=true
	vegetation.topple(felled_pose,fall_direction,id)
	tree_toppled.emit(felled_pose.origin)
	# Observers see the exclusion, inventory grant and removal together.
	harvested.emit()
	harvest_fall=Vector3(fall_direction.x,0,fall_direction.z).normalized()
	if harvest_fall==Vector3.ZERO:harvest_fall=Vector3.FORWARD
	roots_changed.emit(PackedInt64Array([id]))
	harvest_fall=Vector3.ZERO
	_harvesting=false
	return {"ok":true,"reason":"Harvested 4 wood"}

func prepare_persistence(persistence: RefCounted) -> bool:
	if harvest_state!=null: return false
	if not ClassDB.class_exists("NativeHarvestState"):
		GDExtensionManager.load_extension("res://addons/vegetation_runtime/vegetation_runtime.gdextension")
	if not ClassDB.class_exists("NativeHarvestState"): return false
	harvest_state=ClassDB.instantiate("NativeHarvestState")
	if not persistence.register_component("harvested_trees",harvest_state.capture_storage_snapshot,_restore_harvest,harvest_state,harvest_state.capture_storage_snapshot(),true):return false
	var scatter:RefCounted=_scatter()
	return persistence.register_component("tree_groves_v1",scatter.capture_storage_snapshot,_restore_groves,scatter,scatter.capture_storage_snapshot(),true)

func _restore_groves(data:PackedByteArray)->bool:
	if not _scatter().restore_storage_snapshot(data):return false
	if terrain!=null and vegetation!=null:reset()
	return true

func configure_shores(program:PackedByteArray)->bool:
	if not _scatter().configure_shores(program):return false
	reset()
	return true

func configure_groves(regions:PackedVector3Array)->bool:
	if not _scatter().configure_groves(regions):return false
	reset()
	return true

func _restore_harvest(data: PackedByteArray) -> bool:
	if not harvest_state.restore_storage_snapshot(data): return false
	_structures_changed()
	return true

## Install canonical native flags, then reconcile only affected natural owners.
## No tree transforms, root generations or patch decoding are copied here.
func apply_harvest_replay(data:PackedByteArray,fall:Vector3=Vector3.ZERO)->Dictionary:
	var state:Dictionary=harvest_state.harvest_patch_state()
	var result:Dictionary=harvest_state.restore_harvest_patch(data,state.revision,state.owner)
	if not result.ok:return result
	var owners:Dictionary={}
	var pose:=Transform3D.IDENTITY
	var topple:=false
	var render_keys:Dictionary={};var bounds:=AABB()
	for identity:int in result.ids:
		var key:=_tree_owner(identity)
		if key.x<0:continue
		if not vegetation.collision_only and vegetation.renderer.roots.has(identity):render_keys[vegetation.renderer.roots[identity].key]=true
		if vegetation.trunk_collision!=null:
			var area:AABB=vegetation.trunk_collision.instance_obstacle_bounds(identity)
			if area.size!=Vector3.ZERO:bounds=area if bounds.size==Vector3.ZERO else bounds.merge(area)
		owners[key]=true
		if fall!=Vector3.ZERO and result.ids.size()==1 and harvest_state.contains(identity) and _samples.has(key):
			var slot:int=_samples[key].active.find(identity)
			if slot>=0:
				pose=_samples[key].active_transforms[slot]
				topple=true
	for key:Vector2i in owners:
		if _samples.has(key):_reconcile[key]=true;_publish_samples(key)
	if topple:
		vegetation.topple(pose,fall,result.ids[0])
		tree_toppled.emit(pose.origin)
	result["render_keys"]=render_keys.keys();result["bounds"]=bounds
	return result
func harvest_replay_ready(receipt:Dictionary)->bool:
	for identity:int in receipt.ids:
		var key:=_tree_owner(identity)
		if key.x<0:continue
		if _reconcile.has(key) or _resample.has(key) or _pending_cells.has(key):return false
		if harvest_state.contains(identity) and vegetation.trunk_collision!=null and not vegetation.trunk_collision.get_instance(identity).is_empty():return false
	if not vegetation.collision_only:
		for key:Vector2i in receipt.render_keys:
			if vegetation.renderer.dirty.has(key) or vegetation.renderer.rebuild_cells.has(key):return false
	if receipt.bounds.size!=Vector3.ZERO and not vegetation.trunk_collision.is_collision_region_ready(receipt.bounds):return false
	return true

func _ready() -> void:
	if terrain == null or vegetation == null or (camera == null and not focus_source.is_valid()):
		push_error("WorldEcosystem requires terrain, vegetation and a focus")
		set_process(false)
		return
	if ClassDB.class_exists("NativeOwnerBoundsIndex"):_exclusion_index=ClassDB.instantiate("NativeOwnerBoundsIndex")
	terrain.surface_batch_ready.connect(_surface_ready)
	terrain.region_changed.connect(_region_changed)
	_terrain_support=ClassDB.instantiate("NativeVegetationSupport")
	if harvest_state==null:harvest_state=ClassDB.instantiate("NativeHarvestState")
	terrain.register_edit_support(_capture_terrain_support,_apply_terrain_support)
	terrain.reload_started.connect(reset)
	if structures != null:
		structures.vegetation_changed.connect(_structure_region_changed)
	if water!=null: water.exclusion_changed.connect(_water_changed)
	_connected = true

func _cell(point: Vector3) -> Vector2i:
	return Vector2i(floori(point.x / CELL_SIZE), floori(point.z / CELL_SIZE))

func _owner(key: Vector2i) -> String:
	return "natural/%d/%d" % [key.x, key.y]

func reset() -> void:
	_stands_ready=false
	_stand_owners.clear()
	_stand_cells.clear()
	var reset_begin:=Time.get_ticks_usec()
	for key in resident:
		vegetation.remove_chunk(_owner(key))
	resident.clear()
	_samples.clear()
	if _exclusion_index!=null:_exclusion_index.clear()
	_reconcile.clear()
	_resample.clear()
	_requests.clear()
	_pending_cells.clear()
	_wanted.clear()
	_last_cell = Vector2i(-9999, -9999)
	if terrain.has_method("_record_stage"):terrain._record_stage("reload trees",(Time.get_ticks_usec()-reset_begin)/1000.0)

func _process(delta: float) -> void:
	var begin:=Time.get_ticks_usec()
	_step(delta)
	last_process_us=Time.get_ticks_usec()-begin

func _step(_delta: float) -> void:
	if not terrain.world_ready or not vegetation.ready_to_render:
		return
	# Startup may drain completed owners within a bounded CPU budget instead of
	# imposing one full display frame between independent native publications.
	var preparing:bool=loading_active.is_valid() and loading_active.call()
	var reconcile_deadline:=Time.get_ticks_usec()+2000
	if not terrain.pending_edit:
		for key:Vector2i in _reconcile.keys().slice(0,8 if preparing else 1):
			_reconcile.erase(key)
			if _samples.has(key) and _wanted.has(key):_publish_samples(key)
			if Time.get_ticks_usec()>=reconcile_deadline:break
	var focus:Vector3=focus_source.call() if focus_source.is_valid() else camera.global_position
	var cell: Vector2i = _cell(focus)
	if (cell != _last_cell and (not world_coverage or resident.size()<1024)) or _wanted.is_empty() or stream_radius != _last_radius or max_resident_cells != _last_limit:
		_last_cell = cell
		_last_radius = stream_radius
		_last_limit = max_resident_cells
		_refresh(cell)
	# Fill the existing bounded native terrain queue during loading. Gameplay
	# retains its smaller admission window; no collision/readiness work is skipped.
	var request_limit:=8 if preparing else 2
	if terrain.pending_edit or _requests.size() >= request_limit:
		return
	if resident.size() == _wanted.size() and _resample.is_empty():
		return
	var admitted:=0
	for key in _wanted:
		if (resident.has(key) and not _resample.has(key)) or _pending_cells.has(key) or (_reconcile.has(key) and not _resample.has(key)):
			continue
		if not world_coverage and not resident.has(key) and resident.size()+_requests.size()>=max_resident_cells:
			continue
		if admit_owner.is_valid() and not admit_owner.call(key):continue
		var candidates: Dictionary = _candidates(key)
		var companion:Dictionary=additional_surface_candidates.call(key) if world_coverage and additional_surface_candidates.is_valid() else {}
		var points:PackedVector3Array=candidates.points.duplicate()
		if not companion.is_empty() and points.size()+companion.points.size()<=64:
			candidates.companion=companion
			points.append_array(companion.points)
		if points.is_empty():
			var empty_transforms: Array[Transform3D]=[]
			_replace_samples(key,PackedInt64Array(),empty_transforms)
			if candidates.has("companion") and additional_surface_ready.is_valid():additional_surface_ready.call(companion,PackedVector3Array(),PackedVector3Array(),terrain.epoch,terrain.published_revision)
			admitted+=1
			if not world_coverage or admitted>=8:break
			continue
		_token = SurfaceTokens.allocate()
		var submitted:bool=terrain.request_surface_page(points,key,_token) if world_coverage else terrain.request_surface_batch(points,_token)
		if submitted:
			candidates["key"] = key
			_requests[_token] = candidates
			_pending_cells[key] = _token
			admitted+=1
		if not submitted or not world_coverage or admitted>=8 or _requests.size()>=request_limit:break

func _refresh(center: Vector2i) -> void:
	var candidates: Array[Vector2i] = _scatter().world_cells(center) if world_coverage else _scatter().wanted_cells(center, stream_radius, max_resident_cells, true)
	_wanted.clear()
	for key in candidates:
		_wanted[key] = true
	for key in resident.keys():
		if not _wanted.has(key):
			vegetation.remove_chunk(_owner(key))
			resident.erase(key)
	# Failed publication has samples but no resident owner; evict those too.
	for key in _samples.keys():
		if not _wanted.has(key):
			_samples.erase(key)
			if _exclusion_index!=null:_exclusion_index.erase(key)
			_reconcile.erase(key)
			_resample.erase(key)
	# Keep outstanding tokens until completion; this bounds work during teleports.
	for key in _resample.keys():
		if not _wanted.has(key):
			_resample.erase(key)

var biome_profile:=0
func _candidates(key: Vector2i) -> Dictionary:
	var scattered:Dictionary=_scatter().candidates(key,seed,density,terrain!=null and terrain.backend.world_generator>=14,biome_profile)
	if not _stands_ready:
		_stands_ready=true
		if place_stands.is_valid() and road_regions!=null:
			_stand_cells=place_stands.call(road_regions,_scatter().capture_storage_snapshot(),density)
			for cell:Vector2i in _stand_cells:
				for stem:Array in _stand_cells[cell]:_stand_owners[stem[0]]=cell
	if _stand_cells.has(key):
		var points:PackedVector3Array=scattered.points
		var wild_count:=points.size()
		# Terrain accepts 64 probes per owner page. Prioritise all native
		# candidates, then the authored stems in their declared order.
		# Boulder overflow already has a separate surface request.
		for stem:Array in _stand_cells[key]:
			if points.size()>=64:break
			# Native jitter keeps wild centres at least 2.13 m inside each
			# owner. A 2 m overlap can therefore only occur in this cell.
			var occupied:=false
			for i in wild_count:
				if points[i].distance_squared_to(stem[1])<4.:
					occupied=true
					break
			if occupied:continue
			points.append(stem[1])
			scattered.ids.append(stem[0])
			scattered.rotations.append(stem[2])
			scattered.scales.append(stem[3])
		scattered.points=points
	return scattered

func _scatter() -> RefCounted:
	if _native_scatter==null:
		if not ClassDB.class_exists("NativeVegetationScatter"):
			GDExtensionManager.load_extension("res://addons/vegetation_runtime/vegetation_runtime.gdextension")
		_native_scatter=ClassDB.instantiate("NativeVegetationScatter")
	return _native_scatter

func _surface_ready(token: int, points: PackedVector3Array, normals: PackedVector3Array, epoch_id: int, revision: int) -> void:
	if not _requests.has(token):
		stale_results += 1
		return
	var request: Dictionary = _requests[token]
	_requests.erase(token)
	var key: Vector2i = request["key"]
	_pending_cells.erase(key)
	if not _wanted.has(key) or epoch_id != terrain.epoch or revision != terrain.published_revision or terrain.pending_edit:
		stale_results += 1
		return
	if request.has("companion"):
		var count:int=request.points.size()
		if additional_surface_ready.is_valid():additional_surface_ready.call(request.companion,points.slice(count),normals.slice(count),epoch_id,revision)
		points=points.slice(0,count);normals=normals.slice(0,count)
	var placed: Dictionary=_scatter().place_surface(request["ids"],points,normals,request["rotations"],request["scales"],cos(deg_to_rad(max_slope_degrees)))
	if not placed.ok:
		rejected_batches += 1
		return
	_replace_samples(key,placed.ids,placed.transforms)

func _replace_samples(key: Vector2i,ids: PackedInt64Array,transforms: Array[Transform3D]) -> void:
	# Empty results must retire previously accepted roots as well as their cache.
	var previous: Dictionary = _samples.get(key, {})
	_samples[key] = {"ids": ids, "transforms": transforms, "active": previous.get("active", PackedInt64Array()), "active_transforms": previous.get("active_transforms", []), "published": previous.get("published", false)}
	var prepared:Dictionary=_scatter().prepare_publication(transforms,vegetation.placement_bounds())
	if prepared.is_empty():rejected_batches+=1;_resample[key]=true;return
	_samples[key]["surface_roots"]=prepared.surface_roots
	_samples[key]["exclusion_bounds"]=prepared.bounds
	if _exclusion_index!=null:
		if transforms.is_empty():
			if not _exclusion_index.set_inactive(key):_exclusion_index=null
		elif not _exclusion_index.set_bounds(key,prepared.bounds):_exclusion_index=null
	_resample.erase(key)
	_publish_samples(key)

func _structures_changed() -> void:
	for key in _samples:
		if _samples[key].transforms.is_empty(): continue
		_reconcile[key] = true

func _structure_region_changed(bounds: AABB) -> void:
	if _exclusion_index!=null:
		var affected:Array=_exclusion_index.all_owners() if bounds.size==Vector3.ZERO else _exclusion_index.intersecting(bounds)
		for key:Vector2i in affected:_reconcile[key]=true
		return
	if bounds.size==Vector3.ZERO:
		_structures_changed();return
	for key in _samples:
		var sample: Dictionary=_samples[key]
		if sample.transforms.is_empty(): continue
		if not sample.has("exclusion_bounds") or sample.exclusion_bounds.intersects(bounds):
			_reconcile[key]=true

func _water_changed(bounds: AABB) -> void:
	for key: Vector2i in _samples:
		if _samples[key].transforms.is_empty(): continue
		var footprint:=AABB(Vector3(key.x*CELL_SIZE,bounds.position.y,key.y*CELL_SIZE),Vector3(CELL_SIZE,maxf(bounds.size.y,1.0),CELL_SIZE))
		if footprint.intersects(bounds): _reconcile[key]=true

func _publish_samples(key: Vector2i) -> void:
	var sample: Dictionary = _samples[key]
	var transforms: Array[Transform3D] = sample["transforms"]
	var mask := PackedByteArray()
	if structures != null and not transforms.is_empty():
		mask = structures.overlap_mask(transforms, vegetation.placement_bounds())
		if mask.size() != transforms.size():
			if not structures.has_method("exclusion_stats") or structures.exclusion_stats().state != "pending":
				rejected_batches += 1
			_reconcile[key] = true
			return
	var water_mask:=PackedByteArray()
	if water!=null and not transforms.is_empty():
		# Tree rendering sinks roots by 20 cm. Water exclusion must probe the
		# supported ground surface, not the solid soil below the lake bed.
		water_mask=water.placement_mask(sample.surface_roots)
		if water_mask.size()!=transforms.size():
			rejected_batches+=1;_reconcile[key]=true;return
	var road_mask:PackedByteArray=road_regions.placement_mask(transforms,2.0) if road_regions!=null else PackedByteArray()
	if road_regions!=null and road_mask.size()!=transforms.size():rejected_batches+=1;_reconcile[key]=true;return
	var harvested:=PackedByteArray()
	if harvest_state!=null:
		harvested=harvest_state.mask(sample["ids"])
		if harvested.size()!=transforms.size():
			rejected_batches+=1;_reconcile[key]=true;return
	var publication:Dictionary=_scatter().filter_publication(sample.ids,transforms,[mask,water_mask,road_mask,harvested])
	if publication.is_empty():rejected_batches+=1;_reconcile[key]=true;return
	var ids:PackedInt64Array=publication.ids
	var accepted:Array[Transform3D]=publication.transforms
	# Stable IDs survive terrain edits; support heights can still change.
	# Compare the accepted transforms too, then let the renderer preserve each
	# unchanged row and its LOD/fade state during an actual owner update.
	if sample["published"] and ids == sample["active"] and accepted == sample.get("active_transforms", []):
		_reconcile.erase(key)
		return
	if vegetation.upsert_chunk(_owner(key), ids, accepted):
		sample["active"] = ids
		sample["active_transforms"] = accepted
		sample["published"] = true
		resident[key] = true
		_reconcile.erase(key)
	else:
		rejected_batches += 1
		_reconcile[key] = true

func _region_changed(bounds: AABB, _revision: int) -> void:
	# Preserve live rows until authoritative support samples arrive. Only owners
	# intersecting the footprint need revalidation, including underground edits.
	var road:bool=terrain.latest_edit_members.any(func(member:Dictionary):return member.descriptor.command==28 or member.descriptor.get("source")=="location_reset")
	for key in _wanted:
		var low := Vector3(key.x * CELL_SIZE, bounds.position.y, key.y * CELL_SIZE)
		var footprint := AABB(low, Vector3(CELL_SIZE, maxf(bounds.size.y, 1.0), CELL_SIZE))
		if (road or not resident.has(key)) and footprint.intersects(bounds):
			_resample[key] = true

func _capture_terrain_support(bounds:AABB)->Array:
	var snapshots:Array=[]
	for key:Vector2i in _sample_keys(bounds.grow(1)):
		var sample:Dictionary=_samples[key]
		var snapshot:Dictionary=_terrain_support.tree_probes(sample.active,sample.active_transforms,bounds)
		if snapshot.get("ids",PackedInt64Array()).is_empty():continue
		snapshot["key"]=key;snapshots.append(snapshot)
	return snapshots

func _sample_keys(bounds:AABB)->Array[Vector2i]:
	var keys:Array[Vector2i]=[]
	if not bounds.position.is_finite() or not bounds.end.is_finite():return keys
	var first:=_cell(bounds.position);var last:=_cell(bounds.end)
	for row in range(maxi(0,first.y),mini(31,last.y)+1):
		for column in range(maxi(0,first.x),mini(31,last.x)+1):
			var key:=Vector2i(column,row)
			if _samples.has(key):keys.append(key)
	return keys

func _destroy_roots(destroyed:PackedInt64Array)->bool:
	# The native bulk API accepts only wild IDs. Individual marks use
	# the same persistent set as chopping. Validate the entire selection
	# and roll back just this edit if capacity or the wild batch fails.
	if _stand_owners.is_empty() or destroyed.is_empty():return harvest_state.remove_roots(destroyed)
	var wild:=PackedInt64Array()
	var extra:=PackedInt64Array()
	for id in destroyed:
		if id>0 and id<=WILD_LIMIT:wild.append(id)
		elif _stand_owners.has(id):extra.append(id)
		else:return false
	var added:=PackedInt64Array()
	for id in extra:
		if harvest_state.contains(id):continue
		if not harvest_state.mark(id):
			for prior in added:harvest_state.unmark(prior)
			return false
		added.append(id)
	if harvest_state.remove_roots(wild):return true
	for prior in added:harvest_state.unmark(prior)
	return false

func _apply_terrain_support(snapshot:Dictionary,result:Dictionary)->bool:
	var verdict:Dictionary=result.verdict if result.has("verdict") else _terrain_support.lost_roots(snapshot,result.before,result.after)
	if not verdict.ok:return false
	var ids:PackedInt64Array=verdict.ids
	if ids.is_empty():return true
	if harvest_state==null or not _destroy_roots(verdict.destroyed):return false
	var key:Vector2i=snapshot.key
	if not _samples.has(key):
		if not verdict.destroyed.is_empty():roots_changed.emit(verdict.destroyed)
		return true
	var sample:Dictionary=_samples[key]
	var kept:Dictionary=_terrain_support.filter_trees(sample.active,sample.active_transforms,ids)
	if not vegetation.upsert_chunk(_owner(key),kept.ids,kept.transforms):return false
	sample.active=kept.ids;sample.active_transforms=kept.transforms
	if not verdict.destroyed.is_empty():roots_changed.emit(verdict.destroyed)
	return true

func _exit_tree() -> void:
	if is_instance_valid(water) and water.exclusion_changed.is_connected(_water_changed):
		water.exclusion_changed.disconnect(_water_changed)
	if is_instance_valid(structures) and structures.vegetation_changed.is_connected(_structure_region_changed):
		structures.vegetation_changed.disconnect(_structure_region_changed)
	if _connected and is_instance_valid(terrain):
		terrain.surface_batch_ready.disconnect(_surface_ready)
		terrain.region_changed.disconnect(_region_changed)
		terrain.reload_started.disconnect(reset)

# Bounded procedural anchors, independent of residency and harvested-tree state.
func ground_shelter(cover_owner:Vector2i)->PackedVector3Array:
	var points:=PackedVector3Array()
	var world_seed:int=terrain.backend.world_seed
	for z in range(maxi(0,floori((cover_owner.y*32-5)/64.0)),mini(31,floori((cover_owner.y*32+37)/64.0))+1):
		for x in range(maxi(0,floori((cover_owner.x*32-5)/64.0)),mini(31,floori((cover_owner.x*32+37)/64.0))+1):
			var data:Dictionary=_scatter().candidates(Vector2i(x,z),world_seed,density,terrain.backend.world_generator>=14)
			points.append_array(data.points)
	return points
