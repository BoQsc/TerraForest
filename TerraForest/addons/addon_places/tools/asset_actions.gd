# SPDX-License-Identifier: 0BSD
extends RefCounted
## Run only in the Places runner's disposable private world. Use actual ray
## targets, equipped inventory slots and the normal mutation/salvage path.
const Action=preload("res://addons/player_runtime/world_action_context.gd")
const Review=preload("site_review.gd")

static func use_tool(actor:RefCounted,item:int)->bool:
	var inventory:Dictionary=actor.inventory.snapshot()
	for slot in mini(10,inventory.slots.size()):
		if inventory.slots[slot].item==item and inventory.slots[slot].count>0:
			actor.item=item
			actor.active_slot=slot
			actor.repairing=item==3
			return true
	return false

static func amount(actor:RefCounted,item:int)->int:
	var count:=0
	for slot:Dictionary in actor.inventory.snapshot().slots:
		if slot.item==item:count+=slot.count
	return count

static func exercise(walk:RefCounted,edit:Dictionary)->bool:
	var game:Node=walk.game
	var attack:RefCounted=game.world_attack
	var actor:RefCounted=Action.local(game)
	var point:Vector3=walk.frame*Review.point(edit.aim)
	actor.origin=game.player.global_position+Vector3.UP*1.52
	actor.direction=actor.origin.direction_to(point)
	var key:String=walk.entry.key+"/"+edit.model+"/v1"
	game.app_focused=true
	if not walk.check(game._model_edit_available() and use_tool(actor,1),"on-foot pickaxe"):return false
	var t:Dictionary=attack.target(actor)
	if not walk.check(t.get("kind")=="model" and t.get("asset")==key,
			"tool ray at "+str(point)+" got "+str(t.get("key","miss"))):return false
	var health:RefCounted=attack.durability
	var model:Node3D=t.collection
	var id:int=t.id
	var total:int=model.get_ids().size()
	var definition:Dictionary=game.structures.object_definitions[key]
	var salvage:PackedInt64Array=preload("res://addons/structures/object_catalog.gd").recipe(definition.salvage)
	if not walk.check(salvage.size()==2 and health.damage(t.key,t.health)==0,"undamaged authored prop"):return false
	var before:=amount(actor,salvage[0])
	if not walk.check(attack.apply_target(t,actor) and not t.destroyed,"damage "+key):return false
	var lost:int=health.damage(t.key,t.health)
	if not walk.check(lost>0 and use_tool(actor,3),"repair tool and visible wear"):return false
	var repairs:=0
	while repairs<8 and health.damage(t.key,t.health)>0:
		var aimed:Dictionary=attack.target(actor)
		if not walk.check(aimed.get("key")==t.key and attack.repair_target(aimed,actor),"repair "+key):return false
		repairs+=1
	if not walk.check(health.damage(t.key,t.health)==0 and amount(actor,salvage[0])==before,
			"repair restored durability without salvage"):return false
	var result:={"asset":key,"id":id,"lost":lost,"repairs":repairs,"maximum":t.health,"damage_key":t.key,
			"aim":str(point),"range":actor.origin.distance_to(point),"wear":t.material}
	walk.report.repaired=result
	if not edit.get("destroy",false):return true
	if not walk.check(use_tool(actor,1),"pickaxe for removal"):return false
	var strikes:=0
	for i in 64:
		await walk.tree.physics_frame
		game.app_focused=true
		var hit:Dictionary=attack.target(actor)
		if not walk.check(hit.get("key")==t.key and attack.apply_target(hit,actor),"pickaxe removal "+key):return false
		strikes+=1
		if hit.destroyed:break
	var gain:=amount(actor,salvage[0])-before
	result.merge({"strikes":strikes,"salvage":gain,"item":salvage[0],"inventory":before+gain})
	if not walk.check(model.get_instance(id).is_empty() and model.get_ids().size()==total-1
			and gain==salvage[1] and health.damage(t.key,t.health)==0,
			"one removal, one salvage "+str(result)):return false
	if not walk.check(walk.report.loaded.get(key,0)==total,"target population before removal"):return false
	walk.report.after_edit=walk.report.loaded.duplicate()
	walk.report.after_edit[key]-=1
	walk.report.removed=result
	for i in 6:await walk.tree.physics_frame
	return walk.check(attack.target(actor).get("key")!=t.key,"removed collider no longer targetable")

static func restored(flow:RefCounted,proof:Dictionary)->bool:
	var actor:RefCounted=Action.local(flow.game)
	var batch:Node3D=flow.game.structures.model(proof.asset)
	if not flow.check(batch!=null and batch.get_instance(int(proof.id)).is_empty()
			and amount(actor,int(proof.item))==int(proof.inventory)
			and flow.game.world_attack.durability.damage(proof.damage_key,int(proof.maximum))==0,
			"saved edit and salvage on Last World"):return false
	flow.report.removed=proof
	return true
