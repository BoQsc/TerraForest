@tool
extends EditorPlugin
var _render_bake:RefCounted
var _render_export:EditorExportPlugin

func _enter_tree() -> void:
	_render_bake=preload("res://addons/structures/render_bake_editor.gd").new();_render_bake.attach(self)
	_render_export=preload("res://addons/structures/render_bake_export.gd").new();add_export_plugin(_render_export)
	add_custom_type("VegetationWorld", "Node3D", preload("res://addons/vegetation/vegetation_world.gd"), null)

func _exit_tree() -> void:
	if _render_bake!=null:_render_bake.stop();_render_bake=null
	if _render_export!=null:remove_export_plugin(_render_export);_render_export=null
	remove_custom_type("VegetationWorld")
