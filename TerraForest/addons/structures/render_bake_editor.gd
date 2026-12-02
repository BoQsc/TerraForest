# SPDX-License-Identifier: 0BSD
@tool
extends RefCounted
var owner:WeakRef
var pending:=false
var stopped:=false
var generation:=0
var worker:Thread
func attach(plugin:EditorPlugin)->void:
	owner=weakref(plugin)
	plugin.resource_saved.connect(_saved)
	EditorInterface.get_inspector().property_edited.connect(_property_edited)
	EditorInterface.get_resource_filesystem().resources_reimported.connect(_reimported)
	EditorInterface.get_resource_filesystem().filesystem_changed.connect(schedule)
	schedule()
func _saved(_resource:Resource)->void:schedule()
func _property_edited(_property:String)->void:
	var edited:Object=EditorInterface.get_inspector().get_edited_object()
	if edited is Mesh or edited is Material or edited is Texture:
		preload("res://addons/structures/pack_render_mesh.gd").invalidate_edited_resource(edited)
func _reimported(_paths:PackedStringArray)->void:schedule()
func stop()->void:
	stopped=true;generation+=1
	var fs:=EditorInterface.get_resource_filesystem()
	if fs.resources_reimported.is_connected(_reimported):fs.resources_reimported.disconnect(_reimported)
	if fs.filesystem_changed.is_connected(schedule):fs.filesystem_changed.disconnect(schedule)
	if EditorInterface.get_inspector().property_edited.is_connected(_property_edited):EditorInterface.get_inspector().property_edited.disconnect(_property_edited)
	if worker!=null:worker.wait_to_finish();worker=null
func schedule()->void:
	if stopped:return
	generation+=1
	if not pending:pending=true;_refresh.call_deferred()
func compile()->Dictionary:
	var output:Array=[]
	var folder:=OS.get_user_data_dir().path_join("render_bake")
	DirAccess.make_dir_recursive_absolute(folder)
	var log_path:=folder.path_join("worker.engine.log")
	var code:=OS.execute(OS.get_executable_path(),["--headless","--path",ProjectSettings.globalize_path("res://"),"--log-file",log_path,"--script","res://tools/ensure_render_bake.gd"],output,true)
	DirAccess.remove_absolute(log_path)
	return {"code":code,"output":"\n".join(output).right(65536)}
func _refresh()->void:
	var plugin:EditorPlugin=owner.get_ref()
	if stopped or plugin==null:return
	await plugin.get_tree().create_timer(0.5).timeout
	while not stopped:
		var version:=generation
		worker=Thread.new()
		if worker.start(compile)!=OK:worker=null;push_error("Could not start render preparation");break
		while not stopped and worker!=null and worker.is_alive():await plugin.get_tree().process_frame
		if stopped:break
		var result:Dictionary=worker.wait_to_finish();worker=null
		if version!=generation:continue
		DirAccess.make_dir_recursive_absolute("user://render_bake")
		var log:=FileAccess.open("user://render_bake/last.log",FileAccess.WRITE)
		if log!=null:log.store_string(result.output)
		if result.code!=0:push_error("Automatic render bake: "+result.output);break
		if "reused=false" in result.output:EditorInterface.get_resource_filesystem().scan()
		break
	pending=false
