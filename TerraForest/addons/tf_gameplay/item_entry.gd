# SPDX-License-Identifier: 0BSD
extends RefCounted
const Catalog=preload("item_provider.gd")
var catalog:RefCounted
func prepare(context:RefCounted)->bool:
	catalog=Catalog.new();return context.provide_state(catalog) and context.provide("item.catalog",context.package_id,catalog)
func activate()->bool:return true
func quiesce()->bool:return true
func deactivate()->void:
	if catalog!=null:catalog.close()
	catalog=null
