# SPDX-License-Identifier: 0BSD
extends "res://addons/player_runtime/view_provider.gd"
## Bounded presentation offsets; never changes the movement motor or aim basis.
var kick:=0.0
var pitch:=0.0
var landing:=0.0
var fall_speed:=0.0
var was_grounded:=true
var smooth_velocity:=Vector3.ZERO
var offset:=Vector3.ZERO
var bank:=0.0
func _init()->void:
    optional_feel=true
func reset()->void:
    kick=0;pitch=0;landing=0;fov_pulse=0;fall_speed=0;was_grounded=true
    smooth_velocity=Vector3.ZERO;offset=Vector3.ZERO;bank=0
func shot(aiming:bool)->void:
    var strength:=.35 if aiming else 1.0
    kick=minf(.018,kick+.008*strength)
    pitch=minf(deg_to_rad(.7),pitch+deg_to_rad(.35)*strength)
    fov_pulse=minf(.30,fov_pulse+.15*strength)
func step(delta:float,velocity:Vector3,grounded:bool,turn_rate:float,aiming:bool,allow_sway:bool=true)->Transform3D:
    var dt:=clampf(delta,0,.05)
    if not grounded:fall_speed=maxf(fall_speed,-velocity.y)
    if grounded and not was_grounded and fall_speed>1.5:
        landing=minf(.020,landing+clampf(fall_speed*.002,.004,.018))
        fov_pulse=minf(.30,fov_pulse+.12)
    if grounded:fall_speed=0
    was_grounded=grounded
    var strength:=.2 if aiming else 1.0
    smooth_velocity=smooth_velocity.lerp(velocity,1-exp(-10*dt))
    var lag:Vector3=(smooth_velocity-velocity)*.002*strength
    lag=Vector3(clampf(lag.x,-.008,.008),0,clampf(lag.z,-.006,.006))
    offset=offset.lerp(lag,1-exp(-14*dt))
    bank=lerpf(bank,clampf(-turn_rate*.008,-.012,.012)*strength,1-exp(-14*dt))
    if not allow_sway:offset=Vector3.ZERO;bank=0
    kick*=exp(-16*dt);pitch*=exp(-16*dt);landing*=exp(-13*dt);fov_pulse*=exp(-16*dt)
    return Transform3D(Basis.from_euler(Vector3(pitch,0,bank)),offset+Vector3(0,-landing,kick))

# Original owns the R11 animation mode, camera boom, overview and visual
# feedback. The host retains camera references used by the rest of the world.
func update_camera(host:Node,game:Node,delta:float)->void:
    if host.editor_camera!=null:
        game.terrain.render_view=host.editor_camera.global_position
        game.tool_view.global_transform=game.player.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,1.65,-.03))
        return
    if host.entry.active:return
    game.tool_view.human.crouched=game.crouched
    var wanted:bool=(host.enabled or host.overview) and not game.world_vehicle.driving and not game.player.has_meta("_tf_session_carrier")
    if host.active!=wanted or host._bound_overview!=host.overview:
        host.active=wanted
        host._bound_overview=host.overview
        host.arm.process_mode=Node.PROCESS_MODE_INHERIT if host.active else Node.PROCESS_MODE_DISABLED
        game.tool_view.human.set_third_person(host.active)
        if not host.active:game.tool_view.transform=Transform3D.IDENTITY
        host._bind_view(host.third_camera if host.active else game.camera)
    if not host.active:
        game.terrain.render_view=Vector3.INF
        return
    # Keep the single animated body upright at the feet while the eye pitches.
    game.tool_view.global_transform=game.player.global_transform*Transform3D(Basis.IDENTITY,Vector3(0,1.65,-.03))
    game.tool_view.global_position+=host.correction_offset
    host.third_camera.fov=game.camera.fov;host.third_camera.far=game.camera.far
    host.third_camera.cull_mask=game.camera.cull_mask
    if host.arm.get_hit_length()<.8:host.third_camera.cull_mask&=~(1<<19)
    if host.overview:
        host.zoom_distance=lerpf(host.zoom_distance,host.overview_distance,1.0-exp(-8.0*delta))
        if host._overview_environment!=null:host._overview_environment.fog_density=host._overview_fog_density/maxf(1.0,host.zoom_distance/64.0)
        host.arm.spring_length=host.zoom_distance
        host.arm.global_rotation=Vector3(host.orbit_pitch,host.orbit_yaw,0)
        host.third_camera.rotation=Vector3.ZERO
        host.third_camera.far=maxf(3300,host.third_camera.global_position.distance_to(Vector3(1024,128,1024))+1600)
        game.terrain.render_view=host.third_camera.global_position
        game.terrain.render_projection_scale=clampf(host.third_camera.get_viewport().get_visible_rect().size.y/1080.0*tan(deg_to_rad(75.0)*.5)/tan(deg_to_rad(host.third_camera.fov)*.5),.25,2.0)
        return
    game.terrain.render_view=Vector3.INF
    host.arm.spring_length=3.4
    host.arm.rotation=Vector3(-atan2(.25,3.4),atan2(.6,3.4),0)
    var eye:Vector3=game.camera.global_position
    var end:Vector3=eye-game.camera.global_basis.z*120
    var hit:Dictionary=game.structures.blocks.raycast_scene(eye,end,15|(1<<16)|(1<<18),[game.player.get_rid()])
    host.aim_point=hit.position if not hit.is_empty() else end
    if host.third_camera.global_position.distance_squared_to(host.aim_point)>.01:host.third_camera.look_at(host.aim_point,game.camera.global_basis.y)

func present_equipment(host:Node,game:Node,delta:float,fov_locked:bool)->void:
    if (not host._apply_pose and game.equipped_tool!=9) or host.active or host.entry.blocks_actions() or game.loading_active or game.shutdown_requested or game.fly or game.world_vehicle.driving or game.player.has_meta("_tf_session_carrier") or not game.app_focused or game.session_menu.visible_ui() or game.player_hud.inventory_open or game.player_life.dead:
        host._clear_feel();return
    var yaw:float=game.camera.global_rotation.y
    var turn:=angle_difference(host._feel_yaw,yaw)/maxf(.001,delta);host._feel_yaw=yaw
    var local_velocity:Vector3=game.player.global_basis.inverse()*game.player.velocity
    var pistol:bool=game.equipped_tool==9
    game.tool_view.transform=step(delta,local_velocity,game.player.is_on_floor(),turn,game.tool_view.human.rifle_aiming,not pistol) if host._apply_pose else Transform3D.IDENTITY
    if pistol:game.tool_view.transform*=game.combat.pistol_trial.motion(delta,local_velocity,game.player.is_on_floor(),turn,game.tool_view.human.rifle_aiming)
    else:game.combat.pistol_trial.reset_motion()
    if fov_locked: return
    if not is_equal_approx(game.camera.fov,host._last_feel_fov):host._feel_base_fov=game.camera.fov
    host._feel_fov=fov_pulse;game.camera.fov=host._feel_base_fov+host._feel_fov;host._last_feel_fov=game.camera.fov
