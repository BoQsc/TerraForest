# SPDX-License-Identifier: 0BSD
extends CharacterBody3D
const S = preload("scale.gd")
var native:Variant
var capsule:CollisionShape3D
var full := CapsuleShape3D.new()
var duck := false
var supported := false
var slope := 0.0
var stepped := false
var delta_y := 0.0
var reset_id := 0
var stride_speed := 0.0
var walk_scale := 1.0
var last_motion := Vector3.ZERO
var margin := S.MARGIN
var backend := "Lab motor"
var normal := Vector3.UP
var tread := false
var _stair_normal := Vector3.UP
var _support_id := 0
var _step_body := RID()
const GRAVITY := 20.0
const JUMP_SPEED := 7.0
# Leave 3 m/s of initial separation above the takeoff plane. With gravity
# at 20 m/s² this yields about 0.23 m of vertical clearance on a steady grade.
const MAX_JUMP_RISE_RATE := JUMP_SPEED-3.0
var _jump_grade := Vector3.ZERO
# The lab can allow one press after a genuine walk-off. Never renew it from a jump.
const GRACE_WINDOW := .100
var allow_ledge_jump := true
var grace_left := 0.0
var jump_kind := 0 # 0 none, 1 ground impulse, 2 late impulse, 3 no impulse observed
var previous_support := false
var wall_contact := false
# Hosts supply observations. This motor still owns all capsule motion.
var ladder_source:Node3D
var ladder_frame:Callable
var stair_entry:Callable
# A 25 cm first tread can have up to 15 cm of exposed foundation.
# This only extends the search for support. Every sweep still uses S.STEP.
const ENTRY_TOP := .40
var attached_ladder:=Transform3D.IDENTITY
var water_query:Callable
var vertical_input:Callable
var climbing:=false
var swimming:=false
var depth:=0.0
var detach_time:=0.0
var _bump := KinematicCollision3D.new()
var _ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.DOWN,1)
var _stand := PhysicsShapeQueryParameters3D.new()
var resting := false
var _settled_at := Transform3D.IDENTITY
var _can_rest := false
var _requested_yaw := INF
var _facing := Basis.IDENTITY

func face(yaw:float) -> void:
    # PI can read back as -PI, and Node3D may round the input to a float.
    if yaw==_requested_yaw and basis==_facing: return
    rotation.y = yaw
    _requested_yaw = yaw
    _facing = basis

func configure(prefer_native:bool) -> void:
    if prefer_native and ClassDB.class_exists("NativePlayerMovement"):
        var candidate = ClassDB.instantiate("NativePlayerMovement")
        if candidate and candidate.has_method("prepare_movement") and candidate.has_method("integrate_prepared") and candidate.has_method("update_crouch") and candidate.has_method("configure_body") and candidate.call("configure_body",self):
            native = candidate
            backend = "TerraForest native"
            for c in get_children():
                if c is CollisionShape3D:
                    capsule = c
                    break
    full.radius = S.RADIUS
    full.height = S.STAND
    _stand.shape = full
    _stand.collision_mask = 1
    if native==null:
        collision_layer = 2
        collision_mask = 1
        floor_snap_length = S.SNAP
        floor_constant_speed = true
        floor_max_angle = deg_to_rad(S.MAX_SLOPE)
        safe_margin = S.MARGIN
        max_slides = 8
        wall_min_slide_angle = 0.0
        capsule = CollisionShape3D.new()
        capsule.shape = full.duplicate()
        capsule.position.y = S.STAND*.5
        add_child(capsule)

func bind_existing(mask:int) -> void:
    # TerraForest and H01 have the same metres, capsule and floor profile.
    # Reuse the live shape without creating a second body or native solver.
    for node in get_children():
        if node is CollisionShape3D and node.shape is CapsuleShape3D:
            capsule=node
            break
    duck=capsule.shape.height<S.STAND-.001
    full.radius=S.RADIUS
    full.height=S.STAND
    _stand.shape=full
    _stand.exclude=[get_rid()]
    _stand.collision_mask=mask
    _ray.exclude=[get_rid()]
    _ray.collision_mask=mask
    supported=is_on_floor()
    normal=get_floor_normal() if supported else Vector3.UP

func stand_clear() -> bool:
    _stand.transform = Transform3D(Basis.IDENTITY,global_position+Vector3.UP*(S.STAND*.5))
    return get_world_3d().direct_space_state.intersect_shape(_stand,1).is_empty()

func stance(request:bool) -> void:
    if native!=null:
        duck = native.call("update_crouch",self,request)
    elif duck!=request and (request or stand_clear()):
        duck = request
        var h := S.LOW if duck else S.STAND
        capsule.shape.height = h
        capsule.position.y = h*.5

func reset_at(p:Vector3,yaw:float) -> void:
    reset_id += 1
    global_position = p+Vector3.UP*S.MARGIN
    face(yaw)
    clear_motion()
    stance(false)
    if native!=null and native.has_method("refresh_contacts"):
        native.call("refresh_contacts",self)
    reset_physics_interpolation()

# Flight borrows the same body without a warp. Discard ground and traversal
# state so landing cannot reuse a ladder, step or late jump from takeoff.
func clear_motion() -> void:
    climbing=false
    swimming=false
    detach_time=0.0
    depth=0.0
    resting = false
    _can_rest = false
    grace_left = 0.0
    _jump_grade = Vector3.ZERO
    previous_support = false
    wall_contact = false
    jump_kind = 0
    velocity = Vector3.ZERO
    supported = false
    tread = false
    normal = Vector3.UP
    _stair_normal = Vector3.UP
    _support_id = 0
    _step_body = RID()
    last_motion = Vector3.ZERO
    delta_y = 0
    stride_speed = 0

func ray(a:Vector3,b:Vector3) -> Dictionary:
    _ray.from = a
    _ray.to = b
    return get_world_3d().direct_space_state.intersect_ray(_ray)

# The swept capsule can touch a steep corner even on level stairs. Ascending
# requires a flat tread at the contacted edge on that same static body.
# Descending requires a nearby landing just beyond the contacted edge.
func _world_step(contact:int, end:Vector3, displacement:Vector3, dy:float, hit_normal:Vector3) -> bool:
    if displacement.length_squared()>.25: return false
    var rid:=_bump.get_collider_rid(contact)
    if not rid.is_valid() or PhysicsServer3D.body_get_mode(rid)!=PhysicsServer3D.BODY_MODE_STATIC: return false
    if displacement.is_zero_approx(): return rid==_step_body and absf(dy)<margin*.5
    var base:=global_position.y
    if dy<0:
        # With 25 cm treads the centre can already be over the *next*
        # step. Measure a single riser relative to the swept edge instead.
        var top:=_bump.get_position(contact)+displacement.normalized()*.02+Vector3.UP*margin*2.0
        var landing:=ray(top,top-Vector3.UP*(S.STEP+margin*3.0))
        return not landing.is_empty() and landing.normal.y>=.999 and landing.position.y<=end.y+margin \
            and PhysicsServer3D.body_get_mode(landing.rid)==PhysicsServer3D.BODY_MODE_STATIC
    # At an oblique approach the leading rim can still be over the
    # ground when the side of the capsule hits the riser. Probe just
    # inside that edge on the body we actually swept.
    var inward:=Vector3(-hit_normal.x,0,-hit_normal.z)
    var rim:Vector3
    if inward.dot(displacement)>0.0:
        rim=_bump.get_position(contact)+inward.normalized()*.02
    else:
        rim=end+displacement.normalized()*S.RADIUS
    var reach:=ENTRY_TOP if rim.y>base+S.STEP and stair_entry.is_valid() else S.STEP
    rim.y=base+reach+margin
    var hit:=ray(rim,rim-Vector3.UP*(reach+margin))
    if hit.is_empty() or hit.rid!=rid or hit.normal.y<.999: return false
    var height:float=hit.position.y+margin-base
    # On a rounded edge the capsule may still be below the tread it is
    # climbing. Do not count the contact margin twice on the same flight.
    # The swept vertical displacement is still bounded by STEP.
    var tolerance:=margin if rid==_step_body else .001
    if height<=.001 or hit.position.y+2.0*margin<end.y: return false
    if height<=S.STEP+tolerance: return hit_normal.y>=.10
    return height<=ENTRY_TOP+margin+.001 and stair_entry.is_valid() and stair_entry.call(hit,displacement)

# Follow the actual swept capsule over a tread. A single forward ray can
# select the next step too early and leave the round capsule unsupported.
func _follow_tread(displacement:Vector3) -> bool:
    var was_tread := tread
    tread = false
    if not supported or velocity.y>.001: return false
    if not was_tread and displacement.is_zero_approx(): return false
    var initial := global_transform
    var rise := Vector3.UP*S.STEP
    var above := initial.translated(rise)
    var target := above.translated(displacement)
    if not test_move(target,Vector3.DOWN*(S.STEP+S.SNAP),_bump,margin,false,4): return false
    var best := -1.0
    var hit_normal:=Vector3.UP
    var selected_shape:Object
    var contact:=0
    for i in _bump.get_collision_count():
        var y := _bump.get_normal(i).y
        if y>best:
            contact=i
            selected_shape = _bump.get_collider_shape(i)
            best = y
            hit_normal=_bump.get_normal(i)
    var tagged := selected_shape!=null and selected_shape.has_meta("calibration_tread")
    # A slow approach may only graze the round edge. Only accept that
    # shallow contact after the host identifies an exposed first tread.
    var end := target.origin+_bump.get_travel()
    var dy := end.y-initial.origin.y
    if best<.10 and (best<=0. or dy<=0. or tagged or not stair_entry.is_valid()): return false
    # At sprint speed the full stride can already overlap the first
    # edge at sweep height. Recast a shorter stride, never use recovery
    # as a step or raise the capsule above the normal clearance limit.
    if dy>S.STEP-margin and displacement.length_squared()>.01 and not tagged and stair_entry.is_valid():
        return _follow_tread(displacement.limit_length(.09))
    if dy>S.STEP+.001 or dy< -S.SNAP-.001: return false
    var world_step:=false
    if not tagged and (not was_tread or _step_body.is_valid() or best<.999 or dy>.008):
        if absf(dy)<=margin*2 and best>=.999: return false
        if not _world_step(contact,end,displacement,dy,hit_normal): return false
        world_step=true
    # Check clearance only for candidates that actually reached a tread.
    if test_move(initial,rise,null,margin): return false
    if not displacement.is_zero_approx() and test_move(above,displacement,null,margin): return false
    # A new cast from the last rounded contact can oscillate by about
    # a millimetre. Reuse its height only on the same static tread when
    # idle or crossing the incline level. Always recast to detect removal.
    var flight:StaticBody3D=selected_shape.get_meta("stair_flight") if tagged and selected_shape.has_meta("stair_flight") else null
    var continuous:=flight!=null and (flight.collision_layer & collision_mask)!=0
    var shape_id:=flight.get_instance_id() if continuous else (selected_shape.get_instance_id() if tagged else 0)
    var level:=displacement.is_zero_approx() or (_stair_normal.y<.99999 and absf(displacement.dot(_stair_normal))<.000001)
    if was_tread and (tagged or world_step) and shape_id==_support_id and level and absf(dy)<margin*.5:
        end.y=initial.origin.y
    _step_body=_bump.get_collider_rid(contact) if world_step else RID()
    _support_id=shape_id
    if global_position!=end: global_position = end
    tread = tagged or world_step
    # Raw tread edge normals are not a grade. On continuous stair support,
    # use the actual plane on the next jump, just like an uphill takeoff.
    _stair_normal=Vector3.UP
    if continuous and best>.65:
        var grade:Vector3=flight.get_meta("stair_grade")
        # A rounded tread edge can win the sweep by a fraction of a
        # millimetre. At its tangent the underlying incline still applies.
        _stair_normal=grade if hit_normal.dot(grade)>.99 else hit_normal
    stepped = absf(dy)>.002
    velocity.y = 0.0
    return true

# A contact earlier in move_and_slide() can be on the previous terrain
# triangle. Settle small residual gaps only on an already supported slope.
func _settle_slope() -> void:
    if not supported or velocity.y>.001 or get_floor_normal().y>.9999: return
    if not test_move(global_transform,Vector3.DOWN*.035,_bump,margin,false,4): return
    if _bump.get_travel().y>=-.001: return
    for i in _bump.get_collision_count():
        if _bump.get_normal(i).y>=cos(floor_max_angle):
            global_position += _bump.get_travel()
            return

# Only reuse an unchanged contact with a horizontal, stationary floor.
# Actually sweep the capsule each tick. Removing a block, recovering from an
# overlap or beginning to move must use the normal solver immediately.
func _floor_unchanged() -> bool:
    if not test_move(global_transform,Vector3.DOWN*.01,_bump,margin,true,4): return false
    var travel := _bump.get_travel()
    if travel.y< -margin-.0001 or travel.y>.0001 or absf(travel.x)+absf(travel.z)>.0001: return false
    if _bump.get_collision_count()!=1 or _bump.get_normal().y<.99999: return false
    var floor_body := _bump.get_collider() as StaticBody3D
    if not floor_body or floor_body is AnimatableBody3D: return false
    return floor_body.constant_linear_velocity==Vector3.ZERO and floor_body.constant_angular_velocity==Vector3.ZERO

# Active only on a real ground impulse. The optional native motor also
# exposes prepared body velocity before it integrates the collision step.
func _jump_clearance(ground_impulse:bool) -> void:
    if ground_impulse and normal.y>0.0 and normal.y<.99999:
        _jump_grade=Vector3(-normal.x,0.0,-normal.z)/normal.y
    if _jump_grade==Vector3.ZERO: return
    var excess:=velocity.dot(_jump_grade)-MAX_JUMP_RISE_RATE
    if excess>0.0 and velocity.y>0.0:
        # Gradually return uphill control over the last 100 ms before apex.
        # No added vertical energy. Cross-slope and downhill input stay intact.
        velocity-=_jump_grade*(excess*smoothstep(0.0,.10*GRAVITY,velocity.y)/_jump_grade.length_squared())

# A body must face a live rung. Probe below the feet only at the lip
# while climbing. A wall in front of the ladder blocks attachment.
func _ladder_motion(dir:Vector3,jump:bool) -> bool:
    var latched:=climbing
    climbing=false
    if detach_time>0.0 or not is_instance_valid(ladder_source): return false
    var forward:=-global_basis.z
    if not latched and dir.dot(forward)<=0.0: return false
    var start:=global_position+Vector3.UP*.15
    var hit:=ray(start,start+forward*.85)
    if hit.is_empty() and latched:
        start.y-=.45
        hit=ray(start,start+forward*.85)
    if hit.is_empty() or hit.collider!=ladder_source: return false
    var frame:Transform3D=ladder_frame.call(ladder_source,hit.rid)
    var height:=frame.basis.y.y
    if not frame.is_finite() or height<.25 or height>4.0 or not frame.basis.y.is_equal_approx(Vector3.UP*height): return false
    var normal_axis:=frame.basis.z
    var side:=frame.basis.x
    if not normal_axis.is_normalized() or not side.is_normalized() or absf(frame.basis.determinant()-height)>.001: return false
    var offset:=frame.affine_inverse()*global_position
    if absf(offset.x)>.44 or offset.y<-.15 or offset.y>3.85 or offset.z<.30 or offset.z>.62 or forward.dot(-normal_axis)<.5:return false
    var rise:=dir.dot(-normal_axis)
    if offset.y<.06 and rise<0.0:return false
    if jump:
        velocity=normal_axis*3.0+Vector3.UP*5.0
        jump_kind=1
        detach_time=.35
        return true
    climbing=true
    attached_ladder=frame
    velocity=(side*dir.dot(side)+Vector3.UP*rise)*2.0
    if offset.y>3.05 and rise>0.0: velocity-=normal_axis*2.0
    return true

func _swim_motion(delta:float,dir:Vector3,fast:bool) -> void:
    var speed:=4.5 if fast else 3.0
    var vertical:float=vertical_input.call()
    var rise:=vertical*speed if vertical!=0.0 else clampf((depth-.15)*2.0,-.5,1.0)
    var target:=(dir*speed+Vector3.UP*rise).limit_length(speed)
    velocity=velocity.lerp(target,1.0-exp(-8.0*delta))

func simulate(delta:float,local:Vector3,fast:bool,jump:bool,low:bool) -> void:
    depth=water_query.call() if water_query.is_valid() else 0.0
    swimming=depth>0.0
    if swimming: climbing=false
    detach_time=maxf(0.0,detach_time-delta)
    low=low and not swimming and not climbing
    var same_stance := low==duck
    stance(low)
    previous_support = supported
    jump_kind = 0
    wall_contact = false
    var start := global_position
    var dir := global_basis*local.limit_length(1.0)
    stepped = false
    resting = native==null and _can_rest and not swimming and not climbing and same_stance and not jump and local==Vector3.ZERO \
        and supported and velocity==Vector3.ZERO and global_transform==_settled_at and _floor_unchanged()
    if resting:
        last_motion = Vector3.ZERO
        delta_y = 0.0
        stride_speed = 0.0
        return
    _can_rest = false
    if swimming or _ladder_motion(dir,jump):
        if swimming: _swim_motion(delta,dir,fast)
        tread=false
        _step_body=RID()
        _jump_grade=Vector3.ZERO
        grace_left=0.0
        move_and_slide()
        supported=is_on_floor() and not climbing and not swimming
        wall_contact=is_on_wall()
    elif native!=null:
        if native.call("prepare_movement",self,dir,delta,fast,jump,0.0,0.0):
            _jump_clearance(jump and previous_support and not duck and is_equal_approx(velocity.y,JUMP_SPEED))
            native.call("integrate_prepared",self,delta)
        supported = is_on_floor()
        wall_contact = is_on_wall()
        if jump: jump_kind = 1 if previous_support and velocity.y>0.0 else 3
    else:
        var speed := S.DUCK if duck else (S.RUN if fast else S.WALK)
        var vertical := velocity.y-GRAVITY*delta
        var late := allow_ledge_jump and not supported and grace_left+.000001>=delta
        if supported: vertical = 0.0
        if jump:
            if not duck and (supported or late):
                vertical = JUMP_SPEED
                jump_kind = 2 if late else 1
            else:
                jump_kind = 3
        velocity = dir*speed*walk_scale + Vector3.UP*vertical
        _jump_clearance(jump_kind==1)
        if _follow_tread(dir*speed*walk_scale*delta):
            supported = true
        else:
            move_and_slide()
            supported = is_on_floor()
            wall_contact = is_on_wall()
            if not dir.is_zero_approx(): _settle_slope()
        if supported or not allow_ledge_jump or duck or jump_kind in [1,2]:
            grace_left = 0.0
        elif previous_support:
            grace_left = GRACE_WINDOW
        else:
            grace_left = maxf(0.0,grace_left-delta)
    if supported or velocity.y<=0.0: _jump_grade = Vector3.ZERO
    last_motion = (global_position-start)/delta
    delta_y = global_position.y-start.y
    stride_speed = Vector2(last_motion.x,last_motion.z).length()
    normal = _stair_normal if tread else (get_floor_normal() if is_on_floor() else Vector3.UP)
    slope = rad_to_deg(acos(clampf(normal.y,-1,1)))
    if native!=null: stepped = supported and delta_y>.12
    elif supported and not tread and not wall_contact and normal.y>=.99999 \
        and last_motion==Vector3.ZERO and velocity==Vector3.ZERO and get_platform_velocity()==Vector3.ZERO:
        _settled_at = global_transform
        _can_rest = true
