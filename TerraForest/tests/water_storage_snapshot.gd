# SPDX-License-Identifier: 0BSD
extends "res://tests/water_region_store.gd"
func _initialize()->void:
 var folder:=ProjectSettings.globalize_path("user://water_storage_check_"+str(Time.get_ticks_usec()))
 var store=ClassDB.instantiate("NativeWaterRegionStore");check(store.open_store(folder),"isolated store opens")
 var original:PackedByteArray=packet(125000)
 check_loaded_records(original)
 if "--large-contacts" in OS.get_cmdline_user_args():check_large_contacts(store,folder)
 for version in [12,13]:
  var edited:=original.duplicate();edited.encode_u32(4,version)
  var component:PackedByteArray=store.publish_water_snapshot(edited)
  check(not component.is_empty() and store.expand_water_snapshot(component)==edited,"Edited checkpoint preserves version %d bytes before migration"%version)
  var generated:=original.duplicate();generated.encode_u32(4,version)
  generated.encode_u32(32+generated.decode_u32(8)+12,1)
  var packed:PackedByteArray=store.pack_generated_snapshot(generated)
  check(not packed.is_empty() and store.unpack_generated_snapshot(packed)==generated,"Generated checkpoint preserves version %d canonical hash before occupancy migration"%version)
  var prepared:RefCounted=store.prepare_saved_regions(packed)
  var restored:RefCounted=ClassDB.instantiate("NativeRegionalWater")
  check(prepared!=null and prepared.get_bytes().decode_u32(4)==version and restored.restore_prepared(prepared),"regional handoff preserves version %d for migration"%version)
  var capture:Variant=restored.capture_region_checkpoint(generated.slice(32,32+generated.decode_u32(8)))
  check(capture.serialize_snapshot()==generated and store.publish_frozen_regions(capture,packed)==packed,"diagnostic export cannot consume the frozen region checkpoint")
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

func check_large_contacts(store:RefCounted,folder:String)->void:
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
 check(usage.expanded_bytes>0 and usage.expanded_bytes<usage.contiguous_limit,"fixture fits the legacy contiguous API")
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

 raw.clear()
 # Extend the same live simulation past the old contiguous storage ceiling.
 const LARGE:=3600
 for n in range(COUNT,LARGE):
  var p:=Vector3i(n>>8,9,n&255)
  data.encode_u64(record,(p.x<<24)|(p.y<<12)|p.z)
  if not water.restore_region_snapshot(p,data,water.survey_revision_id(),true):
   check(false,"extended fixture accepts region %d"%n)
   return
 usage=water.capacity_usage(catalog.size(),catalog.size())
 check(usage.expanded_bytes>160*1024*1024 and water.capture_snapshot(catalog).is_empty(),"regional fixture exceeds the guarded contiguous API")
 var first:Variant=water.capture_region_checkpoint(catalog)
 check(first is RefCounted and first.is_region_checkpoint(),"copy-on-write freeze admits the larger region set")
 if not first is RefCounted:return
 water.brush(Vector3(0.25,36.25,0.25),0.1,-1000)
 var large:PackedByteArray=store.publish_frozen_regions(first,packed)
 check(not large.is_empty() and large.size()<1024,"large save publishes only a small authenticated reference")
 if large.is_empty():return
 var changed:Variant=water.capture_region_checkpoint(catalog)
 var next:PackedByteArray=store.publish_frozen_regions(changed,large)
 check(not next.is_empty() and next!=large,"a later live edit has a distinct durable identity")
 if next.is_empty():return
 var rows:=FileAccess.get_file_as_bytes(folder.path_join(large.slice(16,48).hex_encode()+".windex"))
 var updated:=FileAccess.get_file_as_bytes(folder.path_join(next.slice(16,48).hex_encode()+".windex"))
 check(rows.size()==12+84*LARGE and rows.slice(12,96)!=updated.slice(12,96) and rows.slice(96)==updated.slice(96),"one edit replaces only its row and reuses all 3599 other pack ranges")
 check(store.publish_frozen_regions(changed,next)==next,"unchanged regional save keeps the exact reference")
 var first_pack:=folder.path_join(updated.slice(20,52).hex_encode()+".wpack")
 var contents:=FileAccess.get_file_as_bytes(first_pack)
 var writer:=FileAccess.open(first_pack,FileAccess.WRITE);writer.store_8(0);writer.close()
 check(store.publish_frozen_regions(changed,next).is_empty(),"unchanged checkpoint cannot skip dependency verification")
 writer=FileAccess.open(first_pack,FileAccess.WRITE);writer.store_buffer(contents);writer.close()
 water=null;first=null;changed=null
 store.close()
 check(store.open_store(folder),"large checkpoint reopens on a new lease")
 for ref:PackedByteArray in [large,next]:
  var prepared:RefCounted=store.prepare_saved_regions(ref)
  var restored:RefCounted=ClassDB.instantiate("NativeRegionalWater")
  check(prepared!=null and restored.restore_prepared(prepared),"every regional product verified before installation")
  var stats:Dictionary=restored.statistics()
  check(stats.regions==LARGE and stats.water_ml==LARGE*1234-(1000 if ref==next else 0),"previous and edited checkpoints retain exact frozen quantities")
  check(store.publish_frozen_regions(restored.capture_region_checkpoint(catalog),ref)==ref,"regional reload and save are byte-stable")
 var damaged:=next.duplicate();damaged[48]^=1
 check(store.prepare_saved_regions(damaged)==null,"canonical digest corruption blocks regional installation")
 var dependency:=folder.path_join(updated.slice(12+(LARGE-1)*84+8,12+(LARGE-1)*84+40).hex_encode()+".wpack")
 var original_pack:=FileAccess.get_file_as_bytes(dependency)
 var out:=FileAccess.open(dependency,FileAccess.WRITE);out.store_8(0);out.close()
 check(store.prepare_saved_regions(next)==null,"corruption in an unchanged pack rejects the entire incoming state")
 out=FileAccess.open(dependency,FileAccess.WRITE);out.store_buffer(original_pack);out.close()
 check(store.prepare_saved_regions(next)!=null,"repairing the dependency permits a clean retry")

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
