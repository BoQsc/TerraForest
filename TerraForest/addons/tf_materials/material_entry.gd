# SPDX-License-Identifier: 0BSD
extends RefCounted
const Catalog = preload("material_catalog.gd")
var catalog: Catalog
func prepare(context: RefCounted) -> bool:
	catalog=Catalog.new()
	return context.provide_state(catalog) and context.provide("material.catalog",context.package_id,catalog)
func activate() -> bool:return true
func quiesce() -> bool:return true
func deactivate() -> void:
	if catalog!=null:catalog.close(); catalog=null
