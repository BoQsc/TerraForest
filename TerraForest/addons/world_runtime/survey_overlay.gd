# SPDX-License-Identifier: 0BSD
extends Node
# Only bounded orchestration here; native code owns reduction and density work.
var atlas:Node
var terrain:Node
var texture:ImageTexture
var drawing_texture:Texture2D
var raster:RefCounted
var stamp:=""
var epoch:=-1
var terrain_revision:=-1
var offset:=0
var batch_limit:=256
var source_done:=false
var complete:=false
var failed:=false
var pending:=false
var serial:=-1000000
var source_calls:=0
var visibility_calls:=0
var max_source_us:=0
var max_visibility_ms:=0.0
var builds:=0
const Cache=preload("res://addons/world_runtime/survey_patch_cache.gd")
var cache_root:="user://cartography/water"
var cache_namespace:="water-map-v1"
var image_size:=256
var tint:=Color(54/255.0,117/255.0,140/255.0)
var caption:="Water"
var source_hash:HashingContext
var source_signature:=""
var cache_key:=""
var cache_checked:=false
var fast_checked:=false
var fast_cache_hits:=0
var cache_hits:=0
var cache_writes:=0
var io:Thread
var io_stamp:=""
var io_kind:=""
# The native archive owns the byte and request limits. Keep only a small
# ordered window within the current asset and checkpoint during warm-up.
# Interactive refresh retains its single outstanding read.
var _region_reads:Array[int]=[]
var _resident_digest:=PackedByteArray()
var ticket:int:
 get:return 0 if _region_reads.is_empty() else _region_reads.front()

func discard_region_reads(reader:RefCounted)->void:
 for pending_ticket in _region_reads:reader.discard_survey_region_read(pending_ticket)
 _region_reads.clear()

func read_region(reader:RefCounted,source:Dictionary,cursor:int,version:PackedByteArray,asset:String="")->Dictionary:
 if _resident_digest.is_empty():_resident_digest.resize(32)
 var keys:PackedInt32Array=source.keys
 var checksums:PackedByteArray=source.checksums
 var limit:=1
 if _region_reads.is_empty() and atlas.warming:
  # Never queue speculative work in the last two model slots. Always
  # allow the current region to compete, even on smaller archives.
  var state:Dictionary=reader.region_read_stats()
  var unit:int=state.reservation_per_request if asset.is_empty() else state.model_reservation_per_request
  var available:int=state.byte_limit-state.reserved_bytes-2*state.model_reservation_per_request
  if unit>0:limit=clampi(mini(state.request_limit-state.outstanding-2,available/unit),1,4)
 while _region_reads.size()<limit:
  var at:=cursor+_region_reads.size()
  if at*3>=keys.size():break
  var digest:=checksums.slice(at*32,at*32+32)
  # Never read past a live region. Its bounds must come from the scene.
  if digest==_resident_digest:
   if _region_reads.is_empty():return {"ok":true,"survey":null}
   break
  var key:=Vector3i(keys[at*3],keys[at*3+1],keys[at*3+2])
  var id:int=reader.request_survey_region_read(key,digest,version,epoch) if asset.is_empty() else reader.request_model_survey_read(asset,key,digest,version,epoch,source.prototype_bounds)
  if id<=0:break
  _region_reads.append(id)
 if _region_reads.is_empty():return {}
 # An out-of-order completion cannot change rasterization or source hashes.
 var result:Dictionary=reader.take_survey_region_read(ticket)
 if not result.is_empty():_region_reads.pop_front()
 return result

func _ready()->void:
 terrain=atlas.game.terrain;terrain.survey_patch_ready.connect(receive)
 set_process(false)
func current_stamp()->String:return ""
func fast_identity()->String:return ""
func begin_source()->void:pass
func stop_source()->void:pass
func source_step()->Dictionary:return {"available":false}
func restart(value:String)->void:
 if epoch!=terrain.epoch:texture=null;drawing_texture=null
 stop_source();stamp=value;epoch=terrain.epoch;terrain_revision=terrain.density_revision
 raster=ClassDB.instantiate("NativeSurfaceMapRaster");raster.configure(image_size);offset=0;source_done=false;complete=false;failed=false;pending=false;builds+=1
 source_hash=HashingContext.new();source_hash.start(HashingContext.HASH_SHA256);source_signature="";cache_checked=false;fast_checked=false;cache_key=""
 begin_source();atlas.view.queue_redraw()
func _process(_delta:float)->void:
 if io!=null:
  if io.is_alive():return
  var reply:Dictionary=io.wait_to_finish();io=null
  if io_kind=="write":
   if reply.get("persisted",false):cache_writes+=1
  elif reply.get("hit",false) and io_stamp==stamp and current_stamp()==stamp and not terrain.pending_edit:
   publish(reply.pixels);cache_hits+=1
   if io_kind=="fast_read":fast_cache_hits+=1
 if not (atlas.opened or atlas.warming) or not terrain.world_ready or terrain.pending_edit:return
 var next:=current_stamp()
 if next.is_empty():return
 if next!=stamp:restart(next)
 if complete or failed or pending:return
 if not fast_checked:
  if not atlas.updates.identity_checked:return
  fast_checked=true
  var certified:=fast_identity()
  if not certified.is_empty() and not atlas.updates.cache_identity.is_empty() and atlas.updates.cache_revision==terrain_revision:
   cache_key=cache_namespace+"|certified|"+atlas.updates.cache_identity+"|"+certified;cache_checked=true
   io_stamp=stamp;io_kind="fast_read";io=Thread.new()
   if io.start(Cache.read.bind(cache_key,cache_key,cache_root,image_size),Thread.PRIORITY_LOW)!=OK:io=null
   else:return
 if not source_done:
  var began:=Time.get_ticks_usec()
  # Loading may consume more small source steps, still yielding after 1 ms.
  # Interactive map updates retain their smaller work-count ceiling.
  for n in (16 if atlas.warming else 4):
   var result:Dictionary=source_step()
   if not result.get("available",true):return
   if result.get("stale",false) or not result.get("ready",true):stamp="";return
   if not result.get("ok",false):fail_survey();return
   if not raster.offer(result.points,result.get("colors",PackedColorArray())):fail_survey();return
   if not result.points.is_empty():source_hash.update(result.points.to_byte_array())
   if result.has("colors") and not result.colors.is_empty():source_hash.update(result.colors.to_byte_array())
   source_done=result.complete;source_calls+=1;max_source_us=maxi(max_source_us,result.get("worker_us",0))
   if source_done or Time.get_ticks_usec()-began>=1000:break
  if source_done:source_signature=source_hash.finish().hex_encode()
  atlas.status.text=atlas.updates.description()
  return
 if not cache_checked:
  if not atlas.updates.identity_checked:return
  cache_checked=true
  if not atlas.updates.cache_identity.is_empty() and atlas.updates.cache_revision==terrain_revision:
   cache_key=cache_namespace+"|"+atlas.updates.cache_identity+"|"+source_signature
   io_stamp=stamp;io_kind="read";io=Thread.new()
   if io.start(Cache.read.bind(cache_key,cache_key,cache_root,image_size),Thread.PRIORITY_LOW)!=OK:io=null
   else:return
 if offset<raster.count():
  serial-=1
  if terrain.request_water_visibility(raster.batch(offset,batch_limit),serial,atlas.warming):pending=true
  return
 var pixels:PackedByteArray=raster.pixels(tint);publish(pixels)
 if not cache_key.is_empty():
  io_stamp=stamp;io_kind="write";io=Thread.new()
  if io.start(Cache.write.bind(cache_key,cache_key,pixels,cache_root,16 if image_size==512 else 64,image_size),Thread.PRIORITY_LOW)!=OK:io=null
func publish(pixels:PackedByteArray)->void:
 stop_source()
 texture=ImageTexture.create_from_image(Image.create_from_data(image_size,image_size,false,Image.FORMAT_RGBA8,pixels))
 drawing_texture=texture
 complete=true;atlas.view.queue_redraw();atlas.status.text=atlas.updates.description()
func receive(result:Dictionary)->void:
 if not pending or result.get("kind","")!="survey_water_visibility" or result.token!=serial:return
 pending=false
 if result.epoch!=epoch or result.get("revision",-1)!=terrain_revision or current_stamp()!=stamp:stamp="";return
 if not result.get("ok",false) or not raster.accept_prefix(offset,result.visible):fail_survey();return
 offset+=result.visible.size();visibility_calls+=1;max_visibility_ms=maxf(max_visibility_ms,result.generation_ms)
func fail_survey()->void:
 failed=true;stop_source();atlas.status.text=atlas.updates.description()
func description()->String:
 if failed:return caption+" survey unavailable"
 return caption+(" surveyed" if complete else " survey updating…")

func pause()->void:
 if not complete:stop_source();stamp="";pending=false
func _exit_tree()->void:
 stop_source()
 if io!=null:io.wait_to_finish();io=null
