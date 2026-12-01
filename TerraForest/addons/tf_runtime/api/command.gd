# SPDX-License-Identifier: 0BSD
extends RefCounted
## A bounded mutation request. Actor identity comes from the admitted host
## session, never from this packet. Domain methods own semantic validation.
## Use stable IDs or versioned binary payloads for larger domain operations.
const VERSION := 1
const MAX_ARGUMENTS := 8
const MAX_PACKET_BYTES := 4096
var request_id: int
var operation: StringName
var arguments: Array
var expected_revision: int
var _valid_values:=true

func _init(number: int = 0, method: StringName = &"", values: Array = [], revision: int = -1) -> void:
	request_id = number; operation = method
	expected_revision = revision
	_valid_values=values.size()<=MAX_ARGUMENTS
	if _valid_values:
		for value:Variant in values:
			if not valid_argument(value):_valid_values=false;break
	# Validate before recursive duplication, including in-process cyclic values.
	arguments = values.duplicate(true) if _valid_values else []

## Snapshot once at dispatch so later caller edits cannot alter a receipt.
func snapshot() -> Dictionary:
	if not _valid_values:return {"ok":false}
	if request_id < 1 or request_id > 0xffffffff or expected_revision < 0: return {"ok": false}
	if not valid_operation(operation): return {"ok": false}
	if arguments.size() > MAX_ARGUMENTS: return {"ok": false}
	for value: Variant in arguments:
		if not valid_argument(value): return {"ok": false}
	var values := arguments.duplicate(true)
	var encoded := var_to_bytes([VERSION,request_id,operation,expected_revision,values])
	if encoded.size() > MAX_PACKET_BYTES: return {"ok": false}
	return {"ok": true, "id": request_id, "operation": operation, "revision": expected_revision, "arguments": values, "encoded": encoded}

static func valid_argument(value: Variant) -> bool:
	return _valid_value(value,0,[MAX_PACKET_BYTES,256])

## The wire carries bounded Godot values, never live objects or handles. This is
## one value codec; callable reflection remains the only argument/type schema.
static func _valid_value(value:Variant,depth:int,budget:Array)->bool:
	if depth>8 or budget[0]<0 or budget[1]<=0:return false
	budget[1]-=1
	match typeof(value):
		TYPE_NIL,TYPE_BOOL,TYPE_INT,TYPE_VECTOR3I:budget[0]-=32
		TYPE_FLOAT:
			if not is_finite(value):return false
			budget[0]-=16
		TYPE_STRING,TYPE_STRING_NAME:
			if str(value).length()>MAX_PACKET_BYTES:return false
			budget[0]-=str(value).to_utf8_buffer().size()+8
		TYPE_VECTOR3,TYPE_TRANSFORM3D:
			if not value.is_finite():return false
			budget[0]-=64
		TYPE_AABB:
			if not value.position.is_finite() or not value.size.is_finite():return false
			budget[0]-=32
		TYPE_PACKED_BYTE_ARRAY:
			if value.size()>MAX_PACKET_BYTES:return false
			budget[0]-=value.size()+8
		TYPE_PACKED_INT32_ARRAY:
			if value.size()>MAX_PACKET_BYTES/4:return false
			budget[0]-=value.size()*4+8
		TYPE_ARRAY:
			if value.size()>256 or value.get_typed_builtin()==TYPE_OBJECT:return false
			budget[0]-=8
			for member:Variant in value:
				if not _valid_value(member,depth+1,budget):return false
		TYPE_DICTIONARY:
			if value.size()>256 or value.get_typed_key_builtin()==TYPE_OBJECT or value.get_typed_value_builtin()==TYPE_OBJECT:return false
			budget[0]-=8
			for key:Variant in value:
				if typeof(key) not in [TYPE_INT,TYPE_STRING,TYPE_STRING_NAME] or not _valid_value(key,depth+1,budget) or not _valid_value(value[key],depth+1,budget):return false
		_:return false
	return budget[0]>=0

## Namespace segments come from host/provider identity; the last segment is
## the actual reflected method. No second argument or method schema is authored.
static func valid_operation(value: StringName) -> bool:
	var text := str(value)
	if text.is_empty() or text.length() > 128: return false
	var parts := text.split(".")
	for part: String in parts:
		if not part.is_valid_identifier(): return false
	return not parts[-1].begins_with("_")
