# SPDX-License-Identifier: 0BSD
extends RefCounted
## Actual operation owners and aim. Optional local presentation stays separate
## from native inventory, progression, overflow and world mutation ownership.
const ItemCatalog=preload("item_catalog.gd")
var world:Node
var body:CharacterBody3D
var inventory:RefCounted
var progression:RefCounted
var reward_inbox:RefCounted
var survival:RefCounted
var origin:=Vector3.ZERO
var direction:=Vector3.FORWARD
var previous_dig:Dictionary={}
var active_slot:=-1
var item:=0
var repairing:=false
var profile:=0
var hud:Node
var message:=""
var feedback:Dictionary={}
const CATALOG=ItemCatalog.CATALOG
func continues_dig(point:Vector3)->bool:
	return item==1 and not previous_dig.is_empty() and direction.dot(previous_dig.direction)>.995 and origin.distance_to(previous_dig.origin)<.4 and point.distance_to(previous_dig.point)<1.5
static func local(game:Node)->RefCounted:
	var result=load("res://addons/player_runtime/world_action_context.gd").new()
	result.world=game;result.body=game.player;result.hud=game.player_hud
	result.inventory=game.player_hud.inventory;result.progression=game.player_hud.progression;result.reward_inbox=game.player_hud.reward_inbox;result.survival=game.player_hud.survival
	result.active_slot=game.player_hud.active_slot;result.item=game.equipped_tool
	result.origin=game.camera.global_position;result.direction=-game.camera.global_basis.z
	return result
static func from_actor(state:Dictionary,slot:int)->RefCounted:
	if not state.get("ok",false) or slot< -1 or slot>=32:return null
	var snapshot:Dictionary=state.inventory.snapshot()
	var result=load("res://addons/player_runtime/world_action_context.gd").new()
	result.world=state.world;result.body=state.body;result.inventory=state.inventory;result.progression=state.progression;result.reward_inbox=state.rewards
	result.survival=state.get("survival");result.origin=state.origin;result.direction=state.direction
	result.active_slot=slot;result.item=snapshot.slots[slot].item if slot>=0 and snapshot.slots[slot].count>0 else 0;result.profile=state.profile
	return result
func notice(text:String)->void:
	message=text
	if hud!=null:world._show_lake_notice(text)
func refresh()->void:
	if hud!=null:hud.refresh()
func deliver_rewards()->int:
	if hud!=null:return hud.deliver_mining_rewards()
	if inventory==null or reward_inbox==null:return 0
	var result:Dictionary=reward_inbox.claim_available(inventory,inventory.snapshot().revision)
	return int(result.get("delivered",0)) if result.ok else 0
func skill_damage(skill:int,base:int)->int:
	if hud!=null:return hud.skill_damage(skill,base)
	var result:int=progression.scale_action(skill,base) if progression!=null else base
	return survival.scale_damage(result) if survival!=null else result
func award_experience(amount:int)->int:
	if hud!=null:return hud.award_experience(amount)
	if progression==null or amount<=0:return 0
	var scaled:int=survival.scale_experience(amount) if survival!=null else amount
	var result:Dictionary=progression.award(scaled,progression.snapshot().revision)
	if result.ok:feedback["experience"]=int(feedback.get("experience",0))+int(result.gained)
	return int(result.gained) if result.ok else 0
func show_target_damage(title:String,remaining:int,maximum:int)->void:
	feedback.merge({"target":title,"remaining":remaining,"maximum":maximum},true)
	if hud!=null:hud.show_target_damage(title,remaining,maximum)
func show_zombie_hit(part:String,health:int,maximum:int,limb:float,limb_maximum:float,missing:bool)->void:
	feedback.merge({"target":"Zombie · "+part,"remaining":clampi(health,0,maximum),"maximum":maximum},true)
	if hud!=null:
		hud.target_changed.emit(feedback.target, feedback.remaining, maximum)
		if hud.damage_feedback!=null:hud.damage_feedback.show_zombie_hit(part,health,maximum,limb,limb_maximum,missing)
