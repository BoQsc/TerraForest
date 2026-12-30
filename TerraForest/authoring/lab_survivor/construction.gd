# SPDX-License-Identifier: 0BSD
# The legacy MeshLibrary baker needs wrist-local geometry in construction order.
extends RefCounted

static func digest(data:PackedByteArray) -> String:
	var context := HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update(data)
	return context.finish().hex_encode()

static func extract(data:PackedByteArray) -> PackedByteArray:
	if data.size()<28 or data.decode_u32(0)!=0x46546c67:return PackedByteArray()
	var size := data.decode_u32(12)
	var doc = JSON.parse_string(data.slice(20,20+size).get_string_from_utf8())
	if not doc is Dictionary:return PackedByteArray()
	var info:Dictionary = doc.get("extras",{}).get("terraForest",{})
	if info.is_empty():return data
	var view:Dictionary = doc.bufferViews[int(info.construction)]
	var start := 28+size+int(view.byteOffset)
	var source := data.slice(start,start+int(view.byteLength))
	return source if digest(source)==info.constructionSHA256 else PackedByteArray()
