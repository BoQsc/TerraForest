# SPDX-License-Identifier: 0BSD
extends RefCounted
# Main-thread coordinator with incremental native prefab preparation.
# Inventory debit and prepared publication are synchronous; inventory has at most 32 slots.
# prefab material totals are cached at authoring time in NativeBlockPrefab.
var action_request:Callable
var prefab_request:Callable
var object_request:Callable
var ground_request:Callable
var gameplay := false
var busy := false
var reason := ""
var prefab_transaction: RefCounted
var pending_prefab: Dictionary={}

func place_model(history: RefCounted, collection: Node3D, inventory: RefCounted, transforms: PackedFloat32Array, protection: AABB, costs: PackedInt64Array) -> int:
	if gameplay and costs.is_empty():
		reason="This object has no gameplay recipe"
		return 0
	var created: Array[int]=[0]
	var accepted:=_apply(inventory,costs,func() -> bool:
		created[0]=history.insert(collection,transforms,protection)
		return created[0]>0)
	return created[0] if accepted else 0

var _block_transaction:RefCounted
var _block_asset:Resource
var _block_word:=-1
func place_block(blocks:Node,inventory:RefCounted,cell:Vector3i,word:int)->bool:
	if busy:return false
	if not gameplay or word==0:return _apply(inventory,PackedInt64Array(),blocks.set_cells.bind(PackedInt32Array([cell.x,cell.y,cell.z,word])))
	if blocks.get_cell(cell)!=0:reason="Clear the occupied cell before building";return false
	busy=true;reason=""
	if _block_transaction==null:_block_transaction=ClassDB.instantiate("NativePrefabPlacement")
	if _block_asset==null:_block_asset=ClassDB.instantiate("NativeBlockPrefab")
	if _block_word!=word:
		if not _block_asset.configure(PackedInt32Array([0,0,0,word])):busy=false;reason="Selected block is unavailable";return false
		_block_word=word
	var recipe:Dictionary=_block_transaction.compile_costs(_block_asset,{})
	var result:Dictionary=recipe
	if recipe.ok:
		result=_block_transaction.begin(blocks,_block_asset,cell,0,{},[])
		# Exactly one canonical cell, no attached models. Reuse the native
		# prepared commit so admission/refusal happens before any inventory debit.
		if result.ok:result=_block_transaction.advance(1,1,1000)
		if result.ok:result=_block_transaction.advance(1,1,1000)
		if result.ok and result.get("status","")=="ready":result=_block_transaction.commit_paid([],inventory,recipe.costs,inventory.snapshot().revision)
		else:result={"ok":false,"reason":result.get("reason","Block preparation unavailable")}
	if not result.ok:_block_transaction.cancel();reason=result.get("reason","Construction refused")
	busy=false;return result.ok

func _prefab_costs(asset: Resource, recipes: Dictionary) -> Dictionary:
	if prefab_transaction==null: prefab_transaction=ClassDB.instantiate("NativePrefabPlacement")
	if not gameplay:return {"ok":true,"costs":PackedInt64Array(),"attached":not prefab_transaction.model_counts(asset).is_empty()}
	var result:Dictionary=prefab_transaction.compile_costs(asset,recipes)
	if not result.ok:reason=result.reason
	return result

func place_prefab(blocks: Node, inventory: RefCounted, asset: Resource, cell: Vector3i, rotation: int, models: Dictionary={}, recipes: Dictionary={}, protections: Array=[]) -> bool:
	if busy or not pending_prefab.is_empty(): return false
	var recipe:=_prefab_costs(asset,recipes)
	if not recipe.ok:return false
	if not recipe.attached: return _apply(inventory,recipe.costs,blocks.place_prefab.bind(asset,cell,rotation))
	var response: Dictionary={}
	var accepted:=_apply(inventory,recipe.costs,func() -> bool:
		response.merge(prefab_transaction.place(blocks,asset,cell,rotation,models,protections),true)
		return response.get("ok",false))
	if not accepted and response.has("reason"): reason=response.reason
	return accepted

func begin_prefab(blocks: Node, inventory: RefCounted, asset: Resource, cell: Vector3i, rotation: int, models: Dictionary, recipes: Dictionary, protections: Array) -> bool:
	if busy or not pending_prefab.is_empty():return false
	var recipe:=_prefab_costs(asset,recipes)
	if not recipe.ok:return false
	var response: Dictionary=prefab_transaction.begin(blocks,asset,cell,rotation,models,protections)
	if not response.ok:reason=response.reason;return false
	pending_prefab={"inventory":inventory,"costs":recipe.costs,"gameplay":gameplay,"revision":inventory.snapshot().revision}
	reason="Preparing building...";return true

func cancel_prefab() -> bool:
	if busy:return false
	if prefab_transaction!=null and not prefab_transaction.cancel():return false
	pending_prefab={};return true

func advance_prefab(protections: Array) -> Dictionary:
	if pending_prefab.is_empty():return {"ok":false,"status":"failed","reason":"No prepared placement"}
	if gameplay!=pending_prefab.gameplay:
		cancel_prefab();return {"ok":false,"status":"failed","reason":"Construction mode changed"}
	var result: Dictionary=prefab_transaction.advance(2048,16,1000)
	if not result.ok:
		pending_prefab={};reason=result.reason;return result
	if result.status!="ready":return result
	var request:=pending_prefab
	if gameplay and request.inventory.snapshot().revision!=request.revision:
		cancel_prefab();return {"ok":false,"status":"failed","reason":"Inventory changed during preparation"}
	var response: Dictionary={}
	var accepted:=_apply(request.inventory,request.costs,func() -> bool:
		response.merge(prefab_transaction.commit(protections),true)
		return response.get("ok",false))
	pending_prefab={}
	if not accepted:
		prefab_transaction.cancel()
		if response.has("reason"):reason=response.reason
		return {"ok":false,"status":"failed","reason":reason}
	return response

func _apply(inventory: RefCounted, costs: PackedInt64Array, placement: Callable) -> bool:
	if busy: return false
	busy=true
	reason=""
	var before: Dictionary={}
	var debit_revision: int=-1
	if gameplay and not costs.is_empty():
		before=inventory.snapshot()
		var debit: Dictionary=inventory.consume_items(costs,before.revision)
		if not debit.ok:
			reason="Missing construction materials" if debit.reason=="insufficient_items" else ("Invalid construction recipe" if debit.reason=="invalid_costs" else "Inventory changed; try again")
			busy=false
			return false
		debit_revision=debit.revision
	# No await: placement rejection is atomic in NativeBlockWorld. On success its
	# change signals already observe the deducted inventory. Never overwrite a
	# concurrent/reentrant inventory mutation when rolling back a rejected edit.
	var accepted: bool=placement.call()
	if not accepted:
		reason="Placement rejected; materials returned"
		if debit_revision>=0 and not inventory.restore(before,debit_revision).ok:
			reason="Inventory changed during rejected placement; rollback failed"
			push_error(reason)
	busy=false
	return accepted

# Bounded event coordination; native inventory and model stores perform mutations.
func salvage_model(history: RefCounted, collection: Node3D, inventory: RefCounted, identity: int, rewards: PackedInt64Array) -> bool:
	if busy or not gameplay:return false
	if identity<=0 or collection.get_instance(identity).is_empty() or collection.is_removal_protected(identity):
		reason="Object is unavailable or contains stored items";return false
	busy=true
	var before: Dictionary=inventory.snapshot()
	var granted: Dictionary=inventory.grant_items(rewards,before.revision)
	if not granted.ok:
		reason="Make room in your inventory before dismantling";busy=false;return false
	# No await. Removal observers see the reward already committed. A rejected
	# native removal emits no mutation signal; roll back only our own revision.
	var removed: bool=collection.remove_instances(PackedInt64Array([identity]))
	if not removed:
		if not inventory.restore(before,granted.revision).ok:push_error("Salvage rollback rejected after inventory changed")
		reason="Object removal rejected; no salvage taken"
	else:
		# The direct native edit invalidates prior history. Never permit undo to
		# recreate the rewarded object and harvest it repeatedly.
		history.clear_history();reason="Object harvested; materials collected"
	busy=false
	return removed
