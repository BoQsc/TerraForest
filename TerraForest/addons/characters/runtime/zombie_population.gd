extends RefCounted

const RADIUS := 88.0
var game: Node
var host: Node3D
var store: RefCounted
const Styles=preload("zombie_style.gd")
var styles:=Styles.new()
var last_focus := Vector3.INF
var queue: Array = []
var sampling: Array = []
var sampled := false
var token := -320000
var waiting := false
var cursor := 0
var examined := 0
var admitted := 0
var capacity_deferred := 0
var admission_at_capacity:Callable
var began := 0
var failure := ""
var initial_complete := false
# This owner spans synchronous admissions during world loading only.
var load_inputs:RefCounted
var admission_trace:Array[Dictionary]=[]
# Original cooperative admission: SPDX-License-Identifier: 0BSD.
var pending:Dictionary={}
const PREPARE_BUDGET_US:=750
var _prepare_frame:=-1
var profiling_enabled:=false
var work_profile:Dictionary={}
var work_frame:=-1

func _profile_begin()->int:
	return Time.get_ticks_usec() if profiling_enabled else 0

func _profile_end(label:String,started:int)->void:
	if profiling_enabled:work_profile[label]=int(work_profile.get(label,0))+Time.get_ticks_usec()-started

func prepare(owner_game: Node, owner_host: Node3D, persistence: RefCounted) -> bool:
	game = owner_game; host = owner_host
	store = ClassDB.instantiate("NativeZombiePopulation")
	game.terrain.surface_batch_ready.connect(_surface_ready)
	var components:Array[Dictionary]=[
		{"name":"zombie_population_v1","capture":capture,"restore":restore,"validator":store,"empty":PackedByteArray()},
		{"name":"zombie_profiles_v1","capture":styles.capture,"restore":styles.restore,"validator":styles,"empty":PackedByteArray()}
	]
	return persistence.register_components(components)

func reset_stream() -> void:
	load_inputs=null
	_discard_pending()
	token -= 1; waiting = false; sampled = false
	queue.clear(); sampling.clear(); cursor = 0; examined = 0; admitted = 0; capacity_deferred = 0
	last_focus = Vector3.INF; initial_complete = false; failure = ""

func sync(zombie: Node3D) -> void:
	var identity: int = zombie.get_meta("world_zombie_id", 0)
	if identity == 0 or store.resident(identity).get("state", 2) >= 2:return
	if not store.update_resident(identity, zombie.global_position, zombie.global_rotation.y, zombie.anatomy.capture_vitals(),host.capture_sleep(zombie)):
		failure = "Cannot save world zombie %d" % identity
		push_error(failure)
	else:
		if zombie.revision_id==Styles.Current.REVISION:styles.set_injury(identity,zombie.injury_bits() if zombie.alive else 0)
		game.terrain.changed_since_save = true

func capture() -> PackedByteArray:
	for zombie in host.residents:
		if is_instance_valid(zombie):sync(zombie)
	if not failure.is_empty():return PackedByteArray([255])
	return store.capture_snapshot()

func restore(bytes: PackedByteArray) -> bool:
	if not store.validate_snapshot(bytes):return false
	host.clear(); reset_stream()
	return store.restore_snapshot(bytes)

func status() -> Dictionary:
	return {"world":store.statistics(), "active":host.residents.size(), "sample_pending":waiting, "candidates":queue.size(), "examined":examined, "admitted":admitted, "capacity_deferred":capacity_deferred, "ready":initial_complete, "failure":failure}

func busy() -> bool:
	return host.population_enabled and last_focus.is_finite() and (not sampled or cursor < queue.size() or not pending.is_empty())

func advance(focus: Vector3, during_loading: bool) -> bool:
	if profiling_enabled and work_frame!=Engine.get_process_frames():
		work_frame=Engine.get_process_frames();work_profile.clear()
	var started:=_profile_begin()
	if not during_loading:load_inputs=null
	var result:=_advance(focus,during_loading)
	if result or not failure.is_empty():load_inputs=null
	_profile_end("total",started)
	return result

func _advance(focus: Vector3, during_loading: bool) -> bool:
	if not host.enabled or not host.population_enabled:return true
	if not failure.is_empty():
		game.terrain.latest_error = failure
		return false
	if not store.initialize(game.terrain.backend.world_seed, game._initial_generation_spawn):
		failure = "Zombie population does not match this world seed"
		return false
	if not last_focus.is_finite() or focus.distance_to(last_focus) >= 16.0:
		var phase:=_profile_begin()
		_discard_pending()
		for zombie in host.residents:
			if is_instance_valid(zombie):sync(zombie)
		_profile_end("rescan sync",phase);phase=_profile_begin()
		token -= 1; waiting = false; sampled = false
		initial_complete = false
		last_focus = focus; queue = store.nearby(focus, RADIUS)
		_profile_end("nearby query",phase);phase=_profile_begin()
		# Mines and larger-building groups share the existing sixteen-body pool.
		# Ordinary surface admission stays six; dormant residents remain persistent.
		host.residency_limit=host.ENCOUNTER_LIMIT if queue.any(func(row:Dictionary):return (int(row.anchor)&((1<<42)|(1<<41)))!=0) else host.LIMIT
		queue=queue.filter(func(record:Dictionary):return record.anchor!=0)+queue.filter(func(record:Dictionary):return record.anchor==0)
		cursor = 0; examined = 0; admitted = 0; capacity_deferred = 0; began = Time.get_ticks_msec()
		game.terrain.changed_since_save = true
		_profile_end("queue ordering",phase)
	if not pending.is_empty():
		var actor:CharacterBody3D=pending.zombie
		var before:Dictionary=actor.initialization_us.duplicate() if profiling_enabled else {}
		var phase:=_profile_begin()
		var result:=_advance_pending(focus,during_loading)
		_profile_end("pending admission",phase)
		if profiling_enabled and is_instance_valid(actor):
			for label:String in actor.initialization_us:
				if label in ["scene","max slice"]:continue
				var difference:int=int(actor.initialization_us[label])-int(before.get(label,0))
				if difference:work_profile["configuration "+label]=int(work_profile.get("configuration "+label,0))+difference
		return result
	if not sampled:
		if waiting:return false
		var phase:=_profile_begin()
		sampling = queue.duplicate(true)
		var points := PackedVector3Array()
		for record: Dictionary in sampling:points.append(record.position)
		if points.is_empty():sampled = true
		elif game.terrain.request_surface_batch(points, token):waiting = true
		_profile_end("request surface samples",phase)
		return false
	if cursor >= queue.size():
		cursor = queue.size()
		initial_complete = true
		return true
	var record: Dictionary = queue[cursor]
	var point: Vector3 = record.position
	for zombie in host.residents:
		if is_instance_valid(zombie) and zombie.get_meta("world_zombie_id", 0) == record.id:
			cursor += 1; examined += 1
			return false
	if record.state >= 2 or not point.is_finite():
		cursor += 1; examined += 1
		return false
	if point.distance_to(focus) > 94.0:
		cursor += 1; examined += 1
		return false
	var offset := point - focus; offset.y = 0
	var authored:bool=record.anchor!=0
	if not during_loading:
		var phase:=_profile_begin()
		var visible:bool=host.spawn_visible.is_valid() and host.spawn_visible.call(point+Vector3.UP)
		# Nearby indoor residents can enter only behind complete opaque cover.
		# A distance-only rejection could leave an approached building empty.
		var rejected:bool=(authored and (offset.length()<8.0 or visible) and not _occluded(point)) or (not authored and (offset.length()<40.0 or visible))
		_profile_end("visibility admission",phase)
		if rejected:
			cursor+=1;examined+=1;return false
	var replacement:=-1
	if host.residents.size()>=host.residency_limit:
		var farthest:=maxf(32.,offset.length()+8.)
		if authored:
			for index in host.residents.size():
				var resident:Node3D=host.residents[index]
				if not resident.alive or host.awareness.status(resident.get_instance_id()).state not in ["idle","wander","sleeping"]:continue
				var distance:=resident.global_position.distance_to(focus)
				if distance>farthest and host.spawn_visible.is_valid() and not host.spawn_visible.call(resident.global_position+Vector3.UP):replacement=index;farthest=distance
		if replacement<0:cursor+=1;examined+=1;return false
	var interest_started:=_profile_begin()
	var interest := PackedVector3Array([point])
	for zombie in host.residents:
		if is_instance_valid(zombie):interest.append(zombie.global_position)
	if host.navigation_interest.is_valid():host.navigation_interest.call(interest)
	_profile_end("collision interest",interest_started)
	var required_bounds:AABB=host.admission_bounds(point,not record.sleep.is_empty(),authored)
	var readiness_started:=_profile_begin()
	var ready:bool=host.readiness.call(required_bounds)
	_profile_end("admission readiness",readiness_started)
	if not ready:
		# Player collision wins a full proxy budget. Keep this identity dormant
		# for the next focus scan without evicting an existing resident.
		if admission_at_capacity.is_valid() and admission_at_capacity.call(point,required_bounds):
			cursor+=1;examined+=1;capacity_deferred+=1
			return false
		if Time.get_ticks_msec() - began < 12000:return false
		if not during_loading:
			cursor += 1; examined += 1
			return false
		failure = "Zombie residency timed out waiting for terrain/object collision"
		return false
	cursor += 1; examined += 1
	if replacement>=0:
		var retire_started:=_profile_begin();host._retire(replacement);_profile_end("replace resident",retire_started)
	var phase:=_profile_begin()
	if during_loading and load_inputs==null:
		load_inputs=preload("res://addons/characters/runtime/zombie.gd").LoadInputs.new()
	var zombie: CharacterBody3D = host.spawn_at(point,not record.sleep.is_empty(),authored,record.id,game.terrain.backend.world_seed,not during_loading)
	_profile_end("spawn",phase)
	if zombie==null:return false
	if not during_loading:
		pending={"zombie":zombie,"record":record,"point":point}
		return false
	return _finish_admission(zombie,record,during_loading)

func _discard_pending()->void:
	if not pending.is_empty() and is_instance_valid(pending.zombie):pending.zombie.queue_free()
	pending.clear()

func _advance_pending(focus:Vector3,during_loading:bool)->bool:
	var zombie:CharacterBody3D=pending.zombie
	var record:Dictionary=pending.record
	var point:Vector3=pending.point
	var authored:bool=record.anchor!=0
	var required_bounds:AABB=host.admission_bounds(point,not record.sleep.is_empty(),authored)
	var readiness_started:=_profile_begin()
	var rejected:bool=point.distance_to(focus)>94.0 or host.residents.size()>=host.residency_limit or not host.readiness.call(required_bounds)
	_profile_end("pending readiness",readiness_started)
	if rejected:
		_discard_pending();return false
	# Keep cooperative construction to one slice per displayed frame even
	# when the engine runs several simulation ticks to catch up. Readiness
	# and cancellation still run on every tick before this admission gate.
	var frame:=Engine.get_process_frames()
	if _prepare_frame==frame:return false
	_prepare_frame=frame
	var prepare_started:=_profile_begin()
	var prepared:bool=zombie.prepare_configuration_step(PREPARE_BUDGET_US)
	_profile_end("configuration slice",prepare_started)
	if not prepared:
		if zombie.configuration_failed:_discard_pending()
		return false
	# Preparation never grants visibility or movement. Recheck the original
	# admission policy after yielding before publishing this resident.
	var visibility_started:=_profile_begin()
	var offset:=point-focus;offset.y=0
	var visible:bool=host.spawn_visible.is_valid() and host.spawn_visible.call(point+Vector3.UP)
	rejected=not during_loading and ((authored and (offset.length()<8.0 or visible) and not _occluded(point)) or (not authored and (offset.length()<40.0 or visible)))
	_profile_end("pending visibility",visibility_started)
	if rejected:
		_discard_pending();return false
	var support_started:=_profile_begin()
	var supported:Vector3=host.supported_resident_point(point,record.sleep.is_empty()) if not record.sleep.is_empty() or authored else host.supported_point(point)
	_profile_end("support recheck",support_started)
	var phase:=_profile_begin()
	var finished:bool=supported.is_finite() and host.finish_spawn(zombie,record.id,game.terrain.backend.world_seed)
	_profile_end("publish resident",phase)
	if not finished:
		_discard_pending();return false
	if record.sleep.is_empty():zombie.global_position=supported
	pending.clear()
	return _finish_admission(zombie,record,during_loading)

func _finish_admission(zombie:CharacterBody3D,record:Dictionary,during_loading:bool)->bool:
	var phase:=_profile_begin()
	if host.profiling_enabled and admission_trace.size()<512:
		admission_trace.append({"id":record.id,"point":zombie.global_position,"loading":during_loading,"authored":record.anchor!=0,"sleeping":not record.sleep.is_empty(),"admitted":true,"full_coverage":host.readiness.call(host.admission_bounds(zombie.global_position,not record.sleep.is_empty(),record.anchor!=0)),"initialization_us":zombie.initialization_us.duplicate()})
	zombie.global_rotation.y = record.yaw
	var descriptor:Dictionary=store.encounter(record.id)
	# Authored sleeper identity survives after its transient waking bytes are cleared.
	descriptor["ambusher"]=record.anchor!=0
	if not host.configure_encounter(zombie,descriptor):
		failure = "Cannot configure zombie encounter %d" % record.id
		host._retire(host.residents.find(zombie))
		return false
	_profile_end("configure encounter",phase);phase=_profile_begin()
	if not record.vitals.is_empty() and not zombie.restore_population_vitals(record.vitals):
		failure = "Invalid saved zombie health for resident %d" % record.id
		host._retire(host.residents.find(zombie))
		return false
	if zombie.revision_id==Styles.Current.REVISION and styles.injuries.has(record.id):
		zombie.restore_injury_bits(styles.injuries[record.id])
	if not host.restore_sleep(zombie,record.sleep):
		host._retire(host.residents.find(zombie))
		return false
	_profile_end("restore vitals and sleep",phase);phase=_profile_begin()
	zombie.set_meta("world_zombie_id", record.id)
	zombie.died.connect(func():sync(zombie);last_focus=Vector3.INF)
	zombie.set_simulation_available(not during_loading)
	zombie.set_behavior(not during_loading)
	zombie.show()
	sync(zombie); admitted += 1
	_profile_end("activate and sync",phase)
	return false

func _occluded(point:Vector3)->bool:
	var camera:Camera3D=game.get_viewport().get_camera_3d()
	if camera==null:return false
	var eye:Vector3=camera.global_position
	var query:=PhysicsRayQueryParameters3D.new();query.from=eye;query.collision_mask=1|2|4;query.exclude=[game.player.get_rid()]
	for height in [.15,.9,1.8]:
		for side in [-1.,0.,1.]:
			for depth in [-1.,0.,1.]:
				query.to=point+Vector3(side*1.5,height,depth*1.5)
				if game.get_world_3d().direct_space_state.intersect_ray(query).is_empty():return false
	return true

func _surface_ready(received_token: int, points: PackedVector3Array, normals: PackedVector3Array, epoch: int, revision: int) -> void:
	if not waiting or received_token != token:return
	waiting = false
	if epoch != game.terrain.epoch or revision != game.terrain.published_revision:return
	if points.size() != sampling.size() or normals.size() != sampling.size():
		failure = "Zombie terrain sampling failed"
		return
	for index in sampling.size():
		var record: Dictionary = sampling[index]
		if record.state != 0:continue
		if not points[index].is_finite() or normals[index].y < 0.85 or (host.water_depth.is_valid() and host.water_depth.call(points[index] + Vector3.UP * 0.5) > 0.0):
			store.exclude(record.id); record.state = 3
		else:record.position = points[index]
	queue = sampling; sampled = true
