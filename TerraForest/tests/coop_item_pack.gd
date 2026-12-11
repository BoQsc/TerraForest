# SPDX-License-Identifier: 0BSD
extends RefCounted
## Original data-only fixture. The generated package metadata is dedicated CC0;
## no executable entry, custom art, native codec or per-item networking code.
const PACKAGE="example.coop_items"
const MATERIAL="example.coop_items.markers.v1"
const TOOL="example.coop_items.handle.v1"
static func native_id(identity:String)->int:
	return preload("res://addons/tf_gameplay/item_provider.gd").native_id(identity)
static func catalog(game:Node)->RefCounted:
	for provider:Dictionary in game.package_context.packages.entries("item.catalog"):return provider.value
	return null
static func prepare(owned:String)->Dictionary:
	if not owned.is_absolute_path():return {"ok":false,"reason":"Explicit owned fixture directory required"}
	var directory:=owned.path_join("coop_item_export")
	if DirAccess.make_dir_recursive_absolute(directory)!=OK:return {"ok":false,"reason":"Owned item export directory unavailable"}
	var path:=directory.path_join("addon_coop_items.zip")
	if FileAccess.file_exists(path):return {"ok":true,"archive":path}
	var manifest:={"schema":2,"api":2,"id":PACKAGE,"version":"1.0.0","role":"shared","activation":"live","requires":{"terraforest.gameplay":{"min":"2.0.0","before":"3.0.0"}},"providers":[
		{"capability":"inventory.item","id":MATERIAL,"name":"Cooperative markers","limit":17},
		{"capability":"inventory.item","id":TOOL,"name":"Cooperative durable handle","limit":1,"durability":257}]}
	var provenance:={"creator":"TerraForest contributors; original AI-assisted test fixture","source":"tests/coop_item_pack.gd","license":"CC0-1.0","dedication":"The original package metadata in this archive is dedicated to the public domain under CC0-1.0.","license_url":"https://creativecommons.org/publicdomain/zero/1.0/"}
	var zip:=ZIPPacker.new()
	if zip.open(path)!=OK:return {"ok":false,"reason":"Owned item archive unavailable"}
	var ok:=true
	for name:String in ["module.json","SOURCE.json"]:
		var bytes:=JSON.stringify(manifest if name=="module.json" else provenance).to_utf8_buffer()
		if zip.start_file("addon_coop_items/"+name)!=OK:ok=false;break
		if zip.write_file(bytes)!=OK:ok=false
		if zip.close_file()!=OK:ok=false
	if zip.close()!=OK:ok=false
	if not ok or FileAccess.get_file_as_bytes(path).size()>8192:return {"ok":false,"reason":"Bounded data-only item archive refused"}
	return {"ok":true,"archive":path}
static func install(game:Node,archive:String)->Dictionary:
	return await preload("res://tests/coop_building_pack.gd").install(game,archive,PACKAGE)
static func operate(game:Node,operation:Callable)->Dictionary:
	var manager:Node=game.package_context.downloads;var observed:={"result":{}}
	var listener:=func(result:Dictionary):observed.result=result
	manager.finished.connect(listener)
	var started:Dictionary=operation.call();var deadline:=Time.get_ticks_msec()+15000
	while started.get("ok",false) and observed.result.is_empty() and Time.get_ticks_msec()<deadline:await game.get_tree().process_frame
	manager.finished.disconnect(listener)
	return observed.result if not observed.result.is_empty() else {"ok":false,"reason":started.get("reason","Owned item lifecycle timed out")}
