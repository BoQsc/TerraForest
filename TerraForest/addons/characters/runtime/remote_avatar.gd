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
var human=preload("human_view.gd").new()
var view:=CarriedView.new()
var look:=LookPose.new()
var item_catalog:RefCounted
var _item:=-1
var _action:=0
var _weapon_cue:Dictionary={}
var _world:Node
var _reload_audio:Node3D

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

func _stop_reload_audio()->void:
	if is_instance_valid(_reload_audio):_reload_audio.stop_reload()

func _start_reload_audio()->void:
	if not is_instance_valid(_world) or _world.get("combat")==null:return
	if is_instance_valid(_world.combat.get("sound_stage")):
		if not human.handgun_event.is_connected(_handgun_event):human.handgun_event.connect(_handgun_event)
		return
	var local:Node3D=_world.combat.pistol_sounds
	if not is_instance_valid(local):return
	if not is_instance_valid(_reload_audio):
		_reload_audio=load("res://addons/player_runtime/pistol_sound_trial.gd").new()
		_reload_audio.settings_path="";_reload_audio.follow_target=view
		add_child(_reload_audio)
		local.mode_changed.connect(_reload_audio.set_original)
		if not human.handgun_event.is_connected(_handgun_event):human.handgun_event.connect(_handgun_event)
		human.rifle_reload_finished.connect(_stop_reload_audio)
	_reload_audio.use_original=local.use_original
	_reload_audio.start_reload(view.global_position)

func _handgun_event(event:String,_details:Dictionary)->void:
	if _item!=9 or not is_visible_in_tree() or not is_instance_valid(_world):return
	if is_instance_valid(_world.combat.get("sound_stage")):
		_world.combat.sound_stage.remote_reload(view.global_position,event)
		return
	if event=="magazine_out" and is_instance_valid(_reload_audio) and _reload_audio.use_original:
		_reload_audio.original_reload(_world.combat.reload_audio,view.global_position)

func present_weapon(kind:String,item:int,empty:bool)->void:
	if kind=="cancel_reload":
		_stop_reload_audio()
		if _weapon_cue.get("kind")=="reload" and _weapon_cue.item==item:_weapon_cue.clear()
		if human.current==item:human.cancel_rifle_reload()
		return
	# Equipment and reliable actions travel independently. Give the matching
	# rig a bounded opportunity to finish equipping before starting the clip.
	_weapon_cue={"kind":kind,"item":item,"empty":empty,"expires":Time.get_ticks_msec()+1200}
	_play_weapon_cue()
func _play_weapon_cue()->void:
	if _weapon_cue.is_empty():return
	if Time.get_ticks_msec()>int(_weapon_cue.expires):
		_weapon_cue.clear();return
	if _item!=_weapon_cue.item or human.current!=_item or not is_visible_in_tree():return
	var firing:bool=_weapon_cue.kind=="shot"
	if firing:
		_stop_reload_audio()
		human.cancel_rifle_reload()
	human.handgun_empty=_weapon_cue.empty
	if not human.rifle_action("HipFire" if firing else "Reload"):return
	if not firing:human.handgun_empty=false
	if not firing and _item==9:_start_reload_audio()
	if firing and _item==9:human.flash_handgun()
	_weapon_cue.clear()
func _init()->void:
	physics_interpolation_mode=Node.PHYSICS_INTERPOLATION_MODE_OFF
	view.avatar=weakref(self);view.position.y=1.55;add_child(view)
	set_meta("_tf_player_view",view.get_instance_id())
	human.motion_override=true;human.prewarm_handgun=false;add_child(human)
	set_meta("_tf_player_visual",human.get_instance_id())
func _ready()->void:
	visibility_changed.connect(func():
		if not is_visible_in_tree():_stop_reload_audio())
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
	var supported:bool=item in human.AUTHORED_TOOLS or item in [7,8,9] or (item>=401 and item<=411) or human.HeldItem.uses_item_rig(item)
	if item!=_item:
		_stop_reload_audio()
		_item=item;human.equip(item if supported else 0);_world_layers(human)
	_play_weapon_cue()
	if action==_action:return supported
	if action==0:_action=0;return supported
	# A modulo age in the opposite half-range is ahead of the render clock.
	# Keep that cue, and a busy rig's cue, pending until it can actually play.
	if elapsed_ticks<0 or elapsed_ticks>=2147483648.0:return supported
	if elapsed_ticks>=36:_action=action;return supported
	if (human.place() if action<0 else human.swing()):_action=action
	return supported
