# SPDX-License-Identifier: 0BSD
# UI coordination only; picking, hinge state and storage mutations remain native.
extends RefCounted
const GroundCatalog=preload("res://addons/world_ecosystem/ground_catalog.gd")
var remaining:=0.0
func available(game: Node) -> bool:
	return game._on_foot_available() and not game.fly and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED and not game.session_menu.visible_ui()
func hit(game: Node) -> Dictionary:
	var origin: Vector3=game.camera.global_position
	return game.structures.blocks.raycast_scene(origin,origin-game.camera.global_basis.z*3.0,15,[game.player.get_rid()],true)
func describe(game: Node, target: Dictionary) -> String:
	var shared:bool=game.get("motion_driver")!=null
	if game.trader.aimed(target):return "E · Trade supplies"
	if game.get("quests")!=null and game.quests.rally.aimed(target):
		return "E · Start party quest" if shared else "E · Start quest / restore this location"
	if (not shared or game.corpse_loot.ui.shared_actions!=null) and game.corpse_loot.aimed_id(target)>0:return "E · Search zombie corpse"
	var pack_container: int=game.pack_storage.aimed_id(target)
	if pack_container>0: return game.pack_storage.prompt(pack_container)
	var chest:int=game.storage.aimed_id(target)
	if chest>0:return game.storage.prompt(chest)
	if shared:
		var door:Dictionary=game.doors.aimed(target)
		if not door.is_empty():
			if game.doors.lock_for(door.type.collection,door.identity)!=null:return "E · Unlock reinforced door (lockpick)"
			return "E · Open or close door"
	else:
		var door_hint: String=game.doors.describe(target)
		if not door_hint.is_empty():return door_hint
	var loose:=loose_target(game,target)
	if loose.get("kind")=="pickup":return "E · Pick up "+game.pickups.item_name(loose.item)
	if loose.get("kind")=="ground":
		if loose.hit.get("large",false) or not GroundCatalog.WORLD_HINTS[loose.hit.species]:return ""
		var name: String=GroundCatalog.NAMES[loose.hit.species]
		return "E · "+("Collect " if game.construction_inventory.gameplay else "Remove ")+name
	if not shared and game.world_vehicle.candidate(game)>0:return "E · Enter vehicle  /  Hold E · Vehicle actions"
	return ""
func ground_target(game: Node,target: Dictionary) -> Dictionary:
	if not game.ground_enabled:return {"ok":false}
	var origin: Vector3=game.camera.global_position
	var endpoint:Vector3=origin-game.camera.global_basis.z*2.5
	return game.ground_interaction.pickup_probe(origin,endpoint,target) if game.construction_inventory.gameplay else game.ground_interaction.collection_probe(origin,endpoint,target)
func pickup_end(game: Node,target: Dictionary) -> Vector3:
	var origin: Vector3=game.camera.global_position
	var endpoint: Vector3=origin-game.camera.global_basis.z*2.5
	return target.position if not target.is_empty() and origin.distance_squared_to(target.position)<origin.distance_squared_to(endpoint) else endpoint
func loose_target(game: Node,target: Dictionary) -> Dictionary:
	var ground:=ground_target(game,target)
	if ground.ok:ground.kind="ground"
	if game.pickups==null:return ground
	var origin: Vector3=game.camera.global_position
	var pickup: Dictionary=game.pickups.aimed(origin,pickup_end(game,target),game._pickup_reachable)
	if pickup.ok and (not ground.ok or origin.distance_squared_to(pickup.position)<origin.distance_squared_to(ground.hit.position)):
		pickup.kind="pickup";return pickup
	return ground
func update(game: Node, delta: float) -> void:
	if not available(game):
		remaining=0.0;game.player_hud.show_interaction_hint("");return
	remaining-=delta
	if remaining>0.0:return
	# One native scene ray at most every 100 ms, never a catch-up loop.
	remaining=0.1
	var hint:=describe(game,hit(game))
	game.player_hud.show_interaction_hint(hint)
func collected(game: Node) -> void:
	# A refill equips through the belt. A second gesture would interrupt its draw.
	var previous:int=game.equipped_tool
	game.player_hud.refresh()
	if game.equipped_tool==previous:game.tool_view.reach_for(true)

func interact(game: Node) -> bool:
	if not available(game):return false
	# Re-pick at the input event: the presentation cache is never authoritative.
	var target:=hit(game)
	if game.quests.rally.try_interact(target):remaining=0.0;return true
	var handled: bool=game.trader.try_open(target) or game.corpse_loot.ui.try_open(target) or game.storage.try_open(target) or game.pack_storage.try_open(target)
	if not handled and game.doors.try_interact(target):
		handled=true
		game.tool_view.reach_for(false)
	var loose: Dictionary={} if handled else loose_target(game,target)
	if not handled and loose.get("kind")=="pickup":
		var result: Dictionary=game.pickups.collect_aimed(game.camera.global_position,pickup_end(game,target),game.player_hud.inventory,game._pickup_reachable)
		if result.ok:collected(game)
		game._show_lake_notice(result.reason);handled=true
	if not handled and loose.get("kind")=="ground":
		var origin: Vector3=game.camera.global_position
		var result: Dictionary=game.ground_interaction.collect(origin,origin-game.camera.global_basis.z*2.5,game.player_hud.inventory,game.construction_inventory.gameplay,target)
		if result.ok:
			game.world_attack.durability.forget("cover:%d"%result.id)
			collected(game)
		game._show_lake_notice(result.reason)
		handled=true
	remaining=0.0
	return handled
