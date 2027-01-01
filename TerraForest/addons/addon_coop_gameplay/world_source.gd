# SPDX-License-Identifier: 0BSD
extends RefCounted
## Lifecycle and publication only. The actual native owners encode, validate
## and install canonical products; this bridge never iterates world cells.
signal changed
signal terrain_committed(through:int)
signal motion_committed
signal placement_started
signal failed(reason:String)
signal batch_applied(through:int)
var _scope:WeakRef
var _scene:WeakRef
var _journal:RefCounted
var _native:RefCounted
var _authority:=false
var _key:=""
var _codec:=""
var _version:=0
var _revision:=0
var _cursor:=0
var _jobs:Array=[]
var _commits:Array=[]
var _through:=-1
var _installing:Dictionary={}
var _waiting:=""
var _failed:=false
var _prior_edit_admission:Callable
const LocationPlan=preload("res://addons/world_runtime/location_reset_plan.gd")
const LOCATION_CODEC:="location.public_reset"
var resetting:=false
const MODEL_CODEC:="native_static_batch.placement_patch"
const TREE_CODEC:="native_harvest_state.harvest_patch"
const BLOCK_CODEC:="native_block_world.cell_patch"
const GROUND_CODEC:="native_ground_cover_state.ground_patch"
const WATER_CODEC:="native_regional_water.replay_delta"
const UNLOCK_CODEC:="door.reinforcement_removed"
const MOTION_CODEC:="native_hinged_doors.motion"
const PatchScope=preload("res://addons/world_runtime/location_patch_scope.gd")
var _doors:Node
var _trees:WeakRef
var _blocks:WeakRef
var _ground:WeakRef
var _models:Dictionary={}
var _model_revisions:Dictionary={}
var _model_products:Array=[]
var _capture_order:=0
var _structure_capture:Dictionary={}
var last_structure_order:=0
var _publication_cursors:Dictionary={}
var _pending_tree_ids:Dictionary={}
var _pending_ground_ids:Dictionary={}
var _pending_ground_bounds:=AABB()
class PackJob extends RefCounted:
	var started:=Time.get_ticks_msec()
	var report_after:=started+1000
	var native:RefCounted
	var field:=PackedByteArray()
	var regions:Variant
	var snapshot:RefCounted
	var product:=PackedByteArray()
	var task:=-1
	var water_only:=false
	var wet_edit:=false
	var ticket:=-1
	var water_bytes:=0
	var companions:Array=[]
	var capture_order:=0
	func run()->void:
		var water:PackedByteArray=snapshot.serialize_replay_delta()
		water_bytes=water.size()
		product=water if water_only else native.pack(field,water)
func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled:return false
	_scope=weakref(context);_key=context.package_id+".world"
	return context.provide("world.replay",context.package_id,self)
func begin(scene:Node,authority:bool,journal:RefCounted=null,watermark:int=0)->bool:
	if _native!=null or not is_instance_valid(scene) or not scene.terrain.world_ready or scene.loading_active:return false
	_native=ClassDB.instantiate("NativeWorldReplay")
	if _native==null or not _native.configure(scene.terrain.backend.native,scene.lakes.water,ClassDB.instantiate("NativeWorldArchive")):_native=null;return false
	_scene=weakref(scene);_authority=authority;_journal=journal;_cursor=watermark;_revision=0;_failed=false
	_codec=String(_native.get_class()).to_snake_case();_version=ClassDB.class_get_integer_constant(_native.get_class(),"VERSION")
	_blocks=weakref(scene.structures.blocks)
	if authority:scene.structures.blocks.cells_changed.connect(_blocks_published)
	if "ecosystem" in scene and scene.ecosystem.harvest_state!=null:
		_trees=weakref(scene.ecosystem)
		if authority:scene.ecosystem.roots_changed.connect(_trees_published)
	if "ground_cover" in scene and scene.ground_cover.removed!=null:
		_ground=weakref(scene.ground_cover)
		if authority:scene.ground_cover.edits_changed.connect(_ground_published)
	for asset:String in scene.structures.all_model_collections():
		var collection:Node3D=scene.structures.model(asset)
		var key:=_key+"/model/"+asset.sha256_text()
		_models[key]=weakref(collection)
		if authority:collection.obstacles_changed.connect(_model_published.bind(key))
	_bind_doors(scene)
	if authority:
		if journal==null:end();return false
		scene.lakes.water.set_replay_capture(true);scene.terrain.backend.capture_replay=true
		_prior_edit_admission=scene.terrain.edit_admission;scene.terrain.edit_admission=_admit_edit
		scene.terrain.region_changed.connect(_published)
	else:scene.lakes.session_projection=true
	return true
func quiesce()->bool:
	var scene:Node=_world()
	return not resetting and _structure_capture.is_empty() and (scene==null or not scene.terrain.pending_edit) and _jobs.is_empty() and _model_products.is_empty() and _pending_tree_ids.is_empty() and _pending_ground_bounds.size==Vector3.ZERO and _commits.is_empty() and _installing.is_empty()
func cursor()->int:return _cursor
func status()->Dictionary:
	var result:={"authority":_authority,"failed":_failed,"cursor":_cursor,"through":_through,"encoding":_jobs.size(),"commits":_commits.size(),"installing":_installing.duplicate(),"waiting":_waiting}
	var scene:Node=_world()
	if scene!=null:
		result.terrain_pending=scene.terrain.pending_edit
		result.native_revision=scene.terrain.backend.native.field_patch_state().revision
		if _installing.get("world",false):result.collision_ready=_collision_ready(scene.terrain,_installing.bounds)
		var water:Dictionary=scene.lakes.water.runtime_state()
		for key:String in ["mesh_batch_active","mesh_publish_pending","urgent_meshes","fill_active","settling_regions"]:result[key]=water.get(key)
	return result
func _world()->Node:return _scene.get_ref() if _scene!=null else null
func can_publish_terrain(world:Node)->bool:
	if resetting:return false
	return _authority and not _failed and _native!=null and _world()==world and world.terrain.edit_admission==_admit_edit and _jobs.size()<4
func transfer_bucket(state:Dictionary,slot:int,pour:bool,revision:int)->Dictionary:
	var world:Node=state.world
	if not can_publish_terrain(world) or not _jobs.is_empty() or world.terrain.pending_edit or not world.terrain.world_ready:
		return {"ok":false,"reason":"Water is updating, try again shortly"}
	var start:Vector3=state.origin
	var target:Vector3=start+state.direction*3.5
	var hit:Dictionary=world.structures.blocks.raycast_scene(start,target,0xFFFFFFFF,[state.body.get_rid()])
	if not hit.is_empty():target=hit.position+hit.normal*(.01 if pour else 0.0)
	elif pour and not world.lakes.water.raycast_surface(start,target).hit and not world.lakes.water.raycast_vacancy(start,target).hit:
		return {"ok":false,"reason":"Aim at nearby terrain or water to pour"}
	var result:Dictionary=world.lakes.shared_bucket(start,target,pour,state.inventory,slot,revision)
	if not result.ok:return {"ok":false,"reason":String(result.reason)}
	# The native exchange edits the bucket and water together. Freeze its
	# settled footprint before permitting another terrain or water mutation.
	var job:=PackJob.new();job.water_only=true;job.regions=PackedInt32Array()
	_capture_order+=1;job.capture_order=_capture_order;_jobs.append(job)
	return {"ok":true,"reason":String(result.reason),"bucket_slot":slot}
func _admit_edit(commands:Array[PackedByteArray],members:Array[Dictionary]=[])->bool:
	if resetting:return false
	if _failed or _jobs.size()>=4:return false
	for job:PackJob in _jobs:
		if job.task<0:return false
	return not _prior_edit_admission.is_valid() or bool(_prior_edit_admission.call(commands,members))
# One journal commit replaces all the ordinary edit notifications from
# the host's checkpointed location operation. Never publish its private data.
func reserve_location()->bool:
	if not _authority or _failed or _journal==null or not quiesce():return false
	resetting=true
	placement_started.emit()
	return true

func finish_location(pages:Array)->bool:
	if not resetting:return false
	resetting=false
	if pages.is_empty():return true
	var products:Array=[]
	for i in pages.size():
		products.append({"key":_key+"/location/"+str(i),"codec":LOCATION_CODEC,"payload":pages[i]})
	return _publish_products(products)

func _published(_bounds:AABB,_revision_id:int)->void:
	if resetting:return
	var scene:Node=_world()
	if _failed or scene==null or not _authority:return
	if _jobs.size()>=4:_refuse("Committed world capture queue exhausted; prepare a new baseline");return
	var job:=PackJob.new();job.native=_native;job.field=scene.terrain.committed_replay_delta;job.regions=scene.lakes.committed_replay_regions(scene.terrain.edit_ticket)
	job.ticket=scene.terrain.edit_ticket;job.wet_edit=scene.lakes.requires_water_replay(job.ticket)
	_capture_order+=1;job.capture_order=_capture_order
	# Support providers publish during the original atomic terrain commit. Freeze
	# their canonical bytes now, before another action can change the live owners.
	if not _pending_tree_ids.is_empty():job.companions.append(_tree_product(PackedInt64Array(_pending_tree_ids.keys())))
	if _pending_ground_bounds.size!=Vector3.ZERO:job.companions.append(_ground_product(_pending_ground_bounds,PackedInt64Array(_pending_ground_ids.keys())))
	_pending_tree_ids.clear();_pending_ground_ids.clear();_pending_ground_bounds=AABB()
	for change:Dictionary in job.companions:
		if change.payload.is_empty():_refuse("Terrain companion capture unavailable; prepare a new baseline");return
	_jobs.append(job)
func can_publish_model(collection:Node3D)->bool:
	if resetting:return false
	if not _authority or _failed or _native==null or not _structure_capture.is_empty() or _model_products.size()>=16:return false
	var key:=_key+"/model/"+String(collection.stats().asset_id).sha256_text()
	return _models.has(key) and _models[key].get_ref()==collection and collection.obstacles_changed.is_connected(_model_published.bind(key))
func can_publish_unlock(collection:Node3D)->bool:
	# Reserve space for both the removed reinforcement and the leaf pose.
	return _model_products.size()<15 and can_publish_model(collection)
func publish_unlock(asset:String,identity:int)->void:
	var bytes:=PackedByteArray();bytes.resize(8);bytes.encode_s64(0,identity)
	_enqueue_product({"key":_key+"/model/"+asset.sha256_text()+"/unlock","codec":UNLOCK_CODEC,"payload":bytes})
func _bind_doors(scene:Node)->void:
	var doors:Variant=scene.get("doors")
	if not doors is Node or not doors.has_signal("motion_changed"):return
	_doors=doors
	_doors.set_shared(true,_authority)
	if _authority:_doors.motion_changed.connect(_motion_published)

func _motion_published(entry:Dictionary,ids:PackedInt64Array)->void:
	if resetting:return
	if not can_publish_model(entry.collection):_refuse("Shared door publication unavailable");return
	# Native patches sort their identities. Pair the same ordered poses with
	# the hinge state so even a lagging or locally obstructed peer converges.
	ids.sort()
	var token:Dictionary=entry.state.door_patch_state()
	var patch:PackedByteArray=entry.state.capture_door_patch(ids,token.revision,token.owner)
	if patch.is_empty():_refuse("Shared hinge capture unavailable");return
	var bytes:=PackedByteArray()
	bytes.resize(4);bytes.encode_u32(0,patch.size());bytes.append_array(patch)
	for identity:int in ids:
		var pose:PackedFloat32Array=entry.collection.get_instance(identity)
		if pose.size()!=12:_refuse("Shared leaf unavailable");return
		bytes.append_array(pose.to_byte_array())
	_enqueue_product({"key":_key+"/model/"+entry.id.sha256_text()+"/motion","codec":MOTION_CODEC,"payload":bytes})

func _model_published(bounds:AABB,key:String)->void:
	if resetting:return
	if _failed or not _authority:return
	if is_instance_valid(_doors) and _doors.advancing!=null and _doors.advancing==_models[key].get_ref():return
	if not _structure_capture.is_empty():
		_structure_capture.models[key]=true;_include_structure_bounds(bounds);return
	# Residency-only transfers emit no obstacle change. An unbounded replacement
	# cannot be represented as a partial regional edit: require baseline recovery.
	if bounds.size==Vector3.ZERO or _model_products.size()>=16:_refuse("Static-model change requires a fresh baseline");return
	var collection:Node3D=_models[key].get_ref()
	if collection==null:_refuse("Static-model owner removed; prepare a new baseline");return
	var local: AABB=collection.global_transform.affine_inverse()*bounds
	if is_instance_valid(_doors):local=_doors.shared_edit_bounds(collection,local)
	var product:PackedByteArray=collection.capture_changed_placement_patch(local)
	if product.is_empty():_refuse("Static-model regional capture unavailable; prepare a new baseline");return
	var first:=_jobs.is_empty() and _model_products.is_empty()
	_enqueue_product({"key":key,"payload":product})
	# A new solid object must invalidate old aim synchronously. Its complete
	# native patch is already queued for the next presentation pass.
	if first:placement_started.emit()
func _trees_published(ids:PackedInt64Array)->void:
	if resetting:return
	var trees:Node=_trees.get_ref() if _trees!=null else null
	if _failed or not _authority or trees==null:return
	var scene:Node=_world()
	if scene!=null and scene.terrain.pending_edit:
		for identity:int in ids:_pending_tree_ids[identity]=true
		if _pending_tree_ids.size()>4096:_refuse("Terrain tree capture exceeds its native scope")
		return
	if _model_products.size()>=16:_refuse("Landscape capture queue exhausted; prepare a new baseline");return
	var change:=_tree_product(ids)
	if change.payload.is_empty():_refuse("Native tree capture unavailable; prepare a new baseline");return
	_enqueue_product(change)
func _tree_product(ids:PackedInt64Array)->Dictionary:
	var trees:Node=_trees.get_ref()
	var state:Dictionary=trees.harvest_state.harvest_patch_state()
	var product:PackedByteArray=trees.harvest_state.capture_harvest_patch(ids,state.revision,state.owner)
	# Only a live harvest carries a fall. Terrain support removals have no
	# direction. Keep the saved native patch intact inside the session envelope.
	var fall:Vector3=trees.harvest_fall
	var payload:=PackedFloat32Array([fall.x,fall.z]).to_byte_array()
	payload.append_array(product)
	return {"key":_key+"/trees","codec":TREE_CODEC,"version":2,"payload":payload if not product.is_empty() else PackedByteArray()}
func _blocks_published(bounds:AABB)->void:
	if resetting:return
	var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
	if _failed or not _authority or blocks==null:return
	if not _structure_capture.is_empty():_structure_capture.blocks=true;_include_structure_bounds(bounds);return
	if _model_products.size()>=16:_refuse("Block capture queue exhausted; prepare a new baseline");return
	var low:=Vector3i(bounds.position.floor());var high:=Vector3i(bounds.end.ceil());var state:Dictionary=blocks.cell_patch_state()
	var product:PackedByteArray=blocks.capture_cell_patch(low,high-low,state.revision,state.epoch)
	if product.is_empty():_refuse("Native block capture unavailable; prepare a new baseline");return
	_enqueue_product({"key":_key+"/blocks","codec":BLOCK_CODEC,"payload":product})
func can_publish_ground(cover:Node3D)->bool:
	if resetting:return false
	return _authority and not _failed and _native!=null and _model_products.size()<16 and _ground!=null and _ground.get_ref()==cover and cover.edits_changed.is_connected(_ground_published)
func _ground_published(bounds:AABB,ids:PackedInt64Array)->void:
	if resetting:return
	var ground:Node3D=_ground.get_ref() if _ground!=null else null
	if _failed or not _authority or ground==null:return
	var scene:Node=_world()
	if scene!=null and scene.terrain.pending_edit:
		_pending_ground_bounds=bounds if _pending_ground_bounds.size==Vector3.ZERO else _pending_ground_bounds.merge(bounds)
		for identity:int in ids:_pending_ground_ids[identity]=true
		if _pending_ground_ids.size()>4096 or _pending_ground_bounds.get_longest_axis_size()>128:_refuse("Terrain ground capture exceeds its native scope")
		return
	if _model_products.size()>=16:_refuse("Ground capture queue exhausted; prepare a new baseline");return
	var change:=_ground_product(bounds,ids)
	if change.payload.is_empty():_refuse("Native ground capture unavailable; prepare a new baseline");return
	_enqueue_product(change)
func begin_structure()->bool:
	if resetting:return false
	if _failed or not _authority or _native==null or not _structure_capture.is_empty() or _model_products.size()>=16:return false
	last_structure_order=0;_structure_capture={"bounds":AABB(),"models":{},"blocks":false};return true
func _include_structure_bounds(bounds:AABB)->void:
	var previous:AABB=_structure_capture.bounds
	_structure_capture.bounds=bounds if previous.size==Vector3.ZERO else previous.merge(bounds)
func finish_structure()->bool:
	if _structure_capture.is_empty():return false
	var captured:Dictionary=_structure_capture;_structure_capture={}
	if not captured.blocks and captured.models.is_empty():return true
	var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
	if blocks==null:_refuse("Structural capture owner retired");return false
	var bounds:AABB=captured.bounds;var packets:Dictionary={}
	# Native selection owns instance traversal and closure. This loop handles
	# only the bounded set of component owners, never world cells or instances.
	for iteration in 16:
		var first:=Vector3i(bounds.position.floor());var last:=Vector3i(bounds.end.ceil());var size:=last-first
		if size.x<1 or size.y<1 or size.z<1 or maxi(size.x,maxi(size.y,size.z))>64:_refuse("Structural capture scope exceeds its native profile");return false
		bounds=AABB(Vector3(first),Vector3(size));packets.clear();var grew:=false
		for key:String in captured.models:
			var owner:Node3D=_models[key].get_ref() if _models.has(key) else null
			if owner==null:_refuse("Structural model capture retired");return false
			var state:Dictionary=owner.placement_patch_state()
			var packet:PackedByteArray=owner.capture_placement_patch(first,size,state.revision,state.owner)
			if packet.is_empty():
				var closure:PackedByteArray=owner.capture_changed_placement_patch(bounds)
				var members:Dictionary=owner.placement_patch_members(closure)
				if not members.get("ok",false):_refuse("Structural model scope unavailable");return false
				var expanded:AABB=bounds.merge(members.bounds)
				if expanded==bounds:_refuse("Structural model capture unavailable");return false
				bounds=expanded;grew=true;break
			packets[key]=packet
		if grew:continue
		var state:Dictionary=blocks.cell_patch_state();var cells:PackedByteArray=blocks.capture_cell_patch(first,size,state.revision,state.epoch)
		if cells.is_empty():_refuse("Structural cell capture unavailable");return false
		var products:Array=[{"key":_key+"/blocks","codec":BLOCK_CODEC,"payload":cells}]
		for key:String in packets:products.append({"key":key,"codec":MODEL_CODEC,"payload":packets[key]})
		_enqueue_product({"products":products});last_structure_order=_capture_order;return true
	_refuse("Structural closure did not converge within its native owner budget");return false
func _enqueue_product(change:Dictionary)->void:
	_capture_order+=1;change["capture_order"]=_capture_order
	_model_products.append(change)
func _ground_product(bounds:AABB,ids:PackedInt64Array)->Dictionary:
	var ground:Node3D=_ground.get_ref()
	var state:Dictionary=ground.removed.ground_patch_state()
	var product:PackedByteArray=ground.removed.capture_ground_patch(bounds,ids,state.revision,state.owner)
	# Only a live, single boulder harvest starts a fracture. Carry its identity
	# with the exclusion, so a delayed effect cannot race owner retirement.
	var finishing:int=0
	if ids.size()==1 and ground.fractures!=null and ground.fractures.stage(ids[0])==3:finishing=ids[0]
	var payload:=PackedByteArray()
	if not product.is_empty():
		payload.resize(8);payload.encode_s64(0,finishing);payload.append_array(product)
	return {"key":_key+"/ground","codec":GROUND_CODEC,"version":2,"payload":payload}
func publication_cursor(order:int)->int:return int(_publication_cursors.get(order,0))
func _publish_products(products:Array,order:int=0)->bool:
	var changes:Array=[]
	for product:Dictionary in products:
		var revision:int=_model_revisions.get(product.key,0) if product.key!=_key else _revision
		changes.append({"key":String(product.key),"codec":String(product.get("codec",MODEL_CODEC)),"version":int(product.get("version",1)),"expected":revision,"revision":revision+1,"removed":false,"payload":product.payload})
	var publication:Dictionary=_journal.publish(changes)
	if not publication.ok:_refuse("World-state journal refused publication");return false
	if order>0:
		_publication_cursors[order]=int(publication.sequence)
		while _publication_cursors.size()>32:_publication_cursors.erase(_publication_cursors.keys()[0])
	for change:Dictionary in changes:
		if change.key==_key:_revision=change.revision
		else:_model_revisions[change.key]=change.revision
	# A single regional block or cover patch, like a hinge pose, already
	# has a swept collision guard and an ordered scene receipt. Preserve
	# continuous input. Compound placements still need the full view fence.
	if changes.size()==1 and changes[0].codec in [MOTION_CODEC,BLOCK_CODEC,GROUND_CODEC]:motion_committed.emit()
	elif changes[0].key==_key or changes[0].codec==WATER_CODEC:terrain_committed.emit(publication.sequence)
	else:changed.emit()
	return true
func accept_batch(batch:Dictionary)->void:
	if _authority or _native==null or _through>=0 or not batch.get("ok",false) or batch.after!=_cursor:_refuse("Unexpected committed-world batch");return
	for commit:Dictionary in batch.commits:
		if not commit.changes.is_empty() and commit.changes[0].codec==LOCATION_CODEC:
			if commit.changes.size()>4:_refuse("Oversized location reset");return
			for i in commit.changes.size():
				var page:Dictionary=commit.changes[i]
				if page.key!=_key+"/location/"+str(i) or page.codec!=LOCATION_CODEC or page.version!=1 or page.removed or page.payload.size()>LocationPlan.PAGE_BYTES:
					_refuse("Invalid location reset page");return
			continue
		for record:Dictionary in commit.changes:
			if record.key==_key:
				if record.codec!=_codec or record.version!=_version or record.removed:_refuse("World edit source requires a fresh compatible baseline");return
			elif record.key==_key+"/water":
				if commit.changes.size()!=1 or record.codec!=WATER_CODEC or record.version!=1 or record.removed:_refuse("Incompatible shared water product");return
			elif String(record.key).ends_with("/unlock") and _models.has(String(record.key).trim_suffix("/unlock")):
				if commit.changes.size()!=1 or record.codec!=UNLOCK_CODEC or record.version!=1 or record.removed or record.payload.size()!=8 or record.payload.decode_s64(0)<=0:_refuse("Incompatible door unlock");return
			elif String(record.key).ends_with("/motion") and _models.has(String(record.key).trim_suffix("/motion")):
				if commit.changes.size()!=1 or record.codec!=MOTION_CODEC or record.version!=1 or record.removed or record.payload.size()<4:_refuse("Incompatible door motion");return
			elif _models.has(record.key):
				if record.codec!=MODEL_CODEC or record.version!=1 or record.removed:_refuse("Static-model codec requires a fresh compatible baseline");return
			elif record.key==_key+"/trees" and _trees!=null:
				if record.codec!=TREE_CODEC or record.version!=2 or record.removed or record.payload.size()<=8:_refuse("Tree codec requires a fresh compatible baseline");return
				var direction:=Vector3(record.payload.decode_float(0),0,record.payload.decode_float(4))
				if not direction.is_finite() or (direction!=Vector3.ZERO and not direction.is_normalized()):_refuse("Invalid tree fall direction");return
			elif record.key==_key+"/blocks" and _blocks!=null:
				if record.codec!=BLOCK_CODEC or record.version!=1 or record.removed:_refuse("Block codec requires a fresh compatible baseline");return
			elif record.key==_key+"/ground" and _ground!=null:
				if record.codec!=GROUND_CODEC or record.version!=2 or record.removed or record.payload.size()<=8:_refuse("Ground codec requires a fresh compatible baseline");return
				var rock:int=record.payload.decode_s64(0)
				if rock<0 or rock>=4294967296:_refuse("Invalid boulder identity");return
			elif not String(record.key).begins_with("domain/") or record.codec!="session.collision-view":_refuse("Matching committed-world owner is unavailable");return
	_commits=batch.commits.duplicate(true);_through=batch.through

# The terrain worker republishes all affected resident geometry. Fine
# collision columns only exist around the guest. Requiring a distant column
# would lock movement, including the movement needed to stream it in.
func _collision_ready(terrain:Node,bounds:AABB)->bool:
	var focus:Vector3=terrain.focus
	var local:=AABB(Vector3(focus.x-8,0,focus.z-8),Vector3(16,256,16))
	if local.intersects(bounds):
		return terrain.is_collision_region_ready(local.intersection(bounds))
	return terrain.is_collision_region_ready(AABB(focus-Vector3(3,2,3),Vector3(6,5,6)))

# The scene keeps only the nearest model collision bodies. A visible door can
# have no body indefinitely, either outside the radius or behind closer props
# in a full pool. Its canonical pose and render publication are still required.
# Check the affected portion within eight metres of the guest. The motor also
# checks every swept region before moving into newly streamed collision.
func _model_collision_ready(scene:Node,bounds:AABB)->bool:
	var player:Node3D=scene.get("player")
	var focus:Vector3=player.global_position if is_instance_valid(player) else scene.terrain.focus
	if focus.is_finite() and bounds.has_volume():
		var nearby:=AABB(focus-Vector3.ONE*8,Vector3.ONE*16)
		if not nearby.intersects(bounds):return true
		bounds=nearby.intersection(bounds)
	return scene.structures.is_collision_region_ready(bounds)

# Native installation requires a gap between water mesh batches. Reserve
# the next gap for this guest, even under continuous background paging.
func _can_install(scene:Node)->bool:
	var state:Dictionary=scene.lakes.water.runtime_state()
	var busy:bool=state.mesh_batch_active or state.mesh_publish_pending
	scene.lakes.replay_waiting=busy
	if busy or state.fill_active:_waiting="water_install";return false
	return true

func advance()->void:
	if _native==null or _failed:return
	if _authority:
		# Encoding may complete asynchronously, but canonical mutations must reach
		# the journal in capture order across every owner of the same world.
		if not _model_products.is_empty() and (_jobs.is_empty() or _model_products[0].capture_order<_jobs[0].capture_order):
			var pending:Dictionary=_model_products.pop_front()
			_publish_products(pending.products if pending.has("products") else [pending],pending.capture_order);return
		if _jobs.is_empty():return
		var job:PackJob=_jobs[0]
		if job.task<0 and (job.water_only or not job.field.is_empty()) and job.regions is PackedInt32Array:
			var world:Node=_world()
			if world==null:return
			var state:Dictionary=world.lakes.water.runtime_state()
			# Reserve the first gap between immutable mesh batches just as the
			# receiver does. A dry edit doesn't need distant flow to come to rest.
			# freeze_replay_delta still includes all native dirty water owners.
			var wet:bool=job.water_only or job.wet_edit or not job.regions.is_empty()
			var busy:bool=state.mesh_batch_active or state.mesh_publish_pending
			world.lakes.replay_waiting=busy
			if world.terrain.pending_edit or world.lakes._local_response_pending or world.lakes._local_publication_pending or state.fill_active or (wet and state.settling_regions>0) or busy or state.urgent_meshes>0:
				var now:=Time.get_ticks_msec()
				if now>=job.report_after:
					preload("res://addons/world_runtime/action_log.gd").record("session.host_capture",{
						"wait_ms":now-job.started,"wet":wet,"terrain":world.terrain.pending_edit,
						"local_water":world.lakes._local_response_pending or world.lakes._local_publication_pending,
						"fill":state.fill_active,"settling":state.settling_regions,"mesh":busy,"urgent":state.urgent_meshes})
					job.report_after=now+5000
				return
			job.snapshot=world.lakes.water.freeze_replay_delta(job.regions)
			if job.snapshot==null:_refuse("Committed water snapshot reservation unavailable");return
			job.task=WorkerThreadPool.add_task(job.run,false,"Canonical committed world replay product")
			if job.task<0:_refuse("Committed world encoding unavailable");return
		if job.task>=0 and not WorkerThreadPool.is_task_completed(job.task):return
		if job.task>=0:WorkerThreadPool.wait_for_task_completion(job.task)
		_jobs.pop_front()
		if job.product.is_empty():
			var stage:="pack" if job.water_bytes>0 else "water"
			if job.task<0:stage="regions" if job.regions==null else "field"
			preload("res://addons/world_runtime/action_log.gd").record("session.host_capture_failed",{
				"stage":stage,"ticket":job.ticket,"wet":job.wet_edit,"water_only":job.water_only,
				"field_bytes":job.field.size(),"water_bytes":job.water_bytes,"wait_ms":Time.get_ticks_msec()-job.started})
			_refuse("Committed-world encoding failed; prepare a new baseline");return
		if job.water_only:
			_publish_products([{"key":_key+"/water","codec":WATER_CODEC,"payload":job.product}],job.capture_order);return
		_publish_products([{"key":_key,"codec":_codec,"version":_version,"payload":job.product}]+job.companions,job.capture_order);return
	var scene:Node=_world()
	if scene==null:return
	_waiting=""
	if not _installing.is_empty():
		if _installing.get("world",false):
			if not scene.terrain.world_ready and not scene.terrain.latest_error.is_empty():
				_refuse("Terrain replay failed: "+scene.terrain.latest_error);return
			if scene.terrain.pending_edit:_waiting="terrain_publish";return
			if not _collision_ready(scene.terrain,_installing.bounds):_waiting="terrain_collision";return
		if _installing.get("world",false) or _installing.get("water",false):
			# Replay marks the changed water owners and their neighbours
			# urgent. An ordinary batch may already be drawing a different pool.
			var state:Dictionary=scene.lakes.water.runtime_state()
			if state.urgent_batch or state.urgent_meshes>0:
				_waiting="water_publish";return
		if _installing.has("ground_bounds"):
			var ground:Node3D=_ground.get_ref() if _ground!=null else null
			if ground==null:_refuse("Ground owner retired during publication");return
			if not ground.ground_replay_ready(_installing.ground_bounds):_waiting="ground";return
		if _installing.get("blocks",false):
			var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
			if blocks==null:_refuse("Block owner retired during publication");return
			if not _installing.noop and not blocks.is_publication_region_ready(_installing.bounds):_waiting="blocks";return
		if _installing.has("trees"):
			var trees:Node=_trees.get_ref() if _trees!=null else null
			if trees==null:_refuse("Tree owner retired during publication");return
			if not trees.harvest_replay_ready(_installing.trees):_waiting="trees";return
		if _installing.get("model",false):
			if not scene.structures.is_model_render_region_ready(_installing.bounds):_waiting="model_render";return
			if not _model_collision_ready(scene,_installing.bounds):_waiting="model_collision";return
		_cursor=_installing.sequence;_installing.clear();_commits.pop_front()
	if _commits.is_empty():
		if _through>=0:
			var through:=_through;_through=-1;_cursor=through;batch_applied.emit(through)
		return
	_install_commit(scene,_commits[0])

func _install_structure(scene:Node,commit:Dictionary)->bool:
	var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
	if blocks==null:_refuse("Structural block owner retired");return false
	var cells:=PackedByteArray();var collections:Dictionary={};var models:Dictionary={};var states:Dictionary={}
	for record:Dictionary in commit.changes:
		if record.key==_key+"/blocks":cells=record.payload;continue
		if not _models.has(record.key):_refuse("Unsupported mixed structural transaction");return false
		var owner:Node3D=_models[record.key].get_ref()
		if owner==null:_refuse("Structural model owner retired");return false
		var asset:String=owner.stats().asset_id
		if collections.has(asset):_refuse("Duplicate structural model owner");return false
		collections[asset]=owner;models[asset]=record.payload;states[asset]=owner.placement_patch_state()
	if cells.is_empty():_refuse("Compound structure requires canonical cell scope");return false
	var state:Dictionary=blocks.cell_patch_state()
	var transaction:RefCounted=ClassDB.instantiate("NativeStructurePatchTransaction")
	var prepared:Dictionary=transaction.begin(blocks,cells,state.revision,state.epoch,collections,models,states)
	if not prepared.ok:_refuse("Native structural preflight refused: "+str(prepared.get("reason","")));return false
	var installed:Dictionary=transaction.commit()
	if not installed.ok:_refuse("Native structural commit refused: "+str(installed.get("reason","")));return false
	_installing={"sequence":commit.sequence,"bounds":blocks.global_transform*installed.bounds,"blocks":true,"noop":installed.changes==0,"model":not collections.is_empty()}
	return true
func _install_motion(commit:Dictionary)->void:
	var change:Dictionary=commit.changes[0]
	var model:Node3D=_models[String(change.key).trim_suffix("/motion")].get_ref()
	var entry:Dictionary=_doors.for_collection(model) if is_instance_valid(_doors) else {}
	if entry.is_empty():_refuse("Shared hinge owner unavailable");return
	var bytes:PackedByteArray=change.payload
	var end:=4+bytes.decode_u32(0)
	if end>bytes.size():_refuse("Truncated shared hinge");return
	var patch:=bytes.slice(4,end)
	var scope:=PatchScope.describe(entry.state,"door",patch)
	if scope.is_empty() or scope.ids.size()>32 or bytes.size()-end!=48*scope.ids.size():
		_refuse("Invalid shared hinge or leaf poses");return
	var ids:PackedInt64Array=scope.ids
	var bounds:=AABB()
	for identity:int in ids:
		if model.get_instance(identity).size()!=12:_refuse("Shared door placement unavailable");return
		var leaf:AABB=model.instance_obstacle_bounds(identity)
		bounds=leaf if not bounds.has_volume() else bounds.merge(leaf)
	var token:Dictionary=entry.state.door_patch_state()
	var prior:PackedByteArray=entry.state.capture_door_patch(ids,token.revision,token.owner)
	var restored:Dictionary=entry.state.restore_door_patch(patch,token.revision,token.owner)
	if not restored.ok:_refuse("Shared hinge installation refused");return
	if not model.upsert_instances(ids,bytes.slice(end).to_float32_array()):
		entry.state.restore_door_patch(prior,restored.revision,token.owner)
		_refuse("Shared leaf installation refused");return
	_doors.sync_shared_motion(entry,ids)
	for identity:int in ids:bounds=bounds.merge(model.instance_obstacle_bounds(identity))
	_installing={"sequence":commit.sequence,"model":true,"bounds":bounds}

func _install_location(scene:Node,commit:Dictionary)->void:
	if scene.terrain.pending_edit:_waiting="terrain_publish";return
	if not _can_install(scene):return
	if scene.model_paging!=null and not scene.model_paging.hold_location():_waiting="model_paging";return
	var pages:Array=[]
	for change:Dictionary in commit.changes:pages.append(change.payload)
	scene.lakes.location_reset_hold=true
	var result:=LocationPlan.new().restore_public(LocationPlan.context(scene),pages)
	var ok:bool=result.ok
	if ok:
		scene.doors.refresh_locks()
		if scene.vegetation.falling_trees!=null:scene.vegetation.falling_trees.clear_region(result.bounds)
		ok=scene.terrain.republish_native_region(result.bounds,scene.terrain.backend.native.field_patch_state().revision)
	scene.lakes.release_location_reset()
	if scene.model_paging!=null:scene.model_paging.release_location()
	if not ok:_refuse("Location replacement failed. Rejoin for a fresh checkpoint.");return
	_installing={"sequence":commit.sequence,"bounds":result.bounds,"world":true,"model":true,"blocks":true,"noop":false,"ground_bounds":result.bounds}
	if not result.trees.is_empty():
		_installing.trees={"ids":result.trees,"bounds":result.bounds,"render_keys":[]}

func _install_commit(scene:Node,commit:Dictionary)->void:
	if not commit.changes.is_empty() and commit.changes[0].codec==LOCATION_CODEC:
		_install_location(scene,commit);return
	if commit.changes.size()==1 and commit.changes[0].codec==MOTION_CODEC:
		_install_motion(commit);return
	if commit.changes.size()==1 and commit.changes[0].codec==UNLOCK_CODEC:
		var change:Dictionary=commit.changes[0]
		var model:Node3D=_models[String(change.key).trim_suffix("/unlock")].get_ref()
		if not is_instance_valid(model) or scene.get("doors")==null or scene.doors.for_collection(model).is_empty():
			_refuse("Shared door owner unavailable");return
		var identity:int=change.payload.decode_s64(0)
		var locks:RefCounted=scene.doors.lock_for(model,identity)
		if locks!=null:locks.forget(identity)
		if scene.doors.lock_for(model,identity)!=null:_refuse("Shared door unlock unavailable");return
		_installing={"sequence":commit.sequence}
		return
	if commit.changes.size()==1 and commit.changes[0].key==_key+"/water":
		if scene.terrain.pending_edit:_waiting="terrain_publish";return
		if not _can_install(scene):return
		var replay:RefCounted=scene.lakes.water.prepare_replay_delta(commit.changes[0].payload)
		if replay==null or not replay.can_commit() or not replay.commit().ok:
			_refuse("Shared water installation refused");return
		_installing={"sequence":commit.sequence,"water":true}
		return
	if commit.changes.size()>1 and commit.changes.all(func(record:Dictionary)->bool:return record.key==_key+"/blocks" or _models.has(record.key)):
		_install_structure(scene,commit);return
	var product:=PackedByteArray();var bounds:=AABB()
	# Preflight every companion with the same native capacity/identity rules as
	# installation. No await or script decoder runs between preflight and commit.
	for record:Dictionary in commit.changes:
		if record.key==_key:product=record.payload
		elif record.key==_key+"/trees":
			var trees:Node=_trees.get_ref() if _trees!=null else null
			if trees==null:_refuse("Tree owner removed; prepare a new baseline");return
			var state:Dictionary=trees.harvest_state.harvest_patch_state()
			if not trees.harvest_state.restore_harvest_patch(record.payload.slice(8),state.revision,state.owner,true).ok:_refuse("Native tree preflight refused");return
		elif record.key==_key+"/ground":
			var ground:Node3D=_ground.get_ref() if _ground!=null else null
			if ground==null:_refuse("Ground owner removed; prepare a new baseline");return
			var state:Dictionary=ground.removed.ground_patch_state()
			if not ground.removed.restore_ground_patch(record.payload.slice(8),state.revision,state.owner,true).ok:_refuse("Native ground preflight refused");return
		elif record.key==_key+"/blocks" or _models.has(record.key):
			if commit.changes.size()!=1:_refuse("Independent structural transaction requires a fresh baseline");return
	if not product.is_empty():
		if scene.terrain.pending_edit:_waiting="terrain_publish";return
		if not _can_install(scene):return
		var inspected:Dictionary=_native.inspect(product)
		if not inspected.ok:_refuse("Invalid native world product");return
		bounds=inspected.bounds
		var backend:RefCounted=scene.terrain.backend
		if backend.public_cache!=null:
			var first:=Vector3i((bounds.position/64).floor());var last:=Vector3i((bounds.end/64).floor())
			if not backend._public_mesh_store.public_window_available(backend._public_terrain_checkpoint,first,last):_waiting="terrain_pages";return
		var installed:Dictionary=_native.apply(product)
		if not installed.ok:_refuse("Native committed-world installation refused");return
		_installing={"sequence":commit.sequence,"bounds":bounds,"world":true}
		if not scene.terrain.republish_native_region(bounds,installed.revision):_refuse("Committed-world geometry publication refused");return
	else:_installing={"sequence":commit.sequence,"bounds":bounds}
	for record:Dictionary in commit.changes:
		if record.key==_key+"/ground":
			var ground:Node3D=_ground.get_ref()
			var rock:int=record.payload.decode_s64(0)
			var animate:bool=rock>0 and scene.get("startup_complete")==true and not ground.removed.contains(rock)
			var restored:Dictionary=ground.apply_ground_replay(record.payload.slice(8))
			if not restored.ok:_refuse("Native ground installation violated preflight");return
			if animate and ground.removed.contains(rock) and ground.fractures!=null:
				ground.fractures.finish(rock)
				if ground.rock_damage!=null:ground.rock_damage.forget("cover:"+str(rock))
			_installing["ground_bounds"]=restored.bounds
		elif record.key==_key+"/trees":
			var fall:=Vector3.ZERO
			if scene.get("startup_complete")==true:fall=Vector3(record.payload.decode_float(0),0,record.payload.decode_float(4))
			var trees:Node=_trees.get_ref();var restored:Dictionary=trees.apply_harvest_replay(record.payload.slice(8),fall)
			if not restored.ok:_refuse("Native tree installation violated preflight");return
			_installing["trees"]=restored
		elif record.key==_key+"/blocks":
			var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
			if blocks==null:_refuse("Block owner removed; prepare a new baseline");return
			var state:Dictionary=blocks.cell_patch_state();var restored:Dictionary=blocks.restore_cell_patch(record.payload,state.revision,state.epoch)
			if not restored.ok:_refuse("Native block installation refused");return
			_installing.merge({"blocks":true,"noop":restored.changes==0,"bounds":blocks.global_transform*restored.bounds},true)
		elif _models.has(record.key):
			var collection:Node3D=_models[record.key].get_ref()
			if collection==null:_refuse("Static-model owner removed; prepare a new baseline");return
			var state:Dictionary=collection.placement_patch_state();var restored:Dictionary=collection.restore_placement_patch(record.payload,state.revision,state.owner)
			if not restored.ok and restored.reason=="protected" and is_instance_valid(_doors):
				restored=_doors.retry_shared_edit(collection,record.payload,state)
			if not restored.ok:_refuse("Native static-model installation refused: "+String(restored.reason));return
			_installing.merge({"bounds":collection.global_transform*restored.bounds,"model":true},true)
func _refuse(reason:String)->void:
	if _failed:return
	_failed=true;failed.emit(reason)
func end()->void:
	resetting=false
	_structure_capture.clear();_publication_cursors.clear();last_structure_order=0
	if is_instance_valid(_doors):
		if _doors.motion_changed.is_connected(_motion_published):_doors.motion_changed.disconnect(_motion_published)
		_doors.set_shared(false)
	_doors=null
	var scene:Node=_world()
	var trees:Node=_trees.get_ref() if _trees!=null else null
	if trees!=null and trees.roots_changed.is_connected(_trees_published):trees.roots_changed.disconnect(_trees_published)
	_trees=null
	var blocks:Node3D=_blocks.get_ref() if _blocks!=null else null
	if blocks!=null and blocks.cells_changed.is_connected(_blocks_published):blocks.cells_changed.disconnect(_blocks_published)
	_blocks=null
	var ground:Node3D=_ground.get_ref() if _ground!=null else null
	if ground!=null and ground.edits_changed.is_connected(_ground_published):ground.edits_changed.disconnect(_ground_published)
	_ground=null
	if scene!=null:
		scene.lakes.replay_waiting=false
		if scene.terrain.region_changed.is_connected(_published):scene.terrain.region_changed.disconnect(_published)
		if scene.terrain.edit_admission==_admit_edit:scene.terrain.edit_admission=_prior_edit_admission
		scene.terrain.backend.capture_replay=false;scene.lakes.water.set_replay_capture(false)
		# A downloaded view remains a projection until its scene is destroyed.
		# Stopping its connection must never resume local quantity simulation.
		if _authority:scene.lakes.session_projection=false
	for job:PackJob in _jobs:
		if job.task>=0:WorkerThreadPool.wait_for_task_completion(job.task)
	_jobs.clear();_commits.clear();_installing.clear();_through=-1;_waiting=""
	for key:String in _models:
		var collection:Node3D=_models[key].get_ref()
		if is_instance_valid(collection) and collection.obstacles_changed.is_connected(_model_published.bind(key)):collection.obstacles_changed.disconnect(_model_published.bind(key))
	_models.clear();_model_revisions.clear();_model_products.clear()
	_pending_tree_ids.clear();_pending_ground_ids.clear();_pending_ground_bounds=AABB()
	_capture_order=0
	if _native!=null:_native.close();_native=null
	_journal=null;_scene=null
	_prior_edit_admission=Callable()
