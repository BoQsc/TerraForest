extends SceneTree
const Terrain=preload("res://addons/volumetric_terrain/terrain_world.gd")
const Backend=preload("res://addons/volumetric_terrain/terrain_backend.gd")
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
var failures:=0
var terrain:Node
var support_applied:=0
var support_snapshot:Dictionary={}
var support_probe_count:=2
func capture_support(_bounds:AABB)->Array:
	var points:=PackedVector3Array()
	for i in support_probe_count:
		points.append(Vector3(128+(i/2%16)*.01,65.92+(i%2)*.16,128+(i/32)*.01))
	return [{"ids":PackedInt64Array([1]),"points":points}]
func apply_support(snapshot:Dictionary,result:Dictionary)->bool:
	support_applied+=1;support_snapshot=result
	return snapshot.ids==PackedInt64Array([1]) and result.before.density.size()==support_probe_count and result.after.density.size()==support_probe_count
class QueueGate extends Backend:
	var reject_edit:=false
	func submit(job:Dictionary,priority:bool=false)->bool:
		if reject_edit and job.get("kind")=="edit":return false
		return super.submit(job,priority)
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func settled()->bool:
	var deadline:=Time.get_ticks_msec()+5000
	while terrain.pending_edit and Time.get_ticks_msec()<deadline:await process_frame
	return not terrain.pending_edit
func brick_entry(key:Vector3i,bottoms:Array,stamp:int)->Dictionary:
	var entry:Dictionary=terrain._begin_entry({"key":key,"stamp":stamp,"bricks":[],"brick_partial":stamp>1,"triangles":bottoms.size(),"bytes":10*bottoms.size()})
	terrain.add_child(entry.node)
	for bottom:int in bottoms:
		var node:=Node3D.new()
		var body:=StaticBody3D.new()
		body.collision_layer=0
		node.add_child(body);entry.node.add_child(node)
		entry.bricks[bottom]={"node":node,"body":body,"active":false,"bytes":10,"triangles":1}
	return entry

func check_partial_publication()->void:
	var key:=Vector3i(1984,1984,16)
	var before_bytes:int=terrain.cache_bytes
	terrain.visible_cut.append(key)
	var full:=brick_entry(key,[0,32,64,96],1)
	terrain._install(key,full)
	var untouched:StaticBody3D=full.bricks[32].body
	var exits:Array=[]
	untouched.tree_exiting.connect(func():exits.append(true))
	var replaced:StaticBody3D=full.bricks[0].body
	var patch:=brick_entry(key,[0],2)
	var incoming:StaticBody3D=patch.bricks[0].body
	terrain._install(key,patch)
	check(exits.is_empty() and untouched.collision_layer==1,"sparse publication keeps untouched collision in the scene tree")
	check(incoming.collision_layer==1 and replaced.collision_layer==0 and terrain.tiles[key].stamp==2,"sparse publication swaps the edited collider at the committed stamp")
	check(terrain.cache_bytes==before_bytes+40 and terrain.tiles[key].triangles==4,"sparse publication accounts for retained and replaced geometry once")
func check_planar_collision()->void:
	var recipes:RefCounted=ClassDB.instantiate("NativeTerrainCollision")
	var quad:=PackedVector3Array([Vector3.ZERO,Vector3.RIGHT,Vector3(1,1,0),Vector3.ZERO,Vector3(1,1,0),Vector3.UP])
	var adjacent:=quad.duplicate()
	for vertex in quad:adjacent.append(vertex+Vector3.RIGHT)
	var expected:=quad.duplicate()
	for i in expected.size():expected[i].x*=2
	check(recipes.merge_planar_faces(adjacent)==expected,"Adjacent coplanar faces merge with exact bounds and winding")
	var panel:=adjacent.duplicate()
	for vertex in adjacent:panel.append(vertex+Vector3.UP)
	var panel_expected:=expected.duplicate()
	for i in panel_expected.size():panel_expected[i].y*=2
	check(recipes.merge_planar_faces(panel)==panel_expected,"A two-dimensional planar collider reduces to two exact triangles")
	var corner:=adjacent.duplicate()
	for vertex in quad:corner.append(vertex+Vector3.UP)
	var corner_expected:=expected.duplicate()
	for vertex in quad:corner_expected.append(vertex+Vector3.UP)
	check(recipes.merge_planar_faces(corner)==corner_expected,"An L-shaped support keeps the missing corner open")
	for offset in [Vector3(2,0,0),Vector3(1,0,.0001)]:
		var separate:=quad.duplicate()
		for vertex in quad:separate.append(vertex+offset)
		check(recipes.merge_planar_faces(separate)==separate,"A gap or height discontinuity preserves original faces")
	var reversed:=adjacent.duplicate()
	reversed[7]=adjacent[8];reversed[8]=adjacent[7]
	check(recipes.merge_planar_faces(reversed)==reversed,"Opposing triangle winding cannot fill a rectangle")
	var hole:=adjacent.duplicate()
	hole.remove_at(11);hole.remove_at(10);hole.remove_at(9)
	check(recipes.merge_planar_faces(hole)==hole,"An unpaired triangle retains its open edge")
	# Natural triangles can surround a valid pair anywhere in the stream.
	var slope:=PackedVector3Array([Vector3(1,2,3),Vector3(2,3,4),Vector3(4,5,1)])
	var mixed:=slope+quad+slope
	for vertex in quad:mixed.append(vertex+Vector3.RIGHT)
	var joined:=slope+expected+slope
	check(recipes.merge_planar_faces(mixed)==joined,"Slopes preserve order around separated coplanar rectangles")
	var unsorted:=mixed.slice(12)+slope+quad
	check(recipes.merge_planar_faces(unsorted)==slope+expected,"Out-of-order rectangles use the original left owner")
	var invalid:=mixed+PackedVector3Array([Vector3(INF,1,1),Vector3.UP,Vector3.ZERO])
	check(recipes.merge_planar_faces(invalid).to_byte_array()==invalid.to_byte_array(),"Invalid tail vetoes all planar changes")
	for axis in 3:
		var panel_faces:=PackedVector3Array()
		var reduced:=PackedVector3Array()
		for value in [adjacent,expected]:
			var target:PackedVector3Array=panel_faces if value.size()==adjacent.size() else reduced
			for vertex:Vector3 in value:
				var p:=Vector3.ZERO
				p[(axis+1)%3]=vertex.x
				p[(axis+2)%3]=vertex.y
				target.append(p)
		check(recipes.merge_planar_faces(panel_faces)==reduced,"Axis %d preserves winding and exact bounds"%axis)

static func _field_consumer(_index:int,surface:Dictionary,received:Dictionary)->void:
	received.ticket=surface.ticket
	received.dispatch=surface.dispatch_us

func run()->void:
	for field_first:bool in [true,false]:
		var handoff:=Backend.EditFieldHandoff.new()
		var received:Dictionary={}
		if field_first:handoff.supply({"ticket":81})
		handoff.subscribe(_field_consumer.bind(received))
		if not field_first:handoff.supply({"ticket":81})
		var task:=handoff.detach()
		if task>=0:WorkerThreadPool.wait_for_group_task_completion(task)
		check(received.get("ticket")==81 and received.get("dispatch",0)>0 and handoff.detach()<0,"Field readiness dispatches exactly once in either arrival order")
	check_planar_collision()
	terrain=Terrain.new();terrain.diagnostics_pause_streaming=true;terrain.backend=QueueGate.new()
	terrain.save_slot="recovery_%d_%d"%[OS.get_process_id(),Time.get_ticks_usec()]
	terrain.backend.world_generator=5;terrain.backend.disk_cache.enabled=false
	root.add_child(terrain)
	check(terrain.start(StandardMaterial3D.new(),true)==OK,"isolated terrain starts")
	var deadline:=Time.get_ticks_msec()+5000
	while not terrain.world_ready and Time.get_ticks_msec()<deadline:await process_frame
	var center:=Vector3(128,64,128)
	check(terrain.sculpt_sphere(center,2,true) and await settled(),"initial edit publishes")
	terrain.register_edit_support(capture_support,apply_support)
	var stamps:Dictionary=terrain.stamps.duplicate()
	terrain.backend.reject_edit=true
	check(not terrain.sculpt_sphere(center,1,false) and not terrain.pending_edit,"bounded queue rejects without leaving an edit pending")
	check(terrain.world_ready and terrain.latest_error.is_empty() and terrain.stamps==stamps,"queue backpressure restores stamps without disabling terrain")
	terrain.backend.reject_edit=false
	var revision:int=terrain.density_revision
	var before:PackedByteArray=terrain.backend.native.execute(Codec.command(4,[3]))
	var outside:=Vector3(-100,64,-100)
	check(terrain.sculpt_sphere(outside,2,true) and await settled(),"out-of-world brush receives a worker outcome")
	check(terrain.last_edit_outcome.status=="rejected" and terrain.density_revision==revision,"rejected stroke does not mutate density")
	check(terrain.world_ready and terrain.latest_error.is_empty() and terrain.backend.write_allowed,"safe rejection keeps editing and saving available")
	check(terrain.backend.native.execute(Codec.command(4,[3]))==before,"rejection preserves every saved density byte")
	check(support_applied==0,"queue rejection and invalid edit never publish vegetation mutations")
	check(terrain.sculpt_sphere(center,1,false) and await settled() and terrain.density_revision>revision,"valid edit works immediately after rejection")
	check(support_applied==1 and support_snapshot.before.density.size()==2,"same-edit before/after support samples publish with successful terrain")
	check(terrain.sculpt_sphere(center,1,false) and await settled() and support_applied==1,"unchanged stroke cannot mutate vegetation state")
	if terrain.world_ready:
		var curved:=Codec.curved_road_bed(Vector3(100,64,100),Vector3(116,64,100),4,4,8,PackedFloat64Array([0,0,0,66]),0)
		check(terrain.edit(curved,Vector3.ZERO,Vector3.ONE) and await settled(),"inconsistent road profile is resolved by native validation")
		check(terrain.last_edit_outcome.status=="rejected" and terrain.world_ready and terrain.backend.write_allowed,"invalid road profile cannot disable unrelated terrain tools")
		check(terrain.sculpt_sphere(center,0.5,true) and await settled(),"minimum supported brush remains usable")
	# Submit through the same terrain entry used by the in-game stroke buffer.
	var brushes:Array[PackedByteArray]=[]
	for point in [Vector3(320,80,320),Vector3(322,80,320),Vector3(704,80,704)]:
		brushes.append(Codec.brush(point,point,2,0,point.x!=322,1))
	var nearby:=Vector3i(320,320,16)
	var middle:=Vector3i(512,512,16)
	var old_stamp:int=terrain.stamps.get(nearby,0)
	var water_areas:Array[AABB]=[]
	terrain.water_edit_admission=func(bounds:AABB,_commands:Array)->int:
		water_areas.append(bounds)
		return OK
	var submitted:bool=terrain.edit(brushes[0],Vector3.ZERO,Vector3.ONE,0,brushes)
	check(submitted and await settled(),"separated brushes publish through the gameplay edit worker")
	check(water_areas.size()==3 and terrain.water_edit_areas(AABB())==water_areas and not water_areas.any(func(area:AABB):return area.has_point(Vector3(512,80,512))),"water admission and committed edit use the same individual footprints")
	check(terrain.water_edit_areas(AABB(),true)==[water_areas[0],water_areas[2]],"mixed batch displaces water only inside its additive brushes")
	var changed_fine:=0
	for key:Vector3i in terrain.stamps:
		if key.z==16 and key.x>=304 and key.y>=304:changed_fine+=1
	check(changed_fine==8,"three brush members touch eight fine tiles across the two sites")
	check(terrain.stamps.get(nearby,0)==old_stamp+1 and terrain.stamps.has(Vector3i(704,704,16)),"overlapping brush halos advance each tile once")
	check(not terrain.stamps.has(middle) and not terrain.modified_columns.has(Vector2i(32,32)),"untouched ground between batch members retains its mesh and column state")
	support_probe_count=514
	for add:bool in [true,false,true,false]:
		var applied_before:=support_applied
		var admitted:bool=terrain.sculpt_sphere(center,3,add)
		check(admitted and await settled() and terrain.latest_error.is_empty() and support_applied==applied_before+1 and support_snapshot.before.density!=support_snapshot.after.density,"the ordered worker publishes both revisions of a multi-packet support sample")
	check_partial_publication()
	terrain.shutdown();terrain.free()
	await process_frame
	var backend:=Backend.new();backend.world_generator=5;backend.disk_cache.enabled=false
	check(backend.start(true)==OK,"partial-batch safety backend starts")
	var started:=false;deadline=Time.get_ticks_msec()+5000
	while not started and Time.get_ticks_msec()<deadline:
		for result:Dictionary in backend.poll():
			if result.kind=="startup":started=true
		await process_frame
	var good:=Codec.brush(center,center,2,0,true,1)
	var bad:=Codec.brush(outside,outside,2,0,true,1)
	check(backend.submit({"kind":"edit","command":good,"commands":[good,bad],"tiles":[],"epoch":0,"ticket":1}),"mixed batch enters real worker")
	var outcome:Dictionary={};deadline=Time.get_ticks_msec()+5000
	while outcome.is_empty() and Time.get_ticks_msec()<deadline:
		for result:Dictionary in backend.poll():
			if result.kind=="edit":outcome=result
		await process_frame
	check(not outcome.is_empty() and not outcome.get("recoverable",false) and not backend.write_allowed,"partially applied batch still fails closed and protects saves")
	backend.stop();backend=null
	print("TERRAIN_EDIT_RECOVERY failures=",failures);quit(1 if failures else 0)
