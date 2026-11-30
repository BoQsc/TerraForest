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

func _init(number: int = 0, method: StringName = &"", values: Array = [], revision: int = -1) -> void:
	request_id = number; operation = method
	arguments = values.duplicate(true); expected_revision = revision

## Snapshot once at dispatch so later caller edits cannot alter a receipt.
func snapshot() -> Dictionary:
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
	match typeof(value):
		TYPE_BOOL, TYPE_INT: return true
		TYPE_FLOAT: return is_finite(value)
		TYPE_STRING, TYPE_STRING_NAME: return str(value).length() <= MAX_PACKET_BYTES
		TYPE_VECTOR3: return value.is_finite()
		TYPE_TRANSFORM3D: return value.is_finite()
		TYPE_PACKED_BYTE_ARRAY: return value.size() <= MAX_PACKET_BYTES
	return false

## Namespace segments come from host/provider identity; the last segment is
## the actual reflected method. No second argument or method schema is authored.
static func valid_operation(value: StringName) -> bool:
	var text := str(value)
	if text.is_empty() or text.length() > 128: return false
	var parts := text.split(".")
	for part: String in parts:
		if not part.is_valid_identifier(): return false
	return not parts[-1].begins_with("_")
