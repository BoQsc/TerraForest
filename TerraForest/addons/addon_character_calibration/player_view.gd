# SPDX-License-Identifier: 0BSD
extends Node3D
## The playable H01 component used by both hosts. There is no course, HUD,
## inventory or world selection here. The parent owns a single physics body.
const Motor = preload("motor.gd")
const S = preload("scale.gd")
const Figure = preload("mannequin.gd")
const SETTINGS := "user://character_calibration.cfg"
signal pose_updated(sample:Dictionary)
@export var player_visual_scene:PackedScene
@export var survivor:=false
@export var interpolate_motion := true
@export var soften_double_ticks := false
@export var hands := true
# The old stroke is retained only for an in-process cost comparison.
var shared_motion:=true
var two_handed_axe:=true
var open_palm_strike:=false
@export var third := false
@export_range(1.48,1.73,.01) var eye_target := S.EYE
@export_range(55,95,1) var vertical_fov := S.FOV
@export_range(.01,.5,.01) var sensitivity := .10
@export var allow_ledge_jump := true
var settings_path := ""
var _fov_override := 0
var _scene_fov := S.FOV
var player:Motor
var body:Figure
var _world_player:=false
var _gait_scale:=1.0
var step_provider:Callable
var humanoid:Skeleton3D
var rig_enabled := false
var held_item:=0
var held_visual:MeshInstance3D
var study_hands:RefCounted
var _world_actions:RefCounted
signal firearm_ready(target:Node3D)
var firearm:Node3D

# Replicated avatars and predicted hands use the same weapon and action clock.
func carry_firearm(item:int,restore:Callable) -> bool:
    if item not in [7,8,9] and not presentation.firearm:return false
    if not firearm:
        firearm=load("res://addons/addon_character_calibration/anatomy/firearm.gd").new()
        firearm.name="Firearm"
        body.add_child(firearm)
        firearm.stowed.connect(func(next:int):
            presentation.firearm=null
            presentation.invalidate_body_pose()
            restore.call(next))
        firearm_ready.emit(firearm)
    if not presentation.firearm:
        _world_actions.cancel()
        hold_item(0)
        presentation.firearm=firearm
    firearm.select(item,body)
    return true

func advance_firearm(dt:float,speed:float,grounded:bool) -> void:
    if presentation.firearm:
        firearm.advance(dt,speed,grounded)
        presentation.invalidate_pose()

var wardrobe:Node

func garment_anchors(clothes:Node,names:Array)->Skeleton3D:
    var rig:=preload("anatomy/garment_anchors.gd").new()
    body.add_child(rig)
    rig.bind(self,clothes,names)
    return rig

func show_equipment(slots:Array)->void:
    # The yard also runs without an inventory. Load the host adapter
    # only when clothing is actually equipped in a world.
    if not wardrobe:
        if not slots.any(func(slot):return slot.get("count",0)>0):return
        wardrobe=load("res://addons/characters/wearables/clothing.gd").new()
        add_child(wardrobe)
        wardrobe.prepare(self)
    wardrobe.set_slots(slots)

var _held_source:Mesh
var _supply_span:=0.
var _supply_use:=""
const TOOL_FRAME:=Basis(Vector3.DOWN,Vector3.RIGHT,Vector3.BACK)

# Shared host interface. Host-specific queries stay outside the character.
func configure_traversal(source:Node3D,resolve:Callable,depth:Callable,vertical:Callable) -> void:
    player.ladder_source=source
    player.ladder_frame=resolve
    player.water_query=depth
    player.vertical_input=vertical

func configure_stair_entry(resolve:Callable) -> void:
    player.stair_entry=resolve

# Optional render interface. Only the local study arms and their attachments
# can use foreground depth. The standing witness, legs and world use normal depth.
func first_person_parts() -> Array:
    if custom or not body.uses_current_survivor():return []
    var p:=body.parts
    var roots:=[p.UpperArmL,p.UpperArmR,p.ForearmL,p.ForearmR,p.HandL,p.HandR]
    if firearm:roots.append(firearm)
    return roots

func first_person_parts_visible() -> bool:
    return body.human and body.local_view and not third

# The host supplies an existing item mesh. Only the hand attachment is local.
func hold_item(id:int,model:Mesh=null,span_in_hand:=0.,verb:="") -> void:
    if _world_actions:_world_actions.release_tool()
    # Keep the host mesh itself across grips, actions and character switches.
    _held_source=model
    _supply_span=span_in_hand
    _supply_use=verb
    held_item=id if model!=null else 0
    if held_visual==null:
        if model==null:return
        held_visual=MeshInstance3D.new()
        held_visual.name="HeldItem"
        body.parts.HandR.add_child(held_visual)
    # Keep the hidden attachment's surfaces available for foreground depth to
    # restore. Clearing its mesh first strands the previous item's overrides.
    if model!=null or not study_hands:
        held_visual.mesh=model
    if model!=null:
        var bounds:=model.get_aabb()
        var span:=bounds.get_longest_axis_size()
        # Pickup tools stand on +Y. Use one provisional grip for their handles.
        var size:=.15
        var grip:=bounds.get_center()
        if model.has_meta("authored_scale"):
            size=.42
            grip.y-=span*.18
        elif id>=401 and id<=411:
            size=.32
            grip.y=bounds.end.y-.01
        var basis_in_hand:=TOOL_FRAME.scaled(Vector3.ONE*size/maxf(.001,span))
        held_visual.transform=Transform3D(basis_in_hand,Figure.SOCKET-basis_in_hand*grip)
    if study_hands:
        if _world_actions and _supply_span>0. and body.human:
            _world_actions.fit_supply(_supply_span,_supply_use)
        else:
            study_hands.equip(body,held_item,held_visual)
        presentation.invalidate_pose()
    _update_grip()

func _update_grip() -> void:
    var showing:=held_item!=0 and (not player or (not player.swimming and not player.climbing))
    if held_visual.visible!=showing: held_visual.visible=showing
    body.grip(showing)
const Presentation = preload("presentation.gd")
var presentation:Presentation
var view:Camera3D
var custom:Node3D
var eye_actual := S.EYE
var stance_height := S.EYE
var look_pitch := 0.0
var look_yaw := 0.0
var crouch_blend := 0.0
var jump_requested := false
var _ticks := 0
var _capsule_probe := SphereShape3D.new()
var _visor := BoxShape3D.new()
var _clearance:=PhysicsShapeQueryParameters3D.new()
var _chase:=PhysicsShapeQueryParameters3D.new()
var _camera_sample:=Transform3D.IDENTITY
var _eye_pose:=Transform3D.IDENTITY
var _last_chase:=Vector3.ZERO
var _last_focus:=Vector3.ZERO
var _camera_epoch:=-1
const SOLES:=["SoleL","SoleR"]

# Supply data only. The host chooses how to present the settings and owns
# its own shortcuts. Yard hotkeys never need to receive a world input event.
func player_options() -> Array[Dictionary]:
    var options:Array[Dictionary]=[
        {"key": &"hands", "label": "Raise hands"},
        {"key": &"third", "label": "Third person"},
        {"key": &"interpolate_motion", "label": "Interpolate motion"},
        {"key": &"soften_double_ticks", "label": "Smooth double physics ticks"},
        {"key": &"allow_ledge_jump", "label": "Allow jumps within 100 ms of leaving a ledge"},
        {"key": &"eye_target", "label": "Standing eye height (m)", "range": Vector3(1.48,1.73,.01)},
        {"key": &"sensitivity", "label": "Mouse sensitivity", "range": Vector3(.01,.50,.01)},
        {"key": &"vertical_fov", "label": "Lab vertical FOV (°)" if not _fov_override else "Lab vertical FOV (overridden in Graphics)",
            "range": Vector3(55,95,1), "disabled": _fov_override!=0},
    ]
    if not custom and ResourceLoader.exists(body.survivor_library):
        if _world_player and shared_motion:
            options.append({"key": &"two_handed_axe", "label": "Two-handed axe in first person"})
            options.append({"key": &"open_palm_strike", "label": "Open palm instead of fist"})
        options.push_front({"key": &"survivor", "label": "Human survivor (off for H01)"})
    return options

func set_player_option(value:Variant, key:StringName) -> void:
    if key not in OPTIONS or (key==&"vertical_fov" and _fov_override): return
    if typeof(value)!=typeof(get(key)): return
    if value is float and not is_finite(value): return
    if key==&"survivor" and not change_model(value):return
    if key==&"two_handed_axe" and _world_actions and not _world_actions.active:_world_actions.release_tool()
    set(key,value)
    _clamp_options()
    if key==&"vertical_fov": view.fov=vertical_fov
    if key==&"allow_ledge_jump":
        player.allow_ledge_jump=allow_ledge_jump
        player.grace_left=0.0
    save_settings()

func change_model(use_human:bool) -> bool:
    if use_human and body.survivor_library==Figure.CURRENT and not preload("anatomy/survivor_package.gd").ready():
        return false
    if _world_actions:_world_actions.cancel()
    if rig_enabled and body.human and not use_human:humanoid.enable(false)
    if custom or not body.use_survivor(use_human):
        if rig_enabled and body.human:humanoid.enable(true)
        return false
    survivor=use_human
    if body.uses_current_survivor():
        if use_human:body.enable_neck_motion()
        if use_human and not study_hands:
            study_hands=load("res://addons/addon_character_calibration/anatomy/survivor_hands.gd").new(body)
            body.traversal=load("res://addons/addon_character_calibration/anatomy/traversal.gd").new()
            if _world_actions:_world_actions.prepare()
        if held_item!=0:hold_item(held_item,_held_source,_supply_span,_supply_use)
    if rig_enabled and use_human:humanoid.enable(true)
    return true

# Both the yard and a borrowed world body can use the comparison. The
# choice is session-local while draw cost and startup are under review.
func use_humanoid(enabled:bool) -> bool:
    if enabled==rig_enabled:return true
    if enabled and (custom or not body.human or not body.uses_current_survivor()):return false
    if not humanoid:
        var rig_script := load("res://addons/addon_character_calibration/anatomy/live_survivor.gd") as GDScript
        if not rig_script or not rig_script.can_instantiate():return false
        humanoid = rig_script.new()
        humanoid.name = "Humanoid57"
        humanoid.hide()
        presentation.add_child(humanoid)
        if not humanoid.bind(body):
            humanoid.free()
            return false
    if not enabled and presentation.independent and body.human:
        var travel_local := player.global_basis.inverse()*player.last_motion
        if not player.swimming and not player.climbing:travel_local.y = 0.
        body._can_reuse = false
        body.pose(0.,crouch_blend,travel_local*_gait_scale,player.supported,hands,look_pitch,0.)
        body.fit_skin()
    rig_enabled = enabled
    humanoid.enable(enabled)
    if enabled and presentation.independent:present_humanoid()
    return true

func present_humanoid() -> void:
    if not rig_enabled or not body.human:return
    if presentation.independent:humanoid.animate_actor(presentation.pose_fraction,presentation.gesture,look_pitch)
    else:humanoid.follow()

# A host may lock its lens. Keep the yard's own preference untouched.
func default_fov() -> float:
    return _scene_fov

func set_fov_override(degrees:int) -> void:
    _fov_override = degrees
    view.fov = float(degrees) if degrees else vertical_fov

func can_mount(actor: CharacterBody3D, replacing:bool=false) -> bool:
    if not replacing and actor.get_script() != null: return false
    for node in actor.get_children():
        if node is CollisionShape3D and node.shape is CapsuleShape3D: return true
    return false

func mount(actor: CharacterBody3D, persist:bool, mask:int=1, reference:Node3D=null) -> void:
    # Keep every existing reference to the body, collider, transform and RID.
    # The yard creates a Motor directly. The world lends its unscripted body.
    var borrowed:=actor.get_script()==null
    _world_player=borrowed
    if borrowed: actor.set_script(Motor)
    player=actor as Motor
    if borrowed: player.bind_existing(mask)
    player.add_child(self)
    body=Figure.new()
    presentation=Presentation.new()
    view=Camera3D.new()
    _scene_fov=vertical_fov
    # The world supplies no reference. Start with the addon's human on a
    # fresh profile. A saved H01 selection and custom scenes take priority.
    var world_survivor:=reference==null and player_visual_scene==null
    if world_survivor:survivor=true
    settings_path=SETTINGS if persist else ""
    if not settings_path.is_empty(): load_settings(settings_path)
    player.allow_ledge_jump=allow_ledge_jump
    stance_height=S.LOW_EYE if player.duck else eye_target
    eye_actual=stance_height
    look_yaw=player.global_rotation.y
    _capsule_probe.radius = .17
    _visor.size = Vector3(.48,.25,.48)
    _clearance.shape=_visor
    _clearance.collision_mask=mask
    _chase.shape=_capsule_probe
    _chase.collision_mask=mask
    _clearance.exclude=[player.get_rid()]
    _chase.exclude=[player.get_rid()]
    _build_body(reference,world_survivor)
    view.name = "Eye"
    presentation.add_child(view)
    presentation.setup({} if custom else body.parts,null if custom else body)
    view.keep_aspect = Camera3D.KEEP_HEIGHT
    view.fov = vertical_fov
    view.near = .08
    view.far = 3300
    view.make_current()
    view.position.y=stance_height

# Same assembly for a driven player, passive replica or portrait.
func _build_body(reference:Node3D,world_survivor:bool) -> void:
    body.name = "H01"
    presentation.name = "Presentation"
    add_child(presentation)
    presentation.add_child(body)
    if reference!=null: body.construct_from(reference)
    else: body.construct()
    if world_survivor:
        body.survivor_library=Figure.survivor_path()
        body.study_gait=true
        body.crouch_pose=load("res://addons/addon_character_calibration/anatomy/crouch.gd").new(body.parts)
        _world_actions=load("res://addons/addon_character_calibration/anatomy/world_actions.gd").new(self)
    if player_visual_scene!=null:
        var visual := player_visual_scene.instantiate()
        if visual is Node3D and visual.has_method("apply_calibration_pose"):
            custom = visual
            presentation.add_child(custom)
            body.hide()
        else:
            visual.free()
            push_warning("Player scene needs Node3D.apply_calibration_pose(sample). Using H01.")
    if survivor and not change_model(true):
        survivor=false
        if not custom:push_warning("Survivor meshes unavailable. Using H01.")

# The optional yard inventory can exercise the same presentation without
# a session, inventory debits or an attack authority.
func enable_study_actions() -> RefCounted:
    if not study_hands or not body.human:return null
    if not _world_actions:
        _world_actions=load("res://addons/addon_character_calibration/anatomy/world_actions.gd").new(self)
        _world_actions.prepare()
    return _world_actions

func action_presenter() -> RefCounted:
    return _world_actions

func unmount() -> void:
    if _world_actions:_world_actions.cancel()
    player.set_script(null)
    player=null

const OPTIONS := [&"hands",&"third",&"interpolate_motion",&"soften_double_ticks",&"eye_target",&"vertical_fov",&"sensitivity",&"allow_ledge_jump",&"survivor",&"two_handed_axe",&"open_palm_strike"]
func load_settings(path:String) -> void:
    var config:=ConfigFile.new()
    if config.load(path)!=OK: return
    for option in OPTIONS:
        var value:Variant=config.get_value("view",option,get(option))
        if typeof(value)==typeof(get(option)):
            if value is float and not is_finite(value): continue
            set(option,value)
    _clamp_options()

func _clamp_options() -> void:
    eye_target=clampf(eye_target,1.48,1.73)
    vertical_fov=clampf(vertical_fov,55,95)
    sensitivity=clampf(sensitivity,.01,.50)

func save_settings() -> void:
    if settings_path.is_empty(): return
    var config:=ConfigFile.new()
    for option in OPTIONS: config.set_value("view",option,get(option))
    if config.save(settings_path)!=OK: push_warning("Could not save player calibration settings.")

func adjust(k:int, step:int) -> void:
    if k==0: eye_target=clampf(snappedf(eye_target+step*.01,.01),1.48,1.73)
    if k==1:
        if _fov_override: return
        vertical_fov=clampf(vertical_fov+step,55,95)
        view.fov=vertical_fov
    if k==2: sensitivity=clampf(snappedf(sensitivity+step*.01,.01),.01,.50)
    save_settings()

func command(k:int) -> bool:
    match k:
        KEY_SPACE:
            jump_requested=true
            return true
        KEY_J:
            if player.native!=null: return false
            allow_ledge_jump=not allow_ledge_jump
            player.allow_ledge_jump=allow_ledge_jump
            player.grace_left=0.0
        KEY_E: eye_target=1.65 if absf(eye_target-S.EYE)<.001 else S.EYE
        KEY_BRACKETLEFT,KEY_BRACKETRIGHT:
            adjust(0,1 if k==KEY_BRACKETRIGHT else -1)
            return true
        KEY_F: hands=not hands
        KEY_I: interpolate_motion=not interpolate_motion
        KEY_V: third=not third
        _: return false
    save_settings()
    return true

func look(relative:Vector2) -> void:
    look_yaw=wrapf(look_yaw-deg_to_rad(relative.x*sensitivity),-PI,PI)
    look_pitch=clampf(look_pitch-deg_to_rad(relative.y*sensitivity),deg_to_rad(-86),deg_to_rad(83))

func reset_pose() -> void:
    if _world_actions:_world_actions.cancel()
    # A station warp already raises both arms. Don't replay the previous
    # station's equip, stop or landing on top of that transition.
    if body.carry_pose:body.carry_pose.reset(held_item)
    if body.crouch_pose:body.crouch_pose.clear()
    if body.traversal:body.traversal.reset()
    body.stride=0.0
    body.reach=0.0
    body.foot_y=[0.0,0.0]
    body.on_steps=false
    crouch_blend=0
    player.resting=false
    stance_height=S.LOW_EYE if player.duck else eye_target
    presentation.valid=false
    presentation.begin_tick()
    _camera(0.0)

func begin_flight() -> void:
    jump_requested=false
    player.clear_motion()

func simulate(dt:float,dir:Vector3,fast:bool,low:bool) -> void:
    player.face(look_yaw)
    player.simulate(dt,dir,fast,jump_requested,low)
    jump_requested=false

func travel(dir:Vector3,fast:bool) -> Vector3:
    return player.global_basis*dir*(S.DUCK if player.duck else (S.RUN if fast else S.WALK))

func speed_bound() -> float:
    return S.RUN+Motor.JUMP_SPEED

func crouching() -> bool:
    return player.duck

func _camera(dt:float) -> Vector3:
    var target := S.LOW_EYE if player.duck else eye_target
    stance_height = move_toward(stance_height,target,S.EYE_RATE*dt)
    # The motor owns vertical motion, including ascending and descending
    # steps. Keep the optical origin at the chosen stance in the same tick.
    eye_actual = stance_height
    if player.duck:
        # Keep the near corners under a low lintel while the capsule changes first.
        var start := player.global_position+Vector3.UP*.78
        var check := _clearance
        check.transform = Transform3D(Basis.IDENTITY,start)
        check.motion = Vector3.UP*maxf(.001,eye_actual-.78)
        var bound := get_world_3d().direct_space_state.cast_motion(check)
        if bound.size()==2: eye_actual = minf(eye_actual,.78+check.motion.y*bound[0])
    crouch_blend = clampf((eye_target-eye_actual)/(eye_target-S.LOW_EYE),0,1)
    var eye := player.global_position+Vector3.UP*eye_actual
    var aim := player.global_basis*Basis(Vector3.RIGHT,look_pitch)
    var forward := -aim.z
    var desired := Transform3D(aim,eye)
    var chase:=Vector3.ZERO
    var focus_point:=Vector3.ZERO
    var local:=true
    if third:
        var offset := aim*Vector3(.51,.32,3.06)
        var q := _chase
        q.transform = Transform3D(Basis.IDENTITY,eye)
        q.motion = offset
        var hit := get_world_3d().direct_space_state.cast_motion(q)
        var frac := hit[0] if hit.size()==2 else 1.0
        if frac>.22:
            var focus := player.ray(eye,eye+forward*24.0)
            chase = eye+offset*maxf(0,frac-.02)
            focus_point = focus.get("position",eye+forward*24.0)
            local=false
    # Leave the rendered transform alone when the physics sample is identical.
    # Chase collision, focus and low-roof clearance are still queried every tick.
    if player.resting and presentation.valid and player.reset_id==_camera_epoch \
        and desired==_eye_pose and chase==_last_chase and focus_point==_last_focus and local==body.local_view:
        return eye
    presentation.begin_tick()
    body.first_person(local)
    if view.global_transform!=desired: view.global_transform = desired
    if not local:
        view.global_position=chase
        view.look_at(focus_point,aim.y)
    _camera_epoch=player.reset_id
    _eye_pose=desired
    _last_chase=chase
    _last_focus=focus_point
    _camera_sample=view.transform
    return eye

func sample(dt:float) -> Vector3:
    _ticks+=1
    var eye:Vector3 = _camera(dt)
    var facing := player.global_basis
    var fwd := -facing.z
    var vel := facing.inverse()*player.last_motion
    if held_visual!=null:_update_grip()
    if body.traversal and body.human and body.study_gait:
        if player.climbing:body.traversal.ladder=player.global_transform.affine_inverse()*player.attached_ladder
        if body.swimming and not player.swimming:body.traversal.reset()
    body.climbing=player.climbing
    body.swimming=player.swimming
    var traversing:=body.climbing or body.swimming
    if not traversing: vel.y = 0
    var wall := 0.0
    var performing:bool=_world_actions!=null and _world_actions.active
    # The study survivor's hand poses do not depend on world geometry.
    # Keep the original proximity demonstration for the reference mannequin.
    if hands and not traversing and not performing and not (body.human and study_hands):
        for i in range(-1,2):
            var path:Vector3 = eye-Vector3.UP*.21+facing.x*(i*.21)
            var hit := player.ray(path,path+fwd*.75)
            if not hit.is_empty():
                wall = maxf(wall,clampf((.72-path.distance_to(hit.position))/.26,0,1))
    body.on_steps=body.human and body.plant_boots and player.supported and not traversing \
        and step_provider.is_valid() and step_provider.call(player,body)
    for i in (0 if body.on_steps else 2):
        var y := 0.0
        if player.supported:
            var ankle:Vector3 = player.to_global(body.anchors[SOLES[i]])
            ankle.y = player.position.y
            var ray := player.ray(ankle+Vector3.UP*.32,ankle-Vector3.UP*.46)
            if not ray.is_empty(): y = clampf(ray.position.y-player.position.y,-.32,.30)
        body.foot_y[i] = move_toward(body.foot_y[i],y,dt*3.9)
    # Keep the pelvis, feet and carried item on one gait. The host still
    # receives actual velocity and action timers still use real seconds.
    _gait_scale=1.0
    if _world_player and body.study_gait and body.human and body.plant_boots \
            and not traversing and player.stride_speed<=Figure.RUN_THRESHOLD:
        _gait_scale=body.walk_scale(player.duck)
    if rig_enabled and body.human and not body.local_view and not pose_updated.has_connections():
        humanoid.advance_motor(dt,vel*_gait_scale,player,look_pitch,hands,crouch_blend)
        presentation.record(player.global_position,_camera_sample,false,player.reset_id,false,true)
        return eye
    if presentation.independent: body._can_reuse=false
    if presentation.firearm:advance_firearm(dt,player.stride_speed*_gait_scale,player.supported)
    body.pose(dt,crouch_blend,vel*_gait_scale,player.supported,hands or traversing or performing or presentation.firearm!=null,look_pitch,wall,_camera_sample.origin)
    presentation.record(player.global_position,_camera_sample,body.local_view,player.reset_id,body.pose_reused)
    if custom or pose_updated.has_connections():
        var packet := {"version":1,"dt":dt,"first_person":body.local_view,"eye_local":player.to_local(eye),
            "pitch":look_pitch,"crouch":crouch_blend,"grounded":player.supported,"velocity_local":vel,
            "climbing":player.climbing,"swimming":player.swimming,"held_item":held_item,
            "stride_phase":body.phase,"stride_weight":body.stride,"hands":body.reach,"anchors":body.anchors.duplicate()}
        if custom: custom.call("apply_calibration_pose",packet)
        pose_updated.emit(packet)
    return eye

# Session prediction supplies the feet and the eye. Do not feed a second
# movement solution or a camera transform back into the authoritative body.
func present_replica(delta:float,feet:Vector3,velocity:Vector3,grounded:bool,low:bool) -> void:
    var eye:=view.global_transform
    look_yaw=eye.basis.get_euler().y
    look_pitch=eye.basis.get_euler().x
    var facing:=Basis(Vector3.UP,look_yaw)
    var optical:=Transform3D(facing,feet).affine_inverse()*eye
    var travel:=facing.inverse()*velocity
    travel.y=0.
    body.first_person(not third)
    body.climbing=false
    body.swimming=false
    body.on_steps=false
    advance_firearm(delta,travel.length(),grounded)
    presentation.begin_tick()
    body.pose(delta,float(low),travel,grounded,hands or _world_actions.active or presentation.firearm!=null,look_pitch,0.,optical.origin)
    if body.carry_pose and body.gripping and body.reach>0.:
        body.carry_pose.advance(delta,travel.length(),body.arm_state.y,grounded)
        presentation.invalidate_pose()
    presentation.record(feet,optical,not third,0,body.pose_reused)
    present(1.,delta)

func present(alpha:float,carry_delta:float=-1.) -> void:
    if not presentation.valid: return
    if _world_actions and _world_actions.active:
        _world_actions.present(alpha,get_process_delta_time() if carry_delta<0. else carry_delta)
        return
    if shared_motion and _world_player and _world_actions:_world_actions.sync_tool()
    draw_pose(alpha,carry_delta)

func draw_pose(alpha:float,carry_delta:float,lifting:=false,finish_skin:=true) -> void:
    if player and body.carry_pose and body.gripping and not third and body.reach>0.:
        var dt:=get_process_delta_time() if carry_delta<0. else carry_delta
        body.carry_pose.advance(dt,player.stride_speed*_gait_scale,body.arm_state.y,player.supported or not study_hands.shared_carry)
        presentation.invalidate_pose()
    if presentation.gesture and not lifting:
        presentation.gesture.advance(self,get_process_delta_time() if carry_delta<0. else carry_delta)
    var weight:=presentation.phase(alpha,_ticks,soften_double_ticks) if interpolate_motion else 1.0
    _ticks=0
    presentation.show_frame(weight,look_yaw,look_pitch,view if player else null,finish_skin)
    if rig_enabled:present_humanoid()
    if wardrobe:wardrobe.sync_pose()
