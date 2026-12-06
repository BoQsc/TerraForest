# SPDX-License-Identifier: 0BSD
extends RefCounted
const Catalog=preload("item_provider.gd")
var catalog:RefCounted
var interactions:RefCounted
func prepare(context:RefCounted)->bool:
	catalog=Catalog.new();interactions=preload("interaction_service.gd").new()
	return context.provide_state(catalog) and context.provide("item.catalog",context.package_id,catalog) and interactions.prepare(context)
func activate()->bool:return true
func quiesce()->bool:return true
func deactivate()->void:
	if catalog!=null:catalog.close()
	if interactions!=null:interactions.end()
	catalog=null;interactions=null
