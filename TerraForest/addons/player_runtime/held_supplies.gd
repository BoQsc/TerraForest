# SPDX-License-Identifier: 0BSD
# Common hand-scale art used by local characters and the optional rack.
extends RefCounted

const MESHES={214:preload("res://addons/player_runtime/art/consumables/214.res"),215:preload("res://addons/player_runtime/art/consumables/215.res"),216:preload("res://addons/player_runtime/art/consumables/216.res"),217:preload("res://addons/player_runtime/art/consumables/217.res"),218:preload("res://addons/player_runtime/art/consumables/218.res"),219:preload("res://addons/player_runtime/art/consumables/219.res")}
const Items=preload("res://addons/player_runtime/item_catalog.gd")
const Models=preload("res://addons/player_runtime/item_models.gd")
const Consumables=preload("res://addons/player_runtime/consumables.gd")

static func uses_item_rig(item:int)->bool:
	return item>0 and not Items.CATALOG.has(item) and not (item>=401 and item<=411)

static func show_item(presenter:RefCounted,item:int,mesh:Mesh=null)->void:
	if mesh==null:mesh=MESHES.get(item)
	if mesh==null:mesh=Models.hand_model(item)
	var span:=Models.hand_span(item,mesh==null)
	if mesh==null:mesh=Models.model(0)
	var gesture:="use"
	if Consumables.ITEMS.has(item):
		gesture=Consumables.ITEMS[item].get("gesture",Consumables.verb(item))
	# Supply a default span for the stock art. A character can fit its
	# own grip without altering the shared inventory or pickup mesh.
	if MESHES.has(item) and mesh==MESHES[item]:
		span=minf(.115 if item==217 else span,mesh.get_aabb().get_longest_axis_size())
	presenter.hold_supply(item,mesh,span,gesture)

# Local, predicted and remote actors use the same presentation decisions.
# Only the world has a pickup cache and the exact water amount.
static func carry(scene:Node3D,actions:RefCounted,item:int,catalog:RefCounted,pickups:Node=null,water:=-1.)->void:
	var mesh:Mesh
	var bucket:=item>=401 and item<=411
	if actions and not bucket:actions.show_fill(-1.)
	if item>0:
		if actions and Items.placement_only(item):
			scene.hold_item(0)
			return
		if catalog:mesh=catalog.mesh_for(item)
		if actions and uses_item_rig(item):
			show_item(actions,item,mesh)
			return
		if actions and bucket:
			if water<0.:water=(item-401)/10.
			item=401
		if not mesh:mesh=pickups.meshes.get(pickups.store_item(item)) if pickups else Models.model(item)
	scene.hold_item(item,mesh)
	if actions and item==401:actions.show_fill(water)
