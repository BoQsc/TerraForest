# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/state_provider.gd"
## One optional asset owns its native instance bytes. Missing packages retain
## these opaque bytes in the shared save store; legacy catalog codecs stay fixed.
const Extension=preload("res://addons/structures/structures.gdextension")
var collection:Node3D
var mesh:Mesh
var recipe:=PackedInt64Array()
var biome_id:=""
var _owner:WeakRef
var _relay:Callable
var _closed:=false
var _publication_depth:=0
func prepare_definition(definition:Dictionary,directory:String)->bool:
 if _closed or collection!=null or not Manifest.valid_id(definition.get("id")):return false
 var path:Variant=definition.get("mesh")
 if not path is String or not Manifest.local_path(path):return false
 var biome:Variant=definition.get("biome","")
 if not biome is String or (not biome.is_empty() and not Manifest.valid_id(biome)):return false
 if not ResourceLoader.exists(directory.path_join(path)):return false
 var costs:Variant=definition.get("recipe",[])
 if not costs is Array or costs.size()>64 or costs.size()%2!=0:return false
 var checked:=PackedInt64Array();var seen:Dictionary={}
 for at in range(0,costs.size(),2):
  var item:Variant=costs[at];var count:Variant=costs[at+1]
  if typeof(item) not in [TYPE_INT,TYPE_FLOAT] or typeof(count) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(float(item)) or not is_finite(float(count)) or item!=int(item) or count!=int(count) or item<=0 or item>2147483647 or count<=0 or count>32000000 or seen.has(int(item)):return false
  seen[int(item)]=true;checked.append_array(PackedInt64Array([int(item),int(count)]))
 var resource:Resource=load(directory.path_join(path))
 if not resource is Mesh:return false
 var parts:Variant=resource.get_meta("collision_boxes",null)
 if not parts is Array or parts.is_empty() or parts.size()>32:return false
 var boxes:Array[AABB]=[]
 for part:Variant in parts:
  if not part is AABB or not part.position.is_finite() or not part.size.is_finite() or part.size.x<=0 or part.size.y<=0 or part.size.z<=0:return false
  boxes.append(part)
 collection=ClassDB.instantiate("NativeStaticBatch")
 if not collection.configure_asset(definition.id,resource) or not collection.configure_compound_collision(boxes,48.0,128,2,64,maxi(8,boxes.size())):collection.free();collection=null;return false
 collection.lock_asset_identity();collection.configure_render_streaming(true,384,128,4*1024*1024,2,256*1024)
 identity=definition.id;mesh=resource;biome_id=biome;recipe=checked
 # This owner contains committed world-instance IDs/transforms, not inventory
 # or credentials. Public baselines discover the actual save owner once.
 public_state=true
 var reference:=weakref(self)
 _relay=func():
  var provider:RefCounted=reference.get_ref()
  if provider!=null and not provider._closed:
   provider._publication_depth+=1;provider.changed.emit();provider._publication_depth-=1
 collection.changed.connect(_relay);return true
func attach(owner:Node3D)->bool:
 if _closed or _owner!=null or not owner.register_external_model(identity,collection):return false
 _owner=weakref(owner);return true
func quiesce()->bool:return _publication_depth==0
func revision()->int:return collection.survey_revision_id() if not _closed and is_instance_valid(collection) else -1
func place(actor:int,pose:Transform3D)->Dictionary:
 if _closed or _publication_depth>0 or actor!=1 or not pose.origin.is_finite() or not pose.basis.is_finite():return {"ok":false,"reason":"Model/actor/transform unavailable"}
 var owner:Node3D=_owner.get_ref() if _owner!=null else null
 if owner!=null:
  var poses:Array[Transform3D]=[pose]
  if owner.overlap_mask(poses,mesh.get_aabb())!=PackedByteArray([0]):return {"ok":false,"reason":"Placement blocked or unavailable"}
 var packed:=PackedFloat32Array();packed.resize(12)
 for row in 3:
  for column in 3:packed[row*4+column]=pose.basis[column][row]
  packed[row*4+3]=pose.origin[row]
 var stable:int=collection.insert_instance(packed)
 return {"ok":stable>0,"changed":stable>0,"identity":stable,"revision":revision()}
func erase(actor:int,stable:int)->Dictionary:
 if _closed or _publication_depth>0 or actor!=1 or collection.get_instance(stable).is_empty():return {"ok":false,"reason":"Model/actor/instance unavailable"}
 var ok:bool=collection.remove_instances(PackedInt64Array([stable]))
 return {"ok":ok,"changed":ok,"revision":revision()}
func capture_state()->PackedByteArray:return collection.capture_snapshot() if not _closed and is_instance_valid(collection) else PackedByteArray()
func validate_state(data:PackedByteArray,schema:int)->bool:
 if _closed or schema!=1 or data.size()>MAX_PAYLOAD:return false
 # Use the real native codec and asset admission on a detached non-rendering
 # candidate. Never duplicate its binary schema or mutate live data to validate.
 var candidate:Node3D=ClassDB.instantiate("NativeStaticBatch")
 var ok:bool=candidate.configure_collision_only() and candidate.configure_asset(identity,mesh) and candidate.restore_snapshot(data)
 candidate.free();return ok
func restore_state(data:PackedByteArray,schema:int)->bool:return _publication_depth==0 and validate_state(data,schema) and collection.restore_snapshot(data)
func close()->void:
 if _closed or _publication_depth>0:return
 var owner:Node3D=_owner.get_ref() if _owner!=null else null
 if owner!=null:owner.unregister_external_model(identity,collection)
 _closed=true
 if is_instance_valid(collection):collection.free()
 collection=null;mesh=null;_owner=null;_relay=Callable()
