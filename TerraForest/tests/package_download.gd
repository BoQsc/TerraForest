# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const Vehicle = preload("res://addons/tf_vehicles/vehicle_world.gd")
const Queries = preload("res://addons/tf_runtime/api/world_queries.gd")
var checks := 0
var failures := 0
var evidence := ""
func check(ok: bool, label: String) -> void:
	checks+=1
	if not ok: failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize() -> void: run.call_deferred()
func run() -> void:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="): evidence=argument.trim_prefix("--check-evidence-dir=").replace("\\","/")
	if evidence.is_empty(): push_error("Receipt-owned evidence directory required"); quit(1); return
	var process_mode := ""; var process_root := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--install-proof-mode="):process_mode=argument.trim_prefix("--install-proof-mode=")
		if argument.begins_with("--install-proof-root="):process_root=argument.trim_prefix("--install-proof-root=").replace("\\","/")
	if not process_mode.is_empty():
		await process_checks(process_mode,process_root)
		print("PACKAGE_DOWNLOAD_PROCESS mode=",process_mode," checks=",checks," failures=",failures)
		quit(int(failures>0)); return
	check(FileAccess.file_exists("res://addons/tf_runtime/engine/package_download.gd"),"live package installation service exists")
	await configuration_checks()
	await portable_boat()
	if FileAccess.file_exists("res://addons/tf_runtime/engine/package_download.gd"):
		await install_checks()
		await fault_checks()
		await integration_checks()
		await recovery_checks()
		await exact_file_checks()
		await receipt_checks()
		await resource_preparation_checks()
	print("PACKAGE_DOWNLOAD checks=",checks," failures=",failures)
	quit(int(failures>0))
func portable_boat() -> void:
	var source := "res://addons/addon_boats"
	var destination := evidence.path_join("portable/addon_boats")
	check(DirAccess.make_dir_recursive_absolute(destination)==OK,"tiny receipt-owned portable package directory admitted")
	var files := DirAccess.get_files_at(source); var bytes := 0
	for name: String in files:
		var data := FileAccess.get_file_as_bytes(source.path_join(name)); bytes+=data.size()
		if bytes>262144: push_error("Portable fixture exceeds its bound"); return
		var file := FileAccess.open(destination.path_join(name),FileAccess.WRITE); file.store_buffer(data); file.close()
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(destination.path_join("module.json")))
	manifest.providers[0].scene="rowboat.tscn"; manifest.providers[0].adapter="boat_adapter.gd"
	var out := FileAccess.open(destination.path_join("module.json"),FileAccess.WRITE); out.store_string(JSON.stringify(manifest)); out.close()
	var context := Context.new("server")
	var parent := Node3D.new(); root.add_child(parent)
	var vehicle := Vehicle.new(); parent.add_child(vehicle); vehicle.packs.registry=context.packages
	var staged: bool = context.packages.stage("res://addons/tf_runtime/module.json",true).ok and context.packages.stage("res://addons/tf_vehicles/module.json",true).ok and context.packages.stage(destination.path_join("module.json"),true).ok
	check(staged and context.packages.activate("example.boats").ok,"portable manifest activates through the ordinary dependency host")
	vehicle.request_scene("example.boats.rowboat.v1")
	var present: bool = vehicle.packs.vehicles.has("example.boats.rowboat.v1")
	check(present,"vehicle resources resolve relative to their actual installed package")
	if present:
		vehicle.packs.take("example.boats.rowboat.v1"); vehicle.initialize_native()
		var body: RigidBody3D=vehicle.create_body(parent,Transform3D.IDENTITY,"example.boats.rowboat.v1",PackedByteArray(),Queries.new())
		print("PORTABLE_BOAT body=",body!=null," resource=",body.get_script().resource_path if body!=null else ""," global=",ProjectSettings.globalize_path(body.get_script().resource_path) if body!=null else ""," expected=",destination)
		check(body!=null and ProjectSettings.globalize_path(body.get_script().resource_path).begins_with(destination+"/") and body.mass==180,"installed boat scene script and authoring data load from their own folder without project fallback")
		if body!=null:body.free()
	context.close(); parent.free(); await process_frame

func pack_folder(source: String, path: String, replacements: Dictionary = {}, extra: Dictionary = {}) -> String:
	var packer := ZIPPacker.new()
	if packer.open(path)!=OK:return ""
	for name: String in DirAccess.get_files_at(source):
		var bytes: PackedByteArray = replacements.get(name,FileAccess.get_file_as_bytes(source.path_join(name)))
		packer.start_file(source.get_file()+"/"+name); packer.write_file(bytes); packer.close_file()
	for name: String in extra:
		packer.start_file(name); packer.write_file(extra[name]); packer.close_file()
	packer.close()
	return FileAccess.get_sha256(path)
func completed(manager: Node, request: Dictionary) -> Dictionary:
	if not request.ok:return request
	return await manager.finished
func install_fixture(path: String) -> Dictionary:
	var context := Context.new("server")
	context.packages.stage("res://addons/tf_runtime/module.json",true)
	context.packages.stage("res://addons/tf_vehicles/module.json",true)
	context.packages.stage("res://addons/addon_loopback/module.json",true)
	context.packages.activate("example.loopback")
	var parent := Node3D.new(); root.add_child(parent)
	var vehicle := Vehicle.new(); parent.add_child(vehicle); vehicle.packs.registry=context.packages
	vehicle.request_scene("example.boats.rowboat.v1"); vehicle.configure_pool(parent,Queries.new())
	context.saves.register_components([{"name":"vehicles","capture":vehicle.capture_snapshot,"restore":vehicle.restore_snapshot,"validator":vehicle.fleet,"empty":PackedByteArray()}])
	context.saves.begin_restore({},1); context.saves.advance_restore(0)
	var configured: Dictionary=context.attach_installer(parent,path.path_join("addons"),path.path_join("state"))
	var manager: Node=context.downloads
	return {"context":context,"vehicle":vehicle,"manager":manager,"parent":parent,"ok":configured.ok,"root":path}
func close_install(value: Dictionary) -> void:
	value.manager.shutdown(); value.context.close(); value.parent.queue_free()
func installed_path(manager: Node, identity: String) -> String:
	for entry: Dictionary in manager.packages():
		if entry.id==identity:return entry.path
	return ""
func snapshot(context: RefCounted) -> PackedByteArray:
	var sections: Dictionary=context.saves.capture().sections; sections["terrain"]=PackedByteArray([73,78,83,84])
	return ClassDB.instantiate("NativeWorldArchive").encode(sections)
func install_checks() -> void:
	var boats := evidence.path_join("boats.zip"); var boat_hash := pack_folder("res://addons/addon_boats",boats)
	var fishing := evidence.path_join("fishing.zip"); var fish_hash := pack_folder("res://addons/addon_boat_fishing",fishing)
	var fixture := install_fixture(evidence.path_join("installation")); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
	check(fixture.ok,"installer owns admitted addons/staging folders under an exclusive lease")
	if not fixture.ok:close_install(fixture); return
	var baseline := snapshot(fixture.context)
	var response := await completed(manager,manager.install_zip(boats,boat_hash,false))
	check(not response.ok and snapshot(fixture.context)==baseline,"untrusted executable installation refuses before changing active state")
	response=await completed(manager,manager.install_zip(boats,"0".repeat(64),true))
	check(not response.ok and snapshot(fixture.context)==baseline and not host.contains("example.boats"),"wrong archive hash preserves existing package and save state")
	var manifest: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_boats/module.json"))
	var invalid := manifest.duplicate(true); invalid.api=999
	var bad_api := evidence.path_join("bad_api.zip"); var bad_hash := pack_folder("res://addons/addon_boats",bad_api,{"module.json":JSON.stringify(invalid).to_utf8_buffer()})
	response=await completed(manager,manager.install_zip(bad_api,bad_hash,true))
	check(not response.ok and not host.contains("example.boats") and snapshot(fixture.context)==baseline,"unsupported package API fails before publication or activation")
	var unsafe := evidence.path_join("unsafe.zip"); var unsafe_hash := pack_folder("res://addons/addon_boats",unsafe,{}, {"addon_boats/../../escape.txt":PackedByteArray([1])})
	response=await completed(manager,manager.install_zip(unsafe,unsafe_hash,true))
	check(not response.ok and not FileAccess.file_exists(evidence.path_join("escape.txt")),"ZIP traversal is refused before writing package files")
	invalid=manifest.duplicate(true); invalid.platforms=["NotThisPlatform"]
	var wrong_platform := evidence.path_join("platform.zip"); var platform_hash := pack_folder("res://addons/addon_boats",wrong_platform,{"module.json":JSON.stringify(invalid).to_utf8_buffer()})
	response=await completed(manager,manager.install_zip(wrong_platform,platform_hash,true))
	check(not response.ok and not host.contains("example.boats"),"wrong platform package is retained outside the active registry")
	var native := evidence.path_join("native_live.zip"); var native_hash := pack_folder("res://addons/addon_boats",native,{}, {"addon_boats/future.dll":PackedByteArray([1])})
	response=await completed(manager,manager.install_zip(native,native_hash,true))
	check(not response.ok and response.reason.contains("restart"),"new native content cannot masquerade as a live script package")
	response=await completed(manager,manager.install_zip(boats,boat_hash,true))
	check(response.ok and response.active and host.is_active("example.boats"),"complete verified boat package publishes and activates live")
	if not response.ok:close_install(fixture); return
	var path := installed_path(manager,"example.boats")
	check(FileAccess.file_exists(path.path_join("module.json")) and path.get_file().begins_with("addon_boats_"),"installed packages share the same prefixed addons directory")
	var source := FileAccess.get_sha256(path.path_join("boat_body.gd")); var revision: int=host.revision
	response=await completed(manager,manager.install_zip(boats,boat_hash,true))
	check(not response.ok and host.revision==revision and FileAccess.get_sha256(path.path_join("boat_body.gd"))==source,"duplicate installation leaves the committed package and active revision intact")
	response=await completed(manager,manager.install_zip(fishing,fish_hash,true))
	check(response.ok and host.is_active("example.boat_fishing"),"dependent addon installs through the same generic service")
	var vehicle: Node=fixture.vehicle; var kind := "example.boats.rowboat.v1"
	vehicle.request_scene(kind); vehicle.packs.take(kind)
	var pose := Transform3D(Basis.IDENTITY,Vector3(42,44,42)); var identity: int=vehicle.fleet.spawn_module(pose,kind)
	check(vehicle.activation.admit(identity,true),"installed actual scene and adapter enter the ordinary native vehicle pool")
	if not vehicle.activation.residents.has(identity):close_install(fixture); return
	var body: RigidBody3D=vehicle.activation.residents[identity]
	body.boat_name="Reinstalled boat"; body.set_paint(Color(.15,.55,.8,1)); vehicle.capture_snapshot()
	var selection: RefCounted=host.entries("boat.fishing")[0].value; selection.select_boat(identity)
	var saved := snapshot(fixture.context)
	check(ProjectSettings.globalize_path(body.get_script().resource_path).begins_with(path+"/"),"live installed body executes its installed script without a bundled-source fallback")
	response=await completed(manager,manager.disable("example.boats"))
	check(response.ok and not host.is_active("example.boat_fishing") and snapshot(fixture.context)==saved and FileAccess.file_exists(path.path_join("module.json")),"disable retains installed files and exact boat/dependent saved bytes")
	response=await completed(manager,manager.enable("example.boats"))
	check(response.ok and host.is_active("example.boat_fishing") and snapshot(fixture.context)==saved,"persistent enable restores the boat and its enabled dependent")
	vehicle.request_scene(kind); vehicle.packs.take(kind); vehicle.activation.admit(identity,true)
	vehicle.register_actor(7,func():return pose.origin); vehicle.claim_seat(7,identity)
	response=await completed(manager,manager.remove("example.boats"))
	check(not response.ok and host.is_active("example.boats") and FileAccess.file_exists(path.path_join("module.json")) and snapshot(fixture.context)==saved,"occupied boat refuses physical removal without changing files or saved records")
	vehicle.release_seat(7); vehicle.unregister_actor(7)
	var preferences: String = fixture.root.path_join("state/preferences.json"); var backup: String = preferences+".proof"
	DirAccess.rename_absolute(preferences,backup); DirAccess.make_dir_absolute(preferences)
	response=await completed(manager,manager.disable("example.boats"))
	check(not response.ok and host.is_active("example.boats") and snapshot(fixture.context)==saved,"real preference-path failure preserves active package and saved data")
	DirAccess.remove_absolute(preferences); DirAccess.rename_absolute(backup,preferences)
	response=await completed(manager,manager.remove("terraforest.vehicle_runtime"))
	check(not response.ok and host.is_active("terraforest.vehicle_runtime"),"installer never removes unowned project source packages")
	response=await completed(manager,manager.remove("example.boats"))
	check(response.ok and not DirAccess.dir_exists_absolute(path) and not host.contains("example.boats") and not host.is_active("example.boat_fishing"),"physical boat folder removal revokes its dependent and forgets only the removed package")
	check(snapshot(fixture.context)==saved,"save after actual folder removal preserves original native bytes and references")
	var output := FileAccess.open(evidence.path_join("absent.tfwa"),FileAccess.WRITE); output.store_buffer(saved); output.close()
	close_install(fixture); await process_frame
	fixture=install_fixture(evidence.path_join("installation")); manager=fixture.manager; host=fixture.context.packages; vehicle=fixture.vehicle
	var resumed: Dictionary=manager.start_installed()
	check(not resumed.ok and not host.contains("example.boats") and not host.is_active("example.boat_fishing"),"new host tolerates the physically absent dependency while retaining installed dependent metadata")
	var archive: RefCounted=ClassDB.instantiate("NativeWorldArchive"); var decoded: Dictionary=archive.decode(FileAccess.get_file_as_bytes(evidence.path_join("absent.tfwa")))
	check(fixture.context.saves.begin_restore(decoded.sections,2) and fixture.context.saves.advance_restore(0) and snapshot(fixture.context)==saved,"new host restores and resaves the absent-package archive byte-for-byte")
	response=await completed(manager,manager.install_zip(boats,boat_hash,true))
	check(response.ok and host.is_active("example.boat_fishing") and snapshot(fixture.context)==saved,"reinstall restores the boat and retained dependent state through ordinary activation")
	vehicle.request_scene(kind); vehicle.packs.take(kind); vehicle.activation.admit(identity,true)
	body=vehicle.activation.residents.get(identity)
	check(body!=null and body.boat_name=="Reinstalled boat" and body.paint.is_equal_approx(Color(.15,.55,.8,1)) and body.global_transform.is_equal_approx(pose) and host.entries("boat.fishing")[0].value.selected_boat==identity,"reinstalled actual boat keeps original identity pose appearance name and dependent reference")
	path=installed_path(manager,"example.boats"); var readme := path.path_join("README.md"); var original := FileAccess.get_file_as_bytes(readme)
	output=FileAccess.open(readme,FileAccess.WRITE); output.store_buffer(original); output.store_string("\\nUser edit proof"); output.close()
	response=await completed(manager,manager.remove("example.boats"))
	check(not response.ok and host.is_active("example.boats") and FileAccess.get_file_as_bytes(readme)!=original,"edited installed files are preserved and prevent destructive removal")
	output=FileAccess.open(readme,FileAccess.WRITE); output.store_buffer(original); output.close()
	response=await completed(manager,manager.disable("example.boats"))
	check(response.ok,"explicit disabled choice commits before host shutdown")
	close_install(fixture); await process_frame
	fixture=install_fixture(evidence.path_join("installation")); manager=fixture.manager; host=fixture.context.packages; manager.start_installed()
	check(not host.is_active("example.boats") and not host.is_active("example.boat_fishing"),"fresh host retains explicit disabled preference and cascades to its dependent")
	await http_checks(fixture,saved,boat_hash)
	close_install(fixture); await process_frame

func fault_checks() -> void:
	var fixture := install_fixture(evidence.path_join("faults")); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
	if not fixture.ok:check(false,"fault fixture owns its isolated installation storage"); close_install(fixture); return
	var baseline := snapshot(fixture.context)
	var manifest: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_boats/module.json"))
	manifest.id="example.refusing"; manifest.entry="refuse.gd"; manifest.providers=[]
	var source := "# SPDX-License-Identifier: 0BSD\nextends RefCounted\nfunc prepare(_scope)->bool:return true\nfunc activate()->bool:return false\nfunc quiesce()->bool:return true\nfunc deactivate()->void:pass\n"
	var refusal := evidence.path_join("refusal.zip"); var refusal_hash := pack_folder("res://addons/addon_boats",refusal,{"module.json":JSON.stringify(manifest).to_utf8_buffer()},{"addon_boats/refuse.gd":source.to_utf8_buffer()})
	var response := await completed(manager,manager.install_zip(refusal,refusal_hash,true))
	check(not response.ok and not host.contains("example.refusing") and installed_path(manager,"example.refusing").is_empty() and snapshot(fixture.context)==baseline,"failed executable activation rolls back package publication and leaves saved bytes intact")
	var boats := evidence.path_join("boats.zip"); var data := FileAccess.get_file_as_bytes(boats)
	for offset in range(data.size()-46):
		if data.decode_u32(offset)==0x02014b50:data.encode_u32(offset+24,67108865); break
	var oversized := evidence.path_join("oversized.zip"); var output := FileAccess.open(oversized,FileAccess.WRITE); output.store_buffer(data); output.close()
	response=await completed(manager,manager.install_zip(oversized,FileAccess.get_sha256(oversized),true))
	check(not response.ok and response.reason.contains("oversized") and snapshot(fixture.context)==baseline,"oversized ZIP output is rejected from metadata before decompression or activation")
	var collision := evidence.path_join("case_collision.zip"); var collision_hash := pack_folder("res://addons/addon_boats",collision,{}, {"addon_boats/readme.md":PackedByteArray([1])})
	response=await completed(manager,manager.install_zip(collision,collision_hash,true))
	check(not response.ok and snapshot(fixture.context)==baseline,"case-colliding archive paths cannot overwrite an installed file")
	manifest=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_boats/module.json")); manifest.id="example.native_proof"; manifest.activation="restart"; manifest.providers=[]
	var native := evidence.path_join("native_restart.zip"); var native_hash := pack_folder("res://addons/addon_boats",native,{"module.json":JSON.stringify(manifest).to_utf8_buffer()},{"addon_boats/future.dll":PackedByteArray([1])})
	response=await completed(manager,manager.install_zip(native,native_hash,true))
	check(response.ok and response.restart_required and not response.active and not host.is_active("example.native_proof"),"native package is installed complete but never activated in the running host")
	manifest.id="example.native_consumer"; manifest.activation="live"; manifest.requires={"example.native_proof":{"min":"1.0.0"}}
	var consumer := evidence.path_join("native_consumer.zip"); var consumer_hash := pack_folder("res://addons/addon_boats",consumer,{"module.json":JSON.stringify(manifest).to_utf8_buffer()})
	response=await completed(manager,manager.install_zip(consumer,consumer_hash,true))
	check(response.ok and response.restart_required and not response.active and not host.is_active("example.native_proof") and not host.is_active("example.native_consumer"),"a live addon cannot activate a dependency awaiting native restart")
	response=await completed(manager,manager.enable("example.native_consumer"))
	check(response.ok and response.restart_required and not host.is_active("example.native_proof"),"explicit enable respects pending native dependency closure")
	close_install(fixture); await process_frame
	fixture=install_fixture(evidence.path_join("faults")); manager=fixture.manager; host=fixture.context.packages; manager.start_installed()
	check(not host.is_active("example.native_proof") and not host.is_active("example.native_consumer") and manager.packages().filter(func(item: Dictionary):return item.id=="example.native_consumer" and item.restart_required).size()==1,"reopening a host in the same process cannot bypass the engine restart boundary")
	close_install(fixture); await process_frame
func http_checks(fixture: Dictionary, saved: PackedByteArray, expected: String) -> void:
	var base := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--package-http-base="):base=argument.trim_prefix("--package-http-base=")
	if base.is_empty():return
	var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
	var decoded: Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
	check(fixture.context.saves.begin_restore(decoded.sections,4) and fixture.context.saves.advance_restore(0),"HTTP fixture restores the same retained native state before delivery")
	var response := await completed(manager,manager.remove("example.boats"))
	check(response.ok and not host.contains("example.boats") and snapshot(fixture.context)==saved,"HTTP delivery begins with the real boat folder absent and saved bytes intact")
	var results := []
	manager.finished.connect(func(value: Dictionary):results.append(value),CONNECT_ONE_SHOT)
	var started: Dictionary=manager.download(base+"/slow.zip",expected,true)
	check(started.ok and not manager.download(base+"/boats.zip",expected,true).ok,"one in-flight download owns its transaction and concurrent delivery is refused")
	await process_frame; await process_frame; manager.cancel()
	var cancelled_at := Time.get_ticks_msec()
	while results.is_empty() and Time.get_ticks_msec()-cancelled_at<1000:await process_frame
	check(results.size()==1 and not results[0].ok and not host.contains("example.boats") and snapshot(fixture.context)==saved,"cancelling a real partial HTTP download leaves package state and saves intact")
	response=await completed(manager,manager.download(base+"/broken.zip",expected,true))
	check(not response.ok and not host.contains("example.boats") and snapshot(fixture.context)==saved,"interrupted HTTP response never publishes a partial addon")
	response=await completed(manager,manager.download(base+"/missing.zip",expected,true))
	check(not response.ok and snapshot(fixture.context)==saved,"HTTP failure leaves the committed catalog and original saved data unchanged")
	response=await completed(manager,manager.download(base+"/boats.zip","0".repeat(64),true))
	check(not response.ok and not host.contains("example.boats") and snapshot(fixture.context)==saved,"completed HTTP bytes still require the expected package hash before publication")
	response=await completed(manager,manager.download(base+"/boats.zip",expected,true))
	check(response.ok and response.active and host.is_active("example.boat_fishing") and snapshot(fixture.context)==saved,"real HTTP download installs activates and restores boat and dependent state live")

func process_checks(mode: String, folder: String) -> void:
	check(mode in ["remove","absent","reinstall","interrupt","recover"] and not folder.is_empty(),"process proof has an explicit bounded fixture owner")
	if failures>0:return
	var boats := folder.path_join("boats.zip"); var fishing := folder.path_join("fishing.zip")
	var state_path := folder.path_join("saved.tfwa"); var identity_path := folder.path_join("identity.json")
	var fixture := install_fixture(folder.path_join("installation")); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages; var vehicle: Node=fixture.vehicle
	check(fixture.ok,"separate game process acquires the same installation storage")
	if not fixture.ok:close_install(fixture); return
	var kind := "example.boats.rowboat.v1"; var pose := Transform3D(Basis.IDENTITY,Vector3(42,44,42))
	var identity := 0; var saved := PackedByteArray(); var path := ""
	if mode=="remove":
		var response := await completed(manager,manager.install_zip(boats,pack_folder("res://addons/addon_boats",boats),true))
		check(response.ok and response.active,"writer installs the actual boat package")
		response=await completed(manager,manager.install_zip(fishing,pack_folder("res://addons/addon_boat_fishing",fishing),true))
		check(response.ok and response.active,"writer installs the actual dependent package")
		vehicle.request_scene(kind); vehicle.packs.take(kind); identity=vehicle.fleet.spawn_module(pose,kind)
		check(vehicle.activation.admit(identity,true),"writer creates a real native fleet boat")
		if not vehicle.activation.residents.has(identity):close_install(fixture); return
		var body: RigidBody3D=vehicle.activation.residents[identity]
		body.boat_name="Across processes"; body.set_paint(Color(.15,.55,.8,1)); vehicle.capture_snapshot()
		host.entries("boat.fishing")[0].value.select_boat(identity); saved=snapshot(fixture.context); path=installed_path(manager,"example.boats")
		response=await completed(manager,manager.remove("example.boats"))
		check(response.ok and not DirAccess.dir_exists_absolute(path) and not host.contains("example.boats") and snapshot(fixture.context)==saved,"writer physically removes only the installed boat folder and retains the exact native archive")
		var output := FileAccess.open(state_path,FileAccess.WRITE); output.store_buffer(saved); output.close()
		output=FileAccess.open(identity_path,FileAccess.WRITE); output.store_string(JSON.stringify({"id":identity,"path":path,"pid":OS.get_process_id(),"sha256":FileAccess.get_sha256(state_path)})); output.close()
	else:
		var metadata: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(identity_path)); identity=int(metadata.id); path=metadata.path; saved=FileAccess.get_file_as_bytes(state_path)
		check(int(metadata.pid)!=OS.get_process_id() and FileAccess.get_sha256(state_path)==metadata.sha256,"reader is a different operating-system process with the original save hash")
		var started: Dictionary=manager.start_installed()
		check(not started.ok and not DirAccess.dir_exists_absolute(path) and not host.contains("example.boats") and not host.is_active("example.boat_fishing"),"fresh process sees physical boat absence and safely suspends its installed dependent")
		var decoded: Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(saved)
		check(decoded.ok and fixture.context.saves.begin_restore(decoded.sections,2) and fixture.context.saves.advance_restore(0) and snapshot(fixture.context)==saved,"fresh process restores and resaves all missing-package bytes without data loss")
		if mode=="interrupt":await interrupt_download(manager,folder,FileAccess.get_sha256(boats))
		if mode in ["reinstall","recover"]:
			var request: Dictionary=manager.download(process_http_base()+"/boats.zip",FileAccess.get_sha256(boats),true) if mode=="recover" else manager.install_zip(boats,FileAccess.get_sha256(boats),true)
			var response := await completed(manager,request)
			check(response.ok and response.active and host.is_active("example.boat_fishing") and snapshot(fixture.context)==saved,"third process reinstalls and activates both packages with the original saved bytes")
			if not response.ok:close_install(fixture); await process_frame; return
			vehicle.request_scene(kind); vehicle.packs.take(kind); vehicle.activation.admit(identity,true)
			var body: RigidBody3D=vehicle.activation.residents.get(identity)
			check(body!=null and body.boat_name=="Across processes" and body.paint.is_equal_approx(Color(.15,.55,.8,1)) and body.global_transform.is_equal_approx(pose) and host.entries("boat.fishing")[0].value.selected_boat==identity and ProjectSettings.globalize_path(body.get_script().resource_path).begins_with(path+"/"),"reinstalled body restores its original ID pose name paint and dependent reference from the installed folder")
	close_install(fixture); await process_frame

func integration_checks() -> void:
	var context := Context.new("server")
	var available: bool=context.has_method("attach_installer") and FileAccess.file_exists("res://addons/player_runtime/package_panel.gd")
	check(available,"world context owns the installer and the ordinary menu has a generic addon panel")
	context.close()
	if not available:return
	var fixture := install_fixture(evidence.path_join("ui")); var manager: Node=fixture.manager
	var panel: VBoxContainer=load("res://addons/player_runtime/package_panel.gd").new(); fixture.parent.add_child(panel); panel.bind(fixture.context.packages,manager)
	check(fixture.context.downloads==manager and panel._rows.get_child_count()>=3,"addon UI and API share the world-owned lifecycle service and bundled package list")
	panel.select_file(evidence.path_join("boats.zip"))
	var deadline := Time.get_ticks_msec()+10000
	while panel._hash_task>=0 and Time.get_ticks_msec()<deadline:await process_frame
	check(panel._hash.text==FileAccess.get_sha256(evidence.path_join("boats.zip")),"local-file selection computes its own hash off the scene thread")
	check(not panel.install_selected().ok and not fixture.context.packages.contains("example.boats"),"addon UI requires explicit executable trust before installation")
	panel._trust.button_pressed=true
	var response := await completed(manager,panel.install_selected())
	await process_frame
	check(response.ok and fixture.context.packages.is_active("example.boats") and panel._rows.get_child_count()==4,"ordinary UI installs the actual boat package and refreshes one combined list")
	response=await completed(manager,panel.request_action("disable","example.boats"))
	check(response.ok and not fixture.context.packages.is_active("example.boats"),"ordinary UI disables through the shared lifecycle service")
	response=await completed(manager,panel.request_action("enable","example.boats"))
	check(response.ok and fixture.context.packages.is_active("example.boats"),"ordinary UI re-enables through the shared lifecycle service")
	var path := installed_path(manager,"example.boats")
	response=await completed(manager,panel.request_action("remove","example.boats"))
	check(response.ok and not DirAccess.dir_exists_absolute(path),"ordinary UI removes only the receipt-owned installed folder")
	# Teardown may arrive while file work is still pending; context owns the drain.
	var started: Dictionary=manager.install_zip(evidence.path_join("boats.zip"),FileAccess.get_sha256(evidence.path_join("boats.zip")),true)
	fixture.context.close()
	check(started.ok and manager.status=="closed" and fixture.context.downloads==null and not fixture.context.packages.is_active("example.boats"),"world teardown cancels and drains pending installation before releasing package/save owners")
	fixture.parent.queue_free(); await process_frame

func recovery_checks() -> void:
	var fixture := install_fixture(evidence.path_join("recovery")); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
	var boats := evidence.path_join("boats.zip"); var fishing := evidence.path_join("fishing.zip")
	var response := await completed(manager,manager.install_zip(boats,FileAccess.get_sha256(boats),true))
	response=await completed(manager,manager.install_zip(fishing,FileAccess.get_sha256(fishing),true))
	response=await completed(manager,manager.disable("example.boats"))
	response=await completed(manager,manager.enable("example.boat_fishing"))
	check(response.ok and not host.is_active("example.boats") and not host.is_active("example.boat_fishing"),"enabling a dependent preserves an explicitly disabled dependency and waits for it")
	response=await completed(manager,manager.enable("example.boats"))
	check(response.ok and host.is_active("example.boat_fishing"),"enabling the requested dependency resumes its waiting dependent")
	var manifest: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_boats/module.json")); manifest.id="example.self_edit"; manifest.entry="refuse.gd"; manifest.providers=[]
	var source := "# SPDX-License-Identifier: 0BSD\nextends RefCounted\nvar path := \"\"\nfunc prepare(scope)->bool:\n\tpath=scope.host.manifest(scope.identity).path.get_base_dir().path_join(\"README.md\")\n\treturn true\nfunc activate()->bool:\n\tvar file=FileAccess.open(path,FileAccess.READ_WRITE)\n\tfile.seek_end();file.store_string(\"Edited by activation proof\");file.close()\n\treturn false\nfunc quiesce()->bool:return true\nfunc deactivate()->void:pass\n"
	# The entry uses the same actual installed script path; it does not borrow a
	# private host reference from PackageContext.
	source=source.replace("path=scope.host.manifest(scope.identity).path.get_base_dir().path_join(\"README.md\")","path=get_script().resource_path.get_base_dir().path_join(\"README.md\")")
	var altered := evidence.path_join("self_edit.zip"); var altered_hash := pack_folder("res://addons/addon_boats",altered,{"module.json":JSON.stringify(manifest).to_utf8_buffer()},{"addon_boats/refuse.gd":source.to_utf8_buffer()})
	response=await completed(manager,manager.install_zip(altered,altered_hash,true))
	var preferences: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(fixture.root.path_join("state/preferences.json")))
	check(not response.ok and not host.is_active("example.self_edit") and preferences.disabled.has("example.self_edit") and not response.get("retained_folder","").is_empty(),"failed activation that changes its files keeps them retained and persistently disabled with an actionable path")
	var stage: String=fixture.root.path_join("state/stage_interrupted")
	var prepared: Dictionary=load("res://addons/tf_runtime/engine/package_archive.gd").new().prepare(boats,FileAccess.get_sha256(boats),stage)
	response=await completed(manager,manager.install_zip(boats,FileAccess.get_sha256(boats),true))
	check(prepared.ok and not response.ok and not DirAccess.dir_exists_absolute(stage),"next installation recovers a complete verified unpublished stage before allocating another transaction")
	stage=fixture.root.path_join("state/stage_unknown"); DirAccess.make_dir_absolute(stage)
	var unknown: String=stage.path_join("keep.txt"); var output := FileAccess.open(unknown,FileAccess.WRITE); output.store_string("Unknown user bytes"); output.close()
	response=await completed(manager,manager.install_zip(boats,FileAccess.get_sha256(boats),true))
	check(not response.ok and response.reason.contains("Interrupted") and FileAccess.get_file_as_string(unknown)=="Unknown user bytes","unknown interrupted files stop further allocation and remain unchanged with their path reported")
	DirAccess.remove_absolute(unknown); DirAccess.remove_absolute(stage)
	close_install(fixture); await process_frame

func exact_file_checks() -> void:
	for case: String in ["empty_directory","hidden_file"]:
		var fixture := install_fixture(evidence.path_join(case)); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
		var boats := evidence.path_join("boats.zip"); var response := await completed(manager,manager.install_zip(boats,FileAccess.get_sha256(boats),true))
		var path := installed_path(manager,"example.boats")
		if not response.ok:check(false,"exact-file fixture installs original boat"); close_install(fixture); await process_frame; continue
		var extra := path.path_join("UserNotes" if case=="empty_directory" else ".user_notes")
		if case=="empty_directory":DirAccess.make_dir_absolute(extra)
		else:
			var file := FileAccess.open(extra,FileAccess.WRITE); file.store_string("User notes"); file.close()
		response=await completed(manager,manager.remove("example.boats"))
		check(not response.ok and host.is_active("example.boats") and FileAccess.file_exists(path.path_join("README.md")),"unrecorded "+case+" prevents removal before any original files or active providers change")
		close_install(fixture); await process_frame
func process_http_base() -> String:
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--package-http-base="):return argument.trim_prefix("--package-http-base=")
	return ""

func interrupt_download(manager: Node, folder: String, expected: String) -> void:
	var started: Dictionary=manager.download(process_http_base()+"/slow.zip",expected,true)
	check(started.ok,"interruption process starts a real HTTP delivery with the retained boat absent")
	var deadline := Time.get_ticks_msec()+10000; var bytes := 0; var path := ""
	while Time.get_ticks_msec()<deadline and bytes==0:
		path=manager._operation.get("source","")
		if FileAccess.file_exists(path):
			var file := FileAccess.open(path,FileAccess.READ)
			if file!=null:bytes=file.get_length(); file.close()
		await process_frame
	check(bytes>0,"interruption process owns an actual nonempty partial download")
	if bytes<=0:return
	var ready := FileAccess.open(folder.path_join("interrupt_ready.json"),FileAccess.WRITE)
	ready.store_string(JSON.stringify({"pid":OS.get_process_id(),"path":path,"bytes":bytes,"save_sha256":FileAccess.get_sha256(folder.path_join("saved.tfwa"))})); ready.close()
	print("PACKAGE_DOWNLOAD_INTERRUPT_READY")
	# The owning launcher terminates this exact Popen process at this checkpoint.
	# This intentionally does not use graceful Node/shutdown cleanup.
	while true:await process_frame

func configuration_checks() -> void:
	var fixture := install_fixture(evidence.path_join("storage_owner"))
	var other: Node=load("res://addons/tf_runtime/engine/package_download.gd").new(); fixture.parent.add_child(other)
	var configured: Dictionary=other.configure(fixture.context.packages,fixture.root.path_join("addons"),fixture.root.path_join("other_state"))
	check(fixture.ok and not configured.ok,"different staging owners cannot concurrently write the same installed addon root")
	other.shutdown(); other.queue_free(); await process_frame
	other=load("res://addons/tf_runtime/engine/package_download.gd").new(); fixture.parent.add_child(other)
	var alias: String=fixture.root.path_join("aliased_storage")
	configured=other.configure(fixture.context.packages,alias,alias+"/.")
	check(not configured.ok,"install and staging paths must differ after absolute path normalization")
	other.shutdown(); other.queue_free(); close_install(fixture); await process_frame

func receipt_checks() -> void:
	var fixture := install_fixture(evidence.path_join("receipt")); var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
	var boats := evidence.path_join("boats.zip"); var response := await completed(manager,manager.install_zip(boats,FileAccess.get_sha256(boats),true))
	if not response.ok:check(false,"receipt fixture installs original package"); close_install(fixture); await process_frame; return
	var path := installed_path(manager,"example.boats"); var control := path.path_join(".tf_install.json")
	var receipt: Dictionary=JSON.parse_string(FileAccess.get_file_as_string(control)); receipt.erase("native")
	var file := FileAccess.open(control,FileAccess.WRITE); file.store_string(JSON.stringify(receipt)); file.close()
	check(load("res://addons/tf_runtime/engine/package_archive.gd").read_receipt(path).is_empty(),"incomplete installation metadata is refused before startup can index missing fields")
	response=await completed(manager,manager.remove("example.boats"))
	check(not response.ok and host.is_active("example.boats") and FileAccess.file_exists(path.path_join("README.md")) and FileAccess.file_exists(control),"changed installation control metadata prevents deletion and active-state mutation")
	close_install(fixture); await process_frame

# Actual in-flight loader work, rather than cancellation before the worker starts.
func resource_preparation_checks() -> void:
	for mode: String in ["cancel", "shutdown"]:
		var fixture := install_fixture(evidence.path_join("resource_"+mode))
		var manager: Node=fixture.manager; var host: RefCounted=fixture.context.packages
		var saved := snapshot(fixture.context)
		var marker := evidence.path_join("resource_"+mode+".started")
		var source := "# SPDX-License-Identifier: 0BSD\nextends Resource\nfunc _init():\n\tvar f=FileAccess.open(%s,FileAccess.WRITE)\n\tf.store_string(\"started\"); f.close()\n\tOS.delay_msec(500)\n" % JSON.stringify(marker)
		var resource := '[gd_resource type="Resource" load_steps=2 format=3]\n[ext_resource type="Script" path="slow.gd" id="1"]\n[resource]\nscript = ExtResource("1")\n'
		var path := evidence.path_join("resource_"+mode+".zip")
		var hash_value := pack_folder("res://addons/addon_boats",path,{}, {"addon_boats/slow.gd":source.to_utf8_buffer(),"addon_boats/slow.tres":resource.to_utf8_buffer()})
		check(manager.install_zip(path,hash_value,true).ok,"in-flight "+mode+" installation admitted")
		var deadline := Time.get_ticks_msec()+5000
		while not FileAccess.file_exists(marker) and manager.status!="idle" and Time.get_ticks_msec()<deadline:await process_frame
		check(FileAccess.file_exists(marker) and manager.status=="preparing resources" and not host.is_active("example.boats"),"in-flight "+mode+" resource starts before atomic activation")
		for frame in range(4):await process_frame
		check(manager.status=="preparing resources" and snapshot(fixture.context)==saved,"main frames and exact world state survive background "+mode+" preparation")
		if mode=="cancel":
			manager.cancel()
			var response: Dictionary=await manager.finished if manager.status!="idle" else manager.last_result
			check(not response.ok and not host.contains("example.boats") and snapshot(fixture.context)==saved and manager.packages().all(func(entry: Dictionary):return entry.id!="example.boats"),"cancel drains resources and rolls back publication without state loss")
		else:
			manager.shutdown()
			check(manager.status=="closed" and not host.is_active("example.boats") and snapshot(fixture.context)==saved,"shutdown drains pending resources before releasing ownership")
		close_install(fixture); await process_frame
		if mode=="shutdown":
			fixture=install_fixture(evidence.path_join("resource_"+mode)); manager=fixture.manager; host=fixture.context.packages
			var resumed: Dictionary=manager.start_installed()
			check(resumed.ok and host.contains("example.boats") and not host.is_active("example.boats"),"shutdown publication recovers disabled without executing addon")
			var response: Dictionary=await completed(manager,manager.enable("example.boats"))
			check(response.ok and host.is_active("example.boats"),"explicit enable prepares and activates recovered package")
			response=await completed(manager,manager.remove("example.boats"))
			check(response.ok,"recovered package remains removable after drained shutdown")
			close_install(fixture); await process_frame
