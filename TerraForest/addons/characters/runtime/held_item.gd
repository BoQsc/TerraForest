# SPDX-License-Identifier: 0BSD
extends MeshInstance3D
## Reuse the hand attachment and the project's existing drop art.
signal equipment_mesh_changed
const MESHES={214:preload("res://addons/player_runtime/art/consumables/214.res"),215:preload("res://addons/player_runtime/art/consumables/215.res"),216:preload("res://addons/player_runtime/art/consumables/216.res"),217:preload("res://addons/player_runtime/art/consumables/217.res"),218:preload("res://addons/player_runtime/art/consumables/218.res"),219:preload("res://addons/player_runtime/art/consumables/219.res")}
const Models=preload("res://addons/player_runtime/item_models.gd")
const Items=preload("res://addons/player_runtime/item_catalog.gd")
static var mounts:Dictionary={}
var addon_catalog:RefCounted
var configured_item:=-1
var fallback:=Models.model(0)
static func uses_item_rig(item:int)->bool:
	return item>0 and not Items.CATALOG.has(item) and not (item>=401 and item<=411)
static func supports(item:int)->bool:
	return uses_item_rig(item) and not Items.placement_only(item)
func _init()->void:
	name="Equipment_Generic_Item";set_meta("first_person_equipment",true)
	mesh=fallback
	if mounts.is_empty():
		Models.prepare_hand_models()
		mounts=JSON.parse_string(FileAccess.get_file_as_string("res://addons/characters/runtime/assets/Item_hold.mounts.json"))
func configure(item:int,shown:bool)->void:
	visible=shown and supports(item)
	if not visible or configured_item==item:return
	configured_item=item
	var chosen:Mesh=MESHES.get(item)
	if addon_catalog!=null:
		var authored:Mesh=addon_catalog.mesh_for(item)
		if authored!=null:chosen=authored
	var fitted_consumable:=MESHES.has(item)
	if chosen==null:chosen=Models.hand_model(item)
	for surface in mesh.get_surface_count():set_surface_override_material(surface,null)
	mesh=chosen if chosen!=null else fallback
	basis=Basis(Vector3.RIGHT,Vector3(0,0,-1),Vector3(0,1,0))
	position=Vector3(0,mounts.support_center_hand_y,0)
	if fitted_consumable:
		position.z=-float(mounts.heights[str(item)])
	else:
		var bounds:=mesh.get_aabb()
		var span:=Models.hand_span(item,mesh==fallback)
		var factor:=span/maxf(.001,bounds.get_longest_axis_size())
		basis=basis.scaled(Vector3.ONE*factor)
		# The bake fits the underside against the approved palm. Optional
		# meshes without a fit sit at the palm plane with their own depth.
		var height:=.043+bounds.size.y*factor*.5
		var key:="fallback" if mesh==fallback else str(item)
		position.z=-float(mounts.heights.get(key,height))
		position-=basis*bounds.get_center()
	equipment_mesh_changed.emit()

func set_catalog(catalog:RefCounted)->void:
	if addon_catalog!=null and addon_catalog.changed.is_connected(_catalog_changed):addon_catalog.changed.disconnect(_catalog_changed)
	addon_catalog=catalog
	if addon_catalog!=null:addon_catalog.changed.connect(_catalog_changed)
	_catalog_changed()
func _catalog_changed()->void:
	var item:=configured_item;configured_item=-1;configure(item,visible)
