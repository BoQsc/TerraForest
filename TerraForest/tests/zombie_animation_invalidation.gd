# SPDX-License-Identifier: 0BSD
extends SceneTree
const Zombie=preload("res://addons/characters/runtime/zombie.gd")
var failures:=0
var changes:=0
var clears:=0
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func changed()->void:changes+=1
func cleared()->void:clears+=1
func _initialize()->void:run.call_deferred()
func run()->void:
	var stage:=Node3D.new();root.add_child(stage)
	var first:=Zombie.new();first.process_mode=Node.PROCESS_MODE_DISABLED;stage.add_child(first)
	check(first.initialized and first._r4_enabled,"real resident animation contract is ready")
	for key:StringName in first.animation_player.get_animation_list():
		var animation:Animation=first.animation_player.get_animation(key)
		if not animation.changed.is_connected(changed):animation.changed.connect(changed)
	first.animation_player.caches_cleared.connect(cleared)
	first.animation_player.advance(.1)
	var position:float=first.animation_player.current_animation_position
	changes=0;clears=0
	for tick in 60:first._play_animation("Zombie_Idle")
	check(changes==0 and clears==0,"repeated idle selection leaves shared resources and caches unchanged: changes=%d clears=%d"%[changes,clears])
	check(first.animation_player.current_animation_position==position,"repeated selection preserves the playback cursor")
	changes=0;clears=0
	var second:=Zombie.new();second.process_mode=Node.PROCESS_MODE_DISABLED;stage.add_child(second)
	check(second.initialized and changes==0 and clears==0,"admitting another resident leaves existing animation caches intact: changes=%d clears=%d"%[changes,clears])
	var exact:=true
	for clip:String in first.behavior_contract.actions:
		var expected:=Animation.LOOP_LINEAR if bool(first.behavior_contract.actions[clip].get("loop",false)) else Animation.LOOP_NONE
		exact=exact and second.animation_player.get_animation(second._animation_key(clip)).loop_mode==expected
	check(exact,"all action loop modes still match the authored contract")
	var idle:Animation=first.animation_player.get_animation(first._animation_key("Zombie_Idle"))
	idle.loop_mode=Animation.LOOP_NONE;changes=0
	first._play_animation("Zombie_Idle")
	check(idle.loop_mode==Animation.LOOP_LINEAR and changes==1,"a real loop-mode change is still applied")
	for key:StringName in first.animation_player.get_animation_list():
		var animation:Animation=first.animation_player.get_animation(key)
		if animation.changed.is_connected(changed):animation.changed.disconnect(changed)
	check_library_changes(first,second)
	stage.free();await process_frame;await process_frame
	print("ZOMBIE_ANIMATION_INVALIDATION failures=",failures)
	quit(1 if failures else 0)


func check_library_changes(first:Node3D,second:Node3D)->void:
	var player:AnimationPlayer=first.animation_player
	var later:=AnimationLibrary.new()
	var earlier:=AnimationLibrary.new()
	const SHORT:="ResidentFixture"
	check(first._animation_key(SHORT).is_empty(),"unknown clips have no binding")
	later.add_animation(SHORT,Animation.new())
	player.add_animation_library("fixture_b",later)
	check(first._animation_key(SHORT)=="fixture_b/"+SHORT and second._animation_key(SHORT).is_empty(),"a late library belongs to just one player")
	earlier.add_animation(SHORT,Animation.new())
	player.add_animation_library("fixture_a",earlier)
	check(first._animation_key(SHORT)=="fixture_a/"+SHORT and first._animation_key("fixture_b/"+SHORT)=="fixture_b/"+SHORT,"first short match and explicit library use the same search order")
	first._play_animation(SHORT)
	check(first._current_clip=="fixture_a/"+SHORT,"playback uses the selected library")
	earlier.rename_animation(SHORT,"Renamed")
	check(first._animation_key(SHORT)=="fixture_b/"+SHORT and first._animation_key("Renamed")=="fixture_a/Renamed","renaming a clip releases the previous first match")
	earlier.remove_animation("Renamed")
	check(first._animation_key("Renamed").is_empty(),"removing a clip clears the former name")
	player.rename_animation_library("fixture_b","fixture_c")
	check(first._animation_key(SHORT)=="fixture_c/"+SHORT,"a renamed library replaces its qualified name")
	player.remove_animation_library("fixture_c")
	player.remove_animation_library("fixture_a")
	check(first._animation_key(SHORT).is_empty() and not first._animation_key("Zombie_Alert_Walk").is_empty(),"removing a library leaves real gait bindings intact")
