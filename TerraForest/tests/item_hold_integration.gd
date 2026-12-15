# SPDX-License-Identifier: 0BSD
extends "res://tests/pickaxe_side_strike.gd"
class ClientScene extends Node:
	var player_hud:={"active_slot":3}
	var equipped_tool:=101
	var tool_view:Node3D
	var notices:=0
	func _show_lake_notice(_text:String)->void:notices+=1

class ClientActions extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var scene:Node
	var response:Dictionary
	func _context()->RefCounted:return self
	func submit_action(_handler:Callable,_arguments:Array,_domain:StringName=&"gameplay")->Dictionary:return response
	func finish(request:int,result:Dictionary)->void:
		_world_requests[request]=true
		_receipt(request,result)

func placement_feedback(tools:Node3D)->void:
	var client:=ClientActions.new()
	var scene:=ClientScene.new()
	scene.tool_view=tools
	client.scene=scene
	tools.equip(101)
	var view:Node3D=tools.human
	client.finish(10,{"ok":false})
	check(not view.placement_active,"a refused build keeps the hand idle")
	var block:={"ok":true,"placement_slot":3,"placement_item":101}
	client.finish(11,block)
	check(scene.notices==2 and view.placement_active,"a paid block starts placement without swallowing the ordinary notice")
	view._process(1)
	scene.equipped_tool=701
	tools.equip(701)
	client.finish(12,{"ok":false})
	check(not view.placement_active and client._world_requests.is_empty(),"a refused object clears its pending selection without pointing")
	var table:={"ok":true,"placement_slot":3,"placement_item":701}
	scene.equipped_tool=205
	tools.equip(205)
	view._process(1)
	client.finish(13,table)
	client.finish(14,block)
	check(not view.placement_active and view.held_item.visible,"late object and block receipts leave newly selected grass in hand")
	scene.equipped_tool=0
	scene.player_hud.active_slot=-1
	tools.equip(0)
	client.finish(15,table)
	check(view.placement_active,"a paid object still points if the inventory cleared first")
	view._process(1)
	scene.equipped_tool=501
	scene.player_hud.active_slot=3
	tools.equip(501)
	client.response={"ok":true,"pending":true,"request":16}
	client.vehicle_from_controls(0,3,1)
	check(not view.placement_active,"a pending vehicle request leaves the hand idle")
	var deployed:={"ok":true,"placement_slot":3,"placement_item":501}
	client._receipt(16,deployed)
	check(view.placement_active,"a confirmed guest vehicle placement plays the gesture")
	view._process(1)
	client.response=deployed
	client.vehicle_from_controls(0,3,1)
	check(view.placement_active,"a host vehicle placement plays the same gesture immediately")
	view._process(1)
	scene.free()

func run()->void:
	var body:=CharacterBody3D.new();root.add_child(body)
	var tools:=preload("res://addons/player_runtime/tool_view.gd").new();root.add_child(tools);tools.set_process(false)
	var view:Node3D=tools.human;view.set_process(false);view.body=body
	var ends:Array=[];view.item_use_finished.connect(func(identity:int,cancelled:bool):ends.append([identity,cancelled]))
	for item in [214,215,216,217,218,219,229,201,205,601,9001]:
		tools.equip(item)
		check(view.held_item.visible and view.held_item.mesh!=null and view.active_clip=="FP_Item_Equip","owned/future item %d appears during its keyed equip"%item)
		check(view.body_mesh.mesh==view.unarmed_body_mesh and tools.attack_profile().is_empty(),"generic item %d uses repaired hands without becoming a weapon"%item)
		check(not tools.begin_item_use(item),"item %d cannot use before equip finishes"%item)
		view._process(.6)
		check(view.active_clip=="FP_Item_Hold" and tools.begin_item_use(item),"item %d holds and starts one use gesture"%item)
		check(not tools.begin_item_use(item+1),"item %d cannot restart its active gesture"%item)
		view._process(.65);check(view.item_use_identity==item,"item %d stays in the hand during use"%item)
		view._process(.8);check(ends[-1]==[item,false] and view.item_use_identity==0,"item %d emits one completed gesture"%item)
	tools.equip(218);view._process(.6);check(tools.begin_item_use(991),"cancellable item-use begins")
	tools.equip(6);view._process(2)
	check(ends[-1]==[991,true] and not view.held_item.visible and view.torch_effects.burning,"switch to torch cancels generic use and hides its object")
	tools.equip(0);check(not view.held_item.visible,"empty hand has no fallback object")
	for item:int in [101,102,103,104,701,222,501]:
		tools.equip(item)
		check(view.current==item and not view.held_item.visible and view.active_clip=="FP_Unarmed_Idle","placement selection keeps the hand free %d"%item)
		check(not tools.begin_item_use(992) and tools.attack_profile().is_empty() and view.swing_profile().is_empty(),"placement cannot start item use or a punch %d"%item)
		check(tools.place() and view.active_clip=="FP_Place_Relaxed" and not view.held_item.visible,"placement uses the existing empty-hand gesture %d"%item)
		view._process(.2)
		check(not tools.place(),"an active placement does not restart")
		tools.equip(0)
		check(view.placement_active,"spending the last object keeps its gesture")
		view._process(1.0)
		check(not view.placement_active and view.active_clip=="FP_Unarmed_Idle","placement finishes with the hand free")
	placement_feedback(tools)
	tools.equip(701);tools.place();tools.equip(205)
	check(not view.placement_active and view.held_item.visible and view.active_clip=="FP_Item_Equip","switching to grass cancels placement and equips the clump")
	tools.equip(218);view._process(.6);body.velocity=Vector3(0,0,5.5);view.set_third_person(true);view._process(.1)
	check(view.active_clip=="FP_Item_Walk","third-person item carry preserves existing leg locomotion")
	view.crouched=true;view._process(.1);check(view.active_clip=="FP_Item_Crouch","third-person crouch retains the held object")
	tools.free();body.free();print("ITEM_HOLD_INTEGRATION checks=",checks," failures=",failures);quit(1 if failures else 0)
