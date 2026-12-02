# SPDX-License-Identifier: 0BSD
extends "res://tests/outdoor_support_batches.gd"
class CoastTerrain extends Terrain:
	func elevation(x:float)->float:return 39.0+fposmod(x,128.0)*0.05
	func request_surface_batch(points:PackedVector3Array,token:int)->bool:
		assert(points.size()<=64)
		var p:=PackedVector3Array();var n:=PackedVector3Array()
		for point:Vector3 in points:
			assert(point.x>=2 and point.x<1998 and point.z>=2 and point.z<1998)
			p.append(Vector3(point.x,elevation(point.x),point.z));n.append(Vector3.ZERO)
		surface_batch_ready.emit.call_deferred(token,p,n,epoch,published_revision)
		return true
	func request_density_scan(points:PackedVector3Array,token:int,_depth:int,_interpolated:bool)->bool:
		requests.append(points.size())
		var values:=PackedFloat32Array()
		for point:Vector3 in points:values.append(point.y-elevation(point.x))
		_deliver.call_deferred({"token":token,"epoch":epoch,"revision":density_revision,"status":"ok","values":values})
		return true
class CoastStructures extends Structures:
	func all_model_collections()->Dictionary:return models
func run()->void:
	if not FileAccess.file_exists("res://tests/desert_coastal_job.gd.uid"):FileAccess.open("res://tests/desert_coastal_job.gd.uid",FileAccess.WRITE).store_string(ResourceUID.id_to_text(ResourceUID.create_id())+"\n")
	var game:=Game.new();root.add_child(game)
	game.terrain=CoastTerrain.new();game.add_child(game.terrain)
	game.structures=CoastStructures.new();game.structures.blocks=Models.new();game.add_child(game.structures.blocks)
	var catalog:Dictionary={}
	for definition:Dictionary in JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_desert_content/models.json")):
		var mesh:Mesh=load("res://addons/addon_desert_content/"+definition.mesh)
		var owner:=Models.new();owner.prototype=mesh.get_aabb();game.add_child(owner)
		game.structures.models[definition.id]=owner;catalog[definition.id]=mesh
	var job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	check(job.start_beach(game,[],1703,catalog,12345),"native coastal admission")
	while not job.advance():await process_frame
	var result:Dictionary=job.get_result();print("COASTAL_JOB_RESULT ok=",result.get("ok",false)," reason=",result.get("reason","")," filters=",result.get("coastal_filter_counts",[])," placements=",result.get("placements",[]).size())
	check(result.get("ok",false),"coastal survey respects actual 64-sample request limit")
	check(result.get("placements",[]).size()>0 and result.placements.size()<=512,"coastal support admits a bounded population")
	var rim_only:=true
	for row:Dictionary in result.get("placements",[]):
		var point:Vector3=row.position
		if minf(minf(point.x,point.z),minf(2000-point.x,2000-point.z))>140:rim_only=false
	check(rim_only,"inland low-elevation stripes never qualify as ocean beach")
	game.free();await process_frame
	print("DESERT COASTAL JOB checks=",checks," failures=",failures);quit(1 if failures else 0)
