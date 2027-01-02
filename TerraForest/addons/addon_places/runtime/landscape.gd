# SPDX-License-Identifier: 0BSD
extends Node3D
## Place-owned ground cover. Geometry, wind and distance rules are the same
## as wild plants. Placement is ephemeral and always follows the live field.

const Assets=preload("res://addons/volumetric_terrain/runtime_assets.gd")
const Tokens=preload("res://addons/volumetric_terrain/surface_tokens.gd")
# Default winding trail design coordinates are relative to its pad exit.
const TRAIL_ZERO=27.0
var spec:Dictionary
var profile:Array
var sheet:Resource
var layer_prefix:="plot_"
var exit_z:float
var plot:AABB

func configure(site:Script,planting:Resource)->void:
	spec=site.DATA
	profile=site.PROFILE
	sheet=planting
	exit_z=profile[8]
	var b:Array=spec.landscape.bounds
	plot=AABB(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]))

const INACTIVE:=Vector3(-2048,0,-2048)
var cover:Node3D
var terrain:Node3D
var frame:Transform3D
var bounds:AABB
var source:Shader
var finish:Shader
var road_access:=false
const DRIVE_SAMPLES:=45
const FAST_SURVEYS:=12
const MAX_SURVEY_RETRIES:=32
var road_edge:=Vector3.ZERO
var road_problem:=""
var survey_usec:=0
var survey_count:=0
var road_pending:=false
var drive_index:RefCounted
var retries:=0
var survey_serial:=0
var path_checked:=0
var path_cleared:=0
var path_usec:=0
var ready_for_view:=false
var places:=PackedVector3Array()
var samples:=PackedVector3Array()
var contacts:RefCounted
var foliage:RefCounted
var lower:Dictionary={}
var published:Dictionary={}
var patches:Dictionary={}
var population:Dictionary={}
var update_usec:=0
var max_update_usec:=0
var cursor:=0
var token:=-1
var checks:=0
var placed:=0
var setup_usec:=0
var surface_usec:=0
var worker_usec:=0
var publish_usec:=0
var request_usec:=0
var max_callback_usec:=0
var wait_time:=0.0

func _ready()->void:
	cover=get_parent()
	terrain=cover.terrain
	contacts=ClassDB.instantiate("NativePlaceGrounds")
	cover.retain_plant_tiers=ClassDB.class_exists("NativePlaceFoliage")
	terrain.reload_started.connect(_reset)
	cover.road_regions.plan_changed.connect(_reset.unbind(1))
	terrain.region_changed.connect(_refresh)
	cover.structures.vegetation_changed.connect(_refresh)
	terrain.density_batch_ready.connect(_contact)

func _reset()->void:
	survey_serial+=1
	road_pending=false
	retries=0
	road_problem=""
	_set_access(false)
	if spec.landscape.finish and finish!=null:terrain.material.set_shader_parameter(layer_prefix+"origin",INACTIVE)
	finish=null
	bounds=AABB()
	places.clear()
	foliage=null
	for kind:int in patches.keys():_retire(kind)
	published.clear()
	population.clear()
	placed=0
	wait_time=0.0
	_refresh(AABB())

func _refresh(change:AABB,_revision:int=0)->void:
	if change.has_volume():
		if not bounds.has_volume():return
		# Changes near the road only affect the appearance of the path.
		# Never rebuild the site plants in response to a verge edit.
		var driveway:bool=spec.landscape.get("driveway",false)
		var half:float=profile[10] if driveway else 2.
		if (spec.landscape.trail or driveway) and finish!=null and (frame*AABB(Vector3(-half,-4,exit_z),Vector3(2*half,8,23))).intersects(change):
			_set_access(_road_access())
			if spec.landscape.finish:_bind_road()
		if not bounds.intersects(change):return
	if finish!=null and spec.landscape.get("native_only",false):return
	# Only reset the pending survey. The live batches and camera tracking
	# stay in service until a complete, current set of contacts replaces them.
	token=-1
	cursor=0
	checks=0
	surface_usec=0
	worker_usec=0
	request_usec=0
	publish_usec=0
	max_callback_usec=0
	samples.clear()
	contacts.restart()
	update_usec=0
	max_update_usec=0
	ready_for_view=false
	set_process(true)

func _locate()->bool:
	var gate:Vector3=cover.road_regions.get_place_position(spec.marker)
	if not gate.is_finite():
		set_process(false)
		return false
	# Recover the local axes from an existing, streamed attachment. Both
	# marker and attachment already account for half-cell rotation pivots.
	for kind:String in spec.landscape.anchors:
		var batch:Node3D=cover.structures.model(kind if "/" in kind else spec.key+"/"+kind+"/v1")
		if batch==null:continue
		for id:int in batch.get_ids():
			var a:PackedFloat32Array=batch.get_instance(id)
			if a.size()!=12:continue
			var offset:=gate-Vector3(a[3],a[7],a[11])
			var forward:=Vector3(signf(offset.x),0,0) if absf(offset.x)>absf(offset.z) else Vector3(0,0,signf(offset.z))
			if offset.dot(forward)>maxf(absf(plot.position.z),absf(plot.end.z))+absf(profile[7]):continue
			if offset.dot(forward)<spec.landscape.min_distance or absf(offset.dot(Vector3.UP.cross(forward)))>1.5:continue
			frame=Transform3D(Basis(Vector3.UP.cross(forward),Vector3.UP,forward),gate-forward*float(profile[7]))
			bounds=frame*plot
			return true
	return false

func _set_access(active:bool)->void:
	if road_access==active:return
	road_access=active
	var gate:=float(profile[7])
	if spec.landscape.get("driveway",false):
		var side:=float(profile[10])*1.6
		var bounds_local:=AABB(Vector3(-side,-4,gate-side),Vector3(side*2,8,exit_z+23.+side-gate))
		cover.reserve_path(frame*bounds_local,_driveway_mask,active,true)
		if not active:drive_index=null
		return
	if not spec.landscape.trail:return
	var path:=AABB(Vector3(-2.25,-4,gate),Vector3(4.5,8,exit_z+23.-gate))
	cover.reserve_path(frame*path,_assemble_path,active)

func _driveway_mask(poses:Array)->PackedByteArray:
	var start:=Time.get_ticks_usec()
	var mask:PackedByteArray=drive_index.placement_mask(poses,0.)
	path_checked+=mask.size()
	path_cleared+=mask.count(1)
	path_usec+=Time.get_ticks_usec()-start
	return mask

func _assemble_path(layers:Array)->Array:
	var start:=Time.get_ticks_usec()
	var local:=frame.translated_local(Vector3(0,0,exit_z-TRAIL_ZERO))
	var result:Dictionary=contacts.assemble_approach(local.affine_inverse(),layers,float(profile[7])-exit_z+TRAIL_ZERO)
	if not result.has("rows"):return []
	var count:Vector2i=result.counts
	path_checked+=count.x
	path_cleared+=count.y
	path_usec+=Time.get_ticks_usec()-start
	return result.rows

# Probe the existing native road and water masks once per relevant edit.
# Rows span the graded approach to its survey crossing, in local +Z.
static func driveway_edge(road:PackedByteArray,wet:PackedByteArray,clearance:PackedByteArray,end:float)->Dictionary:
	if road.size()!=3*DRIVE_SAMPLES or wet.size()!=road.size() or clearance.size()!=1:
		return {"reason":"incomplete corridor survey (road %d, water %d, structure %d)" % [road.size(),wet.size(),clearance.size()]}
	if clearance[0]!=0:return {"reason":"structure in driveway"}
	if wet.has(1):return {"reason":"water in driveway"}
	var edge:=Vector3.ZERO
	for lane in 3:
		var start:=lane*DRIVE_SAMPLES
		var first:=road.find(1,start)
		if first<start or first>=start+DRIVE_SAMPLES:
			return {"reason":"no road at lane "+str(lane)}
		var gap:=road.find(0,first)
		if first-start<=28 or (gap>=0 and gap<start+DRIVE_SAMPLES):
			return {"reason":"road crosses or leaves the approach at lane "+str(lane)}
		edge[lane]=end+float(first-start)*.5
	return {"edge":edge}

# Continue can leave the shared reader busy after the first three seconds.
# Slow down only for pending reads. Never accept an unanswered corridor.
static func driveway_retry_delay(state:String,attempt:int)->float:
	if state!="pending" or attempt>=MAX_SURVEY_RETRIES:return 0.
	return .25 if attempt<FAST_SURVEYS else 1.

func _retry_driveway(serial:int)->void:
	if serial!=survey_serial or finish==null or terrain.stopping:return
	_set_access(_survey_driveway())
	_bind_road()

func _survey_driveway()->bool:
	var start:=Time.get_ticks_usec()
	survey_serial+=1
	survey_count+=1
	road_pending=false
	var half:float=profile[10]
	var footprint:Array[Transform3D]=[frame.translated_local(Vector3(0,0,exit_z+11))]
	var clearance:PackedByteArray=cover.structures.overlap_mask(footprint,AABB(Vector3(-half,-3.6,-11),Vector3(2*half,7.2,22)))
	var delay:=driveway_retry_delay(cover.structures.exclusion_stats().state,retries) if clearance.is_empty() else 0.
	if delay>0.:
		road_pending=true
		retries+=1
		get_tree().create_timer(delay).timeout.connect(_retry_driveway.bind(survey_serial))
		survey_usec+=Time.get_ticks_usec()-start
		return false
	retries=0
	var probes:Array[Transform3D]=[]
	for x:float in [-half,0.,half]:
		for i in DRIVE_SAMPLES:
			probes.append(frame.translated_local(Vector3(x,0,exit_z+i*.5)))
	var result:=driveway_edge(cover.road_regions.placement_mask(probes,0.0),
			cover.water.placement_mask(probes),clearance,exit_z)
	road_edge=result.get("edge",Vector3.ZERO)
	var reason:String=result.get("reason","")
	if reason.is_empty() and drive_index==null:
		# Private spatial index for two exclusion capsules only. Never change
		# the published route graph, save records or the world's pavement.
		drive_index=ClassDB.instantiate("NativeGeneratedRegion")
		var join:=frame*Vector3(0,0,road_edge.y)
		var strips:=[{"a":frame*Vector3(0,0,profile[7]),"b":join,"width":half*2.15},
				{"a":frame*Vector3(0,0,road_edge.y-1.),"b":join,"width":half*3.1}]
		if not drive_index.set_plan(0,spec.minimum_generator,[],strips):
			drive_index=null
			reason="unable to register the driveway clearing"
	survey_usec+=Time.get_ticks_usec()-start
	if reason!=road_problem and not reason.is_empty():
		push_warning(spec.id+" | MISSING road connection | "+reason)
	road_problem=reason
	return reason.is_empty()

func _bind_road()->void:
	terrain.material.set_shader_parameter(layer_prefix+"access",road_access)
	if spec.landscape.get("driveway",false):
		terrain.material.set_shader_parameter(layer_prefix+"road",road_edge)
		terrain.material.set_shader_parameter(layer_prefix+"drive",Vector2(profile[7],profile[10]))

func _road_access()->bool:
	if spec.landscape.get("driveway",false):
		retries=0
		return _survey_driveway()
	if not spec.landscape.trail:return false
	# Query the actual registered corridor and clearance once per refresh.
	var crossing:=frame.translated_local(Vector3(0,0,exit_z+22))
	var near_edge:=frame.translated_local(Vector3(0,0,exit_z+14))
	var shoulder:=frame.translated_local(Vector3(0,0,exit_z+8))
	var route:Array[Transform3D]=[shoulder,near_edge,crossing]
	var lanes:PackedByteArray=cover.road_regions.placement_mask(route,0.0)
	if lanes.size()!=3 or lanes[0]!=0 or lanes[1]!=0 or lanes[2]!=1:return false
	var wet:PackedByteArray=cover.water.placement_mask(route)
	if wet.size()!=3 or wet.has(1):return false
	var footprint:Array[Transform3D]=[frame.translated_local(Vector3(0,0,exit_z+11))]
	var mask:PackedByteArray=cover.structures.overlap_mask(footprint,AABB(Vector3(-1.7,-3.6,-11),Vector3(3.4,7.2,22)))
	return mask.size()==1 and mask[0]==0

func _bank(i:int)->Vector4:
	return Vector4(profile[i],profile[i+1],profile[i+3],profile[i+6])

func configure_roots()->PackedVector3Array:
	return contacts.configure(frame,sheet,_bank(0),_bank(7))

func show_finish(active:bool)->void:
	# The base shader is needed only for a controlled comparison. Ordinary
	# activation sets the uniforms on the material prepared at world startup.
	visible=active
	if not spec.landscape.finish:return
	if not active:
		if source==null:source=Assets.load_terrain_shader()
		terrain.material.shader=source
		return
	if terrain.material.shader!=finish:terrain.material.shader=finish
	_bind_road()
	terrain.material.set_shader_parameter(layer_prefix+"origin",frame.origin)
	terrain.material.set_shader_parameter(layer_prefix+"forward",Vector2(frame.basis.z.x,frame.basis.z.z))
	# Same two level banks as the earthworks survey. Later profile rows
	# excavate rooms and must not carry turf down into a basement.
	terrain.material.set_shader_parameter(layer_prefix+"pad",_bank(0))
	terrain.material.set_shader_parameter(layer_prefix+"walk",_bank(7))

func _process(delta:float)->void:
	if foliage!=null:_view_update()
	if ready_for_view:return
	if not terrain.world_ready or terrain.stopping or terrain.pending_edit or token!=-1:return
	if finish==null:
		wait_time-=delta
		if wait_time>0.0:return
		wait_time=0.5
		var setup_start:=Time.get_ticks_usec()
		if not _locate():return
		_set_access(_road_access())
		finish=terrain.material.shader
		if spec.landscape.get("native_only",false):
			if not finish.code.contains("#define PLACE_GROUND"):
				push_error("Missing ground material for "+spec.id)
				set_process(false)
				return
			show_finish(true)
			setup_usec=Time.get_ticks_usec()-setup_start
			ready_for_view=true
			set_process(false)
			return
		places=configure_roots()
		if places.is_empty() or (spec.landscape.finish and not finish.code.contains("#define PLACE_GROUND")):
			push_error("Missing layout or ground material for "+spec.id)
			set_process(false)
			return
		show_finish(true)
		setup_usec=Time.get_ticks_usec()-setup_start
	if not cover.is_processing():return
	if cursor>=places.size():
		_publish()
		set_process(foliage!=null)
		return
	# One pending request at a time. A stale/rejected batch retries the
	# same roots and never advances the native cursor or spawns twice.
	var start:=Time.get_ticks_usec()
	if samples.is_empty():samples=contacts.samples()
	var next:int=Tokens.allocate()
	if terrain.request_interpolated_density_batch(samples,next):
		token=next
		checks+=1
	request_usec+=Time.get_ticks_usec()-start

func _contact(result:Dictionary)->void:
	if result.token!=token:return
	token=-1
	if result.status!="ok" or terrain.epoch!=result.epoch or terrain.density_revision!=result.revision or terrain.pending_edit:return
	var values:PackedFloat32Array=result.values
	if values.size()!=samples.size():return
	worker_usec+=result.worker_us
	var start:=Time.get_ticks_usec()
	var probes:Array[Transform3D]=contacts.contact(values)
	var blocked:PackedByteArray=cover.structures.overlap_mask(probes,AABB(Vector3(-.2,.03,-.2),Vector3(.4,.55,.4)))
	var roads:PackedByteArray=cover.road_regions.placement_mask(probes,.26)
	var water:PackedByteArray=cover.water.placement_mask(probes)
	var next:int=contacts.accept(blocked,roads,water)
	if next<=cursor:return
	cursor=next
	samples.clear()
	var elapsed:=Time.get_ticks_usec()-start
	surface_usec+=elapsed
	max_callback_usec=maxi(max_callback_usec,elapsed)

func _view_update()->void:
	if foliage==null or not visible or not is_instance_valid(cover.camera):return
	var metric:float=cover._lod_metric
	if metric<=0.0:return
	var start:=Time.get_ticks_usec()
	var camera:Camera3D=cover.camera
	if camera.global_position.distance_squared_to(frame.origin)>40000.0:return
	var changed:=false
	if foliage.has_method("view_focus") and camera.projection==Camera3D.PROJECTION_PERSPECTIVE and camera.h_offset==0 and camera.v_offset==0:
		var lens:=camera.get_camera_projection()
		changed=foliage.view_focus(camera.get_camera_transform(),metric,Vector2(lens.x.x,lens.y.y))
	else:
		changed=foliage.focus(camera.global_position,metric)
	if changed:
		var elapsed:=Time.get_ticks_usec()-start
		update_usec+=elapsed
		max_update_usec=maxi(max_update_usec,elapsed)

func _retire(kind:int)->void:
	for patch:MultiMeshInstance3D in patches.get(kind,[]):
		patch.hide()
		patch.queue_free()
	patches.erase(kind)

func _patch(kind:int,instances:MultiMesh)->void:
	var patch:=MultiMeshInstance3D.new()
	patch.multimesh=instances
	preload("res://addons/world_ecosystem/opaque_lod_fade.gd").fit_shrubs(patch,kind)
	patch.visibility_range_end=154.0
	patch.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if not patches.has(kind):patches[kind]=[]
	patches[kind].append(patch)
	add_child(patch)

func _instances(geometry:Mesh,count:int)->MultiMesh:
	var instances:=MultiMesh.new()
	instances.transform_format=MultiMesh.TRANSFORM_3D
	instances.mesh=geometry
	instances.instance_count=count
	return instances

func _grouped(kind:int,data:PackedFloat32Array)->bool:
	if foliage==null or kind not in [1,2]:return false
	var mesh:Mesh=cover.preview_meshes[kind]
	if not mesh.has_meta("surface_lod_near") or not mesh.has_meta("surface_lod_far"):return false
	var material:ShaderMaterial=mesh.surface_get_material(0)
	var limits:Vector2=material.get_shader_parameter("proxy_lod_edges")
	var detail:=.0198
	if kind==1:
		var fade:Vector4=material.get_shader_parameter("cover_lod_edges")
		detail=fade.y
	if not lower.has(kind):
		if not mesh.has_meta("surface_lod_middle"):return false
		lower[kind]=mesh.get_meta("surface_lod_middle")
	var layers:=[]
	for geometry:Mesh in [mesh.get_meta("surface_lod_near"),lower[kind],mesh.get_meta("surface_lod_far")]:
		layers.append(_instances(geometry,data.size()/12))
	if not foliage.add(data,layers,detail,limits):return false
	for layer:MultiMesh in layers:_patch(kind,layer)
	return true

func _publish()->void:
	var start:=Time.get_ticks_usec()
	var beds:Dictionary=contacts.batches()
	# Grass and ferns share one native visibility owner. Other species
	# can be replaced independently, including the last root disappearing.
	var regroup:bool=beds.get(1)!=published.get(1) or beds.get(2)!=published.get(2)
	if regroup:
		foliage=null
		if (beds.has(1) or beds.has(2)) and ClassDB.class_exists("NativePlaceFoliage"):
			foliage=ClassDB.instantiate("NativePlaceFoliage")
	for kind:int in patches.keys():
		if (regroup and kind in [1,2]) or beds.get(kind)!=published.get(kind):_retire(kind)
	placed=0
	population.clear()
	for kind:int in beds:
		var count:int=beds[kind].size()/12
		population[kind]=count
		placed+=count
		if patches.has(kind):continue
		if _grouped(kind,beds[kind]):continue
		var instances:=_instances(cover.preview_meshes[kind],count)
		instances.buffer=beds[kind]
		_patch(kind,instances)
	published=beds
	_view_update()
	publish_usec=Time.get_ticks_usec()-start
	ready_for_view=true
