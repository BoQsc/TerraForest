# SPDX-License-Identifier: 0BSD
extends RefCounted
## Reuse the same resources across hands, actors and pickup batches.
## The publisher bakes the original shapes with a floor at -17 cm.
const Items=preload("res://addons/player_runtime/item_catalog.gd")
static var _models:Dictionary={}

static func prepare_hand_models()->void:
	# These models have no dedicated batch to prepare them during loading.
	model(220)
	model(601)
	model(229)

static func hand_model(item:int)->Mesh:
	# Books and food have separate life-size meshes. Optional packs own
	# their resources and can be unloaded while the hand is still visible.
	return model(item) if Items.RESOURCES.has(item) else null

static func hand_span(item:int,packed:bool)->float:
	if packed:return .12
	match item:
		201,202,203,211,220:return .115
		205,224,225,226,227:return .14
		601:return .098
		229:return .12
		230:return .18
		_:return .17

static func model(item:int)->Mesh:
	if _models.has(item):return _models[item]
	var result:Mesh
	var hand:=Assets.role("supply.pouch","hand") if item==0 else Assets.role(Assets.key_for(item),"hand")
	if not hand.is_empty():
		# Cache by role path so a live preference change cannot return stale art.
		if not _models.has(hand):_models[hand]=load(hand)
		return _models[hand]
	match item:
		226,227:
			result=preload("res://addons/player_runtime/salvage_mesh.gd").mesh(item)
		# A ground-only consumer must not load the separate held body and bail.
		401:return preload("res://addons/volumetric_water/assets/Bucket.pickup.res")
		501:return preload("res://addons/tf_ranger/vehicle_item.gd").mesh()
		_:
			# Leave imported resource lifetimes to Godot's shared resource cache.
			var path:="res://addons/player_runtime/art/drops/%d.res"%item
			return load(path) if ResourceLoader.exists(path) else null
	if result!=null:_models[item]=result
	return result

const Assets=preload("res://addons/tf_content/asset_library.gd")
## These silhouettes share a single draw and the historical batch-zero
## inventory. Collapse the unused triangles per instance in the vertex stage.
func shared_pickup_mesh()->ArrayMesh:
	# Load the self-contained batch at world preparation, with private
	# selection masks so simultaneous worlds cannot alter one another.
	return ResourceLoader.load(Assets.BATCH,"",ResourceLoader.CACHE_MODE_IGNORE) as ArrayMesh
