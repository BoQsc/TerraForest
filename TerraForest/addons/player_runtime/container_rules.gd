# SPDX-License-Identifier: 0BSD
extends RefCounted
const PICK_ITEM:=213
const LOCKED_HEALTH_MULTIPLIER:=2
const LOCK_ONE_IN:=5
const CAPACITY:=4096

# Resolve destinations locally in solo and on the host in shared worlds.
# A single click can fill several partial stacks. No belt slots or swaps.
static func take_all(store:RefCounted,id:int,inventory:RefCounted,player_revision:int,store_revision:int,hud:Node)->Dictionary:
	var pack:Dictionary=inventory.snapshot()
	var box:Dictionary=store.snapshot(id)
	if pack.revision!=player_revision or box.store_revision!=store_revision or box.locked:
		return {"ok":false,"reason":"Contents changed. Try again."}
	var moved:=false
	for source in box.capacity:
		var row:Dictionary=box.slots[source]
		if row.count==0:continue
		var limit:int=hud.item_stack_limit(row.item) if hud else preload("item_catalog.gd").stack_limit(row.item)
		# A missing addon can still have a valid saved stack. Only move it intact.
		for merge in [true,false]:
			if row.count==0:break
			for target in range(10,pack.capacity):
				var dest:Dictionary=pack.slots[target]
				if merge:
					if dest.item!=row.item or limit<=dest.count or limit<=1:continue
				elif dest.count!=0:continue
				var count:=mini(row.count,limit-dest.count) if merge else int(row.count)
				var result:Dictionary=store.drag_slots(id,inventory,true,false,source,target,count,player_revision,store_revision)
				if not result.ok:break
				moved=true
				player_revision=inventory.get_revision()
				store_revision=store.lock_state(id).store_revision
				dest.item=row.item
				dest.count+=count
				row.count-=count
				if row.count==0:break
	return {"ok":true,"changed":moved,"reason":"" if moved else "No room in your backpack."}

static func _bracken_chest(collection:Node3D,ids:PackedInt64Array,site:Dictionary)->int:
	if site.is_empty():return 0
	var pivot:=Vector3(.5,0,.5)
	var turn:=Basis(Vector3.UP,-site.rotation*PI*.5)
	var cellar:=Vector3(site.origin)+pivot+turn*(Vector3(2,-2,-12.4)-pivot)
	for id in ids:
		var pose:PackedFloat32Array=collection.get_instance(id)
		if pose.size()==12 and Vector3(pose[3],pose[7],pose[11]).distance_squared_to(cellar)<.0001:return id
	return -1

static func seed_generated(storage:Node,seed_value:int,sites:Dictionary={})->Dictionary:
	var ids:PackedInt64Array=storage.collection.get_ids()
	if ids.size()>CAPACITY:return {"ok":false,"reason":"Generated storage capacity exceeded"}
	var cellar:=_bracken_chest(storage.collection,ids,sites.get("place.next.bracken_house",{}))
	if cellar<0:return {"ok":false,"reason":"Bracken House workshop chest missing"}
	var locked:=PackedInt64Array()
	for identity in ids:
		if identity==cellar:
			# One pickaxe, two hatchets (the live axe item), and cartridges for each firearm.
			var tools:=PackedInt64Array([1,1,2,2,221,12,223,12,228,12])
			if not storage.store.has_contents(identity) and not storage.store.seed_contents(identity,tools):
				return {"ok":false,"reason":"Workshop supplies rejected"}
			if not storage.protect(identity,true):return {"ok":false,"reason":"Workshop chest protection failed"}
			continue
		var random:=RandomNumberGenerator.new();random.seed=seed_value^identity^0x3e29c45b
		var is_locked:bool=random.randi_range(1,LOCK_ONE_IN)==1
		if not is_locked and not storage.store.has_contents(identity):
			if not storage.store.seed_contents(identity,preload("res://addons/player_runtime/salvage_catalog.gd").supplies(seed_value,identity)):return {"ok":false,"reason":"Scrap supply admission failed"}
		if not is_locked:
			if not storage.protect(identity,true):return {"ok":false,"reason":"Scrap chest protection failed"}
			continue
		if not storage.store.has_contents(identity):
			var stock:=PackedInt64Array([102,random.randi_range(3,7),202,random.randi_range(2,5),601,random.randi_range(8,20)])
			stock.append_array(PackedInt64Array([random.randi_range(217,219),random.randi_range(1,3),random.randi_range(214,216),1]))
			stock.append_array(PackedInt64Array([229,1]))
			if not storage.store.seed_contents(identity,stock):return {"ok":false,"reason":"Locked supply admission failed"}
		var health:int=preload("res://addons/player_runtime/durability_catalog.gd").MODELS["storage/wooden_chest/v1"].health*LOCKED_HEALTH_MULTIPLIER
		if not storage.store.seed_lock(identity,health,seed_value&0x7fffffffffffffff) or not storage.protect(identity,true):return {"ok":false,"reason":"Generated lock admission failed"}
		locked.append(identity)
	return {"ok":true,"containers":ids.size(),"locked":locked}
