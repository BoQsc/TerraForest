# SPDX-License-Identifier: 0BSD
extends RefCounted
func prepare(context:RefCounted)->bool:
	var items:Variant=JSON.parse_string(FileAccess.get_file_as_string(get_script().resource_path.get_base_dir().path_join("items.json")))
	if not items is Array:return false
	for item:Dictionary in items:
		if item.get("action")=="measure":item.action=self
		if not context.provide("inventory.item",item.id,item):return false
	return context.provide("tool.action",context.package_id,self)
func activate()->bool:return true
func quiesce()->bool:return true
func deactivate()->void:pass
func use(queries:RefCounted,from:Vector3,to:Vector3)->Dictionary:
	if not from.is_finite() or not to.is_finite() or from.distance_squared_to(to)>64.0:return {"ok":false,"reason":"Survey range exceeded"}
	var result:Dictionary=queries.raycast(from,to)
	if not result.ok or result.hit.is_empty():return {"ok":false,"reason":"No survey surface"}
	var distance:=from.distance_to(result.hit.position)
	return {"ok":true,"distance":distance,"reason":"Surface: %.2f m"%distance}
