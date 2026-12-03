# SPDX-License-Identifier: 0BSD
extends RefCounted
## One bounded authority job. Native preparation, recipe compilation and the
## debit/publication boundary own numeric work; callbacks only coordinate state.
signal changed
signal finished(ticket:String,result:Dictionary)
const Wire=preload("res://addons/addon_network_peer/wire.gd")
const MAX_OUTCOMES:=32
const MAX_BYTES:=128*1024
var _blocks:WeakRef
var _collections:Dictionary={}
var _inventory:RefCounted
var _origin:=Vector3i.ZERO
var _size:=Vector3i.ZERO
var _recipes:Dictionary={}
var _protections:Callable
var _readiness:Callable
var _transaction:RefCounted
var _pending:Dictionary={}
var _outcomes:Dictionary={}
var _keys:Dictionary={}
var _generation:=0
var _committing:=false
var _closed:=false
var _restored:Dictionary={}
var _model_packets:Dictionary={}

func configured()->bool:return _blocks!=null and _blocks.get_ref()!=null and _inventory!=null
func busy()->bool:return _committing or not _pending.is_empty()
func quiesce()->bool:return not busy()
func bounds()->AABB:return AABB(Vector3(_origin),Vector3(_size))
func configure(blocks:Node3D,collections:Dictionary,inventory:RefCounted,origin:Vector3i,size:Vector3i,recipes:Dictionary,protections:Callable,readiness:Callable)->Dictionary:
	if _closed or busy() or blocks==null or blocks.get_class()!=&"NativeBlockWorld" or blocks.get_script()!=null or inventory==null or inventory.get_class()!=&"NativePlayerInventory" or inventory.get_script()!=null:return {"ok":false,"reason":"native_site_owners_required"}
	if size.x<1 or size.y<1 or size.z<1 or size.x>64 or size.y>64 or size.z>64 or collections.size()>16 or not protections.is_valid() or not readiness.is_valid():return {"ok":false,"reason":"bounded_site_and_policy_required"}
	var state:Dictionary=blocks.cell_patch_state()
	var current_cells:PackedByteArray=blocks.capture_cell_patch(origin,size,state.revision,state.epoch)
	if current_cells.is_empty():return {"ok":false,"reason":"site_not_resident"}
	var restored_site:Dictionary=_restored.get("sections",{})
	if restored_site.has("site"):
		var metadata:Dictionary=Wire.decode_value(restored_site.site)
		var keys:Array=collections.keys();keys.sort()
		if not metadata.get("ok",false) or metadata.value!=[origin,size,keys] or restored_site.cells!=current_cells or restored_site.inventory!=inventory.capture_storage_snapshot():return {"ok":false,"reason":"saved_site_checkpoint_mismatch"}
	var selected:Dictionary={};var packets:Dictionary={};var total:=0
	for key:Variant in collections:
		var node:Variant=collections[key]
		if not key is String or not node is Node3D or node.get_class()!=&"NativeStaticBatch" or node.get_script()!=null or node.stats().asset_id!=key:return {"ok":false,"reason":"native_model_owner_required"}
		var version:Dictionary=node.placement_patch_state()
		var bytes:PackedByteArray=node.capture_placement_patch(origin,size,version.revision,version.owner)
		var members:Dictionary=node.placement_patch_members(bytes)
		if not members.get("ok",false):return {"ok":false,"reason":"model_site_not_resident"}
		if restored_site.has("site"):
			var keys:Array=collections.keys();keys.sort()
			if restored_site["model_"+str(keys.find(key))]!=bytes:return {"ok":false,"reason":"saved_model_checkpoint_mismatch"}
		total+=members.ids.size()
		if total>128:return {"ok":false,"reason":"site_instance_limit"}
		selected[key]=weakref(node)
		packets[key]=bytes
	_blocks=weakref(blocks);_collections=selected;_inventory=inventory;_origin=origin;_size=size
	_model_packets=packets
	_recipes=recipes.duplicate(true);_protections=protections;_readiness=readiness;_generation+=1
	changed.emit();return {"ok":true}
func collections()->Dictionary:
	var result:Dictionary={}
	for key:String in _collections:
		var node:Node3D=_collections[key].get_ref()
		if node==null:return {}
		result[key]=node
	return result
func rebind_models(available:Dictionary)->bool:
	if not configured() or busy():return false
	var selected:Dictionary={}
	for key:String in _collections:
		var node:Node3D=available.get(key)
		if node==null or node.get_class()!=&"NativeStaticBatch" or node.get_script()!=null:return false
		var state:Dictionary=node.placement_patch_state()
		if node.capture_placement_patch(_origin,_size,state.revision,state.owner)!=_model_packets.get(key):return false
		selected[key]=weakref(node)
	_collections=selected;_generation+=1;return true
func begin(actor:int,intent:String,asset:Resource,fingerprint:String,at:Vector3i,turns:int,generation:int)->Dictionary:
	if _closed or not configured() or actor<1 or actor>3 or intent.length()!=32 or not intent.is_valid_hex_number(false) or intent!=intent.to_lower():return {"ok":false,"reason":"site_or_intent_unavailable"}
	if asset==null or not asset.is_class("NativeBlockPrefab") or asset.get_script()!=null or fingerprint.length()!=64 or not fingerprint.is_valid_hex_number(false):return {"ok":false,"reason":"native_definition_required"}
	var key:=str(actor)+":"+intent
	if _keys.has(key):
		var prior:Dictionary=_outcomes[_keys[key]]
		if prior.definition!=asset.get_meta("tf_variant_id","") or prior.fingerprint!=fingerprint or prior.origin!=at or prior.turns!=turns:return {"ok":false,"reason":"intent_collision"}
		return {"ok":true,"ticket":prior.ticket,"status":prior.status,"duplicate":true}
	if busy() or _outcomes.size()>=MAX_OUTCOMES:return {"ok":false,"reason":"job_or_outcome_capacity"}
	if asset==null or not asset.is_class("NativeBlockPrefab") or asset.get_script()!=null or turns<0 or turns>3 or not bounds().encloses(asset.placement_bounds(at,turns)):return {"ok":false,"reason":"definition_outside_granted_site"}
	if not _readiness.call(bounds()):return {"ok":false,"reason":"site_not_ready"}
	var models:=collections()
	if models.size()!=_collections.size():return {"ok":false,"reason":"model_owner_unavailable"}
	var transaction:RefCounted=ClassDB.instantiate("NativePrefabPlacement")
	var recipe:Dictionary=transaction.compile_costs(asset,_recipes)
	if not recipe.get("ok",false):return recipe
	var inventory_revision:int=_inventory.snapshot().revision
	if not _inventory.can_afford(recipe.costs,inventory_revision).ok:return {"ok":false,"reason":"missing_shared_materials"}
	var prepared:Dictionary=transaction.begin(_blocks.get_ref(),asset,at,turns,models,_protections.call())
	if not prepared.get("ok",false):return prepared
	var ticket:=Crypto.new().generate_random_bytes(16).hex_encode()
	var outcome:Dictionary={"ticket":ticket,"actor":actor,"intent":intent,"definition":asset.get_meta("tf_variant_id",""),"fingerprint":fingerprint,"origin":at,"turns":turns,"status":"preparing","reason":""}
	if not _valid_outcome(outcome) or Wire.encode_value(outcome).is_empty():transaction.cancel();return {"ok":false,"reason":"outcome_limit"}
	_outcomes[ticket]=outcome;_keys[key]=ticket;_transaction=transaction
	_pending={"ticket":ticket,"inventory_revision":inventory_revision,"site_generation":_generation,"content_generation":generation,"costs":recipe.costs}
	changed.emit();return {"ok":true,"ticket":ticket,"status":"preparing","duplicate":false}
func advance(content_generation:int)->Dictionary:
	if _closed or _pending.is_empty() or _committing:return {"ok":false,"status":"idle"}
	if content_generation!=_pending.content_generation or _generation!=_pending.site_generation or not configured() or not _readiness.is_valid() or not _readiness.call(bounds()):return _finish(false,"Site or content changed before publication")
	var result:Dictionary=_transaction.advance(2048,16,1000)
	if not result.get("ok",false):return _finish(false,result.get("reason","Preparation failed"))
	if result.status!="ready":return {"ok":true,"status":"preparing"}
	# Save capture refuses while arbitrary admission/publication callbacks run.
	# Terminal outcome assignment precedes clearing this guard and notifications.
	_committing=true
	result=_transaction.commit_paid(_protections.call(),_inventory,_pending.costs,_pending.inventory_revision)
	return _finish(result.get("ok",false),result.get("reason",""))
func cancel_pending(reason:String)->Dictionary:
	if _committing or _pending.is_empty():return {"ok":false,"status":"idle"}
	return _finish(false,reason)
func _finish(ok:bool,reason:String)->Dictionary:
	var ticket:String=_pending.ticket
	var record:Dictionary=_outcomes[ticket]
	record["status"]="placed" if ok else "refused";record["reason"]=reason
	if _transaction!=null:_transaction.cancel()
	_transaction=null;_pending.clear();_committing=false
	changed.emit();finished.emit(ticket,record.duplicate(true))
	return {"ok":ok,"status":record.status,"ticket":ticket,"reason":reason}
func outcome(actor:int,ticket:String)->Dictionary:
	var record:Dictionary=_outcomes.get(ticket,{})
	return record.duplicate(true) if record.get("actor") == actor else {}
func capture_outcomes()->Dictionary:
	if _committing:return {}
	var sections:Dictionary={};var total:=0;var keys:Array=_outcomes.keys();keys.sort()
	for i:int in keys.size():
		var bytes:=Wire.encode_value(_outcomes[keys[i]])
		total+=bytes.size()
		if bytes.is_empty() or total>MAX_BYTES:return {}
		sections["outcome_"+str(i)]=bytes
	return sections
func capture_snapshot()->PackedByteArray:
	if _committing:return PackedByteArray()
	if _blocks!=null and not configured():return PackedByteArray()
	var sections:=capture_outcomes()
	if sections.size()!=_outcomes.size():return PackedByteArray()
	sections["terrain"]=PackedByteArray()
	if configured():
		var node:Node3D=_blocks.get_ref();var state:Dictionary=node.cell_patch_state()
		var cells:PackedByteArray=node.capture_cell_patch(_origin,_size,state.revision,state.epoch)
		if cells.is_empty():return PackedByteArray()
		sections["cells"]=cells;sections["inventory"]=_inventory.capture_storage_snapshot()
		var keys:Array=_collections.keys();keys.sort()
		for i:int in keys.size():
			var owner:Node3D=_collections[keys[i]].get_ref()
			var packet:PackedByteArray=_model_packets.get(keys[i],PackedByteArray())
			if owner!=null:
				var version:Dictionary=owner.placement_patch_state()
				packet=owner.capture_placement_patch(_origin,_size,version.revision,version.owner)
				if not packet.is_empty():_model_packets[keys[i]]=packet
			if packet.is_empty():return PackedByteArray()
			sections["model_"+str(i)]=packet
		sections["site"]=Wire.encode_value([_origin,_size,keys])
		if sections.site.is_empty():return PackedByteArray()
	elif not _restored.is_empty():
		for key:String in _restored.sections:
			if not key.begins_with("outcome_"):sections[key]=_restored.sections[key]
	var bytes:PackedByteArray=ClassDB.instantiate("NativeWorldArchive").encode(sections)
	return bytes if bytes.size()<=768*1024 else PackedByteArray()
func prepare_snapshot(bytes:PackedByteArray)->Dictionary:
	if bytes.is_empty() or bytes.size()>768*1024:return {}
	var decoded:Dictionary=ClassDB.instantiate("NativeWorldArchive").decode(bytes)
	if not decoded.get("ok",false):return {}
	var sections:Dictionary=decoded.sections
	if not sections.terrain.is_empty():return {}
	var outcomes:Dictionary={};var keys:Dictionary={};var owners:Array=[]
	var expected:=1
	if sections.has("site"):
		var metadata:Dictionary=Wire.decode_value(sections.site)
		if not metadata.get("ok",false) or not metadata.value is Array or metadata.value.size()!=3:return {}
		var fields:Array=metadata.value
		if not fields[0] is Vector3i or not fields[1] is Vector3i or not fields[2] is Array:return {}
		var extent:Vector3i=fields[1]
		if extent.x<1 or extent.y<1 or extent.z<1 or extent.x>64 or extent.y>64 or extent.z>64 or fields[2].size()>16:return {}
		owners=fields[2]
		if not sections.has("cells") or not sections.has("inventory") or sections.inventory.size() not in [264,392,520]:return {}
		var node:Node3D=ClassDB.instantiate("NativeBlockWorld")
		var valid:bool=node.validate_cell_patch(sections.cells);node.free()
		if not valid or sections.cells.decode_s32(8)!=fields[0].x or sections.cells.decode_s32(12)!=fields[0].y or sections.cells.decode_s32(16)!=fields[0].z or sections.cells.decode_s32(20)!=extent.x or sections.cells.decode_s32(24)!=extent.y or sections.cells.decode_s32(28)!=extent.z:return {}
		var seen:Dictionary={}
		for i:int in owners.size():
			if not owners[i] is String or owners[i].is_empty() or owners[i].length()>96 or seen.has(owners[i]) or not sections.has("model_"+str(i)):return {}
			seen[owners[i]]=true
		expected+=3+owners.size()
	var total:=0
	for i:int in MAX_OUTCOMES:
		var key:="outcome_"+str(i)
		if not sections.has(key):break
		var record:Dictionary=Wire.decode_value(sections[key]);total+=sections[key].size()
		if not record.get("ok",false) or not _valid_outcome(record.value) or total>MAX_BYTES:return {}
		var value:Dictionary=record.value;var intent:String=str(value.actor)+":"+value.intent
		if outcomes.has(value.ticket) or keys.has(intent):return {}
		outcomes[value.ticket]=value;keys[intent]=value.ticket;expected+=1
	if expected!=sections.size():return {}
	return {"sections":sections,"outcomes":outcomes,"keys":keys}
static func _valid_outcome(value:Variant)->bool:
	if not value is Dictionary or value.size()!=9:return false
	for key:String in ["ticket","intent","definition"]:
		if not value.get(key) is String or value[key].length()!=32 or not value[key].is_valid_hex_number(false) or value[key]!=value[key].to_lower():return false
	if not value.get("fingerprint") is String or value.fingerprint.length()!=64 or not value.fingerprint.is_valid_hex_number(false):return false
	return value.get("actor") is int and value.actor>=1 and value.actor<=3 and value.get("origin") is Vector3i and value.get("turns") is int and value.turns>=0 and value.turns<=3 and value.get("status") in ["preparing","placed","refused"] and value.get("reason") is String and value.reason.length()<=512
func restore_snapshot(bytes:PackedByteArray)->bool:
	if busy() or configured():return false
	var next:=prepare_snapshot(bytes)
	if next.is_empty():return false
	for record:Dictionary in next.outcomes.values():
		if record.status=="preparing":record["status"]="refused";record["reason"]="Cancelled on recovery before publication"
	_restored=next;_outcomes=next.outcomes;_keys=next.keys
	return true
func close()->void:
	if _committing:return
	if not _pending.is_empty():_finish(false,"Session closed before publication")
	_closed=true;_blocks=null;_collections.clear();_inventory=null;_recipes.clear();_protections=Callable();_readiness=Callable()
	_model_packets.clear()
