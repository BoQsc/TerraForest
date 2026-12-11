# SPDX-License-Identifier: 0BSD
extends RefCounted
## Tiny original design exported by the real M03 serializer into an admitted
## ensemble's owned scratch. Never writes project sources or personal libraries.
const ID="a8231f5b5fdb4018bd2d602ae770138c"
const PACKAGE="example.coop_marker"
class ExportScope extends RefCounted:
	# Select the ordinary export catalog explicitly; the shared editor also
	# publishes a separate ephemeral catalog. Both actual owners remain alive.
	var source:RefCounted
	var cancelled:bool:
		get:return source.cancelled
	var generation:int:
		get:return source.generation
	var world:RefCounted:
		get:return source.world
	func entries(capability:String)->Array[Dictionary]:
		var result:Array[Dictionary]=source.entries(capability)
		return result.filter(func(entry:Dictionary):return entry.module=="terraforest.content") if capability=="prefab.catalog" else result
static func prepare(game:Node,owned:String)->Dictionary:
	var archive:=owned.path_join("coop_building_export/addon_building_pack.zip")
	if FileAccess.file_exists(archive):return {"ok":true,"archive":archive}
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	asset.resource_name="Cooperative building marker"
	asset.set_meta("tf_variant_id",ID);asset.set_meta("tf_variant_schema",1);asset.set_meta("tf_variant_source",{"kind":"blank"})
	if not asset.configure(PackedInt32Array([0,0,0,1])) or not asset.configure_attachment_envelope(AABB(Vector3.ZERO,Vector3(1,3,1))) or not asset.configure_model_attachments([{"model":"example.building_props.wooden_post","transform":Transform3D(Basis.IDENTITY,Vector3(.5,2,.5))}]):return {"ok":false,"reason":"Original native marker definition refused"}
	var pack=preload("res://addons/tf_authoring/building_pack.gd").new()
	var scope:=ExportScope.new();scope.source=game.package_context.packages._active["terraforest.content"].context
	var result:Dictionary=pack.begin(scope,[asset],PACKAGE,"1.0.0",owned.path_join("coop_building_export"),true)
	if not result.ok:return result
	var deadline:=Time.get_ticks_msec()+15000
	while result.get("pending",false) or pack.busy():
		var ready:Dictionary=pack.poll()
		if not ready.is_empty():result=ready;break
		if Time.get_ticks_msec()>=deadline:pack.close();return {"ok":false,"reason":"Owned marker export timed out"}
		await game.get_tree().process_frame
	pack.close();return result
static func install(game:Node,archive:String,package:String=PACKAGE)->Dictionary:
	if game.package_context.packages.is_active(package):return {"ok":true,"active":true}
	var manager:Node=game.package_context.downloads
	if manager==null:return {"ok":false,"reason":"Local addon installer unavailable in the joined scene"}
	if not FileAccess.file_exists(archive):return {"ok":false,"reason":"Owned building archive unavailable"}
	var response:={"result":{}}
	var listener:=func(value:Dictionary):response.result=value
	manager.finished.connect(listener)
	var started:Dictionary=manager.install_zip(archive,FileAccess.get_sha256(archive),true)
	var deadline:=Time.get_ticks_msec()+15000
	while started.ok and response.result.is_empty() and Time.get_ticks_msec()<deadline:await game.get_tree().process_frame
	manager.finished.disconnect(listener)
	return response.result if not response.result.is_empty() else {"ok":false,"reason":started.get("reason","Owned building installation timed out")}
static func observe(game:Node,bounds:AABB)->Dictionary:
	var first:=Vector3i(bounds.position.floor());var size:=Vector3i(bounds.end.ceil())-first
	var cells:Resource=game.structures.blocks.capture_prefab(first,size)
	var model:Node3D=game.structures.model("example.building_props.wooden_post")
	if cells==null or model==null:return {}
	var state:Dictionary=model.placement_patch_state()
	var packet:PackedByteArray=model.capture_placement_patch(first,size,state.revision,state.owner)
	var members:Dictionary=model.placement_patch_members(packet)
	if not members.get("ok",false) or members.ids.size()>128:return {}
	var models:Dictionary={}
	for identity:int in members.ids:models[str(identity)]=var_to_bytes(model.get_instance(identity)).hex_encode().sha256_text()
	return {"cells":var_to_bytes(cells.get_records()).hex_encode().sha256_text(),"models":models}
