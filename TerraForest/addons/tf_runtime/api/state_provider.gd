# SPDX-License-Identifier: 0BSD
extends RefCounted
## One package-owned opaque state. Implement capture/validate/restore once; the
## host discovers this actual object. Callbacks run at main-thread boundaries.
## Required unavailable state refuses restoration; optional state stays dormant.
## Emit once after a committed state change. The owning save store connects
## automatically; restoration and retired owners do not dirty a loaded world.
signal changed
const Manifest = preload("../engine/package_manifest.gd")
const MAX_PAYLOAD := 64 * 1024 * 1024 - 4096
const HEADER := 20
var identity: String
var schema_version := 1
var required := false
## Disclosure is semantic: reflection cannot infer privacy. Declare once on
## the real owner; unknown, retired and all other state remains private.
var public_state := false
var references := PackedStringArray()

func _init(stable_identity: String = "") -> void:
	identity = stable_identity

func capture_state() -> PackedByteArray: return PackedByteArray()
## Side-effect-free capture readiness. Asynchronous owners keep preparation
## and publication outside snapshots; ordinary synchronous owners need no override.
func quiesce() -> bool: return true
func validate_state(_payload: PackedByteArray, _schema: int) -> bool: return false
func restore_state(_payload: PackedByteArray, _schema: int) -> bool: return false

## Retains the existing native archive's bounded identifier format. The original
## namespaced identity is also embedded and checked, so collisions cannot alias.
static func section_name(stable_identity: String) -> String:
	return "package_" + stable_identity.sha256_text().substr(0, 40)

static func encode_record(provider: RefCounted, payload: PackedByteArray) -> PackedByteArray:
	if not Manifest.valid_id(provider.identity) or provider.schema_version < 1 or provider.schema_version > 0x7fffffff or payload.size() > MAX_PAYLOAD or provider.references.size() > 32: return PackedByteArray()
	var name: PackedByteArray = provider.identity.to_utf8_buffer()
	var result := PackedByteArray(); result.resize(HEADER)
	result.encode_u32(0, 0x53504654) # TFPS, package state envelope.
	result.encode_u16(4, 1); result.encode_u16(6, int(provider.required))
	result.encode_u32(8, provider.schema_version); result.encode_u16(12, name.size())
	result.encode_u16(14, provider.references.size()); result.encode_u32(16, payload.size())
	result.append_array(name)
	for reference: String in provider.references:
		if not Manifest.valid_id(reference): return PackedByteArray()
		var data := reference.to_utf8_buffer(); var offset := result.size()
		result.resize(offset + 2); result.encode_u16(offset, data.size()); result.append_array(data)
	result.append_array(payload)
	return result

static func decode_record(data: PackedByteArray, include_payload: bool = true) -> Dictionary:
	if data.size() < HEADER or data.decode_u32(0) != 0x53504654 or data.decode_u16(4) != 1 or data.decode_u16(6) > 1: return {"ok": false}
	var schema := data.decode_u32(8); var length := data.decode_u16(12)
	var count := data.decode_u16(14); var payload_size := data.decode_u32(16)
	if schema < 1 or schema > 0x7fffffff or length < 1 or length > 96 or count > 32 or payload_size > MAX_PAYLOAD or HEADER + length > data.size(): return {"ok": false}
	var name_bytes := data.slice(HEADER, HEADER + length); var name := name_bytes.get_string_from_utf8()
	if not Manifest.valid_id(name) or name.to_utf8_buffer() != name_bytes: return {"ok": false}
	var cursor := HEADER + length; var refs := PackedStringArray()
	for _index: int in range(count):
		if cursor + 2 > data.size(): return {"ok": false}
		var size := data.decode_u16(cursor); cursor += 2
		if size < 1 or size > 96 or cursor + size > data.size(): return {"ok": false}
		var bytes := data.slice(cursor, cursor + size); var reference := bytes.get_string_from_utf8(); cursor += size
		if not Manifest.valid_id(reference) or reference.to_utf8_buffer() != bytes: return {"ok": false}
		refs.append(reference)
	if cursor + payload_size != data.size(): return {"ok": false}
	return {"ok": true, "identity": name, "schema": schema, "required": bool(data.decode_u16(6)), "references": refs, "payload": data.slice(cursor) if include_payload else PackedByteArray()}
