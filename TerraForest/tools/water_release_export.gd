# SPDX-License-Identifier: 0BSD
@tool
extends EditorExportPlugin

var active:=false
var previous_project_name:String
var performance_active:=false

func _get_name()->String:
 return "TerraForestWaterQualification"

func _export_begin(_features:PackedStringArray,_is_debug:bool,path:String,_flags:int)->void:
 var performance_pack:=OS.get_environment("TERRAFOREST_PERFORMANCE_PACK").replace("\\","/")
 performance_active=not performance_pack.is_empty() and ProjectSettings.globalize_path(path).simplify_path()==performance_pack.simplify_path()
 if performance_active:
  # Include the harness and its literal test-resource dependencies. The driver
  # instantiates the same packed gameplay world through a dedicated entry scene.
  var manifest=JSON.parse_string(FileAccess.get_file_as_string(OS.get_environment("TERRAFOREST_PERFORMANCE_FILES")))
  for resource in manifest:
   assert(resource.begins_with("res://tests/"))
   add_file(resource,FileAccess.get_file_as_bytes(resource),false)
  print("PERFORMANCE_RELEASE_HARNESS_FILES ",manifest.size())
 var requested:=OS.get_environment("TERRAFOREST_WATER_QUALIFICATION_PACK").replace("\\","/")
 active=not requested.is_empty() and ProjectSettings.globalize_path(path).simplify_path()==requested.simplify_path()
 if active:
  # The Windows qualification save, graphics settings and cache receipts live
  # under this original Godot app_userdata name. Pin the process-local export
  # setting so a display-name change cannot select a different player profile.
  previous_project_name=ProjectSettings.get_setting("application/config/name")
  ProjectSettings.set_setting("application/config/name","TerraForest")
  add_file("res://qualification/water_player_world.gd",FileAccess.get_file_as_bytes(OS.get_environment("TERRAFOREST_WATER_QUALIFICATION_DRIVER")),false)

func _export_file(path:String,_type:String,_features:PackedStringArray)->void:
 if performance_active and path=="res://demo/worlds.tscn":
  var performance_scene:="[gd_scene load_steps=2 format=3]\n[ext_resource type=\"Script\" path=\"res://qualification/performance_entry.gd\" id=\"1\"]\n[node name=\"Qualification\" type=\"Node\"]\nscript = ExtResource(\"1\")\n"
  add_file("res://qualification/performance_entry.gd",FileAccess.get_file_as_bytes("res://tools/performance_release_entry.gd"),false)
  add_file("res://qualification/performance_entry.tscn",performance_scene.to_utf8_buffer(),true)
  print("PERFORMANCE_RELEASE_MAIN_SCENE ",path)
 if not active or path!="res://demo/worlds.tscn":return
 # Only the initial scene is replaced. The driver instantiates the same packed
 # world scene, terrain, actors, water and normal input handlers as the game.
 var scene:="[gd_scene load_steps=2 format=3]\n[ext_resource type=\"Script\" path=\"res://qualification/entry.gd\" id=\"1\"]\n[node name=\"Qualification\" type=\"Node\"]\nscript = ExtResource(\"1\")\n"
 add_file("res://qualification/entry.gd",FileAccess.get_file_as_bytes("res://tools/water_release_entry.gd"),false)
 add_file("res://qualification/entry.tscn",scene.to_utf8_buffer(),true)
 print("WATER_RELEASE_MAIN_SCENE ",path)

func _export_end()->void:
 if active:ProjectSettings.set_setting("application/config/name",previous_project_name)
 active=false
 performance_active=false
