# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_runtime/api/replication_source.gd"
## A small independent native value source. No engine/router/player case,
## copied packet layout, per-instance RPC or recurring script job is needed.
class Saved extends "res://addons/tf_runtime/api/state_provider.gd":
	var owner:RefCounted
	func capture_state()->PackedByteArray:return owner.capture_storage_snapshot()
	func validate_state(bytes:PackedByteArray,schema:int)->bool:return schema==1 and owner.validate_storage_snapshot(bytes)
	func restore_state(bytes:PackedByteArray,schema:int)->bool:return validate_state(bytes,schema) and owner.restore_storage_snapshot(bytes)
	func notify()->void:changed.emit()
var saved:RefCounted
var _scene:WeakRef
var _authority:=false
var _view:MeshInstance3D
func prepare(context:RefCounted)->bool:
	saved=Saved.new();saved.identity=context.package_id+".state"
	saved.owner=ClassDB.instantiate("NativeReplicatedValues");saved.owner.changed.connect(saved.notify)
	return context.provide_state(saved) and register_source(context,context.package_id+".values")
func activate()->bool:return saved!=null
func quiesce()->bool:return true
func deactivate()->void:stop();saved=null;_scope=null
func begin(scene:Node,authority:bool)->bool:
	if native_owner!=null or saved==null:return false
	_scene=weakref(scene);_authority=authority
	if not bind_owner(saved.owner if authority else ClassDB.instantiate("NativeReplicatedValues")):return false
	if authority and not native_owner.get_value(1).ok:
		var point:Vector3=scene.player.global_position if "player" in scene else scene.focus
		native_owner.set_value(1,1,point,Color(.25,.8,.55))
	native_owner.changed.connect(_project);_project();return true
func set_color(value:Color)->bool:
	if not _authority or native_owner==null:return false
	var current:Dictionary=native_owner.get_value(1)
	return current.ok and native_owner.set_value(1,current.generation,current.position,value)
func _project()->void:
	var scene:Node=_scene.get_ref() if _scene!=null else null
	if scene==null or not "player" in scene or native_owner==null:return
	var current:Dictionary=native_owner.get_value(1)
	if not current.ok:
		if is_instance_valid(_view):_view.hide()
		return
	if _view==null:
		_view=MeshInstance3D.new();var mesh:=SphereMesh.new();mesh.radius=.16;mesh.height=.32;_view.mesh=mesh
		var material:=StandardMaterial3D.new();_view.material_override=material;scene.add_child(_view)
	_view.global_position=current.position+Vector3.UP*2.5;_view.material_override.albedo_color=current.value;_view.show()
func stop()->void:
	if native_owner!=null and native_owner.changed.is_connected(_project):native_owner.changed.disconnect(_project)
	if is_instance_valid(_view):_view.queue_free()
	_view=null;_scene=null;_authority=false;super.stop()
