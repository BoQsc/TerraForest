# SPDX-License-Identifier: 0BSD
# One immutable hand library for every displayed survivor. Only per-instance
# blend weights and skeleton / wrist transforms change during play.
extends RefCounted

const PATH:="res://addons/addon_character_calibration/anatomy/presentation.res"
const SLOT:=&"survivor_slot"
static var body:MeshLibrary
static var library:MeshLibrary
static var slots:Dictionary
static var items:Dictionary

static func ready()->bool:
	if library:return true
	if not ResourceLoader.exists(PATH):return false
	body=load(PATH) as MeshLibrary
	if not body or not body.has_meta("hands"):return false
	var asset:=body.get_meta("hands") as MeshLibrary
	if not asset or not asset.has_meta("source_sha256") or asset.get_meta("construction_sha256","")!=body.get_meta("source_sha256",""):return false
	var names:Dictionary=asset.get_meta("slots",{})
	var aliases:Dictionary=asset.get_meta("items",{})
	if names.size()!=asset.get_item_list().size() or aliases.is_empty():return false
	for label:String in names:
		var mesh:=asset.get_item_mesh(names[label])
		if not mesh or mesh.get_meta(SLOT,"")!=label:return false
		var material:=mesh.surface_get_material(0) as ShaderMaterial
		if not material or not material.shader or not material.get_shader_parameter("cloth_or_skin"):return false
	for id:int in aliases:
		if not asset.get_item_mesh(aliases[id]):return false
	for label in ["RelaxedR","RelaxedL","PowerGripR","PowerGripL","SlideR","SlideL","Fist","Point","LeftPoint","Cradle","Pinch","Support"]:
		if not names.has(label):return false
	library=asset
	slots=names
	items=aliases
	return true


static func pose(label:String)->ArrayMesh:
	return library.get_item_mesh(slots[label]) as ArrayMesh

static func supply(item:int,form:String)->Mesh:
	if items.has(item):return library.get_item_mesh(items[item])
	return pose(form.capitalize().replace(" ",""))
