# SPDX-License-Identifier: 0BSD
extends SceneTree
class Host extends Node:
	var terrain:Dictionary={"native_revision":17,"epoch":4}
	var material_id:=2
	var world_attack:RefCounted
	var combat:Node
var checks:=0
var failures:=0
var streams:Array[WeakRef]=[]
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print(("PASS " if ok else "FAIL ")+label)
func cue(attack:RefCounted,target:Dictionary)->String:
	var mixer:Node=attack.game.get_node("WorldAudio").audio
	mixer.clear()
	attack.break_sound(target)
	var channel=mixer._channels[0]
	if not channel.handle or not channel.node.stream:return ""
	streams.append(weakref(channel.node.stream))
	return channel.key

func _initialize()->void:run.call_deferred()
func run()->void:
	var host:=Host.new();root.add_child(host)
	var audio:=preload("res://addons/stillwood/world.gd").new()
	audio.name="WorldAudio";audio.game=host;audio.epoch=4
	audio.audio=audio.Stage.new();audio.add_child(audio.audio);host.add_child(audio)
	check(audio.audio.prepare(),"Stillwood ready")
	var attack:=preload("res://addons/player_runtime/world_attack.gd").new();attack.game=host;host.world_attack=attack
	var point:=Vector3(1154,50,1410)
	var target:={"kind":"terrain","position":point}
	# Ordinary footsteps resolve unpainted natural ground to grass.
	audio.pending={"position":point,"surface":"grass"}
	audio.receive_surface({"token":audio.sample_token,"epoch":4,"revision":17,"status":"hit","surface_material":0,"position":point,"normal":Vector3.UP,"surface_depth":0})
	check(audio.material_at(point)=="grass","real footstep reply populates grass material")
	check(cue(attack,target)=="work/dig","pickaxe on grass-covered soil uses ground impact")
	audio.surface_cache={}
	for selected in [1,2,3]:
		host.material_id=selected
		check(cue(attack,target)=="work/dig","unknown ground is independent of brush material "+str(selected))
	for row in [[1,"work/pick"],[2,"work/hammer"],[3,"work/metal"],[10,"work/dig"]]:
		audio.material_token+=1;audio.material_tokens[audio.material_token]=point
		audio.receive_surface({"token":audio.material_token,"epoch":4,"revision":17,"status":"hit","surface_material":row[0],"position":point,"normal":Vector3.UP})
		check(cue(attack,target)==row[1],"native sampled material remains "+row[1])
	host.terrain.native_revision+=1
	check(cue(attack,target)=="work/dig","stale ground sample cannot use selected metal brush")
	check(cue(attack,{"kind":"cover","material":"wood"})=="carry/brush","actual plant retains vegetation impact")
	check(cue(attack,{"kind":"tree","material":"wood"})=="work/chop","tree retains wood impact")
	# Stopping a player queues its playback for release on the audio thread.
	# Check the actual clips so a slow mix cannot race SceneTree shutdown.
	audio.audio.clear()
	host.queue_free()
	await host.tree_exited
	var deadline:=Time.get_ticks_msec()+3000
	var held:=func(stream:WeakRef)->bool:return stream.get_ref()!=null
	while streams.any(held) and Time.get_ticks_msec()<deadline:
		await process_frame
	if streams.is_empty() or streams.any(held):
		failures+=1
		printerr("FAIL impact streams still held after teardown")
	else:
		print("PASS all impact streams released after teardown")
	print("SHORE_SOUND checks=",checks," failures=",failures);quit(int(failures>0))
