# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_content/prefab_catalog.gd"
## Session definitions use the ordinary catalog/lease contract. Received choices
## are ephemeral; no personal-library file is created by a client projection.
func _source_choices(_context:RefCounted)->Array[Dictionary]:return _choices
func replace(assets:Array[Resource],owner:String,notify:bool=true)->void:
	var next:Array[Dictionary]=[]
	for asset:Resource in assets:next.append({"id":asset.get_meta("tf_variant_id"),"asset":asset,"package":owner})
	_choices=next
	if notify:changed.emit()
