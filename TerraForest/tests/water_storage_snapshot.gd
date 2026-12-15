# SPDX-License-Identifier: 0BSD
extends "res://tests/water_region_store.gd"
func _initialize()->void:
 var folder:=ProjectSettings.globalize_path("user://water_storage_check_"+str(Time.get_ticks_usec()))
 var store=ClassDB.instantiate("NativeWaterRegionStore");check(store.open_store(folder),"isolated store opens")
 var original:PackedByteArray=packet(125000)
 check_loaded_records(original)
 if "--large-contacts" in OS.get_cmdline_user_args():check_large_contacts(store)
 for version in [12,13]:
  var edited:=original.duplicate();edited.encode_u32(4,version)
  var component:PackedByteArray=store.publish_water_snapshot(edited)
  check(not component.is_empty() and store.expand_water_snapshot(component)==edited,"Edited checkpoint preserves version %d bytes before migration"%version)
  var generated:=original.duplicate();generated.encode_u32(4,version)
  generated.encode_u32(32+generated.decode_u32(8)+12,1)
  var packed:PackedByteArray=store.pack_generated_snapshot(generated)
  check(not packed.is_empty() and store.unpack_generated_snapshot(packed)==generated,"Generated checkpoint preserves version %d canonical hash before occupancy migration"%version)
 var encoded:PackedByteArray=store.publish_water_snapshot(original)
 check(encoded.size()>48 and encoded.slice(0,4).get_string_from_ascii()=="TFWS","edited snapshot becomes checkpoint component")
 check(store.expand_water_snapshot(encoded)==original,"checkpoint component expands byte exactly")
 var dry:PackedByteArray=packet(0);var dry_encoded:PackedByteArray=store.publish_water_snapshot(dry)
 check(store.expand_water_snapshot(dry_encoded)==dry and store.expand_water_snapshot(encoded)==original,"old and empty-override component versions remain exact")
 var legacy:PackedByteArray=original.duplicate();legacy.encode_u32(32+legacy.decode_u32(8)+12,1)
 check(store.publish_water_snapshot(legacy)==legacy and store.expand_water_snapshot(legacy)==legacy,"ordinary legacy snapshot passes through without migration")
 var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
 check(store.expand_water_snapshot(catalog)==catalog and store.publish_water_snapshot(catalog)==catalog,"legacy catalog remains readable and writable")
 var broken:PackedByteArray=encoded.duplicate();broken.encode_u64(8,1)
 check(store.expand_water_snapshot(broken).is_empty(),"bad component length rejected")
 broken=encoded.duplicate();broken[16]^=1
 check(store.expand_water_snapshot(broken).is_empty(),"missing checkpoint never becomes empty water")
 var base:PackedByteArray=encoded.slice(48);var collision=ClassDB.instantiate("NativeRegionalWater")
 check(collision.restore_snapshot(legacy),"overlap fixture valid")
 broken.resize(48+legacy.size());broken=encoded.slice(0,48);broken.append_array(legacy);broken.encode_u64(8,legacy.size())
 check(store.expand_water_snapshot(broken).is_empty(),"resident and archived ownership overlap rejected")
 check(store.publish_water_snapshot(PackedByteArray([1,2,3])).is_empty(),"invalid source cannot produce checkpoint component")
 store.close();check(store.open_store(folder),"store reopens")
 check(store.expand_water_snapshot(encoded)==original and store.expand_water_snapshot(dry_encoded)==dry,"both component versions survive reopen")
 store.close();print("WATER_STORAGE_SNAPSHOT failures=",failures);quit(1 if failures else 0)

func check_large_contacts(store:RefCounted)->void:
 # Two floor triangles per cell. Build one valid edited region, then let
 # the normal region loader populate the live state before worker capture.
 var cell:=PackedByteArray([2,0,0,0])
 cell.append_array(PackedFloat32Array([0,0,0, 1,0,0, 1,1,0, 0,0,0, 1,1,0, 0,1,0]).to_byte_array())
 for i in 9:cell=cell+cell
 var data:=packet(1234)
 var record:=32+data.decode_u32(8)
 var catalog:=data.slice(32,record)
 var contacts:=data.size()-12
 data=data.slice(0,contacts)+PackedByteArray([1,0,0,0])+cell+PackedByteArray([0,0,0,0,0,0,0,0])
 data.encode_u64(24,data.size()-contacts)
 var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 const COUNT:=1725 # 67,143,900 contact bytes, just over 64 MiB.
 for n in COUNT:
  var p:=Vector3i(n>>8,9,n&255)
  data.encode_u64(record,(p.x<<24)|(p.y<<12)|p.z)
  if not water.restore_region_snapshot(p,data,water.survey_revision_id(),true):
   check(false,"large contact fixture accepts region %d"%n)
   return
 var usage:Dictionary=water.capacity_usage(catalog.size(),catalog.size())
 check(usage.expanded_bytes>0 and usage.expanded_bytes<usage.expanded_limit,"all framed water regions fit the expanded budget")
 var frozen:Variant=water.capture_storage_snapshot(catalog)
 var raw:PackedByteArray=frozen.serialize_snapshot() if frozen is RefCounted else frozen
 check(raw.size()>=32 and raw.decode_u64(24)>64*1024*1024 and water.validate_snapshot(raw),"worker preserves and validates more than 64 MiB of contacts")
 if raw.size()<32:return
 check(raw.decode_u64(16)==COUNT*1234 and raw.decode_u32(12)==COUNT,"every edited region and its water survives capture")
 var packed:PackedByteArray=store.publish_water_snapshot(raw)
 check(packed.slice(0,4).get_string_from_ascii()=="TFWG" and store.expand_water_snapshot(packed)==raw,"large contact checkpoint expands byte exactly")
 frozen=null
 raw.encode_u64(24,-1)
 check(not water.restore_snapshot(raw) and water.statistics().water_ml==COUNT*1234,"invalid contact length cannot replace live water")

func check_loaded_records(original:PackedByteArray)->void:
 var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
 var record:=32+catalog.size()
 var flagged:=original.duplicate()
 flagged[record+27]|=128
 check(water.restore_snapshot(flagged) and water.statistics().water_ml==125000,"historical occupied-cell flag preserves its positive quantity")
 var before:PackedByteArray=water.capture_snapshot(catalog)
 for defect in ["empty flag","inverted interval","invalid density","wrong total"]:
  var data:=original.duplicate()
  match defect:
   "empty flag":data[record+39]=128
   "inverted interval":data.encode_u16(record+16,501)
   "invalid density":data.encode_float(record+6160,NAN)
   "wrong total":data.encode_u64(16,125001)
  check(not water.restore_snapshot(data) and water.capture_snapshot(catalog)==before,"rejected "+defect+" keeps the previously installed volume")
 var dry:=packet(0)
 check(water.restore_snapshot(dry) and water.capture_snapshot(catalog)==dry,"dry region retains its canonical bytes after contact indexing")
