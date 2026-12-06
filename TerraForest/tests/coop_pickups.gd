# SPDX-License-Identifier: 0BSD
extends SceneTree
const Pickups=preload("res://addons/world_runtime/material_pickups.gd")
const Persistence=preload("res://addons/world_runtime/world_persistence.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
var failures:=0
var assertions:=0
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func actor(scene:Node3D,point:Vector3)->CharacterBody3D:
	var body:=CharacterBody3D.new();var shape:=CollisionShape3D.new();var capsule:=CapsuleShape3D.new()
	capsule.height=1.8;capsule.radius=.34;shape.shape=capsule;shape.position.y=.9;body.add_child(shape);scene.add_child(body);body.position=point;return body
func run()->void:
	var scene:=Node3D.new();root.add_child(scene)
	var floor_body:=StaticBody3D.new();var shape:=CollisionShape3D.new();var box:=BoxShape3D.new();box.size=Vector3(24,.2,24);shape.shape=box;floor_body.add_child(shape);scene.add_child(floor_body);floor_body.position.y=-.1
	var pickups:=Pickups.new();scene.add_child(pickups)
	var first:RefCounted=Items.create_inventory();var second:RefCounted=Items.create_inventory()
	check(pickups.prepare(Persistence.new(),first) and pickups.configure_physics(RID(),false),"shared actors use the existing canonical pickup, stack and bounded physics owners")
	var data:=Pickups.new();scene.add_child(data)
	check(data.prepare(Persistence.new(),Items.create_inventory(),false) and data.configure_physics(RID(),false) and data.renderers.is_empty() and data.meshes.size()==pickups.meshes.size(),"dedicated pickup preparation registers real data/physics without rendering nodes")
	check(data.collision_half(1)==pickups.collision_half(1) and data.visual_offset(1)==pickups.visual_offset(1),"data-only authority keeps the original authored item collision dimensions")
	var a:=actor(scene,Vector3(-4,0,0));var b:=actor(scene,Vector3(4,0,0))
	await physics_frame;await physics_frame
	first.grant(1,1,first.snapshot().revision);first.wear_tool(0,17,first.snapshot().revision)
	second.grant(401,1,second.snapshot().revision);second.exchange_water(0,false,second.snapshot().revision,123456)
	var left:Dictionary=first.snapshot().slots[0];var right:Dictionary=second.snapshot().slots[0]
	var unchanged:PackedByteArray=first.capture_storage_snapshot()
	var yes:=func(_value:Variant)->bool:return true
	var no:=func(_value:Variant)->bool:return false
	var refused:Dictionary=pickups.drop_carried(a,first,0,first.snapshot().revision,1,no,yes,pickups.reachable_from.bind(a))
	check(not refused.ok and first.capture_storage_snapshot()==unchanged and pickups.physics.statistics().active==0,"unready player region rejects before inventory debit or physics admission")
	refused=pickups.drop_carried(a,first,0,first.snapshot().revision,1,yes,no,pickups.reachable_from.bind(a))
	check(not refused.ok and first.capture_storage_snapshot()==unchanged,"unready swept collision retains the initiating player's exact inventory")
	refused=pickups.drop_carried(a,first,0,first.snapshot().revision,1,yes,yes,no)
	check(not refused.ok and first.capture_storage_snapshot()==unchanged,"obstructed reach cannot drop through the world")
	var dropped:Dictionary=pickups.drop_carried(a,first,0,first.snapshot().revision,1,yes,yes,pickups.reachable_from.bind(a))
	check(dropped.ok and first.snapshot().slots[0].count==0 and second.snapshot().slots[0]==right,"real first physical actor drops only its own worn tool")
	var other:Dictionary=pickups.collect_near(b.position+Vector3.UP*.5,second,pickups.reachable_from.bind(b))
	check(not other.ok and second.snapshot().slots[0]==right,"distant player cannot collect beyond the existing reach bound")
	var recovered:Dictionary=pickups.collect_near(a.position+Vector3.UP*.5,first,pickups.reachable_from.bind(a))
	check(recovered.ok and first.snapshot().slots[0]==left and pickups.physics.statistics().active==0,"first actor recollects exact wear and retires its authoritative physical proxy")
	dropped=pickups.drop_carried(b,second,0,second.snapshot().revision,1,yes,yes,pickups.reachable_from.bind(b))
	check(dropped.ok and second.snapshot().slots[0].count==0 and first.snapshot().slots[0]==left,"second physical actor independently drops its owned partially filled bucket")
	recovered=pickups.collect_near(b.position+Vector3.UP*.5,second,pickups.reachable_from.bind(b))
	check(recovered.ok and second.snapshot().slots[0]==right and pickups.physics.statistics().active==0,"second actor's collection preserves exact bucket water and leaves the first profile untouched")
	unchanged=second.capture_storage_snapshot()
	refused=pickups.drop_carried(b,second,0,second.snapshot().revision-1,1,yes,yes,pickups.reachable_from.bind(b))
	check(not refused.ok and second.capture_storage_snapshot()==unchanged and pickups.physics.statistics().active==0,"stale requests leave both inventory bytes and physical residency unchanged")
	projection_proof(pickups,first)
	scene.free();await process_frame;await process_frame
	print("COOP_PICKUPS assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func projection_proof(pickups:Node3D,inventory:RefCounted)->void:
	var source:RefCounted=ClassDB.instantiate("NativePickupReplica");var view:RefCounted=ClassDB.instantiate("NativePickupReplica")
	var entities:RefCounted=ClassDB.instantiate("NativeEntityStore");entities.configure(32)
	var stacks:RefCounted=ClassDB.instantiate("NativeContainerStore");stacks.configure(inventory,32)
	check(source.configure(true,Transform3D.IDENTITY) and source.bind_batch(1,pickups.stores[1],pickups.stacks[1]) and source.set_interest(PackedVector3Array([Vector3.ZERO])),"public pickup source binds actual native canonical owners and explicit spatial interest")
	check(view.configure(false,Transform3D.IDENTITY) and view.bind_batch(1,entities,stacks) and not view.set_interest(PackedVector3Array([Vector3.ZERO])),"native receiver owns display state and cannot publish authority interest")
	var registry:RefCounted=ClassDB.instantiate("NativeReplicationRegistry");var receiving:RefCounted=ClassDB.instantiate("NativeReplicationRegistry")
	check(registry.register_source(1,source) and receiving.register_source(1,view) and registry.set_interest(2,Vector3.ZERO,64),"public pickup family uses the real shared native registry and existing header/receipt contract")
	var expected:Dictionary=inventory.snapshot().slots[0]
	var drop:Dictionary=pickups.drop_stack(inventory,0,inventory.snapshot().revision,Vector3(3,2,4),1)
	check(drop.ok and registry.refresh_sources(),"existing canonical drop publishes through native changed-state discovery")
	var packet:PackedByteArray=registry.collect(2,1)
	check(packet.size()==80 and receiving.receive(1,packet,1) and registry.acknowledge(2,1,receiving.receipt(1,packet)),"real registry transports and acknowledges one compact public pickup record")
	var handle:int=entities.resolve_identity(drop.id)
	check(handle>0 and entities.get_position(handle)==Vector3(3,2,4) and stacks.snapshot(drop.id).slots[0]==expected,"public view matches authoritative location and canonical wear/count/water metadata")
	check(pickups.physics.statistics().active==0 and entities.statistics().moving==0,"receiver introduces no physical proxies or second body integrator")
	var stats:Dictionary=source.statistics();check(source.drain_records().is_empty() and source.statistics().queries==stats.queries,"unchanged pickup owners and interest perform no repeat spatial query")
	var before:PackedByteArray=entities.capture_storage_snapshot();var before_stacks:PackedByteArray=stacks.capture_storage_snapshot()
	var damaged:=packet.duplicate();damaged.encode_u32(48,0)
	check(not view.apply_records(damaged) and entities.capture_storage_snapshot()==before and stacks.capture_storage_snapshot()==before_stacks,"invalid native stack bytes refuse before either public owner changes")
	check(view.apply_records(packet) and entities.capture_storage_snapshot()==before and stacks.capture_storage_snapshot()==before_stacks,"duplicate public records do not respawn handles or mutate native view revisions")
	check(registry.set_interest(2,Vector3(300,0,0),64),"peer moves outside pickup interest without changing the saved world")
	var hidden:PackedByteArray=registry.collect(2,1)
	check(hidden.size()==80 and receiving.receive(1,hidden,2) and entities.resolve_identity(drop.id)==0,"existing interest hide retires only the receiver's display owner")
	registry.acknowledge(2,1,receiving.receipt(1,hidden));registry.set_interest(2,Vector3.ZERO,64)
	var shown:PackedByteArray=registry.collect(2,1)
	check(shown.size()==80 and receiving.receive(1,shown,3) and entities.resolve_identity(drop.id)>0 and stacks.snapshot(drop.id).slots[0]==expected,"returning interest restores the same canonical public pickup")
	registry.acknowledge(2,1,receiving.receipt(1,shown))
	check(pickups._collect(1,pickups.stores[1].resolve_identity(drop.id),inventory).ok and registry.refresh_sources(),"authoritative collection retires the actual stable pickup before publication")
	var retired:PackedByteArray=registry.collect(2,1)
	check(retired.size()==80 and receiving.receive(1,retired,4) and entities.resolve_identity(drop.id)==0 and not stacks.has_contents(drop.id),"committed collection removes the public entity and metadata together")
	registry.acknowledge(2,1,receiving.receipt(1,retired))
	var next:Dictionary=pickups.drop_stack(inventory,0,inventory.snapshot().revision,Vector3(2,2,3),1);registry.refresh_sources()
	var reused:PackedByteArray=registry.collect(2,1)
	check(next.ok and reused.size()==80 and reused.decode_u64(0)==packet.decode_u64(0) and reused.decode_u32(8)>packet.decode_u32(8) and receiving.receive(1,reused,5),"native projection reuses a bounded network slot with a new generation for a new persistent pickup")
	before=entities.capture_storage_snapshot();before_stacks=stacks.capture_storage_snapshot()
	check(view.apply_records(packet) and entities.capture_storage_snapshot()==before and stacks.capture_storage_snapshot()==before_stacks,"delayed old-generation packets cannot replace a reused public pickup")
	check(source.statistics().reused_slots==1 and registry.stats().records==1,"retired pickup churn does not grow the registry's record count")
	pickups._collect(1,pickups.stores[1].resolve_identity(next.id),inventory)
