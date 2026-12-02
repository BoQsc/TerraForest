# SPDX-License-Identifier: 0BSD
@tool
extends EditorExportPlugin
var exported_state:Dictionary={}
var exported_row:Dictionary={}
func _get_name()->String:return "TerraForestPreparedObjectMeshes"
func _export_begin(_features:PackedStringArray,_debug:bool,_path:String,_flags:int)->void:
	var bake=preload("res://addons/structures/render_bake.gd")
	var row:Dictionary=bake.receipt()
	exported_state=bake.snapshot(PackedStringArray(row.get("paths",[])))
	exported_row=row
	# Validate the published paths against fresh disk/manifests, rather than a
	# registry cached by an earlier editor export before a pack was installed.
	if not bake.current(exported_state,row):
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR,"Object render bake","Prepared meshes are stale or absent. Finish automatic authoring preparation or run tools/ensure_render_bake.gd before export.")
		return
	add_file(bake.RECEIPT,FileAccess.get_file_as_bytes(bake.RECEIPT),false)
	add_file(row.artifact,FileAccess.get_file_as_bytes(row.artifact),false)
func _export_file(path:String,_type:String,_features:PackedStringArray)->void:
	var bake=preload("res://addons/structures/render_bake.gd")
	if path.begins_with(bake.ROOT+"/"):skip() # Exact selected bytes added above.
func _export_end()->void:
	var bake=preload("res://addons/structures/render_bake.gd")
	if exported_state!=bake.snapshot(PackedStringArray(exported_row.get("paths",[]))) or not bake.artifact_valid(exported_row):
		get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR,"Object render bake","Authoring/import inputs changed during export. Retry after automatic preparation finishes.")
