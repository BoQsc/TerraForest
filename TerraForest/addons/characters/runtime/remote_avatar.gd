# SPDX-License-Identifier: 0BSD
extends Node3D
## Existing character art/animation, driven by native replicated motion.
## No collision body, prediction owner, skeleton packets or gameplay callbacks.
class CarriedView extends Node3D:
	var avatar:WeakRef
	func present_carried(item:int,action:int,elapsed_ticks:float)->bool:
		var value:Node=avatar.get_ref()
		return value.present_carried(item,action,elapsed_ticks) if value!=null else false
class LookPose extends SkeletonModifier3D:
	var pitch:=0.0
	var head:=-1
	func _process_modification()->void:
		var skeleton:=get_skeleton()
		if skeleton==null:return
		if head<0:head=skeleton.find_bone("Head")
		if head>=0:skeleton.set_bone_pose_rotation(head,skeleton.get_bone_pose_rotation(head)*Quaternion(Vector3.RIGHT,-pitch))
var human=preload("human_view.gd").new()
var view:=CarriedView.new()
var look:=LookPose.new()
var item_catalog:RefCounted
var _item:=-1
var _action:=0
func _init()->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.avatar=weakref(self);view.position.y=1.55;add_child(view)
	set_meta("_tf_player_view",view.get_instance_id())
	human.motion_override=true;human.prewarm_handgun=false;add_child(human)
	set_meta("_tf_player_visual",human.get_instance_id())
func _ready()->void:
	human.position=Vector3.ZERO;human.set_third_person(true)
	var skeleton:Skeleton3D=human.model.find_children("*","Skeleton3D",true,false)[0]
	skeleton.add_child(look)
	if item_catalog!=null:human.held_item.set_catalog(item_catalog)
	_world_layers(human)
func _world_layers(node:Node)->void:
	# The local first-person/near-wall body mask must not hide another player.
	# Run only on spawn/equipment changes, including lazily created weapon art.
	if node is GeometryInstance3D:node.layers=(node.layers&~(1<<19))|1
	for child:Node in node.get_children():_world_layers(child)
func present_motion(velocity:Vector3,grounded:bool,crouched:bool,pitch:float)->void:
	human.motion_velocity=velocity;human.motion_grounded=grounded;human.crouched=crouched
	look.pitch=pitch;view.rotation.x=pitch;view.position.y=1.0 if crouched else 1.55
func present_carried(item:int,action:int,elapsed_ticks:float)->bool:
	if not is_node_ready():return false
	var supported:bool=item in human.AUTHORED_TOOLS or item in [7,8,9] or (item>=401 and item<=411) or human.HeldItem.supports(item)
	if item!=_item:
		_item=item;human.equip(item if supported else 0);_world_layers(human)
	if action==_action:return supported
	if action==0:_action=0;return supported
	# A modulo age in the opposite half-range is ahead of the render clock.
	# Keep that cue, and a busy rig's cue, pending until it can actually play.
	if elapsed_ticks<0 or elapsed_ticks>=2147483648.0:return supported
	if elapsed_ticks>=36:_action=action;return supported
	if (human.place() if action<0 else human.swing()):_action=action
	return supported
