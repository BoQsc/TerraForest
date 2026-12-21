# SPDX-License-Identifier: 0BSD
extends SceneTree
const Provider = preload("res://addons/tf_ranger/parked_prototype_cache.gd")
const OUTPUT := Provider.PATH
const RECEIPT := Provider.RECEIPT
const SOURCES := Provider.RECIPE + Provider.MODELS
func _initialize()->void:run.call_deferred()
func run()->void:
	var engine:String=Engine.get_version_info().string
	var previous:Variant=JSON.parse_string(FileAccess.get_file_as_string(RECEIPT)) if FileAccess.file_exists(RECEIPT) else null
	if previous is Dictionary and previous.get("engine")==engine and Provider.valid_receipt(previous):
		print("VEHICLE_PROTOTYPE_BAKE current");quit();return
	if "--check-only" in OS.get_cmdline_user_args():push_error("Parked vehicle bake is stale");quit(1);return
	var sources:Dictionary={}
	for path:String in SOURCES:
		sources[path]=FileAccess.get_sha256(path)
		if sources[path].is_empty():push_error("Missing vehicle bake source: "+path);quit(1);return
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	var body:RigidBody3D=load("res://addons/tf_ranger/car.tscn").instantiate();body.freeze=true;body.process_mode=Node.PROCESS_MODE_DISABLED;root.add_child(body)
	body.set_controls_enabled(false);body.set_physics_process(false);await process_frame
	var parts := Provider.ModelBake.visible_parts(body)
	var result:Dictionary=ClassDB.instantiate("NativeVehiclePrototype").bake(parts);body.free()
	if not result.ok or result.parts.size()!=1:push_error("Ranger parked bake failed: "+str(result));quit(1);return
	var pending:=OUTPUT.trim_suffix(".res")+".pending.res"
	if ResourceSaver.save(result.parts[0].mesh,pending,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
	if DirAccess.rename_absolute(pending,OUTPUT)!=OK:quit(1);return
	result.erase("parts")
	var receipt:Dictionary={"schema":1,"engine":engine,"sources":sources,"output_sha256":FileAccess.get_sha256(OUTPUT),"bake":result,"provenance":"Derived by original native consolidation from the supplied Vehicle.glb and existing runtime transforms/materials; retains vehicle_demo/LICENSE.txt (0BSD). No new art or external dependency."}
	var file:=FileAccess.open(RECEIPT+".pending",FileAccess.WRITE)
	if file==null:quit(1);return
	file.store_string(JSON.stringify(receipt,"  ")+"\n");file.close()
	if DirAccess.rename_absolute(RECEIPT+".pending",RECEIPT)!=OK:quit(1);return
	print("VEHICLE_PROTOTYPE_BAKE baked ",JSON.stringify(result));await process_frame;quit()
