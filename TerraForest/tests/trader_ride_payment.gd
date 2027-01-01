# SPDX-License-Identifier: 0BSD
extends SceneTree
var checks:=0
var failures:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func wallet()->RefCounted:
	var result:RefCounted=ClassDB.instantiate("NativePlayerInventory");result.register_item(601,1000);result.register_item(201,999);return result
func amount(inventory:RefCounted)->int:
	var total:=0
	for slot:Dictionary in inventory.snapshot().slots:
		if slot.item==601:total+=slot.count
	return total
func pay(a:RefCounted,b:RefCounted,n:int)->Dictionary:return a.transfer_items_to(b,PackedInt64Array([601,n]),a.snapshot().revision,b.snapshot().revision)
class Trip extends "res://addons/player_runtime/trader_ride.gd":
	func _probe(_boarding:bool=false,_rider:CharacterBody3D=null)->void:
		probe_ready=true;probe_clear=true
	func expedition_offer(_entry:Dictionary)->Dictionary:
		var offer:Dictionary=destinations()[0]
		offer.fare=0;offer.id=0;offer.title="Coal mine"
		return offer
	func destinations()->Array:
		var points:=PackedVector3Array([Vector3(10,10,10),Vector3(10,10,20)])
		return [{"id":33,"title":"Hill","fare":7,"revision":1,"distance_m":10.0,"outbound":points,"return_route":PackedVector3Array([points[1],points[0]])}]

class Shop extends Node3D:
	var anchor:=Vector3(10,10,10)
	var actor:=CharacterBody3D.new()
	var trader:Dictionary={}
	func flush_pending()->void:pass

class Scene extends Node3D:
	var terrain:={"changed_since_save":false}
	var world_vehicle:={"fleet_enabled":true,"passenger":null}

func shared()->void:
	var customer:=wallet();customer.grant(601,24,0)
	var merchant:=wallet()
	var trip:=Trip.new();var shop:=Shop.new();var scene:=Scene.new()
	root.add_child(shop);shop.add_child(shop.actor)
	shop.trader={"stock":merchant,"saved_stock":shop}
	trip.host=shop;trip.game=scene;trip.car=RigidBody3D.new()
	trip.store=ClassDB.instantiate("NativeTraderRideState");trip.state=trip.store.snapshot()
	trip.state.vehicle=7
	var wire=preload("res://addons/addon_network_peer/wire.gd")
	var panel:=preload("res://addons/player_runtime/trader_panel.gd").create()
	root.add_child(panel);panel.ride=trip
	scene.set_meta("session_view",true)
	var packet:Array=wire.decode_value(wire.encode_value(["towns",trip.quotes()])).value
	trip.remote_offers=packet[1]
	var requests:Array=[]
	panel.session_request=func(action:String,args:Array)->Dictionary:
		requests.append([action,args])
		return {"ok":true,"pending":true,"reason":"Waiting"}
	panel.opened=true;panel._refresh_travel()
	check(panel.towns.item_count==1 and panel.towns.get_parent().visible and "7 coins" in panel.towns.get_item_text(0) and not trip.remote_offers[0].has("outbound"),"guest counter shows server town and price without route geometry")
	panel.reserve.pressed.emit()
	check(requests==[["ride",[33]]],"booking sends the chosen destination to the authority")
	panel.free();scene.remove_meta("session_view")
	var changes:Array=[]
	for cancelled in [true,false]:
		check(trip.book_shared(42,customer,33,func():changes.append(true)).ok and amount(customer)==24,"booking a town ride holds the car without charging")
		check(not trip.book_shared(1,merchant,33,func():pass).ok and not trip.board_shared(1,shop.actor).is_empty(),"another player cannot claim the reserved trader car")
		trip.state.seated=true
		check(trip.board_shared(42,shop.actor).is_empty() and not trip.board_shared(42,shop.actor).is_empty() and amount(customer)==17 and amount(merchant)==7,"boarding charges only the guest purse once")
		var saved:PackedByteArray=trip.capture()
		check(saved.size()>1 and trip.state.passenger and not trip.store.snapshot().passenger and trip.store.snapshot().phase==trip.RETURNING,"autosave never restores a guest as the host passenger")
		if cancelled:trip.stop_shared()
		else:trip.state.phase=trip.ARRIVED
		trip.leave_shared(42);trip.leave_shared(42)
		check(trip.customer==0 and trip.state.phase==trip.RETURNING and not trip.state.passenger and amount(customer)==(24 if cancelled else 17),"cancel refunds once and arrival keeps the paid fare")
		trip.state.phase=trip.IDLE
	check(changes.size()==3,"private profile updates cover two fares and one refund")
	var mine:={"layout":"coal_mine"}
	var balance:=amount(customer)
	check(not trip.book_shared_expedition(42,{"layout":"other"}).ok and trip.book_shared_expedition(42,mine).ok and trip.state.expedition and trip.wallet==null,"mine trip is a separate free booking")
	trip.state.seated=true
	check(trip.board_shared(42,shop.actor).is_empty() and trip.state.phase==trip.OUTBOUND and trip.state.fare==0,"outbound expedition boards without a wallet")
	check(trip.stop_shared() and trip.state.phase==trip.STOPPING,"free outbound can stop safely")
	trip.leave_shared(42,false)
	check(trip.customer==42 and not trip.state.passenger and trip.board_shared(42,shop.actor).is_empty() and trip.state.phase==trip.OUTBOUND,"reboard continues the outward route")
	trip.state.phase=trip.ARRIVED
	trip.leave_shared(42,false)
	check(trip.customer==42 and trip.state.phase==trip.ARRIVED and not trip.board_shared(1,shop.actor).is_empty(),"trader waits at the mine for the booking player")
	check(trip.board_shared(42,shop.actor).is_empty() and trip.state.phase==trip.RETURNING,"same passenger boards for the return")
	check(trip.stop_shared() and trip.state.phase==trip.RETURN_STOPPED,"free return can stop")
	trip.leave_shared(42,false)
	check(trip.capture().size()>1 and trip.store.snapshot().phase==trip.RETURNING and trip.store.snapshot().return_route==trip.state.return_route and not trip.store.snapshot().passenger,"save preserves the return road without assigning a guest to the host")
	check(trip.board_shared(42,shop.actor).is_empty() and trip.state.phase==trip.RETURNING,"return trip resumes")
	trip.state.phase=trip.HOME_ARRIVED
	trip.leave_shared(42,false)
	check(trip.customer==0 and trip.state.phase==trip.HOME_ARRIVED and not trip.state.passenger and balance==amount(customer) and changes.size()==3,"return releases the seat without a fare or refund")
	trip.state.phase=trip.IDLE
	trip.book_shared_expedition(42,mine);trip.state.seated=true
	trip.board_shared(42,shop.actor);trip.state.phase=trip.ARRIVED
	trip.leave_shared(42,false);trip.leave_shared(42)
	check(trip.customer==0 and trip.state.phase==trip.RETURNING and not trip.state.passenger,"disconnect at the mine sends the trader home")
	trip.car.free();trip.free();shop.free();scene.free()

func _initialize()->void:
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/tf_vehicles/vehicle_runtime.gdextension")
	run.call_deferred()

func run()->void:
	shared()
	var player:=wallet();var trader:=wallet()
	player.grant(601,100,0);player.transfer(0,1,50,player.snapshot().revision)
	var p:int=player.snapshot().revision;var t:int=trader.snapshot().revision
	check(pay(player,trader,74).ok and amount(player)==26 and amount(trader)==74,"fare aggregates split coin stacks and credits merchant exactly once")
	check(player.snapshot().revision==p+1 and trader.snapshot().revision==t+1,"both wallet revisions advance once")
	var before:PackedByteArray=player.capture_storage_snapshot();var peer:PackedByteArray=trader.capture_storage_snapshot()
	check(not player.transfer_items_to(trader,PackedInt64Array([601,74]),p,t).ok and player.capture_storage_snapshot()==before and trader.capture_storage_snapshot()==peer,"replayed stale fare cannot charge twice")
	check(not pay(player,trader,27).ok and player.capture_storage_snapshot()==before and trader.capture_storage_snapshot()==peer,"insufficient money changes neither purse")
	check(pay(trader,player,74).ok and amount(player)==100 and amount(trader)==0,"cancellation refunds exact fare through the same atomic operation")
	var full:=wallet();var state:Dictionary=full.snapshot()
	for i in state.slots.size():state.slots[i]={"item":201,"count":999}
	full.restore(state,full.snapshot().revision)
	before=player.capture_storage_snapshot();peer=full.capture_storage_snapshot()
	check(not pay(player,full,10).ok and player.capture_storage_snapshot()==before and full.capture_storage_snapshot()==peer,"full purse rejects after debit staging and rolls both inventories back")
	check(not pay(player,player,10).ok,"self payment rejected")
	var unknown:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	check(not pay(player,unknown,10).ok and player.capture_storage_snapshot()==before,"unknown destination currency cannot consume money")
	for values in [PackedInt64Array(),PackedInt64Array([601]),PackedInt64Array([601,0]),PackedInt64Array([601,-1]),PackedInt64Array([601,60,601,60])]:
		check(not player.transfer_items_to(trader,values,player.snapshot().revision,trader.snapshot().revision).ok and player.capture_storage_snapshot()==before,"invalid or cumulatively unaffordable payment rejects atomically")
	check(pay(player,trader,100).ok and amount(player)==0 and amount(trader)==100,"exact remaining fare permits emptying the wallet")
	var saved:PackedByteArray=trader.capture_storage_snapshot();var restored:=wallet()
	check(restored.restore_storage_snapshot(saved) and amount(restored)==100,"paid merchant purse persists with the ordinary inventory codec")
	print("TRADER_RIDE_PAYMENT checks=",checks," failures=",failures);quit(1 if failures else 0)
