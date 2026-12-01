# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const AuthoringPanel=preload("res://addons/player_runtime/authoring_panel.gd")
const Command=preload("res://addons/tf_runtime/api/command.gd")
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func setup(include_tool:bool,role:String="client")->RefCounted:
	var context:=Context.new(role);var host:RefCounted=context.packages
	for path:String in ["res://addons/tf_runtime/module.json","res://addons/tf_authoring/module.json"]:host.stage(path,true)
	if include_tool:host.stage("res://addons/addon_scene_workshop/module.json",true)
	var active:Dictionary=host.activate("example.scene_workshop" if include_tool else "terraforest.authoring")
	if not active.ok:print("AUTHORING_SETUP ",active)
	return context
func archive(context:RefCounted)->PackedByteArray:
	var sections:Dictionary=context.saves.capture().sections;sections["terrain"]=PackedByteArray([69,68,73,84]);return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func run()->void:
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	blocks.configure_history(2097152,128);var empty:PackedByteArray=blocks.capture_snapshot()
	check(blocks.set_cells(PackedInt32Array([0,0,0,1])) and blocks.get_cell(Vector3i.ZERO)==1,"existing native edit operation authors a real cell")
	var native_saved:PackedByteArray=blocks.capture_snapshot()
	check(blocks.undo() and blocks.capture_snapshot()==empty and blocks.redo() and blocks.capture_snapshot()==native_saved,"existing native undo redo and snapshots preserve authored bytes")
	check(FileAccess.file_exists("res://addons/tf_authoring/authoring_session.gd"),"package authoring session uses actual native operations and opaque save ownership")
	check(FileAccess.file_exists("res://addons/player_runtime/authoring_panel.gd"),"generic game panel discovers independent editor providers")
	blocks.free()
	var context:=setup(true);var host:RefCounted=context.packages;var entries:Array=host.entries("editor.tool")
	check(entries.size()==1,"independent scene workshop publishes its actual editor object through ordinary discovery")
	if entries.size()!=1:context.close();quit(1);return
	check(context.saves.begin_restore({},1) and context.saves.advance_restore(0),"editor provider establishes ordinary shared save ownership")
	check(context.saves.has_signal("state_changed"),"owned package document changes can notify the host save boundary")
	var session:RefCounted=entries[0].value;var panel:=AuthoringPanel.new();panel.bind(host);panel.hide();root.add_child(panel)
	check(panel.tools.is_empty(),"closed authoring UI creates no preview viewports or controls")
	panel.show();await process_frame
	check(panel.tools.has("example.scene_workshop"),"opening the generic authoring panel creates the independent tool lazily")
	if not panel.tools.has("example.scene_workshop"):context.close();panel.free();quit(1);return
	var workspace:Control=panel.tools["example.scene_workshop"].control
	var notices:Array=[];context.saves.state_changed.connect(func(identity:String):notices.append(identity))
	workspace.apply();var first:PackedByteArray=session.capture_state();var revision:int=session.revision()
	check(session.document.get_cell(Vector3i.ZERO)==1 and workspace.preview.capture_snapshot()==first,"ordinary authoring control edits the real native document and exact preview snapshot")
	workspace.apply();check(session.revision()==revision and session.capture_state()==first,"identical edit is a successful no-op without revision or history churn")
	check(notices.size()==1 and notices[0]==session.identity,"actual committed document event marks save state once while no-op stays quiet")
	workspace.coordinates[0].value=1;workspace.material_picker.select(1);workspace.apply();var second:PackedByteArray=session.capture_state()
	check(session.document.get_cell(Vector3i(1,0,0))==33 and session.undo(1).ok and session.capture_state()==first,"native authored material edit and undo restore exact previous bytes")
	check(session.redo(1).ok and session.capture_state()==second and workspace.preview.capture_snapshot()==second,"native redo publishes the same document bytes to the actual preview")
	check(not session.edit(2,Vector3(2,0,0),1).ok and not session.edit(1,Vector3.INF,1).ok and not session.edit(1,Vector3(32,0,0),1).ok and not session.edit(1,Vector3(2,0,0),4294967297).ok and session.capture_state()==second,"invalid author bounds and integer narrowing refuse before native mutation")
	var asset:Resource=session.capture_asset();var placed:Node3D=ClassDB.instantiate("NativeBlockWorld")
	check(asset!=null and asset.get_cell_count()==2 and placed.place_prefab(asset,Vector3i.ZERO,0) and placed.capture_snapshot()==second,"authored scene captures the existing native prefab consumed by ordinary native placement")
	placed.free();var saved:=archive(context);var old:WeakRef=weakref(workspace)
	check(not saved.is_empty() and host.disable("example.scene_workshop").ok and panel.tools.is_empty() and archive(context)==saved,"live disable retires the tool and retains exact authored native state")
	await process_frame;check(old.get_ref()==null,"revoked editor controls and preview nodes are released")
	check(host.forget("example.scene_workshop"),"editor metadata can be absent while its authored package data remains")
	var notice_count:=notices.size();session.changed.emit();check(notices.size()==notice_count,"retired provider cannot notify the previous save owner")
	context.close();panel.free();await process_frame
	context=setup(false);host=context.packages;panel=AuthoringPanel.new();panel.bind(host);root.add_child(panel)
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(decoded.get("ok",false) and context.saves.begin_restore(decoded.sections,2) and context.saves.advance_restore(0) and archive(context)==saved,"fresh host without editor restores and resaves all authored data byte-for-byte")
	check(host.stage("res://addons/addon_scene_workshop/module.json",true).ok and host.activate("example.scene_workshop").ok and panel.tools.has("example.scene_workshop"),"reinstalling the editor restores its controls through the same generic factory")
	session=host.entries("editor.tool")[0].value;workspace=panel.tools["example.scene_workshop"].control
	check(session.capture_state()==second and workspace.preview.capture_snapshot()==second and session.document.get_cell(Vector3i(1,0,0))==33,"restored editor resumes original authored geometry and materials")
	var actor:=RefCounted.new();var rival:=RefCounted.new();var bus:RefCounted=context.commands
	check(bus.register(session.edit,session.revision,"example.scene_workshop") and bus.register(session.undo,session.revision,"example.scene_workshop") and bus.bind_actor(actor,1) and bus.bind_actor(rival,2),"same real editor methods bind to the existing reflected authority dispatcher")
	var request:=Command.new(1,&"example.scene_workshop.edit",[Vector3(2,0,0),65],session.revision());var response:Dictionary=bus.execute(actor,request);var after_edit:PackedByteArray=session.capture_state()
	check(response.ok and response.changed and bus.execute(actor,request)==response and session.capture_state()==after_edit,"serialized editor command and duplicate retry mutate the native document once")
	check(not bus.execute(actor,Command.new(2,&"example.scene_workshop.edit",[Vector3(3,0,0),1],request.expected_revision)).ok and not bus.execute(rival,Command.new(1,&"example.scene_workshop.edit",[Vector3(3,0,0),1],session.revision())).ok and session.capture_state()==after_edit,"stale and competing-author editor commands preserve canonical state")
	var attempts:Array=[];session.changed.connect(func():attempts.append(host.disable("example.scene_workshop")),CONNECT_ONE_SHOT)
	check(session.edit(1,Vector3(3,0,0),1).ok and attempts.size()==1 and not attempts[0].ok and host.is_active("example.scene_workshop"),"reentrant disable defers until the native authoring publication completes")
	var renderer:SubViewport=workspace.view
	check(not session.document.is_processing() and not workspace.preview.is_processing() and renderer.render_target_update_mode in [SubViewport.UPDATE_ONCE,SubViewport.UPDATE_DISABLED],"document and preview add no per-frame script or continuously rendered viewport")
	context.close();panel.free();await process_frame
	var server:=setup(true,"server");check(server.packages.is_active("example.scene_workshop") and server.packages.entries("editor.tool").size()==1 and not server.packages.entries("editor.tool")[0].value.document.is_inside_tree(),"headless authority can own the same document without a UI scene")
	server.close()
	await complete_source_owner()
	print("BUILDING_AUTHORING checks=",checks," failures=",failures);quit(int(failures>0))
func complete_source_owner()->void:
	var context:=setup(true);var scene:=preload("res://tests/fixtures/workshop_host.gd").new();root.add_child(scene)
	var model:Node3D=ClassDB.instantiate("NativeStaticBatch");scene.add_child(model);var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	check(model.configure_asset("fixture/chest/v1",mesh),"host supplies actual admitted model definition for complete editor")
	scene.model_tool.catalog.append({"title":"Fixture chest","mesh":mesh,"collection":model})
	scene.asset=ClassDB.instantiate("NativeBlockPrefab");scene.asset.configure(PackedInt32Array([-2,0,0,1,40,0,0,33]));scene.asset.configure_model_attachments([{"model":"fixture/chest/v1","transform":Transform3D(Basis.IDENTITY,Vector3(3.25,.5,0))}]);scene.asset.set_meta("unknown_source",{"revision":71,"preserve":[Vector3(-2,3,4),true]})
	var original:PackedInt32Array=scene.asset.get_records();var original_models:Array=scene.asset.get_model_attachments()
	check(context.bind_scene(scene) and context.saves.begin_restore({},1) and context.saves.advance_restore(0),"same discovered session can bind a separate host's actual sources")
	var session:RefCounted=context.packages.entries("editor.tool")[0].value
	check(not session.open_source(2,"fixture.composite").ok and session.open_source(1,"fixture.composite").ok and session.complete_document(),"real source API admits owner and refuses foreign author")
	var before:PackedByteArray=session.capture_state();var revision:int=session.revision();var events:Array=[];session.changed.connect(func():events.append(true))
	check(before.slice(0,4).get_string_from_ascii()=="TFAD" and session.source_identity().revision.length()==64 and session.capture_asset().get_records()==original and session.capture_asset().get_model_attachments()==original_models,"complete session discovers source and automatic content revision without manual method definitions")
	var moved:Dictionary=original_models[0].duplicate(true);moved.transform.origin+=Vector3(1,.25,0)
	check(session.apply_compound(1,PackedInt32Array([0,0,0,65]),[{"index":0,"value":moved}]).ok and events==[true] and session.revision()==revision+1 and session.document.capture_snapshot()==session.capture_preview(),"hosted compound edit publishes one save event and exact derived preview")
	var changed:PackedByteArray=session.capture_state()
	check(session.undo(1).ok and session.capture_state()==before and session.redo(1).ok and session.capture_state()==changed,"hosted native history restores exact complete source state")
	var peer:=RefCounted.new();var rival:=RefCounted.new();var bus:RefCounted=context.commands
	check(bus.register(session.apply_compound,session.revision,"example.scene_workshop") and bus.bind_actor(peer,1) and bus.bind_actor(rival,2),"complete edit method derives its typed transport registration from the actual callable")
	var request:=Command.new(1,&"example.scene_workshop.apply_compound",[PackedInt32Array([1,0,0,97]),[]],session.revision());var response:Dictionary=bus.execute(peer,request);var exact:PackedByteArray=session.capture_state()
	check(response.ok and response.changed and bus.execute(peer,request)==response and session.capture_state()==exact,"complete edit retry is exactly once through existing command dispatcher")
	var cyclic:Array=[];cyclic.append(cyclic);var oversized:=PackedInt32Array();oversized.resize(4096)
	check(not Command.valid_argument(cyclic) and not Command.new(2,&"example.scene_workshop.apply_compound",[cyclic],session.revision()).snapshot().ok and not Command.valid_argument({"object":RefCounted.new()}) and not Command.new(2,&"example.scene_workshop.apply_compound",[oversized,[]],session.revision()).snapshot().ok,"compound wire values reject cycles before cloning, live objects and oversized packets")
	cyclic.clear()
	var typed_objects:Array[Node]=[];var typed_dictionary:Dictionary[String,Node]={}
	check(not Command.valid_argument(typed_objects) and not Command.valid_argument(typed_dictionary),"wire containers reject live class types even when empty")
	check(not bus.execute(peer,Command.new(2,&"example.scene_workshop.apply_compound",[PackedInt32Array([2,0,0,1]),[]],request.expected_revision)).ok and not bus.execute(rival,Command.new(1,&"example.scene_workshop.apply_compound",[PackedInt32Array([2,0,0,1]),[]],session.revision())).ok and session.capture_state()==exact,"stale/competing complete commands preserve canonical state")
	check(not session.open_source(1,"fixture.composite").ok and session.capture_state()==exact,"switching a dirty document requires an explicit save/keep/discard choice")
	var saved:=archive(context)
	check(context.packages.disable("example.scene_workshop").ok and archive(context)==saved,"live workshop removal retains complete native draft without publishing a library asset")
	context.close();context=setup(false);context.bind_scene(scene)
	var sections:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved).sections
	check(context.saves.begin_restore(sections,2) and context.saves.advance_restore(0) and archive(context)==saved,"complete draft remains opaque and exact in a host without workshop")
	check(context.packages.stage("res://addons/addon_scene_workshop/module.json",true).ok and context.packages.activate("example.scene_workshop").ok,"reinstall restores complete draft through normal lifecycle")
	session=context.packages.entries("editor.tool")[0].value
	check(session.capture_state()==exact and session.complete_document() and session.edit(1,Vector3(-3,0,0),1).ok,"restored complete scene remains editable at signed coordinates")
	var added_model:Node3D=ClassDB.instantiate("NativeStaticBatch");scene.add_child(added_model);var added_mesh:=BoxMesh.new()
	added_model.configure_asset("fixture/live_added/v1",added_mesh);scene.model_tool.catalog.append({"title":"Live added model","mesh":added_mesh,"collection":added_model})
	var before_added:PackedByteArray=session.capture_state()
	var added:Dictionary=session.apply_compound(1,PackedInt32Array(),[{"index":-1,"value":{"model":"fixture/live_added/v1","transform":Transform3D(Basis.IDENTITY,Vector3(10,1,0))}}])
	check(added.ok,"an actual model definition discovered after document open can be added without reopening or losing the draft")
	var after_added:PackedByteArray=session.capture_state()
	check(added.ok and session.undo(1).ok and session.capture_state()==before_added and session.redo(1).ok and session.capture_state()==after_added and session.undo(1).ok,"live definition admission and geometry share exact compound undo/redo")
	var legacy:Node3D=ClassDB.instantiate("NativeBlockWorld");legacy.set_cells(PackedInt32Array([2,0,0,33]));var legacy_bytes:PackedByteArray=legacy.capture_snapshot();legacy.free()
	check(session.restore_state(legacy_bytes,1) and not session.complete_document() and session.capture_state()==legacy_bytes and session.document.get_cell(Vector3i(2,0,0))==33,"new reader restores original schema-1 native workshop states without conversion loss")
	check(scene.asset.get_records()==original and scene.asset.get_model_attachments()==original_models and scene.asset.get_meta("unknown_source").revision==71,"hosted edits/removal/reinstall leave original definition unchanged")
	context.close();scene.free();await process_frame
