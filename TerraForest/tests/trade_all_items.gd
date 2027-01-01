# SPDX-License-Identifier: 0BSD
extends SceneTree
const Trade=preload("res://addons/player_runtime/trader_inventory.gd")
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	root.set_flag(Window.FLAG_NO_FOCUS,true)
	run.call_deferred()
func row_for(list,item:int)->int:
	for row in list.item_count:
		if int(list.get_item_metadata(row))==item:return row
	return -1
func run()->void:
	var hud=preload("res://addons/player_runtime/player_hud.gd").new()
	root.add_child(hud)
	hud.inventory_open=true;hud.enabled=false
	var player:RefCounted=hud.inventory
	check(Trade.count(Trade.new(false).stock,230)==0,"old stock without bottles stays valid")
	var trader=Trade.new()
	var ui=preload("res://addons/player_runtime/trader_panel.gd").create()
	root.add_child(ui);ui.hud=hud
	check(ui.has_signal("looking")==("--original-trader" not in OS.get_cmdline_user_args()),"ordinary launch selects the illustrated panel unless explicitly disabled")
	ui.closed.connect(func():hud.inventory_open=false;hud.enabled=true;hud.refresh())
	check(ui.open_for(trader,player,func():return true),"two-list shop opens")
	check(ui.choice_panel.visible and ui.choice_quest.visible and ui.choice_trade.visible and not ui.trade_panel.visible and not ui.quest_panel.visible,"E opens the Quests/Trading choice first")
	ui.select_mode("Trade")
	check(ui.trade_panel.visible and not ui.choice_panel.visible,"Trading opens from the choice screen")
	check(ui.backdrop.mouse_filter==Control.MOUSE_FILTER_IGNORE,"trade backdrop leaves toolbar input reachable")
	if ui.has_signal("looking"):
		await process_frame
		await process_frame
		var view:Vector2=root.get_visible_rect().size
		check(ui.panel.get_global_rect().size.x<view.x*.5 and ui.panel.get_global_rect().end.y<view.y-120,"counter leaves the center and toolbelt open")
		var swap:=InputEventKey.new();swap.physical_keycode=KEY_F;swap.pressed=true
		ui._input(swap)
		check(ui.panel.get_global_rect().end.x<view.x*.5,"switching sides keeps the center clear")
		var peek:=InputEventKey.new();peek.physical_keycode=KEY_SPACE;peek.pressed=true
		ui._input(peek)
		check(not ui.panel.visible and ui.opened,"looking around hides the counter without closing it")
		peek.pressed=false;ui._input(peek)
		check(ui.panel.visible and ui.trade_panel.visible,"releasing Space returns to trade")
		ui.sell_tab.pressed.emit()
		check(ui.selling.visible and not ui.rows.visible and ui.sell_button.visible,"sell side shows only the player's items")
		ui.buy_tab.pressed.emit()
		check(ui.art.sprites.size()==16 and ui.art.paper and ui.art.contours and ui.art.action,"published trader illustrations and receipt are available")
		var bean:=row_for(ui.rows,217)
		ui.rows.activate(bean)
		check(ui.art.illustration(217,null)==ui.art.sprites[4] and ui.art.illustration(101,ui.rows.entries[0].icon)==ui.rows.entries[0].icon,"illustrated and inventory fallback roles")
		check(ui.title.text=="TINNED BEANS" and ui.description.text.contains("35%") and ui.price_labels[true].text=="12","receipt uses actual item effect and price")
		var find:=InputEventKey.new();find.physical_keycode=KEY_SLASH;find.pressed=true
		ui._input(find)
		check(ui.search.is_visible_in_tree() and ui.search.has_focus(),"slash exposes supply search")
		ui.search.text="zz_no_matches";ui.refresh()
		check(ui.rows.item_count==0 and ui.buy_button.disabled,"an empty search cannot commit a trade")
		var back:=InputEventKey.new();back.physical_keycode=KEY_ESCAPE;back.pressed=true
		ui._input(back)
		check(ui.search.text.is_empty() and not ui.search.visible and ui.rows.item_count==Trade.GOODS.size(),"search dismissal restores all offers")
		ui._input(back)
		check(ui.choice_panel.visible and ui.opened,"Esc returns to services before leaving the shop")
		ui.select_mode("Rides")
		check(ui.travel.visible and not ui.reserve.visible,"no invented journey when the road service is absent")
		ui.select_mode("Trade")
	hud.equip_inventory(1)
	check(hud.active_slot==1,"toolbar selection remains functional while trading")
	check(hud.layer==hud.DRAG_LAYER and hud.layer>ui.layer,"toolbar HUD is above the trader UI while trading")
	hud.raise_drag_layer()
	check(hud.layer==hud.DRAG_LAYER and hud.layer>ui.layer,"toolbelt drag preview is raised above the trader UI")
	hud.restore_drag_layer()
	check(hud.layer==hud.DRAG_LAYER,"toolbar remains above the trader UI after drag")
	check(ui.rows.item_count==Trade.GOODS.size(),"every market item type is listed even with no stock")
	check(int(ui.rows.get_item_metadata(0))==101,"existing listing order remains stable")
	var ranger:=row_for(ui.rows,8)
	check(ranger>=0 and ui.rows.get_item_text(ranger)=="Ranger assault rifle","zero-stock weapon remains visible")
	var shown:=true
	for id:int in Trade.GOODS:shown=shown and (Trade.price(id,true)>0 and Trade.price(id,false)>0 and Trade.name_of(id)!="Item %d"%id)
	check(shown,"every item type has a name and both prices")
	var player_rows:=0
	for id:int in [1,2,3,4,401]:player_rows+=int(row_for(ui.selling,id)>=0)
	check(player_rows==5,"all owned toolbelt and bucket types appear in Your items")
	var last:int=ui.rows.item_count-1
	check(row_for(ui.rows,501)==last-2 and row_for(ui.rows,229)==last-1 and row_for(ui.rows,230)==last,
		"vehicle, apple and bottle are visible in catalog order")
	await process_frame
	await process_frame
	ui.rows.get_v_scroll_bar().value=120
	var stock_scroll:float=ui.rows.get_v_scroll_bar().value
	var coins:=Trade.count(player,Trade.CURRENCY)
	var stock_tool:=Trade.count(trader.stock,1)
	var sale:Dictionary=hud.drag_data("player",0)
	check(not sale.is_empty() and ui.accepts_belt_drop("merchant",sale),"toolbelt tool is accepted by Trader stock")
	check(hud.accepts_drag("player",1,sale),"toolbar remains a drop target while trading")
	ui.drop_belt("merchant",sale)
	await process_frame
	await process_frame
	check(absf(ui.rows.get_v_scroll_bar().value-stock_scroll)<1.0,"sale preserves trader stock scroll")
	check(Trade.count(player,1)==0 and Trade.count(trader.stock,1)==stock_tool+1 and Trade.count(player,Trade.CURRENCY)==coins+Trade.price(1,false),"toolbelt tool sells with its quote and reaches finite stock")
	var move:Dictionary=hud.drag_data("player",1)
	check(not move.is_empty() and ui.accepts_belt_drop("player",move),"toolbelt item is accepted by Your items")
	ui.drop_belt("player",move)
	var in_backpack:=false
	for index in range(10,32):
		if int(player.snapshot().slots[index].item)==2:in_backpack=true
	check(in_backpack and int(player.snapshot().slots[1].count)==0 and Trade.count(player,2)==1,"toolbelt drag moves the stack into the backpack")
	player.grant(Trade.CURRENCY,100,player.snapshot().revision)
	ui.refresh()
	var buy_row:=row_for(ui.rows,1)
	ui.rows.select(buy_row)
	var before_buy:=Trade.count(player,Trade.CURRENCY)
	ui.exchange(true)
	check(Trade.count(player,1)==1 and Trade.count(trader.stock,1)==stock_tool and Trade.count(player,Trade.CURRENCY)==before_buy-Trade.price(1,true),"tool can be bought back from finite stock")
	var drink_row:=row_for(ui.rows,230)
	check(drink_row>=0 and Trade.count(trader.stock,230)==10,"fresh merchant lists water bottles")
	if drink_row>=0:
		var purse:=Trade.count(player,Trade.CURRENCY)
		ui.rows.select(drink_row)
		ui.exchange(true)
		check(Trade.count(trader.stock,230)==9 and Trade.count(player,230)==1,"one bottle changes inventory")
		check(Trade.count(player,Trade.CURRENCY)==purse-Trade.price(230,true),"bottle uses the listed price")
	if ui.has_signal("looking"):
		var wallet:=Trade.count(player,Trade.CURRENCY)
		var wood:=Trade.count(player,102)
		ui.rows.activate(row_for(ui.rows,102))
		ui.quantity.value=3
		for frame in 3:await process_frame
		var offer:Dictionary=ui.drag_offer("merchant",ui.rows.selected)
		ui.rows.force_drag(offer,Label.new())
		await process_frame
		var target:Vector2=ui.buy_button.get_global_rect().get_center()
		var motion:=InputEventMouseMotion.new();motion.position=target;motion.global_position=target
		motion.button_mask=MOUSE_BUTTON_MASK_LEFT;root.push_input(motion,true)
		print("COUNTER_DRAG active=",root.gui_is_dragging()," target=",target," hovered=",root.gui_get_hovered_control()," accepts=",ui.accepts_drop("player",offer)," item=",offer.get("item")," quantity=",offer.get("quantity"))
		await process_frame
		var release:=InputEventMouseButton.new()
		release.position=target;release.global_position=target;release.button_index=MOUSE_BUTTON_LEFT
		root.push_input(release,true)
		for frame in 3:await process_frame
		check(Trade.count(player,102)==wood+3 and Trade.count(player,601)==wallet-12,"dragging to Buy exchanges the displayed quantity")
		ui.sell_tab.pressed.emit()
		ui.selling.activate(row_for(ui.selling,1))
		check(ui.quantity.value==1 and not ui.quantity.editable,"a tool can only be sold individually")
		ui.selling.activate(row_for(ui.selling,102))
		check(ui.quantity.value==3 and ui.quantity.get_line_edit().text=="3","the quantity returns after viewing a single tool")
		check(ui.selection_info.text.contains(str(wallet-6)),"Sell previews the correct remaining purse")
		ui.sell_button.pressed.emit()
		check(Trade.count(player,102)==wood and Trade.count(player,601)==wallet-6,"Sell returns the same goods for the bid")
		ui.drop_offer("player",offer)
		check(Trade.count(player,102)==wood and Trade.count(player,601)==wallet-6,"stale drag cannot repeat the purchase")
	var tab_event:=InputEventKey.new();tab_event.physical_keycode=KEY_TAB;tab_event.pressed=true
	ui._input(tab_event)
	check(not ui.opened and not hud.inventory_open and not hud.modal.visible,"Tab closes trader without opening backpack")
	check(hud.layer==hud.UI_LAYER,"toolbar returns below the trader UI after close")
	ui.free();hud.free();await process_frame
	print("TRADE_ALL_ITEMS checks=",checks," failures=",failures);quit(1 if failures else 0)
