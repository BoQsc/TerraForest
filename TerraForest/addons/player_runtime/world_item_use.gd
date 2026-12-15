# SPDX-License-Identifier: 0BSD
extends RefCounted
## Animation owns the gesture; native survival/inventory owns the one transaction.
var game:Node
var sequence:=0
var pending:Dictionary={}
func prepare(host:Node)->void:
	game=host;game.tool_view.item_use_allowed=can_continue
	game.tool_view.human.item_use_finished.connect(finish)
func begin()->bool:
	if not pending.is_empty() or not available():return false
	var hud=game.player_hud;var slot:int=hud.active_slot
	var state:Dictionary=hud.inventory.snapshot()
	if slot<0 or slot>=state.slots.size():return false
	var row:Dictionary=state.slots[slot]
	var shared:bool=game.get("motion_driver")!=null
	if shared and not hud.use_request.is_valid():return false
	# These actions receive only a read-only world query. Inventory mutations
	# still go through the bound session request and its revision checks.
	var addon:bool=hud.addon_catalog!=null and hud.addon_catalog.can_use(row.item)
	if row.item!=game.equipped_tool or row.count<1 or (not addon and not hud.Consumables.ITEMS.has(row.item)):return false
	# Preserve the existing full-food refusal without an apparent eating gesture.
	var condition:Dictionary=hud.survival.snapshot()
	if not addon and hud.Consumables.ITEMS[row.item].food>0 and condition.food_ms>=condition.food_max_ms:
		hud.use_item(slot,state.revision);game._show_lake_notice(hud.message.text.get_slice("\n",0));return false
	sequence+=1
	pending={"identity":sequence,"item":row.item,"slot":slot,"revision":state.revision,"epoch":game.terrain.epoch,"addon":addon,"binding":hud.use_request}
	# A click immediately after scrolling onto a consumable can arrive while
	# the hand is still raising it. Keep one intent tied to this exact slot.
	var human:Node=game.tool_view.human
	if shared and human.current==row.item and human.action_remaining>0 and human.active_clip=="FP_Item_Equip":
		pending.waiting_equip=true
		return true
	if not game.tool_view.begin_item_use(sequence):pending={};return false
	return true
func advance_equip()->void:
	if not pending.has("waiting_equip"):return
	# Wait on the actual equip clip. Slow renders can spend over a second on
	# the first frame, while the animation clock has barely advanced.
	var human:Node=game.tool_view.human
	if not can_continue() or human.current!=pending.item:pending={};return
	if human.action_remaining>0:
		if human.active_clip!="FP_Item_Equip":pending={}
		return
	pending.erase("waiting_equip")
	if not game.tool_view.begin_item_use(pending.identity):pending={}
func available()->bool:
	return not game.session_menu.developer and not game.session_menu.visible_ui() and not game.player_hud.inventory_open and not game.storage.opened and not game.player_life.dead and game._model_edit_available() and Input.mouse_mode==Input.MOUSE_MODE_CAPTURED
func can_continue()->bool:
	if pending.is_empty() or not available() or game.terrain.epoch!=pending.epoch or game.equipped_tool!=pending.item or game.player_hud.active_slot!=pending.slot:return false
	if pending.binding!=game.player_hud.use_request:return false
	var state:Dictionary=game.player_hud.inventory.snapshot()
	if pending.addon and (game.player_hud.addon_catalog==null or not game.player_hud.addon_catalog.can_use(pending.item)):return false
	return state.revision==pending.revision and state.slots[pending.slot].item==pending.item and state.slots[pending.slot].count>0
func cancel()->void:
	if pending.has("waiting_equip"):pending={};return
	if not pending.is_empty():game.tool_view.human.cancel_item_use()
func finish(identity:int,cancelled:bool)->void:
	if pending.is_empty() or pending.identity!=identity:return
	var commit:=not cancelled and can_continue();var request:=pending;pending={}
	if commit:
		if request.addon:
			var from:Vector3=game.camera.global_position;var result:Dictionary=game.player_hud.addon_catalog.use(request.item,game.package_context.queries,from,from-game.camera.global_basis.z*8.0)
			game._show_lake_notice(result.get("reason","Tool unavailable"));return
		game.player_hud.use_item(request.slot,request.revision)
		game._show_lake_notice(game.player_hud.message.text.get_slice("\n",0))
