# SPDX-License-Identifier: 0BSD
extends "res://tests/outdoor_support_batches.gd"
class CoastTerrain extends Terrain:
	func elevation(point:Vector3)->float:
		var edge:=minf(minf(point.x,point.z),minf(2000-point.x,2000-point.z))
		return 39.0+(edge if edge<160 else fposmod(point.x,128.0))*0.05
	func request_surface_batch(points:PackedVector3Array,token:int)->bool:
		assert(points.size()<=64)
		var p:=PackedVector3Array();var n:=PackedVector3Array()
		for point:Vector3 in points:
			assert(point.x>=2 and point.x<1998 and point.z>=2 and point.z<1998)
			p.append(Vector3(point.x,elevation(point),point.z));n.append(Vector3.ZERO)
		surface_batch_ready.emit.call_deferred(token,p,n,epoch,published_revision)
		return true
	func request_density_scan(points:PackedVector3Array,token:int,_depth:int,_interpolated:bool)->bool:
		requests.append(points.size())
		var values:=PackedFloat32Array()
		for point:Vector3 in points:values.append(point.y-elevation(point))
		_deliver.call_deferred({"token":token,"epoch":epoch,"revision":density_revision,"status":"ok","values":values})
		return true
class CoastStructures extends Structures:
	var _queries:=CoastQueries.new()
	var _exclusion_archive:RefCounted
	var _storage_checkpoint:=PackedByteArray()
	func all_model_collections()->Dictionary:return models
class CoastQueries extends RefCounted:
	var pending:=2
	var waiting:=false
	var polls:=0
	var unavailable:=false
	func configure_archive(_archive:RefCounted,_checkpoint:PackedByteArray)->void:pass
	func exclusion_stats()->Dictionary:return {"state":"unavailable" if unavailable else "pending" if waiting else "ready"}
	func overlap_mask(blocks:Node3D,models:Array,poses:Array[Transform3D],bounds:AABB)->PackedByteArray:
		assert(poses.size()<=64)
		if unavailable:return PackedByteArray()
		polls+=1;waiting=pending>0
		if waiting:pending-=1;return PackedByteArray()
		var result:=PackedByteArray();result.resize(poses.size())
		var owners:Array=[blocks];owners.append_array(models)
		var identity:Array[Transform3D]=[Transform3D()]
		for i in poses.size():
			for owner:Node3D in owners:
				if owner.overlap_mask(identity,poses[i]*bounds)[0]!=0:result[i]=1;break
		return result
class CoastWater extends Water:
	func depth_at(_point:Vector3)->float:return 0
class CoastFleet extends Fleet:
	func query_near(_point:Vector3,_radius:float,_maximum:int,_budget:int)->Dictionary:
		return {"ok":true,"complete":true,"ids":PackedInt64Array()}
func run()->void:
	if not FileAccess.file_exists("res://tests/desert_coastal_job.gd.uid"):FileAccess.open("res://tests/desert_coastal_job.gd.uid",FileAccess.WRITE).store_string(ResourceUID.id_to_text(ResourceUID.create_id())+"\n")
	var game:=Game.new();root.add_child(game)
	game.lakes.water=CoastWater.new();game.world_vehicle.fleet=CoastFleet.new()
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
	check(game.structures._queries.pending==0 and game.structures._queries.polls>2,"exact exclusions wait for pending native archive pages")
	check(result.get("placements",[]).size()>0 and result.placements.size()<=512,"coastal support admits a bounded population")
	var rim_only:=true
	for row:Dictionary in result.get("placements",[]):
		var point:Vector3=row.position
		if minf(minf(point.x,point.z),minf(2000-point.x,2000-point.z))>140:rim_only=false
	check(rim_only,"inland low-elevation stripes never qualify as ocean beach")
	# Audit every straight shore, not only the richest generated group.
	for side in 4:
		var covered:=0
		for station in range(144,1857,16):
			var nearest:=2000.0
			for row:Dictionary in result.get("placements",[]):
				var point:Vector3=row.position
				var depth:float=[point.z,2000-point.x,2000-point.z,point.x][side]
				if depth<140:nearest=minf(nearest,absf((point.x if side%2==0 else point.z)-station))
			if nearest<=48:covered+=1
		check(covered>=98,"at least 90% of shoreline stations have props within 48 m: side "+str(side))
	game.structures._queries.unavailable=true
	var unavailable_job:RefCounted=ClassDB.instantiate("NativeOutdoorGeneration")
	check(unavailable_job.start_beach(game,[],1703,catalog,12346),"start unavailable-exclusion regression")
	while not unavailable_job.advance():await process_frame
	var unavailable_result:Dictionary=unavailable_job.get_result()
	check(not unavailable_result.get("ok",true) and "exclusion unavailable" in unavailable_result.get("reason",""),"unavailable exclusions fail closed instead of silently publishing")
	game.free();await process_frame
	print("DESERT COASTAL JOB checks=",checks," failures=",failures);quit(1 if failures else 0)
