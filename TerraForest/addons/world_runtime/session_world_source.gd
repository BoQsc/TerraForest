# SPDX-License-Identifier: 0BSD
extends RefCounted
## One worker-prepared durable generation shared by optional session adapters.
## Product enumeration, validation and
## reads stay in the native owners; this bridge holds their lifetime together.
## The host drains transfer jobs before closing the source or its backend.
var native: RefCounted
var error := ""
var _archive: RefCounted
var _terrain: RefCounted
var _water: RefCounted
var _root := PackedByteArray()
var _root_digest := PackedByteArray()
var _close_mutex:=Mutex.new()

func prepare(codec: RefCounted,path: String,projection: RefCounted,world: PackedByteArray,epoch: int,watermark: int,minimum: Vector3i,maximum: Vector3i,terrain_base: RefCounted=null,water_base: RefCounted=null) -> bool:
	if native!=null or _archive!=null or codec==null or projection==null or not projection.has_method("select") or world.size()!=32 or epoch<1 or watermark<0: return false
	var raw: RefCounted=ClassDB.instantiate("NativeWorldArchive")
	_archive=codec.create_source_view(raw)
	if _archive==null: error="Source generation could not be pinned";return false
	var pinned: Dictionary=raw.decode(_archive.read(path))
	if not pinned.get("ok",false): return _refuse("Pinned root validation failed")
	var selected: Dictionary=projection.select(pinned.sections)
	if not selected.get("ok",false) or not pinned.sections.get("terrain") is PackedByteArray: return _refuse("Public projection refused the pinned root")
	var sections: Dictionary=selected.sections
	sections["terrain"]=pinned.sections.terrain
	# Legacy inline terrain needs the separate bounded normalization path.
	if sections.terrain.size()!=40 or sections.terrain.slice(0,4).get_string_from_ascii()!="TFTR": return _refuse("Legacy terrain requires bounded normalization")
	_root=raw.encode(sections)
	if _root.is_empty(): return _refuse("Public root encoding failed")
	_root_digest=digest(_root)
	_terrain=ClassDB.instantiate("NativeTerrainRegionStore")
	var opened: bool=_terrain.open_overlay(path+".terrain",terrain_base,false) if terrain_base!=null else _terrain.open_store(path+".terrain",false)
	if not opened: return _refuse("Terrain source view could not open")
	var products: Dictionary=_terrain.session_records(sections.terrain,minimum,maximum)
	if not products.get("ok",false): return _refuse("Terrain products could not be enumerated")
	var sources: Array=[{"records":[{"key":"world/root","codec":"world.archive","version":1,"flags":3,"bytes":_root.size(),"digest":_root_digest}],"reader":read_root},
		{"records":products.records,"reader":read_terrain.bind(sections.terrain)}]
	if sections.has("volumetric_water"):
		_water=ClassDB.instantiate("NativeWaterRegionStore")
		opened=_water.open_overlay(path+".water",water_base,false) if water_base!=null else _water.open_view(path+".water")
		if not opened: return _refuse("Water source view could not open")
		products=_water.session_records(sections.volumetric_water,16384,not bool(ProjectSettings.get_setting("terraforest/test_partial_water_source",false)))
		if not products.get("ok",false): return _refuse("Water products could not be enumerated")
		sources.append({"records":products.records,"reader":read_water.bind(sections.volumetric_water),"regional_codec":"water.generated_region.zstd"})
	if sections.has("structures"):
		products=_archive.session_records(minimum*64,(maximum+Vector3i.ONE)*64,16384)
		if not products.get("ok",false): return _refuse("Structure products could not be enumerated")
		sources.append({"records":products.records,"reader":_archive.read_session_record})
	native=ClassDB.instantiate("NativeSessionWorld")
	if not native.prepare_source(world,epoch,watermark,sources): return _refuse("Native public manifest admission failed")
	return true

static func digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash:=HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish()
func read_root(expected: PackedByteArray) -> PackedByteArray:
	return _root if expected==_root_digest else PackedByteArray()
func read_terrain(expected: PackedByteArray,reference: PackedByteArray) -> PackedByteArray:
	return _terrain.read_session_record(reference,expected)
func read_water(expected: PackedByteArray,reference: PackedByteArray) -> PackedByteArray:
	return _water.read_session_record(reference,expected)
func _refuse(reason: String) -> bool:
	error=reason; close(); return false
func close() -> void:
	_close_mutex.lock()
	# Native close waits for any in-flight reader before borrowed stores/pins
	# are released. No new read can enter the drained source.
	if native!=null: native.close(); native=null
	if _archive!=null: _archive.release(); _archive=null
	if _terrain!=null: _terrain.close(); _terrain=null
	if _water!=null: _water.close(); _water=null
	_root=PackedByteArray(); _root_digest=PackedByteArray()
	_close_mutex.unlock()
