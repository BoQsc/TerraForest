# SPDX-License-Identifier: 0BSD
extends RefCounted
# Kept separate so the cost fixture does not load inventory and water owners.
class PageHost extends Node:
	var session_menu = preload("res://addons/player_runtime/session_menu.gd").new()

class Guest extends RefCounted:
	var _server := false
	var principal := 7

func check_remote(game: Node, adapter: Node, verify: Callable) -> void:
	const Capture = preload("res://tests/coop_capture.gd")
	var guest := Guest.new()
	var activity = preload("res://addons/addon_game_session/world_activity.gd").new()
	activity.game = game
	activity._session = weakref(guest)
	# A remote action can arrive without a visible avatar.
	activity._bridge = weakref(null)
	game.world_attack.game = game
	var point := Vector3.RIGHT*3
	var start: int = adapter.audio.played
	var rock := {"kind":"model","material":"stone","normal":Vector3.UP}
	activity.present_action(["tool",1,0,point,rock])
	activity.present_action(["tool",guest.principal,0,point,rock])
	verify.call(adapter.audio.played==start+1 and Capture.spatial_handle(adapter,"work/pick",point)>0,"remote mining is positional and ignores self echo")
	activity.present_action(["shot",1,9,point,Vector3.FORWARD])
	verify.call(Capture.spatial_handle(adapter,"gun/sidearm",point)>0 and adapter.audio.played==start+2,"remote shot uses the shared mixer")
	activity.present_action(["impact",0,0,point,{"kind":"block","material":"wood","normal":Vector3.UP,"mark":false}])
	verify.call(Capture.spatial_handle(adapter,"strike/pine",point)>0,"remote wood hit at surface")
	activity.present_action(["groan",0,0,point,true])
	verify.call(Capture.spatial_handle(adapter,"infected/breath",point)>0,"remote infected voice")
	activity.present_action(["groan",0,0,point,false])
	verify.call(Capture.spatial_handle(adapter,"infected/",point)==0,"remote voice interrupted")
	activity.present_action(["shot",1,9,Vector3.RIGHT*100,Vector3.FORWARD])
	verify.call(adapter.audio.played==start+4,"out-of-interest shot remains silent")
	var avatar = preload("res://addons/characters/runtime/remote_avatar.gd").new()
	game.add_child(avatar)
	avatar.bind_world_feedback(game)
	avatar.global_position = point
	avatar.present_carried(9,0,0)
	var weapon:Node3D=avatar._weapon_view()
	verify.call(weapon!=null and weapon.has_signal("handgun_event"),"remote handgun equipped")
	if not weapon:
		avatar.free()
		return
	weapon.handgun_event.emit("magazine_out",{})
	verify.call(adapter.audio.played==start+5 and Capture.spatial_handle(adapter,"gun/release",avatar.view.global_position)>0,"remote magazine release uses the moving rig")
	avatar.global_position += Vector3.RIGHT
	weapon.handgun_event.emit("magazine_seated",{})
	verify.call(adapter.audio.played==start+6 and Capture.spatial_handle(adapter,"gun/seat",avatar.view.global_position)>0,"one seat sound at the new location")
	avatar.hide()
	weapon.handgun_event.emit("magazine_out",{})
	verify.call(adapter.audio.played==start+6,"hidden rigs emit no reload cues")
	avatar.free()

class TestHud extends "res://addons/player_runtime/player_hud.gd":
	func refresh() -> void: state = inventory.snapshot()

class TestWater extends RefCounted:
	var next := {"ok":false}
	func interrupt_relaxation() -> int: return 0
	func transfer_bucket(_a,_b,_pour,_bag,_slot,_revision) -> Dictionary: return next

func run(root: Window, verify: Callable) -> void:
	# Use the actual inventory, crafting and consumption transactions without
	# presenting a game UI, capturing input or creating any persistent world.
	var hud := TestHud.new()
	if not hud.prepare():
		verify.call(false,"inventory initialization")
		hud.free()
		return
	hud.inventory_open = true
	hud.message = Label.new()
	hud.crafting_message = Label.new()
	hud.add_child(hud.message)
	hud.add_child(hud.crafting_message)
	var outputs: Array[int] = []
	var used: Array[int] = []
	hud.crafted.connect(func(item: int): outputs.append(item))
	hud.consumed.connect(func(item: int): used.append(item))
	hud.refresh()
	hud.craft_recipe(-1)
	verify.call(outputs.is_empty(),"denied crafting has no sound")
	verify.call(hud.inventory.grant_items(PackedInt64Array([201,3,102,2,229,1]),hud.state.revision).ok,"seed crafting items")
	hud.refresh()
	var recipe := -1
	for i in hud.Crafting.RECIPES.size():
		if hud.Crafting.RECIPES[i].outputs[0]==2: recipe = i
	hud.craft_recipe(recipe)
	verify.call(outputs==[2],"accepted hatchet craft announces the output")
	var apple := -1
	for i in hud.state.slots.size():
		if hud.state.slots[i].item==229: apple = i
	verify.call(apple>=0 and not hud.use_item(apple,hud.state.revision) and used.is_empty(),"full character refuses food quietly")
	hud.survival.advance(60000)
	var revision := int(hud.state.revision)
	verify.call(hud.use_item(apple,revision) and used==[229],"successful consumption announces the actual item")
	verify.call(not hud.use_item(apple,revision) and used==[229],"stale use has no second sound")
	var bag := hud.inventory
	var pickup := preload("res://addons/world_runtime/material_pickups.gd").new()
	root.add_child(pickup)
	var storage := preload("res://addons/world_runtime/world_persistence.gd").new()
	var collections: Array[RefCounted] = []
	pickup.item_collected.connect(func(owner: RefCounted): collections.append(owner))
	verify.call(pickup.prepare(storage,bag,false),"headless material stores")
	var id := pickup.spawn(101,Vector3.RIGHT)
	verify.call(id>0 and collections.is_empty(),"spawning is not a pickup")
	var denied := pickup.collect_near(Vector3.ZERO,bag,func(_p): return false)
	verify.call(not denied.ok and collections.is_empty(),"blocked pickup stays quiet")
	var accepted := pickup.collect_near(Vector3.ZERO,bag,func(_p): return true)
	verify.call(accepted.ok and collections==[bag],"material transaction announces its inventory once")
	pickup.free()
	var transfer := preload("res://addons/volumetric_water/lake_world.gd").new()
	var water := TestWater.new()
	transfer.water = water
	# Prevent publication work. Only the result gate is under test here.
	transfer._process_deadline = 1
	var transfers: Array[RefCounted] = []
	transfer.transferred_water.connect(func(owner: RefCounted): transfers.append(owner))
	for result in [{"ok":false},{"ok":false,"pending":true},{"ok":true,"pending":false}]:
		water.next = result
		transfer._transfer_bucket(Vector3.ZERO,Vector3.DOWN,false,bag,0,revision)
	verify.call(transfers==[bag],"only completed water transfers play")
	transfer.free()
	hud.free()
	# Exercise the real Audio page builders off tree. No display or input.
	var host := PageHost.new()
	var menu = host.session_menu
	host.add_child(menu)
	menu.content = VBoxContainer.new()
	menu.add_child(menu.content)
	menu.navigation["Graphics"] = Button.new()
	menu.add_child(menu.navigation["Graphics"])
	menu.built = true
	var adapter = preload("res://addons/stillwood/world.gd").new()
	host.add_child(adapter)
	adapter.game = host
	adapter.audio = adapter.Stage.new()
	adapter.add_child(adapter.audio)
	adapter.add_controls()
	var row: HBoxContainer = menu.pages["Audio"].get_child(-1)
	verify.call(row.get_child_count()==3 and not adapter._night and not adapter._rain,"ambience controls default off")
	row.get_child(1).button_pressed = true
	verify.call(adapter._night and not adapter._rain,"night preview independent")
	row.get_child(2).button_pressed = true
	row.get_child(1).button_pressed = false
	verify.call(not adapter._night and adapter._rain,"rain preview independent")
	host.free()

func check_bell(game: Node, adapter: Node, verify: Callable) -> void:
	const Blackridge = preload("res://addons/exploration/coal_mine.gd")
	var quests = preload("res://addons/player_runtime/quest_world.gd").new()
	quests.game = game
	game.add_child(quests)
	quests._mine = {"layout":Blackridge.ID,"origin":Vector3i.ZERO,"rotation":0,"residents":range(Blackridge.LAST_SHIFT_COUNT)}
	var probe = ClassDB.instantiate("NativeResourceUsage")
	var before := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var cpu: PackedInt64Array = probe.thread_work()
	var shift := Blackridge.Shift.new()
	game.add_child(shift)
	shift.prepare(quests._mine)
	quests._shift = shift
	adapter.prepare_shift_bell()
	var ready: PackedInt64Array = probe.thread_work()
	var point := Vector3(10,-6,50.5)
	var previous: Vector3 = adapter.audio.listener
	adapter.audio.listener = point
	var played: int = adapter.audio.played
	quests.ring_shift_bell(point,false)
	quests.ring_shift_bell(point,false)
	var done: PackedInt64Array = probe.thread_work()
	print("CHECK bell setup_cycles=",ready[0]-cpu[0]," contact_cycles=",done[0]-ready[0]," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," bytes=",OS.get_static_memory_usage()-before)
	verify.call(shift.last_ring>0,"mine gate rings the physical bell")
	adapter.audio.listener = previous
	var slot = adapter.audio._channels[adapter.audio.CLOSE]
	verify.call(adapter.audio.played==played+1 and slot.key=="shelter/bell" and slot.node.bus=="TerraForestEffects" and slot.node.global_position==shift.bell.global_position,"one spatial bell on Effects, including cooldown")
	adapter.audio.set_enabled(false)
	shift.last_ring = -10000
	quests.ring_shift_bell(point,false)
	verify.call(not slot.handle and adapter.audio.played==played+1 and shift.last_ring>0,"mute stops the chime while the physical bell still swings")
	adapter.audio.set_enabled(true)
	shift.queue_free()
	quests.free()
