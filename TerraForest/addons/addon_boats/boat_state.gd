# SPDX-License-Identifier: 0BSD
extends RefCounted
const DEFAULT_PAINT := Color(.055,.385,.415,1)
## Stable per-boat bytes belong to the native fleet's opaque state field.
## Absent packages never decode or rewrite them. Unknown versions fail closed.
static func valid_paint(color: Color) -> bool:
	return is_finite(color.r) and is_finite(color.g) and is_finite(color.b) and is_finite(color.a) and color.r>=0 and color.r<=1 and color.g>=0 and color.g<=1 and color.b>=0 and color.b<=1 and color.a==1
static func encode(color: Color, label: String) -> PackedByteArray:
	var name := label.to_utf8_buffer()
	if not valid_paint(color) or name.size()>96: return PackedByteArray([0])
	var data := PackedByteArray(); data.resize(24)
	data.encode_u32(0,0x54424654); data.encode_u16(4,1); data.encode_u16(6,name.size())
	data.encode_float(8,color.r); data.encode_float(12,color.g); data.encode_float(16,color.b); data.encode_float(20,color.a)
	data.append_array(name)
	return data
static func decode(data: PackedByteArray) -> Dictionary:
	if data.is_empty(): return {"ok":true,"paint":DEFAULT_PAINT,"name":"Rowboat"}
	if data.size()<24 or data.size()>120 or data.decode_u32(0)!=0x54424654 or data.decode_u16(4)!=1 or data.decode_u16(6)!=data.size()-24: return {"ok":false}
	var color := Color(data.decode_float(8),data.decode_float(12),data.decode_float(16),data.decode_float(20))
	var label := data.slice(24).get_string_from_utf8()
	if not valid_paint(color) or label.to_utf8_buffer()!=data.slice(24): return {"ok":false}
	return {"ok":true,"paint":color,"name":label}
