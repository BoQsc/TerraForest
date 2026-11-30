# SPDX-License-Identifier: 0BSD
extends SceneTree
class Host extends Node:
	var terrain:Dictionary={"native_revision":17,"epoch":4}
	var material_id:=2
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func _initialize()->void:
	var host:=Host.new();root.add_child(host)
	var audio:=preload("res://addons/audio_runtime/world_audio.gd").new()
	audio.name="WorldAudio";audio.game=host;audio.epoch=4
	audio.audio=Node3D.new();audio.add_child(audio.audio);host.add_child(audio)
	var attack:=preload("res://addons/player_runtime/world_attack.gd").new();attack.game=host
	var point:=Vector3(1154,50,1410)
	var target:={"kind":"terrain","position":point}
	# Ordinary footsteps resolve unpainted natural ground to grass.
	audio.pending={"position":point,"surface":"grass"}
	audio.receive_surface({"token":audio.sample_token,"epoch":4,"revision":17,"status":"hit","surface_material":0,"position":point,"normal":Vector3.UP,"surface_depth":0})
	check(audio.material_at(point)=="grass","real footstep reply populates grass material")
	check(attack.break_event(target)=="world.break.dirt","pickaxe on grass-covered soil uses ground impact")
	audio.surface_cache={}
	for selected in [1,2,3]:
		host.material_id=selected
		check(attack.break_event(target)=="world.break.dirt","unknown ground is independent of brush material "+str(selected))
	for row in [[1,"stone"],[2,"wood"],[3,"metal"],[10,"dirt"]]:
		audio.material_token+=1;audio.material_tokens[audio.material_token]=point
		audio.receive_surface({"token":audio.material_token,"epoch":4,"revision":17,"status":"hit","surface_material":row[0],"position":point,"normal":Vector3.UP})
		check(attack.break_event(target)=="world.break."+row[1],"native sampled material remains "+row[1])
	host.terrain.native_revision+=1
	check(attack.break_event(target)=="world.break.dirt","stale ground sample cannot use selected metal brush")
	check(attack.break_event({"kind":"cover","material":"wood"})=="world.break.vegetation","actual plant retains vegetation impact")
	check(attack.break_event({"kind":"tree","material":"wood"})=="world.break.wood","tree retains wood impact")
	host.free();print("SHORE_SOUND checks=",checks," failures=",failures);quit(int(failures>0))
