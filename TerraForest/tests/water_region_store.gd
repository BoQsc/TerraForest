# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
func check(ok:bool,label:String)->void:
 print("PASS " if ok else "FAIL ",label)
 if not ok:failures+=1
func packet(amount:int)->PackedByteArray:
 var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
 var b:=PackedByteArray();b.resize(32+catalog.size()+9076+12);b.fill(0)
 b.encode_u32(0,0x31575256);b.encode_u32(4,13);b.encode_u32(8,catalog.size());b.encode_u32(12,1);b.encode_u64(16,amount);b.encode_u64(24,12)
 for i in catalog.size():b[32+i]=catalog[i]
 var at:=32+catalog.size();b.encode_u64(at,(1<<24)|(9<<12)|250);b.encode_u32(at+8,1);b.encode_u32(at+12,9)
 for i in 512:b.encode_u16(at+16+i*12+2,500)
 b.encode_u64(at+20,amount)
 for i in 729:b.encode_float(at+6160+i*4,1.0)
 return b
func _initialize()->void:
 var folder:=ProjectSettings.globalize_path("user://water_store_check_"+str(Time.get_ticks_usec()))
 var store=ClassDB.instantiate("NativeWaterRegionStore");var other=ClassDB.instantiate("NativeWaterRegionStore")
 check(store.open_store(folder),"isolated store opens")
 check(not other.open_store(folder),"second writer rejected")
 var p:=Vector3i(1,9,250);var keys:=PackedInt32Array([1,9,250])
 var original:PackedByteArray=packet(125000);var empty:PackedByteArray=packet(0)
 var first:Dictionary=store.publish_region(p,original);check(first.ok,"validated region flushed and published")
 if not first.ok:quit(1);return
 var old:Dictionary=store.publish_checkpoint(keys,[first.digest]);check(old.ok,"checkpoint published after blob")
 var view=ClassDB.instantiate("NativeWaterRegionStore");var another=ClassDB.instantiate("NativeWaterRegionStore")
 check(not view.open_view(folder+"_missing") and not DirAccess.dir_exists_absolute(folder+"_missing"),"immutable water view never creates absent storage")
 check(view.open_view(folder) and another.open_view(folder),"explicit immutable water readers coexist with the exclusive writer")
 check(view.read_region(old.checkpoint,p).get("packet",PackedByteArray())==original,"immutable reader opens its exact content-addressed checkpoint")
 check(not view.publish_region(p,empty).ok and not view.publish_checkpoint(keys,[first.digest]).ok,"immutable water view refuses publication")
 check(not view.open_store(folder) and not view.open_view(folder),"open view cannot silently become a writer or change its directory")
 var second:Dictionary=store.publish_region(p,empty);check(second.ok,"empty override published")
 var current:Dictionary=store.publish_checkpoint(keys,[second.digest]);check(current.ok,"new checkpoint published")
 check(store.read_region(old.checkpoint,p).get("packet",PackedByteArray())==original,"old checkpoint remains immutable")
 check(store.read_region(current.checkpoint,p).get("packet",PackedByteArray())==empty,"new checkpoint retains empty override")
 check(view.read_region(old.checkpoint,p).get("packet",PackedByteArray())==original and another.read_region(current.checkpoint,p).get("packet",PackedByteArray())==empty,"old and new water generations remain exact during writer publication")
 check(not store.publish_checkpoint(PackedInt32Array([2,9,250]),[first.digest]).ok,"mismatched region cannot enter checkpoint")
 check(not store.publish_checkpoint(PackedInt32Array([1,9,250,1,9,250]),[first.digest,first.digest]).ok,"duplicate entries rejected")
 check(not store.publish_region(p,original.slice(0,20)).ok,"invalid packet rejected")
 store.close();check(other.open_store(folder),"store reopens after lease released")
 check(view.checkpoint_page(old.checkpoint,0,1).ok and view.checkpoint_window(old.checkpoint,p,p,0,1).ok,"read-only water metadata pages/windows use their immutable checkpoint")
 check(other.read_region(old.checkpoint,p).get("packet",PackedByteArray())==original,"reopened old checkpoint restores bytes")
 check(other.read_region(current.checkpoint,p).get("packet",PackedByteArray())==empty,"reopened new checkpoint restores bytes")
 var indexed_before:int=other.index_stats().loads
 for i in 12:check(other.read_region(current.checkpoint,p).get("packet",PackedByteArray())==empty,"repeated indexed read preserves packet")
 check(other.index_stats().loads==indexed_before and other.index_stats().hits>=12,"repeated region reads reuse verified index")
 var page:Dictionary=other.checkpoint_page(current.checkpoint,0,1)
 check(page.ok and page.complete and page.cursor==1 and page.coordinates==keys and page.digests==second.digest,"bounded metadata page exposes exact membership")
 check(other.checkpoint_page(current.checkpoint,1,1).complete and not other.checkpoint_page(current.checkpoint,2,1).ok and not other.checkpoint_page(current.checkpoint,0,257).ok,"metadata cursor and size bounds enforced")
 check(other.index_stats().bytes<=2621484,"only one packed checkpoint index retained")
 window_census(other,original,p)
 source_policy_contract(other,original,p)
 projection_contract(other,original,p,folder)
 var file:=FileAccess.open(folder.path_join(second.digest.hex_encode()+".water"),FileAccess.WRITE);file.store_buffer(PackedByteArray([1,2,3]));file.close()
 check(not other.read_region(current.checkpoint,p).ok,"corrupt blob rejected without regeneration")
 check(not other.publish_region(p,empty).ok,"corrupt existing identity is not silently overwritten")
 check(not other.publish_checkpoint(keys,[second.digest]).ok,"corrupt blob cannot publish a checkpoint")
 check(other.read_region(old.checkpoint,p).get("packet",PackedByteArray())==original,"failed newer data leaves prior checkpoint readable")
 var missing:PackedByteArray=first.digest.duplicate();missing[0]^=1
 check(not other.read_region(missing,p).ok,"missing checkpoint fails closed")
 view.close();another.close();other.close();print("WATER_REGION_STORE failures=",failures);quit(1 if failures else 0)

func window_census(store:RefCounted,original:PackedByteArray,p:Vector3i)->void:
 var cold:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
 var near:=AABB(Vector3(p)*4+Vector3(.1,.1,.1),Vector3(3.8,3.8,3.8))
 check(not cold.inspect_session_window(near).ok,"unprepared source cannot report a water-window byte census")
 var generated:PackedByteArray=store.pack_generated_snapshot(original)
 var exported:Dictionary=store.session_records(generated,16)
 check(not generated.is_empty() and exported.ok and exported.records.size()==2,"window census uses actual generated metadata and one canonical compressed region")
 if not exported.ok:return
 var before:Dictionary=store.index_stats();var close:Dictionary=store.inspect_session_window(near)
 var far:Dictionary=store.inspect_session_window(AABB(Vector3(1000,0,0),Vector3.ONE))
 check(close.ok and close.metadata_records==1 and close.region_records==1 and close.window_records==1,"native spatial census selects the exact existing region and mandatory metadata")
 check(far.ok and far.window_records==0 and far.spatial_lower_bound_bytes==close.metadata_bytes,"nonoverlapping census retains mandatory metadata without inventing regional bytes")
 check(close.spatial_lower_bound_bytes==close.current_required_bytes and far.current_required_bytes==close.current_required_bytes,"census does not change current complete-water admission policy")
 check(not store.inspect_session_window(AABB()).ok and not store.inspect_session_window(AABB(Vector3(INF,0,0),Vector3.ONE)).ok,"empty or nonfinite source windows refuse without mutation")
 check(store.index_stats()==before and store.inspect_session_window(near)==close,"repeated source-window inspection performs no blob I/O or source-state mutation")
 var repeated:Dictionary=store.session_records(generated,16)
 check(repeated.records==exported.records and exported.records.all(func(row:Dictionary)->bool:return row.flags==1),"inspection preserves every original source key/hash/byte count and mandatory flag")
 cold.close()


func projection_packet(amount:int,coordinate:Vector3i)->PackedByteArray:
 var bytes:=packet(amount);bytes.encode_u64(32+bytes.decode_u32(8),(coordinate.x<<24)|(coordinate.y<<12)|coordinate.z);return bytes
func projection_hash(bytes:PackedByteArray)->PackedByteArray:
 var hash:=HashingContext.new();hash.start(HashingContext.HASH_SHA256);hash.update(bytes);return hash.finish()
func projection_row(name:String,bytes:PackedByteArray,flags:int)->Dictionary:
 return {"key":name,"codec":"test.native","version":1,"flags":flags,"bytes":bytes.size(),"digest":projection_hash(bytes)}
func projection_write(cache:RefCounted,row:Dictionary,bytes:PackedByteArray)->bool:
 var started:Dictionary=cache.begin_record(row.digest)
 if not started.get("ok",false):return false
 if started.get("ready",false):return true
 var offset:int=started.offset;var span:int=ClassDB.class_get_integer_constant("NativeSessionWorld","MAX_CHUNK_BYTES")
 while offset<bytes.size():
  var end:int=mini(bytes.size(),offset+span)
  if not cache.append_record(row.digest,offset,bytes.slice(offset,end)):return false
  offset=end
 return cache.finish_record(row.digest)
func projection_cache(store:RefCounted,reference:PackedByteArray,path:String,epoch:int=17)->Dictionary:
 var exported:Dictionary=store.session_records(reference,1024)
 if not exported.get("ok",false) or exported.records.is_empty():return {}
 var rows:Array=[projection_row("world/root",reference,3)];var payloads:Dictionary={rows[0].digest.hex_encode():reference}
 for index in exported.records.size():
  var row:Dictionary=exported.records[index].duplicate(true)
  # The existing native source emits its authenticated index before regions.
  # Only this synthetic cache fixture changes flags; production flags stay exact.
  row.flags=1 if index==0 else 0;rows.append(row)
  payloads[row.digest.hex_encode()]=store.read_session_record(reference,row.digest)
 var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld")
 var manifest:PackedByteArray=cache.encode_manifest(projection_hash("projected native water fixture".to_utf8_buffer()),epoch,0,rows)
 if not cache.open_cache(path,manifest,1024*1024):return {}
 if not projection_write(cache,rows[0],reference) or not projection_write(cache,rows[1],payloads[rows[1].digest.hex_encode()]):cache.close();return {}
 return {"cache":cache,"rows":rows,"payloads":payloads}
func projection_contract(store:RefCounted,original:PackedByteArray,p:Vector3i,folder:String)->void:
 check(store.has_method("prepare_public_snapshot"),"native owner exposes bounded authenticated public-water preparation")
 if not store.has_method("prepare_public_snapshot"):return
 if not ClassDB.class_exists("NativeSessionWorld"):GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
 var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
 var q:=p+Vector3i(20,0,0);var canonical:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(canonical.restore_snapshot(original) and canonical.restore_region_snapshot(q,projection_packet(64000,q),canonical.survey_revision_id(),true),"projection fixture uses two actual native regions and the original canonical owner")
 var full:PackedByteArray=canonical.capture_snapshot(catalog);var reference:PackedByteArray=store.pack_generated_snapshot(full)
 var owned:Dictionary=projection_cache(store,reference,folder+".projection.session-cache")
 check(not owned.is_empty(),"projection cache contains only native metadata/root until real region publication")
 if owned.is_empty():return
 var cache:RefCounted=owned.cache;var view:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
 check(cache.state().critical_ready and not cache.state().complete and view.open_public_view(cache),"public native owner opens verified metadata while water products are genuinely absent")
 var bounds:=AABB(Vector3(p)*4+Vector3(.1,.1,.1),Vector3(3.8,3.8,3.8))
 check(not store.prepare_public_snapshot(reference,bounds).ok,"projection preparation refuses a local writable/offline store")
 var missing:Dictionary=view.prepare_public_snapshot(reference,bounds)
 check(not missing.ok and missing.get("unavailable",false) and not missing.has("prepared"),"missing requested water refuses before exposing prepared state")
 var halo:=AABB(Vector3(p)*4+Vector3(4.05,.1,.1),Vector3(.1,.1,.1))
 check(not view.prepare_public_snapshot(reference,halo).ok,"the native four-metre mesh/contact halo cannot skip an absent neighbouring owner")
 check(not view.prepare_public_snapshot(reference,AABB()).ok and not view.prepare_public_snapshot(reference,AABB(Vector3(INF,0,0),Vector3.ONE)).ok and not view.prepare_public_snapshot(reference,AABB(Vector3.ZERO,Vector3(-1,1,1))).ok,"empty/nonfinite/negative projection bounds refuse")
 var dry:Dictionary=view.prepare_public_snapshot(reference,AABB(Vector3(1500,100,1500),Vector3.ONE))
 check(dry.ok and dry.has("prepared"),"authenticated nonindexed dry window needs no fabricated water products")
 if not dry.ok:view.close();cache.close();return
 var water:RefCounted=ClassDB.instantiate("NativeRegionalWater");var identity:PackedByteArray=cache.state().identity
 var before:Dictionary=water.statistics()
 check(not water.restore_prepared(dry.prepared,projection_hash("another manifest".to_utf8_buffer())) and water.statistics()==before,"wrong manifest refuses before state mutation or prepared ownership consumption")
 check(water.restore_prepared(dry.prepared,identity) and water.is_public_projection(),"correct manifest installs the single-owner native projected state")
 check(not water.restore_prepared(dry.prepared,identity),"a consumed opaque projection cannot be installed twice")
 check(is_nan(water.depth_at(Vector3(p)*4+Vector3(.1,.1,.1))) and water.has_deferred_overlap(bounds),"missing indexed projected water is explicitly unknown rather than dry")
 check(water.depth_at(Vector3(1500,100,1500))==0.0,"authenticated absent space remains dry without unknown-data substitution")
 check(water.overlaps_occupied(bounds),"unknown projected occupancy conservatively refuses placement")
 check(water.placement_mask([Transform3D(Basis.IDENTITY,Vector3(p)*4+Vector3(.1,.1,.1))])[0]==1,"vegetation never treats unresolved projected water as dry ground")
 check(water.capture_snapshot(catalog).is_empty() and water.capture_storage_snapshot(catalog) is PackedByteArray and water.capture_storage_snapshot(catalog).is_empty(),"projected state cannot be captured as a complete authoritative save")
 var near_row:Dictionary=owned.rows[2]
 check(projection_write(cache,near_row,owned.payloads[near_row.digest.hex_encode()]),"real cache owner verifies and atomically publishes the near compressed product")
 var near:Dictionary=view.prepare_public_snapshot(reference,bounds)
 check(near.ok and near.has("prepared"),"requested near closure prepares after exact product publication")
 if not near.ok:view.close();cache.close();return
 check(not water.restore_prepared(near.prepared) and water.restore_prepared(near.prepared,identity),"projected installation requires the explicit expected public manifest")
 check(not water.capture_local_snapshot(bounds).is_empty() and water.capture_local_snapshot(bounds)==canonical.capture_local_snapshot(bounds) and not is_nan(water.depth_at(Vector3(p)*4+Vector3(.1,.1,.1))),"selected projected region retains exact original bytes and known depth")
 check(is_nan(water.depth_at(Vector3(q)*4+Vector3(.1,.1,.1))),"unrequested indexed far region stays unknown after near publication")
 var both:=AABB(Vector3(p)*4,Vector3(q-p)*4+Vector3(4,4,4))
 before=water.statistics()
 check(not view.prepare_public_snapshot(reference,both).ok and water.statistics()==before,"incomplete larger closure never partially replaces an existing projected view")
 var far_row:Dictionary=owned.rows[3]
 check(projection_write(cache,far_row,owned.payloads[far_row.digest.hex_encode()]),"far compressed product enters only through original native cache/hash publication")
 var complete:Dictionary=view.prepare_public_snapshot(reference,both)
 check(complete.ok and water.restore_prepared(complete.prepared,identity) and not water.capture_local_snapshot(AABB(Vector3(q)*4,Vector3(4,4,4))).is_empty() and water.capture_local_snapshot(AABB(Vector3(q)*4,Vector3(4,4,4)))==canonical.capture_local_snapshot(AABB(Vector3(q)*4,Vector3(4,4,4))),"larger authenticated closure installs exact far region after availability")
 check(water.capture_snapshot(catalog).is_empty(),"even fully populated projected state remains a read-only session view")
 check(water.restore_snapshot(full) and not water.is_public_projection() and water.capture_snapshot(catalog)==full,"canonical restore clears projection ownership and preserves exact original full save bytes")
 var bad:=reference.duplicate();bad[16]^=1
 check(not view.prepare_public_snapshot(bad,bounds).ok,"unknown/corrupt generated-index identity cannot prepare a projection")
 var file:=FileAccess.open((folder+".projection.session-cache").path_join(near_row.digest.hex_encode()),FileAccess.WRITE)
 if file!=null:file.store_buffer(PackedByteArray([1,2,3]));file.close()
 check(file!=null and not view.prepare_public_snapshot(reference,bounds).ok,"corrupt owned cache product is refused without procedural replacement")
 view.close();cache.close()
 projection_batches(store,reference,p,q,canonical,folder)
 projection_byte_budget(store,reference,folder)
 projection_halo_contract(store,original,p,folder)
 projection_window_contract(store,reference,p,q,folder)
 # A valid over-budget closure must refuse before fetching its absent products.
 var large:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 var limit:int=ClassDB.class_get_integer_constant("NativeWaterRegionStore","PUBLIC_REGION_BATCH")
 var template:PackedByteArray=packet(1000);var made:=true
 for index in limit+1:
  var coordinate:=Vector3i(index+1,9,250);var bytes:=template.duplicate()
  bytes.encode_u64(32+bytes.decode_u32(8),(coordinate.x<<24)|(coordinate.y<<12)|coordinate.z)
  made=large.restore_region_snapshot(coordinate,bytes,large.survey_revision_id(),true) and made
 check(made,"over-budget fixture is authored by actual bounded native region restores")
 var many:PackedByteArray=store.pack_generated_snapshot(large.capture_snapshot(catalog))
 var capped:Dictionary=projection_cache(store,many,folder+".projection_cap.session-cache")
 check(not capped.is_empty(),"over-budget public fixture publishes metadata only within original cache/storage budgets")
 if capped.is_empty():return
 var limited:RefCounted=ClassDB.instantiate("NativeWaterRegionStore");check(limited.open_public_view(capped.cache),"bounded-closure test has an actual native public cache owner")
 var refused:Dictionary=limited.prepare_public_snapshot(many,AABB(Vector3.ZERO,Vector3(2000,256,2000)))
 check(not refused.ok and refused.get("limit",false) and not refused.has("prepared"),"more than the reflected native region-job ceiling refuses before region reads/publication")
 if limited.has_method("prepare_public_root"):
  var root:Dictionary=limited.prepare_public_root(many);var planner:RefCounted=ClassDB.instantiate("NativeRegionalWater")
  check(root.ok and planner.restore_prepared(root.prepared,capped.cache.state().identity),"metadata-only root retains a valid over-budget unresolved world without admitting a complete view")
  var request:RefCounted=planner.plan_public_regions(AABB(Vector3.ZERO,Vector3(2000,256,2000)))
  check(request!=null and request.get_region_count()==limit and planner.has_deferred_overlap(AABB(Vector3.ZERO,Vector3(2000,256,2000))),"native demand planning caps one job while retaining the remaining unresolved owners")
 limited.close();capped.cache.close()

func projection_poll(io:RefCounted)->Dictionary:
 var deadline:=Time.get_ticks_msec()+5000;var reply:Dictionary=io.poll()
 while reply.is_empty() and Time.get_ticks_msec()<deadline:
  OS.delay_msec(1);reply=io.poll()
 return reply
func projection_batches(store:RefCounted,reference:PackedByteArray,p:Vector3i,q:Vector3i,canonical:RefCounted,folder:String)->void:
 check(store.has_method("prepare_public_root"),"native completion owner exposes explicit unresolved-root and sealed batch preparation")
 if not store.has_method("prepare_public_root"):return
 var owned:Dictionary=projection_cache(store,reference,folder+".projection_batch.session-cache")
 check(not owned.is_empty(),"completion fixture starts with an actual metadata-only public cache")
 if owned.is_empty():return
 var cache:RefCounted=owned.cache;var view:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
 check(view.open_public_view(cache),"completion reader owns the actual verified cache")
 var root:Dictionary=view.prepare_public_root(reference);var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 var identity:PackedByteArray=cache.state().identity
 check(root.ok and root.prepared.get_public_reader()==view and water.restore_prepared(root.prepared,identity),"opaque public root pins the same read-only I/O owner and exact manifest")
 var near:=AABB(Vector3(p)*4+Vector3(.1,.1,.1),Vector3(3.8,3.8,3.8));var far:=AABB(Vector3(q)*4+Vector3(.1,.1,.1),Vector3(3.8,3.8,3.8))
 check(water.has_deferred_overlap(near) and is_nan(water.depth_at(Vector3(p)*4+Vector3(.1,.1,.1))),"unresolved root is not collision/water readiness even with no mesh work queued")
 var request:RefCounted=water.plan_public_regions(near)
 check(request!=null and request.is_class("NativeWaterRegionRequest") and request.get_region_count()==1,"native owner plans exactly the unresolved near identity into a sealed request")
 check(water.plan_public_regions(AABB())==null and ClassDB.instantiate("NativeRegionalWater").plan_public_regions(near)==null,"invalid bounds or a canonical owner cannot produce a public completion request")
 var before:Dictionary=water.statistics()
 check(view.prepare_public_regions(request)==null and water.statistics()==before,"absent products refuse private batch preparation without touching live water")
 var near_row:Dictionary=owned.rows[2]
 check(projection_write(cache,near_row,owned.payloads[near_row.digest.hex_encode()]),"completion fixture publishes the actual near native product")
 var batch:RefCounted=view.prepare_public_regions(request)
 check(batch!=null and batch.is_class("NativeWaterRegionBatch") and batch.get_region_count()==1,"native reader decodes exact compressed/raw hashes into a sealed private batch")
 if batch==null:view.close();cache.close();return
 var other:RefCounted=ClassDB.instantiate("NativeRegionalWater");var empty:Dictionary=other.statistics()
 check(not other.install_public_regions(batch) and other.statistics()==empty,"nonprojected target rejects a batch before ownership consumption or mutation")
 check(water.install_public_regions(batch) and not water.capture_local_snapshot(near).is_empty() and water.capture_local_snapshot(near)==canonical.capture_local_snapshot(near),"atomic install moves exact nonempty near state into the original live projected owner")
 before=water.statistics()
 check(not water.install_public_regions(batch) and water.statistics()==before,"replayed batch is idempotently refused without changing live state")
 check(water.plan_public_regions(near)==null and water.has_deferred_overlap(far),"planning omits resident data and retains unresolved far ownership")
 check(water.statistics().dirty_meshes>0,"installed data enters the existing native contact/mesh publication pipeline")
 request=water.plan_public_regions(far)
 var small:RefCounted=ClassDB.instantiate("NativeWaterRegionIO")
 check(small.configure(view,1,8*1024*1024) and small.request_public_regions(request,0)==0,"existing I/O byte ceiling refuses a public batch reservation larger than its configured limit")
 small.close()
 var io:RefCounted=ClassDB.instantiate("NativeWaterRegionIO")
 var budget:int=ClassDB.class_get_integer_constant("NativeWaterRegionStore","PUBLIC_REGION_BYTES")
 check(io.configure(view,1,budget) and io.request_public_regions(request,0)>0,"existing bounded native worker accepts a sealed request without live water or scene pointers")
 var reply:Dictionary=projection_poll(io)
 check(not reply.is_empty() and reply.get("public_job",false) and not reply.ok and io.stats().outstanding==0 and water.has_deferred_overlap(far),"missing worker data returns unavailable and releases original request/byte credit")
 var far_row:Dictionary=owned.rows[3]
 check(projection_write(cache,far_row,owned.payloads[far_row.digest.hex_encode()]),"far bytes become available through the original cache owner")
 check(io.request_public_regions(request,0)>0 and io.request_public_regions(request,0)==0,"worker admission retains its configured one-job ceiling until completion is polled")
 reply=projection_poll(io)
 check(reply.get("ok",false) and reply.get("batch")!=null and io.stats().reserved_bytes==0 and io.stats().high_bytes<=budget,"real worker produces a bounded sealed completion and releases credit after polling")
 if not reply.get("ok",false):io.close();view.close();cache.close();return
 var stale:RefCounted=reply.batch;var revision:int=water.survey_revision_id()
 check(water.remove_bounds(near)>0 and water.survey_revision_id()!=revision,"a real resident water edit advances the owner while its far completion is in flight")
 var edited:PackedByteArray=water.capture_local_snapshot(near);before=water.statistics()
 check(not water.install_public_regions(stale) and water.statistics()==before and water.capture_local_snapshot(near)==edited,"stale completion cannot discard a newer resident edit or partially install far data")
 request=water.plan_public_regions(far);batch=view.prepare_public_regions(request)
 check(batch!=null and water.install_public_regions(batch) and water.capture_local_snapshot(near)==edited and not water.capture_local_snapshot(far).is_empty() and water.capture_local_snapshot(far)==canonical.capture_local_snapshot(far),"fresh completion installs only unresolved far data while preserving exact newer resident bytes")
 # A second valid cache has identical products but a different authority epoch.
 var alternate:Dictionary=projection_cache(store,reference,folder+".projection_other.session-cache",18)
 var foreign:RefCounted=ClassDB.instantiate("NativeWaterRegionStore");check(not alternate.is_empty() and foreign.open_public_view(alternate.cache),"different-manifest fixture shares actual immutable products without sharing authority identity")
 var foreign_root:Dictionary=foreign.prepare_public_root(reference);var foreign_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(foreign_root.ok and foreign_water.restore_prepared(foreign_root.prepared,alternate.cache.state().identity),"foreign projected owner is independently bound to its own manifest")
 var foreign_request:RefCounted=foreign_water.plan_public_regions(near)
 check(view.prepare_public_regions(foreign_request)==null,"a sealed request from another manifest cannot read through this public owner")
 var local_root:Dictionary=view.prepare_public_root(reference);var local_water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(local_root.ok and local_water.restore_prepared(local_root.prepared,identity),"independent local projected owner prepares an unconsumed cross-manifest result")
 var unconsumed:RefCounted=view.prepare_public_regions(local_water.plan_public_regions(near))
 before=water.statistics();var foreign_before:Dictionary=foreign_water.statistics()
 check(unconsumed!=null and not foreign_water.install_public_regions(unconsumed) and foreign_water.statistics()==foreign_before and water.statistics()==before and local_water.install_public_regions(unconsumed),"cross-manifest refusal leaves both owners unchanged and does not consume the valid local result")
 # Cancel an actual pending/completed native job under the original epoch rules.
 check(io.request_public_regions(request,0)>0 and io.cancel_epoch(1) and io.request_public_regions(request,0)==0,"native completion cancellation rejects old lifecycle epochs")
 io.close()
 check(io.poll().is_empty() and io.stats().outstanding==0 and io.stats().reserved_bytes==0,"close drains the worker and retires all cancelled results before reader/cache release")
 var metadata:Dictionary=owned.rows[1];var metadata_path:String=(folder+".projection_batch.session-cache").path_join(metadata.digest.hex_encode())
 var metadata_bytes:PackedByteArray=FileAccess.get_file_as_bytes(metadata_path);var metadata_file:=FileAccess.open(metadata_path,FileAccess.WRITE)
 if metadata_file!=null:metadata_file.store_buffer(PackedByteArray([1,2,3]));metadata_file.close()
 check(metadata_file!=null and metadata_bytes.size()>12,"pinned-index proof changes only its actual owned cache metadata after native authentication")
 var pinned:RefCounted=view.prepare_public_regions(local_water.plan_public_regions(far))
 check(pinned!=null and local_water.install_public_regions(pinned) and not local_water.capture_local_snapshot(far).is_empty() and local_water.capture_local_snapshot(far)==canonical.capture_local_snapshot(far),"pinned native index completes exact nonempty far data without rereading the whole metadata file")
 var reopened:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
 check(reopened.open_public_view(cache) and not reopened.prepare_public_root(reference).ok,"a fresh reader still authenticates and refuses corrupt metadata instead of inheriting another reader's trust")
 reopened.close();metadata_file=FileAccess.open(metadata_path,FileAccess.WRITE)
 if metadata_file!=null:metadata_file.store_buffer(metadata_bytes);metadata_file.close()
 check(metadata_file!=null and FileAccess.get_file_as_bytes(metadata_path)==metadata_bytes,"owned metadata bytes are restored exactly before ordinary reader/cache shutdown")
 foreign.close();alternate.cache.close();view.close();cache.close()

func projection_byte_budget(store:RefCounted,reference:PackedByteArray,folder:String)->void:
 # Large declared products need a bounded plan before their bodies arrive.
 var exported:Dictionary=store.session_records(reference,1024)
 check(exported.ok and exported.records.size()==3,"byte-planning control reuses actual two-region generated metadata")
 if not exported.ok or exported.records.size()!=3:return
 var index:PackedByteArray=store.read_session_record(reference,exported.records[0].digest)
 index.encode_u32(12+48,8*1024*1024);index.encode_u32(12+84+48,8*1024*1024)
 var changed:=reference.duplicate();var digest:PackedByteArray=projection_hash(index)
 for i in 32:changed[16+i]=digest[i]
 var root_row:Dictionary=projection_row("world/root",changed,3);var index_row:Dictionary=projection_row("water/generated_index",index,1)
 var cache:RefCounted=ClassDB.instantiate("NativeSessionWorld");var identity:PackedByteArray=projection_hash("byte-aware native planning".to_utf8_buffer())
 var manifest:PackedByteArray=cache.encode_manifest(identity,19,0,[root_row,index_row])
 check(cache.open_cache(folder+".projection_bytes.session-cache",manifest,1024*1024) and projection_write(cache,root_row,changed) and projection_write(cache,index_row,index),"large-declared products use bounded verified metadata without allocating absent bodies")
 var reader:RefCounted=ClassDB.instantiate("NativeWaterRegionStore");check(reader.open_public_view(cache),"byte-aware planning has its own authenticated public reader")
 var prepared:Dictionary=reader.prepare_public_root(changed);var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(prepared.ok and water.restore_prepared(prepared.prepared,cache.state().identity),"large valid declared lengths prepare only an unresolved native root")
 if prepared.ok:
  var request:RefCounted=water.plan_public_regions(AABB(Vector3.ZERO,Vector3(2000,256,2000)))
  check(request!=null and request.get_region_count()==1,"native demand includes base metadata and splits two8MiB owners before the16MiB worker reservation")
  var before:Dictionary=water.statistics()
  check(request!=null and reader.prepare_public_regions(request)==null and water.statistics()==before,"absent large products remain unavailable without mutation or procedural replacement")
 reader.close();cache.close()

func projection_surface_probe(water:RefCounted,wanted:Vector3i)->Dictionary:
 var observed:={"seen":false,"ok":true}
 for step in 64:
  var part:Dictionary=water.next_mesh_batch()
  if part.has("failure"):observed.ok=false;break
  if part.has("coordinate") and part.coordinate==wanted and int(part.get("vertices",0))>0:observed.seen=true
  if part.get("complete",false) and not water.commit_mesh_batch(part.batch):observed.ok=false;break
  if part.is_empty():break
 return observed

func projection_halo_contract(store:RefCounted,original:PackedByteArray,p:Vector3i,folder:String)->void:
 var q:=p+Vector3i(1,0,0);var catalog:PackedByteArray=ClassDB.instantiate("NativeLakeCatalog").encode([])
 var canonical:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(canonical.restore_snapshot(original) and canonical.restore_region_snapshot(q,projection_packet(64000,q),canonical.survey_revision_id(),true),"partial mesh fixture uses two actual adjacent native water regions")
 var reference:PackedByteArray=store.pack_generated_snapshot(canonical.capture_snapshot(catalog))
 var owned:Dictionary=projection_cache(store,reference,folder+".projection_halo.session-cache")
 check(not owned.is_empty(),"partial mesh fixture starts with actual authenticated metadata and absent bodies")
 if owned.is_empty():return
 var cache:RefCounted=owned.cache;var reader:RefCounted=ClassDB.instantiate("NativeWaterRegionStore")
 check(reader.open_public_view(cache),"partial mesh reader is bound to the original public cache manifest")
 var root:Dictionary=reader.prepare_public_root(reference);var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(root.ok and water.restore_prepared(root.prepared,cache.state().identity),"partial mesh control installs an unresolved native root")
 if not root.ok:reader.close();cache.close();return
 # The selected demand lies west of p; its four-metre halo excludes q. This
 # intentionally leaves p's own reconstruction halo incomplete for the proof.
 var request:RefCounted=water.plan_public_regions(AABB(Vector3(p)*4+Vector3(-3.9,.1,.1),Vector3(.1,.1,.1)))
 check(request!=null and request.get_region_count()==1 and projection_write(cache,owned.rows[2],owned.payloads[owned.rows[2].digest.hex_encode()]),"only the exact near body arrives while its adjacent indexed neighbour is genuinely unavailable")
 var batch:RefCounted=reader.prepare_public_regions(request)
 check(batch!=null and water.install_public_regions(batch),"sealed near completion moves real quantities without inventing the missing neighbour")
 if batch==null:reader.close();cache.close();return
 var pending:Dictionary=projection_surface_probe(water,p)
 check(pending.ok and not pending.seen and water.statistics().dirty_meshes>0,"native mesh publication retains an unavailable indexed halo instead of rendering a false dry boundary")
 check(projection_write(cache,owned.rows[3],owned.payloads[owned.rows[3].digest.hex_encode()]),"the actual adjacent region arrives through original native cache/hash publication")
 request=water.plan_public_regions(AABB(Vector3(q)*4+Vector3(.1,.1,.1),Vector3(.1,.1,.1)))
 batch=reader.prepare_public_regions(request)
 check(batch!=null and water.install_public_regions(batch),"fresh neighbouring completion is installable after blocked publication releases its batch")
 var complete:Dictionary=projection_surface_probe(water,p)
 var near:=AABB(Vector3(p)*4,Vector3(4,4,4))
 check(complete.ok and complete.seen and not water.capture_local_snapshot(near).is_empty() and water.capture_local_snapshot(near)==canonical.capture_local_snapshot(near),"authentic neighbour arrival publishes target geometry and preserves exact nonempty native quantities")
 reader.close();cache.close()
 var single:PackedByteArray=store.pack_generated_snapshot(original)
 var dry:Dictionary=projection_cache(store,single,folder+".projection_known_dry.session-cache")
 check(not dry.is_empty(),"known-dry control has a separately authenticated one-region index")
 if dry.is_empty():return
 reader=ClassDB.instantiate("NativeWaterRegionStore");water=ClassDB.instantiate("NativeRegionalWater")
 check(reader.open_public_view(dry.cache),"known-dry reader owns only its independent manifest")
 root=reader.prepare_public_root(single)
 var prepared:bool=root.ok and water.restore_prepared(root.prepared,dry.cache.state().identity) and projection_write(dry.cache,dry.rows[2],dry.payloads[dry.rows[2].digest.hex_encode()])
 if prepared:
  request=water.plan_public_regions(near);batch=reader.prepare_public_regions(request);prepared=batch!=null and water.install_public_regions(batch)
 var known:Dictionary=projection_surface_probe(water,p) if prepared else {"ok":false,"seen":false}
 check(prepared and known.ok and known.seen,"certified absent neighbour remains known dry and never blocks ordinary valid surface publication")
 reader.close();dry.cache.close()

func projection_window_contract(store:RefCounted,reference:PackedByteArray,p:Vector3i,q:Vector3i,folder:String)->void:
 var water:RefCounted=ClassDB.instantiate("NativeRegionalWater")
 check(water.has_method("is_public_region_ready"),"native owner exposes bounded spatial data/contact/publication readiness for its public projection")
 if not water.has_method("is_public_region_ready"):return
 var near:=AABB(Vector3(p)*4+Vector3(.1,.1,.1),Vector3(3.8,3.8,3.8));var far:=AABB(Vector3(q)*4,Vector3(4,4,4))
 check(not water.is_public_region_ready(near),"a canonical or unbound owner cannot certify public projection readiness")
 var owned:Dictionary=projection_cache(store,reference,folder+".projection_window.session-cache")
 check(not owned.is_empty(),"spatial readiness starts with actual metadata-only public cache")
 if owned.is_empty():return
 var reader:RefCounted=ClassDB.instantiate("NativeWaterRegionStore");check(reader.open_public_view(owned.cache),"spatial readiness reader binds its exact verified manifest")
 var root:Dictionary=reader.prepare_public_root(reference)
 check(root.ok and water.restore_prepared(root.prepared,owned.cache.state().identity),"spatial readiness installs a genuine unresolved native root")
 if not root.ok:reader.close();owned.cache.close();return
 check(not water.is_public_region_ready(near) and not water.is_public_region_ready(far),"metadata and empty mesh queues never certify unavailable indexed local data")
 check(not water.is_public_region_ready(AABB(Vector3(near.position.x,1,near.position.z),Vector3(near.size.x,.1,near.size.z))),"thin lower query bounds still require authenticated data throughout their native water column")
 check(not water.is_public_region_ready(AABB()) and not water.is_public_region_ready(AABB(Vector3(INF,0,0),Vector3.ONE)),"invalid or nonfinite readiness bounds remain unavailable")
 var dry:=AABB(Vector3(500,30,500),Vector3.ONE)
 check(water.is_public_region_ready(dry) and water.has_deferred_overlap(near),"certified dry local view remains ready while distant indexed owners are deferred")
 var request:RefCounted=water.plan_public_regions(near)
 check(projection_write(owned.cache,owned.rows[2],owned.payloads[owned.rows[2].digest.hex_encode()]),"spatial readiness publishes only the actual near native product")
 var batch:RefCounted=reader.prepare_public_regions(request)
 check(batch!=null and water.install_public_regions(batch) and not water.is_public_region_ready(near),"resident bytes stay unready until original contact/surface publication completes")
 if batch==null:reader.close();owned.cache.close();return
 var published:Dictionary=projection_surface_probe(water,p)
 check(published.ok and published.seen and water.is_public_region_ready(near) and not water.is_public_region_ready(far),"atomic local surface publication certifies only its actual completed native view")
 check(water.plan_public_regions(far)!=null and water.is_public_region_ready(near) and water.has_deferred_overlap(far),"planning distant unavailable work never invalidates an already completed local view")
 var aligned:=AABB(Vector3(p)*4,Vector3((q.x-p.x-1)*4,4,4))
 check(water.plan_public_regions(aligned)==null and water.is_public_region_ready(aligned),"exact aligned halo endpoint does not wait for an unavailable owner merely touching its exclusive outer edge")
 var before:int=water.statistics().water_ml
 check(water.brush(Vector3(p)*4+Vector3(.25,.25,.25),.1,-1000)==1000 and not water.is_public_region_ready(near),"a newer resident edit revokes local readiness before its geometry/occupancy is republished")
 published=projection_surface_probe(water,p)
 check(published.ok and water.is_public_region_ready(near) and water.statistics().water_ml==before-1000 and not water.is_public_region_ready(far),"authentic edited publication restores local readiness without hydrating unrelated distant owners")
 reader.close();owned.cache.close()

func source_policy_contract(store:RefCounted,original:PackedByteArray,p:Vector3i)->void:
 var count:=0
 for method:Dictionary in ClassDB.class_get_method_list("NativeWaterRegionStore",true):
  if method.name=="session_records":count=method.args.size()
 check(count==3,"native export discovers an opt-in generated-body policy while retaining the existing default call")
 if count!=3:return
 var reference:PackedByteArray=store.pack_generated_snapshot(original)
 var standard:Dictionary=store.session_records(reference,16)
 var streamed:Dictionary=store.session_records(reference,16,false)
 check(standard.ok and streamed.ok and streamed.records.size()==2 and streamed.records[0].flags==1 and streamed.records[1].flags==0,"explicit generated streaming keeps authenticated index required and only its body optional")
 if not streamed.ok:return
 var normalized:Array=streamed.records.duplicate(true)
 for row:Dictionary in normalized:row.flags=1
 check(normalized==standard.records,"optional generated policy preserves every original key codec version hash length and ordering")
 var window:Dictionary=store.inspect_session_window(AABB(Vector3(p)*4,Vector3(4,4,4)))
 check(window.ok and window.current_required_bytes==window.metadata_bytes and window.window_records==1 and window.spatial_lower_bound_bytes>window.current_required_bytes,"native source census measures declared critical bytes without pretending local data readiness")
 var body:PackedByteArray=store.read_session_record(reference,streamed.records[1].digest)
 check(body.size()==streamed.records[1].bytes and projection_hash(body)==streamed.records[1].digest,"optional generated bodies remain exact readable immutable native products")
 var edited:PackedByteArray=store.publish_water_snapshot(original)
 var fallback:Dictionary=store.session_records(edited,16,false)
 check(edited.slice(0,4).get_string_from_ascii()=="TFWS" and fallback.ok and fallback.records.all(func(row:Dictionary)->bool:return row.flags==1) and store.expand_water_snapshot(edited)==original,"non-streamed edited format preserves full mandatory products and exact legacy bytes under the opt-in policy")
 check(store.session_records(reference,16).records==standard.records,"original two-argument enumeration restores unchanged complete-water defaults")
