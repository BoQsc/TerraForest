# SPDX-License-Identifier: 0BSD
extends "res://tools/preview_item_use.gd"

## All geometry is in RightHand coordinates. Cast from below the palm
## toward its back-facing prop surface, including holes and overhangs.
static func clearance(hand:MeshInstance3D,samples:Array)->float:
	var triangles:=TriangleMesh.new()
	triangles.create_from_faces(hand.transform*hand.mesh.get_faces())
	var gap:=INF
	for row:Array in samples:
		var hit:Dictionary=triangles.intersect_ray(Vector3(row[0],row[1],1),Vector3.FORWARD)
		if not hit.is_empty():gap=minf(gap,row[2]-hit.position.z)
	return gap

static func fit_models(heights:Dictionary,samples:Array)->bool:
	var hand:=preload("res://addons/characters/runtime/held_item.gd").new()
	var valid:=true
	for item:int in preload("res://addons/player_runtime/item_catalog.gd").names().keys()+[9001]:
		if not hand.supports(item) or hand.MESHES.has(item):continue
		hand.configure(item,true)
		if hand.mesh==hand.fallback and item!=9001:continue
		var gap:=clearance(hand,samples)
		if not is_finite(gap):
			push_error("No palm support samples under item %d"%item)
			valid=false
			continue
		var height:float=-(hand.transform*hand.mesh.get_aabb().get_center()).z
		heights["fallback" if item==9001 else str(item)]=snappedf(height+.001-gap,.000001)
	hand.free()
	return valid

func run()->void:
	item_library=load(CANDIDATE)
	var source:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/characters/authoring/Human.item_use.json"));hand_samples=source.support_samples_hand
	var heights:={};var sources:={}
	for item in range(214,220):
		var path:="res://addons/player_runtime/art/consumables/%d.res"%item
		heights[str(item)]=mount_height(load(path));sources[path]=FileAccess.get_sha256(path)
	if not fit_models(heights,hand_samples):quit(1);return
	var result:={"schema":1,"creator":"TerraForest original AI-assisted authoring","license":"CC0-1.0 new mount data; retained existing mesh/rig provenance","animation_sha256":FileAccess.get_sha256(CANDIDATE),"support_center_hand_y":item_library.get_meta("support_center_hand_y"),"heights":heights,"sources":sources}
	var output:="res://addons/characters/runtime/assets/Item_hold.mounts.json"
	FileAccess.open(output,FileAccess.WRITE).store_string(JSON.stringify(result,"  ")+"\n")
	print("ITEM_HOLD_MOUNTS ",heights.size());quit()
