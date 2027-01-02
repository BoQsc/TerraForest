# SPDX-License-Identifier: 0BSD
extends SceneTree
## Authoritative interaction poses and native container patch transactions.
## No world generation, file I/O, substitute movement or slot serializer.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
var assertions:=0
var failures:=0
class ProfileProbe extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var sent:Array=[]
	func deliver_private(actor:int,sequence:int,fields:Array)->bool:
		sent.append({"actor":actor,"sequence":sequence,"fields":fields.duplicate(true)});return true
	func committed()->void:pass
class CollectionProbe extends Node:
	var protected_ids:Dictionary={}
	func set_removal_protected(identity:int,enabled:bool)->bool:
		protected_ids[identity]=enabled;return true
class LeaseProbe extends "res://addons/addon_coop_gameplay/container_session.gd":
	var owners:Dictionary={}
	var reachable:=true
	func _target(actor:int,key:String,identity:int)->Dictionary:
		return owners[actor] if reachable and owners.has(actor) and owners[actor].key==key and owners[actor].identity==identity else {"ok":false}
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func ready(_bounds:AABB)->bool:return true
func water(_point:Vector3)->float:return 0
func body()->CharacterBody3D:
	var pawn:=CharacterBody3D.new();var motor:RefCounted=ClassDB.instantiate("NativePlayerMovement");motor.configure_body(pawn);root.add_child(pawn);return pawn
func run()->void:
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var owner:RefCounted=ClassDB.instantiate("NativePlayerReplica");owner.configure(ready,water)
	var pawn:=body();var predicted:=body()
	var authority:int=ClassDB.class_get_integer_constant("NativePlayerReplica","AUTHORITY")
	var prediction:int=ClassDB.class_get_integer_constant("NativePlayerReplica","PREDICTED")
	check(owner.attach(11,2,pawn,authority) and owner.attach(12,1,predicted,prediction),"interaction authority binds actual native bodies in distinct simulation roles")
	check(not owner.action_pose(999,1).ok and not owner.action_pose(11,1).ok and not owner.action_pose(12,1).ok,"missing, retired-generation and predicted actors cannot supply authoritative interaction rays")
	var input:PackedByteArray=owner.make_input(1,Vector3.ZERO,.6,.35,0)
	check(owner.submit_input(11,2,input) and owner.authority_tick(1,1),"real native input authority consumes look pose before an interaction query")
	var pose:Dictionary=owner.action_pose(11,2)
	var expected:Vector3=(Basis(Vector3.UP,.6)*Basis(Vector3.RIGHT,.35))*Vector3.FORWARD
	check(pose.ok and pose.origin.is_equal_approx(pawn.global_position+Vector3.UP*1.68) and pose.direction.distance_to(expected)<.00001,"interaction ray comes from authoritative body yaw and accepted native pitch")
	var before:Vector3=pose.origin
	pawn.set_meta("_tf_player_view",99999999)
	check(owner.action_pose(11,2).origin==before,"unowned cosmetic view metadata cannot move the gameplay interaction origin")
	owner.detach(11,2);owner.detach(12,1)
	check(not owner.action_pose(11,2).ok,"retiring the physical actor immediately withdraws interaction authority")
	pawn.free();predicted.free()
	var inventory:RefCounted=Items.create_inventory();var peer:RefCounted=Items.create_inventory()
	inventory.grant(1,1,0);inventory.wear_tool(0,13,inventory.snapshot().revision)
	var store:RefCounted=ClassDB.instantiate("NativeContainerStore");store.configure(inventory,16,16,213)
	var empty_state:Dictionary=store.snapshot(7)
	check(empty_state.capacity==16 and empty_state.slots[0].count==0,"an empty container reports its own capacity and never its inventory catalog owner's carried items")
	var empty_stamp:Dictionary=store.container_patch_state();var empty_patch:PackedByteArray=store.capture_container_patch(PackedInt64Array([7]),empty_stamp.revision,empty_stamp.owner)
	var empty_view:RefCounted=ClassDB.instantiate("NativeContainerStore");empty_view.configure(peer,16,16,213);var empty_target:Dictionary=empty_view.container_patch_state()
	check(empty_view.restore_container_patch(empty_patch,empty_target.revision,empty_target.owner).ok and not empty_view.has_contents(7),"private empty-container delivery cannot serialize or recreate the catalog owner's private carried stack")
	var expected_stack:Dictionary=inventory.snapshot().slots[0]
	var state:Dictionary=store.snapshot(7)
	check(store.deposit(7,inventory,0,1,inventory.snapshot().revision,state.store_revision).ok,"shared storage reuses canonical native deposit with actual inventory and container revisions")
	var patch_state:Dictionary=store.container_patch_state()
	var patch:PackedByteArray=store.capture_container_patch(PackedInt64Array([7]),patch_state.revision,patch_state.owner)
	var view:RefCounted=ClassDB.instantiate("NativeContainerStore");view.configure(peer,16,16,213)
	var view_state:Dictionary=view.container_patch_state()
	check(not patch.is_empty() and view.validate_container_patch(patch) and view.restore_container_patch(patch,view_state.revision,view_state.owner).ok and view.snapshot(7).slots[0]==expected_stack,"owner-scoped storage view uses the existing native patch and exact wear metadata")
	var stale:Dictionary=store.snapshot(7)
	check(store.withdraw(7,peer,0,1,peer.snapshot().revision,stale.store_revision).ok,"one competing player takes the actual shared stack through the native owner")
	var unchanged:PackedByteArray=inventory.capture_storage_snapshot()
	check(not store.withdraw(7,inventory,0,1,inventory.snapshot().revision,stale.store_revision).ok and inventory.capture_storage_snapshot()==unchanged,"a competing stale container view cannot duplicate a taken stack")
	lease_proof()
	corpse_contention()
	print("COOP_CONTAINERS assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func corpse_contention()->void:
	var profile:=ProfileProbe.new();profile._server=true
	var lease:=LeaseProbe.new();lease._profiles=weakref(profile)
	var a:RefCounted=Items.create_inventory();var b:RefCounted=Items.create_inventory()
	var pending_ui:=Node.new()
	lease._expected={"identity":17};lease._requests[3]=true
	check(lease.request_open(pending_ui,18) and lease._expected.identity==17,"a second E during network transit preserves the requested private view")
	lease._expected.clear();lease._requests.clear();pending_ui.free()
	var store:RefCounted=ClassDB.instantiate("NativeCorpseStore")
	var key:="loot/zombie/v1"
	check(store.configure(a,4096,8),"native corpse storage accepts the standard eight-slot view")
	var id:int=store.create_corpse(Vector3.UP,0,123)
	for pair:Array in [[1,a],[2,b]]:
		lease.owners[pair[0]]={"ok":true,"inventory":pair[1],"owner":{"store":store,"loot":true},"identity":id,"key":key}
		check(lease.open_container(pair[0],key,id,pair[1].snapshot().revision).ok,"an authorized player can view the same loot")
	var view:RefCounted=ClassDB.instantiate("NativeContainerStore")
	var patch:PackedByteArray=profile.sent[1].fields[5]
	check(view.configure(b,4096,8) and view.restore_container_patch(patch,0,view.get_instance_id()).ok and view.snapshot(id).slots==store.snapshot(id).slots,"the guest mirror decodes the host's exact native loot slots")
	var revision:int=store.snapshot(id).store_revision
	var count:int=store.snapshot(id).slots[0].count
	var before:PackedByteArray=a.capture_storage_snapshot()
	check(lease.drag_container(2,true,false,0,10,count,b.snapshot().revision,revision).ok,"guest drags a whole stack to a private backpack slot")
	check(not lease.move_container(1,key,id,false,0,1,a.snapshot().revision,revision).ok and before==a.capture_storage_snapshot() and b.snapshot().slots[10].count==count,"a competing stale host withdrawal cannot duplicate guest loot")
	lease.advance()
	check(profile.sent.size()==4 and profile.sent[2].fields[4]==profile.sent[3].fields[4],"both open views refresh to the same corpse revision")
	var saved:PackedByteArray=store.capture_corpse_snapshot()
	var restored:RefCounted=ClassDB.instantiate("NativeCorpseStore")
	check(restored.configure(b,4096,8) and restored.restore_corpse_snapshot(saved) and restored.snapshot(id).slots==store.snapshot(id).slots and restored.snapshot(id).slots[0].count==0,"a saved corpse restores its remaining contents without refilling the looted stack")
	lease.reachable=false;lease.advance()
	check(lease._views.is_empty() and not lease.move_container(2,key,id,true,10,1,b.snapshot().revision,store.snapshot(id).store_revision).ok,"leaving reach closes both loot leases and refuses late deposits")
	lease.clear();profile.end()

func lease_proof()->void:
	# Only the trusted ray-to-owner lookup is isolated here; native body/ray
	# authority is exercised above and actual network/UI remains an integration gate.
	var profile:=ProfileProbe.new();profile._server=true
	var lease:=LeaseProbe.new();lease._profiles=weakref(profile)
	var collection:=CollectionProbe.new()
	var a:RefCounted=Items.create_inventory();var b:RefCounted=Items.create_inventory()
	a.grant(102,10,0);b.grant(102,10,0)
	var store:RefCounted=ClassDB.instantiate("NativeContainerStore");store.configure(a,16,16,213)
	store.seed_contents(7,PackedInt64Array([102,4]))
	check(store.seed_contents(8,PackedInt64Array([201,2])) and store.restore_storage_snapshot(store.capture_storage_snapshot()),"shared storage restores multiple real native containers before viewer admission")
	for pair:Array in [[1,a],[2,b]]:
		lease.owners[pair[0]]={"ok":true,"inventory":pair[1],"owner":{"store":store,"collection":collection},"identity":7,"key":"fixture.chest"}
	check(profile._bind_commands() and profile.bind_containers(lease),"container coordinator binds the existing profile service without a second transport")
	# Registration is against the actual typed handlers, including both gestures
	# inside the existing eight-argument command budget.
	var dispatch:RefCounted=preload("res://addons/tf_runtime/engine/command_dispatch.gd").new()
	var registered:=true
	for handler:Callable in [lease.open_container,lease.keep_container,lease.close_container,lease.move_container,lease.drag_container]:registered=dispatch.register(handler,profile.command_revision,&"storage") and registered
	check(registered,"all real container command signatures fit reflected dispatch without widening packet limits")
	var before:PackedByteArray=b.capture_storage_snapshot()
	check(not lease.move_container(2,"fixture.chest",7,false,0,1,b.snapshot().revision,store.snapshot(7).store_revision).ok and b.capture_storage_snapshot()==before and profile.sent.is_empty(),"reachable players without a viewing capability cannot transfer or receive private container bytes")
	check(lease.open_container(1,"fixture.chest",7,a.snapshot().revision).ok and profile.sent.size()==1 and profile.sent[0].actor==1,"opening sends canonical container bytes only to the initiating viewer")
	var fields:Array=profile.sent[0].fields
	check(fields.size()==6 and fields[0]=="container.v1" and fields[4]==store.snapshot(7).store_revision and store.validate_container_patch(fields[5]),"private frame carries exact authoritative revision and existing native container patch")
	check(lease.open_container(2,"fixture.chest",7,b.snapshot().revision).ok and profile.sent.size()==2 and profile.sent[1].actor==2,"second authorized viewer gets its own scoped snapshot without a public inventory family")
	var revision:int=store.snapshot(7).store_revision
	check(lease.move_container(1,"fixture.chest",7,false,0,1,a.snapshot().revision,revision).ok,"first authorized viewer commits a real native shared-container withdrawal")
	before=b.capture_storage_snapshot()
	check(not lease.move_container(2,"fixture.chest",7,false,0,1,b.snapshot().revision,revision).ok and b.capture_storage_snapshot()==before,"stale competing viewer is rejected without duplicating inventory")
	lease.advance()
	check(profile.sent.size()==4 and profile.sent[2].actor==1 and profile.sent[3].actor==2 and profile.sent[2].fields[4]==store.snapshot(7).store_revision,"changed native contents publish only to the two still-authorized viewers")
	lease.reachable=false;lease.advance()
	check(lease._views.is_empty() and profile.sent.size()==6 and profile.sent[4].fields[0]=="container.closed" and profile.sent[5].fields[0]=="container.closed","losing authoritative reach revokes both viewing capabilities without sending more contents")
	lease.reachable=true;lease.open_container(1,"fixture.chest",7,a.snapshot().revision);lease._views[1]["until"]=0;lease.advance()
	check(lease._views.is_empty() and profile.sent[-1].fields[0]=="container.closed","expired viewer lease closes through the same bounded capability lifecycle")
	check(lease.open_container(2,"fixture.chest",7,b.get_revision()).ok,"guest reopens the remaining shared stack")
	var rev:int=b.get_revision()
	revision=store.snapshot(7).store_revision
	check(lease.drag_container(2,true,false,0,10,3,rev,revision).ok and not lease.drag_container(2,true,false,0,10,3,rev,revision).ok
		and b.snapshot().slots[10].count==3 and b.snapshot().slots[0].count==10,"guest quick take targets the backpack and duplicate delivery cannot credit it twice")
	before=b.capture_storage_snapshot()
	lease.reachable=false
	check(not lease.drag_container(2,false,false,10,1,1,b.get_revision(),store.snapshot(7).store_revision).ok and b.capture_storage_snapshot()==before,"out-of-reach split has no side effects")
	lease.reachable=true
	check(lease.open_container(2,"fixture.chest",7,b.get_revision()).ok and lease.drag_container(2,false,false,10,1,1,b.get_revision(),store.snapshot(7).store_revision).ok
		and b.snapshot().slots[1].count==1 and b.snapshot().slots[10].count==2,"guest moves half to the belt only while the host permits access")
	check(store.seed_contents(7,PackedInt64Array([102,5,201,3])) and lease.open_container(2,"fixture.chest",7,b.get_revision()).ok,"guest inspects a restocked container")
	rev=b.get_revision()
	revision=store.snapshot(7).store_revision
	before=b.capture_storage_snapshot()
	lease.reachable=false
	check(not lease.move_container(2,"fixture.chest",7,false,-1,0,rev,revision).ok and b.capture_storage_snapshot()==before
		and store.snapshot(7).store_revision==revision,"out-of-reach Take All preserves both stores")
	lease.reachable=true
	check(lease.move_container(2,"fixture.chest",7,false,-1,0,rev,revision).ok and not store.has_contents(7)
		and b.snapshot().slots[10].count==7 and b.snapshot().slots[11].count==3 and b.snapshot().slots[0].count==10,"guest Take All merges and fills the backpack through one host request")
	before=b.capture_storage_snapshot()
	check(not lease.move_container(2,"fixture.chest",7,false,-1,0,rev,revision).ok and b.capture_storage_snapshot()==before,"duplicate Take All cannot repeat the transfer")
	lease.clear();profile.end();collection.free()
