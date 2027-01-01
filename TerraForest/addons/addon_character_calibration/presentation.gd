# SPDX-License-Identifier: 0BSD
extends Node3D
# The motor stays on its physics tick. Only this visual branch moves at draw time.
# Keep one earlier solved pose for a single doubled physics update at 60 Hz.
# All three buffers contain physics samples, never extrapolated transforms.
var older_at := Vector3.ZERO
var older_view := Transform3D.IDENTITY
var older_parts:Array[Transform3D] = []
var previous_at := Vector3.ZERO
var current_at := Vector3.ZERO
var previous_view := Transform3D.IDENTITY
var current_view := Transform3D.IDENTITY
var previous_parts:Array[Transform3D] = []
var current_parts:Array[Transform3D] = []
var shells:Array[Node3D] = []
var is_local := true
var valid := false
var epoch := -1
var _still:=false
var _three_equal:=false
var _last_alpha:=-1.0
var delay:=0.0
var _applied:=false
var _held:=false
var _yaw:=0.0
var _pitch:=0.0
const Figure=preload("mannequin.gd")
var _figure:Figure
# An optional lab action works on the interpolated pose, never the history.
var gesture:RefCounted
var firearm:Node3D
# A separate skeleton can own the pose while this buffer still interpolates
# the shared motor and camera. Never interpolate stale shells back on a cut.
var independent := false
var pose_fraction := 1.
var _lower:=PackedInt32Array()
var _upper:=PackedInt32Array()
var _legs_settled:=false
# Only the study action presenter opts in. A cut or new lower-body sample
# already clears _legs_settled in record().
var reuse_stationary_legs:=false
var _older_arm:=Vector4.ZERO
var _previous_arm:=Vector4.ZERO
var _current_arm:=Vector4.ZERO
const PAYBACK:=0.125

func reset_phase() -> void:
    _last_alpha=-1.0
    delay=0.0

# Return the sample time relative to the previous tick. A negative value
# samples the earlier pair. Mouse orientation stays at the latest input.
func phase(alpha:float,ticks:int,enabled:bool) -> float:
    if not enabled:
        reset_phase()
        return alpha
    var first:=_last_alpha<0.0
    var advance:=ticks+alpha-_last_alpha
    _last_alpha=alpha
    if first or ticks<0 or ticks>2 or advance<0.0 or advance>2.1:
        delay=0.0
    elif ticks==2 and advance>1.5:
        # Keep at most one tick. A pair straddling a tick boundary can
        # represent just one normal period and needs no intervention.
        delay=minf(1.0,delay+advance-1.0)
    elif delay>0.0:
        # At ordinary speed catch up over eight updates. If the engine
        # immediately supplies a short interval, use the spare time first.
        var release:=maxf(1.0-advance,minf(PAYBACK,1.0+PAYBACK-advance))
        delay=maxf(0.0,delay-maxf(0.0,release))
    return alpha-delay

func raw_eye(alpha:float,yaw:float) -> Vector3:
    return previous_at.lerp(current_at,alpha)+Basis(Vector3.UP,yaw)*previous_view.origin.lerp(current_view.origin,alpha)

func setup(parts:Dictionary,figure:Figure=null) -> void:
    _figure=figure
    physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
    for key in parts:
        if key not in Figure.UPPER_SHELLS: _lower.append(shells.size())
        if key in Figure.UPPER_SHELLS or key=="Head": _upper.append(shells.size())
        shells.append(parts[key])
        older_parts.append(Transform3D.IDENTITY)
        previous_parts.append(Transform3D.IDENTITY)
        current_parts.append(Transform3D.IDENTITY)

func begin_tick() -> void:
    # Only needed when constructing a new physics sample.
    _held=false
    if transform!=Transform3D.IDENTITY: transform = Transform3D.IDENTITY

func record(at:Vector3,camera:Transform3D,local:bool,reset_id:int,reuse:=false,driven:=false) -> void:
    var cut := not valid or epoch!=reset_id or is_local!=local
    var resume := independent and not driven
    independent = driven
    if cut: reset_phase()
    older_at = at if cut else previous_at
    older_view = camera if cut else previous_view
    previous_at = at if cut else current_at
    current_at = at
    previous_view = camera if cut else current_view
    current_view = camera
    if _figure:
        _older_arm=_figure.arm_state if cut else _previous_arm
        _previous_arm=_figure.arm_state if cut else _current_arm
        _current_arm=_figure.arm_state
    # Rotate solved samples. On settling, copy the last solved pose once.
    # Do not read an interpolated shell back into the physics history.
    var reused:=reuse and epoch>=0 and not resume
    _three_equal=reused and (_still or cut)
    if cut or not reused:_legs_settled=false
    if independent:
        _applied=false
    elif cut or not reused or not _still:
        var spare:=older_parts
        older_parts=previous_parts
        previous_parts=current_parts
        current_parts=spare
        for i in shells.size():
            var pose:=previous_parts[i] if reused else shells[i].transform
            current_parts[i]=pose
            if cut or resume:
                previous_parts[i]=pose
                older_parts[i]=pose
        _applied=false
    _still=reused
    if cut or previous_at!=current_at or previous_view!=current_view: _held=false
    is_local = local
    epoch = reset_id
    valid = true

func invalidate_pose() -> void:
    _applied=false

func invalidate_body_pose() -> void:
    _legs_settled=false
    _applied=false

func settled_legs()->bool:
    return reuse_stationary_legs and _legs_settled and _three_equal

func show_frame(alpha:float,yaw:float,pitch:float,cam:Camera3D,finish_skin:=true) -> void:
    if not valid: return
    var earlier:=alpha<0.0 and is_local
    if _held and _applied and yaw==_yaw and pitch==_pitch and not earlier: return
    var new_pitch:=pitch!=_pitch
    _yaw=yaw
    _pitch=pitch
    _held=not earlier and previous_at==current_at and previous_view==current_view
    var weight:=clampf(alpha+1.0 if earlier else alpha,0.0,1.0)
    var at:=older_at.lerp(previous_at,weight) if earlier else previous_at.lerp(current_at,weight)
    var world:=Transform3D(Basis(Vector3.UP,yaw),at)
    if global_transform!=world: global_transform=world
    var local:Transform3D
    if is_local:
        var eye:=older_view.origin.lerp(previous_view.origin,weight) if earlier else previous_view.origin.lerp(current_view.origin,weight)
        local=Transform3D(Basis(Vector3.RIGHT,pitch),eye)
    else:
        local=previous_view.interpolate_with(current_view,weight)
    if cam and cam.transform!=local: cam.transform=local
    if independent:
        pose_fraction = weight
        return
    var prior_pair:=earlier and not _three_equal
    var update:=not _applied or prior_pair
    if not update and not new_pitch: return
    var a:=older_parts if prior_pair else previous_parts
    var b:=previous_parts if prior_pair else current_parts
    var arm:=Vector4.ZERO
    var upper_only:=false
    if is_local and _figure:
        arm=_older_arm.lerp(_previous_arm,weight) if prior_pair else _previous_arm.lerp(_current_arm,weight)
    if arm.w>0.0:
        upper_only=reuse_stationary_legs and _legs_settled and _three_equal
        if update and not upper_only:
            for i in _lower:
                shells[i].transform=a[i].interpolate_with(b[i],weight)
            _legs_settled=reuse_stationary_legs and _still and _three_equal
        _figure.solve_hands(arm,local,_figure.parts.Pelvis.position,_figure.parts.Head.position,false,gesture,not finish_skin)
    elif update:
        # A study action can change every draw even when the character
        # has stopped. Restore the nine moving parts without resampling
        # stationary legs. Motion and view cuts still fit the entire rig.
        upper_only=_legs_settled and _three_equal and not is_local
        if upper_only:
            for i in _upper:shells[i].transform=b[i]
        else:
            for i in shells.size():
                shells[i].transform=a[i].interpolate_with(b[i],weight)
        _legs_settled=not is_local and _still and _figure and _figure.crouch_pose!=null
        if gesture and not is_local:gesture.pose_third(_figure,pitch)
    if firearm:firearm.solve(_figure,pitch,local)
    if finish_skin and _figure and _figure.human:
        if gesture and arm.w>=.999:_figure.fit_skin(gesture.twist,upper_only)
        else:_figure.fit_skin(Transform3D.IDENTITY,upper_only)
    _applied=_still and not prior_pair
