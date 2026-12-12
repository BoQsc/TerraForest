# SPDX-License-Identifier: 0BSD
extends RefCounted
## Optional rendering accelerator using the exact, already published CPU mesh.
## Selection and uploads are bounded; absence of an occluder never hides content.
const MAX_NODES:=96
const MAX_BYTES:=2*1024*1024
const SURFACE_BYTES:=128*1024
const RADIUS:=256.0
const SLICE_US:=250
var enabled:=true
var entries:Dictionary={}
var bytes:=0
var uploads:=0
var last_us:=0
var max_us:=0
var _dirty:=true
var _eye:=Vector3.INF
var _frame:=-1
var _keys:Array=[]
var _cursor:=0
var _brick_key:=Vector3i.ZERO
var _bricks:Array=[]
var _brick_cursor:=0
var _scanning:=false
var _candidates:Array=[]
var _desired:Dictionary={}
var _pending:Array=[]
var _retired:Array=[]
var _review:=false
var _published_changes:bool

# The terrain stream announces visibility cuts and publications via changed()
# and invalidates a resident mesh before swapping it. Other callers can still
# supply mutable nodes without a publication contract.
func _init(published_changes:bool=false)->void:
	_published_changes=published_changes

func changed()->void:
	_dirty=true
	_review=true

func invalidate(node:Node)->void:
	if not is_instance_valid(node):return
	var id:=node.get_instance_id()
	if entries.has(id):
		var row:Dictionary=entries[id]
		if is_instance_valid(row.occluder):row.occluder.hide()
		_retired.append(row);entries.erase(id)
	_dirty=true

func clear()->void:
	for row:Dictionary in entries.values()+_retired:
		if is_instance_valid(row.occluder):row.occluder.free()
	entries.clear();_retired.clear();_pending.clear();_desired.clear()
	_keys.clear();_bricks.clear();_candidates.clear();_scanning=false
	bytes=0;_dirty=true;_review=false;_eye=Vector3.INF

func _entry(terrain:Node,row:Dictionary)->Dictionary:
	var entry:Dictionary=terrain.tiles.get(row.key,{})
	return entry.get("bricks",{}).get(row.brick,{}) if row.has("brick") else entry

func _consider(entry:Dictionary,key:Vector3i,brick:Variant=null)->void:
	var node:MeshInstance3D=entry.get("node") as MeshInstance3D
	if not is_instance_valid(node) or not node.is_visible_in_tree() or not entry.has("arrays"):return
	var mesh:=node.mesh
	if mesh==null:return
	var bounds:AABB=node.global_transform*node.get_aabb()
	var distance:float=_eye.distance_squared_to(_eye.clamp(bounds.position,bounds.end))
	if distance>RADIUS*RADIUS:return
	# Insertion is stable on ties. Skip rejected surfaces before touching
	# packed geometry or allocating a candidate dictionary.
	if _candidates.size()==MAX_NODES and distance>=_candidates.back().distance:return
	var arrays:Array=entry.arrays
	if arrays.size()!=Mesh.ARRAY_MAX or arrays[Mesh.ARRAY_INDEX]==null or arrays[Mesh.ARRAY_VERTEX]==null:return
	var charge:int=arrays[Mesh.ARRAY_VERTEX].size()*12+arrays[Mesh.ARRAY_INDEX].size()*4
	if charge==0 or arrays[Mesh.ARRAY_INDEX].is_empty() or charge>SURFACE_BYTES:return
	# Keep only the nearest bounded set; no geometry or retired entry is retained
	# by selection, and no whole-world sort occurs in a gameplay frame.
	var lo:=0;var hi:=_candidates.size()
	while lo<hi:
		var mid: int=(lo+hi)/2
		if float(_candidates[mid].distance)<=distance:lo=mid+1
		else:hi=mid
	if lo<MAX_NODES:
		var row:={"key":key,"id":node.get_instance_id(),"mesh":mesh.get_instance_id(),"bytes":charge,"distance":distance}
		if brick!=null:row.brick=brick
		_candidates.insert(lo,row)
		if _candidates.size()>MAX_NODES:_candidates.pop_back()

func _select(terrain:Node,began:int)->void:
	var examined:=0
	while examined<32 and Time.get_ticks_usec()-began<SLICE_US:
		if _brick_cursor<_bricks.size():
			var brick:Variant=_bricks[_brick_cursor];_brick_cursor+=1
			var tile:Dictionary=terrain.tiles.get(_brick_key,{})
			if tile.has("bricks") and tile.bricks.has(brick):_consider(tile.bricks[brick],_brick_key,brick)
		elif _cursor<_keys.size():
			var key:Vector3i=_keys[_cursor];_cursor+=1
			var entry:Dictionary=terrain.tiles.get(key,{})
			if entry.has("bricks"):
				_brick_key=key;_bricks=entry.bricks.keys();_brick_cursor=0
			else:_consider(entry,key)
		else:
			_desired.clear();_pending.clear();var planned:=0
			for row:Dictionary in _candidates:
				if planned+int(row.bytes)>MAX_BYTES:continue
				planned+=int(row.bytes);_desired[row.id]=true;_pending.append(row)
			_review=true
			_keys.clear();_bricks.clear();_candidates.clear();_scanning=false
			return
		examined+=1

func _review_installed()->void:
	# Keep the review pending after each removal. Several owners may have
	# disappeared in one cut, but retirement still frees only one per frame.
	for id:int in entries:
		var row:Dictionary=entries[id];var node:MeshInstance3D=row.node.get_ref()
		if not is_instance_valid(node) or not _desired.has(id) or not node.is_visible_in_tree() or node.mesh==null or node.mesh.get_instance_id()!=row.mesh:
			if is_instance_valid(row.occluder):row.occluder.hide()
			_retired.append(row);entries.erase(id)
			return
	_review=false

func advance(terrain:Node,eye:Vector3)->void:
	var frame:=Engine.get_process_frames()
	if _frame==frame:return
	_frame=frame
	var began:=Time.get_ticks_usec()
	if not enabled:
		if not entries.is_empty() or not _retired.is_empty():clear()
		return
	# Hidden/replaced parents cannot occlude. Retire at most one old allocation
	# per frame and charge it until the engine node has actually been released.
	if _review or not _published_changes:_review_installed()
	if not _retired.is_empty():
		var row:Dictionary=_retired.pop_front()
		if is_instance_valid(row.occluder):row.occluder.free()
		bytes-=int(row.bytes)
	if not _scanning and (_dirty or not _eye.is_finite() or eye.distance_squared_to(_eye)>=64.0):
		_eye=eye;_keys=terrain.tiles.keys();_cursor=0;_bricks.clear();_brick_cursor=0
		_candidates.clear();_scanning=true;_dirty=false
	if _scanning:_select(terrain,began)
	while not _pending.is_empty() and Time.get_ticks_usec()-began<SLICE_US:
		var row:Dictionary=_pending.pop_front()
		if entries.has(row.id):continue
		var entry:=_entry(terrain,row);var node:MeshInstance3D=entry.get("node") as MeshInstance3D
		if not is_instance_valid(node) or node.get_instance_id()!=row.id or not node.is_visible_in_tree() or node.mesh==null or node.mesh.get_instance_id()!=row.mesh:continue
		if entries.size()+_retired.size()>=MAX_NODES or bytes+int(row.bytes)>MAX_BYTES:
			_pending.push_front(row);break
		var arrays:Array=entry.arrays
		var shape:=ArrayOccluder3D.new();shape.set_arrays(arrays[Mesh.ARRAY_VERTEX],arrays[Mesh.ARRAY_INDEX])
		var occluder:=OccluderInstance3D.new();occluder.name="PublishedTerrainOccluder";occluder.occluder=shape
		node.add_child(occluder)
		entries[row.id]={"node":weakref(node),"mesh":row.mesh,"occluder":occluder,"bytes":row.bytes}
		bytes+=int(row.bytes);uploads+=1;break # One atomic engine upload per frame.
	last_us=Time.get_ticks_usec()-began;max_us=maxi(max_us,last_us)
