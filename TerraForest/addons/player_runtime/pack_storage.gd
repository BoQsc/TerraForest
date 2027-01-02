# SPDX-License-Identifier: 0BSD
extends "res://addons/player_runtime/storage.gd"
## One shared UI; each container type uses the existing native stack/save store.
const Packs=preload("res://addons/structures/pack_registry.gd")
var pack_owner=preload("res://addons/player_runtime/container_data.gd").PackOwners.new()
var stores:Dictionary:
	get:return pack_owner.stores
var collections:Dictionary:
	get:return pack_owner.collections
var names:Dictionary:
	get:return pack_owner.names
var active_key:=""
func shared_key()->String:return active_key
func container_descriptors()->Dictionary:
	return pack_owner.container_descriptors()
func present_shared(key:String,id:int)->void:
	if not stores.has(key):return
	active_key=key;store=stores[key];container_name=names[key]
	for batch:Node3D in collections:
		if collections[batch]==key:collection=batch;break
	super.present_shared(key,id)

func prepare(owner_game: Node, persistence: RefCounted) -> bool:
	game=owner_game; external=true
	return pack_owner.prepare(owner_game,persistence,owner_game.player_hud.inventory,self)

func restore_pack(bytes: PackedByteArray, key: String) -> bool:
	return pack_owner.restore_pack(bytes,key)

func restore_protection(enabled: bool) -> bool:
	return pack_owner.restore_protection(enabled)

func protect(id: int, enabled: bool) -> bool:
	return collection!=null and collection.set_removal_protected(id,enabled)

func aimed_id(shared_hit: Variant=null) -> int:
	var origin: Vector3=game.camera.global_position
	var hit: Dictionary=game.structures.blocks.raycast_scene(origin,origin-game.camera.global_basis.z*3.0,7,[game.player.get_rid()]) if shared_hit==null else shared_hit
	if hit.is_empty() or not collections.has(hit.collider): return 0
	var key: String=collections[hit.collider]
	if opened and key!=active_key: return 0
	if not opened:
		active_key=key; collection=hit.collider; store=stores[key]; container_name=names[key]
	return collection.placement_for_body(hit.rid)

func prompt(_id: int) -> String: return "E · Open "+container_name.trim_prefix("Outdoor ").to_lower()

func _ready() -> void:
	container_name="Object storage"
	super._ready()
	set_process(false)
