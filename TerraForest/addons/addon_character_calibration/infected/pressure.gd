# SPDX-License-Identifier: 0BSD
# Original live footwork and attack timings CC0-1.0.
extends RefCounted

const Gait = preload("struggle.gd")
const Route = preload("encounter.gd")
const SWIPE := 0
const CLUTCH := 1
const BITE_DELAY := .415
const IDLE := -1.
var rng := RandomNumberGenerator.new()
var moving_turns := true
var weight_shift := Vector3.ZERO
var gaze := 0.
var turn_time := IDLE
var turn_from := 0.
var turn_angle := 0.
var turn_span := 0.
var turn_steps := 0
var _feet:Array[Transform3D]
var _home:Array[Transform3D]
var _plants:Array[Transform3D]
var _start:Array[Transform3D]
var _step := -1
var _lead := 0
var _pace := .0
var _stride := -1
var _effort := 1.
var _hesitate := .0
var _lurch := .0
var _last := -1
var _repeat := 0
var kind := SWIPE
var windup := .72
var caught := false
var bit := false
var bites := 0
var clutches := 0
var swipes := 0
var dodges := 0
var turn_slip := 0.
var planted_ticks := 0

func _init(seed_value:int) -> void:
	rng.seed = seed_value
	for pair in [_feet,_home,_plants,_start]: pair.resize(2)

func reset() -> void:
	turn_time = IDLE
	gaze = 0.
	_pace = 0.
	_stride = -1
	_effort = 1.
	_hesitate = 0.
	_lurch = 0.
	_last = -1
	_repeat = 0
	kind = SWIPE
	caught = false
	bit = false
	bites = 0
	swipes = 0
	clutches = 0
	dodges = 0
	turn_slip = 0.
	planted_ticks = 0

# Distance drives the steps. Sample one effort per right foot plant.
# A loaded left leg briefly stalls the body before the next push.
func advance_speed(d:float,remaining:float,pace:float,damage:float,dt:float,resistant:=false) -> float:
	var cycle := (d-Gait.FIRST_CATCH)/(Gait.HEAVY_STEP if resistant else Gait.STEP)
	var index := floori(cycle)
	if index != _stride and index>=0:
		_stride = index
		_effort = rng.randf_range(.91,1.10)
		_hesitate = rng.randf_range(.17,.43)
		_lurch = rng.randf_range(.09,.26)
		if resistant:
			_effort = lerpf(1.,_effort,.49)
			_hesitate *= .66
			_lurch *= .44
	var f := fposmod(cycle,1.)
	var drag := (.62 if resistant else .71)*(1.-(.13 if resistant else .21)*sin(TAU*(d/Gait.STRIDE+.05)))
	var run := (1.51 if resistant else 2.22)*_effort*(1.+_lurch*Gait.pulse(f,.16,.29,.57)
		-_hesitate*Gait.pulse(f-.53,.138,.20,.424))
	var brake := lerpf(.78,1.,smoothstep(1.03,1.73,remaining))
	var goal := lerpf(drag,run,pace)*damage*brake
	var rate := (2.1 if goal>_pace else 3.65) if resistant else (5.6 if goal>_pace else 8.3)
	_pace = move_toward(_pace,goal,dt*rate)
	return _pace

func stop() -> void:
	_pace = 0.
	turn_time = IDLE
	gaze = 0.

# Capture both boots before the first change in capsule heading. The
# trailing boot remains in world space until the other foot has landed.
func start_step(body:CharacterBody3D,gap:float) -> void:
	if turn_time >= 0.: return
	turn_time = 0.
	for i in 2:
		_feet[i] = body.actor.global_transform*body.actor.get_bone_global_pose(body.gait.legs[i].ankle)
	var height := _feet[0].origin.y-_feet[1].origin.y
	_lead = 0 if (height if absf(height)>.025 else gap)>0. else 1

func advance_step(body:CharacterBody3D,travel:Vector3,gap:float,dt:float) -> void:
	if turn_time == 0.:
		_start[_lead] = _feet[_lead]
		turn_span = .255 if _lead==0 else .222
	turn_angle = gap
	turn_time = minf(turn_time+dt,turn_span)
	var u := turn_time/turn_span
	var remaining := turn_span-turn_time
	# Re-aim the airborne foot from actual ground travel. Only predict
	# the boot pose, never move the capsule to this point.
	var yaw := body.rotation.y+clampf(gap,-3.1*remaining,3.1*remaining)
	var frame := Basis(Vector3.UP,yaw)
	var ahead := (travel*(remaining+.108)).limit_length(.32)
	var side := -.134 if _lead==0 else .134
	var landing := body.global_position+ahead+frame*Vector3(side,Gait.ANKLE,.04 if _lead==0 else -.025)
	var boot := Transform3D(frame*Basis(Vector3.UP,.16 if _lead==0 else -.068),landing)
	var swing := _start[_lead].interpolate_with(boot,smoothstep(.03,1.,u))
	var lift := sin(PI*u)
	swing.origin.y += (.029 if _lead==0 else .072)*lift*lift
	_feet[_lead] = swing
	weight_shift = Vector3(.024,-.015,0.)*lift if _lead==0 else Vector3(-.024,-.038,0.)*lift
	# Supply both targets to the same leg solve as the ordinary limp.
	var local:Transform3D = body.actor.global_transform.affine_inverse()
	for i in 2:
		var leg:Gait.Leg = body.gait.legs[i]
		var target := local*_feet[i]
		leg.foot = target.origin
		leg.boot = target.basis
		leg.roll = 0.

func finish_step(body:CharacterBody3D) -> void:
	var rig:Skeleton3D = body.actor
	var motion:Gait = body.gait
	var planted := 1-_lead
	var actual := rig.global_transform*rig.get_bone_global_pose(motion.legs[planted].ankle)
	turn_slip = maxf(turn_slip,actual.origin.distance_to(_feet[planted].origin))
	planted_ticks += 1
	if turn_time < turn_span: return
	_lead = planted
	turn_time = 0.
	if absf(turn_angle)<.23:
		turn_time = IDLE
		body._begin_blend(.15)

# The pivot owns one finite turn at a time. A planted boot retains its
# world frame while the other steps towards the new facing.
func turn(body:CharacterBody3D,goal:float,dt:float) -> bool:
	var gap := wrapf(goal-body.rotation.y,-PI,PI)
	if turn_time < 0.:
		if absf(gap) < .44: return false
		turn_from = body.rotation.y
		turn_angle = gap
		turn_steps = clampi(ceili(absf(gap)/.78),2,4)
		turn_span = .31*turn_steps
		turn_time = 0.
		_step = -1
		_lead = 0 if gap>0. else 1
		for i in 2:
			var boot:Transform3D = body.actor.get_bone_global_pose(body.gait.legs[i].ankle)
			_feet[i] = body.global_transform*boot
			_home[i] = Transform3D(Basis(Vector3.UP,.14 if i==0 else -.07),
				Vector3(-.12 if i==0 else .12,Gait.ANKLE,.077 if i==0 else -.105))
		body._begin_blend(.11)
	_pace = 0.
	turn_time = minf(turn_time+dt,turn_span)
	body.rotation.y = turn_from+turn_angle*smoothstep(0.,turn_span,turn_time)
	return true

func footwork(body:CharacterBody3D) -> void:
	var progress := turn_time/turn_span*turn_steps
	var step := mini(floori(progress),turn_steps-1)
	var lifting := (_lead+step)%2
	var u := clampf(progress-step,0.,1.)
	if _step != step:
		_start[lifting] = _feet[lifting]
		var until := minf(1.,float(step+1.6)/turn_steps)
		var heading := turn_from+turn_angle*smoothstep(0.,1.,until)
		var pivot := Transform3D(Basis(Vector3.UP,heading),body.global_position)
		_plants[lifting] = pivot*_home[lifting]
		_step = step
	_feet[lifting] = _start[lifting].interpolate_with(_plants[lifting],smoothstep(.05,.96,u))
	var lift := sin(PI*u)
	_feet[lifting].origin.y += (.04 if lifting==0 else .068)*lift*lift
	var pelvis:Transform3D = body.actor.get_bone_pose(body.gait.joints.Pelvis)
	pelvis.origin.y = .904-.035*lift
	pelvis.origin.x = (.032 if lifting==0 else -.032)*lift
	var local := body.global_transform.affine_inverse()
	body.actor.set_bone_pose(body.gait.joints.Pelvis,pelvis)
	for i in 2: _plants_for_leg(body,i,local*_feet[i],pelvis)
	var planted := 1-lifting
	var actual:Transform3D = body.global_transform*body.actor.get_bone_global_pose(body.gait.legs[planted].ankle)
	turn_slip = maxf(turn_slip,actual.origin.distance_to(_feet[planted].origin))
	planted_ticks += 1
	if turn_time >= turn_span:
		turn_time = IDLE
		body._begin_blend(.16)

func _plants_for_leg(body:CharacterBody3D,index:int,target:Transform3D,pelvis:Transform3D) -> void:
	var motion:Gait = body.gait
	var leg := motion.legs[index]
	leg.socket = pelvis.basis*motion.rest[leg.hip].origin
	leg.foot = target.origin
	leg.boot = target.basis
	leg.roll = 0.
	motion._leg(leg,pelvis.basis,pelvis.origin,0.,0.)

# A long approach favours the hook. Waiting inside his reach invites
# a two-hand catch. Never roll the choice again during windup.
func commit(body:CharacterBody3D) -> void:
	kind = CLUTCH if body.distance < .93 or _last==SWIPE else SWIPE
	if _last==CLUTCH:
		kind = CLUTCH if _repeat<2 and rng.randf()<.24 else SWIPE
	if body.injury and body.injury.arms: kind = SWIPE
	_repeat = _repeat+1 if kind==_last else 1
	_last = kind
	caught = false
	bit = false
	windup = rng.randf_range(.71,.91) if kind==CLUTCH else rng.randf_range(.585,.77)
	if body.gait.resistant: windup += .14
	stop()
	for i in 2:
		var leg = body.gait.legs[i]
		var here:Transform3D = body.actor.get_bone_global_pose(leg.ankle)
		_start[i] = here
		_plants[i] = Transform3D(Basis(Vector3.UP,-leg.s*.135),
			Vector3(.151*leg.s,Gait.ANKLE,-.268 if i else .118))

func _touch(body:CharacterBody3D,bone:int,radius:float) -> bool:
	var target:CharacterBody3D = body.player
	var origin:Vector3 = body.actor.global_transform*body.actor.get_bone_global_pose(bone).origin
	var point := target.global_position
	point.y += clampf(origin.y-point.y,.34,target.capsule.shape.height-.34)
	var to_player:Vector3 = target.global_position-body.global_position
	return origin.distance_squared_to(point) <= radius*radius and body.distance<1.23 \
		and -body.global_basis.z.dot(to_player.normalized())>.76 \
		and body._clear(body.global_position+Vector3.UP*1.22,point) and body._clear(origin,point)

func _grip(body:CharacterBody3D) -> bool:
	return _touch(body,body.gait.joints.Hand_R,.53) and _touch(body,body.gait.joints.Hand_L,.53)

func attack_pose(body:CharacterBody3D,dt:float) -> void:
	var a:float = body.attack
	var grab := kind==CLUTCH
	var after := a-windup
	# Draw the elbow back for most of the windup, then drive through.
	var drive := .31 if body.gait.resistant else .247
	var mark := .38*minf(1.,a/(windup-drive))+.34*clampf((after+drive)/drive,0.,1.)
	var hold := .52 if grab else 0.
	mark += maxf(0.,after-hold)
	var t := (8.78 if grab else 5.86)+minf(mark,1.64)
	body.strike.pose_at(t,Route.path(t).inverse())
	if body.injury and body.injury.arms: body.injury.arms_pose(body.gait,body.age,true)
	body._blend(dt)
	var rig:Skeleton3D = body.actor
	var j:Dictionary = body.gait.joints
	var hips := rig.get_bone_pose(j.Pelvis)
	var sink := Gait.pulse(a,.24,windup-.23,windup+.1)
	var bite := Gait.pulse(after-.075,.32,.396,.68) if caught else 0.
	hips.origin.y -= (.018 if body.gait.upright_build else .046)*sink+.084*bite
	hips.origin.z -= .145*bite
	if body.injury and body.injury.arms==3:
		hips.origin.z -= .19*sink
		rig.set_bone_pose_rotation(j.Neck,Quaternion(Vector3.RIGHT,-.31*sink))
	rig.set_bone_pose(j.Pelvis,hips)
	# Finish the brace in two beats. The hips can move through impact
	# without dragging the boots along the baked film trajectory.
	for i in 2:
		var u := smoothstep(.015 if i else .204,.235 if i else .43,a)
		var boot := _start[i].interpolate_with(_plants[i],u)
		boot.origin.y += .046*sin(PI*u)
		_plants_for_leg(body,i,boot,hips)
	if bite>0.:
		for id in [j.Lumbar,j.Spine,j.Neck,j.Head]:
			var angle := -.145 if id==j.Lumbar or id==j.Spine else (-.22 if id==j.Head else .16)
			rig.set_bone_pose_rotation(id,rig.get_bone_pose_rotation(id)*Quaternion(Vector3.RIGHT,angle*bite))
	body.state = body.ATTACK
	if a >= windup and a-dt < windup:
		if grab:
			clutches += 1
			caught = _grip(body)
			body.message("Break away or hit A!" if caught else "Grab missed")
			if not caught: dodges += 1
		else:
			swipes += 1
			body._contact()
	if caught and not bit:
		if not _grip(body):
			caught = false
			dodges += 1
			body.message("Broke free")
		elif after >= BITE_DELAY:
			bit = true
			if _touch(body,j.Head,.485):
				var damage := 36 if body.gait.upright_build else 18
				body.player_hp = maxi(0,body.player_hp-damage)
				body.player_flash = .37
				bites += 1
				body.message("Bite   -%d HP" % damage)
			else:
				dodges += 1
				body.message("Bite missed")
	if after>=hold+.89:
		body.attack = IDLE
		body.recovery = rng.randf_range(.34,.75)
		if body.gait.resistant: body.recovery += .08 if body.gait.upright_build else .23
		body._begin_blend(.32)
		caught = false
