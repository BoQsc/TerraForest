# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Pack=preload("res://addons/tf_authoring/building_pack.gd")
const Definition=preload("res://addons/tf_content/prefab_definition.gd")
class CpuBoundary extends RefCounted:
	static func read(path:String)->Dictionary:
		# A published name may briefly be unreadable on Windows. Do not parse an
		# empty read as a response; a persistent invalid response still times out.
		var data:=FileAccess.get_file_as_bytes(path)
		if data.is_empty():return {}
		var parser:=JSON.new()
		if parser.parse(data.get_string_from_utf8())!=OK or not parser.data is Dictionary:return {}
		return parser.data
class MeasuredExport extends "res://addons/tf_authoring/building_pack.gd":
	var probe_directory:=""
	var trial_index:=0
	func _work(snapshots:Array[Dictionary],identity:String,version:String,requires:Dictionary,pending:String)->Dictionary:
		var stem:=probe_directory.path_join(str(trial_index)+"_worker")
		var request:=FileAccess.open(stem+".request.pending",FileAccess.WRITE)
		if request==null:return {"ok":false,"reason":"Worker CPU boundary unavailable"}
		request.store_string(JSON.stringify({"pid":OS.get_process_id()}));request.close()
		if DirAccess.rename_absolute(stem+".request.pending",stem+".request.json")!=OK:return {"ok":false,"reason":"Worker CPU request unavailable"}
		var until:=Time.get_ticks_msec()+5000
		var ack:Dictionary={}
		while ack.is_empty() and Time.get_ticks_msec()<until:
			if FileAccess.file_exists(stem+".ack.json"):ack=CpuBoundary.read(stem+".ack.json")
			if ack.is_empty():OS.delay_msec(1)
		if not ack.get("ok",false):return {"ok":false,"reason":"Worker CPU counter unavailable"}
		var began:=Time.get_ticks_usec()
		var result:Dictionary=super._work(snapshots,identity,version,requires,pending)
		result.worker_elapsed_us=Time.get_ticks_usec()-began
		return result
class BoundaryCancel extends "res://addons/tf_authoring/building_pack.gd":
	var boundary:=2
	var probes:=0
	func _cancel_requested()->bool:
		probes+=1
		return probes>=boundary or super._cancel_requested()
class ModelTool extends RefCounted:
	var catalog:Array[Dictionary]=[]
class Rig extends Node3D:
	var structures=preload("res://addons/structures/structures_world.gd").new()
	var model_tool:=ModelTool.new()
	var prefab_library=preload("res://addons/structures/prefab_library.gd").new()
	func authoring_sources()->Array[Dictionary]:return []
	func publish_authoring_variant(_asset:Resource)->void:pass
var failures:=0
var checks:=0
var cpu_probe:=""
func cpu_boundary(trial:int,point:String)->Dictionary:
	if cpu_probe.is_empty():return {}
	var stem:=cpu_probe.path_join(str(trial)+"_"+point)
	var file:=FileAccess.open(stem+".request.pending",FileAccess.WRITE)
	if file==null:return {}
	file.store_string(JSON.stringify({"pid":OS.get_process_id()}));file.close()
	if DirAccess.rename_absolute(stem+".request.pending",stem+".request.json")!=OK:return {}
	var until:=Time.get_ticks_msec()+5000
	var value:Dictionary={}
	while value.is_empty() and Time.get_ticks_msec()<until:
		if FileAccess.file_exists(stem+".ack.json"):value=CpuBoundary.read(stem+".ack.json")
		if value.is_empty():await process_frame
	return value
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	# Match the ordinary client's frame-driven job polling; an uncapped
	# headless loop otherwise charges thousands of artificial polls to each job.
	Engine.max_fps=60
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--process-cpu-probe="):cpu_probe=argument.trim_prefix("--process-cpu-probe=")
	var fixture:="user://building_addon_export";DirAccess.make_dir_recursive_absolute(fixture)
	var context:=Context.new();var rig:=Rig.new();rig.prefab_library.directory=fixture.path_join("library");root.add_child(rig);rig.add_child(rig.structures);context.bind_scene(rig)
	check(rig.structures.prepare(),"ordinary native structures prepare before optional definitions")
	rig.model_tool.catalog=preload("res://addons/structures/furniture_catalog.gd").register(rig.structures)
	check(not rig.model_tool.catalog.is_empty() and rig.structures.seal(),"actual builtin furniture is admitted before the ordinary catalog seals")
	for path:String in ["tf_runtime","tf_content","tf_authoring","addon_scene_workshop","addon_building_props"]:check(context.packages.stage("res://addons/"+path+"/module.json",true).ok,"stage "+path)
	check(context.packages.activate("example.building_props").ok and context.packages.activate("example.scene_workshop").ok,"actual independent prop and scene workshop activate")
	var editors:Array[Dictionary]=context.packages.entries("editor.tool")
	if editors.size()!=1:context.close();rig.free();quit(1);return
	var session:RefCounted=editors[0].value;var panel:Control=session.create_panel();root.add_child(panel)
	var discovered:Dictionary=Definition.models(context.packages._active["example.scene_workshop"].context)
	var faithful:=true
	for item:Dictionary in rig.model_tool.catalog:
		if not item.get("mesh") is Mesh or not is_instance_valid(item.get("collection")):faithful=false;continue
		var identity:String=item.collection.stats().asset_id
		faithful=faithful and discovered.has(identity) and discovered[identity].get("mesh")==item.mesh and discovered[identity].bounds==item.collection.survey_prototype_bounds() and discovered[identity].package=="terraforest.content"
	check(faithful,"automatic source definitions preserve actual registered prototype mesh, bounds and owner")
	check(session.new_scene(1).ok,"ordinary New scene creates the authoring document")
	# Drive the existing coordinate controls, then Save variant. This creates a
	# small original shelter; no prefab fixture is injected into the source list.
	for cell:Vector3i in [Vector3i(0,0,0),Vector3i(0,0,1),Vector3i(0,0,2),Vector3i(0,0,3),Vector3i(0,0,4),Vector3i(0,1,0),Vector3i(0,1,1),Vector3i(0,1,2),Vector3i(0,1,3),Vector3i(0,1,4),Vector3i(0,2,0),Vector3i(0,2,1),Vector3i(0,2,2),Vector3i(0,2,3),Vector3i(0,2,4),Vector3i(0,3,0),Vector3i(0,3,1),Vector3i(0,3,2),Vector3i(0,3,3),Vector3i(0,3,4),Vector3i(1,0,0),Vector3i(1,0,1),Vector3i(1,0,2),Vector3i(1,0,3),Vector3i(1,0,4),Vector3i(1,1,0),Vector3i(1,1,4),Vector3i(1,2,0),Vector3i(1,2,4),Vector3i(1,3,0),Vector3i(1,3,1),Vector3i(1,3,2),Vector3i(1,3,3),Vector3i(1,3,4),Vector3i(2,0,0),Vector3i(2,0,1),Vector3i(2,0,2),Vector3i(2,0,3),Vector3i(2,0,4),Vector3i(2,1,4),Vector3i(2,2,0),Vector3i(2,2,4),Vector3i(2,3,0),Vector3i(2,3,1),Vector3i(2,3,2),Vector3i(2,3,3),Vector3i(2,3,4),Vector3i(3,0,0),Vector3i(3,0,1),Vector3i(3,0,2),Vector3i(3,0,3),Vector3i(3,0,4),Vector3i(3,1,0),Vector3i(3,1,4),Vector3i(3,2,0),Vector3i(3,2,4),Vector3i(3,3,0),Vector3i(3,3,1),Vector3i(3,3,2),Vector3i(3,3,3),Vector3i(3,3,4),Vector3i(4,0,0),Vector3i(4,0,1),Vector3i(4,0,2),Vector3i(4,0,3),Vector3i(4,0,4),Vector3i(4,1,0),Vector3i(4,1,1),Vector3i(4,1,2),Vector3i(4,1,3),Vector3i(4,1,4),Vector3i(4,2,0),Vector3i(4,2,1),Vector3i(4,2,2),Vector3i(4,2,3),Vector3i(4,2,4),Vector3i(4,3,0),Vector3i(4,3,1),Vector3i(4,3,2),Vector3i(4,3,3),Vector3i(4,3,4)]:
		for axis in 3:panel.coordinates[axis].value=cell[axis]
		panel.material_picker.select(1);panel.apply()
	panel.variant_name.text="Original timber shelter";check(panel.save_variant(),"ordinary Save variant publishes the original block design")
	var first:Resource=panel.last_saved
	check(first.get_records()==load("res://tests/fixtures/building_pack_source.tres").get_records(),"ordinary editor action replay matches the independent cabin record oracle")
	var builtin:String=rig.model_tool.catalog[0].collection.stats().asset_id
	var builtin_at:=-1
	for i in panel.objects.item_count:
		if panel.objects.get_item_metadata(i)==builtin:builtin_at=i
	check(builtin_at>=0,"builtin model definition is discovered by the real workshop object picker")
	if builtin_at>=0:
		panel.objects.select(builtin_at);panel.coordinates[0].value=2;panel.coordinates[1].value=1;panel.coordinates[2].value=2;panel.add_object()
	panel.variant_name.text="Original furnished shelter";check(panel.save_variant(),"ordinary authoring adds admitted builtin furniture and saves a distinct immutable variant")
	var second:Resource=panel.last_saved
	var key:="example.building_props.wooden_post";var at:=-1
	for i in panel.objects.item_count:
		if panel.objects.get_item_metadata(i)==key:at=i
	check(at>=0,"optional native model is discovered by the real workshop object picker")
	if at>=0:
		panel.objects.select(at);panel.coordinates[0].value=6;panel.coordinates[1].value=1;panel.coordinates[2].value=0;panel.add_object()
	panel.variant_name.text="Original shelter with post";check(panel.save_variant(),"ordinary authoring adds a dependency-owned object and saves a distinct immutable variant")
	var third:Resource=panel.last_saved;var assets:Array[Resource]=[first,second,third]
	check(first.get_model_attachments().is_empty() and second.get_model_attachments().size()==1 and third.get_model_attachments().size()==2,"three saved variants prove blocks, builtin furniture and an optional prop")
	var before:PackedByteArray=session.capture_state();var pack:=Pack.new()
	check(not pack.begin(context.packages._active["example.scene_workshop"].context,assets,"example.shelters","1.0.0",fixture.path_join("refused"),false).ok,"unknown/unconfirmed design rights refuse before filesystem publication")
	var export_scope:RefCounted=context.packages._active["example.scene_workshop"].context
	check(not pack.begin(export_scope,[first,first],"example.duplicate","1.0.0",fixture.path_join("duplicate"),true).ok,"duplicate immutable definition identities refuse before publication")
	var oversized:Array[Resource]=[]
	for i in 33:oversized.append(first)
	check(not pack.begin(export_scope,oversized,"example.oversized","1.0.0",fixture.path_join("oversized"),true).ok,"export refuses more than 32 definitions without dropping a selection")
	var inherited:Resource=first.duplicate(true);inherited.set_meta("tf_variant_source",{"kind":"prefab","id":"unresolved-ancestor"})
	check(not pack.begin(export_scope,[inherited],"example.inherited","1.0.0",fixture.path_join("inherited"),true).ok,"inherited design cannot silently gain original redistribution rights")
	check(not pack.begin(export_scope,assets,"../invalid","broken",fixture.path_join("invalid"),true).ok,"invalid package identity/version refuses before worker admission")
	check(not pack.begin(export_scope,assets,"example.occupied","1.0.0",fixture.path_join("library"),true).ok,"existing personal library is never overwritten as an export destination")
	var started:Dictionary=session.begin_export(1,PackedStringArray([first.get_meta("tf_variant_id"),second.get_meta("tf_variant_id"),third.get_meta("tf_variant_id")]),"example.shelters","1.0.0",fixture.path_join("export"),true)
	check(started.ok,"actor-owned export freezes the selected actual saved definitions")
	var competitor:=Pack.new()
	check(not competitor.begin(context.packages._active["example.scene_workshop"].context,assets,"example.competitor","1.0.0",fixture.path_join("export"),true).ok,"another workshop cannot publish into the same owned destination")
	competitor.close()
	check(not session.begin_export(1,PackedStringArray(),"other.pack","1.0.0",fixture.path_join("other"),true).ok,"one owned export job is admitted")
	check(not context.packages.disable("example.building_props").ok,"export lease defers removing a referenced model dependency")
	var result:Dictionary={};var deadline:=Time.get_ticks_msec()+10000
	while result.is_empty() and Time.get_ticks_msec()<deadline:
		await process_frame;result=session.poll_export(1)
	check(result.get("ok",false),"runtime worker publishes one complete folder and prepared ZIP")
	if result.get("ok",false):
		var archive:=ZIPReader.new();check(archive.open(result.archive)==OK,"generated prepared ZIP opens without Python or editor export")
		var entry:=archive.read_file("addon_building_pack/entry.gd").get_string_from_utf8();check(entry.contains("prefab_provider.gd") and entry.split("\n",false).size()==2,"entry is generated and contains no manual API definition")
		var manifest:Dictionary=JSON.parse_string(archive.read_file("addon_building_pack/module.json").get_string_from_utf8())
		check(manifest.requires.has("example.building_props") and not manifest.requires.has("example.scene_workshop"),"dependencies derive from actual model owners, never source ancestry")
		check(FileAccess.get_file_as_string(result.path.path_join("addon_building_pack.sha256")).begins_with(result.sha256),"ZIP digest accompanies the exact published artifact")
		archive.close()
		var original:Dictionary=Definition.inspect(first,Definition.models(context.packages._active["example.scene_workshop"].context))
		var reopened:Resource=ResourceLoader.load(result.path.path_join("addon_building_pack/buildings/"+original.id+".res"),"",ResourceLoader.CACHE_MODE_IGNORE)
		check(Definition.inspect(reopened,Definition.models(context.packages._active["example.scene_workshop"].context)).fingerprint==original.fingerprint,"portable native definition preserves full identity, data and metadata")
		var out:=FileAccess.open(fixture.path_join("export_proof.json"),FileAccess.WRITE);out.store_string(JSON.stringify(result));out.close()
	check(session.capture_state()==before and session.saved_variants().size()==3,"export leaves exact draft bytes and personal library intact")
	check(not session.begin_export(2,PackedStringArray(),"other.pack","1.0.0",fixture.path_join("unauthorized"),true).ok,"foreign actor cannot start export")
	var scope:RefCounted=context.packages._active["example.scene_workshop"].context
	check(pack.begin(scope,assets,"example.cancelled","1.0.0",fixture.path_join("cancelled"),true).ok,"cancellation starts a separate bounded job")
	pack.cancel();var cancelled:Dictionary={}
	while cancelled.is_empty():await process_frame;cancelled=pack.poll()
	check(not cancelled.ok and not DirAccess.dir_exists_absolute(fixture.path_join("cancelled")),"cancellation leaves no selectable or partial destination")
	check(not DirAccess.dir_exists_absolute(fixture.path_join("cancelled.pending")),"completed cancellation retires its exact receipt-owned staging")
	for boundary in [2,4]:
		var phased:=BoundaryCancel.new();phased.boundary=boundary
		var path:=fixture.path_join("cancel_boundary_"+str(boundary))
		check(phased.begin(scope,assets,"example.boundary","1.0.0",path,true).ok,"bounded export starts for cancellation boundary "+str(boundary))
		var stopped:Dictionary={}
		while stopped.is_empty():await process_frame;stopped=phased.poll()
		check(not stopped.ok and not DirAccess.dir_exists_absolute(path) and not DirAccess.dir_exists_absolute(path+".pending"),"known prepared bytes retire safely at native/ZIP cancellation boundary "+str(boundary))
		phased.close()
	var changed_path:=fixture.path_join("changed")
	check(pack.begin(scope,assets,"example.changed","1.0.0",changed_path,true).ok,"changed-staging refusal starts an owned export")
	deadline=Time.get_ticks_msec()+10000
	while pack._thread.is_alive() and Time.get_ticks_msec()<deadline:await process_frame
	var foreign:=changed_path+".pending/unowned.txt"
	var foreign_file:=FileAccess.open(foreign,FileAccess.WRITE)
	check(foreign_file!=null,"test adds an unowned file after the export worker has completed")
	if foreign_file!=null:foreign_file.store_string("retain these bytes");foreign_file.close()
	pack.cancel();var changed:Dictionary={}
	while changed.is_empty():await process_frame;changed=pack.poll()
	check(not changed.ok and changed.get("retained_folder")==changed_path+".pending" and FileAccess.get_file_as_string(foreign)=="retain these bytes","cancel refuses to delete edited or unowned staging files")
	check(not DirAccess.dir_exists_absolute(changed_path),"unsafe staging never becomes a selectable exported package")
	var raced_path:=fixture.path_join("raced")
	check(pack.begin(scope,assets,"example.raced","1.0.0",raced_path,true).ok,"destination-race proof starts an owned export")
	deadline=Time.get_ticks_msec()+10000
	while pack._thread.is_alive() and Time.get_ticks_msec()<deadline:await process_frame
	DirAccess.make_dir_absolute(raced_path)
	var existing:=FileAccess.open(raced_path.path_join("existing.txt"),FileAccess.WRITE);existing.store_string("preserve prior destination");existing.close()
	var raced:Dictionary={}
	while raced.is_empty():await process_frame;raced=pack.poll()
	check(not raced.ok and FileAccess.get_file_as_string(raced_path.path_join("existing.txt"))=="preserve prior destination" and not DirAccess.dir_exists_absolute(raced_path+".pending"),"destination race preserves existing output and retires only verified staging")
	check(session.capture_state()==before and session.saved_variants().size()==3,"publication faults leave the original draft and personal variants intact")
	var ready_times:Array[int]=[];var cpu_times:Array[int]=[]
	for trial in 5:
		var measured_pack:=MeasuredExport.new()
		measured_pack.probe_directory=cpu_probe;measured_pack.trial_index=trial
		var boundary:Dictionary=await cpu_boundary(trial,"begin")
		var clock:=Time.get_ticks_usec()
		var admitted:Dictionary=measured_pack.begin(scope,assets,"example.measured","1.0.0",fixture.path_join("measured_"+str(trial)),true)
		var cpu:=Time.get_ticks_usec()-clock;var measured:Dictionary={}
		deadline=Time.get_ticks_msec()+10000
		while admitted.ok and measured.is_empty() and Time.get_ticks_msec()<deadline:
			await process_frame
			var poll_start:=Time.get_ticks_usec();measured=measured_pack.poll();cpu+=Time.get_ticks_usec()-poll_start
		ready_times.append(Time.get_ticks_usec()-clock)
		var ended:Dictionary=await cpu_boundary(trial,"end")
		check(boundary.get("ok",false) and ended.get("ok",false),"actual process CPU counters are available for complete export "+str(trial))
		cpu_times.append(cpu+int(ended.get("worker_cpu_us",10000000)))
		check(admitted.ok and measured.get("ok",false),"measured export publishes all three definitions: trial "+str(trial))
		measured_pack.close()
	ready_times.sort();cpu_times.sort()
	print("BUILDING_EXPORT_COST ",JSON.stringify({"samples":5,"ready_p95_us":ready_times[4],"active_cpu_p95_us":cpu_times[4],"scope":"Windows worker CPU from probe release through completion, plus complete main-thread request/poll elapsed bound. Probe setup/lifetime and whole-process counters retained separately; OS CPU accounting granularity applies."}))
	check(ready_times[4]<=1000000 and cpu_times[4]<=50000,"three-definition runtime export meets frozen 1 s readiness and 50 ms active CPU p95 budgets")
	pack.close();context.close();panel.free();rig.free()
	print("BUILDING_ADDON_EXPORT checks=",checks," failures=",failures);quit(int(failures>0))
