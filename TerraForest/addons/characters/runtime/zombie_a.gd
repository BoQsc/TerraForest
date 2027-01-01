# SPDX-License-Identifier: 0BSD
# Zombie A uses the world's resident lifecycle, navigation, damage and
# ragdoll services. Its geometry, skin, actions and reactions are Humanoid57.
extends "zombie.gd"

const REVISION:="infected_a"
const CIVILIAN:MeshLibrary=preload("assets/ZombieA.res")
const Rig=preload("zombie_a_rig.gd")
const Profile=Rig.Profile
const Driver=Rig.Driver
const Gait=Driver.Gait
const Pressure=Driver.Pressure
const Injury=Driver.Injury
const Impact=Driver.Impact
const ATTACKS=Rig.ATTACKS
static var _skin:Skin
var gait:Gait
var reaction:Impact
var injury:Injury
var pressure:Pressure
# The resident owns the motion request. The shared physics loop still
# integrates it once and resolves contact from the animated surface.
var movement_seed:=417
var _left_next:=false
var _step_heading:=Vector3.ZERO
var _automatic:=false
var _strike_pose_applied:=false
var _missed:=false
var seen_goal:=Vector3.INF
var strike_pause:=0.
var lateral:=Vector3.ZERO
var walking_at:=Vector3.ZERO
var turn_side:=0.
var route_retry:=0.
var probe_time:=0.
var probe_dir:=Vector3.ZERO
var approach_ray:PhysicsRayQueryParameters3D
var travelled:=0.
var age:=0.
var held:bool:
	get:return pressure!=null and pressure.caught
var last_light:=-10.
var last_stagger:=-10.
var _stumble_steps:=0
var _stumble_dir:=Vector3.ZERO
var _stumble_time:=0.
var _stumble_origin:=Vector3.ZERO
var _stumble_first:=0
var _stumble_feet:Array[Transform3D]=[]
var _stumble_base:Dictionary={}
var _stumble_home:Array[Transform3D]=[]
const FLOOR_MARK:=.89
const RISE_START:=1.38
const RISE_END:=2.68
var _down_time:=-1.
var _rise_retry:=0.
var _posture_guard:RefCounted
var _standing_shape:CapsuleShape3D
var _standing_pose:Transform3D
var _landing:Landing
var _low_shape:CapsuleShape3D
var _fall:ActiveFall
var _handoff:Array[Transform3D]=[]
var _resume:=0.

func _init(saved_pose_admission:=false,saved_missing_mask:=0)->void:
	super(saved_pose_admission,saved_missing_mask)
	revision_id=REVISION
	model_path=CIVILIAN.resource_path

static func new_model()->Node3D:
	var actor:=Profile.new()
	actor.build_profile()
	if not Rig.aliases(actor):
		actor.free()
		return null
	var root:=Node3D.new()
	root.name="Model"
	root.add_child(actor)
	actor.name="Rig"
	actor.rotation.y=PI
	if _skin==null:_skin=actor.create_skin_from_rest_transforms()
	for part:String in PARTS:
		var mesh:=MeshInstance3D.new()
		mesh.name="Z_"+PARTS[part].mesh
		mesh.mesh=CIVILIAN.get_item_mesh(CIVILIAN.find_item_by_name(part))
		mesh.skin=_skin
		mesh.skeleton=NodePath("..")
		actor.add_child(mesh)
	var player:=AnimationPlayer.new()
	player.name="AnimationPlayer"
	player.add_animation_library("",CIVILIAN.get_meta("motion"))
	player.add_animation_library("sleepers",CIVILIAN.get_meta("sleepers"))
	root.add_child(player)
	return root

func _configuration_scene()->bool:
	model=new_model()
	geometry_source=null
	return model!=null

func _configuration_bake(_deadline:int)->bool:
	# The CPU packet is only needed if this part detaches.
	return true

func _load_behavior_contract()->void:
	behavior_contract=CIVILIAN.get_meta("contract").duplicate()
	# The portrait faces -Z in bind space. Do not query the R4 (+Z) lip box.
	behavior_contract.contact_regions={"mouth":{"bind_min_godot_m":[-.035,1.56,-.155],"bind_max_godot_m":[.035,1.627,-.063]}}
	animation_player.callback_mode_process=AnimationMixer.ANIMATION_CALLBACK_MODE_PROCESS_MANUAL
	actions_enabled=true
	attack_specs=ATTACKS
	attack_damage=1.
	var drivers:=Driver.new(skeleton,movement_seed,false)
	_left_next=(movement_seed&1)==0
	gait=drivers.gait
	pressure=drivers.pressure
	reaction=drivers.impact
	injury=drivers.injury

func _face_direction(offset:Vector3,delta:float,factor:float=1.)->void:
	if _crawling or not seen_goal.is_finite() or not _active_action.is_empty():
		super._face_direction(offset,delta,factor)
		return
	if offset.length_squared()<.0004:return
	var aim:=offset.normalized()
	# Keep the torso biased into the chase during a short passing step.
	if not walking_at.is_zero_approx():aim=aim.lerp(walking_at,.42)
	var error:=angle_difference(rotation.y,atan2(aim.x,aim.z))
	if absf(error)<.026:return
	# Do not reverse a half-turn every time the target crosses dead astern.
	if absf(error)>2.81 and turn_side!=0.:error=absf(error)*turn_side
	turn_side=signf(error)
	rotation.y+=clampf(error*8.5,-3.65,3.65)*minf(.05,delta)*factor

# An eye ray can see over a fence. Keep the route when either side of
# the approach is blocked, even if the next individual step is safe.
func _open_approach(heading:Vector3)->bool:
	var side:=Vector3(-heading.z,0.,heading.x)*.26
	var knee:=Vector3.UP*.43
	var space:=get_world_3d().direct_space_state
	if approach_ray==null:return false
	var probe:=approach_ray
	for shift:Vector3 in [Vector3.ZERO,side,-side]:
		probe.from=global_position+knee+shift
		probe.to=seen_goal+knee+shift
		if not space.intersect_ray(probe).is_empty():return false
	return true

func _steer_chase(delta:float)->void:
	if not seen_goal.is_finite() or not navigation_target.is_finite() or _crawling:
		lateral=Vector3.ZERO
		probe_time=0.
		return
	var toward:Vector3=(seen_goal-global_position).slide(Vector3.UP)
	var route:Vector3=(navigation_target-global_position).slide(Vector3.UP)
	var heading:=toward.normalized()
	route_retry=maxf(0.,route_retry-delta)
	probe_time=maxf(0.,probe_time-delta)
	# A valid route to a visible opponent may still begin with a step back.
	# Where the next straight segment is clear, keep walking at the sighting.
	# Every actual motion is validated independently by the original mover.
	if route_retry<=0. and toward.length_squared()>.01 and route.length_squared()>.0004:
		if heading.dot(route.normalized())<.999:
			var id:=get_instance_id()
			if navigation_attack_clear or navigator.state(id)=="following":
				if probe_time<=0. or probe_dir.dot(heading)<.96:
					if not _open_approach(heading) or not navigator.guard_motion(id,heading,minf(.48,toward.length())):route_retry=.34
					probe_dir=heading
					probe_time=.14
				if route_retry<=0.:
					navigation_target=seen_goal
					route=toward
	if route.length_squared()>.0004:
		# Retain a passing lane, but peers cannot reverse a visible chase.
		var forward:=route.normalized()
		var limit:=lerpf(.68,.28,smoothstep(1.65,3.,toward.length()))
		if forward.dot(heading)>.985 and route_retry<=0.:
			walking_at=heading
			if navigation_attack_clear and toward.length_squared()<1.1025:limit=0.
		if crowd_steering==Vector3.ZERO and lateral==Vector3.ZERO:return
		var side:=crowd_steering.slide(forward).limit_length(limit)
		lateral=lateral.lerp(side,minf(1.,delta*9.)).slide(forward).limit_length(limit)
		crowd_steering=lateral+forward*clampf(crowd_steering.dot(forward),-.16,.18)

func _tick_navigation(delta:float,goal:Vector3,stop_distance:float)->void:
	var speed:=walk_speed
	var boost:=chase_speed_multiplier
	var fast:=awareness_state in ["chase","investigate","search","reposition"]
	if not _crawling:
		var pursuing:=awareness_state=="chase" and is_instance_valid(target) and not target.has_method("accepts_zombie_attack_surface")
		if pursuing and is_instance_valid(navigator):_steer_chase(delta)
		walk_speed=pressure.pursuit_speed(gait,injury,travelled,global_position.distance_to(goal),delta,fast,age-last_light,age-last_stagger,speed*boost if pursuing else 0.)
		chase_speed_multiplier=1.
	super._tick_navigation(delta,goal,stop_distance)
	walking_at=Vector3.ZERO
	walk_speed=speed
	chase_speed_multiplier=boost

func _play_animation(clip_name:String,restart:bool=false)->void:
	# A fresh standing stagger can use the normal clip crossfade. A replay
	# of the same clip still needs the explicit rewind, as do attack tells.
	var blend_hit:=clip_name=="Zombie_Hit" and _current_clip!=clip_name and not _current_clip.is_empty()
	super._play_animation(clip_name,restart and not blend_hit)

func _is_shared_standing_gait(clip:String)->bool:
	return super._is_shared_standing_gait(clip) or clip in ["Zombie_Limp_L","Zombie_Limp_R"]

func _standing_walk_clip()->String:
	if gait.bad_leg!=0.:return "Zombie_Limp_L" if gait.bad_leg<0. else "Zombie_Limp_R"
	if awareness_state=="chase" and is_instance_valid(target) and not target.has_method("accepts_zombie_attack_surface"):return "Zombie_Alert_Walk"
	if travelled<Gait.FIRST_CATCH:return "Zombie_Walk_Drag_Right"
	return super._standing_walk_clip()

func _physics_tick(delta:float)->void:
	if _fall!=null and not _fall.released:
		# Physics owns motion until the feet have a safe place to stand.
		age+=delta
		anatomy.advance_ragdolls(delta)
		_door_push=Vector3.ZERO
		pressure.stop()
		if _fall.wait_for_floor(self,delta):
			_down_time=RISE_START
			_hit_timer=RISE_END-RISE_START
			_stagger_cooldown=_hit_timer+.8
			velocity=Vector3.ZERO
			state="getting_up"
			animation_player.seek(FLOOR_MARK,true)
			_knockdown_tick(0.)
		return
	var start:=position
	_strike_pose_applied=false
	# A catch can slide against a riser, but cannot intentionally climb it.
	# Keep the shared body integration and normal movement on recovery.
	if _down_time>=0. or (_stumble_steps>0 and _hit_timer>delta):
		var motor:=navigation_motor
		navigation_motor=null
		super._physics_tick(delta)
		navigation_motor=motor
	else:
		if not _stumble_base.is_empty():_release_stumble()
		super._physics_tick(delta)
	if not initialized or not alive or sleeper_active():return
	age+=delta
	strike_pause=.55 if state=="attack" else maxf(0.,strike_pause-delta)
	if state=="shamble":
		travelled+=Vector2(position.x-start.x,position.z-start.z).length()
	elif state!="crawl":pressure.stop()
	if _down_time>=0.:
		_knockdown_tick(delta)
		return
	if _resume>0.:
		_resume=maxf(0.,_resume-delta) if state in ["shamble","idle"] else 0.
		if _resume<=0.:_handoff.clear()
		else:
			var weight:=1.-smoothstep(0.,.22,_resume)
			for i in _handoff.size():
				skeleton.set_bone_pose(i,_handoff[i].interpolate_with(skeleton.get_bone_pose(i),weight))
	if _stumble_steps>0:_stumble_pose(delta)
	if not _strike_pose_applied:
		if injury.arms and not _crawling:injury.arms_pose(gait,age,state=="attack")
		if reaction.elapsed<Impact.DURATION:reaction.apply(gait,delta)

# A centered blow above the waist carries through the body. A glancing
# blow turns it, leaving only a short catch on the side of the impact.
func _begin_stumble(part:String,impulse:Vector3)->void:
	var rig:=skeleton.global_transform
	var incoming:=rig.basis.transposed()*impulse.normalized()
	var flat:=incoming.slide(Vector3.UP)
	if flat.length_squared()<.09:return
	var axis:=flat.normalized()
	var across:=Vector3(axis.z,0.,-axis.x)
	var chest:=skeleton.get_bone_global_pose(gait.joints.Chest).origin
	var spine:=(chest-skeleton.get_bone_global_pose(gait.joints.Pelvis).origin).normalized()
	var offset:=reaction.lever.slide(spine).dot(across)
	var high:=part=="head" or (part=="torso" and reaction.lever.dot(spine)>.19)
	_stumble_steps=2 if high and absf(offset)<.155 and flat.length_squared()>.55 and gait.bad_leg==0. else 1
	_stumble_dir=rig.basis*(axis+across*clampf(offset*1.35,-.32,.32)).normalized()
	_stumble_time=0.
	_stumble_origin=rig.origin
	_stumble_feet.clear()
	for leg in gait.legs:
		_stumble_feet.append(rig*skeleton.get_bone_global_pose(leg.ankle))
	# Step outwards on a side hit. For a straight hit, move the trailing
	# foot first so the planted leg can support the change of direction.
	var span:=_stumble_feet[1].origin-_stumble_feet[0].origin
	_stumble_first=int(flat.x>0.) if absf(flat.x)>.32 else int(span.dot(_stumble_dir)<0.)
	# Let a single plant carry the weight through the hit clip. A second
	# step needs a little longer to bring the trailing leg back under it.
	_hit_timer=.60 if _stumble_steps==2 else .56
	# Load the weight into the catch before the first foot lands.
	animation_player.speed_scale=3.

# The shared action loop calls this after braking and before its single
# grounded move. Replace the residual chase velocity only during stagger.
func _gravity_step(delta:float)->void:
	super._gravity_step(delta)
	if _down_time>=0.:
		velocity.x=0.
		velocity.z=0.
		_hit_timer=maxf(.1,_hit_timer)
		_stagger_cooldown=maxf(.8,_stagger_cooldown)
		return
	if _stumble_steps==0:return
	velocity.x=0.
	velocity.z=0.
	if _crawling or _crawl_transition or not is_on_floor() or not is_instance_valid(navigator) or _door_push!=Vector3.ZERO:
		_stumble_steps=0
		_release_stumble()
		return
	var before:=_stumble_time
	_stumble_time+=delta
	if _hit_timer<=0. or delta<=0.:return
	var distance:=_stumble_distance(_stumble_time)-_stumble_distance(before)
	if distance<=0. or _stumble_dir==Vector3.ZERO:return
	if not navigator.guard_motion(get_instance_id(),_stumble_dir,distance):
		_stumble_dir=Vector3.ZERO
		return
	velocity.x=_stumble_dir.x*distance/delta
	velocity.z=_stumble_dir.z*distance/delta

func _stumble_distance(t:float)->float:
	var first:=.24*smoothstep(.066,.17,t)
	return first+.18*smoothstep(.326,.43,t) if _stumble_steps==2 else first

# Once the entry blend has settled, the impact driver supplies the
# moving spine and arms and both feet have explicit support targets.
# Hold just the underlying pose until the outgoing gait can take over.
func _release_stumble()->void:
	if _current_clip=="Zombie_Hit":
		animation_player.speed_scale=1.
		if not animation_player.is_playing():animation_player.play()
	_stumble_base.clear()

func _stumble_pose(delta:float)->void:
	var phase:=minf(_stumble_time/.26,_stumble_steps)
	var settle:=.52 if _stumble_steps==2 else .43
	var release:=smoothstep(settle,settle+.125,_stumble_time)
	if release>=1. or state not in ["stagger","shamble","idle"]:
		_stumble_steps=0
		return
	if _hit_timer>0. and _stumble_time>=.052:
		if _stumble_base.is_empty():
			var j:=gait.joints
			for id in [j.Pelvis,j.Lumbar,j.Spine,j.Chest,j.Neck,j.Head]:
				_stumble_base[id]=skeleton.get_bone_pose(id)
			_stumble_home.clear()
			for leg in gait.legs:
				_stumble_home.append(skeleton.get_bone_global_pose(leg.ankle))
				for id in [leg.clavicle,leg.cap,leg.upper,leg.elbow]:
					_stumble_base[id]=skeleton.get_bone_pose(id)
			animation_player.speed_scale=1.
			animation_player.pause()
		else:
			for id in _stumble_base:skeleton.set_bone_pose(id,_stumble_base[id])
	# Between a single footfall and release both boots are already down.
	if _stumble_steps==1 and _stumble_time-delta>=.26 and release<=0.:return
	var frame:=skeleton.global_transform
	var local:=frame.affine_inverse()
	var hip:=skeleton.get_bone_pose(gait.joints.Pelvis)
	var lift:=sin(PI*phase)
	var pulse:=lift*lift
	hip.origin.y-=.068*pulse*(1.-release)
	hip.origin.x+=(.036 if _stumble_first==0 else -.036)*lift*(1.-release)
	skeleton.set_bone_pose(gait.joints.Pelvis,hip)
	for i in 2:
		var leg:=gait.legs[i]
		var step:=0 if i==_stumble_first else 1
		var u:=clampf(phase-step,0.,1.) if step<_stumble_steps else 0.
		var foot:=local*_stumble_feet[i]
		foot.origin.y=lerpf(foot.origin.y+frame.origin.y-_stumble_origin.y,Gait.ANKLE,smoothstep(0.,.11,_stumble_time))
		if u>0. and _stumble_time-delta<.26*(step+1):
			var landing:=Vector3(.135*leg.s,Gait.ANKLE,0.)
			if step==0 and _stumble_steps==2:landing+=local.basis*_stumble_dir*.1
			foot.origin=foot.origin.lerp(landing,smoothstep(0.,1.,u))
			foot.origin.y+=.105*sin(PI*u)
			foot.basis=foot.basis.slerp(Basis.IDENTITY,u)
			if u>=1.:_stumble_feet[i]=frame*foot
		if release>0.:
			var home:=skeleton.get_bone_global_pose(leg.ankle) if _stumble_base.is_empty() else _stumble_home[i]
			foot=foot.interpolate_with(home,release)
		pressure._plants_for_leg(gait,i,foot,hip)

# Resolve the impulse in the posed rig (-Z is its front). A blow wide of
# the spine tips the balance toward that shoulder. Ignore depth along the
# shot line, so the near surface of a centered rib hit adds no sideways bias.
func _fall_angle(impulse:Vector3)->float:
	var rig:=skeleton.global_basis
	var axis:=(rig.transposed()*impulse.normalized()).slide(Vector3.UP)
	var spine:=(skeleton.get_bone_global_pose(gait.joints.Chest).origin-skeleton.get_bone_global_pose(gait.joints.Pelvis).origin).normalized()
	var offset:=reaction.lever.slide(spine).slide(Vector3.UP)
	if axis.length_squared()<.04:
		axis=offset if offset.length_squared()>.01 else rig.transposed()*_stumble_dir
		if axis.is_zero_approx():axis=Vector3.FORWARD
	axis=axis.normalized()
	var across:=Vector3(axis.z,0.,-axis.x)
	var turn:=clampf(offset.dot(across)*3.1,-.98,.98)
	var angle:=wrapf(atan2(axis.x,axis.z)+turn,-PI,PI)
	# Choose the same side of a diagonal boundary on host and replica.
	return roundi((angle+PI)*32766./TAU)*TAU/32766.-PI

# The game and the remote display use the same local pose. Select how
# the body takes weight, then retain the angle between the four axes.
# Only the pelvis turns. Steering, facing and attack aim never change.
class Landing:
	# All A rigs have identical limb lengths. Reuse solved local joints
	# at common physics samples. Entry, exit, hit rotation and the actor's
	# actual orientation remain independent. Other times solve directly.
	static var solutions:Dictionary={}
	var side:=0.
	var prone:=false
	var yaw:=0.
	var angle:=0.
	var ids:=PackedInt32Array()
	var entry:Array[Quaternion]=[]
	var root:=Transform3D.IDENTITY
	var gait:Gait
	var injury:Injury
	var pressure:Pressure
	var lead:=0
	var exiting:=false

	func _init(motion:Gait,solver:Injury,plants:Pressure,direction:float)->void:
		gait=motion
		injury=solver
		pressure=plants
		angle=direction
		var quarter:=roundi(direction/(PI*.5))
		yaw=direction-quarter*PI*.5
		prone=absi(quarter)==2
		if prone:return
		side=float(quarter)
		var j:=gait.joints
		ids.append_array([j.Lumbar,j.Spine,j.Chest,j.Neck,j.Head])
		for l in gait.legs:
			ids.append_array([l.hip,l.knee,l.ankle,l.toe,l.clavicle,l.upper,l.cap,l.elbow,l.twist,l.hand])
		entry.resize(ids.size())
		capture()

	func capture()->void:
		root=gait.rig.get_bone_pose(gait.joints.Pelvis)
		for i in ids.size():entry[i]=gait.rig.get_bone_pose_rotation(ids[i])

	func flat(radius:float)->Transform3D:
		var turn:=Basis(Vector3.UP,angle)
		return Transform3D(turn*Basis(Vector3.RIGHT,PI*.5),turn*Vector3(0.,radius,.12))

	func sample(animation:AnimationPlayer,cursor:float,rise:float)->void:
		if prone:
			animation.seek(cursor,true)
			if rise>=0.:_brace_rise(rise)
		else:
			if rise>=.76 and not exiting:
				# Crossfade into the same upright sample the action clock
				# will hand to the walk. Never return to the last stumble.
				exiting=true
				animation.seek(0.,true)
				capture()
			animation.seek(cursor,false)
		pose(cursor,rise)

	func pose(cursor:float,up:float)->void:
		var rig:=gait.rig
		var j:=gait.joints
		var twist:=Basis(Vector3.UP,yaw*smoothstep(.03,.70,cursor))
		if prone:
			var hip:=rig.get_bone_pose(j.Pelvis)
			rig.set_bone_pose(j.Pelvis,Transform3D(twist*hip.basis,twist*hip.origin))
			return
		var rising:=up>=0.
		var t:=lerpf(RISE_START,RISE_END,up) if rising else cursor
		var step:=roundi(t*60.)
		var shared:=t>=.19 and (not rising or up<=.76) and absf(t-step/60.)<.00001
		var key:=step*3+int(side)+1
		if shared and solutions.has(key):
			var saved:Array[Transform3D]=solutions[key]
			for i in ids.size():rig.set_bone_pose(ids[i],saved[i])
			rig.set_bone_pose(j.Pelvis,saved[-1])
		else:
			_solve(cursor,up)
			if shared:
				var solved:Array[Transform3D]=[]
				for id in ids:solved.append(rig.get_bone_pose(id))
				solved.append(rig.get_bone_pose(j.Pelvis))
				solutions[key]=solved
		var weight:=1.-smoothstep(.76,1.,up) if rising else smoothstep(0.,.19,cursor)
		var pelvis:=rig.get_bone_pose(j.Pelvis)
		var result:=Transform3D(twist*pelvis.basis,twist*pelvis.origin)
		if weight<1.:
			for i in ids.size():
				var id:=ids[i]
				rig.set_bone_pose_rotation(id,entry[i].slerp(rig.get_bone_pose_rotation(id),weight))
			result=root.interpolate_with(result,weight)
			# Allow the soles to clear the floor as the foot rolls flat.
			result.origin.y+=.084*weight*(1.-weight)
		rig.set_bone_pose(j.Pelvis,result)

	func _solve(cursor:float,up:float)->void:
		var rig:=gait.rig
		var j:=gait.joints
		var rising:=up>=0.
		# Hips land before the shoulders. Sit or push up on the low arm
		# before drawing the feet in and bringing weight over the boots.
		var drop:=1.-smoothstep(.31,.96,up) if rising else smoothstep(.055,.65,cursor)
		var lean:=1.-smoothstep(0.,.49,up) if rising else smoothstep(.30,.84,cursor)
		var sweep:=1.-smoothstep(.12,.59,up) if rising else smoothstep(.36,.79,cursor)
		var load:=smoothstep(.14,.46,up)*(1.-smoothstep(.54,.91,up))
		var pitch:=.24*drop+1.31*lean-.52*load
		var roll:=0.
		var center:=Vector3(0.,.924-.782*drop,.34*drop-.21*load)
		if side!=0.:
			pitch=-.16*(drop-lean)-.35*load
			roll=-side*(.81*drop+.75*lean)
			center=Vector3(side*(.33*drop-.22*load),.924-.737*drop,.09*drop+.055*load)
		var hips:=Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,pitch)
		rig.set_bone_pose(j.Pelvis,Transform3D(hips,center))
		var fold:=Vector3(-.25*(1.-lean)-.16*load,.19*side*(drop-lean),.20*side*drop)
		gait._joint(j.Lumbar,Basis.from_euler(fold*.38))
		gait._joint(j.Spine,Basis.from_euler(fold*.38))
		gait._joint(j.Chest,Basis.from_euler(fold*.24))
		gait._joint(j.Neck,Basis.from_euler(Vector3(-.22*load,.23*lean,-side*.22*lean)))
		gait._joint(j.Head,Basis.from_euler(Vector3(.15-.26*load,.34*lean,-side*.23*lean)))
		var chest:=rig.get_bone_global_pose(j.Chest).basis
		for leg in gait.legs:
			var s:=leg.s
			var foot:=Vector3(s*.14,Gait.ANKLE,s*.095)
			var wrist:=Vector3(s*.34,.97,-.24)
			var boot:=Basis.IDENTITY
			if side==0.:
				foot.z-=sweep*(.38+s*.045)
				foot.x+=s*.055*sweep
				foot.y+=.034*sin(PI*sweep)
				boot=Basis(Vector3.UP,-s*.2*sweep)*Basis(Vector3.RIGHT,sweep*1.41)
				wrist=wrist.lerp(Vector3(s*(.55+s*.10),.07,.24+s*.17),smoothstep(.02,.84,drop))
			else:
				var lower:=s==side
				foot=foot.lerp(Vector3(-side*(.42 if lower else .24),.108 if lower else .25,.18 if lower else .38),sweep)
				foot.y+=.027*sin(PI*sweep)
				boot=Basis(Vector3.BACK,-side*sweep*1.41)*Basis(Vector3.RIGHT,-.41*sweep)
				var brace:=Vector3(side*(.75 if lower else .48),.068,-.30 if lower else -.35)
				wrist=wrist.lerp(brace,smoothstep(.01,.85,drop))
			leg.socket=hips*gait.rest[leg.hip].origin
			leg.foot=foot
			leg.boot=boot
			leg.roll=0.
			gait._leg(leg,hips,center,0.,1. if side==0. else 0.)
			injury._arm(gait,leg,chest,wrist,false)

	func _brace_rise(u:float)->void:
		var skeleton:=gait.rig
		var j:=gait.joints
		var hip:=skeleton.get_bone_pose(j.Pelvis)
		var weight:=smoothstep(.06,.32,u)*(1.-smoothstep(.64,.97,u))
		var leg:=gait.legs[lead]
		hip.origin.x+=leg.s*.07*weight
		hip.origin.z-=.105*weight
		skeleton.set_bone_pose(j.Pelvis,hip)
		# Pull the good boot forward before the trailing knee leaves the ground.
		var plant:=smoothstep(.21,.49,u)*(1.-smoothstep(.72,.98,u))
		if plant>0.:
			var foot:=skeleton.get_bone_global_pose(leg.ankle)
			var goal:=Transform3D(Basis.IDENTITY,Vector3(.17*leg.s,Gait.ANKLE,-.23))
			foot=foot.interpolate_with(goal,plant)
			foot.origin.y+=.10*sin(PI*smoothstep(.21,.49,u))
			pressure._plants_for_leg(gait,lead,foot,hip)
		var press:=smoothstep(.01,.19,u)*(1.-smoothstep(.36,.64,u))
		if press<=0.:return
		var arm:=gait.legs[1-lead if injury.arms==0 else int(injury.arms==1)]
		if injury.arms==3:return
		var bones:=[arm.clavicle,arm.upper,arm.cap,arm.elbow,arm.twist,arm.hand]
		var source:Array[Quaternion]=[]
		for id in bones:source.append(skeleton.get_bone_pose_rotation(id))
		# Strip animation scale before interpolating the shoulder on
		# replicas that have already blended between several clips.
		var chest:=skeleton.get_bone_global_pose(j.Chest).basis.orthonormalized()
		injury._arm(gait,arm,chest,Vector3(.32*arm.s,.07,-.49),false)
		for i in bones.size():
			skeleton.set_bone_pose_rotation(bones[i],source[i].slerp(skeleton.get_bone_pose_rotation(bones[i]),press))

# Share the crawl clock without recording leg loss or enabling crawl attacks.
func _begin_knockdown(impulse:Vector3,point:Vector3,blast:float)->void:
	var drift:=velocity
	_cancel_attack()
	_resume=0.
	_handoff.clear()
	_landing=Landing.new(gait,injury,pressure,_fall_angle(impulse))
	_landing.lead=_stumble_first if gait.bad_leg==0. else int(gait.bad_leg<0.)
	_stumble_steps=0
	_release_stumble()
	_down_time=0.
	_rise_retry=0.
	_hit_timer=RISE_END
	_stagger_cooldown=RISE_END+.8
	velocity.x=0.
	velocity.z=0.
	_play_animation("Zombie_To_Crawl")
	if not _landing.prone:animation_player.pause()
	state="falling"
	if _posture_guard==null:
		_posture_guard=ClassDB.instantiate("NativeZombiePosture")
		_standing_shape=capsule.shape
		_standing_pose=capsule.transform
		_low_shape=CapsuleShape3D.new()
		_low_shape.radius=_standing_shape.radius
		_low_shape.height=1.20

	# A guest shares a compact clip cursor. Retain the directional
	# animation on both peers until joint poses are replicated.
	var host:=get_parent()
	if not ("session_targets" in host and not host.session_targets.is_empty()):
		_fall=ActiveFall.new()
		var launch:=skeleton.global_basis*Vector3(sin(_landing.angle),0.,cos(_landing.angle))
		_fall.start(self,launch,blast,point,drift)

func _knockdown_tick(delta:float)->void:
	var previous:=_down_time
	_down_time+=delta
	if _down_time<FLOOR_MARK:
		state="falling"
		if _landing.prone:_landing.pose(_down_time,-1.)
		else:_landing.sample(animation_player,_down_time,-1.)
		if reaction.elapsed<Impact.DURATION:reaction.apply(gait,delta)
		return
	if previous<FLOOR_MARK:
		animation_player.pause()
		_landing.sample(animation_player,FLOOR_MARK,-1.)
		var flat:=_landing.flat(_low_shape.radius)
		# Do not expand a prone capsule through a wall or another body.
		if not _posture_guard.restore_capsule(self,capsule,_low_shape,flat):
			var compact:=CapsuleShape3D.new()
			compact.radius=_standing_shape.radius
			compact.height=2.*compact.radius
			capsule.shape=compact
			capsule.position=Vector3.UP*compact.radius
	if _down_time<RISE_START:
		state="down"
		return
	if previous<RISE_START:
		_rise_retry=maxf(0.,_rise_retry-delta)
		if _rise_retry>0. or not _posture_guard.restore_capsule(self,capsule,_standing_shape,_standing_pose):
			if _rise_retry<=0.:_rise_retry=.12
			_down_time=previous
			state="rise_blocked"
			return
	state="getting_up"
	var u:=clampf((_down_time-RISE_START)/(RISE_END-RISE_START),0.,1.)
	var cursor:=FLOOR_MARK*(1.-u)
	if _landing.prone:
		cursor=FLOOR_MARK-.26*smoothstep(0.,.34,u)-.22*smoothstep(.22,.62,u)-.41*smoothstep(.50,1.,u)
	if _fall!=null and u<.45:_fall.reset(skeleton)
	_landing.sample(animation_player,maxf(cursor,0.),u)
	if _fall!=null:
		if u<.42:_fall.blend(gait,u)
		else:_fall=null
	if u>=1.:
		_down_time=-1.
		_landing=null
		_hit_timer=0.
		_action_cooldown=maxf(_action_cooldown,.23)
		animation_player.play()
		_play_animation("Zombie_Idle")
		state="idle"

# Temporary physical control uses the same joints as death. Keep gameplay
# ownership, corpse registration and the movement collider separate.
class ActiveFall:
	var age:=0.
	var steady:=0.
	var retry:=0.
	var body:PhysicalBone3D
	var hips:PhysicalBone3D
	var axis:Vector3
	var exclude:Array[RID]=[]
	var held:Array[Transform3D]=[]
	var reference:Array[Transform3D]=[]
	var released:=false

	func start(z:CharacterBody3D,travel:Vector3,boost:float,hit:Vector3,drift:Vector3)->void:
		axis=travel
		hips=z.physical_bones.Hips
		body=z.physical_bones.Spine2
		var rig:Skeleton3D=z.skeleton
		var initial:Array[Transform3D]=[]
		var cached:Array[PhysicalBone3D]=[]
		for i in rig.get_bone_count():reference.append(rig.get_bone_pose(i))
		z.capsule.disabled=true
		z.animation_player.stop(true)
		z.animation_player.play("Zombie_To_Crawl",0.)
		z.animation_player.pause()
		exclude.append(z.get_rid())
		for limb:PhysicalBone3D in z.physical_bones.values():
			var id:=limb.get_bone_id()
			cached.append(limb)
			exclude.append(limb.get_rid())
			initial.append(rig.global_transform*rig.get_bone_global_pose(id)*limb.body_offset)
			limb.joint_type=PhysicalBone3D.JOINT_TYPE_NONE
		z.simulator.active=true
		z.simulator.physical_bones_start_simulation()
		for i in cached.size():
			var limb:=cached[i]
			limb.global_transform=initial[i]
			PhysicsServer3D.body_set_state(limb.get_rid(),PhysicsServer3D.BODY_STATE_TRANSFORM,initial[i])
			limb.collision_layer=z.RAGDOLL_LAYER
			limb.collision_mask=z.BODY_COLLISION_MASK
		for limb in cached:
			z._apply_joint_spec(limb,z._joint_spec(limb.get_meta("limb_key"),limb==hips))
			limb.linear_velocity=drift*.22+axis*(.78+boost*4.8)+Vector3.UP*(.24+boost*3.4)
			limb.angular_velocity=Vector3.ZERO
		body.apply_impulse(axis*(33.+boost*19.),(hit-body.global_position).limit_length(.21))

	func pull(delta:float)->void:
		# A damped balance response at the waist yields as the body lands.
		# Torque is bounded so that contact with a wall can arrest rotation.
		var up:=(body.global_position-hips.global_position).normalized()
		var angle:=1.68*smoothstep(-.075,.52,age)
		var lean:=Vector3.UP*cos(angle)+axis*sin(angle)
		var torque:=(up.cross(lean)*86.-body.angular_velocity*6.).limit_length(48.)
		PhysicsServer3D.body_apply_torque_impulse(body.get_rid(),torque*delta)
		PhysicsServer3D.body_apply_torque_impulse(hips.get_rid(),-torque*delta*.32)

	func wait_for_floor(z:CharacterBody3D,delta:float)->bool:
		age+=delta
		if age<.54:pull(delta)
		var pos:=hips.global_position
		z.global_position=Vector3(pos.x,clampf(z.global_position.y,pos.y-1.6,pos.y),pos.z)
		var quiet:=hips.linear_velocity.length_squared()<.18 and body.linear_velocity.length_squared()<.25 and body.angular_velocity.length_squared()<2.25
		steady=steady+delta if quiet else 0.
		retry-=delta
		if age<.68 or retry>0.:return false
		if steady<.13 and (age<2.1 or hips.linear_velocity.length_squared()>.64):return false
		retry=.10
		var ray:=PhysicsRayQueryParameters3D.create(pos+Vector3.UP*.1,pos-Vector3.UP*.78,15,exclude)
		var floor_hit:=z.get_world_3d().direct_space_state.intersect_ray(ray)
		if floor_hit.is_empty() or floor_hit.normal.y<.70 or absf(hips.linear_velocity.y)>.6:return false
		if age<1.24:
			z.state="down"
			return false
		var chest:=body.global_basis*body.body_offset.basis.inverse()
		var face:=-chest.z
		var along:=(body.global_position-pos).slide(Vector3.UP)
		if along.length_squared()<.008:along=axis
		along=along.normalized()
		var heading:=atan2(along.x,along.z)
		var side:=0.
		if face.y<-.52:side=PI
		elif face.y<.52:side=PI*.5 if chest.x.y<0. else -PI*.5
		# Check the hips first, then a short shift toward the feet or shoulders
		# when resting against an obstacle. No step through a wall or off a ledge.
		var saved:=z.global_transform
		z.rotation.y=heading-side-PI
		var safe:=false
		for offset:Vector3 in [Vector3.ZERO,-along*.26,along*.26]:
			if offset!=Vector3.ZERO:
				ray.from=pos
				ray.to=pos+offset
				if not z.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():continue
				ray.from=pos+offset+Vector3.UP*.1
				ray.to=pos+offset-Vector3.UP*.78
				floor_hit=z.get_world_3d().direct_space_state.intersect_ray(ray)
				if floor_hit.is_empty() or floor_hit.normal.y<.70:continue
			z.global_position=floor_hit.position+Vector3.UP*(z._standing_shape.radius*(1./floor_hit.normal.y-1.))
			if z._posture_guard.restore_capsule(z,z.capsule,z._standing_shape,z._standing_pose):
				safe=true
				break
		if not safe:
			z.global_transform=saved
			z.state="rise_blocked"
			return false
		z._landing=Landing.new(z.gait,z.injury,z.pressure,side)
		z._landing.lead=int(z.gait.bad_leg<0.) if z.gait.bad_leg!=0. else z._stumble_first
		finish(z)
		if is_instance_valid(z.navigator):z.navigator.remove_agent(z.get_instance_id())
		return true

	func finish(z:CharacterBody3D)->void:
		var rig:Skeleton3D=z.skeleton
		sync_pose(z)
		for limb:PhysicalBone3D in z.physical_bones.values():
			limb.collision_layer=0
			limb.collision_mask=0
		z.simulator.physical_bones_stop_simulation()
		z.simulator.active=false
		z.capsule.disabled=false
		for i in rig.get_bone_count():held.append(rig.get_bone_pose(i))
		released=true

	# The native picker evaluates the live skeleton outside the render
	# modifier pass. Apply the current rigid poses in parent order.
	func sync_pose(z:CharacterBody3D)->void:
		var rig:Skeleton3D=z.skeleton
		var inv:=rig.global_transform.affine_inverse()
		var poses:Dictionary={}
		for limb:PhysicalBone3D in z.physical_bones.values():
			poses[limb.get_bone_id()]=inv*limb.global_transform*limb.body_offset.affine_inverse()
		for i in rig.get_bone_count():
			if poses.has(i):rig.set_bone_global_pose(i,poses[i])

	# Bone overrides move the centers as well as turning them. Start each
	# animation sample from the unmodified local pivots before blending.
	func reset(rig:Skeleton3D)->void:
		for i in reference.size():rig.set_bone_pose(i,reference[i])

	func blend(gait:Gait,u:float)->void:
		var rig:=gait.rig
		var weight:=smoothstep(0.,.42,u)
		for i in held.size():
			rig.set_bone_pose(i,held[i].interpolate_with(rig.get_bone_pose(i),weight))
		if u<=0.:return
		# Swing each articulated link clear when the shortest rotation from
		# the physical pose would bury the knee, boot or wrist mid-blend.
		for leg in gait.legs:
			_clear(rig,leg.hip,leg.knee,.076)
			var boot:=rig.get_bone_global_pose(leg.ankle)
			var toe:=boot.basis*Vector3(0.,-.09,-.14418)
			var heel:=boot.basis*Vector3(0.,-.09,.0761)
			_clear(rig,leg.knee,leg.ankle,maxf(.07,-minf(toe.y,heel.y)))
			_clear(rig,leg.upper,leg.elbow,.055)
			_clear(rig,leg.elbow,leg.hand,.041)

	func _clear(rig:Skeleton3D,parent:int,child:int,height:float)->void:
		var end:=rig.get_bone_global_pose(child).origin
		if end.y>=height:return
		var joint:=rig.get_bone_global_pose(parent)
		var limb:=end-joint.origin
		var rise:=clampf(height-joint.origin.y,-limb.length(),limb.length())
		var reach:=sqrt(maxf(0.,limb.length_squared()-rise*rise))
		var goal:=limb.slide(Vector3.UP).normalized()*reach+Vector3.UP*rise
		if goal.is_zero_approx() or limb.is_zero_approx():return
		joint.basis=Basis(Quaternion(limb.normalized(),goal.normalized()))*joint.basis
		rig.set_bone_global_pose(parent,joint)

func sync_fall_pose()->void:
	if _fall!=null and not _fall.released:_fall.sync_pose(self)

func set_simulation_available(available:bool)->void:
	if _fall!=null and not _fall.released and available!=_simulation_available:_set_ragdoll_frozen(not available)
	super.set_simulation_available(available)

func _take_control()->void:
	if _fall==null:return
	if not _fall.released:_fall.finish(self)
	_fall=null

func die(impulse:Vector3=Vector3.ZERO)->void:
	_take_control()
	super.die(impulse)

func _start_crawl()->void:
	_take_control()
	if _down_time<0.:
		super._start_crawl()
		return
	# Loss of a leg during recovery takes the same pose into a permanent
	# crawl. Do not rewind a grounded victim to standing.
	var cursor:=animation_player.current_animation_position
	_down_time=-1.
	_landing=null
	capsule.shape=_standing_shape
	capsule.transform=_standing_pose
	super._start_crawl()
	animation_player.seek(cursor,true)
	_set_crawl_capsule(smoothstep(0.,Injury.RISE,cursor))

func set_behavior(enabled:bool)->void:
	if _down_time>=0.:
		behavior_enabled=enabled
		return
	super.set_behavior(enabled)

func _can_step()->bool:
	return not _crawling and gait.bad_leg==0. and navigation_attack_clear and is_instance_valid(navigator) and is_instance_valid(target) and not target.has_method("accepts_zombie_attack_surface")

func _standing_approach_range()->float:
	if _action_cooldown<=0. and _can_step():return Pressure.STEP_RANGE
	return super._standing_approach_range()

func _attack_start_range(action:String)->float:
	if (action=="right" or action=="left") and _can_step():return Pressure.STEP_RANGE
	return super._attack_start_range(action)

func _choose_attack()->String:
	var distance:=_target_distance()
	if _crawling:return "crawl_bite" if distance<=Injury.REACH else ""
	if distance>_attack_start_range("right"):return ""
	var grab:=distance<=Pressure.CLUTCH_RANGE and _attack_is_eligible("both")
	if pressure.choose(distance,injury.arms,gait.resistant,grab)==Pressure.CLUTCH:return "both"
	var first:="left" if _left_next else "right"
	var other:="right" if _left_next else "left"
	if _attack_is_eligible(first):return first
	if _attack_is_eligible(other):return other
	return "bite" if distance<=Pressure.BITE_RANGE and _attack_is_eligible("bite") else ""

func request_attack(action:String="")->bool:
	var player_strike:=action.is_empty() and not _crawling and is_instance_valid(target) and not target.has_method("accepts_zombie_attack_surface")
	if player_strike:
		var offset:Vector3=(target.global_position-global_position).slide(Vector3.UP)
		if offset.length_squared()>.0004 and global_basis.z.dot(offset.normalized())<.90:return false
	if not super.request_attack(action):return false
	_automatic=player_strike
	_missed=false
	_step_heading=Vector3.ZERO
	if action.is_empty() and _active_action in ["right","left","both"]:
		animation_player.speed_scale=float(attack_specs[_active_action].windup)/pressure.windup
		if player_strike and _active_action!="both":
			_left_next=_active_action=="right"
			if _can_step():_step_heading=global_basis.z.slide(Vector3.UP).normalized()
	return true

# Commit to the initial facing. A retreat can still beat the animated hand.
func _advance_hook(previous:float,delta:float)->void:
	velocity.x=0.
	velocity.z=0.
	if previous>=Pressure.STEP_END or not _can_step() or delta<=0.:
		_step_heading=Vector3.ZERO
		return
	var distance:=Pressure.hook_travel(previous,_action_time,_target_distance())
	if distance<=0.:return
	if not navigator.guard_motion(get_instance_id(),_step_heading,distance):
		_step_heading=Vector3.ZERO
		return
	velocity.x=_step_heading.x*distance/delta
	velocity.z=_step_heading.z*distance/delta

func _tick_attack(delta:float)->void:
	var key:=_active_action
	var previous:=_action_time
	var sent:=_attack_sent
	var step:=delta*animation_player.speed_scale
	# The animation has advanced. Blend once before testing the hand or
	# mouth so the actual bent pose and the visible strike agree.
	if reaction.elapsed<Impact.DURATION:
		var mark:=float(attack_specs[key].contact_time_seconds)
		# Keep the torso and striking arm responsive even at full extension.
		var commitment:=.70*(1.-smoothstep(.045,.26,absf(_action_time+step-mark)))
		if injury.arms and not _crawling:injury.arms_pose(gait,age+delta,true)
		reaction.apply(gait,delta,commitment)
		_strike_pose_applied=true
	if key=="both" and _action_time+step>=Pressure.CLUTCH_MARK and not _attack_sent:
		if _action_time<Pressure.CLUTCH_MARK:pressure.caught=true
		pressure.caught=held and is_instance_valid(target)
		if held:
			for id in [gait.joints.Hand_L,gait.joints.Hand_R]:
				var p:Vector3=skeleton.global_transform*skeleton.get_bone_global_pose(id).origin
				if not Pressure.within_reach(p,target.global_position,1.74,_target_distance(),Pressure.HAND_RADIUS):
					pressure.caught=false
	if not _attack_sent and animation_player.speed_scale!=1. and _action_time+step>=float(attack_specs[key].windup):
		animation_player.speed_scale=1.
	super._tick_attack(step)
	if _automatic and not _active_action.is_empty():
		if not sent and _attack_sent:
			_missed=not bool(_last_contact.get("landed",false))
			if _missed:animation_player.speed_scale=Pressure.MISS_RELEASE
		if not _step_heading.is_zero_approx():_advance_hook(previous,delta)
	if _active_action.is_empty() and not key.is_empty():
		pressure.caught=false
		_action_cooldown=Injury.BITE_RECOVERY if key=="crawl_bite" else pressure.recovery_time(gait)
		if _missed:_action_cooldown=minf(_action_cooldown,Pressure.MISS_RECOVERY)
		_reset_strike()

func _reset_strike()->void:
	if not _step_heading.is_zero_approx():
		velocity.x=0.
		velocity.z=0.
	_step_heading=Vector3.ZERO
	if _automatic:animation_player.speed_scale=1.
	_automatic=false
	_missed=false

func _cancel_attack()->void:
	_reset_strike()
	if pressure:pressure.caught=false
	if animation_player and _active_action in attack_specs:animation_player.speed_scale=1.
	super._cancel_attack()

func _find_attack_contact(action:String)->Dictionary:
	if action=="both" and not held:return {"valid":false,"reason":"escaped clutch"}
	return super._find_attack_contact(action)

func receive_hit(part:String,damage:float,world_point:=Vector3.ZERO,impulse:=Vector3.ZERO,force_sever:=false,impact:="melee",spring_reaction:=true,hit_animation:=true)->void:
	if not initialized or not PARTS.has(part) or missing.get(part,false):return
	if not alive or damage<=0. or not is_finite(damage) or not impulse.is_finite() or not world_point.is_finite():return
	var before:=health
	var blast:=0.
	if _fall!=null:sync_fall_pose()
	if impact=="blast":
		impact="heavy"
		blast=clampf(damage/180.,0.,1.)
		impulse=impulse.normalized()*(2.+blast*24.)
	var heavy:=impact in ["heavy","cutting","firearm"]
	var right:=part.ends_with("_r")
	var arm:=part.begins_with("upper_arm") or part.begins_with("forearm") or part.begins_with("hand")
	var grounded:=_crawling or _crawl_transition
	var result:=Injury.IGNORE
	if right or part.ends_with("_l"):
		result=injury.limb_result(arm,right,heavy or force_sever,grounded)
	var interrupt:=held or grounded or result>=Injury.DISABLE
	var stagger:=injury.record_blow(age,part=="head",heavy,gait.upright_build,age-last_stagger,interrupt)
	var may_step:=(heavy and hit_animation and _down_time<0. and not grounded
		and _simulation_available and is_on_floor() and is_instance_valid(navigator)
		and _traversal_state=="none" and not sleeper_active())
	var topple:=may_step and (blast>=.30 or (_stumble_steps>0 and _stumble_time>0. and _hit_timer>0. and _current_clip=="Zombie_Hit"))
	may_step=may_step and stagger and _stagger_cooldown<=0.
	super.receive_hit(part,damage,world_point,impulse,force_sever,impact,false,hit_animation and (stagger or interrupt))
	if not alive or health>=before:return
	if stagger:last_stagger=age
	else:last_light=age
	if held:_cancel_attack()
	if spring_reaction and _fall!=null and not _fall.released:
		_apply_body_impulse(part,impulse,world_point)
		if blast>=.30:
			for limb:PhysicalBone3D in physical_bones.values():
				limb.apply_central_impulse((impulse.normalized()*3.+Vector3.UP*2.)*blast*limb.mass)
			_fall.age=0.
			_fall.steady=0.
			state="falling"
	if spring_reaction and _down_time<0. and not impulse.is_zero_approx():
		var bone:=skeleton.find_bone(PARTS[part].bone)
		var point:=world_point if world_point!=Vector3.ZERO else skeleton.global_transform*skeleton.get_bone_global_pose(bone).origin
		# The combat adapter sends a two-unit direction. Convert it to the
		# yard's impulse scale for pose only. Anatomy and ragdolls keep the
		# physical impulse, and normal blows never take over locomotion.
		var kick:=(impulse*(10. if heavy else 8.)).limit_length(30.)
		reaction.begin(self,bone,point,kick)
		if topple and result!=Injury.BUCKLE and not _crawl_transition and _has_standing_legs():
			_begin_knockdown(impulse,point,blast)
		elif may_step and _hit_timer>0. and _current_clip=="Zombie_Hit" and result!=Injury.BUCKLE:
			_begin_stumble(part,impulse)
	if result==Injury.BRUISE and missing[part]:
		result=injury.limb_result(arm,right,true,grounded)
	injury.apply_limb(result,gait,arm,right)
	if result==Injury.BUCKLE and not _crawling and not _crawl_transition:_start_crawl()
	if _active_action in attack_specs and not _attack_is_eligible(_active_action):_cancel_attack()

func injury_bits()->int:
	var legs:=3 if _crawling or _crawl_transition else (1 if gait.bad_leg<0. else (2 if gait.bad_leg>0. else 0))
	return injury.bruises|(injury.arms<<4)|(legs<<6)

func restore_injury_bits(bits:int)->void:
	injury.bruises=bits&15
	injury.arms=(bits>>4)&3
	if not _has_full_arm("l"):injury.arms|=1
	if not _has_full_arm("r"):injury.arms|=2
	var legs:=bits>>6
	gait.bad_leg=-1. if legs==1 else (1. if legs==2 else 0.)
	injury.leg_hits=2 if legs==3 else int(legs>0)
	if legs==3 and not _crawling:
		_crawl_transition=false
		_crawling=true
		_active_action=""
		_set_crawl_capsule(1.)
		_set_movement_mode("crawling")
		state="crawl_idle"
		_play_animation("Zombie_Crawl_Idle",true)
		animation_player.advance(0.)

func _has_standing_legs()->bool:
	return super._has_standing_legs() and injury.leg_hits<2

func _has_full_arm(side:String)->bool:
	return super._has_full_arm(side) and (injury.arms&(1 if side=="l" else 2))==0

func restore_population_vitals(bytes:PackedByteArray)->bool:
	if not super.restore_population_vitals(bytes):return false
	_refresh_injuries()
	return true

func _refresh_injuries()->void:
	injury.arms=0
	gait.bad_leg=0.
	for side:String in ["l","r"]:
		if not _has_full_arm(side) or _arm_condition(side)<.78:injury.arms|=1 if side=="l" else 2
		for prefix:String in ["thigh_","shin_","foot_"]:
			var key:=prefix+side
			if float(limb_health[key])<.8*float(PARTS[key].health):gait.bad_leg=-1. if side=="l" else 1.
	injury.leg_hits=2 if _crawling else int(gait.bad_leg!=0.)
