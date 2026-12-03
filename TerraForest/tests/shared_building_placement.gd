# SPDX-License-Identifier: 0BSD
extends SceneTree
## G02 native atomic-site primitive. Paid placement/UI/recovery are separate
## M05 gates; this fixture creates no saved world or imported art.
var checks:=0
var failures:=0
var owned:Array[Node]=[]
var meshes:Dictionary={}
var target:Node3D
var target_a:Node3D
var target_b:Node3D
var expected_cells:=PackedByteArray()
var expected_models:Dictionary={}
var watching:=false
var observations:Array[bool]=[]
var origin:=Vector3i(-8,-4,-8)
var size:=Vector3i.ONE*16
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func blocks()->Node3D:
	var node:Node3D=ClassDB.instantiate("NativeBlockWorld");root.add_child(node);owned.append(node);return node
func batch(id:String)->Node3D:
	var node:Node3D=ClassDB.instantiate("NativeStaticBatch");node.configure_collision_only()
	var mesh:=BoxMesh.new();mesh.size=Vector3.ONE
	node.configure_asset(id,mesh);root.add_child(node);owned.append(node);meshes[node.get_instance_id()]=mesh;return node
func put(node:Node3D,id:int,position:Vector3)->bool:
	var poses:Array[Transform3D]=[Transform3D(Basis.IDENTITY,position)]
	return node.upsert_transforms(PackedInt64Array([id]),poses)
func cell_bytes(node:Node3D,at:Vector3i=Vector3i(-8,-4,-8),extent:Vector3i=Vector3i(16,16,16))->PackedByteArray:
	var state:Dictionary=node.cell_patch_state();return node.capture_cell_patch(at,extent,state.revision,state.epoch)
func model_bytes(node:Node3D)->PackedByteArray:
	var state:Dictionary=node.placement_patch_state();return node.capture_placement_patch(origin,size,state.revision,state.owner)
func models()->Dictionary:return {"fixture/a":target_a,"fixture/b":target_b}
func states()->Dictionary:return {"fixture/a":target_a.placement_patch_state(),"fixture/b":target_b.placement_patch_state()}
func snapshot()->Array:return [target.capture_snapshot(),target_a.capture_snapshot(),target_b.capture_snapshot()]
func prepare(transaction:RefCounted,cells:Variant=null,records:Variant=null)->Dictionary:
	if cells==null:cells=expected_cells
	if records==null:records=expected_models
	var state:Dictionary=target.cell_patch_state()
	return transaction.begin(target,cells,state.revision,state.epoch,models(),records,states())
func observe()->void:
	if watching:observations.append(cell_bytes(target)==expected_cells and model_bytes(target_a)==expected_models["fixture/a"] and model_bytes(target_b)==expected_models["fixture/b"])
func _initialize()->void:run.call_deferred()
func run()->void:
	check(ClassDB.class_exists("NativeStructurePatchTransaction"),"matched native runtime exposes coordinated site projection")
	if not ClassDB.class_exists("NativeStructurePatchTransaction"):quit(1);return
	var transaction:RefCounted=ClassDB.instantiate("NativeStructurePatchTransaction")
	var source:=blocks();target=blocks()
	var source_a:=batch("fixture/a");var source_b:=batch("fixture/b")
	target_a=batch("fixture/a");target_b=batch("fixture/b")
	check(source.set_cells(PackedInt32Array([-2,0,-1,65,1,0,1,33])) and target.set_cells(PackedInt32Array([-2,0,-1,1,2,0,2,1,80,0,0,33])),"source and target have different signed native cells and an unrelated outside cell")
	check(put(source_a,7,Vector3(1,.5,1)) and put(source_a,9,Vector3(3,.5,1)) and put(source_b,15,Vector3(-3,.5,-2)),"authority fixture has exact stable model IDs and transforms")
	check(put(target_a,7,Vector3(1,.5,3)) and put(target_a,99,Vector3(60,.5,0)) and put(target_b,15,Vector3(-4,.5,-4)),"client fixture retains unrelated outside model identity")
	expected_cells=cell_bytes(source);expected_models={"fixture/a":model_bytes(source_a),"fixture/b":model_bytes(source_b)}
	check(not expected_cells.is_empty() and not expected_models["fixture/a"].is_empty() and not expected_models["fixture/b"].is_empty(),"existing native patch codecs capture every candidate member")
	var before:=snapshot()
	check(prepare(transaction).ok and snapshot()==before,"preparation validates and stages all members without live mutation")
	check(not prepare(transaction).ok and snapshot()==before,"one transaction cannot overwrite an existing prepared candidate")
	target.changed.connect(observe);target_a.changed.connect(observe);target_b.changed.connect(observe);watching=true
	var committed:Dictionary=transaction.commit();watching=false
	check(committed.ok and committed.status=="committed" and committed.changes>0 and committed.model_changes==3,"native commit installs blocks and both model owners together")
	check(observations.size()==3 and not observations.has(false),"every public change observer sees all committed native members and query state")
	check(cell_bytes(target)==expected_cells and model_bytes(target_a)==expected_models["fixture/a"] and model_bytes(target_b)==expected_models["fixture/b"],"published site exactly matches authority cell/model packets")
	check(target.get_cell(Vector3i(80,0,0))==33 and target_a.placement_patch_members(model_bytes(target_a)).ids==PackedInt64Array([7,9]),"outside cells and exact inside IDs are preserved without respawn")
	var block_state:Dictionary=target.cell_patch_state();var model_states:=states();before=snapshot()
	observations.clear();watching=true
	check(prepare(transaction).ok and transaction.commit().ok,"duplicate native projection is a successful no-op")
	watching=false
	check(snapshot()==before and target.cell_patch_state()==block_state and states()==model_states and observations.is_empty(),"no-op projection creates no history/revision/notification churn")
	check(source.set_cells(PackedInt32Array([0,2,0,97])) and put(source_a,7,Vector3(1,.5,2)),"next authority revision changes both cells and a model")
	expected_cells=cell_bytes(source);expected_models["fixture/a"]=model_bytes(source_a)
	var bad:Dictionary=expected_models.duplicate();bad["fixture/b"]=expected_models["fixture/b"].duplicate();bad["fixture/b"][0]^=1
	check(not prepare(transaction,expected_cells,bad).ok and snapshot()==before,"bad final model packet cannot expose an earlier valid block/model candidate")
	var large:=PackedByteArray();large.resize(1048577)
	check(not prepare(transaction,large).ok and snapshot()==before,"aggregate packet byte ceiling refuses before preparing live data")
	var wide:PackedByteArray=cell_bytes(source,Vector3i(-64,0,0),Vector3i(128,1,1))
	check(not wide.is_empty() and not prepare(transaction,wide).ok and snapshot()==before,"coordinated site keeps its 64-per-axis ceiling without reducing standalone patch support")
	var stale:Dictionary=target.cell_patch_state()
	check(not transaction.begin(target,expected_cells,stale.revision-1,stale.epoch,models(),expected_models,states()).ok and snapshot()==before,"stale block owner refuses before any candidate publication")
	var wrong_states:=states();wrong_states["fixture/b"].owner+=1
	check(not transaction.begin(target,expected_cells,stale.revision,stale.epoch,models(),expected_models,wrong_states).ok and snapshot()==before,"a foreign model owner cannot receive an otherwise valid coordinated patch")
	check(prepare(transaction).ok and put(target_b,100,Vector3(62,.5,0)),"external model mutation can invalidate a prepared transaction")
	before=snapshot()
	check(not transaction.commit().ok and snapshot()==before,"stale final owner preserves all current records including the external mutation")
	check(prepare(transaction).ok,"new candidate can be prepared after stale refusal")
	target_a.set_removal_protected(7,true);before=snapshot()
	check(not transaction.commit().ok and snapshot()==before,"a newly protected identity invalidates commit even without a geometry revision")
	target_a.set_removal_protected(7,false)
	check(prepare(transaction).ok,"candidate prepares before edit-admission refusal")
	target.set_edit_admission(func(_bounds:AABB)->bool:return false);before=snapshot()
	check(not transaction.commit().ok and snapshot()==before,"block admission refusal cannot partially replace attached models")
	target.set_edit_admission(Callable())
	check(prepare(transaction).ok,"candidate prepares for reentrant admission test")
	var reentered:Array=[]
	target.set_edit_admission(func(_bounds:AABB)->bool:reentered.append(transaction.cancel());put(target_a,99,Vector3(61,.5,0));return true)
	var previous_blocks:PackedByteArray=target.capture_snapshot();var previous_b:PackedByteArray=target_b.capture_snapshot()
	check(not transaction.commit().ok and reentered==[false] and target.capture_snapshot()==previous_blocks and target_b.capture_snapshot()==previous_b,"reentrant cancellation is refused and post-admission owner checks prevent partial publication")
	target.set_edit_admission(Callable())
	check(prepare(transaction).ok,"candidate prepares after reentrant refusal")
	before=snapshot();var mesh:BoxMesh=meshes[target_b.get_instance_id()]
	# Resource mutation can change prototype bounds without a placement edit.
	# Resolve it from the caller-owned procedural fixture rather than peer paths.
	if mesh is BoxMesh:mesh.size=Vector3.ONE*2
	check(not transaction.commit().ok and snapshot()==before,"prototype mutation after preparation cannot install obsolete model bounds")
	if mesh is BoxMesh:mesh.size=Vector3.ONE
	check(prepare(transaction).ok and transaction.cancel() and snapshot()==before,"explicit cancellation releases a valid prepared candidate without publication")
	check(not transaction.commit().ok,"cancelled candidate cannot subsequently commit")
	check(prepare(transaction).ok,"complete candidate prepares before final document-generation guard")
	before=snapshot()
	check(not transaction.commit(true,func()->bool:return false).ok and snapshot()==before,"stale dependent document guard refuses all native world publication")
	check(prepare(transaction).ok,"complete candidate prepares for coordinated view publication")
	observations.clear();watching=true
	check(transaction.commit(true).ok and observations.is_empty(),"deferred native commit installs every query record without exposing scene notifications")
	check(not transaction.cancel() and not prepare(transaction).ok,"installed records cannot be cancelled or reused before their notifications publish")
	check(transaction.publish() and not observations.is_empty() and not observations.has(false) and not transaction.publish(),"coordinator publishes coherent records once after companion views are installed")
	watching=false;previous_blocks=target.capture_snapshot()
	check(prepare(transaction).ok,"candidate prepares before target lifetime ends")
	target_b.free()
	check(not transaction.commit().ok and target.capture_snapshot()==previous_blocks,"destroyed owner is resolved weakly and refuses before surviving blocks change")
	transaction.cancel()
	paid_boundary()
	placement_jobs()
	for node:Node in owned:
		if is_instance_valid(node):node.free()
	await process_frame
	print("SHARED_BUILDING_PLACEMENT_NATIVE checks=",checks," failures=",failures)
	quit(int(failures>0))

func paid_ready(tx:RefCounted,node:Node3D,asset:Resource,at:Vector3i)->bool:
	if not tx.begin(node,asset,at,0,{},[]).ok:return false
	for step:int in 100:
		var progress:Dictionary=tx.advance(2048,16,1000)
		if not progress.ok:return false
		if progress.status=="ready":return true
	return false
func paid_boundary()->void:
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	inventory.register_item(101,1000);inventory.register_item(102,1000);inventory.grant(101,20,0)
	var node:=blocks();var asset:Resource=ClassDB.instantiate("NativeBlockPrefab")
	asset.configure(PackedInt32Array([0,0,0,1,1,0,0,1]))
	var tx:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var recipe:Dictionary=tx.compile_costs(asset,{})
	check(recipe.ok and recipe.costs==PackedInt64Array([101,2]),"paid proof compiles the original native material recipe")
	var baseline:PackedByteArray=node.capture_snapshot();var before:Dictionary=inventory.snapshot()
	check(paid_ready(tx,node,asset,Vector3i.ZERO) and not tx.commit_paid([],RefCounted.new(),recipe.costs,before.revision).ok and inventory.snapshot()==before and node.capture_snapshot()==baseline,"non-native inventory cannot enter the debit/publication boundary")
	tx.cancel();paid_ready(tx,node,asset,Vector3i.ZERO)
	check(not tx.commit_paid([],inventory,PackedInt64Array([101,999]),before.revision).ok and inventory.snapshot()==before and node.capture_snapshot()==baseline,"insufficient materials refuse before prepared native geometry becomes visible")
	paid_ready(tx,node,asset,Vector3i.ZERO)
	check(not tx.commit_paid([],inventory,recipe.costs,before.revision+1).ok and inventory.snapshot()==before and node.capture_snapshot()==baseline,"stale host inventory refuses without debit or placement")
	paid_ready(tx,node,asset,Vector3i.ZERO)
	node.set_edit_admission(func(_bounds:AABB)->bool:return false)
	check(not tx.commit_paid([],inventory,recipe.costs,before.revision).ok and inventory.snapshot()==before and node.capture_snapshot()==baseline,"edit-admission refusal leaves materials and every native record intact")
	node.set_edit_admission(Callable());paid_ready(tx,node,asset,Vector3i.ZERO)
	var reentry:Array=[]
	node.set_edit_admission(func(_bounds:AABB)->bool:reentry.append(tx.cancel());inventory.grant(102,1,inventory.snapshot().revision);return true)
	check(not tx.commit_paid([],inventory,recipe.costs,before.revision).ok and reentry==[false] and node.capture_snapshot()==baseline and inventory.snapshot().revision==before.revision+1,"arbitrary admission cannot cancel pending storage or charge after an intervening inventory mutation")
	node.set_edit_admission(Callable());before=inventory.snapshot();paid_ready(tx,node,asset,Vector3i.ZERO)
	var observations:Array=[]
	node.changed.connect(func():observations.append(inventory.snapshot().revision==before.revision+1 and node.get_cell(Vector3i.ZERO)==1 and node.get_cell(Vector3i(1,0,0))==1))
	var result:Dictionary=tx.commit_paid([],inventory,recipe.costs,before.revision)
	check(result.ok and result.status=="committed" and observations==[true] and inventory.snapshot().slots[0].count==18,"successful paid placement exposes the exact debit and all geometry together to public observers")
	var placed:PackedByteArray=node.capture_snapshot();var charged:Dictionary=inventory.snapshot()
	check(not tx.commit_paid([],inventory,recipe.costs,before.revision).ok and node.capture_snapshot()==placed and inventory.snapshot()==charged,"a repeated native commit cannot place or charge a second time")

func placement_jobs()->void:
	var service:RefCounted=preload("res://addons/addon_shared_building/placement_service.gd").new()
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	inventory.register_item(101,1000);inventory.grant(101,20,0)
	var node:=blocks();var empty:PackedByteArray=node.capture_snapshot()
	var protections:=func()->Array:return []
	var readiness:=func(_bounds:AABB)->bool:return true
	check(not service.configure(node,{},inventory,Vector3i.ZERO,Vector3i.ONE*65,{},protections,readiness).ok,"authority site rejects dimensions above the frozen64-cell bound")
	check(service.configure(node,{},inventory,Vector3i.ZERO,Vector3i.ONE*16,{},protections,readiness).ok and service.quiesce(),"headless authority configures a resident native site without a HUD or focus requirement")
	var asset:Resource=ClassDB.instantiate("NativeBlockPrefab");asset.configure(PackedInt32Array([0,0,0,1]));asset.set_meta("tf_variant_id","a".repeat(32));asset.set_meta("tf_variant_schema",1)
	var intent:="b".repeat(32);var fingerprint:="c".repeat(64);var balance:Dictionary=inventory.snapshot()
	var accepted:Dictionary=service.begin(2,intent,asset,fingerprint,Vector3i.ONE,0,7)
	check(accepted.ok and accepted.status=="preparing" and service.busy() and inventory.snapshot()==balance and node.capture_snapshot()==empty,"acceptance reserves one immutable ticket without debit or optimistic native placement")
	var repeated:Dictionary=service.begin(2,intent,asset,fingerprint,Vector3i.ONE,0,7)
	check(repeated.ok and repeated.ticket==accepted.ticket and repeated.duplicate and service._outcomes.size()==1,"retry during preparation returns the exact same ticket")
	check(not service.begin(2,intent,asset,fingerprint,Vector3i(2,1,1),0,7).ok and not service.begin(2,"d".repeat(32),asset,fingerprint,Vector3i(2,1,1),0,7).ok,"colliding intent and competing job cannot create another reservation")
	var pending_bytes:PackedByteArray=service.capture_snapshot()
	var recovered:RefCounted=service.get_script().new()
	check(not pending_bytes.is_empty() and recovered.restore_snapshot(pending_bytes) and recovered.outcome(2,accepted.ticket).status=="refused" and inventory.snapshot()==balance and node.capture_snapshot()==empty,"recovery cancels a preparing ticket without recreating a charge or native job")
	recovered.close()
	var captures:Array=[];node.changed.connect(func():captures.append(service.capture_outcomes()))
	var result:Dictionary={}
	for step:int in 100:
		result=service.advance(7)
		if result.get("status")!="preparing":break
	check(result.get("ok",false) and result.status=="placed" and inventory.snapshot().slots[0].count==19 and node.get_cell(Vector3i.ONE)==1,"bounded native advancement finishes the authority ticket with one exact debit")
	check(captures==[{}] and not service.capture_outcomes().is_empty() and service.quiesce(),"reentrant world notifications cannot capture outcomes midway through debit/publication; terminal data is available afterwards")
	balance=inventory.snapshot();var placed:PackedByteArray=node.capture_snapshot()
	repeated=service.begin(2,intent,asset,fingerprint,Vector3i.ONE,0,7)
	check(repeated.ok and repeated.status=="placed" and repeated.ticket==accepted.ticket and inventory.snapshot()==balance and node.capture_snapshot()==placed,"lost terminal response retry returns the saved in-memory outcome without another charge")
	var completed_bytes:PackedByteArray=service.capture_snapshot();recovered=service.get_script().new()
	check(recovered.restore_snapshot(completed_bytes) and recovered.outcome(2,accepted.ticket).status=="placed","native archive restores the terminal ticket and exact bounded site checkpoint")
	var other:=blocks()
	check(not recovered.configure(other,{},inventory,Vector3i.ZERO,Vector3i.ONE*16,{},protections,readiness).ok and other.stats().cells==0 and inventory.snapshot()==balance,"saved site mismatch refuses binding without overwriting live geometry or inventory")
	check(recovered.configure(node,{},inventory,Vector3i.ZERO,Vector3i.ONE*16,{},protections,readiness).ok and recovered.begin(2,intent,asset,fingerprint,Vector3i.ONE,0,9).status=="placed" and inventory.snapshot()==balance,"matching restored owners recover the same completed outcome across a new content epoch without debit")
	recovered.close()
	check(service.outcome(1,accepted.ticket).is_empty() and service.outcome(2,accepted.ticket).status=="placed","another actor cannot query a private ticket as its own")
	accepted=service.begin(2,"e".repeat(32),asset,fingerprint,Vector3i(3,1,1),0,7)
	result=service.advance(8)
	check(accepted.ok and not result.ok and result.status=="refused" and inventory.snapshot()==balance and node.capture_snapshot()==placed,"content changes cancel preparing work with a retained refusal and no debit")
	accepted=service.begin(2,"f".repeat(32),asset,fingerprint,Vector3i(4,1,1),0,8)
	asset.configure(PackedInt32Array([0,0,0,33]))
	result=service.advance(8)
	check(accepted.ok and not result.ok and result.status=="refused" and inventory.snapshot()==balance and node.capture_snapshot()==placed,"native source mutation after ticket acceptance refuses before geometry or materials change")
	service.close()
	check(not service.configured() and not service.busy(),"authority job cleanup releases its native owners without recurring scene work")
