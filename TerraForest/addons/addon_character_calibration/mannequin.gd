# SPDX-License-Identifier: 0BSD
extends Node3D
# A dimensional linkage with interchangeable surfaces. Units are metres.
const Geo = preload("geometry.gd")
const S = preload("scale.gd")
const CERAMIC := Color("e4ddc9")
const EDGE := Color("b8b9ac")
const JOINT := Color("283938")
const GRIP := Color("475958")
const MARK := Color("e18738")
const DARK := Color("142324")
var parts := {}
var _material:StandardMaterial3D
var _source:Array[Geo]=[]
var anchors := {}
var vertex_count := 0
var triangles := 0
var local_view := false
# First-person vest fitting is local to the material-contact yard.
var fit_view_vest := false
# The material yard can drive the entire raised arm chain in camera space.
# The body and its third-person pose continue to use physical shoulders.
var stable_view_arms := false:
    set(value):
        if stable_view_arms==value:return
        stable_view_arms=value
        _can_reuse=false
        if value and _view_sleeve:
            parts.UpperArmL.set_instance_shader_parameter(&"sleeve_root",0.)
            parts.UpperArmR.set_instance_shader_parameter(&"sleeve_root",0.)
var _arm_lens := Basis.IDENTITY
const VIEW_SHOULDER := Vector3(0,S.SHOULDER-S.EYE,.125*1.69)
var _stance_weight := 0.
var stride := 0.0
var phase := 0.0
var reach := 0.0
var foot_y := [0.0,0.0]
var pose_reused:=false
var _can_reuse:=false
var _old_local:=false
var _old_ground:=false
var _old_pitch:=0.0
var _old_duck:=0.0
var _old_left:=0.0
var _old_right:=0.0
var _old_reach:=0.0
var _old_eye:=Vector3.ZERO
# The rig uses the same raised hand transforms as the original standing
# forward pose, defined in optical camera space. The midpoint lies just
# below the view. Fingertips reach into the lower corners of the image.
const WRIST_CENTRE:=Vector3(0,-.226,-.268)
const WRIST_SIDE:=.18
# Optional optical wrist frames and fitted meshes supplied by the player.
var empty_pose:RefCounted:
    set(profile):
        empty_pose=profile
        if human:_sync_open_hands()
        _can_reuse=false
const UPPER_SHELLS:=["UpperArmL","UpperArmR","ForearmL","ForearmR","HandL","HandR","Torso","Neck"]
var arm_state:=Vector4.ZERO # crouch, gait, arm swing amplitude, amount raised
var gripping:=false
var grip_skin:RefCounted:
    set(skin):
        grip_skin=skin
        if human and gripping:parts.HandR.mesh=_grip_mesh()
var carry_pose:RefCounted:
    set(profile):
        if carry_pose==profile:return
        carry_pose=profile
        _can_reuse=false
        if human and gripping:
            parts.HandR.mesh=_grip_mesh()
            if empty_pose:_sync_open_hands()
var _open_hand:Mesh
var _closed_hand:Mesh
const SURVIVOR:="res://addons/addon_character_calibration/survivor.res"
const CURRENT:=preload("anatomy/survivor_package.gd").PATH
# Only explicit authoring checks may select the local bake.
const STUDY:="res://.build/survivor-study.res"
var survivor_library:=CURRENT
var _tailored_arms:=false
var _relaxed_hands:=false
var _trousers:=false
var plant_boots:=false
const STUDY_TROUSERS:="res://addons/addon_character_calibration/anatomy/lower.gdshader"
var _study_cloth:ShaderMaterial
const STUDY_JOINT:="res://addons/addon_character_calibration/anatomy/joint.gdshader"
var _view_sleeve:=false
var crouch_pose:RefCounted
var traversal:RefCounted
var study_gait:=false:
    set(enabled):
        study_gait=enabled
        _can_reuse=false
        _fit_study_cloth()
const WALK_PACE:=1.40
const CROUCH_PACE:=.80
const RUN_THRESHOLD:=6.5
const STRIDE_LENGTH:=1.40
var _step_pace:=WALK_PACE
var _step_beat:=0.
var _step_balance:=0.
var _step_facing:=0.
var _step_transfer:=0.
var on_steps:=false
var _step_feet:=[Vector3.ZERO,Vector3.ZERO]
var _step_drop:=0.
var _step_blend:=0.
var _reference:Dictionary={}
var _survivor:Dictionary={}
var human:=false
var climbing:=false
var swimming:=false
var stroke:=0.0
var _special_pose:=false
var _left_eye:MeshInstance3D
var _right_eye:MeshInstance3D
var _eye_rng:RandomNumberGenerator
var _fixation:=Vector2.ZERO
var _glance_start:=Vector2.ZERO
var _glance_end:=Vector2.ZERO
var _glance_age:=0.0
var _glance_duration:=.08
var _next_glance:=1.1
var _next_blink:=2.35
var _blink_age:=1.0
var _eye_target:=Vector2.ZERO
var _vergence:=.013
var _neck:Node3D
var _turn:=Vector2.ZERO
var _turn_speed:=Vector2.ZERO
var _shift:=Vector3.ZERO

# The presentation cache owns Head's local transform. Keep the extra motion
# outside those samples, including on frames that reuse the entire body pose.
func enable_neck_motion() -> void:
    if _neck!=null:return
    _neck=Node3D.new()
    _neck.name="NeckMotion"
    add_child(_neck)
    parts.Head.reparent(_neck,false)

func _reset_neck() -> void:
    if _neck==null:return
    _turn=Vector2.ZERO
    _turn_speed=Vector2.ZERO
    _eye_target=Vector2.ZERO
    _shift=Vector3.ZERO
    _neck.transform=Transform3D.IDENTITY
    parts.Head.set_instance_shader_parameter(&"neck_inverse",Vector4(0,0,0,1))
    parts.Head.set_instance_shader_parameter(&"neck_shift",Vector3.ZERO)
    aim_eyes(Vector2.ZERO,0,_vergence)

func _follow_gaze(dt:float) -> bool:
    # Follow the previous fixation, leaving small saccades to the eyes.
    var goal:=_eye_target.move_toward(Vector2.ZERO,.046)*Vector2(.79,.68)
    goal=goal.clamp(Vector2(-.66,-.34),Vector2(.66,.27))
    if goal==_turn and _turn_speed==Vector2.ZERO:return false
    # Exact critically damped step in radians. A change of target retains
    # the current velocity instead of snapping or overshooting the stop.
    const RATE:=11.0
    var decay:=exp(-RATE*dt)
    var offset:=_turn-goal
    var step:=(_turn_speed+RATE*offset)*dt
    _turn=goal+(offset+step)*decay
    _turn_speed=(_turn_speed-RATE*step)*decay
    if _turn.distance_squared_to(goal)<.000001 and _turn_speed.length_squared()<.0001:
        _turn=goal
        _turn_speed=Vector2.ZERO
    var yaw:=-_turn.x
    var nod:=_turn.y
    var roll:=yaw*.075
    var rotation_basis:=Basis.from_euler(Vector3(nod,yaw,roll))
    # Split the bend between the lower cervical spine and the skull base.
    # Offsets are measured from the unturned eye-height marker, in metres.
    const LOWER:=Vector3(0,-.17,.012)
    const UPPER:=Vector3(0,-.047,.012)
    var lower_turn:=Basis.from_euler(Vector3(nod*.28,yaw*.32,roll*.35))
    _shift=LOWER+lower_turn*(UPPER-LOWER)-rotation_basis*UPPER
    var base:Vector3=parts.Head.position
    _neck.transform=Transform3D(rotation_basis,base+_shift-rotation_basis*base)
    var q:=rotation_basis.get_rotation_quaternion().inverse()
    parts.Head.set_instance_shader_parameter(&"neck_inverse",Vector4(q.x,q.y,q.z,q.w))
    parts.Head.set_instance_shader_parameter(&"neck_shift",_shift)
    return true

func _attach_eye(models:Dictionary,key:String,side:float) -> MeshInstance3D:
    var globe:=MeshInstance3D.new()
    globe.name=key
    globe.mesh=models[key]
    globe.position=Vector3(.0315*side,-.001,-.0755)
    globe.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
    globe.visibility_range_end=8
    globe.visibility_range_end_margin=.5
    parts.Head.add_child(globe)
    return globe

# Local yaw is positive toward +X. Both pupils converge at one distance.
# This changes only the two child transforms and the skin of this instance.
func aim_eyes(direction:Vector2,closure:float,convergence:=.013) -> void:
    var yaw:=clampf(direction.x,-.42,.42)
    var pitch:=clampf(direction.y,-.32,.25)
    var tilt:=Basis(Vector3.RIGHT,pitch)
    _left_eye.basis=Basis(Vector3.UP,convergence-yaw)*tilt
    _right_eye.basis=Basis(Vector3.UP,-convergence-yaw)*tilt
    _left_eye.set_instance_shader_parameter(&"eye_pose",Vector4(convergence-yaw,pitch,closure,1))
    _right_eye.set_instance_shader_parameter(&"eye_pose",Vector4(-convergence-yaw,pitch,closure,-1))
    parts.Head.set_instance_shader_parameter(&"lid_pose",Vector2(clampf(closure,0,1),pitch*6.5))

# Independent fixation and blink clocks keep running when the body pose is
# cached. Avoid the global random stream used by the game and by the yard.
func advance_eyes(dt:float,target:Vector2,distance:=2.5) -> void:
    if not human or local_view or dt<=0:return
    _glance_age+=dt
    _next_glance-=dt
    _next_blink-=dt
    _blink_age+=dt
    if _next_glance<=0:
        _glance_start=_fixation
        var amount:=.035 if distance<2.0 else .19
        if _eye_rng.randf()<.36:amount*=.16
        _glance_end=Vector2(_eye_rng.randf_range(-amount,amount),_eye_rng.randf_range(-.55,.38)*amount)
        _glance_duration=.048+.21*_glance_start.distance_to(_glance_end)
        _glance_age=0
        _next_glance=_eye_rng.randf_range(.55,2.1)
    if _next_blink<=0:
        _blink_age=0.0
        _next_blink=_eye_rng.randf_range(2.45,5.35)
    var blink:=smoothstep(0,.077,_blink_age)*(1.0-smoothstep(.111,.241,_blink_age))
    var glance:=_glance_start.lerp(_glance_end,smoothstep(0,_glance_duration,_glance_age))
    var focus:=atan(.0315/clampf(distance,.55,10.0))
    var turning:=_neck!=null and _follow_gaze(dt)
    if not turning and _eye_target==target and _vergence==focus and glance==_fixation and _blink_age>.241+dt:return
    _eye_target=_eye_target.move_toward(target,4.2*dt)
    _vergence=move_toward(_vergence,focus,.31*dt)
    _fixation=glance
    var look:=_eye_target+_fixation
    if _turn!=Vector2.ZERO:
        # Preserve the point of regard while the skull catches up. The
        # midpoint between the eyes travels around the neck during a turn.
        var ray:=-Basis.from_euler(Vector3(look.y,-look.x,0)).z
        var centre:=Vector3(0,-.001,-.0755)
        var local:=_neck.basis.transposed()*(centre+distance*ray-_shift)-centre
        look=Vector2(atan2(local.x,-local.z),atan2(local.y,Vector2(local.x,local.z).length()))
    aim_eyes(look,blink,_vergence)

# The socket is fixed in the right palm. Its local X follows a tool shaft.
const SOCKET:=Vector3(0,.086,.023)

static func survivor_path() -> String:
    # Production uses the packaged library even if a stale development bake exists.
    var args:=OS.get_cmdline_user_args()
    if "--temporary" in args and ("--study-survivor" in args or "--lab-study-survivor" in args) and ResourceLoader.exists(STUDY):
        return STUDY
    return CURRENT

func uses_current_survivor() -> bool:
    return survivor_library==CURRENT or survivor_library==STUDY

# Only change the surfaces. Attachment nodes, the held mesh, joint frames and
# the last two interpolated poses all stay in place, even halfway up a ladder.
func use_survivor(enabled:bool) -> bool:
    if enabled==human:return true
    if not _set_survivor_surfaces(enabled,parts):return false
    if human:fit_skin()
    return true

func _set_survivor_surfaces(enabled:bool,reference_parts:Dictionary) -> bool:
    if enabled and _survivor.is_empty():
        if not ResourceLoader.exists(survivor_library):return false
        var library:=load(survivor_library) as MeshLibrary
        if library==null:return false
        _tailored_arms=library.get_meta("tailored_arms",false)
        _relaxed_hands=library.get_meta("relaxed_hands",false)
        _trousers=library.get_meta("fitted_trousers",false)
        plant_boots=library.get_meta("plant_boots",false)
        var models:Dictionary={}
        for id in library.get_item_list():
            models[library.get_item_name(id)]=library.get_item_mesh(id)
        for key in ["GripR","EyeL","EyeR"]:
            if not models.get(key) is Mesh:return false
        for key in parts:
            if key in ["ForearmL","ForearmR","Neck"] or (_trousers and key in ["ThighL","ThighR","ShinL","ShinR"]):
                models[key]=null # Pose markers inside a continuous skin.
                continue
            if not models.get(key) is Mesh:return false
        for key in parts:
            _reference[key]=reference_parts[key].mesh
        if gripping:_reference.HandR=_open_hand
        # Production carries the same sleeve and leg shaders as the lab.
        # Only unpromoted historical study bakes need a material refresh.
        if survivor_library==STUDY:
            var joint:Shader=models.UpperArmR.surface_get_material(0).shader
            var source:String=load(STUDY_JOINT).code
            if joint.code!=source:joint.code=source
        _view_sleeve=uses_current_survivor()
        if survivor_library==CURRENT:
            const Package=preload("anatomy/survivor_package.gd")
            if not Package.ready():return false
            models.HandR=Package.pose("RelaxedR")
            models.HandL=Package.pose("RelaxedL")
            models.GripR=Package.pose("PowerGripR")
        _left_eye=_attach_eye(models,"EyeL",1)
        _right_eye=_attach_eye(models,"EyeR",-1)
        _eye_rng=RandomNumberGenerator.new()
        _eye_rng.seed=1703
        aim_eyes(Vector2.ZERO,0)
        _survivor=models
    var holding:=gripping
    if not enabled:_reset_neck()
    if holding:grip(false)
    human=enabled
    if _tailored_arms:_can_reuse=false
    var skin:=_survivor if human else _reference
    for key in parts:parts[key].mesh=skin[key]
    _fit_study_cloth()
    _left_eye.visible=human and not local_view
    _right_eye.visible=_left_eye.visible
    if holding:grip(true)
    elif human and empty_pose:_sync_open_hands()
    return true

# The study uses the local tailoring source while the baked control stays
# intact. Keep this override on the instance so H01 can still be selected.
func _fit_study_cloth() -> void:
    if not parts.has("Pelvis"):return
    var pelvis:MeshInstance3D=parts.Pelvis
    if not (study_gait and human and _trousers and survivor_library==STUDY):
        if _study_cloth:pelvis.material_override=null
        return
    if not _study_cloth:
        var source:=pelvis.mesh.surface_get_material(0) as ShaderMaterial
        _study_cloth=ShaderMaterial.new()
        _study_cloth.shader=load(STUDY_TROUSERS)
        for param in [&"fabric",&"roughness"]:
            _study_cloth.set_shader_parameter(param,source.get_shader_parameter(param))
    pelvis.material_override=_study_cloth

# Drive only the visible pose, after interpolation. The elbow markers and
# palm/tool transforms themselves stay identical when switching to H01.
func fit_skin(lead:=Transform3D.IDENTITY,upper_only:=false) -> void:
    # Anchor the base of the survivor's continuous head mesh to the actual
    # vest after interpolation, including the first-person shoulder offset.
    var torso:Transform3D=parts.Torso.transform
    if fit_view_vest and local_view and _view_sleeve and parts.Torso.visible and not climbing and not swimming:
        # The eye-relative reach solver supplies shoulder sockets, not a
        # rigid transform for the waist. Fit the vest between the actual
        # interpolated pelvis and those sockets after the stroke turns.
        # Keep the hem level over the trousers even when looking straight
        # down. Never move the camera, feet, wrists or the strike ray.
        var belt:Vector3=parts.Pelvis.position
        var collar:Vector3=lead*parts.Neck.position
        var rise:Vector3=(collar-belt)/(S.SHOULDER-S.HIP)
        var depth:=lead.basis.z
        if _stance_weight>0.:
            # Tip the back hem up with the waistband as the spine leans.
            depth+=Vector3.UP*clampf(-rise.z,0.,.42)
            depth=lead.basis.z.lerp(depth.normalized(),_stance_weight)
        torso=Transform3D(Basis(lead.basis.x,rise,depth),belt)
        parts.Torso.transform=torso
    var up:=torso.basis.y
    var head:Transform3D=parts.Head.transform
    var base:Vector3=head.origin
    if _turn!=Vector2.ZERO:
        _neck.position=base+_shift-_neck.basis*base
    var pivot:Vector3=torso.origin+up*(S.SHOULDER-S.HIP)-base
    if study_gait:
        # The collar lives in head space. A downward glance should
        # rotate the face while leaving the base of the neck attached.
        var inverse:Basis=head.basis.transposed()
        pivot=inverse*pivot
        up=inverse*up
    parts.Head.set_instance_shader_parameter(&"collar_pose",Vector4(pivot.y,pivot.z,up.y,up.z))
    if not _fitted_pair:
        if not _skip_left:_fit_arm(parts.UpperArmL,parts.ForearmL,parts.HandL,Vector3.LEFT,torso.basis)
        _fit_arm(parts.UpperArmR,parts.ForearmR,parts.HandR,Vector3.RIGHT,torso.basis)
    _skip_left=false
    _fitted_pair=false
    if local_view and _view_sleeve and not using_view_arms():
        var centre:Vector3=lead*parts.Neck.position
        var half:=lead.basis.x*(S.SPAN*.5)
        _fit_seam(parts.UpperArmL,centre-half)
        _fit_seam(parts.UpperArmR,centre+half)
    if _trousers and not upper_only:
        var cloth:MeshInstance3D=parts.Pelvis
        cloth.set_instance_shader_parameter(&"left_thigh",parts.ThighL.basis.y)
        cloth.set_instance_shader_parameter(&"right_thigh",parts.ThighR.basis.y)
        var neutral:=.04 if local_view else 0.0
        var weight:=0.0 if climbing or swimming else 1.0-arm_state.x
        var low:float=crouch_pose.amount if crouch_pose and not local_view else 0.
        cloth.set_instance_shader_parameter(&"left_calf",_fit_boot(parts.BootL,parts.ShinL.basis.y,foot_y[0],neutral,weight,on_steps,low))
        # Survivor takes the rear load on the ball of the foot.
        if _stance_weight>0. and crouch_pose.choice==crouch_pose.Stance.SURVIVOR:low=_stance_weight
        cloth.set_instance_shader_parameter(&"right_calf",_fit_boot(parts.BootR,parts.ShinR.basis.y,foot_y[1],neutral,weight,on_steps,low))

# Keep the foot targets, stair probes and H01 transforms untouched. On
# the ground rock about the tread. In swing point the toe down with the
# shin, limiting the angle by available clearance above the local floor.
static func _fit_boot(boot:MeshInstance3D,shin:Vector3,floor_y:float,neutral:float,weight:float,stairs:bool,low:=0.) -> Vector4:
    var offset:=boot.position.z+neutral
    var roll:=0. if stairs else smoothstep(.055,.29,absf(offset))*(-.19 if offset>0 else .14)
    var lift:=maxf(0.0,boot.position.y-.09-floor_y)
    var swing:=-weight*minf((4.6 if stairs else 3.35)*lift,.42*smoothstep(.06,.68,shin.z))
    # The trailing knee can advance over the ball of the foot without
    # flattening the heel or swinging the toe through the ground.
    var rock:=roll*weight
    if low>0. and not stairs:
        rock-=low*.285*smoothstep(.01,.17,offset)*(1.-smoothstep(.0,.034,lift))
        swing-=low*lift*2.35
    boot.set_instance_shader_parameter(&"foot_angles",Vector2(rock,swing))
    return Vector4(shin.x,shin.y,shin.z,swing)

static func _fit_seam(sleeve:MeshInstance3D,origin:Vector3) -> void:
    sleeve.set_instance_shader_parameter(&"sleeve_root",(origin-sleeve.position).dot(sleeve.basis.y))

func _fit_arm(sleeve:MeshInstance3D,elbow:Node3D,hand:MeshInstance3D,out:Vector3,chest:Basis) -> void:
    # The elbow frame has an arbitrary roll about its length. Start from
    # the T-pose on each side so both cuff seams keep facing down.
    var socket:=Basis(Vector3.BACK*out.x,out,Vector3.UP)
    if study_gait and not local_view:socket=chest*socket
    elif using_view_arms():socket=_arm_lens*socket
    # Use the same chest-relative frame for the shoulder and the cuff.
    # Bending from the T-pose axis lets the sleeve drift when the chest turns.
    var shoulder:=sleeve.basis.transposed()*socket
    var cuff:=shoulder.get_rotation_quaternion()
    var end:=Quaternion(shoulder.y,Vector3.UP)*cuff
    var lower:=(hand.position-elbow.position).normalized()*hand.basis
    var fore:=Quaternion(Vector3.UP,lower)
    if _tailored_arms:
        # Carry the forearm's twist through the elbow into the sleeve.
        var upper:=Quaternion(lower,sleeve.basis.y*hand.basis)*fore
        hand.set_instance_shader_parameter(&"joint_end",Vector4(upper.x,upper.y,upper.z,upper.w))
    sleeve.set_instance_shader_parameter(&"joint_turn",Vector4(cuff.x,cuff.y,cuff.z,cuff.w))
    sleeve.set_instance_shader_parameter(&"joint_end",Vector4(end.x,end.y,end.z,end.w))
    hand.set_instance_shader_parameter(&"joint_turn",Vector4(fore.x,fore.y,fore.z,fore.w))

func open_left_hand()->Mesh:
    return _survivor.HandL

func open_right_hand()->Mesh:
    return _survivor.HandR

func refresh_grip()->void:
    if human and gripping:
        var mesh:=_grip_mesh()
        if parts.HandR.mesh!=mesh:parts.HandR.mesh=mesh
        _can_reuse=false

func _grip_mesh()->Mesh:
    if carry_pose:return carry_pose.grip_mesh(_survivor.GripR,grip_skin)
    if grip_skin:return grip_skin.generic(_survivor.GripR)
    return _survivor.GripR

# Item selection can happen between physics ticks. Restore the selected
# hands immediately so the old open mesh never flashes during a swap.
# A two-handed action owns both mesh slots until it releases them.
var paired_grip:=false
# Both wrists come from the shaft when this gesture owns the hands.
const Carry=preload("anatomy/hatchet.gd")
var shaft_motion:RefCounted
var arm_linkage:RefCounted
var _fitted_pair:=false
var _fixed_chest:Transform3D
var _fixed_shoulder:Vector3
var _fixed_eye:Transform3D
var _fixed_hip:Vector3
var _fixed_eyes:Vector3
var _fixed_duck:float
var _fixed_stance:float
var _fixed_pose:RefCounted
var _resting_left:=false
var _skip_left:=false

func _sync_open_hands() -> void:
    if paired_grip:return
    var active:=empty_pose!=null and local_view and not climbing and not swimming and reach>0.
    var left:Mesh=empty_pose.left if active else _survivor.HandL
    if parts.HandL.mesh!=left:parts.HandL.mesh=left
    if not gripping:
        var right:Mesh=empty_pose.right if active else _survivor.HandR
        if parts.HandR.mesh!=right:parts.HandR.mesh=right

func grip(enabled:bool) -> void:
    if enabled==gripping:return
    if not _closed_hand and not human:
        _open_hand=parts.HandR.mesh
        var g:=Geo.new()
        g.lathe([Vector4(0,.028,.021,0),Vector4(.045,.044,.024,-.004),Vector4(.09,.044,.016,-.013)],GRIP,10)
        g.box(Vector3(0,.052,-.023),Vector3(.064,.049,.008),EDGE)
        for i in 4:
            var x:float=(i-1.5)*.021
            g.box(Vector3(x,.104,.001),Vector3(.019,.046,.023),CERAMIC)
            g.box(Vector3(x,.115,.026),Vector3(.019,.023,.032),CERAMIC)
            g.box(Vector3(x,.093,.05),Vector3(.018,.04,.019),JOINT)
        g.ellipsoid(Vector3(-.031,.057,.032),Vector3(.018,.031,.017),CERAMIC)
        _closed_hand=g.as_mesh()
    gripping=enabled
    if human:
        if enabled:parts.HandR.mesh=_grip_mesh()
        if empty_pose or not enabled:_sync_open_hands()
    else:parts.HandR.mesh=_closed_hand if enabled else _open_hand
    _can_reuse=false

const TOOL_GRIP:=Vector3(.26,.97,-.19)

func part(label:String,g:RefCounted) -> void:
    var node:MeshInstance3D = g.attach(self,label,1.0,_material)
    if _material==null: _material=node.mesh.surface_get_material(0)
    parts[label] = node
    _source.append(g)
    vertex_count += g.v.size()
    triangles += int(g.idx.size()/3.0)

# The standing reference and the player use the exact same shell meshes.
# Each moving rig owns its nodes, transforms, pose, view and shadow state.
func construct_from(reference:Node3D,as_survivor:=false) -> bool:
    survivor_library=reference.survivor_library
    for label in reference.parts:
        var node:=MeshInstance3D.new()
        node.name=label
        if not as_survivor:node.mesh=reference.parts[label].mesh
        add_child(node)
        parts[label]=node
    vertex_count=reference.vertex_count
    triangles=reference.triangles
    # The yard's stationary figure never gets a player pose update. Select
    # its hand rig before the one rest solve so the palms face the thighs.
    if as_survivor and not _set_survivor_surfaces(true,reference.parts):return false
    pose(0,0,Vector3.ZERO,true,false,0.0,0.0)
    if as_survivor:fit_skin()
    return true

# Only the fixed measuring figure uses a merged draw surface. Retain the
# source shells for dimension checks and to share with the movable player.
func batch_reference() -> void:
    var geometry:=Geo.new()
    # Read the original CPU buffers before discarding them. No GPU readback.
    var cursor:=0
    for part in parts.values():
        var source:=_source[cursor]
        cursor+=1
        var at:Transform3D=part.transform
        var offset:=geometry.v.size()
        geometry.v.append_array(at*source.v)
        geometry.n.append_array(Transform3D(at.basis,Vector3.ZERO)*source.n)
        geometry.col.append_array(source.col)
        var indices:=source.idx
        for j in indices.size(): indices[j]+=offset
        geometry.idx.append_array(indices)
        part.hide()
    geometry.attach(self,"Stationary",1.0,_material)
    _source.clear()

func construct() -> void:
    var g := Geo.new()
    g.lathe([Vector4(-.122,.044,.058,-.026),Vector4(-.098,.068,.083,-.021),
        Vector4(-.042,.084,.093,-.012),Vector4(.014,.089,.098,-.004),
        Vector4(.072,.086,.091,0),Vector4(.105,.058,.068,.004),Vector4(.12,.019,.027,.003)],CERAMIC,16)
    g.lathe([Vector4(-.015,.089,.102,-.006),Vector4(.014,.091,.102,-.006)],GRIP,16)
    for side in [-1,1]:
        g.ellipsoid(Vector3(side*S.IPD*.5,0,-.103),Vector3(.012,.008,.006),MARK,8,4)
        g.ellipsoid(Vector3(side*S.IPD*.5,0,-.108),Vector3(.004,.004,.002),DARK,6,3)
        g.ellipsoid(Vector3(side*.088,-.021,.001),Vector3(.012,.028,.018),EDGE,8,4)
    g.lathe([Vector4(-.056,.014,.013,-.106),Vector4(-.047,.015,.017,-.108),Vector4(-.014,.009,.009,-.100)],CERAMIC,7)
    g.box(Vector3(0,-.077,-.105),Vector3(.046,.004,.003),GRIP)
    part("Head",g)
    g = Geo.new()
    g.lathe([Vector4(0,.063,.061,0),Vector4(.15,.06,.058,0)],JOINT)
    part("Neck",g)
    g = Geo.new()
    g.lathe([Vector4(.0,.118,.09,0),Vector4(.10,.137,.107,0),Vector4(.25,.166,.11,0),Vector4(.39,.17,.10,0)],JOINT,12)
    g.lathe([Vector4(.20,.15,.117,0),Vector4(.235,.16,.12,0),Vector4(.352,.193,.139,-.004),
        Vector4(.421,.202,.118,0),Vector4(.465,.171,.087,0),Vector4(.50,.083,.073,0)],CERAMIC,14)
    g.lathe([Vector4(.074,.135,.109,0),Vector4(.107,.141,.112,0),Vector4(.18,.15,.116,-.002)],EDGE,12)
    g.box(Vector3(0,.34,-.146),Vector3(.026,.078,.008),MARK)
    g.box(Vector3(0,.34,.142),Vector3(.034,.12,.011),MARK)
    part("Torso",g)
    g = Geo.new()
    g.lathe([Vector4(-.12,.112,.09,.006),Vector4(-.066,.165,.129,.012),Vector4(.018,.168,.13,.01),Vector4(.074,.14,.111,.008)],GRIP,12)
    g.lathe([Vector4(.003,.168,.132,.007),Vector4(.039,.167,.132,.007)],MARK,12)
    part("Pelvis",g)
    for s in [-1,1]:
        var suffix := "L" if s<0 else "R"
        g = Geo.new()
        g.ellipsoid(Vector3.ZERO,Vector3(.064,.068,.068),JOINT)
        g.lathe([Vector4(.012,.061,.060,0),Vector4(.067,.071,.074,0),Vector4(.128,.061,.066,0),Vector4(.264,.046,.048,0)],CERAMIC)
        g.lathe([Vector4(.073,.071,.074,0),Vector4(.091,.069,.073,0)],MARK)
        part("UpperArm"+suffix,g)
        g = Geo.new()
        g.ellipsoid(Vector3.ZERO,Vector3(.046,.047,.046),JOINT)
        g.lathe([Vector4(.03,.046,.044,0),Vector4(.084,.054,.052,0),Vector4(.214,.033,.036,0)],CERAMIC)
        g.lathe([Vector4(.214,.037,.039,0),Vector4(.26,.031,.034,0)],JOINT)
        g.lathe([Vector4(.221,.038,.040,0),Vector4(.233,.037,.039,0)],MARK)
        part("Forearm"+suffix,g)
        g = Geo.new()
        # The palm runs along +Y. Local X runs across the four fingers.
        g.lathe([Vector4(0,.029,.021,0),Vector4(.034,.04,.021,0),Vector4(.084,.044,.017,0),Vector4(.1,.038,.014,0)],GRIP,10)
        g.box(Vector3(0,.056,-.017),Vector3(.063,.056,.008),EDGE)
        for k in 4:
            var length:float = [.079,.085,.078,.06][k]
            var x:float = (float(k)-1.5)*.020*s
            g.lathe([Vector4(.093,.010,.013,0),Vector4(.10+length*.41,.010,.011,.003),
                Vector4(.1+length*.74,.009,.01,.011),Vector4(.10+length,.007,.008,.023)],CERAMIC,7,Vector3(x,0,0))
            g.lathe([Vector4(.10+length*.38,.0105,.0116,.003),Vector4(.10+length*.46,.0105,.0116,.004)],JOINT,7,Vector3(x,0,0))
        g.lathe([Vector4(.0,.017,.016,0),Vector4(.046,.014,.014,0),Vector4(.079,.011,.011,.01)],CERAMIC,8,
            Vector3(-s*.024,.025,.008),Basis(Vector3.BACK,s*.46))
        part("Hand"+suffix,g)
        g = Geo.new()
        g.ellipsoid(Vector3.ZERO,Vector3(.075,.079,.077),JOINT)
        g.lathe([Vector4(.044,.075,.078,0),Vector4(.117,.089,.096,0),Vector4(.224,.083,.092,0),
            Vector4(.34,.064,.071,0),Vector4(.401,.057,.061,0)],CERAMIC,12)
        part("Thigh"+suffix,g)
        g = Geo.new()
        g.ellipsoid(Vector3.ZERO,Vector3(.059,.061,.065),JOINT)
        g.lathe([Vector4(.047,.056,.06,0),Vector4(.114,.064,.078,.007),Vector4(.229,.056,.063,.009),
            Vector4(.378,.039,.043,0),Vector4(.428,.039,.04,0)],EDGE,12)
        g.lathe([Vector4(.337,.045,.049,0),Vector4(.36,.044,.048,0)],MARK)
        part("Shin"+suffix,g)
        g = Geo.new()
        g.lathe([Vector4(-.09,.059,.131,-.057),Vector4(-.058,.064,.137,-.057),Vector4(-.025,.062,.123,-.053),
            Vector4(.018,.055,.072,0),Vector4(.065,.05,.058,.002)],JOINT,12)
        g.lathe([Vector4(-.06,.065,.138,-.057),Vector4(-.044,.065,.138,-.057)],EDGE,12)
        part("Boot"+suffix,g)
    pose(0,0,Vector3.ZERO,true,false,0.0,0.0)

# Reference photograph of a freshly constructed H01. The next gameplay
# pose must solve both arms even if the body is still standing at rest.
func t_pose() -> void:
    for side:int in [-1,1]:
        var tag:="L" if side<0 else "R"
        var axis:=Vector3.RIGHT*side
        var shoulder:Vector3=anchors["Shoulder"+tag]
        var elbow:=shoulder+axis*S.ARM
        var wrist:=elbow+axis*S.FOREARM
        bone("UpperArm"+tag,shoulder,elbow)
        bone("Forearm"+tag,elbow,wrist)
        var across:=Vector3.BACK if human else Vector3.FORWARD
        parts["Hand"+tag].transform=Transform3D(frame(axis,across*side),wrist)
        anchors["Elbow"+tag]=elbow
        anchors["Wrist"+tag]=wrist
    if human:fit_skin()
    _can_reuse=false

func select_crouch(index:int) -> void:
    if not crouch_pose or crouch_pose.choice==index:return
    crouch_pose.clear()
    crouch_pose.choice=index
    _can_reuse=false
    _stance_weight=0.

func first_person(value:bool) -> void:
    if local_view==value: return
    local_view = value
    if _view_sleeve and not value:
        parts.UpperArmL.set_instance_shader_parameter(&"sleeve_root",0.)
        parts.UpperArmR.set_instance_shader_parameter(&"sleeve_root",0.)
    if human:
        if not value and empty_pose:_sync_open_hands()
        if value:_reset_neck()
        _left_eye.visible=not value
        _right_eye.visible=not value
    for key in ["Neck","Head"]:
        parts[key].cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if value else GeometryInstance3D.SHADOW_CASTING_SETTING_ON

static func hinge(a:Vector3,b:Vector3,pole:Vector3,u:float,v:float) -> Vector3:
    var line := b-a
    var d := clampf(line.length(),absf(u-v)+.0001,u+v-.0001)
    var axis := line.normalized()
    var side := pole.slide(axis).normalized()
    if side.length_squared()<.2:
        side = Vector3.RIGHT.slide(axis).normalized()
    var along := (d*d+u*u-v*v)/(2.0*d)
    return a+axis*along+side*sqrt(maxf(0,u*u-along*along))

static func frame(up:Vector3,across:=Vector3.RIGHT) -> Basis:
    var y := up.normalized()
    var x := across.slide(y).normalized()
    if x.length_squared() < .5:
        x = Vector3.BACK.slide(y).normalized()
    return Basis(x,y,x.cross(y))

func bone(key:String,a:Vector3,b:Vector3) -> void:
    parts[key].transform = Transform3D(frame(b-a),a)

# The hand passes close to the hip. It rises further on the forward
# swing, when the elbow flexes, than on the return. Use the same path
# when interpolating into the camera-relative two-hand pose.
func _swing(side:float,beat:float,amplitude:float,duck:float) -> Vector3:
    var lift:=beat*(.045*beat-.030)
    if amplitude>.2:lift+=beat*beat*.061
    # Leave room for the inward curl as the cargo flap swings past.
    var gap:=.046 if _relaxed_hands else .038
    return Vector3(side*gap,-.539+lift+.14*duck,-.082+beat*amplitude-.235*duck)

static func _arm_pole(side:float,raise_amount:float) -> Vector3:
    return Vector3(.41*side,-.35,.91).lerp(Vector3(.51*side,-1,.78),raise_amount)

static func _hanging_hand(side:float,beat:float) -> Basis:
    # Local +Z is the back of the hand. Turn the thumb forward and cup
    # toward the pocket, letting the wrist follow the forward swing.
    var fingers:=Vector3(side*.065,-1,-.14+minf(beat,0.0)*.33)
    return frame(fingers)*Basis(Vector3.UP,side*1.38)

func walk_pace() -> float:
    return lerpf(WALK_PACE,_step_pace,_step_blend) if on_steps else WALK_PACE

# The yard applies this ratio to travel. TerraForest applies it to the pose only.
func walk_scale(low:bool) -> float:
    var pace:=walk_pace()
    return minf(CROUCH_PACE,pace)/S.DUCK if low else pace/S.WALK

# Phase is distance along the flight. The supporting boot stays at one
# world point while its partner clears two risers. Traversing the same
# path backwards naturally reverses the order of lift and placement.
func place_steps(distance:float,height:float,rise:float,run:float,count:int,facing:float,resting:bool) -> void:
    var q:=distance/run
    var shift:=minf(run*.5-facing*.055,run-(.198 if facing>0 else .087))
    # At mid-stance the loaded ankle should pass under the pelvis.
    # The heel and toe need different space at the riser in each direction.
    var offset:=.5-shift/run if study_gait else (.16 if facing>0 else -.56)
    var phase_at_feet:=q+offset
    var support:=floori(phase_at_feet)
    var t:=phase_at_feet-support
    var swing:=clampf((t-.085)/.83,0.,1.)
    # Finish the nearest half of a step as the walk cycle winds down.
    if resting:swing=lerpf(roundf(swing),swing,stride)
    var along:=smoothstep(.18,.92,swing)
    var last:=count*rise
    # Keep both targets until the trailing boot crosses the landing.
    # Blending a walking lift in earlier raises the loaded sole.
    _step_blend=smoothstep(-2.2,-1.3,q)*(1.-smoothstep(count+.85,count+1.9,q))
    var progress:=smoothstep(.08,.75,t)
    if study_gait:
        # At mid-stance the pelvis moves towards the supporting foot.
        # At contact the opposite arm leads. Reverse for a downhill gait.
        var side:=1. if support&1 else -1.
        _step_facing=facing
        _step_pace=run*(1.92 if facing>0 else 2.08)
        _step_balance=side*sin(PI*t)
        _step_beat=side*facing*cos(PI*t)
        # Ease through each transfer without the vertical stop at both
        # ends of a smoothstep. Use the same cycle for the hip and chest.
        var wave:=sin(TAU*t)
        progress=t-.068*wave
        _step_transfer=facing*wave
    var surface:=clampf((support+progress)*rise,0.,last)
    _step_drop=height-surface+.044
    for i in 2:
        var planted:bool=(support&1)==i
        var station:=float(support)
        var y:=clampf((support+1)*rise,0.,last)
        var lift:=0.
        if not planted:
            station+=2.*along-1.
            var before:=clampf(support*rise,0.,last)
            var after:=clampf((support+2)*rise,0.,last)
            y=lerpf(before,y,smoothstep(0.,.22,swing))
            y=lerpf(y,after,smoothstep(.32,.54,swing))
            lift=.046*sin(PI*swing)
        foot_y[i]=y-height
        _step_feet[i]=Vector3(-.111 if i==0 else .111,.09+y+lift-height,
            facing*(distance-station*run-shift))

func pose(dt:float,duck:float,travel:Vector3,grounded:bool,raised:bool,pitch:float,wall:float,optical_eye:=Vector3.ZERO) -> void:
    if human and not local_view:advance_eyes(dt,Vector2(0,clampf(pitch,-.30,.23)))
    if optical_eye==Vector3.ZERO: optical_eye=Vector3.UP*lerpf(S.EYE,S.LOW_EYE,duck)
    elif local_view and optical_eye.y<S.EYE-.0001:
        # A manually lowered lens would look through the chest at steep
        # downward angles. Bend the visible knees to keep the hands clear.
        duck=maxf(duck,clampf((S.EYE-optical_eye.y)/(S.EYE-S.LOW_EYE),0.0,1.0))
    var special:=climbing or swimming
    var study_travel:=special and traversal!=null and human and study_gait
    if special and not study_travel:
        stroke=fmod(stroke+dt*(6.0 if swimming else 5.0)*minf(travel.length(),1.7),TAU)
    else: stroke=0.0
    var speed := travel.length()
    var running := speed>RUN_THRESHOLD
    var gate := clampf(speed/.7,0,1) if grounded else 0.0
    stride = move_toward(stride,gate,dt*6.5)
    reach = move_toward(reach,(1.0-wall) if raised else 0.0,dt*5.5)
    var walking:=study_gait and human and plant_boots and not running and not special
    var frequency:=(1.55 if running else 1.14)*gate
    if walking and grounded:frequency=speed/STRIDE_LENGTH
    phase = fmod(phase+dt*TAU*frequency,TAU)
    if stride<=.001:
        phase = 0.0
    var low:=false
    var trial:bool=fit_view_vest and local_view and crouch_pose and crouch_pose.choice!=0
    if crouch_pose and (duck>0. or crouch_pose.amount>0.):
        if walking and not local_view and grounded:
            if crouch_pose.amount==0.:_can_reuse=false
            duck=crouch_pose.blend(dt,duck,reach)
            low=duck>0.
        elif crouch_pose.amount>0.:
            crouch_pose.clear()
    # Reuse a fully settled pose only. The ground queries and controls
    # run first so moving platforms, crouch, hands and look changes propagate.
    var still:=not special and not _special_pose and speed==0.0 and stride==0.0
    _special_pose=special
    pose_reused=still and _can_reuse and grounded==_old_ground and local_view==_old_local and duck==_old_duck and pitch==_old_pitch and reach==_old_reach and (not local_view or reach==0.0 or optical_eye==_old_eye) and foot_y[0]==_old_left and foot_y[1]==_old_right
    if on_steps or (low and crouch_pose._swing>=0):pose_reused=false
    if pose_reused: return
    # Fade into the existing walking and stair plants as the player moves.
    # Only the visual chain changes. Never offset the lens or strike origin.
    _stance_weight=smoothstep(0.,1.,duck)*(1.-stride)*(1.-_step_blend if on_steps else 1.) if trial and walking and grounded else 0.
    # Third person restores the regular hand once on the view cut. Avoid
    # replacing an active fist or supporting palm on every walking tick.
    if local_view and empty_pose and human:_sync_open_hands()
    _can_reuse=still
    if study_travel:
        traversal.solve(self,dt,travel)
        return
    if still:
        _old_local=local_view
        _old_ground=grounded
        _old_pitch=pitch
        _old_duck=duck
        _old_reach=reach
        _old_eye=optical_eye
        _old_left=foot_y[0]
        _old_right=foot_y[1]
    if low:
        crouch_pose.solve(self,dt,travel,pitch)
        return
    var step := sin(stroke) if special else sin(phase)*stride
    var load_drop := absf(step)*(.079 if running else .048)
    var stairs:=_step_blend if walking and on_steps else 0.
    var balance:=0.
    var amplitude:=.29 if running else .183
    if walking:
        step=lerpf(step,_step_beat*stride,stairs)
        balance=lerpf(-cos(phase),_step_balance,stairs)*stride*(1.-duck)
        load_drop=(.013+.060*step*step)*stride
        amplitude=lerpf(.164,.126,stairs)
    arm_state=Vector4(duck,step,amplitude,reach)
    # First-person shell setback keeps the sternum below the view of the feet.
    # Neither the eye camera nor the collision hull follows these mesh offsets.
    var fp := .125 if local_view else 0.0
    var hip := Vector3(0,S.HIP-duck*.62-load_drop,fp*.60+.205*duck)
    if walking:
        # Fold at the hip as well as the knee. At full crouch the hip
        # stays just above the knee and the thigh has room over the calf.
        hip.y+=.155*duck
        hip.z+=.027*duck-stairs*(.012+.019*_step_transfer)*(1.-duck)
        hip.x=balance*lerpf(.023,.033,stairs)
    if _stance_weight>0.:
        hip=hip.lerp(crouch_pose.HIPS[crouch_pose.choice],_stance_weight)
    if on_steps:
        # Settle the pelvis before solving either leg. Truncating an
        # unreachable ankle target would leave the sole above the step.
        var level:=hip.y+load_drop-_step_drop
        for i in 2:
            var foot:Vector3=_step_feet[i]
            var dz:=foot.z-hip.z
            var dx:=foot.x-hip.x-(.098 if i else -.098)
            level=minf(level,foot.y+sqrt(maxf(0.,.8998*.8998-dz*dz-dx*dx)))
        var adjusted:=lerpf(hip.y,level,_step_blend)
        load_drop+=hip.y-adjusted
        hip.y=adjusted
    var shoulder := Vector3(0,S.SHOULDER-duck*.68-load_drop,fp*1.69-.055*duck)
    var head_drop:=load_drop*(1.0-reach) if local_view else load_drop
    var eyes := Vector3(0,S.EYE-duck*.68-head_drop,fp-.10*duck)
    var chest:=Basis.IDENTITY
    var moving_body:=walking and not local_view and (stride>0. or duck>0.)
    var head_rotation:=Basis.IDENTITY
    if _stance_weight>0.:
        shoulder=shoulder.lerp(crouch_pose.COLLARS[crouch_pose.choice],_stance_weight)
        head_rotation=Basis(Vector3.RIGHT,clampf(.55*pitch,-.80,.36)*_stance_weight)
        eyes.z+=.08*_stance_weight
    if moving_body:
        var weight:=stride*(1.-duck)
        var uphill:=stairs if _step_facing>0. else 0.
        var downhill:=stairs-uphill
        # Flex around the hips and counter-rotate the shoulders. Keep
        # shoulder span and spinal length constant through the turn.
        var lean:=(.081+.209*uphill+.078*downhill+.021*step*step+.030*stairs*_step_transfer)*weight+.924*duck
        var twist:=-.106*(step+.12*balance)*(1.-duck)
        chest=Basis(Vector3.BACK,.025*balance)*Basis(Vector3.RIGHT,-lean)*Basis(Vector3.UP,twist)
        shoulder=hip+chest.y*(S.SHOULDER-S.HIP)
        var nod:=(.04+.045*uphill+.15*downhill+.016*step*step)*weight+.38*duck
        head_rotation=Basis(Vector3.RIGHT,-nod)
        eyes=shoulder+head_rotation*Vector3(0,S.EYE-S.SHOULDER,-.018*weight-.030*duck)
    anchors = {"Hip":hip, "Eyes":eyes, "Crown":eyes+Vector3.UP*.12}
    parts.Pelvis.position = hip
    # Keep the fitted arm on the same solve at zero reach (hands down
    # or pressed against a wall). The generic tool frame is mirrored.
    var holding:=local_view and (reach>0.0 or (gripping and carry_pose!=null))
    if holding:
        solve_hands(arm_state,Transform3D(Basis(Vector3.RIGHT,pitch),optical_eye),hip,eyes,true)
    else:
        if moving_body:parts.Torso.transform=Transform3D(chest,hip)
        else:bone("Torso",hip,shoulder)
        bone("Neck",shoulder,eyes)
    if study_gait:parts.Head.transform=Transform3D(head_rotation,eyes)
    else:parts.Head.position=eyes
    var lateral := travel.x/maxf(speed,.1)
    var forward := -travel.z/maxf(speed,.1)
    var natural:=human and _tailored_arms and not special and not gripping and reach<1.0
    for side in [-1,1]:
        var tag := "L" if side<0 else "R"
        var beat:float = step*side
        var root := hip+Vector3(.098*side,0,0)
        var lift:float = maxf(0,cos(phase)*side)*stride*(.185 if running else .125)
        var foot := Vector3(side*.111+lateral*beat*.194,.09+lift+foot_y[0 if side<0 else 1],
            -beat*forward*(.365 if running else .291)+.032*side*duck-fp*.32)
        if walking:
            var along:float=.25*STRIDE_LENGTH*beat*(.64+.36*beat*beat)
            foot.x+=side*.036*duck
            foot.z=-along*forward-fp*.32
            foot.y-=lift*.34
        var knee_spread:=.125+.04*duck if walking else .125
        if trial:
            var plant:Vector4=(crouch_pose.LEFT if side<0 else crouch_pose.RIGHT)[crouch_pose.choice]
            foot.x=lerpf(foot.x,side*plant.x,_stance_weight)
            foot.z=lerpf(foot.z,plant.y,_stance_weight)
            knee_spread=lerpf(knee_spread,plant.z,_stance_weight)
            parts["Boot"+tag].basis=Basis(Vector3.UP,-side*plant.w*_stance_weight)
        if not grounded:
            foot += Vector3(0,.095+side*.046,side*.12)
        if climbing: foot=Vector3(side*.12,.21-beat*.15,-.18)
        if swimming: foot=Vector3(side*.12,.24+beat*.09,.36)
        if on_steps:foot=foot.lerp(_step_feet[0 if side<0 else 1],_step_blend)
        foot = root+(foot-root).limit_length(.89995)
        var knee := hinge(root,foot,Vector3(side*knee_spread,0,-1),.45,.45)
        bone("Thigh"+tag,root,knee)
        bone("Shin"+tag,knee,foot)
        parts["Boot"+tag].position = foot
        anchors["Sole"+tag] = foot-Vector3.UP*.09
        if holding: continue
        var top:Vector3=shoulder+chest.x*(side*S.SPAN*.5)
        if crouch_pose and human and not local_view and not special and (gripping or reach>0.):
            crouch_pose.standing_arm(self,side,top,beat,pitch)
            continue
        var relaxed := top+(_swing(side,beat,arm_state.z,duck) if natural else
            Vector3(side*.085,-.522+.068*absf(beat)+.14*duck,-.079+beat*arm_state.z-.235*duck))
        if moving_body and natural:
            relaxed+=Vector3(.013*side,.038,-.023)*stairs*stride
        var goal := eyes+Basis(Vector3.RIGHT,clampf(pitch,-.64,.52))*Vector3(.18*side,-.226,-.393)
        if climbing: goal=eyes+Vector3(.18*side,-.03+.16*beat,-.43)
        if swimming: goal=eyes+Vector3(.24*side,-.19+.075*beat,-.38-.065*beat)
        var wrist := top+(relaxed.lerp(goal,reach)-top).limit_length(S.ARM+S.FOREARM-.001)
        var pole := _arm_pole(side,reach) if natural else Vector3(.51*side,-1,.78)
        var elbow := hinge(top,wrist,pole,S.ARM,S.FOREARM)
        bone("UpperArm"+tag,top,elbow)
        bone("Forearm"+tag,elbow,wrist)
        var palm:Basis
        if natural and _relaxed_hands:
            palm=_hanging_hand(side,beat)
            if reach>0.0:
                var raised_axis:=Basis(Vector3.RIGHT,clampf(pitch,-.64,.52))*Vector3(-.25*side,.60,-.79)
                palm=palm.slerp(frame(raised_axis)*Basis(Vector3.UP,-side*.37),reach)
        elif side>0 and gripping and carry_pose:
            # Third person keeps the world-space elbow. Put the knuckles
            # on its continuation, with the back of the right hand out.
            var fore:=wrist-elbow
            palm=frame(fore,fore.cross(Vector3.RIGHT))
        elif side>0 and gripping:
            palm=frame(Vector3(.17,.18,-1),TOOL_GRIP)
        else:
            var fingers := Vector3(side*.02,-1,-.14).lerp(Basis(Vector3.RIGHT,clampf(pitch,-.64,.52))*Vector3(-.25*side,.60,-.79),reach)
            if natural:fingers.z+=minf(beat,0.0)*.33*(1.0-reach)
            palm=frame(fingers)*Basis(Vector3.UP,-side*lerpf(1.13,.37,reach))
        parts["Hand"+tag].transform = Transform3D(palm,wrist)
        anchors["Shoulder"+tag] = top
        anchors["Elbow"+tag] = elbow
        anchors["Wrist"+tag] = wrist

# Place the shoulder pair on a short arc around the hips to keep the
# optical targets reachable all the way up. Looking down, keep shoulders
# behind the hands so the elbows can fold without crossing the torso.
static func _shoulders(hip:Vector3,rest:Vector3,goal:Vector3) -> Vector3:
    var spine:=rest.distance_to(hip)
    if goal.z+.175>rest.z:
        var back:=minf(goal.z+.175-hip.z,spine*.80)
        rest=hip+Vector3(0,sqrt(spine*spine-back*back),back)
    const REACH:=S.ARM+S.FOREARM-.009
    if rest.distance_squared_to(goal)<=REACH*REACH: return rest
    var delta:=goal-hip
    var distance:=delta.length()
    var axis:=delta/distance
    # Straightening the back can use the torso shell's overlap with the
    # pelvis. Never lengthen an arm or move its wrist off the optical aim.
    spine=maxf(spine,distance-REACH+.012)
    var along:=(spine*spine+distance*distance-REACH*REACH)/(2.0*distance)
    var radius:=sqrt(maxf(0.0,spine*spine-along*along))
    return hip+axis*along+Vector3(0,-axis.z,axis.y)*radius

static func level_shoulder(duck:float) -> Vector3:
    return Vector3(0,S.SHOULDER-.68*duck,.125*1.69-.055*duck)

func using_view_arms() -> bool:
    return stable_view_arms and local_view and human and not climbing and not swimming and _view_sleeve

func arm_reference(eye:Transform3D) -> Vector3:
    return VIEW_SHOULDER if using_view_arms() else level_shoulder(arm_state.x)-eye.origin

# Aim the upper arm from the chest to the optical elbow. Only the
# sleeve fabric absorbs the difference in reach.
static func sleeve_anchor(socket:Vector3,elbow:Vector3) -> Vector3:
    return elbow+(socket-elbow).normalized()*S.ARM

# In optical space a rigid tool owns both wrists. There is no separate
# relaxed pose to evaluate and discard on either side. Keep the physics
# packet, hand lowering, other gestures and third-person solves unchanged.
func _shaft_arms(eye:Transform3D,stroke:RefCounted,beat:float,shoulder:Vector3)->void:
    const HALF:=Vector3(S.SPAN*.5,0.,0.)
    const LEFT:=VIEW_SHOULDER-HALF
    _arm_lens=eye.basis
    var grip:Transform3D=stroke.wrist(Transform3D.IDENTITY,beat,shoulder,HALF)
    var twist:Transform3D=stroke.twist
    var right:=VIEW_SHOULDER+twist*(shoulder+HALF)-shoulder
    parts.Torso.transform=twist*_fixed_chest
    var butt:RefCounted=stroke.support
    if arm_linkage and _tailored_arms and butt.rolling and not butt.diagonal and arm_linkage.has_method(&"slide"):
        arm_linkage.slide(eye,right,LEFT,grip,butt.offset,grip.basis*butt.along,stroke.LEFT_SOCKET,
            Vector4(S.ARM,S.FOREARM,butt.spread,butt.roll),parts)
        _fitted_pair=true
        return
    grip=butt.fit_pair(grip,right,LEFT,S.ARM+S.FOREARM-.003)
    if arm_linkage and _tailored_arms:
        arm_linkage.fit(eye,right,grip,butt.right,Vector3(S.ARM,S.FOREARM,1.),parts.UpperArmR,parts.ForearmR,parts.HandR)
        arm_linkage.fit(eye,LEFT,grip*butt.offset,butt.pole,Vector3(S.ARM,S.FOREARM,-1.),parts.UpperArmL,parts.ForearmL,parts.HandL)
        _fitted_pair=true
        return
    _shaft_arm(eye,right,grip,butt.right,parts.UpperArmR,parts.ForearmR,parts.HandR)
    _shaft_arm(eye,LEFT,grip*butt.offset,butt.pole,parts.UpperArmL,parts.ForearmL,parts.HandL)

static func _shaft_arm(eye:Transform3D,top:Vector3,hand:Transform3D,pole:Vector3,
        upper:Node3D,fore:Node3D,palm:Node3D)->void:
    hand.origin=top+(hand.origin-top).limit_length(S.ARM+S.FOREARM-.001)
    var bend:=hinge(top,hand.origin,pole,S.ARM,S.FOREARM)
    upper.transform=eye*Transform3D(frame(bend-top),top)
    fore.transform=eye*Transform3D(frame(hand.origin-bend),bend)
    palm.transform=eye*hand

# Solve once for the physics packet and again at the existing render time
# from the interpolated controls and latest look. The second solve updates
# only the visible upper body. It cannot change physics samples or anchors.
func solve_hands(state:Vector4,eye:Transform3D,hip:Vector3,eyes:Vector3,record:=false,gesture:RefCounted=null,wrist_targets_only:=false) -> void:
    var duck:=state.x
    var amount:=state.w
    var profile:RefCounted=carry_pose if gripping else empty_pose
    if not human or swimming or climbing:profile=null
    if gesture and amount<.999:gesture=null
    if gesture and not profile:profile=gesture.rest
    # Keep gait in the actual pelvis and legs. The virtual upright hip
    # supplies a stable shoulder arc while the raised arms are in view.
    var rest:=level_shoulder(duck)
    var centre:=eye*WRIST_CENTRE
    var shoulder:Vector3
    var optical_arms:=using_view_arms()
    var striking:=wrist_targets_only and amount==1. and optical_arms and profile!=null and not gripping
    var shaft:=gesture!=null and gesture==shaft_motion and amount==1. and optical_arms
    var single:bool=not record and optical_arms and gripping and amount==1. and state.y==0. and not shaft \
            and profile is Carry and (not gesture or not gesture.support)
    var fixed:=profile if single or striking else (gesture if shaft else null)
    _skip_left=false
    if fixed and _fixed_pose==fixed and _fixed_eye==eye and _fixed_duck==duck and _fixed_hip==hip \
            and _fixed_eyes==eyes and _fixed_stance==_stance_weight and _stance_weight==0.:
        shoulder=_fixed_shoulder
        _skip_left=single and _resting_left
    else:
        var upright:=Vector3(0,S.HIP-.62*duck,hip.z)
        shoulder=(rest+hip-upright).lerp(_shoulders(upright,rest,centre),amount)
        if _stance_weight>0.:
            shoulder=shoulder.lerp(crouch_pose.COLLARS[crouch_pose.choice],_stance_weight)
        var base:=shoulder+(hip-shoulder).limit_length(.489)
        _fixed_pose=null
        if fixed:
            _fixed_pose=fixed
            _fixed_shoulder=shoulder
            _fixed_eye=eye
            _fixed_hip=hip
            _fixed_eyes=eyes
            _fixed_duck=duck
            _fixed_stance=_stance_weight
            _fixed_chest=Transform3D(frame(shoulder-base),base)
        else:bone("Torso",base,shoulder)
        bone("Neck",shoulder,eyes)
    _resting_left=single
    if single or striking:parts.Torso.transform=_fixed_chest
    if striking:
        # The unarmed gesture reads the two relaxed wrist targets, then
        # solves its own elbows. Never draw the intermediate arm chains.
        _arm_lens=eye.basis
        const HALF:=Vector3(S.SPAN*.5,0.,0.)
        var r:Transform3D=profile.wrist(1.,state.y)
        var l:Transform3D=profile.wrist(-1.,-state.y)
        r.origin=VIEW_SHOULDER+HALF+(r.origin-(VIEW_SHOULDER+HALF)).limit_length(S.ARM+S.FOREARM-.001)
        l.origin=VIEW_SHOULDER-HALF+(l.origin-(VIEW_SHOULDER-HALF)).limit_length(S.ARM+S.FOREARM-.001)
        parts.HandR.transform=eye*r
        parts.HandL.transform=eye*l
        return
    if shaft:
        _shaft_arms(eye,gesture,state.y,shoulder)
        return
    # A raised first-person pose is authored looking level. Rotate its
    # entire reach frame with the lens, including the elbow guide. A
    # body-space shoulder here would push the grip sideways on pitch.
    var view_arm:=_view_sleeve and human and not climbing and not swimming and (profile!=null or gripping)
    # Keep one standing, level reference for every item and for empty hands.
    # Solve both wrists, grip limits, elbow planes and sleeves there before
    # applying the actual lens transform once. Never move the torso or ray.
    var lens:=eye
    if optical_arms:
        _arm_lens=lens.basis
        eye=Transform3D.IDENTITY
        rest=VIEW_SHOULDER
        centre=WRIST_CENTRE
        duck=0.
    var arm_base:=shoulder
    if optical_arms:arm_base=rest
    elif view_arm:arm_base=shoulder.lerp(eye*(rest-eye.origin),amount)
    var primary:Transform3D
    const SIDES:=[-1,1]
    const PRIMARY_FIRST:=[1,-1]
    var supported:bool=gesture!=null and gesture.support!=null
    for side:int in (PRIMARY_FIRST if supported else SIDES):
        var right:=side>0
        # The free hand in a standing one-handed carry depends only on
        # the beat and lens. A view change invalidates both cached poses.
        if not right and _skip_left:continue
        var beat:float=state.y*side
        var offset:=Vector3(side*S.SPAN*.5,0,0)
        var top:=arm_base+offset
        var seam:=shoulder+offset
        # A reach with a firearm borrows the resting wrist. The gesture
        # supplies its own grip below, and rest poses have no palm_up flag.
        var fitted:bool=gripping and right and gesture==null and profile!=null and not profile.palm_up
        var natural:=amount<1.0 and human and _tailored_arms and not climbing and not swimming and not gripping
        var path:Vector3
        var raised:Basis
        if profile:
            var optical:Transform3D=profile.wrist(side,beat)
            if gesture and right:
                # Insert the stroke before the ordinary elbow and wrist
                # solve so the fitted hand has only one chain per draw.
                optical=gesture.wrist(optical,beat,shoulder,offset)
                seam=gesture.twist*seam
                top=eye*(rest-eye.origin+seam-shoulder)
                if supported and gesture.support.has_method("fit_pair"):
                    var inverse:=eye.affine_inverse()
                    optical=gesture.support.fit_pair(optical,inverse*top,inverse*(arm_base-offset),S.ARM+S.FOREARM-.003)
                parts.Torso.transform=gesture.twist*parts.Torso.transform
                fitted=gesture.grip
            elif supported:
                optical=gesture.support.off_hand(optical,primary if optical_arms else eye.affine_inverse()*parts.HandR.transform)
            path=eye*optical.origin
            raised=optical.basis
        else:
            path=centre+Vector3(WRIST_SIDE*side,0,0)
            if climbing:path+=Vector3(0,.19+.16*beat,-.08)
            if swimming:path+=Vector3(side*.06,.025+.075*beat,-.07-.065*beat)
            if right and gripping:raised=frame(Vector3(.17,.18,-1),TOOL_GRIP)
            elif swimming:raised=frame(Vector3(0,-.18,-1))
            else:raised=frame(Vector3(-.25*side,.60,-.79))*Basis(Vector3.UP,-side*.37)
        var palm:Basis
        if amount<1.0:
            # Guide the wrist out around the elbow when blending from a
            # backswing into a downward look. Both endpoints stay exact.
            var relaxed:=top+(_swing(side,beat,state.z,duck) if natural else
                Vector3(side*.085,-.522+.068*absf(beat)+.14*duck,-.079+beat*state.z-.235*duck))
            path=relaxed.lerp(path,amount)
            path.z-=maxf(0.0,path.z-top.z+.22)*4.0*amount*(1.0-amount)
            # Blend look separately so raising across the zenith never
            # changes the side of the quaternion arc between two frames.
            var down:Basis
            if fitted:
                down=frame(Vector3(.02,-1,-.14),Vector3.BACK)
            elif natural and _relaxed_hands:
                down=_hanging_hand(side,beat)
            else:
                down=frame(Vector3(side*.02,-1,-.14))*Basis(Vector3.UP,-side*1.13)
            palm=Basis.IDENTITY.slerp(eye.basis,amount)*down.slerp(raised,amount)
        else:
            palm=eye.basis*raised
        var wrist:Vector3
        var elbow:Vector3
        if fitted:
            # Limit wrist flexion within the carry frame.
            var straight:=palm.y*S.FOREARM
            elbow=top+(path-straight-top).normalized()*S.ARM
            var correction:=(path-elbow-straight).limit_length(.048)
            wrist=elbow+(straight+correction).normalized()*S.FOREARM
        else:
            wrist=top+(path-top).limit_length(S.ARM+S.FOREARM-.001)
            var pole:=_arm_pole(side,amount) if natural else Vector3(.51*side,-1,.78)
            if gesture and right:pole=eye.basis*gesture.rest.elbow(side)
            elif supported:pole=eye.basis*gesture.support.pole
            elif view_arm:pole=pole.lerp(eye.basis*(profile.elbow(side) if profile else pole),amount)
            elif profile:pole=pole.lerp(profile.elbow(side),amount)
            elbow=hinge(top,wrist,pole,S.ARM,S.FOREARM)
        if optical_arms:
            var hand_pose:=Transform3D(palm,wrist)
            if right:primary=hand_pose
            parts["UpperArmR" if right else "UpperArmL"].transform=lens*Transform3D(frame(elbow-top),top)
            parts["ForearmR" if right else "ForearmL"].transform=lens*Transform3D(frame(wrist-elbow),elbow)
            parts["HandR" if right else "HandL"].transform=lens*hand_pose
            if record:
                anchors["ShoulderR" if right else "ShoulderL"]=lens*top
                anchors["ElbowR" if right else "ElbowL"]=lens*elbow
                anchors["WristR" if right else "WristL"]=lens*wrist
            continue
        if view_arm:
            if _stance_weight>0. and supported:
                # The optical pole rotates behind the neck at steep pitch.
                # Brace from the actual shoulder without moving either grip.
                var brace:=_stance_weight*smoothstep(.52,.96,-eye.basis.y.z)
                if brace>0.:
                    if not right:seam=gesture.twist*seam
                    var guide:=Vector3(.88*side,-.35,.86)+.24*(elbow-wrist).normalized()
                    var braced:=hinge(seam,wrist,guide,S.ARM,S.FOREARM)
                    elbow=wrist+(elbow-wrist).slerp((braced-wrist).normalized()*S.FOREARM,brace)
            top=sleeve_anchor(seam,elbow)
        bone("UpperArmR" if right else "UpperArmL",top,elbow)
        bone("ForearmR" if right else "ForearmL",elbow,wrist)
        parts["HandR" if right else "HandL"].transform=Transform3D(palm,wrist)
        if record:
            anchors["ShoulderR" if right else "ShoulderL"]=top
            anchors["ElbowR" if right else "ElbowL"]=elbow
            anchors["WristR" if right else "WristL"]=wrist
