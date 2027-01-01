# SPDX-License-Identifier: 0BSD
extends Node

func _ready()->void:
 start_check.call_deferred()

func start_check()->void:
 var tree:=get_tree()
 if not OS.get_cmdline_user_args().has("--performance-qualification"):
  tree.quit(2)
  return
 var path:="res://tests/walking_performance.gd"
 # These drivers only exist in the isolated Survivor qualification export.
 if "--survivor-selection-check" in OS.get_cmdline_user_args():
  path="res://tests/player_view_selection.gd"
 elif "--survivor-world-check" in OS.get_cmdline_user_args():
  path="res://tests/player_view_compare.gd"
 var driver:Script=load(path)
 if driver==null or not driver.can_instantiate():
  tree.quit(2)
  return
 tree.set_script(driver)
 tree.call_deferred("_initialize")
 queue_free()
