extends SceneTree

var failures:=0
var checks:=0

class Game extends Node:
	var player_hud=preload("res://addons/player_runtime/player_hud.gd").new()
	var terrain:Dictionary={"world_ready":true,"pending_edit":false,"changed_since_save":false}
	var world_vehicle:Dictionary={"driving":false}
	var app_focused:=true
	var loading_active:=false
	var shutdown_requested:=false
	var fly:=false
	func _clear_motion()->void:pass

func check(passed:bool,label:String)->void:
	checks+=1
	print("PASS " if passed else "FAIL ",label)
	if not passed:failures+=1

func visible_count(grid:GridContainer)->int:
	var total:=0
	for button:Button in grid.buttons:
		if button.visible:total+=1
	return total

func _initialize()->void:run.call_deferred()

func click(button:Button,right:=false,shift:=false)->void:
	var pos:=button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new();motion.position=pos;root.push_input(motion,true)
	for pressed:bool in [true,false]:
		var event:=InputEventMouseButton.new()
		event.button_index=MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
		event.position=pos;event.shift_pressed=shift;event.pressed=pressed
		event.button_mask=(MOUSE_BUTTON_MASK_RIGHT if right else MOUSE_BUTTON_MASK_LEFT) if pressed else 0
		root.push_input(event,true)

func press_r(echo:=false,ctrl:=false)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=KEY_R;event.keycode=KEY_R
	event.pressed=true;event.echo=echo;event.ctrl_pressed=ctrl
	root.push_input(event,true)
	event.pressed=false;event.echo=false
	root.push_input(event,true)

func measure(ui:Node)->void:
	for count:int in [4,100,100]:
		var memory:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var start:=Time.get_ticks_usec()
		for i in count:ui.refresh()
		print("STORAGE_REFRESH cycles=",count," us=",Time.get_ticks_usec()-start," bytes_delta=",OS.get_static_memory_usage()-memory,
			" objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak_bytes=",OS.get_static_memory_peak_usage())

func run()->void:
	var game:=Game.new();root.add_child(game)
	game.player_hud.gameplay_construction=true;game.add_child(game.player_hud)
	var hud=game.player_hud
	hud.set_open(true)
	var split:Dictionary=hud.drag_data("player",5);split.count=7;hud.drop_stack("player",10,split)
	var last:Dictionary=hud.drag_data("player",4);last.count=1;hud.drop_stack("player",31,last)
	check(hud.inventory.snapshot().slots[10].item==102 and hud.inventory.snapshot().slots[31].item==101,"first and last backpack slots populated through normal transfers")
	var belt:Array=hud.inventory.snapshot().slots.slice(0,10).duplicate(true)
	hud.set_open(false)
	var store:RefCounted=ClassDB.instantiate("NativeContainerStore")
	check(store.configure(hud.inventory,16,8),"compact native storage configured")
	var ui=preload("res://addons/player_runtime/storage.gd").new()
	ui.prepare_external(game,store,func(_hit:Variant=null)->int:return 1);game.add_child(ui)
	var before:PackedByteArray=hud.capture_snapshot()
	check(ui.try_open(),"shared container screen opens")
	await process_frame;await process_frame
	var bar:GridContainer=ui.get("belt_list")
	var take:Button=ui.get("take_all_button")
	check(take!=null and take.is_visible_in_tree() and take.disabled and ui.storage_list.global_position.x<ui.player_list.global_position.x
		and not ui.quantity.is_visible_in_tree(),"storage is on the left with only Take All below the grids")
	check(bar!=null and visible_count(bar)==10 and bar.buttons[0].item_texture!=null,"storage includes a separate interactive ten-slot belt")
	if "--measure-storage" in OS.get_cmdline_user_args():measure(ui)
	check(visible_count(ui.player_list)==22 and visible_count(ui.storage_list)==8,"container screen shows 22 backpack slots and eight container slots")
	for index in 10:
		check(not ui.player_list.buttons[index].visible and ui.player_list.buttons[index].item_texture==null,"belt slot %d is neither displayed nor populated in backpack grid"%index)
	check(ui.player_list.buttons[10].slot==10 and ui.player_list.buttons[31].slot==31,"backpack buttons retain native source indices")
	check(ui.player_list.buttons[10].item_label.text=="Wood" and ui.player_list.buttons[10].count_label.text=="7","backpack wood is shown separately from matching wood on belt")
	check(ui.player_list.buttons[10].key_label.text=="1" and ui.player_list.buttons[31].key_label.text=="22","backpack labels count one through twenty-two")
	check(hud.capture_snapshot()==before,"opening filtered inventory never moves or deletes items")
	ui.refresh();ui.refresh()
	check(visible_count(ui.player_list)==22 and not ui.player_list.buttons[0].visible,"refresh never reveals the belt again")
	ui.player_list.select(0)
	check(ui.player_list.get_selected_items().is_empty() and ui.drag_data("player",0).is_empty(),"hidden belt slots cannot be selected or dragged from backpack")
	ui.player_list.select(10);ui.quantity.get_line_edit().text="3"
	check(ui.move_selected(true) and hud.inventory.snapshot().slots[10].count==4 and store.snapshot(1).slots[0].count==3,"deposit uses actual backpack slot ten rather than an offset belt slot")
	var carried:Dictionary=ui.drag_data("chest",0)
	before=hud.capture_snapshot()
	check(not ui.accepts_drag("player",0,carried),"backpack drag cannot target a hidden belt cell")
	ui.drop_stack("player",0,carried)
	check(hud.capture_snapshot()==before and store.snapshot(1).slots[0].count==3,"rejected hidden-cell drop preserves both stores")
	ui.drop_stack("player",11,ui.drag_data("chest",0))
	check(hud.inventory.snapshot().slots[11].item==102 and hud.inventory.snapshot().slots[11].count==3 and not store.has_contents(1),"container drag returns stack to exact visible backpack slot")
	check(hud.inventory.snapshot().slots.slice(0,10)==belt,"backpack transfers leave every toolbelt slot unchanged")
	ui.player_list.select(31)
	check(ui.player_list.get_selected_items()==PackedInt32Array([31]),"last backpack slot remains selectable")
	ui.close()
	var legacy:RefCounted=ClassDB.instantiate("NativeContainerStore");legacy.configure(hud.inventory,16,32)
	check(legacy.drag_slots(1,hud.inventory,false,true,31,31,1,hud.inventory.snapshot().revision,legacy.snapshot(1).store_revision).ok,"legacy overflow fixture created")
	check(store.restore_storage_snapshot(legacy.capture_storage_snapshot()) and ui.try_open(),"legacy container with high slot reopens")
	await process_frame;await process_frame
	check(root.get_visible_rect().encloses(ui.panel.get_global_rect()),"expanded legacy grid fits the screen")
	check(visible_count(ui.storage_list)==32 and ui.storage_list.buttons[31].item_label.text=="Brick","legacy container slot thirty-two is not mistaken for a player belt slot")
	ui.drop_stack("player",12,ui.drag_data("chest",31))
	check(hud.inventory.snapshot().slots[12].item==101 and visible_count(ui.storage_list)==8,"retrieving legacy overflow restores compact container display")
	check(visible_count(ui.player_list)==22 and hud.inventory.snapshot().slots.slice(0,10)==belt,"capacity changes never reveal or modify the toolbelt")
	check(store.seed_contents(1,PackedInt64Array([601,39])),"seed an odd stack of coins")
	ui.refresh();await process_frame
	click(ui.storage_list.buttons[0],false,true)
	check(not store.has_contents(1) and hud.inventory.snapshot().slots[13].count==39 and hud.inventory.snapshot().slots.slice(0,10)==belt,"Shift-click takes a full stack into the backpack without changing the belt")
	if bar!=null:
		click(ui.player_list.buttons[13],true);click(bar.buttons[9])
		check(hud.inventory.snapshot().slots[13].count==20 and hud.inventory.snapshot().slots[9].count==19,"right-click splits the odd stack onto the chosen belt slot")
		click(bar.buttons[9],false,true)
		check(store.snapshot(1).slots[0].count==19 and hud.inventory.snapshot().slots[9].count==0,"Shift-click stores a belt stack in one move")
		click(ui.storage_list.buttons[0],true);click(ui.player_list.buttons[13])
		check(store.snapshot(1).slots[0].count==10 and hud.inventory.snapshot().slots[13].count==29,"right-click takes half from the container into an existing stack")
		var stale:Dictionary=ui.drag_data("chest",0)
		ui.close();check(ui.try_open(),"reopen the same container")
		await process_frame
		before=hud.capture_snapshot()
		ui.drop_stack("player",15,stale)
		check(hud.capture_snapshot()==before and store.snapshot(1).slots[0].count==10,"closing a view cancels any in-flight stack")
		click(ui.storage_list.buttons[0],false,true)
		check(not store.has_contents(1) and hud.inventory.snapshot().slots[13].count==39,"quick take merges into the matching backpack stack before an empty slot")
		before=hud.capture_snapshot()
		check(store.seed_contents(1,PackedInt64Array([202,5,101,999])),"seed an unmatched stack followed by a partial fit")
		for i in range(10,32):
			if hud.inventory.snapshot().slots[i].count==0:
				check(hud.inventory.transfer(5,i,1,hud.inventory.get_revision()).ok,"fill unused pack cell "+str(i))
		ui.refresh()
		var full:PackedByteArray=hud.capture_snapshot()
		click(ui.storage_list.buttons[0],false,true)
		check(hud.capture_snapshot()==full and store.snapshot(1).slots[0].count==5 and "No room" in ui.message.text,"a full backpack leaves loot in the container and the empty belt alone")
		if take!=null:
			var full_belt:Array=hud.inventory.snapshot().slots.slice(0,10)
			click(take)
			var left:Dictionary=store.snapshot(1)
			check(left.slots[0].count==5 and left.slots[1].count==1 and hud.inventory.snapshot().slots[12].count==999
				and hud.inventory.snapshot().slots.slice(0,10)==full_belt,"Take All fills partial stacks and leaves overflow in storage without touching the belt")
			full=hud.capture_snapshot()
			click(take)
			check(hud.capture_snapshot()==full and store.snapshot(1).store_revision==left.store_revision,"a second Take All with no room changes neither inventory")
		check(hud.restore_snapshot(before),"restore the exact carried slots")
		if take!=null:
			ui.refresh()
			click(take)
			check(not store.has_contents(1) and take.disabled and hud.inventory.snapshot().slots[12].count==2
				and hud.inventory.snapshot().slots[14].count==5,"one click takes the remaining stacks when space opens up")
			check(store.seed_contents(1,PackedInt64Array([601,2])),"restock coins for the storage shortcut")
			ui.refresh()
			var field:=LineEdit.new()
			ui.add_child(field);field.grab_focus()
			press_r()
			check(field.has_focus() and store.has_contents(1),"typing R leaves the loot alone")
			field.free()
			press_r(true);press_r(false,true)
			check(store.has_contents(1) and hud.inventory.snapshot().slots[13].count==39,"repeat and Ctrl+R leave the loot alone")
			press_r()
			check(ui.opened and take.disabled and not store.has_contents(1) and hud.inventory.snapshot().slots[13].count==41
				and hud.inventory.snapshot().slots.slice(0,10)==belt,"R takes all into the backpack and leaves storage open")
			check(hud.restore_snapshot(before),"restore prior contents for split tests")
	ui.close()
	hud.set_open(true)
	await process_frame;await process_frame
	click(hud.slots[11],true);click(hud.slots[14])
	check(hud.inventory.snapshot().slots[11].count==2 and hud.inventory.snapshot().slots[14].count==1,"backpack split keeps the larger half at the source")
	var wood:int=hud.inventory.snapshot().slots[5].count
	click(hud.belt[5],true);click(hud.slots[15])
	check(hud.inventory.snapshot().slots[15].count==wood/2 and hud.inventory.snapshot().slots[5].count==wood-wood/2,"split directly from the normal toolbelt into the pack")
	before=hud.capture_snapshot()
	click(hud.belt[5],true)
	var cancel:=InputEventKey.new();cancel.physical_keycode=KEY_ESCAPE;cancel.pressed=true
	root.push_input(cancel,true)
	check(hud.inventory_open and not root.gui_is_dragging() and hud.capture_snapshot()==before,"Escape cancels a held half without dropping or closing the backpack")
	hud.set_open(false);game.free();await process_frame
	print("BACKPACK_STORAGE checks=",checks," failures=",failures)
	quit(1 if failures else 0)
