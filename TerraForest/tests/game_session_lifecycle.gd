# SPDX-License-Identifier: 0BSD
extends SceneTree
## Shared clock phase proof. Full session/entity lifecycle qualification is
## added separately; this does not stand in for host/client process checks.
var failures:=0
class InventoryAdapter extends Node:
	var inventory:RefCounted
	func capture()->PackedByteArray:return inventory.capture_storage_snapshot()
	func restore(bytes:PackedByteArray)->bool:return inventory.restore_storage_snapshot(bytes)
func _initialize()->void:run.call_deferred()
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func run()->void:
	var original:=Engine.physics_ticks_per_second
	var host=load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	var other=load("res://addons/tf_runtime/engine/world_context.gd").new("client")
	check(host.start_simulation(60,30) and not other.start_simulation(60,30),"one existing world context owns the physical cadence for every session source")
	var observed:Array[int]=[];var recursion:Array[int]=[]
	var receive:=func(frame:int,_delta:float)->void:
		observed.append(frame);recursion.append(host.advance_simulation(1.0/60.0))
	host.physics_tick.connect(receive)
	for tick in 6:
		await physics_frame
		host.advance_simulation(1.0/60.0);host.advance_simulation(0.0)
	check(observed.size()==6 and recursion==[0,0,0,0,0,0],"the shared physical phase emits once per engine step and cannot recursively integrate a body")
	var monotonic:=true
	for i in range(1,observed.size()):monotonic=observed[i]>observed[i-1] and monotonic
	check(monotonic and host.authority_ticks==3,"session phases keep the existing thirty-hertz authority cadence and ordered sixty-hertz physical frames")
	host.close();var before:=observed.size()
	await physics_frame
	check(host.advance_simulation(1.0/60.0)==0 and observed.size()==before and Engine.physics_ticks_per_second==original,"closing the world stops session phases and restores its previous cadence")
	check(other.start_simulation(60,30),"another world may acquire the clock only after the previous owner releases it")
	other.close();host.physics_tick.disconnect(receive);receive=Callable();host=null;other=null
	var dispatch=load("res://addons/tf_runtime/engine/command_dispatch.gd").new();var principal:=RefCounted.new();var bounded:=true
	for identity in range(1,257):bounded=dispatch.bind_actor(principal,identity) and not dispatch.retire_actor(identity) and dispatch.unbind_actor(principal) and dispatch.retire_actor(identity) and bounded
	check(bounded and dispatch._actors.is_empty(),"expired unbound principals can retire beyond lifetime connection count while live identities stay protected")
	check(not dispatch.retire_actor(257),"retirement refuses absent principals without inventing state")
	dispatch.close()
	var inventory:RefCounted=load("res://addons/player_runtime/item_catalog.gd").create_inventory()
	var adapter:=InventoryAdapter.new();adapter.inventory=inventory
	var context=load("res://addons/tf_runtime/engine/world_context.gd").new("server")
	var components:Array[Dictionary]=[{"name":"player_loadout","capture":adapter.capture,"restore":adapter.restore,"validator":inventory,"empty":inventory.capture_storage_snapshot()}]
	check(context.saves.register_components(components) and context.state_owner("player_loadout")==inventory,"canonical native state discovery resolves through a presentation capture adapter")
	context.close();adapter.free()
	quit(1 if failures else 0)
