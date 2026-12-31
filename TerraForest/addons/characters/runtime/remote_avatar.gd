# SPDX-License-Identifier: 0BSD
extends Node3D
## Existing character art/animation, driven by native replicated motion.
## No collision body, prediction owner, skeleton packets or gameplay callbacks.
class CarriedView extends Node3D:
	var avatar:WeakRef
	func present_weapon(kind:String,item:int,empty:bool)->void:
		var value:Node=avatar.get_ref()
		if value!=null:value.present_weapon(kind,item,empty)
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
const Supplies=preload("../../player_runtime/held_supplies.gd")
const Selection=preload("res://addons/player_runtime/view_selection.gd")
var human:Node3D
var view:=CarriedView.new()
var look:LookPose
var _visual:=Node3D.new()
var _survivor:Node3D
var item_catalog:RefCounted
var _item:=-1
var _action:=0
var _weapon_cue:Dictionary={}
var _world:Node

func bind_world_feedback(world:Node)->void:
	_world=world
	var audio:=world.get_node_or_null("WorldAudio")
	if audio!=null and audio.has_method("track_avatar"):audio.track_avatar(self)

# Listen-server guests are physical children. A client motion trace cannot
# tell whether that body moved, was hidden, or went behind terrain on the host.
func watch_host_edits(entity:int)->void:
	if not is_instance_valid(_world) or not "terrain" in _world or not is_instance_valid(_world.terrain) or not _world.terrain.has_signal("region_changed"):return
	_world.terrain.region_changed.connect(_trace_host_edit.bind(entity))
	human.body_mesh.visibility_changed.connect(_trace_host_visibility.bind(entity))

func _trace_host_visibility(entity:int)->void:
	if not is_inside_tree() or is_queued_for_deletion():return
	preload("res://addons/world_runtime/action_log.gd").record("session.host_avatar_visibility",{"entity":entity,"visible":human.body_mesh.is_visible_in_tree(),"seated":get_parent().has_meta("_tf_session_carrier")})

func _trace_host_edit(bounds:AABB,revision:int,entity:int)->void:
	if not is_inside_tree() or not bounds.grow(40).has_point(global_position):return
	var feet:=global_position
	# Two discrete observations in the existing rotating log. No per-frame
	# scene queries, stored images, player names or network traffic.
	for phase in ["published","after_500ms"]:
		if phase=="after_500ms":await get_tree().create_timer(.5,true,true).timeout
		if not is_inside_tree():return
		await get_tree().physics_frame
		if not is_inside_tree() or is_queued_for_deletion():return
		var camera:=get_viewport().get_camera_3d()
		if camera==null:return
		var mesh:MeshInstance3D=human.body_mesh
		var chest:=global_position+Vector3.UP
		var sight:=PhysicsRayQueryParameters3D.create(camera.global_position,chest,7)
		var hit:=get_world_3d().direct_space_state.intersect_ray(sight)
		preload("res://addons/world_runtime/action_log.gd").record("session.host_avatar_edit",{
			"entity":entity,"revision":revision,"phase":phase,"moved_m":feet.distance_to(global_position),
			"visible":mesh.is_visible_in_tree() and bool(mesh.layers&camera.cull_mask),
			"in_frame":camera.is_position_in_frustum(chest),"distance_m":camera.global_position.distance_to(chest),
			"blocked":not hit.is_empty()})

func _handgun_event(event:String,_details:Dictionary)->void:
	if _item!=9 or not is_visible_in_tree() or not is_instance_valid(_world):return
	if is_instance_valid(_world.get("combat")) and is_instance_valid(_world.combat.get("sound_stage")):
		_world.combat.sound_stage.remote_reload(view.global_position,event)

func present_weapon(kind:String,item:int,empty:bool)->void:
	if item not in [7,8,9]:return
	if kind=="cancel_reload":
		if _weapon_cue.get("kind")=="reload" and _weapon_cue.item==item:_weapon_cue.clear()
		var target:=_weapon_view()
		if target and target.current==item:target.cancel_rifle_reload()
		return
	# Equipment and reliable actions travel independently. Give the matching
	# rig a bounded opportunity to finish equipping before starting the clip.
	_weapon_cue={"kind":kind,"item":item,"empty":empty,"expires":Time.get_ticks_msec()+1200}
	_play_weapon_cue()
func _weapon_view()->Node3D:
	return _survivor.firearm if _survivor else human

func _play_weapon_cue()->void:
	if _weapon_cue.is_empty():return
	if Time.get_ticks_msec()>int(_weapon_cue.expires):
		_weapon_cue.clear();return
	var target:=_weapon_view()
	if not target or _item!=_weapon_cue.item or target.current!=_item or not is_visible_in_tree():return
	var firing:bool=_weapon_cue.kind=="shot"
	if firing:
		target.cancel_rifle_reload()
	target.handgun_empty=_weapon_cue.empty
	if not target.rifle_action("HipFire" if firing else "Reload"):return
	if not firing:target.handgun_empty=false
	if firing and _item==9:target.flash_handgun()
	_weapon_cue.clear()
func _init(provider:=Selection.DEFAULT)->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.avatar=weakref(self);view.position.y=1.55;add_child(view)
	set_meta("_tf_player_view",view.get_instance_id())
	# Carriers keep the same node ID through every equipment transition.
	add_child(_visual)
	set_meta("_tf_player_visual",_visual.get_instance_id())
	if provider=="original":
		human=load("res://addons/characters/runtime/human_view.gd").new()
		human.motion_override=true
		human.prewarm_handgun=false
		set_meta("_tf_player_visual",human.get_instance_id())
	else:
		var display:=Selection.display_script()
		if not display:
			push_error("Missing Survivor presentation package")
			return
		_survivor=display.new()
		human=_survivor
	_visual.add_child(human)

func _ready()->void:
	if not human:return
	if _survivor:
		_survivor.item_catalog=item_catalog
		_survivor.firearm_ready.connect(_bind_firearm)
	else:_configure_original()
	_world_layers(human)

func _bind_firearm(target:Node3D)->void:
	target.handgun_event.connect(_handgun_event)

func _configure_original()->void:
	look=LookPose.new()
	human.handgun_event.connect(_handgun_event)
	human.position=Vector3.ZERO
	human.set_third_person(true)
	var skeleton:Skeleton3D=human.model.find_children("*","Skeleton3D",true,false)[0]
	skeleton.add_child(look)
	if item_catalog!=null:human.held_item.set_catalog(item_catalog)

func _supported(item:int)->bool:
	return item in [0,1,2,3,5,6,7,8,9] or (item>=401 and item<=411) or Supplies.uses_item_rig(item)
func _world_layers(node:Node)->void:
	# The local first-person/near-wall body mask must not hide another player.
	# Run only on spawn/equipment changes, including lazily created weapon art.
	if node is GeometryInstance3D:node.layers=(node.layers&~(1<<19))|1
	for child:Node in node.get_children():_world_layers(child)
func present_motion(velocity:Vector3,grounded:bool,crouched:bool,pitch:float)->void:
	if not human:return
	human.motion_velocity=velocity;human.motion_grounded=grounded;human.crouched=crouched
	if human==_survivor:human.look_pitch=pitch
	else:look.pitch=pitch
	view.rotation.x=pitch;view.position.y=1.0 if crouched else 1.55
func present_carried(item:int,action:int,elapsed_ticks:float)->bool:
	if not is_node_ready() or not human:return false
	var supported:=_supported(item)
	if item!=_item:
		_item=item
		human.equip(item if supported else 0)
		_world_layers(human)
	_play_weapon_cue()
	if action==_action:return supported
	if action==0:_action=0;return supported
	# A modulo age in the opposite half-range is ahead of the render clock.
	# Keep that cue, and a busy rig's cue, pending until it can actually play.
	if elapsed_ticks<0 or elapsed_ticks>=2147483648.0:return supported
	if elapsed_ticks>=36:_action=action;return supported
	if (human.place() if action<0 else human.swing()):_action=action
	return supported
