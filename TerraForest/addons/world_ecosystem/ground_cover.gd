# SPDX-License-Identifier: 0BSD
extends Node3D
signal obstacles_changed(bounds:AABB)
signal edits_changed(bounds:AABB,natural_ids:PackedInt64Array)
signal boulder_struck(id:int,hit_from:Vector3,damage:int)
const Surfaces = preload("res://addons/tf_runtime/engine/model_surfaces.gd")
const Woodland = preload("res://addons/world_ecosystem/woodland_mesh.gd")
const Catalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
const Tokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
const SURFACE_JOBS:=8
# Same visibility reach; a broader outer band fades tiny coverage gradually.
const DISTANCE_FADE_WIDTH:=32.0
const RENDER_UPLOAD_BYTES:=64*1024
var road_regions:RefCounted
var terrain: Node3D
var camera: Camera3D
var collision_only:=false
var focus_source:Callable
var collision_interest:=PackedVector3Array()
var _collision_interest_cells:=PackedVector3Array()
func focus_position()->Vector3:
	return focus_source.call() if focus_source.is_valid() else (camera.global_position if is_instance_valid(camera) else Vector3.ZERO)
var structures: Node3D
var water: Node3D
var seed: int=1703
var seed_source: Callable
var shelter_source: Callable
var picker: RefCounted
var native: RefCounted
var removed: RefCounted
var _lod_metric:float=-1.0
var grass_material: ShaderMaterial
var grass_texture_enabled:=false
var foliage_materials:Array[ShaderMaterial]=[]
var batches: Array[Node3D]=[]
var render_partition_subdivisions:=2
var preview_meshes:Array[Mesh]=[]
# Requested before the cover enters the tree by a place-owned renderer.
var retain_plant_tiers:=false
# Optional natural-cover filters owned by local places. Never apply them
# to player placements or rock rows, even in mixed-species layers.
var _place_masks:Dictionary={}
# Driveways use native corridor masks on candidate transforms, before
# packing discards them. Registered only in cells touched by a driveway.
var _place_corridors:Dictionary={}
var rock_collision:Node3D
var fractures:Node3D
var rock_damage:RefCounted
var world_boulders:=false
var boulders:Node
var collision_focus:Node3D
var boulder_camera:Camera3D
var resident: Dictionary={}
var _wanted: Dictionary={}
var _requests: Dictionary={}
var _pending: Dictionary={}
var _dirty: Dictionary={}
var _view_forward:=Vector3.ZERO
var _view_eye:=Vector3.ZERO
var _view_fov:float=-1.0
var _view_range:float=124.0
var _last_cell:=Vector2i(-999,-999)
var rejected_batches:=0
var profiling_enabled:=false
var _support_job: Dictionary={}
# Keep the scheduling and submission trial separate from exact native filtering.
var local_cover_updates:bool="--lab-local-cover-updates" in OS.get_cmdline_user_args()
var _exclusion_revision:=0
var _scatter_job:Dictionary={}
var _resident_layers:Dictionary={}
# Only natural, fully published rows survive retirement. The picker, physics,
# render batches and ownership still retire through the standard path.
const MAX_RETIRED_CELLS := 32
const MAX_RETIRED_BYTES := 64 * 1024
var reuse_retired_cells: bool = not OS.get_cmdline_user_args().has("--lab-no-reuse-retired-cover")
var _retired_cells := {}
var _placement_inputs := {}
var _last_retirement := -1
var _last_restore := -1
var reuse_hits := 0
var surface_batches := 0
var _reset_active:=false
var _reset_batch:=0
var _reset_native_started:=false
var _reset_keys:Array=[]
var _retiring:Dictionary={}
var _terrain_support:RefCounted
func _layers(key:Vector2i)->int:
	# Maintain cover density through the full resident area; mesh LOD reduces cost.
	return 16

func prepare(persistence: RefCounted) -> bool:
	for addon in ["vegetation_runtime","structures"]:
		GDExtensionManager.load_extension("res://addons/%s/%s.gdextension"%[addon,addon])
	native=ClassDB.instantiate("NativeGroundCover")
	picker=ClassDB.instantiate("NativeGroundCoverPicker")
	removed=ClassDB.instantiate("NativeGroundCoverState")
	return persistence.register_component("ground_cover_edits_v1",removed.capture_storage_snapshot,_restore,removed,removed.capture_storage_snapshot(),true)

func _restore(data: PackedByteArray) -> bool:
	if not removed.restore_storage_snapshot(data): return false
	reset()
	return true

## The native codec owns identities, authored transforms and scoped replacement.
## Invalidate only the intersecting 32 m owners; never reset the whole cover.
func apply_ground_replay(data:PackedByteArray)->Dictionary:
	var state:Dictionary=removed.ground_patch_state()
	var result:Dictionary=removed.restore_ground_patch(data,state.revision,state.owner)
	if not result.ok or result.changes==0:return result
	var bounds:AABB=result.bounds
	var first:=Vector2i(floori(bounds.position.x/32),floori(bounds.position.z/32));var last:=Vector2i(floori(bounds.end.x/32),floori(bounds.end.z/32))
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key:=Vector2i(x,y)
			if resident.has(key) or _wanted.has(key):_dirty_owner(key)
	if boulders!=null:boulders._exclusion_changed(bounds)
	return result
func ground_replay_ready(bounds:AABB)->bool:
	if _reset_active:return false
	var first:=Vector2i(floori(bounds.position.x/32),floori(bounds.position.z/32));var last:=Vector2i(floori(bounds.end.x/32),floori(bounds.end.z/32))
	for y in range(first.y,last.y+1):
		for x in range(first.x,last.x+1):
			var key:=Vector2i(x,y)
			if (resident.has(key) or _wanted.has(key)) and not owner_available(key):return false
			if boulders!=null and boulders.resident.has(key) and not boulders.owner_available(key):return false
	if rock_collision!=null and not rock_collision.is_collision_region_ready(bounds):return false
	if not collision_only:
		for batch:Node3D in batches:
			if not batch.is_render_region_ready(bounds):return false
	return true

func _ready() -> void:
	if collision_only:
		_prepare_collision_only();return
	if native==null or terrain==null or camera==null:
		push_error("Ground cover requires prepared persistence, terrain and camera")
		set_process(false);return
	# Start one CPU-only preparation during initial mesh construction. Always
	# join it, including on partial failure, before exposing the new world.
	var image: Woodland.GrassImage
	var job := -1
	if world_boulders and Woodland.needs_grass_image():
		image = Woodland.GrassImage.new()
		job = WorkerThreadPool.add_task(image.prepare, false, "Grass detail mipmaps")
	var prepared := _prepare_surfaces()
	if job < 0 or WorkerThreadPool.wait_for_task_completion(job) != OK:
		image = null
	if not prepared:
		set_process(false)
		return
	if not set_grass_texture(true,image):
		push_warning("Grass detail unavailable; using untextured material")
	_bind_environment()

func _prepare_surfaces() -> bool:
	var boulder_sources := Woodland.BoulderSources.new() if world_boulders else null
	for species in range(Catalog.COUNT):
		var batch: Node3D=ClassDB.instantiate("NativeStaticBatch")
		add_child(batch)
		var geometry:Mesh=_mesh(species,boulder_sources)
		preview_meshes.append(geometry)
		if not batch.configure_appearance_fade() or not batch.configure_asset("ground_cover/%d/v1"%species,geometry) or not batch.configure_render_streaming(true,maxf(144.0,Catalog.DISTANCES[species]),896 if species==2 else 192,7000000 if species==2 else (1600000 if species==1 else 200000),2,RENDER_UPLOAD_BYTES):
			push_error("Ground cover renderer initialization failed");return false
		# Draw partitions are independent of 32 m storage/collision ownership.
		# Five centimetres encloses the shader's local bend and wind displacement.
		if not batch.configure_render_partitions(render_partition_subdivisions,0.05 if render_partition_subdivisions>1 else 0.0):
			push_error("Ground cover render partition initialization failed");return false
		batch.set_casts_shadows(true)
		batch.set_shadow_distance(24.0 if species==2 else 48.0)
		if geometry.has_meta("surface_lod_error") and not Surfaces.configure_batch(batch, geometry):
			push_error("Foliage surface LOD initialization failed");return false
		batches.append(batch)
	fractures=ClassDB.instantiate("NativeBoulderFracture");add_child(fractures)
	var stone_material:ShaderMaterial=preload("res://addons/world_ecosystem/boulder_material.tres").duplicate()
	var fracture_geometry:Mesh=boulder_sources.close if world_boulders else Woodland.build(0)
	if not fractures.configure(fracture_geometry,stone_material,rock_damage):
		push_error("Boulder fragment cache initialization failed");return false
	if world_boulders and not fractures.configure_horizon(boulder_sources.distant):
		push_error("Boulder horizon initialization failed");return false
	rock_collision=ClassDB.instantiate("NativeStaticBatch");add_child(rock_collision)
	if not rock_collision.configure_asset("vegetation/boulder_proxy/v1",BoxMesh.new()) or not rock_collision.configure_collision_only() or not rock_collision.configure_collision(AABB(Vector3(-0.26,-0.12,-0.2),Vector3(0.52,0.26,0.4)),96,256,16):
		push_error("Boulder collision initialization failed");return false
	if world_boulders:
		boulders=preload("res://addons/world_ecosystem/boulder_horizon.gd").new();boulders.cover=self;add_child(boulders)
	return true

func _bind_environment()->void:
	terrain.surface_batch_ready.connect(_surface_ready)
	terrain.density_batch_ready.connect(_density_ready)
	terrain.region_changed.connect(_terrain_changed)
	_terrain_support=ClassDB.instantiate("NativeVegetationSupport")
	terrain.register_edit_support(_capture_terrain_support,_apply_terrain_support)
	if terrain.has_method("register_reload_preparation"):
		if not terrain.register_reload_preparation(_begin_reset,_advance_reset):push_error("Ground cover reload preparation registration failed")
	else:terrain.reload_started.connect(reset)
	if structures!=null: structures.vegetation_changed.connect(_exclusion_changed)
	if water!=null: water.exclusion_changed.connect(_exclusion_changed)

func _prepare_collision_only()->void:
	if native==null or terrain==null or not world_boulders or not focus_source.is_valid():
		push_error("Collision-only cover requires prepared world-boulder storage, terrain and a focus");set_process(false);return
	if not picker.configure_owner_limit(648):push_error("Collision-only cover owner budget refused");set_process(false);return
	rock_collision=ClassDB.instantiate("NativeStaticBatch");add_child(rock_collision)
	if not rock_collision.configure_asset("vegetation/boulder_proxy/v1",BoxMesh.new()) or not rock_collision.configure_collision_only() or not rock_collision.configure_collision(AABB(Vector3(-0.26,-0.12,-0.2),Vector3(0.52,0.26,0.4)),96,256,16):
		push_error("Boulder collision initialization failed");set_process(false);return
	boulders=preload("res://addons/world_ecosystem/boulder_horizon.gd").new();boulders.cover=self;add_child(boulders)
	_bind_environment()

func _mesh(species: int, boulders: Woodland.BoulderSources = null) -> Mesh:
	var mesh:=Woodland.build(species,true,true,false,true,true,true,boulders,retain_plant_tiers)
	var material:ShaderMaterial=mesh.surface_get_material(0)
	material.set_shader_parameter("distance_fade_end",124.0)
	material.set_shader_parameter("distance_fade_start",124.0-DISTANCE_FADE_WIDTH)
	foliage_materials.append(material)
	if mesh.has_meta("surface_lod_error"):
		var far_material: ShaderMaterial=mesh.surface_get_material(1)
		far_material.set_shader_parameter("distance_fade_start",124.0-DISTANCE_FADE_WIDTH)
		far_material.set_shader_parameter("distance_fade_end",124.0)
		foliage_materials.append(far_material)
	if species==2:grass_material=material
	return mesh

func set_grass_texture(enabled: bool, image: Woodland.GrassImage = null) -> bool:
	if grass_material==null:return false
	if not Woodland.set_grass_detail(grass_material,enabled,image):return false
	grass_texture_enabled=enabled
	return true

func _begin_reset()->void:
	_retired_cells.clear()
	_placement_inputs.clear()
	if _reset_active:return
	if boulders!=null:boulders.reset()
	if rock_collision!=null:rock_collision.clear_instances()
	if fractures!=null:fractures.clear()
	_reset_active=true;_reset_batch=0;_reset_keys=resident.keys()
	for batch:Node3D in batches:batch.visible=false

func _advance_reset(budget_us:int)->int:
	if not _reset_active:return 1
	var began:=Time.get_ticks_usec()
	while _reset_batch<batches.size():
		if not _reset_native_started:
			if not batches[_reset_batch].begin_transient_clear():return -1
			_reset_native_started=true
		var remaining:=maxi(1,budget_us-int(Time.get_ticks_usec()-began)) if budget_us>0 else 10000
		var progress:Dictionary=batches[_reset_batch].advance_transient_clear(4096,remaining)
		if not progress.ok:return -1
		if progress.complete:_reset_native_started=false;_reset_batch+=1
		if budget_us>0 and Time.get_ticks_usec()-began>=budget_us:return 0
	while not _reset_keys.is_empty():
		var key:Vector2i=_reset_keys.pop_back()
		picker.remove_cell(key);resident.erase(key)
		if budget_us>0 and Time.get_ticks_usec()-began>=budget_us:return 0
	resident.clear();_wanted.clear();_dirty.clear();_pending.clear();_requests.clear();_support_job.clear();_retiring.clear()
	_scatter_job.clear();_resident_layers.clear();_last_cell=Vector2i(-999,-999)
	for batch:Node3D in batches:batch.visible=true
	_reset_active=false
	return 1

func reset() -> void:
	var began:=Time.get_ticks_usec()
	_begin_reset()
	if _advance_reset(0)<0:push_error("Ground cover reset rejected native collection ownership")
	if terrain.has_method("_record_stage"):terrain._record_stage("reload ground cover",(Time.get_ticks_usec()-began)/1000.0)

func _retire(key: Vector2i) -> void:
	if collision_only:
		if resident.has(key):rock_collision.remove_instances(native.boulder_rows(resident[key][0]).ids)
		picker.remove_cell(key);return
	picker.remove_cell(key)
	if rock_collision!=null:rock_collision.remove_instances(resident[key][0].ids)
	if fractures!=null:fractures.remove_rows(native.boulder_rows(resident[key][0]).ids)
	for species in range(Catalog.COUNT):
		batches[species].remove_instances(render_row(resident[key][species],species).ids)

func _placement_stamp(shelter: PackedVector3Array) -> Array:
	return [seed, terrain.epoch, terrain.published_revision, terrain.density_revision,
		removed.ground_patch_state().revision, shelter]

func _remember_cell(key: Vector2i) -> void:
	_last_retirement = Engine.get_process_frames()
	var inputs: Array = _placement_inputs.get(key, [])
	_placement_inputs.erase(key)
	if inputs.is_empty() or not owner_available(key) or terrain.pending_edit:
		return
	var rows: Array = resident[key]
	var size: int = inputs.back().size() * 12
	for row: Dictionary in rows:
		size += row.ids.size() * 8 + row.transforms.size() * 4
	if size > MAX_RETIRED_BYTES:
		return
	if _retired_cells.size() >= MAX_RETIRED_CELLS:
		_retired_cells.erase(_retired_cells.keys()[0])
	_retired_cells[key] = {"rows": rows, "inputs": inputs, "layers": _resident_layers[key]}

func _restore_cell(key: Vector2i) -> bool:
	var entry: Dictionary = _retired_cells[key]
	var shelter: PackedVector3Array = shelter_source.call(key) if shelter_source.is_valid() else PackedVector3Array()
	var poses: Array[Transform3D] = removed.sample_transforms(key)
	if not poses.is_empty() or entry.layers != _layers(key) or entry.inputs != _placement_stamp(shelter):
		_retired_cells.erase(key)
		return false
	# A stale entry must never delay fresh requests, even on a retirement frame.
	var frame := Engine.get_process_frames()
	if frame == _last_retirement or frame == _last_restore:
		return true
	_retired_cells.erase(key)
	_last_restore = frame
	_resident_layers[key] = entry.layers
	_publish(key, entry.rows, poses, PackedByteArray())
	if owner_available(key):
		_placement_inputs[key] = entry.inputs
		reuse_hits += 1
	else:
		_resident_layers.erase(key)
	return true

func _advance_retirement()->void:
	var began:=Time.get_ticks_usec()
	var processed:=0
	for key:Vector2i in _retiring.keys():
		_retiring.erase(key)
		if _wanted.has(key) or not resident.has(key):continue
		if reuse_retired_cells: _remember_cell(key)
		_retire(key);resident.erase(key);_dirty.erase(key);_resident_layers.erase(key)
		processed+=1
		if processed>=2 or Time.get_ticks_usec()-began>=2000:break

func render_row(row:Dictionary,species:int)->Dictionary:
	return native.boulder_rows(row,false) if species==0 else row

func restore_render_row(row:Dictionary,species:int)->bool:
	if collision_only:return true
	var draw:=render_row(row,species)
	if not batches[species].upsert_instances(draw.ids,draw.transforms):return false
	if species==0:
		var large:Dictionary=native.boulder_rows(row)
		return fractures.upsert_rows(large.ids,large.transforms)
	return true

func damage_boulder(id:int,hit_from:=Vector3.ZERO)->void:
	if fractures!=null:fractures.sync_damage(id,hit_from)
	if rock_damage!=null and boulder_struck.has_connections():
		boulder_struck.emit(id,hit_from,rock_damage.damage("cover:"+str(id),240))

func present_boulder_hit(id:int,hit_from:Vector3,damage:int)->void:
	if id<=0 or id>=4294967296 or not hit_from.is_finite() or damage<1 or damage>=240:return
	if fractures==null or rock_damage==null or fractures.stage(id) not in [0,1,2]:return
	var key:="cover:"+str(id)
	var previous:int=rock_damage.damage(key,240)
	if damage<previous:return
	if damage>previous:rock_damage.hit(key,240,damage-previous)
	fractures.sync_damage(id,hit_from)

func owner_available(key:Vector2i)->bool:
	return resident.has(key) and not _dirty.has(key) and not _pending.has(key)

var last_process_us:int=0
func _process(_delta: float) -> void:
	var measured_begin:=Time.get_ticks_usec()
	_measured_step(_delta)
	last_process_us=Time.get_ticks_usec()-measured_begin

func _measured_step(_delta:float)->void:
	if _reset_active or not terrain.world_ready or terrain.stopping: return
	if collision_only:
		_step_collision_only();return
	if seed_source.is_valid(): seed=seed_source.call()
	if not removed.bind_world(seed,1):
		push_error("Ground-cover save belongs to a different generation profile")
		set_process(false);return
	for material in foliage_materials:
		material.set_shader_parameter("cover_eye",camera.global_position)
		material.set_shader_parameter("cover_clock",Time.get_ticks_msec()/1000.0)
	# Match the engine's projected mesh-LOD metric, including zoom/render scale.
	# Update shared material uniforms only when projection/resolution changes.
	# No per-plant CPU work or additional draw pass.
	var viewport:=camera.get_viewport()
	var lod_pixels:=viewport.mesh_lod_threshold
	var lod_metric:float=viewport.get_visible_rect().size.x*float(ProjectSettings.get_setting("rendering/scaling_3d/scale",1.0))/(maxf(lod_pixels,0.0001)*camera.get_camera_projection().get_lod_multiplier())
	lod_metric=lod_metric if lod_pixels>0 and camera.projection==Camera3D.PROJECTION_PERSPECTIVE else 100000000.0
	if lod_metric!=_lod_metric:
		_lod_metric=lod_metric
		for material in foliage_materials:material.set_shader_parameter("near_lod_metric",lod_metric)
	for batch in batches: batch.set_render_focus(camera.global_position)
	if rock_collision!=null:rock_collision.set_collision_focus(collision_focus.global_position if collision_focus!=null else camera.global_position)
	if fractures!=null:
		if world_boulders:
			var view:Camera3D=boulder_camera if boulder_camera!=null else camera
			fractures.advance_view(view.global_position,clampf(tan(deg_to_rad(75)*0.5)/tan(deg_to_rad(view.fov)*0.5)*view.get_viewport().get_visible_rect().size.y/1080.0,0.1,32.0))
		else:fractures.advance(camera.global_position)
	var center:=Vector2i(floori(camera.global_position.x/32.0),floori(camera.global_position.z/32.0))
	var forward:Vector3=-camera.global_basis.z
	var zoomed:bool=camera.fov<71.0
	var view_changed:bool=absf(camera.fov-_view_fov)>0.5 or (zoomed and (forward.dot(_view_forward)<0.9975 or camera.global_position.distance_squared_to(_view_eye)>16.0))
	if center!=_last_cell or view_changed or camera.global_position.distance_squared_to(_view_eye)>64.0:
		_last_cell=center;_wanted.clear()
		_view_fov=camera.fov;_view_forward=forward;_view_eye=camera.global_position
		var viewport_size:Vector2=camera.get_viewport().get_visible_rect().size
		var view:Dictionary=native.wanted_view(_view_eye,forward,camera.fov,viewport_size.x/maxf(1.0,viewport_size.y),true)
		_view_range=view.range
		for key in view.cells: _wanted[key]=true
		for material in foliage_materials:
			material.set_shader_parameter("distance_fade_start",maxf(48.0,_view_range-DISTANCE_FADE_WIDTH))
			material.set_shader_parameter("distance_fade_end",_view_range)
		for batch in batches:batch.set_render_radius(_view_range+20.0)
		# Invalidations also cover owners still awaiting first publication. They
		# have no resident entry to retire below; discard their obsolete work.
		for key in _dirty.keys():
			if not _wanted.has(key):_dirty.erase(key)
		for key in resident.keys():
			if not _wanted.has(key):
				_retiring[key]=true
	_advance_retirement()
	_advance_scatter()

func _advance_scatter()->void:
	if terrain.pending_edit or _requests.size()>=SURFACE_JOBS: return
	if not _support_job.is_empty():
		if not _support_job.waiting:
			_support_job.waiting=terrain.request_interpolated_density_batch(_support_job.points,_support_job.token)
		return
	if not _scatter_job.is_empty() and (not _wanted.has(_scatter_job.key) or _scatter_job.layers!=_layers(_scatter_job.key) or _scatter_job.revision!=terrain.published_revision or _scatter_job.exclusion!=_exclusion_revision):_scatter_job.clear()
	if not _requests.is_empty() and _scatter_job.is_empty():return
	if _dirty.is_empty() and _scatter_job.is_empty() and _retiring.is_empty() and resident.size()==_wanted.size():return
	for key in _wanted:
		if not _scatter_job.is_empty() and _scatter_job.key!=key:continue
		if (resident.has(key) and not _dirty.has(key)) or (_pending.has(key) and _scatter_job.is_empty()): continue
		if _scatter_job.is_empty():
			if reuse_retired_cells and _retired_cells.has(key) and not resident.has(key) and not _dirty.has(key):
				if _restore_cell(key): return
			_scatter_job={"key":key,"layer":0,"next_layer":0,"layers":_layers(key),"revision":terrain.published_revision,"exclusion":_exclusion_revision,"packed":[],"shelter":shelter_source.call(key) if shelter_source.is_valid() else PackedVector3Array()}
			if reuse_retired_cells and not collision_only:
				# Capture inputs before the first layer, never after later edits.
				_retired_cells.erase(key)
				_scatter_job.inputs = _placement_stamp(_scatter_job.shelter)
		for slot in range(SURFACE_JOBS-_requests.size()):
			if _scatter_job.next_layer>=_scatter_job.layers:break
			var data: Dictionary=native.candidates(key,seed,_scatter_job.next_layer,_scatter_job.shelter,true)
			var token:=Tokens.allocate()
			if not terrain.request_surface_batch(data.points,token):break
			surface_batches += 1
			data.key=key;data.layer=_scatter_job.next_layer
			_requests[token]=data;_pending[key]=token
			_scatter_job.next_layer+=1
		break

func _step_collision_only()->void:
	if seed_source.is_valid():seed=seed_source.call()
	if not removed.bind_world(seed,1):push_error("Ground-cover save belongs to a different generation profile");set_process(false);return
	rock_collision.set_collision_focus(focus_position())
	var points:=collision_interest
	if points.is_empty():points=PackedVector3Array([focus_position()])
	if points.size()>8:push_error("Collision-only cover supports at most eight interests");set_process(false);return
	var cells:=PackedVector3Array()
	for point:Vector3 in points:cells.append(point.snapped(Vector3(32,1,32)))
	if cells!=_collision_interest_cells or _wanted.is_empty():
		_collision_interest_cells=cells;_wanted.clear()
		for point:Vector3 in points:
			for key:Vector2i in native.wanted(Vector2i(floori(point.x/32),floori(point.z/32))):_wanted[key]=true
		for key:Vector2i in resident.keys():
			if not _wanted.has(key):_retire(key);resident.erase(key);_dirty.erase(key)
	_advance_scatter()

func reserve_path(bounds:AABB,filter:Callable,active:bool,prepack:bool=false)->void:
	var owners:=_place_corridors if prepack else _place_masks
	var lo:=Vector2i(floori(bounds.position.x/32),floori(bounds.position.z/32))
	var hi:=Vector2i(floori(bounds.end.x/32),floori(bounds.end.z/32))
	for z in range(lo.y,hi.y+1):
		for x in range(lo.x,hi.x+1):
			var key:=Vector2i(x,z)
			var filters:Array=owners.get(key,[])
			if filters.has(filter)==active:continue
			if active:filters.append(filter)
			else:filters.erase(filter)
			if filters.is_empty():owners.erase(key)
			else:owners[key]=filters
			if _wanted.has(key):_dirty_owner(key)
			else:
				_retired_cells.erase(key)
				_placement_inputs.erase(key)

func _surface_ready(token: int,points: PackedVector3Array,normals: PackedVector3Array,epoch: int,revision: int) -> void:
	if _reset_active:return
	if not _requests.has(token): return
	var request: Dictionary=_requests[token];_requests.erase(token)
	if _requests.is_empty():_pending.erase(request.key)
	if not _wanted.has(request.key) or epoch!=terrain.epoch or revision!=terrain.published_revision or terrain.pending_edit or _scatter_job.is_empty() or _scatter_job.exclusion!=_exclusion_revision:
		_scatter_job.clear();return
	var measured:=Time.get_ticks_usec() if profiling_enabled else 0
	var placed: Dictionary=native.place(request.ids,points,normals)
	if not placed.ok: rejected_batches+=1;_scatter_job.clear();return
	var mask: PackedByteArray=removed.mask(placed.ids)
	if profiling_enabled:terrain._record_stage("cover surface placement",(Time.get_ticks_usec()-measured)/1000.0);measured=Time.get_ticks_usec()
	var structure_mask:=PackedByteArray();var water_mask:=PackedByteArray()
	var road_mask:PackedByteArray=road_regions.placement_mask(placed.transforms,0.3) if road_regions!=null else PackedByteArray()
	if profiling_enabled:terrain._record_stage("cover road mask",(Time.get_ticks_usec()-measured)/1000.0);measured=Time.get_ticks_usec()
	if road_regions!=null and road_mask.size()!=mask.size():return
	if structures!=null: structure_mask=structures.overlap_mask(placed.transforms,AABB(Vector3(-0.4,0,-0.4),Vector3(0.8,0.8,0.8)))
	if profiling_enabled:terrain._record_stage("cover structure mask",(Time.get_ticks_usec()-measured)/1000.0);measured=Time.get_ticks_usec()
	if water!=null: water_mask=water.placement_mask(placed.transforms)
	if profiling_enabled:terrain._record_stage("cover water mask",(Time.get_ticks_usec()-measured)/1000.0);measured=Time.get_ticks_usec()
	if (structures!=null and structure_mask.size()!=mask.size()) or (water!=null and water_mask.size()!=mask.size()):
		rejected_batches+=1;_scatter_job.clear();return
	var packed: Array=native.pack_masked(placed.ids,placed.transforms,mask,structure_mask,water_mask,road_mask,_scatter_job.shelter)
	if profiling_enabled:terrain._record_stage("cover packing",(Time.get_ticks_usec()-measured)/1000.0);measured=Time.get_ticks_usec()
	if packed.size()!=Catalog.COUNT: rejected_batches+=1;_scatter_job.clear();return
	if _place_corridors.has(request.key):
		var filtered:=false
		for corridor:Callable in _place_corridors[request.key]:
			var flags:PackedByteArray=corridor.call(placed.transforms) if corridor.is_valid() else PackedByteArray()
			if flags.size()!=mask.size():
				rejected_batches+=1;_scatter_job.clear();return
			if not flags.has(1):continue
			# Native OR over at most 64 candidate flags, with no boulder probes.
			mask=native.boulder_exclusion_mask(mask,flags,PackedByteArray(),PackedByteArray())
			filtered=true
		if filtered:
			# Keep the original rock row. Player plantings join later in _publish.
			var stones:Dictionary=packed[0]
			packed=native.pack_masked(placed.ids,placed.transforms,mask,structure_mask,water_mask,road_mask,_scatter_job.shelter)
			if packed.size()!=Catalog.COUNT:rejected_batches+=1;_scatter_job.clear();return
			packed[0]=stones
	if boulders!=null:packed[0]=native.boulder_rows(packed[0],false)
	# Replies may arrive in any order; concatenate by original layer for stable IDs.
	if _scatter_job.packed.is_empty():_scatter_job.packed.resize(_scatter_job.layers)
	_scatter_job.packed[request.layer]=packed
	_scatter_job.layer+=1
	if _scatter_job.layer<_scatter_job.layers:return
	# Natural species have now been identified on every layer. Keep the
	# unregistered path unchanged. On an approach, assemble only the rows
	# that survive the curve. A second reservation sees the first result.
	if not _place_masks.is_empty() and _place_masks.has(request.key):
		var layers:Array=_scatter_job.packed
		for filter:Callable in _place_masks[request.key]:
			packed=filter.call(layers) if filter.is_valid() else []
			if packed.size()!=Catalog.COUNT:
				rejected_batches+=1
				_scatter_job.clear()
				return
			layers=[packed]
	else:
		packed=_scatter_job.packed[0]
		for layer in range(1,_scatter_job.layers):
			for species in Catalog.COUNT:
				packed[species].ids.append_array(_scatter_job.packed[layer][species].ids)
				packed[species].transforms.append_array(_scatter_job.packed[layer][species].transforms)
	_resident_layers[request.key]=_scatter_job.layers
	var inputs: Array = _scatter_job.get("inputs", [])
	_scatter_job.clear()
	_placement_inputs.erase(request.key)
	var authored_poses: Array[Transform3D]=removed.sample_transforms(request.key)
	if authored_poses.is_empty():
		_publish(request.key,packed,authored_poses,PackedByteArray())
		if not inputs.is_empty() and owner_available(request.key):
			_placement_inputs[request.key] = inputs
		return
	_support_job={"key":request.key,"packed":packed,"poses":authored_poses,"points":removed.support_points(request.key),"token":Tokens.allocate(),"waiting":false,"epoch":epoch,"revision":revision,"density_revision":terrain.density_revision,"exclusion_revision":_exclusion_revision}
	_pending[request.key]=-1

func _density_ready(result: Dictionary) -> void:
	if _reset_active:return
	if _support_job.is_empty() or result.token!=_support_job.token: return
	var job:=_support_job;_support_job={};_pending.erase(job.key)
	if job.exclusion_revision!=_exclusion_revision or not _wanted.has(job.key) or result.status!="ok" or result.epoch!=terrain.epoch or job.epoch!=terrain.epoch or result.revision!=job.density_revision or terrain.density_revision!=job.density_revision or terrain.published_revision!=job.revision or terrain.pending_edit: return
	var structure_support:=PackedByteArray();structure_support.resize(job.poses.size())
	if structures!=null:
		var probes: Array[Transform3D]=[]
		for pose: Transform3D in job.poses: probes.append(Transform3D(Basis.IDENTITY,pose.origin-Vector3.UP*0.05))
		structure_support=structures.overlap_mask(probes,AABB(Vector3.ONE*-0.03,Vector3.ONE*0.06))
	var unsupported: PackedByteArray=removed.support_mask(result.values,structure_support)
	if unsupported.size()!=job.poses.size(): rejected_batches+=1;return
	_publish(job.key,job.packed,job.poses,unsupported)

func _publish(key: Vector2i,packed: Array,authored_poses: Array[Transform3D],unsupported: PackedByteArray) -> void:
	var measured_begin:=Time.get_ticks_usec() if profiling_enabled else 0
	# Existing low cover reserves only its centre. Large rocks must clear roads
	# across their whole footprint, using the road query's bounded 4m margin.
	if road_regions!=null:
		var boulders:Dictionary=native.boulder_rows(packed[0])
		var probes:Array[Transform3D]=[]
		for i in boulders.ids.size():
			var j:int=i*12;var values:PackedFloat32Array=boulders.transforms
			var centre:=Vector3(values[j+3],values[j+7],values[j+11])
			probes.append(Transform3D(Basis.IDENTITY,centre))
			for side in 8:probes.append(Transform3D(Basis.IDENTITY,centre+Vector3(cos(side*TAU/8),0,sin(side*TAU/8))*4.0))
		if not probes.is_empty():
			var road_mask:PackedByteArray=road_regions.placement_mask(probes,4.0)
			if road_mask.size()!=probes.size():rejected_batches+=1;return
			var stones:Dictionary=native.filter_packed(packed[0],road_mask,true)
			if stones.is_empty():rejected_batches+=1;return
			packed[0]=stones
	var authored_blocked:=PackedByteArray();authored_blocked.resize(authored_poses.size())
	var authored_water:=PackedByteArray();authored_water.resize(authored_poses.size())
	if structures!=null: authored_blocked=structures.overlap_mask(authored_poses,AABB(Vector3(-0.4,0,-0.4),Vector3(0.8,0.8,0.8)))
	if water!=null: authored_water=water.placement_mask(authored_poses)
	if authored_blocked.size()!=unsupported.size(): rejected_batches+=1;return
	for i in range(unsupported.size()):
		if unsupported[i]: authored_blocked[i]=1
	var authored: Array=removed.query_filtered(key,authored_blocked,authored_water)
	if authored.size()!=Catalog.COUNT: rejected_batches+=1;return
	for species in range(Catalog.COUNT):
		packed[species].ids.append_array(authored[species].ids)
		packed[species].transforms.append_array(authored[species].transforms)
	# Check the taller species separately; existing low cover keeps its old bounds.
	if structures!=null and not packed[8].ids.is_empty():
		var poses: Array[Transform3D]=[]
		var values: PackedFloat32Array=packed[8].transforms
		for i in packed[8].ids.size():
			var j: int=i*12
			poses.append(Transform3D(Basis(Vector3(values[j],values[j+4],values[j+8]),Vector3(values[j+1],values[j+5],values[j+9]),Vector3(values[j+2],values[j+6],values[j+10])),Vector3(values[j+3],values[j+7],values[j+11])))
		var tall_mask: PackedByteArray=structures.overlap_mask(poses,AABB(Vector3(-0.4,0,-0.4),Vector3(0.8,1.1,0.8)))
		if tall_mask.size()!=poses.size():rejected_batches+=1;return
		var tall:Dictionary=native.filter_packed(packed[8],tall_mask,false)
		if tall.is_empty():rejected_batches+=1;return
		packed[8]=tall
	if resident.get(key,[])==packed: _dirty.erase(key);return
	if collision_only:
		var previous_rows:Array=resident.get(key,[]);var large_row:Dictionary=native.boulder_rows(packed[0])
		if not picker.replace_cell(key,packed):rejected_batches+=1;return
		if not rock_collision.upsert_instances(large_row.ids,large_row.transforms):
			if previous_rows.is_empty():picker.remove_cell(key)
			else:picker.replace_cell(key,previous_rows)
			rejected_batches+=1;return
		if not previous_rows.is_empty():
			var retired_ids:=PackedInt64Array()
			for identity:int in native.boulder_rows(previous_rows[0]).ids:
				if not large_row.ids.has(identity):retired_ids.append(identity)
			if not retired_ids.is_empty():rock_collision.remove_instances(retired_ids)
		resident[key]=packed;_dirty.erase(key)
		obstacles_changed.emit(AABB(Vector3(key.x*32,-4096,key.y*32),Vector3(32,8192,32)).grow(8));return
	if profiling_enabled:terrain._record_stage("cover prepare",(Time.get_ticks_usec()-measured_begin)/1000.0);measured_begin=Time.get_ticks_usec()
	var previous: Array=resident.get(key,[])
	if not picker.replace_cell(key,packed): rejected_batches+=1;return
	if profiling_enabled:terrain._record_stage("cover picker",(Time.get_ticks_usec()-measured_begin)/1000.0);measured_begin=Time.get_ticks_usec()
	var large:Dictionary=native.boulder_rows(packed[0])
	if not rock_collision.upsert_instances(large.ids,large.transforms):
		if previous.is_empty():picker.remove_cell(key)
		else:picker.replace_cell(key,previous)
		rejected_batches+=1;return
	# Each species has its own persistent batch. Keep identical rows in place.
	var changed:=0
	for species in range(Catalog.COUNT):
		if local_cover_updates and not previous.is_empty() and previous[species]==packed[species]:continue
		changed|=1<<species
		if not restore_render_row(packed[species],species):
			# Restore interaction and all collections if any publication fails.
			if previous.is_empty(): picker.remove_cell(key)
			else: picker.replace_cell(key,previous)
			for rollback in range(Catalog.COUNT):
				if local_cover_updates and not (changed & (1<<rollback)):continue
				batches[rollback].remove_instances(render_row(packed[rollback],rollback).ids)
				if not previous.is_empty():restore_render_row(previous[rollback],rollback)
			fractures.remove_rows(large.ids)
			if not previous.is_empty():
				var prior:Dictionary=native.boulder_rows(previous[0]);fractures.upsert_rows(prior.ids,prior.transforms)
			rock_collision.remove_instances(large.ids)
			if not previous.is_empty():
				var old_large:Dictionary=native.boulder_rows(previous[0]);rock_collision.upsert_instances(old_large.ids,old_large.transforms)
			rejected_batches+=1;return
	if profiling_enabled:terrain._record_stage("cover publish",(Time.get_ticks_usec()-measured_begin)/1000.0)
	if not previous.is_empty():
		var old_large:Dictionary=native.boulder_rows(previous[0]);var removed_large:=PackedInt64Array()
		for id:int in old_large.ids:
			if id not in large.ids:removed_large.append(id)
		rock_collision.remove_instances(removed_large)
		fractures.remove_rows(removed_large)
		for species in range(Catalog.COUNT):
			if not (changed & (1<<species)):continue
			var retired:=PackedInt64Array()
			var old_draw:=render_row(previous[species],species);var new_draw:=render_row(packed[species],species)
			for id in old_draw.ids:
				if not new_draw.ids.has(id): retired.append(id)
			batches[species].remove_instances(retired)
	resident[key]=packed;_dirty.erase(key)
	var prior_boulders:Dictionary=native.boulder_rows(previous[0]) if not previous.is_empty() else {"ids":PackedInt64Array(),"transforms":PackedFloat32Array()}
	if prior_boulders!=large:obstacles_changed.emit(AABB(Vector3(key.x*32,-4096,key.y*32),Vector3(32,8192,32)).grow(8))

func _capture_terrain_support(bounds:AABB)->Array:
	var snapshots:Array=[]
	for key:Vector2i in resident:
		if not AABB(Vector3(key.x*32,0,key.y*32),Vector3(32,256,32)).grow(1).intersects(bounds):continue
		var snapshot:Dictionary=_terrain_support.ground_probes(resident[key],bounds)
		if snapshot.get("ids",PackedInt64Array()).is_empty():continue
		snapshot["key"]=key;snapshot["rows"]=resident[key];snapshots.append(snapshot)
	return snapshots

func _apply_terrain_support(snapshot:Dictionary,result:Dictionary)->bool:
	var verdict:Dictionary=result.verdict if result.has("verdict") else _terrain_support.lost_roots(snapshot,result.before,result.after)
	if not verdict.ok:return false
	var ids:PackedInt64Array=verdict.ids
	if ids.is_empty():return true
	if not removed.remove_roots(verdict.destroyed):return false
	var key:Vector2i=snapshot.key
	if not resident.has(key):_publish_support_change(verdict);return true
	var prepared:bool=result.has("survivors") and is_same(resident[key],snapshot.rows)
	var next:Array=result.survivors if prepared else _terrain_support.filter_ground(resident[key],ids)
	var retired:Array=result.retired if prepared else _terrain_support.filter_ground(resident[key],ids,true)
	if next.size()!=Catalog.COUNT or retired.size()!=Catalog.COUNT or not picker.remove_roots(key,ids):return false
	if not collision_only:
		for species in Catalog.COUNT:
			var draw:=render_row(retired[species],species)
			if not draw.ids.is_empty() and not batches[species].remove_instances(draw.ids):return false
	var large:Dictionary=native.boulder_rows(retired[0])
	if not large.ids.is_empty():
		if not rock_collision.remove_instances(large.ids):return false
		if fractures!=null:fractures.remove_rows(large.ids)
		obstacles_changed.emit(AABB(Vector3(key.x*32,0,key.y*32),Vector3(32,256,32)))
	resident[key]=next
	_publish_support_change(verdict)
	return true

func _publish_support_change(verdict:Dictionary)->void:
	if verdict.destroyed.is_empty():return
	var bounds:AABB=verdict.bounds
	var low:Vector3=bounds.position.max(Vector3(2,-1,2));var high:Vector3=bounds.end.min(Vector3(1998,257,1998))
	var natural:=PackedInt64Array()
	for identity:int in verdict.destroyed:
		if identity<4294967296:natural.append(identity)
	edits_changed.emit(AABB(low,high-low),natural)

func _terrain_changed(bounds: AABB,_revision: int) -> void:
	if terrain.latest_edit_members.any(func(member:Dictionary):return member.descriptor.command==28 or member.descriptor.get("source")=="location_reset"):_exclusion_changed(bounds);return
	for key:Vector2i in _wanted:
		if not resident.has(key) and AABB(Vector3(key.x*32,0,key.y*32),Vector3(32,256,32)).grow(1).intersects(bounds):_dirty[key]=true
func _dirty_owner(key:Vector2i)->void:
	_retired_cells.erase(key)
	_placement_inputs.erase(key)
	_dirty[key]=true
	# Scatter and authored support are successive stages for one owner.
	# Only an edit intersecting that owner can stale the outstanding batch.
	if not local_cover_updates or (not _scatter_job.is_empty() and _scatter_job.key==key) or (not _support_job.is_empty() and _support_job.key==key):
		_exclusion_revision+=1

func _exclusion_changed(bounds: AABB) -> void:
	# The normal dirty-owner walk only visits currently wanted cells.
	_retired_cells.clear()
	for key: Vector2i in _retiring:
		_placement_inputs.erase(key)
	for key: Vector2i in _wanted:
		var owner:=AABB(Vector3(key.x*32,bounds.position.y,key.y*32),Vector3(32,maxf(1,bounds.size.y),32)).grow(8.0)
		if bounds.size==Vector3.ZERO or owner.intersects(bounds):
			_dirty_owner(key)
