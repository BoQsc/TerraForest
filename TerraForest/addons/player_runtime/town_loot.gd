# SPDX-License-Identifier: 0BSD
extends RefCounted
## One-time contents pass for existing town storage, saved with the world.
const LIMIT:=4096
const MAGIC:=0x32534c54
# A legacy surface list can be half finished without the owner's approval.
# Only generation and the confirmed solo update may set this bit.
const SUPPLIES_ENABLED:=8
var supplies_enabled:=false
var visited:Dictionary={}
var complete:=false
var upper_identity:=0
var initialized:=false
var pending:=PackedInt64Array()
var cursor:=0
var started:=false
var towns:=PackedVector3Array()
var tables:RefCounted
var _check_after:=0

func _supplies()->RefCounted:
	if tables==null:tables=ClassDB.instantiate("NativeLooseSupplies")
	return tables

func prepare(persistence:RefCounted)->bool:
	return persistence.register_component("town_scrap_v1",capture_snapshot,restore_snapshot,self,PackedByteArray())

func capture_snapshot()->PackedByteArray:
	var ids:Array=visited.keys();ids.sort()
	var bytes:=PackedByteArray();bytes.resize(20+ids.size()*8)
	bytes.encode_u32(0,MAGIC);bytes.encode_u32(4,int(complete)+int(initialized)*2);bytes.encode_u32(8,ids.size());bytes.encode_u64(12,upper_identity)
	if supplies_enabled:bytes.encode_u32(4,bytes.decode_u32(4)|SUPPLIES_ENABLED)
	for index in ids.size():bytes.encode_u64(20+index*8,ids[index])
	if tables!=null:
		var extra:PackedByteArray=tables.capture_snapshot()
		if not extra.is_empty():
			bytes.encode_u32(4,bytes.decode_u32(4)|4)
			bytes.append_array(extra)
	return bytes

func validate_snapshot(bytes:PackedByteArray)->bool:
	if bytes.is_empty():return true
	if bytes.size()<20 or bytes.decode_u32(0)!=MAGIC or bytes.decode_u32(4)>15:return false
	var count:=bytes.decode_u32(8)
	var end:=20+count*8
	if count>LIMIT or bytes.size()<end:return false
	if (bytes.decode_u32(4)&4)!=0:
		if bytes.size()==end or not _supplies().validate_snapshot(bytes.slice(end)):return false
	elif bytes.size()!=end:return false
	var maximum:=bytes.decode_u64(12)
	if maximum<0 or ((bytes.decode_u32(4)&2)==0 and (maximum!=0 or count>0 or (bytes.decode_u32(4)&1)!=0)):return false
	var previous:=0
	for index in count:
		var identity:=bytes.decode_u64(20+index*8)
		if identity<=previous or identity>maximum:return false
		previous=identity
	return true

func restore_snapshot(bytes:PackedByteArray)->bool:
	if not validate_snapshot(bytes):return false
	tables=null;_check_after=0;supplies_enabled=false
	visited.clear();complete=false;initialized=false;upper_identity=0;started=false;pending=PackedInt64Array();cursor=0;towns=PackedVector3Array()
	if bytes.is_empty():return true
	supplies_enabled=(bytes.decode_u32(4)&SUPPLIES_ENABLED)!=0
	complete=(bytes.decode_u32(4)&1)!=0;initialized=(bytes.decode_u32(4)&2)!=0;upper_identity=bytes.decode_u64(12)
	for index in bytes.decode_u32(8):visited[bytes.decode_u64(20+index*8)]=true
	if (bytes.decode_u32(4)&4)!=0:return _supplies().restore_snapshot(bytes.slice(20+visited.size()*8))
	return true

static func districts(plan:Dictionary)->PackedVector3Array:
	var points:=PackedVector3Array()
	for place:Dictionary in plan.get("places",[]):
		if int(place.id)>=30 and int(place.id)<200:points.append(place.position)
	return points

func can_enable()->bool:
	return not supplies_enabled and (tables==null or not tables.complete())

func can_enable_in(game:Node)->bool:
	return not game.terrain.backend.readonly_snapshot and can_enable() and _find_towns(game)

func _find_towns(game:Node)->bool:
	if towns.is_empty():towns=districts(game.generated_region.store.get_plan())
	return not towns.is_empty()

func enable_supplies(game:Node)->bool:
	if not can_enable_in(game):return false
	supplies_enabled=true
	game.terrain.changed_since_save=true
	return true

func stock_surfaces(game:Node)->Dictionary:
	if not supplies_enabled or game.terrain.backend.readonly_snapshot:return {"ok":false,"remaining":0,"placed":0,"changed":false}
	if not _find_towns(game):return {"ok":true,"remaining":0,"placed":0,"changed":false}
	var result:Dictionary=_supplies().advance(game.structures,game.pickups,game.terrain.backend.world_seed,towns)
	if result.get("changed",false):game.terrain.changed_since_save=true
	return result

func step(storage:Object)->bool:
	if storage.game.terrain.backend.readonly_snapshot:return true
	var game:Node=storage.game
	if game.loading_active or game.shutdown_requested or not game.terrain.world_ready or game.terrain.pending_edit:return false
	if not supplies_enabled or (complete and tables!=null and tables.complete()):return true
	if not _find_towns(game):return false
	# Only resume the approved pass. Visiting a new page cannot start one.
	var ready:bool=game.get("pickups")==null or (tables!=null and tables.complete())
	if not ready and Time.get_ticks_msec()>=_check_after:
		var report:=stock_surfaces(game)
		ready=report.ok and report.remaining==0
		if not report.get("changed",false):_check_after=Time.get_ticks_msec()+1500
	if complete:return ready
	if not started:
		if not initialized:
			upper_identity=storage.collection.stats().last_identity;initialized=true;game.terrain.changed_since_save=true
		pending=storage.collection.get_ids()
		if pending.size()>LIMIT:return false
		started=true
	for work in 4:
		if cursor>=pending.size():
			complete=true;return ready
		var identity:int=pending[cursor];cursor+=1
		if identity>upper_identity or visited.has(identity) or visited.size()>=LIMIT:continue
		var values:PackedFloat32Array=storage.collection.get_instance(identity)
		if values.size()!=12:continue
		var point:Vector3=storage.collection.to_global(Vector3(values[3],values[7],values[11]))
		var in_town:=false
		for town:Vector3 in towns:
			if Vector2(point.x-town.x,point.z-town.z).length_squared()<224*224:in_town=true;break
		if not in_town:continue
		if not storage.store.has_contents(identity):
			if not storage.store.seed_contents(identity,preload("res://addons/player_runtime/salvage_catalog.gd").supplies(game.terrain.backend.world_seed,identity)):
				cursor-=1;return false
		if not storage.protect(identity,true):cursor-=1;return false
		visited[identity]=true;game.terrain.changed_since_save=true
	return false

func rescan()->void:
	if not supplies_enabled:return
	# A newly admitted region may contain an original chest. Per-chest markers
	# prevent repeats; the captured upper bound excludes later player placements.
	complete=false;started=false;pending=PackedInt64Array();cursor=0
