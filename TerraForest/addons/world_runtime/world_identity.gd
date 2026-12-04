# SPDX-License-Identifier: 0BSD
extends RefCounted
## Frozen admission anchor. Actual native/content/codec owners supply their
## fingerprints once at the service boundary; this object neither scans a world
## per packet nor writes a persistent identity during load/join.
var _descriptor:Dictionary={}
var _session_world:=""
static func _digest(value:Variant)->bool:
	return value is String and value.length()==64 and value.to_lower()==value and value.is_valid_hex_number(false)
func configure(archive:RefCounted,lineage:PackedByteArray,physics:String,content:String,codecs:String)->bool:
	if not _descriptor.is_empty() or archive==null or not archive.has_method("checkpoint_identity") or lineage.size() not in [0,32]:return false
	if not _digest(physics) or not _digest(content) or not _digest(codecs):return false
	var checkpoint:PackedByteArray=archive.checkpoint_identity()
	if checkpoint.size()!=32 or not ClassDB.class_exists("NativeReplication"):return false
	var world:String=lineage.hex_encode() if lineage.size()==32 else "legacy-checkpoint-v1:"+checkpoint.hex_encode()
	_descriptor={"protocol":ClassDB.class_get_integer_constant("NativeReplication","VERSION"),"world":world,"checkpoint":checkpoint.hex_encode(),"physics":physics,"content":content,"codecs":codecs}
	_session_world=world;return true
func descriptor()->Dictionary:return _descriptor.duplicate()
func session_world()->String:return _session_world
func compare(remote:Dictionary,adopt_verified:bool=false)->Dictionary:
	if _descriptor.is_empty() or remote.size()!=6:return {"ok":false,"reason":"world_identity_unavailable"}
	for key:String in _descriptor:
		if not remote.has(key):return {"ok":false,"reason":"world_descriptor_shape"}
	if not remote.protocol is int or remote.protocol!=_descriptor.protocol:return {"ok":false,"reason":"session_protocol_mismatch"}
	if not remote.world is String or (not _digest(remote.world) and not (remote.world.begins_with("legacy-checkpoint-v1:") and _digest(remote.world.trim_prefix("legacy-checkpoint-v1:")))):return {"ok":false,"reason":"world_key_invalid"}
	for key:String in ["checkpoint","physics","content","codecs"]:
		if not _digest(remote[key]) or remote[key]!=_descriptor[key]:return {"ok":false,"reason":key+"_mismatch"}
	if remote.world!=_descriptor.world and not _descriptor.world.begins_with("legacy-checkpoint-v1:"):return {"ok":false,"reason":"world_lineage_mismatch"}
	# A legacy reader may adopt the host key only in RAM after the full anchor,
	# physics, content and codec proof. It never rewrites its personal save.
	if adopt_verified:_session_world=remote.world
	return {"ok":true,"world":remote.world}
