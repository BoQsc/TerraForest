# SPDX-License-Identifier: 0BSD
extends RefCounted
# Bounded scene lifecycle only; spatial selection and driving remain native.
const CAPACITY:=4
signal body_retired(identity: int, body: RigidBody3D)
signal stage_measured(label: String, milliseconds: float)
var owner: Node
var parent: Node3D
var queries: RefCounted
var legacy_world: Node
var paused: Callable
var _closed := false
var residents: Dictionary={}
var bodies: Array[RigidBody3D]=[]
var timer:=0.0
var status: Dictionary={}
var parked_view: Node3D
var parked_views: Dictionary = {}
var parked_status: Dictionary={}
func _init(session: Node, body_parent: Node3D, world_queries: RefCounted, legacy: Node = null) -> void:
	owner=session;parent=body_parent;queries=world_queries;legacy_world=legacy
func sync_records() -> bool:
	if _closed: return false
	for id: int in residents:
		var body: RigidBody3D=residents[id]
		if not is_instance_valid(body) or not owner.sync_body(id,body):return false
	return true
func retire(id: int) -> bool:
	if _closed or not residents.has(id) or owner.occupied_vehicle_ids().has(id): return false
	_retire(id)
	return true
func _retire(id: int) -> void:
	var body: RigidBody3D=residents[id]
	if not is_instance_valid(body): residents.erase(id); return
	owner.adapter(body).controls(body,false);body.freeze=true;body.set_physics_process(false)
	body.collision_layer=0;body.collision_mask=0;body.hide();residents.erase(id)
	body_retired.emit(id,body)
func reset() -> void:
	if _closed or not owner.occupied_vehicle_ids().is_empty(): return
	for view: Node3D in parked_views.values(): view.refresh(Vector3(NAN,0,0),0,PackedInt64Array(),1)
	for id: int in residents.keys():retire(id)
	timer=0
func admit(id: int,requested:bool=false) -> bool:
	if _closed: return false
	if residents.has(id):return true
	var record: Dictionary=owner.fleet.get_record(id)
	if not record.present or not owner.packs.vehicles.has(record.kind):return false
	var pose: Transform3D=record.pose
	if not requested and not queries.collision_ready(AABB(pose.origin-Vector3(3.25,1,3.25),Vector3(6.5,3,6.5))):return false
	var body: RigidBody3D
	for candidate in bodies:
		if not residents.values().has(candidate) and owner.kind_of(candidate)==record.kind:body=candidate;break
	if body==null:
		if not owner.scene_ready(record.kind) or not reserve_body_slot():return false
		body=owner.create_body(parent,pose,record.kind,record.state,queries,legacy_world)
		if body==null:return false
		bodies.append(body)
	else:
		if not owner.adapter(body).restore_state(body,record.state):return false
		owner.adapter(body).restore_parked(body,pose)
	body.collision_layer=4;body.collision_mask=15
	body.show();residents[id]=body
	if not parked_views.has(record.kind):prepare_parked_view(body)
	return true
func reserve_body_slot() -> bool:
	if bodies.size()<CAPACITY:return true
	for body: RigidBody3D in bodies:
		if not residents.values().has(body):
			bodies.erase(body);body.free();return true
	return false
func parked_identity(collider: Object, rid: RID) -> int:
	for view: Node3D in parked_views.values():
		if collider==view:return view.identity_for_body(rid)
	return 0
func _stage(label:String,started:int)->void:
	stage_measured.emit(label,(Time.get_ticks_usec()-started)/1000.0)
func prepare_parked_view(body: RigidBody3D) -> void:
	if _closed: return
	var measured:=Time.get_ticks_usec()
	var parts: Array=[]
	var collision_only: bool = owner.packs.collision_only
	var inverse: Transform3D=body.global_transform.affine_inverse()
	if not collision_only:
		for node: MeshInstance3D in body.find_children("*","MeshInstance3D",true,false):
			if node.mesh!=null and node.is_visible_in_tree():parts.append({"mesh":node.mesh,"transform":inverse*node.global_transform,"material":node.material_override})
	var view: Node3D=ClassDB.instantiate("NativeParkedVehicleRenderer");parent.add_child(view)
	var chassis: CollisionShape3D=owner.adapter(body).collision(body)
	var kind: String=owner.kind_of(body)
	var ready := false
	if collision_only:
		ready = chassis != null and view.configure_collision_only(owner.fleet,64,kind,chassis.shape,inverse*chassis.global_transform)
		_stage("vehicle prototype collision",measured)
	else:
		_stage("vehicle prototype collect",measured);measured=Time.get_ticks_usec()
		var distant_parts:Array=owner.adapter(body).parked_render_parts(body,parts)
		_stage("vehicle prototype distant parts",measured);measured=Time.get_ticks_usec()
		var configured:bool=chassis!=null and view.configure(owner.fleet,parts,64,kind)
		_stage("vehicle prototype native configure",measured);measured=Time.get_ticks_usec()
		var collision_ready:bool=configured and view.configure_collision(chassis.shape,body.global_transform.affine_inverse()*chassis.global_transform)
		_stage("vehicle prototype collision",measured);measured=Time.get_ticks_usec()
		ready=collision_ready and view.enable_horizon(distant_parts)
		_stage("vehicle prototype horizon",measured)
	if not ready:parked_status={"ok":false,"reason":"prototype_configuration","parts":parts.size()};view.free();return
	parked_views[kind]=view
	if kind==owner.Packs.DEFAULT:parked_view=view
func prepare_from_saved() -> bool:
	if _closed: return false
	for kind:String in owner.packs.vehicles:
		var id:int=owner.fleet.first_of_kind(kind)
		if id==0:continue
		var record: Dictionary=owner.fleet.get_record(id)
		if not owner.packs.vehicles.has(record.kind) or parked_views.has(record.kind):continue
		if not owner.scene_ready(record.kind):
			if owner.packs.unavailable(record.kind):parked_status={"ok":false,"reason":"provider_unavailable","kind":record.kind}
			return false
		for template: RigidBody3D in bodies:
			if owner.kind_of(template)!=record.kind:continue
			var was_visible:=template.visible
			if not owner.packs.collision_only:template.show()
			prepare_parked_view(template)
			template.visible=was_visible
			return parked_views.has(record.kind)
		if not reserve_body_slot():return true
		var template: RigidBody3D=owner.create_body(parent,record.pose,record.kind,record.state,queries,legacy_world)
		if template != null:
			template.collision_layer=0;template.collision_mask=0;template.hide();bodies.append(template)
		return false # Prototype batches are built on a subsequent activation tick.
	return true
func coverage_status()->Dictionary:
	if _closed: return {"ready":false,"reason":"closed"}
	var state:Dictionary={"ready":true,"rendered":0,"pages":0,"pending_changes":0,"pending_pages":0,"instance_capacity_bytes":0}
	for kind:String in owner.packs.vehicles:
		if owner.fleet.first_of_kind(kind)!=0 and not parked_views.has(kind):state.ready=false
	for view:Node3D in parked_views.values():
		var result:Dictionary=view.horizon_statistics()
		state.ready=state.ready and result.get("ready",false)
		for field:String in ["rendered","pages","pending_changes","pending_pages","instance_capacity_bytes"]:state[field]+=result.get(field,0)
	return state
func refresh_parked(focus: Vector3) -> void:
	if _closed: return
	var rendered:=0;var uploaded:=0;var identities:=PackedInt64Array();var okay:=true
	for view: Node3D in parked_views.values():
		var result: Dictionary=view.refresh(focus,128,PackedInt64Array(residents.keys()),4096)
		okay=okay and result.ok;rendered+=result.rendered;uploaded+=result.upload_bytes
		identities.append_array(result.get("ids",PackedInt64Array()))
	parked_status={"ok":okay,"rendered":rendered,"upload_bytes":uploaded,"ids":identities}
func place(pose: Transform3D) -> String:
	if _closed: return "Vehicle service is closed"
	if residents.size()>=CAPACITY:return "Nearby vehicle capacity reached; move farther before placing another."
	var nearby: Dictionary=owner.fleet.query_near(pose.origin,7,256,4096)
	if not nearby.ok or not nearby.complete or nearby.get("truncated",false):return "Vehicle occupancy query is incomplete."
	for identity: int in nearby.ids:
		var parked: Vector3=owner.fleet.get_record(identity).pose.origin
		if AABB(parked-Vector3(3.25,1,3.25),Vector3(6.5,3,6.5)).has_point(pose.origin):return "Another saved vehicle occupies this area."
	var id: int=owner.fleet.spawn(pose)
	if id==0:return "Vehicle storage rejected placement."
	if not admit(id):owner.fleet.remove(id);return "Vehicle activation unavailable."
	owner.last_spawn_identity=id
	return "Vehicle placed · E nearby to enter · F5 saves world"
func place_requested(reference:Vector3,focus:Vector3,pose:Transform3D,kind: String= "terraforest.ranger.v1")->String:
	if _closed: return "Vehicle service is closed"
	# Only fresh developer placements can adapt the ground-based candidate.
	# Admission and reactivation always use the fleet's recorded transform.
	var provider: RefCounted = owner.packs.preparation.get(kind)
	if provider!=null and provider.has_method("requested_spawn_pose"):
		pose=provider.requested_spawn_pose(pose,queries)
	if residents.size()>=CAPACITY:
		var retired:=0;var farthest:=-1.0
		var occupied:PackedInt64Array=owner.pinned_vehicle_ids(false)
		for id:int in residents:
			if occupied.has(id):continue
			var distance:float=residents[id].global_position.distance_squared_to(reference)
			if distance>farthest:retired=id;farthest=distance
		if retired>0:
			if not owner.sync_body(retired,residents[retired]):return "Vehicle state could not be saved"
			retire(retired)
	var id:int=owner.fleet.spawn_module(pose,kind)
	if id==0:return "Vehicle storage could not create the vehicle"
	if not admit(id,true):owner.fleet.remove(id);return "Vehicle model could not be created"
	owner.last_spawn_identity=id;refresh_parked(focus)
	return "Vehicle spawned nearby"
func select_for_entry(point: Vector3,focus: Vector3,expected:int=0) -> int:
	if _closed: return -1
	if parked_views.is_empty():
		timer=0;return 0
	var query: Dictionary=owner.fleet.query_near(point,3.5,1,4096)
	if expected>0:
		var record:Dictionary=owner.fleet.get_record(expected)
		query={"ok":record.present,"complete":true,"ids":PackedInt64Array([expected]) if record.present and record.pose.origin.distance_to(point)<=3.5 else PackedInt64Array()}
	if query.ok and query.complete and not query.ids.is_empty() and not residents.has(query.ids[0]):
		if sync_records():
			if residents.size()>=CAPACITY:
				var farthest:=0;var distance:=-1.0
				var occupied:PackedInt64Array=owner.pinned_vehicle_ids()
				for id: int in residents:
					if occupied.has(id):continue
					var candidate: float=residents[id].global_position.distance_squared_to(point)
					if candidate>distance:distance=candidate;farthest=id
				if farthest==0:return -1
				retire(farthest)
			admit(query.ids[0]);refresh_parked(focus)
	var nearest:=3.5;var chosen:=0
	for id: int in residents:
		if expected>0 and id!=expected:continue
		var distance: float=residents[id].global_position.distance_to(point)
		if distance<nearest or (is_equal_approx(distance,nearest) and (chosen==0 or id<chosen)):nearest=distance;chosen=id
	return chosen
func overlaps_edit(bounds: AABB) -> bool:
	if _closed: return true
	var radius: float=bounds.size.length()*0.5+5
	if radius>128:return owner.fleet.statistics().records>0
	var result: Dictionary=owner.fleet.query_near(bounds.get_center(),radius,256,4096)
	if not result.ok or not result.complete or result.get("truncated",false):return true
	for id: int in result.ids:
		var p: Vector3=residents[id].global_position if residents.has(id) else owner.fleet.get_record(id).pose.origin
		if AABB(p-Vector3(3.25,1,3.25),Vector3(6.5,3,6.5)).intersects(bounds):return true
	return false
func update(focus: Vector3,delta: float) -> void:
	if _closed or (paused.is_valid() and paused.call()):return
	timer-=delta
	if timer>0:return
	timer=0.2
	if not sync_records():status={"ok":false,"reason":"invalid_live_pose"};return
	if not prepare_from_saved():return
	status=owner.fleet.query_near(focus,64,256,4096)
	if not status.ok or not status.complete:return
	var wanted:=PackedInt64Array()
	for identity: int in status.ids:
		if owner.packs.vehicles.has(owner.fleet.get_record(identity).kind):wanted.append(identity)
		if wanted.size()>=CAPACITY:break
	var pinned:PackedInt64Array=owner.pinned_vehicle_ids()
	for id:int in pinned:
		if wanted.has(id):continue
		if wanted.size()>=CAPACITY:
			for index in range(wanted.size()-1,-1,-1):
				if not pinned.has(wanted[index]):wanted.remove_at(index);break
		if wanted.size()<CAPACITY:wanted.append(id)
	for id: int in residents.keys():
		if not wanted.has(id):retire(id)
	# At most one expensive model instantiation/admission per selection tick.
	for id: int in wanted:
		if not residents.has(id):admit(id);break
	refresh_parked(focus)

func close() -> void:
	if _closed: return
	_closed = true
	for identity: int in residents.keys(): _retire(identity)
	for view: Node3D in parked_views.values():
		if not is_instance_valid(view): continue
		view.refresh(Vector3(NAN,0,0),0,PackedInt64Array(),1)
		view.hide(); view.process_mode = Node.PROCESS_MODE_DISABLED; view.queue_free()
	for body: RigidBody3D in bodies:
		if is_instance_valid(body): body.queue_free()
	parked_views.clear(); parked_view = null; bodies.clear()

## Called only after host quiescence, or during unconditional world teardown.
## Native records are retained; release only this kind's scene/collider views.
func drop_kinds(kinds: Dictionary) -> void:
	if _closed or kinds.is_empty(): return
	for id: int in residents.keys():
		if kinds.has(owner.kind_of(residents[id])):
			owner.forget_vehicle_seats(id); _retire(id)
	for kind: String in parked_views.keys():
		if not kinds.has(kind): continue
		var view: Node3D = parked_views[kind]
		if parked_view==view: parked_view=null
		parked_views.erase(kind); view.free()
	for body: RigidBody3D in bodies.duplicate():
		if kinds.has(owner.kind_of(body)): bodies.erase(body); body.free()
	timer=0
