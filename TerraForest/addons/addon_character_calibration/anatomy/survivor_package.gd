# SPDX-License-Identifier: 0BSD
# One immutable hand library for every displayed survivor. Only per-instance
# blend weights and skeleton / wrist transforms change during play.
extends RefCounted

const PATH:="res://addons/addon_character_calibration/anatomy/presentation.res"
const Assets=preload("res://addons/tf_content/asset_library.gd")
const KEY:="character.survivor"
const SLOT:=&"survivor_slot"
static var body:MeshLibrary
static var library:MeshLibrary
static var slots:Dictionary
static var items:Dictionary

static func ready()->bool:
	if library:return true
	if not ResourceLoader.exists(Assets.INDEX):return false
	var path:=Assets.role(KEY,"body")
	return path==PATH and load_verified(path,Assets.entries()[KEY].source_hash)

# The publisher validates its approved GLB before the index exists.
static func load_verified(path:String,source_hash:String)->bool:
	if path!=PATH or not ResourceLoader.exists(path):return false
	body=load(path) as MeshLibrary
	if not body or not body.has_meta("hands"):return false
	var asset:=body.get_meta("hands") as MeshLibrary
	if not asset or not asset.has_meta("source_sha256") or asset.get_meta("construction_sha256","")!=body.get_meta("source_sha256",""):return false
	if asset.get_meta("source_sha256")!=source_hash:return false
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

# Only the dense surfaces get distance indices. Keep the approved base
# surfaces, UV seams, joint data and original materials for every level.
static var _seated:Dictionary={}

static func seated_sources()->Dictionary:
	var meshes:={"HandL":pose("RelaxedL"),"HandR":pose("RelaxedR")}
	for id in body.get_item_list():
		var part:=body.get_item_name(id)
		if part in ["Head","EyeL","EyeR","UpperArmL","UpperArmR","Pelvis"]:
			meshes[part]=body.get_item_mesh(id)
	return meshes

static func seated_meshes()->Dictionary:
	if not _seated.is_empty():return _seated
	var path:=Assets.role(KEY,"seated")
	var resource:Resource=load(path) if not path.is_empty() else null
	if not resource or resource.get_meta("source_sha256","")!=library.get_meta("source_sha256"):
		push_error("Missing or stale Survivor seat geometry")
		return {}
	var meshes:Dictionary=resource.get_meta("meshes",{})
	var sources:=seated_sources()
	for part:String in sources:
		var mesh:=meshes.get(part) as ArrayMesh
		var source:Mesh=sources[part]
		if not mesh or mesh.get_surface_count()!=source.get_surface_count():
			push_error("Invalid Survivor seat geometry for "+part)
			return {}
		for i in source.get_surface_count():
			mesh.surface_set_material(i,source.surface_get_material(i))
	_seated=meshes
	return _seated
