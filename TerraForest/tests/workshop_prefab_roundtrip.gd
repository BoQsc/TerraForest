# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func payload(asset:Resource)->Dictionary:
	var metadata:Dictionary={}
	for key:StringName in asset.get_meta_list():metadata[key]=asset.get_meta(key)
	var properties:Dictionary={}
	for field:Dictionary in asset.get_property_list():
		var key:String=field.name
		if int(field.usage)&PROPERTY_USAGE_STORAGE and key not in ["script","records","model_attachments","attachment_envelope","resource_name"] and not key.begins_with("metadata/"):properties[key]=asset.get(key)
	return {"records":asset.get_records(),"models":asset.get_model_attachments(),"envelope":asset.get_attachment_envelope(),"name":asset.resource_name,"metadata":metadata,"properties":properties}
func identity(asset:Resource)->Dictionary:
	var bounds:Dictionary={}
	# Native unit fixture supplies bounded definitions; integrated workspace tests
	# resolve the actual registered mesh bounds from the ordinary world host.
	for item:Dictionary in asset.get_model_attachments():bounds[item.model]=AABB(Vector3(-.5,-.5,-.5),Vector3.ONE)
	return {"package":"test.fixture","asset":"fixture","revision":"original","document_to_source":Transform3D.IDENTITY,"model_bounds":bounds}
func run()->void:
	check(ClassDB.class_exists("NativeAuthoringDocument"),"real native document is registered for automatic discovery")
	if not ClassDB.class_exists("NativeAuthoringDocument"):quit(1);return
	var sources:Array[Resource]=[load("res://addons/structures/prefabs/brick_cottage.tres"),preload("res://addons/structures/furniture_catalog.gd").furnished_cottage(true,true),preload("res://addons/structures/mine_catalog.gd").entrance()]
	var wide:Resource=ClassDB.instantiate("NativeBlockPrefab");wide.configure(PackedInt32Array([-4,-1,-6,1,40,0,0,33]));wide.set_meta("unknown_nested",{"version":17,"flags":[true,"preserved",Vector3(-2,3,4)]});wide.resource_name="Wide signed source";wide.resource_local_to_scene=true;sources.append(wide)
	wide.set_meta("value_types",[NodePath("one/two:part"),Rect2(1,2,3,4),Rect2i(1,2,3,4),Vector2i(-2,4),Vector4(1,2,3,4),Vector4i(1,2,3,4),Quaternion.IDENTITY,Transform2D.IDENTITY,Basis.IDENTITY,Projection.IDENTITY,Color(.1,.2,.3,.4),PackedVector2Array([Vector2.ONE]),PackedVector3Array([Vector3.ONE]),PackedVector4Array([Vector4(1,2,3,4)]),PackedColorArray([Color.RED]),PackedFloat64Array([PI]),PackedInt64Array([9223372036854775807])])
	var only:Resource=ClassDB.instantiate("NativeBlockPrefab");only.configure_model_attachments([{"model":"fixture/chest/v1","transform":Transform3D(Basis.IDENTITY,Vector3(-2,1,4))}]);only.configure_attachment_envelope(AABB(Vector3(-3,0,3),Vector3(3,3,3)));sources.append(only)
	var cost:Array=[]
	for source:Resource in sources:
		var original:=payload(source);var document:RefCounted=ClassDB.instantiate("NativeAuthoringDocument");var descriptor:=identity(source)
		check(document.open_source(source,descriptor).ok and payload(document.capture_asset())==original,"complete detached import/export: "+source.resource_name)
		check(document.source_identity()==descriptor,"explicit source relation and identity survive without coordinate normalization")
		var saved:PackedByteArray=document.capture_state();var revision:int=document.revision()
		check(not saved.is_empty() and saved.size()<=1048576 and document.validate_state(saved),"bounded versioned full-document state validates")
		var clone:RefCounted=ClassDB.instantiate("NativeAuthoringDocument")
		check(clone.restore_state(saved) and clone.capture_state()==saved and payload(clone.capture_asset())==original,"fresh native owner restores all metadata, blocks, models and envelope")
		var projection:Node3D=ClassDB.instantiate("NativeBlockWorld")
		check(projection.restore_snapshot(document.capture_blocks()) and projection.stats().cells==source.get_cell_count(),"preview uses the native block projection of this same document")
		projection.free()
		var detached:Resource=document.capture_asset();detached.set_meta("external_edit",true)
		check(document.capture_state()==saved and payload(source)==original,"exported Resource cannot mutate document or original source")
		check(document.stage_open(sources[0],identity(sources[0])).ok and document.capture_state()==saved and not document.apply(PackedInt32Array([0,0,0,1]),[],revision).ok and document.cancel_open() and document.capture_state()==saved,"staged open stays detached, rejects competing mutation and cancels without publication")
		var broken:=saved.duplicate();broken[broken.size()-1]^=1
		check(not document.validate_state(broken) and not document.restore_state(broken) and not document.restore_state(saved.slice(0,saved.size()-1)) and document.capture_state()==saved,"bad checksum and truncation refuse before decoding or mutation")
		var times:Array[int]=[]
		for sample in 21:
			var start:=Time.get_ticks_usec();var result:Dictionary=document.open_source(source,descriptor);times.append(Time.get_ticks_usec()-start)
			if not result.ok:failures+=1
		times.sort();cost.append({"source":source.resource_name,"cells":source.get_cell_count(),"models":source.get_model_attachments().size(),"open_p50_us":times[10],"open_p95_us":times[19],"open_max_us":times[20]})
		check(times[19]<=1000,"representative native open meets frozen 1 ms p95 budget: "+source.resource_name)
		check(payload(source)==original,"all repeated imports leave source byte values intact")
	var document:RefCounted=ClassDB.instantiate("NativeAuthoringDocument");document.open_source(wide,identity(wide));var baseline:PackedByteArray=document.capture_state()
	check(not document.open_source(only,{"model_bounds":{}}).ok and document.capture_state()==baseline,"missing dependency refuses before replacing working source")
	var unsafe:Resource=wide.duplicate(true);unsafe.set_meta("live_object",RefCounted.new())
	check(not document.open_source(unsafe,identity(unsafe)).ok and document.capture_state()==baseline,"unrepresentable live-object metadata refuses atomically")
	var huge:Resource=wide.duplicate(true);huge.set_meta("oversized","x".repeat(1048577))
	check(not document.open_source(huge,identity(huge)).ok and document.capture_state()==baseline,"over-limit source refuses without clipping or quota change")
	var unicode:Resource=wide.duplicate(true);unicode.set_meta("unicode","😀".repeat(270000))
	check(not document.open_source(unicode,identity(unicode)).ok and document.capture_state()==baseline,"exact final byte gate rejects UTF-8 expansion without a partial open")
	var objects:Array[Node]=[];unsafe=wide.duplicate(true);unsafe.set_meta("typed_live_objects",objects)
	check(not document.open_source(unsafe,identity(unsafe)).ok and document.capture_state()==baseline,"empty object-typed metadata cannot carry a live class/script type into value-only state")
	# One compound change has exactly one history entry and one new revision.
	document.open_source(only,identity(only));baseline=document.capture_state();var old:Resource=document.capture_asset();var item:Dictionary=old.get_model_attachments()[0];var moved:=item.duplicate(true);moved.transform.origin+=Vector3(2,0,0)
	var before_revision:int=document.revision();var result:Dictionary=document.apply(PackedInt32Array([0,0,0,65]),[{"index":0,"value":moved}],before_revision);var changed:PackedByteArray=document.capture_state()
	check(result.ok and result.changed and document.revision()==before_revision+1 and document.stats().undo_steps==1,"block plus attachment commit is one native revision/history transaction")
	check(document.undo(document.revision()).ok and document.capture_state()==baseline and document.redo(document.revision()).ok and document.capture_state()==changed,"compound undo/redo restores exact full state including attachment envelope")
	check(not document.apply(PackedInt32Array([1,0,0,1]),[],before_revision).ok and document.capture_state()==changed,"stale compound edit cannot publish")
	check(not document.apply(PackedInt32Array([1,0,0,1]),[{"index":9,"value":moved}],document.revision()).ok and document.capture_state()==changed,"invalid attachment cannot partially publish valid block portion")
	var revision:int=document.revision();var steps:int=document.stats().undo_steps
	check(document.apply(PackedInt32Array([0,0,0,65]),[],revision).ok and document.revision()==revision and document.stats().undo_steps==steps,"identical native edit keeps revision, history and redo chain quiet")
	check(document.select(AABB(Vector3.ZERO,Vector3.ONE),PackedInt32Array([0])).ok and document.transform_selection(Vector3i(3,0,0),1,false,false,document.revision()).ok,"selected cells and models move/rotate through one compound operation")
	var transformed:PackedByteArray=document.capture_state()
	check(document.undo(document.revision()).ok and document.capture_state()==changed and document.redo(document.revision()).ok and document.capture_state()==transformed,"move/rotation retains exact material words and original pivot on undo/redo")
	check(document.select(AABB(Vector3(3,0,0),Vector3.ONE),PackedInt32Array([0])).ok and document.transform_selection(Vector3i(3,0,0),0,true,false,document.revision()).ok and document.stats().models==2,"duplicate uses the same canonical native blocks and attached models")
	var duplicated:PackedByteArray=document.capture_state()
	check(document.undo(document.revision()).ok and document.capture_state()==transformed and document.redo(document.revision()).ok and document.capture_state()==duplicated,"compound duplicate has exact single-step history")
	for index in 150:document.apply(PackedInt32Array([index,5,0,1]),[],document.revision())
	check(document.stats().undo_steps==128 and document.stats().history_bytes<=2097152,"native compound history retains fixed step/byte budgets without whole-source snapshots")
	print("WORKSHOP_SOURCE_COST ",JSON.stringify(cost))
	print("WORKSHOP_PREFAB_ROUNDTRIP checks=",checks," failures=",failures);quit(int(failures>0))
