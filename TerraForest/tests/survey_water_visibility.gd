# SPDX-License-Identifier: 0BSD
extends SceneTree
const Codec=preload("res://addons/volumetric_terrain/mesh_codec.gd")
class Atlas extends Node:
 var warming:=true
class Archive extends RefCounted:
 var requested:Array[int]=[]
 var discarded:Array[int]=[]
 var finished:Dictionary={}
 var free:=16
 func region_read_stats()->Dictionary:
  return {"reservation_per_request":2,"model_reservation_per_request":5,"byte_limit":64,"reserved_bytes":0,"request_limit":16,"outstanding":16-free}
 func request_survey_region_read(key:Vector3i,_digest,_checkpoint,_epoch)->int:
  if free==0:return 0
  free-=1;requested.append(key.x);return key.x+1
 func take_survey_region_read(id:int)->Dictionary:
  if not finished.has(id):return {}
  free+=1
  return {"ok":true,"survey":id}
 func discard_survey_region_read(id:int)->void:discarded.append(id);free+=1
func check_window()->int:
 var errors:=0
 var overlay=preload("res://addons/world_runtime/survey_overlay.gd").new()
 overlay.atlas=Atlas.new()
 var reader:=Archive.new();var digest:=PackedByteArray();digest.resize(32);digest.fill(1)
 var source:={"keys":PackedInt32Array(),"checksums":PackedByteArray()}
 for i in 7:
  source.keys.append_array(PackedInt32Array([i,0,0]))
  if i==5:digest.fill(0)
  source.checksums.append_array(digest)
 if not overlay.read_region(reader,source,0,digest).is_empty() or reader.requested!=[0,1,2,3]:errors+=1
 reader.finished[2]=true
 if not overlay.read_region(reader,source,0,digest).is_empty():errors+=1
 reader.finished[1]=true
 for i in 2:
  if overlay.read_region(reader,source,i,digest).get("survey")!=i+1:errors+=1
 overlay.discard_region_reads(reader)
 if reader.discarded!=[3,4] or overlay.ticket!=0:errors+=1
 reader.requested.clear()
 overlay.read_region(reader,source,4,digest)
 if reader.requested!=[4]:errors+=1
 overlay.discard_region_reads(reader)
 if overlay.read_region(reader,source,5,digest)!={"ok":true,"survey":null}:errors+=1
 reader.free=0
 if not overlay.read_region(reader,source,0,digest).is_empty() or overlay.ticket!=0:errors+=1
 reader.free=3;reader.requested.clear();reader.finished.clear()
 overlay.read_region(reader,source,0,digest)
 if reader.requested!=[0]:errors+=1
 overlay.discard_region_reads(reader)
 overlay.atlas.warming=false;reader.free=16;reader.requested.clear()
 overlay.read_region(reader,source,0,digest)
 if reader.requested!=[0]:errors+=1
 overlay.discard_region_reads(reader);overlay.atlas.free();overlay.free()
 return errors
func _initialize()->void:
 var core=ClassDB.instantiate("TerrainCore");core.execute(Codec.command(6,[42,13]))
 var p:=Vector3(1019.25,0,1019.25)
 var h:float=core.execute(Codec.point_command(p)).decode_float(12)
 var above:=Vector3(p.x,h+3,p.z);var cave:=Vector3(p.x,h-12,p.z)
 core.execute(Codec.brush(cave,cave,3,1,false,3))
 var points:=PackedVector3Array([above,cave,Vector3(p.x,h-2,p.z)])
 var result:Dictionary=core.survey_water_visibility(points)
 var failures:=check_window()
 var backend=preload("res://addons/volumetric_terrain/terrain_backend.gd").new()
 backend.native=core
 var dense:=PackedVector3Array()
 var expected:=PackedByteArray()
 for n in 80:dense.append_array(points);expected.append_array(result.visible)
 var interactive:Dictionary=backend._survey_visibility(dense,false)
 if interactive.visible.size()!=16:failures+=1
 var actual:=PackedByteArray()
 while actual.size()<dense.size():
  var part:Dictionary=backend._survey_visibility(dense.slice(actual.size()),true)
  if not part.get("ok",false) or part.visible.is_empty() or part.revision!=result.revision:failures+=1;break
  actual.append_array(part.visible)
 if actual!=expected:failures+=1
 if not result.get("ok",false) or result.visible!=PackedByteArray([1,0,0]):failures+=1
 # Open the ceiling: the same underground point must now be visible from above.
 for y in range(floori(cave.y),ceili(above.y)+1,2):
  var center:=Vector3(p.x,y,p.z);core.execute(Codec.brush(center,center,4,1,false,3))
 var opened:Dictionary=core.survey_water_visibility(points)
 if not opened.get("ok",false) or opened.visible!=PackedByteArray([1,1,1]):failures+=1
 var copy=ClassDB.instantiate("TerrainCore");var saved:PackedByteArray=core.execute(Codec.command(4));var load:=Codec.command(5);load.append_array(saved.slice(12));copy.execute(load)
 if copy.survey_water_visibility(points).visible!=opened.visible:failures+=1
 var excessive:=PackedVector3Array();excessive.resize(257)
 for invalid:PackedVector3Array in [PackedVector3Array(),excessive,PackedVector3Array([Vector3(NAN,2,2)]),PackedVector3Array([Vector3(2000,2,2)])]:
  if core.survey_water_visibility(invalid).get("ok",false):failures+=1
 print("SURVEY_WATER_VISIBILITY failures=",failures," closed=",result.get("visible",[])," opened=",opened.get("visible",[])," native_ms=",opened.get("generation_ms",-1))
 quit(1 if failures else 0)
