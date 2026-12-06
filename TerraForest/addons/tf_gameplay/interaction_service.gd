# SPDX-License-Identifier: 0BSD
extends RefCounted
## Optional gameplay API over the actual portable core container owners.
const Data=preload("res://addons/player_runtime/container_data.gd")
var _scope:WeakRef
func prepare(context:RefCounted)->bool:
	if _scope!=null or context==null or context.cancelled:return false
	_scope=weakref(context)
	return context.provide("gameplay.interactions",context.package_id,self)
func storage_owners(world:Node)->Dictionary:
	var scope:RefCounted=_scope.get_ref() if _scope!=null else null
	return Data.storage_catalog(world,scope.world.packages) if scope!=null and not scope.cancelled else {}
func end()->void:_scope=null
