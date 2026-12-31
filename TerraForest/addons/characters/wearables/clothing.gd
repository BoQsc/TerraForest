# SPDX-License-Identifier: 0BSD
extends Node
## Presentation of existing inventory IDs. Owns no inventory or animation state.
const ITEMS={301:preload("res://addons/characters/wearables/woven/301.res"),302:preload("res://addons/characters/wearables/woven/302.res"),303:preload("res://addons/characters/wearables/woven/303.res"),304:preload("res://addons/characters/wearables/trail/304.res"),305:preload("res://addons/characters/wearables/trail/305.res"),306:preload("res://addons/characters/wearables/trail/306.res")}
const SLOTS={301:0,302:1,303:2,304:0,305:1,306:2}
var worn:=PackedInt32Array([0,0,0])
var garments:Dictionary={}
var covered:Array[Dictionary]=[]
var third_person:=true
var ready_to_wear:=false
var anchors:Skeleton3D

func prepare(model:Node3D)->bool:
	if ready_to_wear:return true
	var names:Array=ITEMS[301].get_meta("bone_names")
	var rig:Skeleton3D
	if model.has_method("garment_anchors"):
		anchors=model.garment_anchors(self,names)
		rig=anchors
	else:
		var skeletons:=model.find_children("*","Skeleton3D",true,false)
		if skeletons.is_empty():return false
		rig=skeletons[0]
	var skin:=Skin.new()
	for name:String in names:
		var index:=rig.find_bone(name)
		if index<0:push_error("Clothing rig is missing "+name);return false
		skin.add_named_bind(name,rig.get_bone_global_rest(index).affine_inverse())
	for node:MeshInstance3D in model.find_children("*","MeshInstance3D",true,false):
		var name:=String(node.name)
		var item:=302 if name=="Wardrobe_FieldVest" or name.begins_with("Carry_") or name.begins_with("Carry.") else (303 if name=="Wardrobe_Boots" else (301 if name.begins_with("Hair_") or name.begins_with("Hair.") else 0))
		if item:covered.append({"node":node,"visible":node.visible,"item":item})
	for id:int in ITEMS:
		var instance:=MeshInstance3D.new();instance.name="Garment_%d"%id;instance.mesh=ITEMS[id];instance.skin=skin
		instance.layers=1<<19;rig.add_child(instance);instance.skeleton=instance.get_path_to(rig);garments[id]=instance
	ready_to_wear=true;refresh_visibility();return true

func sync_pose()->void:
	if anchors and anchors.equipped:anchors.sync()

func set_slots(slots:Array)->bool:
	var selected:=PackedInt32Array([0,0,0])
	for i in mini(3,slots.size()):
		var id:=int(slots[i].get("item",0))
		if SLOTS.get(id,-1)==i and int(slots[i].get("count",0))>0:selected[i]=id
	if worn==selected:return false
	worn=selected;refresh_visibility();return true

func set_third_person(value:bool)->void:
	third_person=value;refresh_visibility()

func refresh_visibility()->void:
	if not ready_to_wear:return
	if anchors:anchors.sync()
	for id:int in garments:
		var mesh:MeshInstance3D=garments[id]
		mesh.visible=id in worn and (SLOTS[id]!=0 or third_person)
		mesh.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_ON if third_person else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for original:Dictionary in covered:
		# The unequipped starter wears the existing shirt and trousers only.
		# Outerwear/footwear comes from equipped items; the open hat keeps hair.
		original.node.visible=original.visible and original.item==301 and third_person and worn[0]!=301
