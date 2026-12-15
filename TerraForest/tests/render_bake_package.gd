# SPDX-License-Identifier: 0BSD
extends SceneTree
## Hash-reused source-free fixture; completed receipts retain two ready packages
## through tools/maintain_render_bake_packages.py. No world or full export.
func _initialize()->void:run.call_deferred()
func run()->void:
	var bake=preload("res://addons/structures/render_bake.gd")
	var row:Dictionary=bake.receipt()
	if not bake.artifact_valid(row):printerr("Prepare render bake first");quit(1);return
	var files:PackedStringArray=[bake.RECEIPT,row.artifact,"res://addons/structures/render_bake.gd"]
	var identity:=FileAccess.get_sha256("res://tests/render_bake_package.gd")
	for path:String in files:identity+=path+FileAccess.get_sha256(path)
	var folder:="res://.build/render_bake_package/"+identity.sha256_text()
	DirAccess.make_dir_recursive_absolute(folder)
	var project:=FileAccess.open(folder+"/project.godot",FileAccess.WRITE)
	project.store_string("config_version=5\n[application]\nconfig/name=\"Render bake source-free check\"\n");project.close()
	var probe:="""extends SceneTree
func _initialize()->void:
 var bake=preload("res://addons/structures/render_bake.gd")
 var row:Dictionary=bake.receipt()
 var sources:Array=[]
 for path:String in row.paths:
  var mesh:=ArrayMesh.new();mesh.take_over_path(path);sources.append(mesh)
 var meshes:Dictionary=bake.load_catalog(sources)
 var ok:bool=meshes.size()==row.paths.size()
 for mesh:Mesh in meshes.values():ok=ok and mesh.get_surface_count()>0
 print("RENDER_BAKE_PACKAGE ok=",ok," meshes=",meshes.size())
 quit(0 if ok else 1)
"""
	var script:=FileAccess.open(folder+"/probe.gd",FileAccess.WRITE);script.store_string(probe);script.close()
	var pack_path:=folder+"/runtime.pck"
	if not FileAccess.file_exists(pack_path):
		var pack:=PCKPacker.new()
		if pack.pck_start(ProjectSettings.globalize_path(pack_path))!=OK:quit(1);return
		for path:String in files:
			if pack.add_file(path,ProjectSettings.globalize_path(path))!=OK:quit(1);return
		pack.add_file("res://project.godot",ProjectSettings.globalize_path(folder+"/project.godot"))
		pack.add_file("res://probe.gd",ProjectSettings.globalize_path(folder+"/probe.gd"))
		if pack.flush()!=OK:quit(1);return
	var output:Array=[]
	var code:=preload("res://addons/world_runtime/check_process.gd").execute(["--headless","--path",ProjectSettings.globalize_path(folder),"--main-pack",ProjectSettings.globalize_path(pack_path),"--log-file",ProjectSettings.globalize_path(folder+"/child.engine.log"),"--script","res://probe.gd"],output)
	var log:="\n".join(output)
	print(log.right(3000))
	var ok:bool=code==0 and "RENDER_BAKE_PACKAGE ok=true" in log and not "ERROR:" in log
	var files_written:Dictionary={}
	for name:String in ["project.godot","probe.gd","runtime.pck","child.engine.log"]:
		if FileAccess.file_exists(folder+"/"+name):files_written[name]=FileAccess.get_sha256(folder+"/"+name)
	var receipt:=FileAccess.open(folder+"/receipt.json",FileAccess.WRITE)
	receipt.store_string(JSON.stringify({"schema":1,"family":"render_bake_package","completed":true,"passed":ok,"files":files_written},"  ")+"\n");receipt.close()
	print("RENDER_BAKE_PACKAGE_GATE ok=",ok," fixture=",folder)
	quit(0 if ok else 1)
