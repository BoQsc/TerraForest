# SPDX-License-Identifier: 0BSD
extends MeshInstance3D
## Reuse the hand attachment and the project's existing drop art.
signal equipment_mesh_changed
const MESHES={214:preload("res://addons/player_runtime/art/consumables/214.res"),215:preload("res://addons/player_runtime/art/consumables/215.res"),216:preload("res://addons/player_runtime/art/consumables/216.res"),217:preload("res://addons/player_runtime/art/consumables/217.res"),218:preload("res://addons/player_runtime/art/consumables/218.res"),219:preload("res://addons/player_runtime/art/consumables/219.res")}
static var mounts:Dictionary={}
var addon_catalog:RefCounted
var configured_item:=-1
var fallback:=CylinderMesh.new()
var emblem:=Sprite3D.new()
static var miniatures:Dictionary={}
static func supports(item:int)->bool:
	return item>0 and item not in [1,2,3,4,5,6,7,8,9] and not (item>=401 and item<=411)
func _init()->void:
	name="Equipment_Generic_Item";set_meta("first_person_equipment",true)
	fallback.radial_segments=8;fallback.rings=1;fallback.top_radius=.075;fallback.bottom_radius=.064;fallback.height=.075
	var material:=StandardMaterial3D.new();material.albedo_color=Color("32635e");material.roughness=.88;fallback.material=material
	emblem.position.y=.038;emblem.axis=Vector3.AXIS_Y;emblem.shaded=true;emblem.hide();add_child(emblem)
	mesh=fallback
	if mounts.is_empty():mounts=JSON.parse_string(FileAccess.get_file_as_string("res://addons/characters/runtime/assets/Item_hold.mounts.json"))
func configure(item:int,shown:bool)->void:
	visible=shown and supports(item)
	if not visible or configured_item==item:return
	configured_item=item
	var chosen:Mesh=MESHES.get(item)
	if addon_catalog!=null:
		var authored:Mesh=addon_catalog.mesh_for(item)
		if authored!=null:chosen=authored
	var miniature:=chosen==null
	if miniature:chosen=_miniature(item)
	for surface in mesh.get_surface_count():set_surface_override_material(surface,null)
	mesh=chosen if chosen!=null else fallback
	emblem.hide()
	if mesh==fallback:
		emblem.texture=preload("res://addons/player_runtime/item_icons.gd").texture(item)
		if emblem.texture!=null:
			emblem.pixel_size=.098/maxf(1,emblem.texture.get_width())
			emblem.show()
	basis=Basis(Vector3.RIGHT,Vector3(0,0,-1),Vector3(0,1,0))
	position=Vector3(0,mounts.support_center_hand_y,-float(mounts.heights.get(str(item),mounts.heights.fallback)))
	if miniature and mesh!=fallback:
		var bounds:=mesh.get_aabb()
		basis=basis.scaled(Vector3.ONE*(.17/maxf(.001,bounds.get_longest_axis_size())))
		position-=basis*bounds.get_center()
	equipment_mesh_changed.emit()

static func _miniature(item:int)->Mesh:
	if miniatures.has(item):return miniatures[item]
	var model:Mesh
	if item in [224,225,226,227]:model=preload("res://addons/player_runtime/salvage_mesh.gd").mesh(item)
	elif item==501:model=preload("res://addons/tf_ranger/vehicle_item.gd").mesh()
	elif (item>=101 and item<=104) or (item>=201 and item<=213) or (item>=301 and item<=306):
		model=load("res://addons/player_runtime/art/drops/%d.res"%item)
	if model!=null:miniatures[item]=model
	return model

func set_catalog(catalog:RefCounted)->void:
	if addon_catalog!=null and addon_catalog.changed.is_connected(_catalog_changed):addon_catalog.changed.disconnect(_catalog_changed)
	addon_catalog=catalog
	if addon_catalog!=null:addon_catalog.changed.connect(_catalog_changed)
	_catalog_changed()
func _catalog_changed()->void:
	var item:=configured_item;configured_item=-1;configure(item,visible)
