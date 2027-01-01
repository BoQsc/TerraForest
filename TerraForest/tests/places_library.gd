# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const WORKSHOP = "example.scene_workshop"
const PLACES = "terraforest.places"
var failures: Array[String] = []
var checks := 0

class StockModules extends "res://addons/world_runtime/runtime_modules.gd":
	# Only shipped definitions. Do not read the user's enabled mods.
	func load_enabled(_path: String = "") -> void:
		pass

class HostScene extends Node:
	var cottage: Resource = load("res://addons/structures/prefabs/brick_cottage.tres")
	var models: Array[Dictionary] = []
	func model_entries() -> Array:
		return models
	func authoring_sources() -> Array:
		return [{"asset":cottage,"kind":"prefab","id":"builtin.brick_cottage"}]

func check(ok: bool, label: String) -> bool:
	checks += 1
	if not ok:
		failures.append(label)
		print("FAIL ",label)
	return ok

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	var args := OS.get_cmdline_user_args()
	if not args.has("--temporary"):
		quit(2)
		return
	var context := Context.new()
	var host: RefCounted = context.packages
	for package in ["tf_runtime","tf_authoring","addon_scene_workshop"]:
		check(host.stage("res://addons/"+package+"/module.json",true).ok,package)
	if not check(host.activate(WORKSHOP).ok,"workshop"):
		quit(1)
		return
	var scene := HostScene.new()
	root.add_child(scene)
	check(context.bind_scene(scene) and context.saves.begin_restore({},1) and context.saves.advance_restore(0),"detached context")
	var session: RefCounted = host.entries("editor.tool")[0].value
	var panel: Control = session.create_panel()
	root.gui_embed_subwindows = true
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT,Control.PRESET_MODE_MINSIZE,24)
	root.add_child(panel)
	await process_frame
	check(panel.source_picker.item_count==1 and panel.source_picker.get_item_metadata(0)=="builtin.brick_cottage","initial picker")
	check(session.open_source(1,"builtin.brick_cottage").ok,"initial open")
	var baseline := measure(session,"CONTROL")
	if not args.has("--control"):
		check(panel.find_child("PlacesLibrary",true,false)==null,"no UI before activation")
		host.discover_project()
		check(host.contains(PLACES) and not host.is_active(PLACES),"bundled discovery")
		var start := Time.get_ticks_usec()
		var enabled: Dictionary = host.activate(PLACES)
		print("PLACES_ACTIVATE us=",Time.get_ticks_usec()-start)
		if check(enabled.ok,"activate library "+str(enabled)):
			check(measure(session,"ACTIVE")==baseline,"identical result after activation")
			await with_stock_models(host,session,panel,scene)
	panel.free()
	context.close()
	scene.free()
	if failures.is_empty():
		print("PLACES PASS ",checks)
	quit(int(not failures.is_empty()))

func measure(session: RefCounted, mode: String) -> PackedByteArray:
	var snapshot: PackedByteArray = session.capture_preview()
	var bytes := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var elapsed := []
	for test in (0 if OS.get_cmdline_user_args().has("--isolated-render") else 5):
		var start := Time.get_ticks_usec()
		var done := 0
		for i in 100:
			if session.open_source(1,"builtin.brick_cottage").ok:
				done += 1
		elapsed.append(Time.get_ticks_usec()-start)
		check(done==100 and session.capture_preview()==snapshot,"repeat native opens")
	print("PLACES_",mode," count=",100*elapsed.size()," snapshot=",hash(snapshot)," open_us=",elapsed,
		" net_bytes=",OS.get_static_memory_usage()-bytes," peak=",OS.get_static_memory_peak_usage(),
		" net_objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	return snapshot

func with_stock_models(host:RefCounted,session:RefCounted,panel:Control,scene:HostScene) -> void:
	var services = load("res://addons/world_runtime/world_services.gd")
	var structures: Node3D = load("res://addons/structures/structures_world.gd").new()
	structures.collision_only = true
	var stock := StockModules.new(host)
	var definitions: Dictionary = await services.prepare_catalog(scene,structures,stock,"",func(_label): pass,func(): return true)
	check(definitions.structures_ready,"stock construction catalog")
	scene.models = services.catalog_entries(structures,definitions)
	await exercise(host,session,panel)

func exercise(host:RefCounted,session:RefCounted,panel:Control) -> void:
	var catalog: RefCounted = host.entries("editor.library")[0].value
	var groups: Array = catalog.groups()
	check(groups.size()==9,"all generations")
	var count := 0
	var opened := 0
	var documents := 0
	var started := Time.get_ticks_usec()
	var records := {}
	for group in groups:
		for identity in group.places:
			var row: Dictionary = catalog.describe(identity)
			check(row.id==identity and not records.has(identity),"stable id "+identity)
			records[identity] = row
			count+=1
			var loading := Time.get_ticks_usec()
			var result: Dictionary
			if row.editable:
				_received = {}
				if not check(catalog.request(identity,self),"worker request "+identity):
					return
				while _received.is_empty():
					await process_frame
				result = _received
			else:
				result = catalog.resolve(identity)
			var elapsed := Time.get_ticks_usec()-loading
			if elapsed>16000:
				print("PLACES_LOAD ",identity," ",elapsed)
			if not row.editable:
				check(not result.ok and result.reason==row.note,"reference only "+identity)
				continue
			if not check(result.ok,"resolve "+identity):
				continue
			opened+=1
			check(result.asset.get_cell_count()>0 or not result.asset.get_model_attachments().is_empty(),"nonempty "+identity)
			check(result.descriptor.id==identity and result.descriptor.package==PLACES,"owner "+identity)
			var prepared: Dictionary = session.sources.prepare_asset(result.asset,result.descriptor)
			if row.has("requires_model"):
				check(not prepared.ok and prepared.get("missing")==PackedStringArray([row.requires_model]),"stock dependency "+identity)
			elif check(prepared.ok,identity+" "+str(prepared.get("reason",""))):
				var document: RefCounted = ClassDB.instantiate("NativeAuthoringDocument")
				var imported: Dictionary = document.open_source(prepared.asset,prepared.source)
				if check(imported.ok,identity+" import "+str(imported.get("reason",""))):
					documents += 1
			if row.reader=="prefab":
				var source: Resource = load("res://"+row.source)
				check(source!=result.asset and source.get_records()==result.asset.get_records() and source.get_model_attachments()==result.asset.get_model_attachments(),"unchanged "+identity)
	print("PLACES_INDEX rows=",count," resolved=",opened," documents=",documents," us=",Time.get_ticks_usec()-started," peak=",OS.get_static_memory_peak_usage())
	check(count==records.size() and count==57 and opened==43 and documents==41,"catalogue coverage")
	var house:Dictionary=records.get("place.next.bracken_house",{})
	var published:=preload("res://addons/tf_content/asset_library.gd").role("place.next.bracken_house","prefab")
	if check(house.get("editable",false) and published=="res://"+house.get("source",""),"published Bracken House has a structural copy"):
		print("PASS workshop opens the published Bracken House prefab")
	check(records.has("place.next.alder_run") and not records["place.next.alder_run"].editable,"Alder Run workshop entry is read-only")
	var local := {"key":"new_place","title":"New place","reader":"prefab","source":"addons/addon_places/next/new_place/building.tres"}
	check(catalog.valid_row(local,"next") and not catalog.valid_row(local,"original"),"generation-owned source")
	check(not catalog.resolve("place.invalid").ok,"unknown identity")
	check(not catalog.valid_row({"key":"bad","reader":"prefab","title":"bad","source":"addons/structures/../bad.tres"}),"unsafe source")
	check(not catalog.valid_row({"key":"bad","reader":"arbitrary","title":"bad","source":"addons/structures/whatever.gd"}),"unknown reader")
	var button := panel.find_child("PlacesLibrary",true,false) as Button
	if not check(button!=null,"workshop extension"):
		return
	button.pressed.emit()
	var picker := button.find_child("PlaceGeneration",true,false) as OptionButton
	var choices := button.find_child("PlaceSelection",true,false) as OptionButton
	var dialog := button.get_node("PlacesDialog") as ConfirmationDialog
	check(choices.get_item_metadata(0)=="place.next.hollow_yew" and dialog.get_ok_button().disabled,"Hollow Yew visible and blocked")
	await capture("places")
	if OS.get_cmdline_user_args().has("--isolated-render"):
		check(dialog.position.y>=0 and dialog.position.y+dialog.size.y<=root.size.y and dialog.size.y<600,"visible dialog actions")
	var untouched: PackedByteArray = session.capture_state()
	dialog.confirmed.emit()
	check(session.capture_state()==untouched and not session.dirty(),"blocked selection preserves document")
	for g in groups.size():
		picker.select(g)
		picker.item_selected.emit(g)
		for i in choices.item_count:
			choices.select(i)
			choices.item_selected.emit(i)
			var choice: Dictionary = records[choices.get_item_metadata(i)]
			check(dialog.get_ok_button().disabled==(not choice.editable or choice.has("requires_model")),"stock selection "+choice.id)
	picker.select(1)
	picker.item_selected.emit(1)
	check(choices.get_item_metadata(0)=="place.original.brick_cottage" and not dialog.get_ok_button().disabled,"original selectable")
	await capture("original")
	dialog.hide()
	dialog.confirmed.emit()
	while button.disabled:
		await process_frame
	check(session.source_identity().asset=="place.original.brick_cottage" and session.source_identity().package==PLACES,"open via normal session")
	check(session.capture_asset().get_records()==load("res://addons/structures/prefabs/brick_cottage.tres").get_records(),"cell fidelity")
	await capture("opened")
	dialog.confirmed.emit()
	check(button.disabled and not catalog.request("place.original.brick_cottage",self),"bounded work")
	check(session.apply_compound(1,PackedInt32Array([0,24,0,65]),[]).ok,"detached edit")
	var dirty: PackedByteArray = session.capture_state()
	while button.disabled:
		await process_frame
	check(session.dirty() and session.capture_state()==dirty and panel.feedback.text.begins_with("The draft changed"),"stale result refused")
	button.pressed.emit()
	dialog.hide()
	dialog.confirmed.emit()
	while button.disabled:
		await process_frame
	check(session.dirty() and session.capture_state()==dirty and panel._choice.visible,"dirty guard")
	panel._choice.canceled.emit()
	panel._choice.hide()
	var slot := VBoxContainer.new()
	root.add_child(slot)
	panel.reparent(slot)
	check(panel.find_child("PlacesLibrary",true,false)!=null,"authoring tab move")
	check(host.disable(PLACES).ok and panel.find_child("PlacesLibrary",true,false)==null,"live disable")
	check(session.capture_state()==dirty and catalog.groups().is_empty() and not catalog.resolve("place.original.brick_cottage").ok,"retirement and draft safety")
	check(host.activate(PLACES).ok and panel.find_child("PlacesLibrary",true,false)!=null,"reactivate")
	check(panel.source_picker.item_count==1 and panel.source_picker.get_item_metadata(0)=="builtin.brick_cottage","default sources intact")
	panel._sources()
	check(session.dirty() and session.capture_state()==dirty,"refresh leaves draft unchanged")
	panel.reparent(root)
	slot.free()

var _received: Dictionary
func receive_place(result:Dictionary) -> void:
	_received = result

func capture(stem:String) -> void:
	var args:=OS.get_cmdline_user_args()
	if not args.has("--isolated-render"):
		return
	for frame in 8:
		await RenderingServer.frame_post_draw
	var jpg:=root.get_texture().get_image().save_jpg_to_buffer(.91)
	if not check(jpg.size()>0 and jpg.size()<512*1024,"bounded workshop capture"):
		return
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			var stream:=FileAccess.open(arg.get_slice("=",1).path_join(stem+".jpg"),FileAccess.WRITE)
			stream.store_buffer(jpg)
			return
	check(false,"missing capture folder")
