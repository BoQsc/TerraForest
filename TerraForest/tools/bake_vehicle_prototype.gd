# SPDX-License-Identifier: 0BSD
extends SceneTree
const Provider = preload("res://addons/tf_ranger/parked_prototype_cache.gd")
const OUTPUT := Provider.PATH
const RECEIPT := Provider.RECEIPT
const SOURCES := Provider.RECIPE + Provider.MODELS
## Keep every transparent surface in its own draw. Only the opaque panels
## and wheels are eligible for native assembly. Never override alpha to
## make a transparent mesh pass the native material check.
static func assemble(parts: Array) -> Dictionary:
	var opaque := []
	var glass := []
	for part: Dictionary in parts:
		var mesh: ArrayMesh = part.mesh
		var solid: ArrayMesh = mesh
		for i in range(mesh.get_surface_count()-1,-1,-1):
			var material: Material = mesh.surface_get_material(i)
			if not material is StandardMaterial3D or material.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:
				continue
			var window := SurfaceTool.new()
			window.begin(Mesh.PRIMITIVE_TRIANGLES)
			window.set_material(material)
			window.append_from(mesh,i,part.transform)
			glass.append(window)
			if solid==mesh:
				solid = mesh.duplicate()
			solid.surface_remove(i)
		if solid.get_surface_count():
			opaque.append({"mesh":solid,"transform":part.transform,"material":part.material})
	var result: Dictionary = ClassDB.instantiate("NativeVehiclePrototype").bake(opaque)
	if not result.ok or result.parts.size()!=1:
		return result
	var combined: ArrayMesh = result.parts[0].mesh
	for window: SurfaceTool in glass:
		window.commit(combined)
	result.source_parts = parts.size()
	result.glass_surfaces = glass.size()
	return result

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
	var result:Dictionary=assemble(parts);body.free()
	if not result.ok or result.parts.size()!=1:push_error("Ranger parked bake failed: "+str(result));quit(1);return
	var pending:=OUTPUT.trim_suffix(".res")+".pending.res"
	if ResourceSaver.save(result.parts[0].mesh,pending,ResourceSaver.FLAG_COMPRESS)!=OK:quit(1);return
	if DirAccess.rename_absolute(pending,OUTPUT)!=OK:quit(1);return
	result.erase("parts")
	var receipt:Dictionary={"schema":1,"engine":engine,"sources":sources,"output_sha256":FileAccess.get_sha256(OUTPUT),"bake":result,"provenance":"SUV 06 by Clyoan v2026.12.26 (CC0-1.0). See addons/structures/props/PROVENANCE.md."}
	var file:=FileAccess.open(RECEIPT+".pending",FileAccess.WRITE)
	if file==null:quit(1);return
	file.store_string(JSON.stringify(receipt,"  ")+"\n");file.close()
	if DirAccess.rename_absolute(RECEIPT+".pending",RECEIPT)!=OK:quit(1);return
	print("VEHICLE_PROTOTYPE_BAKE baked ",JSON.stringify(result));await process_frame;quit()
