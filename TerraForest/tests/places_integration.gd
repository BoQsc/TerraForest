# SPDX-License-Identifier: 0BSD
extends SceneTree
## Load the same scripts, frontend, world and native API as play. Only the
## protected launcher owns a profile. No gameplay class is preloaded here.
const DIRECTORY := "res://.build/places_integration/"
const TOOLS := "res://addons/addon_places/tools/"
const EXTENSIONS := ["world_runtime/world_runtime","player_runtime/player_runtime",
		"structures/structures","volumetric_terrain/terrain_core"]
var output: String
var request: Dictionary
var failures := PackedStringArray()
var report := {}
var entry: Dictionary
var work: String

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, why: String) -> bool:
	if not ok:
		failures.append(why)
		print("PLACES CHECK FAILED ", why)
	return ok

func run() -> void:
	var args := OS.get_cmdline_user_args()
	var profile := ""
	var mode := ""
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):output=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--places-profile="):profile=arg.trim_prefix("--places-profile=")
		if arg.begins_with("--places-mode="):mode=arg.trim_prefix("--places-mode=")
	var stamp := output.get_file()
	work = DIRECTORY+stamp
	if stamp.length()!=22 or profile.length()!=32 or not profile.is_valid_hex_number(false) or not args.has("--temporary"):
		quit(2)
		return
	var user := ProjectSettings.globalize_path(DIRECTORY+"profiles/"+profile).simplify_path()
	var expected := ProjectSettings.globalize_path("res://reports/places_integration/"+stamp).simplify_path()
	if output.simplify_path()!=expected or not FileAccess.file_exists(work+"/owner.json") or FileAccess.get_file_as_string(user+"/owner")!=profile:
		print("Invalid review directory")
		quit(2)
		return
	request = JSON.parse_string(FileAccess.get_file_as_string(work+"/owner.json"))
	report.mode = mode
	var scoped := OS.get_user_data_dir().simplify_path()==user.path_join("Godot/app_userdata/TerraForest")
	if not scoped:print("Private profile was not selected. No world access.")
	var original:="Places_"+profile.left(16)
	var sibling:String=request.get("sibling","")
	var initial:bool=request.slot==original and sibling.is_empty() and mode!="recreate"
	var comparison:bool=request.slot in [original+"_2",original+"_3"] and sibling==original and request.config in ["installed","landscape"] \
			and mode in ["recreate","inspect","resume","travel","switch","interact","damage","sprint","flats"]
	if not check(scoped and request.utc==stamp and request.mode==mode and request.profile==profile
			and (initial or comparison),"private runner profile"):
		finish()
		return
	if not check((DisplayServer.get_name()=="headless")!=args.has("--isolated-render"),"protected display"):
		finish()
		return
	var mount_start:=Time.get_ticks_usec()
	if not mount():
		finish()
		return
	report.mount_us=Time.get_ticks_usec()-mount_start
	var registry:Script=load("res://addons/addon_places/runtime/registry.gd")
	if not check(registry!=null,"runtime registry"):
		finish()
		return
	for row:Dictionary in registry.Index.ENTRIES:
		if row.id==request.identity:entry=row
	if not check(not entry.is_empty() and entry.marker==int(request.marker) and entry.site.ENABLED==request.enabled,
			"expected compiled world admission"):
		finish()
		return
	report.enabled = entry.site.ENABLED
	report.active_entries = registry.select_sites(int(request.generator)).size()
	if mode in ["sprint","flats"]:
		# Hand the *same* private, protected SceneTree to the standard lab.
		# It sets --snapshot-readonly, verifies the save hash and quits.
		var lab:Script=load("res://tests/walking_performance.gd")
		if not check(args.has("--isolated-render") and request.has("read_only_world")
				and args.has("--gameplay-source-slot="+str(request.slot))
				and lab!=null and lab.can_instantiate(),"read-only walking lab"):
			finish()
			return
		set_deferred("script",lab)
		call_deferred("_initialize")
		return
	report.native_grounds = ClassDB.class_exists("NativePlaceGrounds")
	report.private_profile = scoped
	for name:String in ["frontend.gd","lifecycle.gd","contact_audit.gd","interaction.gd","activation.gd","placement_cost.gd","fixture_probe.gd","catalogue_audit.gd","asset_actions.gd","route_review.gd","checkpoint_review.gd","approach_audit.gd","scatter_cost.gd","grove_audit.gd","startup_probe.gd","encounter_audit.gd","../runtime/driveway.gdshaderinc"]:
		var file:=TOOLS+name
		if FileAccess.file_exists(file) and not FileAccess.file_exists(file+".uid"):
			FileAccess.open(file+".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	if mode!="probe":
		var path:=TOOLS+"lifecycle.gd"
		if check(FileAccess.file_exists(path),"missing check driver"):
			var driver:Script=load(path)
			if check(driver!=null and driver.can_instantiate(),"check driver"):
				var scenario:RefCounted=driver.new()
				await scenario.run(self)
				scenario=null
				await process_frame
				await process_frame
	if not FileAccess.file_exists(get_script().resource_path+".uid"):
		FileAccess.open(get_script().resource_path+".uid",FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	finish()

func mount() -> bool:
	# The loader isolation test compares only a script. It leaves the
	# installed libraries and their classes in place on both sides.
	var textures:bool=request.config=="reference" and request.mode in ["textureio","prefetchio","inputio"]
	var bindings_only:bool=textures or request.config in ["landscape","encounters","candidate"]
	var grove_build:String=request.get("grove_build","")
	var grove_descriptor:="res://addons/vegetation_runtime/vegetation_runtime.gdextension"
	if not grove_build.is_empty():
		if not check(request.config=="landscape" and grove_build.length()==20 and grove_build.is_valid_hex_number(false),"vegetation stage identity"):return false
		if GDExtensionManager.is_extension_loaded(grove_descriptor):
			if not check(GDExtensionManager.unload_extension(grove_descriptor)==GDExtensionManager.LOAD_STATUS_OK,"detach tree scatter"):return false
	if bindings_only and not check(ProjectSettings.load_resource_pack(work+"/bindings.zip",true),"private authoring inputs"):return false
	if not grove_build.is_empty():
		var prefix:=DIRECTORY+"vegetation/"+grove_build+"/vegetation_runtime.windows."
		if not check(FileAccess.get_file_as_string(grove_descriptor).count(prefix)==2,"private vegetation paths"):return false
		if not check(GDExtensionManager.load_extension(grove_descriptor)==GDExtensionManager.LOAD_STATUS_OK,"load tree scatter"):return false
	if bindings_only or request.config=="installed":
		for addon:String in EXTENSIONS:
			if not check(GDExtensionManager.is_extension_loaded("res://addons/"+addon+".gdextension"),"installed "+addon):return false
		return true
	var paths:=EXTENSIONS.duplicate()
	for addon:String in paths:
		var path:="res://addons/"+addon+".gdextension"
		if GDExtensionManager.is_extension_loaded(path):
			if not check(GDExtensionManager.unload_extension(path)==GDExtensionManager.LOAD_STATUS_OK,"detach "+addon):return false
	if not check(ProjectSettings.load_resource_pack(work+"/bindings.zip",true),"private bindings"):return false
	paths.reverse()
	for addon:String in paths:
		var path:="res://addons/"+addon+".gdextension"
		var descriptor:=FileAccess.get_file_as_string(path)
		if request.config=="reference":
			if not check(descriptor.contains("res://addons/") and not descriptor.contains(DIRECTORY),"reference "+addon):return false
		else:
			var library:String=request.libraries.get(addon.get_slice("/",0),"")
			if not check(library.begins_with(DIRECTORY+"runtime/") and descriptor.contains(library),"private "+addon):return false
		if not check(GDExtensionManager.load_extension(path)==GDExtensionManager.LOAD_STATUS_OK,"load "+addon):return false
	return true

func finish() -> void:
	report.failures=failures
	report.peak_bytes=OS.get_static_memory_peak_usage()
	var file:=FileAccess.open(output.path_join("results.json"),FileAccess.WRITE)
	file.store_string(JSON.stringify(report,"\t"))
	file.close()
	print("PLACES INTEGRATION ", "PASS" if failures.is_empty() else "FAIL", " ", report.mode)
	quit(0 if failures.is_empty() else 1)
