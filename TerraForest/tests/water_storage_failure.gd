# SPDX-License-Identifier: 0BSD
extends "res://tests/water_region_store.gd"
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
const Backend=preload("res://addons/volumetric_terrain/terrain_backend.gd")
func write_bytes(path:String,bytes:PackedByteArray)->void:
 var f:=FileAccess.open(path,FileAccess.WRITE);f.store_buffer(bytes);f.close()
func _initialize()->void:
 for generated in [false,true]:exercise(generated)
 print("WATER_STORAGE_FAILURE failures=",failures);quit(1 if failures else 0)
func exercise(generated:bool)->void:
 var folder:=ProjectSettings.globalize_path("user://water_failure_check_"+str(Time.get_ticks_usec()))
 DirAccess.make_dir_recursive_absolute(folder)
 var path:=folder.path_join("world.trw");var archive=ClassDB.instantiate("NativeWorldArchive");check(archive.acquire(path),"isolated archive leased")
 var backend=Backend.new();backend._water_pack_storage=generated;backend.save_path=path;backend.snapshot_codec=archive;backend.native=ClassDB.instantiate("TerrainCore")
 backend.native.execute(Codec.command(6,[42,19]))
 var terrain:PackedByteArray=backend.native.execute(Codec.command(4)).slice(12)
 var sections:Dictionary={"terrain":terrain,"volumetric_water":packet(125000)}
 var converted:Dictionary=backend._water_storage_sections(sections,path,true)
 check(not converted.is_empty(),"production save adapter creates checkpoint")
 if converted.is_empty():archive.release();quit(1);return
 var canonical:PackedByteArray=archive.encode(converted);check(archive.publish(path,canonical)==OK,"canonical fixture published")
 check(backend._load()=="World loaded" and backend.write_allowed,"production load accepts complete checkpoint")
 check(backend._water_pack_storage==generated,"load preserves legacy or generated storage family")
 var store=ClassDB.instantiate("NativeWaterRegionStore");check(store.open_store(path+".water"),"exclusive sidecar lease acquired")
 backend.write_allowed=true
 check(backend._load().begins_with("ERROR: water checkpoint") and not backend.write_allowed,"competing sidecar owner blocks load and writes")
 check(backend._save().begins_with("ERROR:") and archive.read(path)==canonical,"failed load cannot overwrite canonical save")
 store.close()
 var checkpoint:PackedByteArray=converted.volumetric_water.slice(16,48)
 check(store.open_store(path+".water"),"sidecar inspection opens")
 var digest:PackedByteArray
 if generated:
  var index:=FileAccess.get_file_as_bytes(path+".water/"+checkpoint.hex_encode()+".windex")
  digest=index.slice(20,52)
 else:
  var page:Dictionary=store.checkpoint_page(checkpoint,0,1);digest=page.digests
 store.close()
 var blob_path:=path+".water/"+digest.hex_encode()+(".wpack" if generated else ".water")
 var original:PackedByteArray=FileAccess.get_file_as_bytes(blob_path)
 write_bytes(blob_path,PackedByteArray([1,2,3]));backend.write_allowed=true
 check(backend._load().begins_with("ERROR: water checkpoint") and not backend.write_allowed,"corrupt blob blocks production load and writes")
 check(archive.read(path)==canonical,"corrupt sidecar leaves canonical bytes unchanged")
 write_bytes(blob_path,original);backend.write_allowed=true
 check(backend._load()=="World loaded","repair of dependency permits exact load")
 var checkpoint_path:=path+".water/"+checkpoint.hex_encode()+(".windex" if generated else ".checkpoint")
 var manifest:PackedByteArray=FileAccess.get_file_as_bytes(checkpoint_path)
 check(DirAccess.remove_absolute(checkpoint_path)==OK,"test removes only its own checkpoint")
 backend.write_allowed=true
 check(backend._load().begins_with("ERROR: water checkpoint") and not backend.write_allowed,"missing manifest blocks production load")
 write_bytes(checkpoint_path,manifest)
 # A save-time exclusive lease failure must report failure before outer publication.
 check(store.open_store(path+".water"),"save-failure injection lease acquired")
 var result:Dictionary=backend._publish_frozen(sections,terrain,path,archive)
 check(not result.success and archive.read(path)==canonical,"frozen save failure retains canonical archive")
 store.close()
 if generated:
  var live:RefCounted=ClassDB.instantiate("NativeRegionalWater")
  var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
  backend.snapshot_preparers.volumetric_water=ClassDB.instantiate("NativeWaterMapIdentity")
  backend.snapshot_validators.volumetric_water=live
  check(backend._load()=="World loaded" and backend.components.volumetric_water==converted.volumetric_water,"prepared restore retains the compact TFWG reference")
  var prepared:Dictionary=backend._prepare_component_restores()
  check(prepared.has("volumetric_water") and live.restore_prepared(prepared.volumetric_water),"production loader hands off the privately verified water owner")
  check(live.statistics().water_ml==125000,"legacy checkpoint retained all water")
  var snapshot:Variant=live.capture_region_checkpoint(catalog)
  backend._apply_components({"epoch":backend.component_epoch,"generation":1,"sections":{"volumetric_water":snapshot}})
  check(backend._component_capture_valid and backend.components.volumetric_water==snapshot,"save queue preserves immutable regions until publication")
  write_bytes(blob_path,PackedByteArray([1,2,3]))
  check(backend._save().begins_with("ERROR: water checkpoint") and archive.read(path)==canonical,"missing or corrupt reusable pack cannot be republished")
  write_bytes(blob_path,original)
  check(backend._save().begins_with("World saved and verified"),"retry after pack repair succeeds without a reload")
  check(backend._shutdown_save().begins_with("World already saved"),"an unchanged exit can reuse verified water")
  write_bytes(blob_path,PackedByteArray([1,2,3]))
  check(backend._shutdown_save().begins_with("ERROR: saved water") and not backend._last_save_success,"an unchanged exit cannot acknowledge a damaged pack")
  write_bytes(blob_path,original)
  check(backend._shutdown_save().begins_with("World saved and verified"),"exit retries the failed publication after repair")
  check(live.brush(Vector3(4.25,36.25,1000.25),0.1,-500)==500,"edit after retry changes live quantities")
  backend._apply_components({"epoch":backend.component_epoch,"generation":2,"sections":{"volumetric_water":live.capture_region_checkpoint(catalog)}})
  check(backend._save().begins_with("World saved and verified") and backend._load()=="World loaded","next regional save and reopen use the new root")
  prepared=backend._prepare_component_restores()
  check(prepared.has("volumetric_water") and live.restore_prepared(prepared.volumetric_water) and live.statistics().water_ml==124500,"the edited water quantity survives the compound archive")
 archive.release()
