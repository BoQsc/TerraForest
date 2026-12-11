# SPDX-License-Identifier: 0BSD
extends "res://tests/coop_join_client.gd"
## Exercise the real asynchronous movement driver while its scene is freed.
## This is a cancellation regression, not a terrain/network readiness substitute.
class Scene extends Node3D:
	var player:=CharacterBody3D.new()
	var camera:=Camera3D.new()
	var app_focused:=false
	var yaw:=0.0
	var pitch:=0.0
	var observed:Array=[]
	var frames:=0
	func _init()->void:add_child(player);add_child(camera)
	func _process(_delta:float)->void:
		if observed.is_empty():return
		frames+=1
		if Input.is_physical_key_pressed(KEY_W):observed[0]=true;queue_free()
		elif frames>=20:queue_free() # A failed input observation cannot hang.

func run()->void:
	var game:=Scene.new();root.add_child(game)
	# Free at the driver's first yield, as the normal join loader does after
	# disconnect. A stale Node argument must be accepted and refused safely.
	game.queue_free()
	var reached:bool=await walk_ground_target(game,Vector3(24,0,0))
	check(not reached,"scene destruction during a real walking coroutine cancels arrival")
	check(not Input.is_physical_key_pressed(KEY_W),"cancelled walking releases its held forward input")
	await movement_fence(game)
	check(true,"movement fence safely accepts the freed scene reference")
	await movement_fence(null)
	check(true,"movement fence safely accepts a missing scene without readiness")
	var held:=[false];game=Scene.new();game.observed=held;root.add_child(game)
	reached=await walk_ground_target(game,Vector3(24,0,0))
	check(held[0],"second cancellation occurs only after the actual forward input reaches the scene")
	check(not reached and not is_instance_valid(game),"scene destruction during active walking cannot report arrival")
	check(not Input.is_physical_key_pressed(KEY_W),"active walking cancellation releases the actual injected input")
	print("COOP_SCENE_LIFETIME assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)
