extends SceneTree
const Reference = preload("res://tests/reference_terrain_planner.gd")
class OcclusionTerrain extends Node3D:
	var tiles:Dictionary={}
class RetirePayload extends RefCounted:
	var audit:Dictionary
	func _notification(what:int)->void:
		if what==NOTIFICATION_PREDELETE:
			audit.payloads+=1
			# One indivisible cleanup longer than the soft slice verifies that
			# the next payload is deferred, not that wall time is preemptible.
			var until:=Time.get_ticks_usec()+1000
			while Time.get_ticks_usec()<until:pass
class RetireShape extends CollisionShape3D:
	var audit:Dictionary
	func _notification(what:int)->void:
		if what==NOTIFICATION_PREDELETE:
			audit.shapes+=1
			audit.detached=audit.detached and get_parent()!=null and get_parent().process_mode==Node.PROCESS_MODE_DISABLED
class CutStream extends "res://addons/volumetric_terrain/terrain_stream.gd":
	var activation_calls := 0
	func _set_active(entry:Dictionary,active:bool,_inherited_visibility:bool=false)->void:
		activation_calls += 1
		entry.active = active
var checks := 0
var failures := 0
var planner: RefCounted
var metrics := {}

func check(value: bool, label: String) -> void:
	checks+=1
	if not value: failures+=1
	print(("PASS " if value else "FAIL ")+label)

func _initialize() -> void:
	if not ClassDB.class_exists("NativeTerrainPlanner"):
		GDExtensionManager.load_extension("res://addons/volumetric_terrain/terrain_core.gdextension")
	run.call_deferred()

func key_set(keys: Array) -> Dictionary:
	var result := {}
	for key in keys: result[key]=true
	return result

func equivalent(reference: RefCounted, label: String) -> void:
	var before_tiles: Dictionary = reference.tiles.duplicate(true)
	var before_split: Dictionary = reference.split_state.duplicate()
	var before_visible: Array[Vector3i] = reference.visible_cut.duplicate()
	var planned: Dictionary = planner.requests(reference.focus,reference.require_collision,reference.tiles,reference.split_state,reference.visible_cut)
	var unchanged: bool = reference.tiles==before_tiles and reference.split_state==before_split and reference.visible_cut==before_visible
	var wanted: Array[Vector3i] = reference.requests()
	# Priority deliberately differs: local coverage dependencies precede more
	# hidden detail. Request membership and coverage remain legacy-equivalent.
	var expected: Dictionary = reference.coverage()
	var covered: Dictionary = planner.coverage(reference.tiles,planned.split_state,reference.visible_cut)
	var hidden: Array[Vector3i] = []
	for key in reference.visible_cut:
		if not expected["keys"].has(key): hidden.append(key)
	check(planned.ok and planned.requested_keys==reference.requested_keys and planned.split_state==reference.split_state and key_set(planned.requests)==key_set(wanted) and planned.requests.size()==wanted.size(),label+" request set and hysteresis match legacy")
	var activation_valid:=true
	var normal_seen:=false
	for key: Vector3i in planned.requests:
		if not planned.activation_keys.has(key): normal_seen=true
		elif normal_seen: activation_valid=false
	for key: Vector3i in planned.activation_keys:
		activation_valid=activation_valid and planned.requests.has(key) and planned.requested_keys.has(key)
	check(activation_valid,label+" activation dependencies form a prefix of existing requested work")
	check(covered.ok and covered["keys"]==expected["keys"] and covered.hidden==hidden and covered.root_coverage==expected.root_coverage and covered.covered_roots==expected.covered_roots and unchanged,label+" coverage, dirty fallback and immutable inputs match legacy")
	for mode in 4:
		var velocity:=Vector3(12,0,-7) if mode>=2 else Vector3.ZERO
		var target:Vector3=reference.focus+Vector3(8,0,4) if mode==1 else Vector3.INF
		var interest:=PackedVector3Array([reference.focus+Vector3(28,0,16)]) if mode==3 else PackedVector3Array()
		var separate:Dictionary=planner.requests_navigation(reference.focus,reference.require_collision,velocity,target,interest,before_tiles,before_split,before_visible)
		var combined:Dictionary=planner.requests_navigation(reference.focus,reference.require_collision,velocity,target,interest,before_tiles,before_split,before_visible,true)
		var coverage:Dictionary=combined.coverage
		combined.erase("coverage")
		check(combined==separate and coverage==planner.coverage_available(before_tiles,separate.split_state,before_visible),label+" fused planner preserves exact requests and coverage mode %d"%mode)
		var maintenance:Dictionary=planner.requests_navigation(reference.focus,reference.require_collision,velocity,target,interest,before_tiles,before_split,before_visible,true,true)
		var eviction:Dictionary=maintenance.eviction
		maintenance.erase("eviction")
		check(maintenance.coverage==coverage and eviction==planner.eviction_candidates(before_tiles,coverage["keys"],maintenance.requested_keys),label+" fused eviction uses the newly selected coverage mode %d"%mode)
		var original_cut:Dictionary=planner.requests_navigation(reference.focus,reference.require_collision,velocity,target,interest,before_tiles,before_split,before_visible,false,true)
		check(original_cut.eviction==planner.eviction_candidates(before_tiles,before_visible,original_cut.requested_keys) and not original_cut.has("coverage"),label+" eviction without coverage protects the original visible cut mode %d"%mode)
	var victims: Dictionary = planner.eviction_candidates(reference.tiles,reference.visible_cut,planned.requested_keys)
	var expected_victims := {}
	for key: Vector3i in reference.tiles:
		if key.z!=256 and not reference.visible_cut.has(key) and not reference.requested_keys.has(key): expected_victims[key]=true
	var ordered:=true
	for i in range(1,victims["keys"].size()):
		ordered=ordered and reference.tiles[victims["keys"][i-1]].used<=reference.tiles[victims["keys"][i]].used
	check(victims.ok and key_set(victims["keys"])==expected_victims and ordered,label+" eviction preserves visible/requested/root tiles and LRU ordering")

func run() -> void:
	await check_occlusion_lifecycle()
	await check_budgeted_retirement()
	check(ClassDB.class_exists("NativeTerrainPlanner"),"native terrain planner registered")
	if failures: finish();return
	planner=ClassDB.instantiate("NativeTerrainPlanner")
	var reference := Reference.new()
	reference.focus=Vector3(960,110,1310)
	equivalent(reference,"empty startup")
	var random := RandomNumberGenerator.new()
	random.seed=9282026
	for step in range(36):
		reference.focus=Vector3(random.randf_range(-200,2200),random.randf_range(0,700),random.randf_range(-200,2200))
		reference.require_collision=step%2==0
		var old_wanted: Array[Vector3i] = reference.requests()
		for key in old_wanted:
			if random.randf()<0.75: reference.tiles[key]={"dirty":random.randf()<0.25,"used":step*100+random.randi_range(0,99)}
		reference.visible_cut.clear()
		for key: Vector3i in reference.tiles:
			if random.randf()<0.1: reference.visible_cut.append(key)
		equivalent(reference,"seeded travel %d" % step)
	check_boundaries()
	check_targeted()
	check_travel_activation()
	check_root_priority()
	check_available()
	check_invalid()
	check_cut_reuse()
	benchmark()
	check_native_cut_summary()
	finish()

func check_available() -> void:
	var root:=Vector3i(1280,1024,256)
	var target:=Vector3i(1296,1248,16)
	var tiles: Dictionary={target:{"dirty":false}}
	var split: Dictionary={}
	for size in [32,64,128,256]:
		split[Vector3i(target.x/size*size,target.y/size*size,size)]=true
	var result: Dictionary=planner.coverage_available(tiles,split,[])
	check(result.ok and result["keys"]==[target],"ready local tile is visible without absent root or siblings")
	check(result.root_coverage==0 and result.covered_roots.is_empty(),"partial visibility does not report a complete world root")
	tiles[root]={"dirty":false}
	result=planner.coverage_available(tiles,split,[root])
	check(result["keys"]==[root],"existing parent remains until complete replacement is ready")
	tiles[root].dirty=true
	check(planner.coverage_available(tiles,split,[root])["keys"]==[root],"dirty live parent remains during atomic edit publication")
	result=planner.coverage_available(tiles,split,[])
	check(result["keys"]==[target],"dirty hidden parent cannot suppress or replace current local geometry")
	tiles[target].dirty=true
	check(planner.coverage_available(tiles,split,[])["keys"].is_empty(),"dirty hidden local geometry is not exposed")
	var retained:=Vector3i(384,400,16)
	var late_parent:=Vector3i(384,384,64)
	var late_tiles: Dictionary={retained:{"dirty":false},late_parent:{"dirty":false}}
	var late_split: Dictionary={Vector3i(256,256,256):true,Vector3i(384,384,128):true,late_parent:true,Vector3i(384,384,32):true}
	var late: Dictionary=planner.coverage_available(late_tiles,late_split,[retained])
	check(late["keys"].has(retained) and not late["keys"].has(late_parent),"late coarse parent cannot withdraw active fine collision while refinement is requested")
	# Arrival order adversary: adding clean meshes must never remove coverage
	# already visible, nor select overlapping parents and descendants.
	tiles.clear();split.clear()
	var arrivals: Array[Vector3i]=[]
	for size in [16,32,64,128,256]:
		for z in range(root.y,root.y+256,size):
			for x in range(root.x,root.x+256,size):
				var key:=Vector3i(x,z,size)
				arrivals.append(key)
				if size>16: split[key]=true
	var rng:=RandomNumberGenerator.new();rng.seed=9302026
	for i in range(arrivals.size()-1,0,-1):
		var j:=rng.randi_range(0,i)
		var key: Vector3i=arrivals[i];arrivals[i]=arrivals[j];arrivals[j]=key
	var visible: Array=[]
	var previous: Dictionary={}
	var monotonic:=true
	var fine_monotonic:=true
	var disjoint:=true
	for key: Vector3i in arrivals:
		tiles[key]={"dirty":false}
		result=planner.coverage_available(tiles,split,visible)
		visible=result["keys"]
		var cells: Dictionary={}
		for owner: Vector3i in visible:
			for z in range(owner.y,owner.y+owner.z,16):
				for x in range(owner.x,owner.x+owner.z,16):
					var cell:=Vector2i(x,z)
					disjoint=disjoint and not cells.has(cell)
					cells[cell]=owner.z
		for cell in previous:
			monotonic=monotonic and cells.has(cell)
			if previous[cell]<=32:fine_monotonic=fine_monotonic and cells.get(cell,256)<=32
		previous=cells
	check(fine_monotonic,"341 shuffled arrivals retain fine collision coverage while refining")
	check(monotonic,"341 shuffled arrivals never remove previously covered space")
	check(disjoint,"341 shuffled arrivals never overlap parent and child surfaces")
	check(result.root_coverage==1 and visible.size()==256,"completed root converges to full fine coverage")

func check_boundaries() -> void:
	var reference := Reference.new()
	var parent := Vector3i(0,0,256)
	reference.tiles[parent]={"dirty":true,"used":0}
	reference.split_state[parent]=true
	reference.visible_cut=[parent]
	var live: Dictionary = planner.coverage(reference.tiles,reference.split_state,reference.visible_cut)
	check(live["keys"].has(parent),"dirty visible tile remains valid coverage before edit publication")
	reference.visible_cut.clear()
	check(not planner.coverage(reference.tiles,reference.split_state,reference.visible_cut)["keys"].has(parent),"dirty hidden parent cannot resurrect stale geometry")
	for child in reference._children(Vector3i(0,0,32)): reference.tiles[child]={"dirty":false,"used":0}
	check(planner.coverage(reference.tiles,reference.split_state,reference.visible_cut)["keys"].size()==0,"partial world root cannot expose an incomplete cut")
	for z in range(0,2048,16):
		for x in range(0,2048,16):
			if x<2000 and z<2000: reference.tiles[Vector3i(x,z,16)]={"dirty":false,"used":0}
	var covered: Dictionary = planner.coverage(reference.tiles,{},[])
	check(covered.root_coverage==64 and covered["keys"].size()==15625,"complete fine coverage clips excluded edge children without holes")
	var legacy: Dictionary = reference.coverage()
	check(covered["keys"]==legacy["keys"],"full fine-world cut matches legacy ordered traversal")
	var split_parent := Vector3i(0,0,32)
	var split := {split_parent:true}
	var hysteresis: Dictionary = planner.requests(Vector3(90,100,0),true,{},split,[])
	var fresh: Dictionary = planner.requests(Vector3(90,100,0),true,{}, {},[])
	check(hysteresis.split_state[split_parent] and not fresh.split_state[split_parent],"prior split remains inside the 30 percent hysteresis band")
	var flight: Dictionary = planner.requests(Vector3(16,1000,16),false,{}, {},[])
	var walking: Dictionary = planner.requests(Vector3(16,1000,16),true,{}, {},[])
	check(flight.requests.size()<walking.requests.size(),"flight altitude reduces refinement while collision mode retains ground coverage")

func check_targeted() -> void:
	var player:=Vector3(960,100,1310)
	var target:=Vector3(1060,70,1310)
	var ordinary: Dictionary=planner.requests(player,true,{}, {},[])
	var aimed: Dictionary=planner.requests_targeted(player,true,target,{}, {},[])
	var retained_all:=true
	for key: Vector3i in ordinary.requested_keys:
		retained_all=retained_all and aimed.requested_keys.has(key)
	check(aimed.ok and retained_all,"brush targeting preserves every player loading request")
	var key:=Vector3i(1056,1296,16)
	check(aimed.requests[0]==key and aimed.activation_keys.has(key),"brush target outside player fine radius receives first activation priority")
	check(key_set(aimed.requests).size()==aimed.requests.size(),"two loading foci do not duplicate jobs")
	check(not planner.requests_targeted(player,true,Vector3(NAN,0,0),{}, {},[]).ok,"nonfinite brush focus rejected")

func check_invalid() -> void:
	check(not planner.requests(Vector3(NAN,0,0),true,{}, {},[]).ok,"nonfinite focus rejected")
	check(not planner.requests(Vector3.ZERO,true,{Vector3i(1,0,16):{"dirty":false}}, {},[]).ok,"unaligned terrain tile rejected")
	check(not planner.coverage({Vector3i(0,0,8):{"dirty":false}}, {},[]).ok,"unsupported tile size rejected")
	check(not planner.coverage({Vector3i(2048,0,16):{"dirty":false}}, {},[]).ok,"out-of-domain tile rejected")
	check(not planner.coverage({Vector3i(0,0,16):{"dirty":1}}, {},[]).ok,"malformed dirty flag rejected")
	check(not planner.coverage({}, {Vector3i(0,0,32):1},[]).ok,"malformed hysteresis flag rejected")
	check(not planner.coverage({}, {},[Vector3.ZERO]).ok,"malformed visible key rejected")
	check(not planner.eviction_candidates({Vector3i(0,0,16):{"dirty":false,"used":"bad"}},[],{}).ok,"malformed eviction timestamp rejected")
	var malformed:Dictionary=planner.requests_navigation(Vector3(960,64,960),true,Vector3.ZERO,Vector3.INF,PackedVector3Array(),{Vector3i(0,0,16):{"dirty":true,"used":"bad"}}, {},[],true,true)
	check(malformed.ok and not malformed.eviction.ok,"fused maintenance preserves invalid eviction metadata failure")
	var tile := Vector3i(0,0,16)
	check(planner.eviction_candidates({tile:{"dirty":false,"used":0}},[],{tile:false})["keys"].is_empty(),"requested-key membership protects eviction independently of stored boolean value")
	var excess: Array = []
	excess.resize(21825)
	check(not planner.coverage({}, {},excess).ok,"oversized planner input rejected before traversal")

func check_cut_reuse() -> void:
	var stream:=CutStream.new()
	stream.planner=planner
	var key:=Vector3i(960,1312,16)
	stream.tiles[key]={"dirty":false,"active":false,"triangles":0,"bytes":0,"body":null}
	var covered:Dictionary=planner.coverage_available(stream.tiles,{},[])
	stream._update_cut(covered)
	check(stream.activation_calls==1 and stream.active_leaves.has(Vector2i(60,82)),"first cut builds fine empty collision readiness")
	var leaves:Dictionary=stream.active_leaves.duplicate()
	for repeat in 100:stream._update_cut(covered)
	check(stream.activation_calls==1 and stream.active_leaves==leaves,"unchanged coverage does not revisit scene entries or rebuild collision columns")
	var node:=Node3D.new()
	stream._install(key,{"dirty":false,"active":false,"triangles":12,"bytes":0,"body":null,"node":node})
	var before:=stream.activation_calls
	stream._update_cut(covered)
	check(stream.activation_calls==before and stream.total_triangles==12 and stream.active_leaves.is_empty(),"same-key mesh replacement updates readiness without reactivating an active entry")
	stream.tiles[key].triangles=0
	stream._cut_dirty=true
	stream._update_cut(covered)
	check(stream.active_leaves==leaves,"new empty publication restores fine collision readiness")
	stream.tiles.clear()
	stream._update_cut(planner.coverage_available({}, {},[key]))
	check(stream.visible_cut.is_empty() and stream.active_leaves.is_empty() and stream.total_triangles==0,"coverage removal clears the previous cut")
	node.free();stream.free()

# Original 0BSD regression/reference for the former script publication loop.
func reference_cut_summary(tiles:Dictionary,keys:Array)->Dictionary:
	var leaves:Dictionary={};var total:=0;var activate:Array[Vector3i]=[]
	for key:Vector3i in keys:
		var tile:Dictionary=tiles[key]
		if not tile.get("active",false):activate.append(key)
		total+=int(tile.triangles)
		var expected:int=(key.z/8)*(key.z/8) if tile.get("triangle_pages",false) else 8
		if key.z<=32 and int(tile.get("step",1))==1 and (is_instance_valid(tile.body) or tile.get("bricks",{}).size()==expected or int(tile.triangles)==0):
			for z in range(key.y/16,(key.y+key.z)/16):
				for x in range(key.x/16,(key.x+key.z)/16):leaves[Vector2i(x,z)]=true
	return {"ok":true,"active_leaves":leaves,"total_triangles":total,"activate":activate}

func check_native_cut_summary()->void:
	var body:=StaticBody3D.new()
	var tiles:Dictionary={};var keys:Array[Vector3i]=[]
	for z in 32:
		for x in 32:
			var i:=keys.size();var key:=Vector3i(x*16,z*16,16);keys.append(key)
			var bricks:Dictionary={}
			for part in (8 if i%5==2 else 4 if i%5==3 else 3):bricks[part]={}
			tiles[key]={"triangles":0 if i%5==0 else i+1,"step":2 if i%7==0 else 1,"body":body if i%5==1 else null,"bricks":bricks,"triangle_pages":i%5==3,"active":i%3!=0}
	for size in [32,64,128,256]:
		var key:=Vector3i(1024,1024,size);keys.append(key)
		tiles[key]={"triangles":0,"body":null,"active":false}
	var before:=tiles.duplicate(true)
	var expected:=reference_cut_summary(tiles,keys)
	check(planner.summarize_cut(tiles,keys)==expected and tiles==before,"native publication matches empty/body/bricked/paged/coarse coverage and activation without mutation")
	var released_body:=StaticBody3D.new()
	var released_tiles:Dictionary={keys[0]:{"triangles":1,"body":released_body,"bricks":{}}}
	released_body.free()
	check(planner.summarize_cut(released_tiles,[keys[0]])==reference_cut_summary(released_tiles,[keys[0]]),"freed collision bodies cannot publish ready coverage")
	check(planner.summarize_cut({},[]).active_leaves.is_empty(),"empty publication clears collision coverage")
	check(not planner.summarize_cut({},[Vector3i.ZERO]).ok,"invalid publication owner is rejected")
	check(not planner.summarize_cut({},[keys[0]]).ok,"missing publication metadata is rejected")
	check(not planner.summarize_cut(tiles,[keys[0],keys[0]]).ok,"duplicate publication owner is rejected")
	tiles[keys[0]].triangles=-1
	check(not planner.summarize_cut(tiles,keys).ok,"negative triangle count cannot publish partial readiness")
	tiles[keys[0]].triangles=before[keys[0]].triangles
	var native_times:Array[float]=[];var script_times:Array[float]=[]
	for iteration in 40:
		for native in ([true,false] if iteration%2==0 else [false,true]):
			var began:=Time.get_ticks_usec()
			if native:planner.summarize_cut(tiles,keys)
			else:reference_cut_summary(tiles,keys)
			(native_times if native else script_times).append((Time.get_ticks_usec()-began)/1000.0)
	native_times.sort();script_times.sort()
	metrics.cut_summary={"owners":keys.size(),"script_median_ms":script_times[20],"native_median_ms":native_times[20],"script_max_ms":script_times.back(),"native_max_ms":native_times.back(),"scope":"Alternating identical metadata; excludes scene setters, physics and drawing."}
	print("CUT_SUMMARY_TIMING ",JSON.stringify(metrics.cut_summary))
	body.free()

func benchmark() -> void:
	var reference := Reference.new()
	reference.focus=Vector3(960,110,1310)
	var wanted: Array[Vector3i] = reference.requests()
	for i in range(wanted.size()):
		if i%3!=0: reference.tiles[wanted[i]]={"dirty":i%7==0,"used":i}
	reference.visible_cut.assign(reference.coverage()["keys"])
	var native_times: Array[float] = []
	var combined_times: Array[float] = []
	var legacy_times: Array[float] = []
	var maintenance_separate: Array[float] = []
	var maintenance_fused: Array[float] = []
	for i in range(80):
		var begin := Time.get_ticks_usec()
		reference.requests()
		reference.coverage()
		legacy_times.append(float(Time.get_ticks_usec()-begin)/1000.0)
		begin=Time.get_ticks_usec()
		var plan: Dictionary = planner.requests(reference.focus,true,reference.tiles,reference.split_state,reference.visible_cut)
		planner.coverage_available(reference.tiles,plan.split_state,reference.visible_cut)
		native_times.append(float(Time.get_ticks_usec()-begin)/1000.0)
		begin=Time.get_ticks_usec()
		planner.requests_navigation(reference.focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array(),reference.tiles,reference.split_state,reference.visible_cut,true)
		combined_times.append(float(Time.get_ticks_usec()-begin)/1000.0)
		begin=Time.get_ticks_usec()
		var separate:Dictionary=planner.requests_navigation(reference.focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array(),reference.tiles,reference.split_state,reference.visible_cut,true)
		planner.eviction_candidates(reference.tiles,separate.coverage["keys"],separate.requested_keys)
		maintenance_separate.append(float(Time.get_ticks_usec()-begin)/1000.0)
		begin=Time.get_ticks_usec()
		planner.requests_navigation(reference.focus,true,Vector3.ZERO,Vector3.INF,PackedVector3Array(),reference.tiles,reference.split_state,reference.visible_cut,true,true)
		maintenance_fused.append(float(Time.get_ticks_usec()-begin)/1000.0)
	native_times.sort()
	combined_times.sort()
	legacy_times.sort()
	metrics={"scope":"80 samples; separate and fused native request + available-coverage CPU calls; legacy strict coverage for reference only. Excludes scene publication, backend locks and rendering.","tiles":reference.tiles.size(),"native_median_ms":native_times[40],"native_p95_ms":native_times[76],"legacy_median_ms":legacy_times[40],"legacy_p95_ms":legacy_times[76]}
	metrics["combined_median_ms"]=combined_times[40];metrics["combined_p95_ms"]=combined_times[76]
	maintenance_separate.sort();maintenance_fused.sort()
	metrics["maintenance_separate_median_ms"]=maintenance_separate[40];metrics["maintenance_fused_median_ms"]=maintenance_fused[40]
	print("PLANNER_TIMING ",JSON.stringify(metrics))

func finish() -> void:
	planner=null
	var output:="res://reports"
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):output=argument.trim_prefix("--check-evidence-dir=")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(output))
	var result := {"checks":checks,"failures":failures,"timing":metrics}
	var file := FileAccess.open(output.path_join("terrain_planner.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(result,"  "))
	file.close()
	print("TERRAIN_PLANNER_RESULT ",JSON.stringify(result))
	quit(1 if failures else 0)

func check_travel_activation() -> void:
	var focus:=Vector3(400,180,470)
	var current: Dictionary=planner.requests_travel(focus,true,Vector3(0,0,30),{}, {},[])
	var plain: Dictionary=planner.requests(focus,true,{}, {},[])
	check(current.ok and current.requests[0]==plain.requests[0],"travel preserves current-position activation priority")
	# Across the 512 m root boundary: ready fine detail remains hidden beneath
	# a parent until its sibling coverage is built.
	var tiles: Dictionary={Vector3i(256,512,256):{"dirty":false},Vector3i(384,512,16):{"dirty":false},Vector3i(400,512,16):{"dirty":false}}
	var planned: Dictionary=planner.requests_travel(focus,true,Vector3(0,0,30),tiles,{},[Vector3i(256,512,256)])
	var bridge:=Vector3i(256,512,128)
	var detail:=Vector3i(432,528,16)
	check(planned.requests.has(bridge) and planned.requests.has(detail) and planned.requests.find(bridge)<planned.requests.find(detail),"ahead activation bridge precedes unrelated hidden fine detail")
	check(not planner.requests_travel(focus,true,Vector3(NAN,0,0),{}, {},[]).ok,"nonfinite travel rejected")

func check_occlusion_lifecycle()->void:
	var terrain:=OcclusionTerrain.new();root.add_child(terrain)
	var accelerator=preload("res://addons/volumetric_terrain/terrain_occlusion.gd").new(true)
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-1,0,-1),Vector3(1,0,-1),Vector3(1,0,1),Vector3(-1,0,1)])
	arrays[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2])
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for index in 104:
		var node:=MeshInstance3D.new();node.mesh=mesh;node.position=Vector3(index%13*3,0,index/13*3);terrain.add_child(node)
		terrain.tiles[Vector3i(index,0,16)]={"node":node,"arrays":arrays}
	var max_uploads:=0;var bounded:=true
	for frame in 180:
		await process_frame
		var before:int=accelerator.uploads
		accelerator.advance(terrain,Vector3.ZERO);accelerator.advance(terrain,Vector3.ZERO)
		max_uploads=maxi(max_uploads,accelerator.uploads-before)
		bounded=bounded and accelerator.entries.size()<=accelerator.MAX_NODES and accelerator.bytes<=accelerator.MAX_BYTES
	check(bounded and accelerator.entries.size()==96 and max_uploads==1,"terrain occlusion admits the nearest bounded set with one upload per frame")
	var closest:=terrain.tiles.values()
	closest.sort_custom(func(a:Dictionary,b:Dictionary)->bool:
		var lhs:AABB=a.node.global_transform*a.node.get_aabb()
		var rhs:AABB=b.node.global_transform*b.node.get_aabb()
		return Vector3.ZERO.clamp(lhs.position,lhs.end).length_squared()<Vector3.ZERO.clamp(rhs.position,rhs.end).length_squared())
	var exact:=true
	for index in closest.size():
		exact=exact and (accelerator.entries.has(closest[index].node.get_instance_id())==(index<accelerator.MAX_NODES))
	check(exact,"occlusion selection matches a full nearest-surface sort")
	var idle_us:Array[int]=[]
	var initial_uploads:int=accelerator.uploads
	for frame in 96:
		await process_frame
		var began:=Time.get_ticks_usec()
		accelerator.advance(terrain,Vector3.ZERO)
		idle_us.append(Time.get_ticks_usec()-began)
	idle_us.sort()
	print("OCCLUSION_IDLE_US ", JSON.stringify({"median":idle_us[48],"p95":idle_us[91],"samples":idle_us.size()}))
	check(accelerator.uploads==initial_uploads and accelerator.entries.size()==96,"settled occlusion reuses all installed surfaces")
	var node:MeshInstance3D=terrain.tiles[Vector3i(0,0,16)].node
	var identity:=node.get_instance_id();var row:Dictionary=accelerator.entries[identity]
	check(row.occluder.occluder.get_vertices()==arrays[Mesh.ARRAY_VERTEX] and row.occluder.occluder.get_indices()==arrays[Mesh.ARRAY_INDEX],"occlusion uses the exact published triangles without geometry simplification")
	node.hide()
	check(not row.occluder.is_visible_in_tree(),"inactive terrain hides its occluder in the same scene operation")
	node.show()
	var replacement:=ArrayMesh.new();replacement.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	var stream:=CutStream.new();stream.occlusion=accelerator
	var swap:Dictionary={"node":node,"resident_swap":{"applied":false,"shapes":[],"old_shapes":[],"colliders":[],"mesh":replacement,"old_mesh":mesh}}
	stream._apply_resident_swap(swap,true)
	check(node.mesh==replacement and not row.occluder.visible and not accelerator.entries.has(identity),"ordinary resident mesh swap invalidates occlusion in the same operation")
	for frame in 120:
		await process_frame;accelerator.advance(terrain,Vector3.ZERO)
	check(accelerator.entries.has(identity) and accelerator.entries[identity].mesh==replacement.get_instance_id(),"replacement geometry can be admitted after stale occlusion retires")
	var moved:=Vector3(36,0,21)
	for frame in 150:
		await process_frame
		var before:int=accelerator.uploads
		accelerator.advance(terrain,moved)
		bounded=bounded and accelerator.uploads-before<=1 and accelerator.entries.size()<=accelerator.MAX_NODES and accelerator.bytes<=accelerator.MAX_BYTES
	check(bounded and accelerator.entries.size()==96 and not accelerator.entries.has(identity),"camera motion retires excluded surfaces within the same resource limits")
	var other:MeshInstance3D=terrain.tiles[Vector3i(103,0,16)].node
	var other_id:=other.get_instance_id()
	var hidden:Dictionary=accelerator.entries[other_id]
	other.hide()
	accelerator.changed()
	for frame in 8:
		await process_frame
		accelerator.advance(terrain,moved)
	check(not accelerator.entries.has(other_id) and not is_instance_valid(hidden.occluder),"a hidden surface releases its charged occluder")
	other.show()
	accelerator.changed()
	for frame in 120:
		await process_frame
		accelerator.advance(terrain,moved)
	check(accelerator.entries.has(other_id) and accelerator.entries.size()==96,"returning active terrain regains coverage")
	var retiring:Array=[]
	for index in range(99,104):
		var owner:MeshInstance3D=terrain.tiles[Vector3i(index,0,16)].node
		retiring.append(accelerator.entries[owner.get_instance_id()].occluder)
		owner.hide()
	accelerator.changed()
	var bounded_retirement:=true
	for frame in 5:
		await process_frame
		accelerator.advance(terrain,moved)
		# A new upload can replace the freed bytes during the same frame.
		var live:=0
		for old in retiring:
			if is_instance_valid(old):live+=1
		bounded_retirement=bounded_retirement and live==4-frame
	check(bounded_retirement,"one publication retires multiple hidden owners over bounded frames")
	accelerator.clear()
	check(accelerator.entries.is_empty() and accelerator.bytes==0 and terrain.find_children("*","OccluderInstance3D",true,false).is_empty(),"terrain reset frees all occluders and charged geometry")
	# A standalone caller need not announce scene mutations.
	var standalone=preload("res://addons/volumetric_terrain/terrain_occlusion.gd").new()
	for frame in 150:
		await process_frame
		standalone.advance(terrain,Vector3.ZERO)
	var unannounced:Dictionary=standalone.entries[identity]
	node.mesh=mesh
	await process_frame
	standalone.advance(terrain,Vector3.ZERO)
	check(not standalone.entries.has(identity) and not is_instance_valid(unannounced.occluder),"unmanaged mesh replacement still invalidates without an event")
	standalone.clear()
	stream.free();terrain.free();await process_frame

func retirement_entry(parent:Node,index:int,audit:Dictionary)->Dictionary:
	var node:=MeshInstance3D.new();node.position.x=index*4;parent.add_child(node)
	var brick:=MeshInstance3D.new();node.add_child(brick)
	var body:=StaticBody3D.new();brick.add_child(body)
	for part in 2:
		var shape:=RetireShape.new();shape.audit=audit;shape.shape=BoxShape3D.new();shape.position.x=part*1.5;body.add_child(shape)
	audit.bodies.append(weakref(body))
	var payload:=RetirePayload.new();payload.audit=audit
	return {"node":node,"body":null,"bricks":{0:{"node":brick,"body":body}},"bytes":4096,"payload":payload}

func check_budgeted_retirement()->void:
	var stream:=CutStream.new();root.add_child(stream);stream.set_process(false)
	stream.cache_entry_limit=0;stream.retire_budget_us=500
	var audit:Dictionary={"payloads":0,"shapes":0,"detached":true,"bodies":[]}
	var keys:Array[Vector3i]=[]
	for index in 4:
		var key:=Vector3i(index*16,0,16);keys.append(key)
		stream.tiles[key]=retirement_entry(stream,index,audit);stream.cache_bytes+=4096
	await physics_frame;await process_frame
	var query:=PhysicsRayQueryParameters3D.create(Vector3(0,2,0),Vector3(0,-2,0),1)
	check(not root.world_3d.direct_space_state.intersect_ray(query).is_empty(),"retirement fixture begins with real nested collision in the world")
	stream._evict({"ok":true,"keys":keys})
	var excluded:=true
	for reference:WeakRef in audit.bodies:
		var body:StaticBody3D=reference.get_ref()
		excluded=excluded and body!=null and body.collision_layer==0 and body.process_mode!=Node.PROCESS_MODE_DISABLED
	check(stream.tiles.is_empty() and audit.payloads==0 and audit.shapes==0 and excluded,"eviction immediately excludes collision but defers physical disconnection and CPU payload release")
	await physics_frame;await process_frame
	check(root.world_3d.direct_space_state.intersect_ray(query).is_empty(),"retired geometry cannot answer gameplay rays while cleanup is pending")
	stream._retire_some()
	check(audit.payloads==1 and audit.shapes==0,"one indivisible over-budget payload does not admit the next payload or node cleanup")
	# Each arrival adds another expensive payload. It must not be able
	# to jump ahead of all four original bodies on every service turn.
	var later:Dictionary={"payloads":0,"shapes":0,"detached":true,"bodies":[]}
	for step in 32:
		stream._destroy_entry(retirement_entry(stream,step+4,later))
		stream._retire_some()
	check(audit.payloads==4 and audit.shapes==8 and audit.detached,"older payloads and bodies finish during continuous replacement")
	for step in 256:
		stream._retire_some()
		if stream.retired_nodes.is_empty() and stream.retired_payloads.is_empty():break
	check(audit.payloads==4 and audit.shapes==8 and audit.detached and stream.retired_nodes.is_empty() and stream.retired_payloads.is_empty(),"nested retirement drains every payload and shape after each body leaves physics")
	check(later.payloads==32 and later.shapes==64 and later.detached,"deferred arrivals retire exactly once after leaving physics")
	stream.free();await process_frame

func check_root_priority()->void:
	var focus:=Vector3(960,110,1310)
	var initial:Dictionary=planner.requests(focus,true,{}, {},[])
	var tiles:Dictionary={}
	for key:Vector3i in initial.requested_keys:
		if key.z<=32:tiles[key]={"dirty":false}
	var planned:Dictionary=planner.requests(focus,true,tiles,initial.split_state,[])
	var optional_seen:=false
	var roots_first:=true
	var roots:=0
	for key:Vector3i in planned.requests:
		if planned.activation_keys.has(key):continue
		if key.z==256:
			roots+=1;roots_first=roots_first and not optional_seen
		else:optional_seen=true
	check(roots==64 and roots_first,"missing whole-world coverage precedes optional refinement after physical activation")
	check(planned.requests[0]==initial.requests[0] or planned.activation_keys.has(planned.requests[0]),"near collision activation remains ahead of distant roots")
	# The first child can become visible before its coarse parent arrives.
	# That parent may no longer replace the finer cut. The three other children
	# are now actual coverage dependencies, even outside the collision radius.
	var arrival:=Vector3(96,90,128)
	var parent:=Vector3i(256,0,256)
	var child:=Vector3i(256,0,128)
	var partial:Dictionary={parent:{"dirty":false},child:{"dirty":false}}
	var visible:Array[Vector3i]=[child]
	var regional:=CutStream.new()
	regional.planner=planner
	regional.focus=arrival
	regional.tiles[child]={"dirty":false}
	regional.visible_cut=visible.duplicate()
	regional.backend.regional_water=true
	var early:=regional._plan_requests()
	check(not early.has(parent) and regional.requested_keys.has(parent),"regional arrival defers a hidden parent that cannot replace a visible child")
	check(early.has(Vector3i(384,0,128)) and early.has(Vector3i(256,128,128)) and early.has(Vector3i(384,128,128)),"arrival still builds every sibling needed to close the missing terrain")
	regional.initial_loading=false
	check(not regional._plan_requests().has(parent),"taking control does not release a backlog of unusable coarse terrain")
	regional.focus=Vector3(1750,90,1750)
	check(regional._plan_requests().has(parent),"travelling beyond refinement range restores the coarse fallback immediately")
	regional.focus=arrival
	regional.initial_loading=true
	regional.backend.regional_water=false
	check(regional._plan_requests().has(parent),"offline startup preserves its original request set")
	regional.backend.regional_water=true
	regional.visible_cut.clear()
	regional.tiles.clear()
	check(regional._plan_requests().has(parent),"uncovered regional terrain still requests its missing parent")
	regional.free()
	var late:Dictionary=planner.requests(arrival,true,partial,{},visible)
	var incomplete:Dictionary=planner.coverage_available(partial,late.split_state,visible)
	check(incomplete["keys"].has(child) and not incomplete.covered_roots.has(parent),"late parent cannot erase previously visible finer terrain or claim readiness")
	var distant:int=late.requests.find(Vector3i(1792,1792,256))
	var ahead:=distant>0
	for bridge:Vector3i in [Vector3i(384,0,128),Vector3i(256,128,128),Vector3i(384,128,128)]:
		var rank:int=late.requests.find(bridge)
		ahead=ahead and rank>=0 and rank<distant and not late.activation_keys.has(bridge)
		partial[bridge]={"dirty":false}
	check(ahead,"missing siblings of visible local terrain precede unrelated far roots without stealing collision priority")
	var complete:Dictionary=planner.coverage_available(partial,late.split_state,visible)
	check(complete.covered_roots.has(parent) and complete["keys"].has(child) and not complete["keys"].has(parent),"completing the siblings closes coverage without downgrading the visible child")
