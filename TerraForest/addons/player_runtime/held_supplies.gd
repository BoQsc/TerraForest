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
