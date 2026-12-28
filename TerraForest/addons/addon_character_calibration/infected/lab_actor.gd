# SPDX-License-Identifier: 0BSD
# One transient yard opponent. No save, population or world-combat hooks.
extends CharacterBody3D

const Civilian = preload("infected_a.gd")
const Gait = preload("struggle.gd")
const Strike = preload("actions.gd")
const Route = preload("encounter.gd")
const Marks = preload("impact_score.gd")
const Pressure = preload("pressure.gd")
const Injury = preload("injury.gd")
const Impact = preload("impact.gd")
const Physical = preload("impact_body.gd")
var impact:Impact
var voice
var ragdoll:Physical
var _ragdoll_mask_before := false
var injury:Injury
var collider:CollisionShape3D
var pressure:Pressure
const START := Vector3(-2.6,.004,13.6)
const PLAYER := Vector3(-2.6,0.,6.)
const REACH := 1.03
const HAND_REACH := 1.16
const TOOL_REACH := 1.57
const NOTICE := 8.5
const CONTACT := .72
const SWING := 1.64
const LAYER := 17
const STATES := ["Unaware","Noticed you","Turning","Dragging","Limping chase","Attacking","Hit","Staggered","Falling","Dead","Lost sight","Waiting for route","Player down","Limping","Legs buckling","Crawling","Ankle bite"]
enum { WAIT, ALERT, TURN, DRAG, CHASE, ATTACK, HIT, STAGGER, FALL, DEAD, LOST, BLOCKED, DOWN, LIMP, BUCKLE, CRAWL, LOW_BITE }
# All player melee routes share this margin. Leave the enemy's REACH alone.
var player_reach_bonus := .24
var shared_melee := true
var state := WAIT
var hp := 100
var player_hp := 100
var distance := 0.
var age := 0.
var travelled := 0.
var speed := 0.
var _retreat := Vector3.ZERO
var _retreat_time := 0.
var alert := -1.
var attack := -1.
var recovery := 0.
var light_age := 10.
var heavy_age := 10.
var falling := -1.
var forward_fall := false
var lost := 0.
var route_state := "idle"
var work := 0
var max_work := 0
var probes := 0
var guards := 0
var contacts := 0
var attempts := 0
var hit_flash := 0.
var player_flash := 0.
var note := ""
var _timer := 0.
var _mask_before := false
var _swing_seen := false
var _tool_seen := false
var _strain := 0
var _last_blow := -10.
var _start_pose:Array[Transform3D]
var _mix_age := 1.
var _mix_length := 0.
var _nav:Node3D
var _motor:RefCounted
var player:CharacterBody3D
var actor:Skeleton3D
var gait:Gait
var strike:Strike
var _ray := PhysicsRayQueryParameters3D.create(Vector3.ZERO,Vector3.ZERO,1)

func setup(target:CharacterBody3D,seed_value:=417,classic:=false,resistant:=true,upright:=true) -> bool:
	if not ClassDB.class_exists("NativeActorNavigator") or not ClassDB.class_exists("NativePlayerMovement"):
		return false
	var source := Civilian.new()
	if source.build(): actor = source.instantiate_actor()
	source.free()
	if not actor: return false
	add_child(actor)
	_nav = ClassDB.instantiate("NativeActorNavigator")
	add_child(_nav)
	if not _nav.configure(1): return false
	_motor = ClassDB.instantiate("NativePlayerMovement")
	_motor.set_step_radius(.24)
	collider = CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = .24
	shape.height = 1.74
	collider.shape = shape
	collider.position.y = .87
	add_child(collider)
	floor_snap_length = .18
	floor_max_angle = PI*.25
	player = target
	_mask_before = player.get_collision_mask_value(LAYER)
	_ragdoll_mask_before = player.get_collision_mask_value(19)
	_nav.set_exclusions([get_rid(),player.get_rid()])
	_ray.exclude = [get_rid(),player.get_rid()]
	_start_pose.resize(actor.get_bone_count())
	gait = Gait.new(actor)
	if not classic:
		pressure = Pressure.new(seed_value)
		gait.weighted = true
		if "--zombie-unhurt" not in OS.get_cmdline_user_args():
			injury = Injury.new()
			if "--zombie-authored" not in OS.get_cmdline_user_args(): impact = Impact.new()
	gait.resistant = resistant and impact!=null
	strike = Strike.new(actor)
	gait.upright_build = gait.resistant and upright
	if gait.upright_build:
		# Both drivers have their own joint offsets. Keep the survivor's
		# bind, collision profile, leg lengths and floor targets unchanged.
		for driver in [gait,strike]:
			for id in [gait.joints.Lumbar,gait.joints.Spine,gait.joints.Chest]:
				driver.rest[id].origin.y += .012
			for leg in gait.legs:
				driver.rest[leg.clavicle].origin.x += .027*leg.s
	restart()
	return true

func restart() -> void:
	if voice:voice.reset()
	_retreat = Vector3.ZERO
	_retreat_time = 0.
	_clear_physics()
	if impact: impact.reset()
	if pressure: pressure.reset()
	if injury: injury.reset(collider,gait)
	floor_max_angle = PI*.25
	_nav.clear()
	_nav.set_exclusions([get_rid(),player.get_rid()])
	state = WAIT
	hp = 100
	player_hp = 100
	player.set_collision_mask_value(LAYER,true)
	collision_layer = 1 << (LAYER-1)
	collision_mask = 1 | player.collision_layer
	velocity = Vector3.ZERO
	position = START
	rotation.y = -1.97
	reset_physics_interpolation()
	speed = 0.
	alert = -1.
	attack = -1.
	falling = -1.
	recovery = 0.
	lost = 0.
	age = 0.
	travelled = 0.
	heavy_age = 10.
	light_age = 10.
	hit_flash = 0.
	player_flash = 0.
	attempts = 0
	contacts = 0
	probes = 0
	guards = 0
	max_work = 0
	work = 0
	route_state = "idle"
	note = ""
	_timer = 0.
	_mix_age = 1.
	gait.physical_hits = impact!=null
	_swing_seen = false
	_tool_seen = false
	_strain = 0
	_last_blow = -10.
	gait.fall.active = false
	gait.upright(0.,true,0.,10.,10.)
	distance = global_position.distance_to(player.global_position)

func _clear_physics() -> void:
	if ragdoll:
		ragdoll.free()
		ragdoll = null
		if is_instance_valid(player): player.set_collision_mask_value(19,_ragdoll_mask_before)

func release() -> void:
	if voice:voice.stop()
	_clear_physics()
	if is_instance_valid(player): player.set_collision_mask_value(LAYER,_mask_before)
	collision_layer = 0
	collision_mask = 0
	hide()
	queue_free()

func message(text:String) -> void:
	note = text
	_timer = .65

func _clear(a:Vector3,b:Vector3) -> bool:
	probes += 1
	_ray.from = a
	_ray.to = b
	return get_world_3d().direct_space_state.intersect_ray(_ray).is_empty()

func _begin_blend(seconds:float) -> void:
	for i in _start_pose.size(): _start_pose[i] = actor.get_bone_pose(i)
	_mix_age = 0.
	_mix_length = seconds

func _blend(dt:float) -> void:
	if _mix_age >= _mix_length: return
	_mix_age += dt
	var u := smoothstep(0.,_mix_length,_mix_age)
	for i in _start_pose.size():
		actor.set_bone_pose(i,_start_pose[i].interpolate_with(actor.get_bone_pose(i),u))

# Real strikes can hurt without taking control away from the attack.
# A held grab, a failed limb or a grounded bite always gives an opening.
func melee_hit(bone:int,point:Vector3,force:Vector3,side:float,heavy:bool,limb:bool,failed:=false) -> void:
	var head:bool = bone==gait.joints.Head
	var damage := (24 if heavy else 6) if limb else (34 if heavy else 10)
	if head: damage = 50 if heavy else 16
	if gait.upright_build:
		damage = (21 if heavy else 5) if limb else (26 if heavy else 7)
		if head: damage = 42 if heavy else 12
	if age-_last_blow>.9: _strain = 0
	_last_blow = age
	_strain += 2 if head else 1
	var stagger := heavy or _strain>=(4 if gait.upright_build else 3)
	# Follow-up blows still damage and rotate the struck part without
	# looping the same stagger. A disabled limb still interrupts.
	if gait.upright_build and heavy_age<1.46:
		stagger = false
		_strain = 0
	var keep_moving:bool = not (stagger or failed or pressure.caught or injury.down>=0.)
	if not keep_moving: _strain = 0
	receive(damage,stagger,side,bone,point,force,keep_moving)

func receive(amount:int,heavy:bool,side:=0.,bone:=-1,point:=Vector3.ZERO,force:=Vector3.ZERO,keep_moving:=false) -> void:
	if hp <= 0 or player_hp <= 0: return
	if impact:
		if bone<0:
			bone = gait.joints.Chest
			point = actor.global_transform*(actor.get_bone_global_pose(bone).origin+Vector3(.13*side,0.,-.12))
		if force.is_zero_approx():
			var aim := (point-player.global_position-Vector3.UP*1.35).normalized()
			force = impact.strike(player,aim,heavy)
		impact.begin(self,bone,point,force)
	if pressure:
		pressure.caught = false
		gait.impact_side = side if absf(side)>.05 else (-1. if pressure.rng.randf()<.5 else 1.)
	hp = maxi(0,hp-amount)
	if voice:voice.react(self,amount,bone==gait.joints.Head)
	hit_flash = .22
	if hp == 0:
		forward_fall = speed > 1.05
		var carry := velocity.slide(Vector3.UP).limit_length(speed)
		if not impact and injury and injury.down>=0.:
			_begin_blend(.51)
		elif not impact: gait.fall.begin(gait)
		falling = 0.
		state = FALL
		attack = -1.
		speed = 0.
		velocity = Vector3.ZERO
		collision_layer = 0
		collision_mask = 0
		player.set_collision_mask_value(LAYER,_mask_before)
		_nav.clear()
		if impact:
			player.set_collision_mask_value(19,true)
			ragdoll = Physical.new()
			add_child(ragdoll)
			ragdoll.begin(gait,carry,bone,point,force)
		message("Fatal hit")
		return
	if keep_moving:
		alert = maxf(alert,.001)
		if attack<0. and heavy_age>=1.46: light_age = 0.
		message("Still attacking" if attack>=0. else "Hit")
		return
	_strain = 0
	if injury and injury.down>=0.:
		injury.flinch = 0.
		if injury.down>=Injury.DROP: _begin_blend(.11)
	else: _begin_blend(.083)
	alert = maxf(alert,.001)
	attack = -1.
	recovery = .48
	light_age = 10. if heavy else 0.
	heavy_age = 0. if heavy else 10.
	message("Heavy hit" if heavy else "Hit")

# Only one attempt per gesture, at the existing hand or tool contact mark.
func player_action(yard:Node,dt:float) -> void:
	var punch = yard._punch
	var tool = yard._motion
	if not punch.active or punch.elapsed < yard.Straight.CONTACT: _swing_seen = false
	if not tool.active or tool.elapsed < tool.contact: _tool_seen = false
	if player_hp <= 0: return
	if impact:
		var trial = yard.handling
		impact.windup(player,yard.character.look_pitch,punch.active or tool.active or (trial and trial.busy() and (trial.carrying or not trial.pushing)),dt)
	if punch.active and not _swing_seen and punch.elapsed >= yard.Straight.CONTACT:
		_swing_seen = true
		_regular_contact(yard,false)
	elif tool.active and not _tool_seen and tool.elapsed >= tool.contact:
		_tool_seen = true
		if tool.kind in [yard.Motion.Action.PUNCH,yard.Motion.Action.STRIKE]:
			_regular_contact(yard,tool.kind == yard.Motion.Action.STRIKE)

func _regular_contact(yard:Node,heavy:bool) -> void:
	var before := hp
	var item:int = yard._motion.item if heavy else 0
	var hit:int = yard.resolve_contact(item)
	if hit==yard.Contact.STONE or hit==yard.Contact.WOOD or hit==yard.Contact.SOIL:
		if heavy:
			yard._motion.resisted = true
			yard._motion.hard_stop = hit!=yard.Contact.SOIL and (hit==yard.Contact.STONE or item!=2)
			if yard.pick and yard.pick.mounted:
				yard.pick.response = hit
	elif hit==yard.Contact.FLESH and shared_melee and impact and (hp<before or impact.on_body):
		if not yard.handling or not yard.handling.regular:yard._prepare_melee()
		yard.handling.regular_hit(yard,item)
		if heavy and yard.pick and yard.pick.mounted:yard.pick.response = yard.pick.FLESH

func _player_reach(yard:Node,heavy:bool,study:bool) -> float:
	var limit := TOOL_REACH if heavy else HAND_REACH
	# The comparison restores the earlier B-only limits.
	if shared_melee or (study and yard.handling and yard.handling.style==2):
		limit += player_reach_bonus
	return limit

# Test the actual moving link that won the same ray as the work samples.
# Use the hand's work reach for a body at floor level. No health, injury,
# voice or death state changes on this path.
func strike_body(yard:Node,hit:Dictionary,distance:float,aim:Vector3,heavy:bool) -> bool:
	if not impact or ragdoll.suspended or hit.is_empty():return false
	var part = hit.collider
	if not (part is Physical.Link) or part.get_parent()!=ragdoll:return false
	if heavy and distance>_player_reach(yard,true,false):return false
	var force := impact.strike(player,aim,heavy)
	var bone:int = part.joint_id
	ragdoll.push(bone,hit.position,force)
	impact.bone = bone
	impact.point = hit.position
	impact.impulse = force
	impact.on_body = true
	message("Body struck")
	return true

func melee_target(yard:Node,origin:Vector3,aim:Vector3,limit:float,heavy:bool,hand:float,hatchet:bool) -> bool:
	if player_hp<=0 or (hp<=0 and not ragdoll):return false
	var extent := minf(limit,_player_reach(yard,heavy,hand!=0. or hatchet))
	var force := impact.strike(player,aim,heavy) if impact else Vector3.ZERO
	if injury and injury.aimed_hit(self,origin,aim,extent,heavy,force): return true
	for bone in [gait.joints.Head,gait.joints.Chest,gait.joints.Pelvis]:
		var center := actor.global_transform*actor.get_bone_global_pose(bone).origin
		var along:float = (center-origin).dot(aim)
		if along <= 0. or along > extent: continue
		var radius := .24 if bone==gait.joints.Head else .32
		var pick:bool = heavy and (yard.character.held_item==1 or yard.long_axe) and yard.handling and yard.handling.style==2 and (not yard.character.third or (yard.axe_study and yard.long_axe and yard.moving_grip))
		var thrust:bool = heavy and yard.character.held_item==5 and yard.pick and yard.pick.mounted and yard.pick.shovel
		if (hand!=0. or hatchet or pick or thrust) and bone==gait.joints.Head:
			# Avoid counting contact under the jaw as a headshot.
			if (origin+aim*along).y<center.y-.11:continue
		var contact := origin+aim*along
		if heavy and not thrust:
			# Test the downward arc of the edge as it passes the aim line.
			# Keep the same lateral tolerance, reach and obstruction test.
			var down := player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)*Vector3.DOWN
			contact += down*clampf((center-contact).dot(down),-.04,.24)
		if center.distance_squared_to(contact) <= radius*radius and _clear(origin,center):
			var local := to_local(contact)
			if ragdoll:
				ragdoll.push(bone,contact,force)
				message("Body struck")
			else:
				if gait.resistant:
					melee_hit(bone,contact,force,hand if hand else signf(local.x),heavy,false)
					if hand and hp>0:impact.check_punch(hand,bone==gait.joints.Head)
				else: receive(50 if heavy else 25,heavy or hp==75,signf(local.x),bone,contact,force)
				if impact:
					var action := "Punch" if not heavy else ("Long axe" if yard.long_axe else ("Hatchet" if yard.character.held_item==2 else "Swing"))
					message("%s   %s   %s" % [action,actor.get_bone_name(bone),note])
			return true
	return false

func try_shove(yard:Node,push:float) -> bool:
	if not pressure or not impact or hp<=0 or player_hp<=0 or injury.down>=0. or _retreat_time>0.:return false
	var chest := actor.global_transform*actor.get_bone_global_pose(gait.joints.Chest)
	var centre := chest*Vector3(0.,.065,-.045)
	var eye:Vector3 = player.global_position+Vector3.UP*yard.eye_actual
	var aim := -(player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)).z
	var along := (centre-eye).dot(aim)
	if along<=0. or along>_player_reach(yard,false,true) or centre.distance_to(eye+aim*along)>.34 or not _clear(eye,centre):return false
	var away := (global_position-player.global_position).slide(Vector3.UP).normalized()
	if away.dot(-player.global_basis.z)<.7:return false
	receive(0,false,1.,gait.joints.Chest,centre,away*32.)
	pressure.stop()
	recovery = .78
	_retreat = away*push
	_retreat_time = .47
	message("Shoved")
	return true

func _step_back(dt:float,offset:Vector3) -> void:
	var u := 1.-_retreat_time/.47
	_retreat_time = maxf(0.,_retreat_time-dt)
	var amount := smoothstep(0.,1.,1.-_retreat_time/.47)-smoothstep(0.,1.,u)
	var motion := _retreat*amount
	speed = 0.
	velocity = Vector3.ZERO
	if _route(dt,0,true,offset).is_zero_approx():
		_retreat_time = 0.
		return
	guards += 1
	if not _nav.guard_motion(1,motion.normalized(),motion.length()):
		_retreat_time = 0.
		return
	var prior := global_position
	velocity = motion/dt+Vector3.DOWN*.16
	_motor.move_grounded(self,dt)
	var distance_back := (global_position-prior).slide(Vector3.UP).length()
	# Reverse the supporting step without advancing the chase threshold.
	travelled -= distance_back
	speed = distance_back/dt

func _contact() -> void:
	attempts += 1
	var delta := player.global_position-global_position
	var bone:int = gait.joints.Hand_R
	if injury and injury.arms==2: bone = gait.joints.Hand_L
	if injury and injury.arms==3: bone = gait.joints.Head
	var hand := actor.global_transform*actor.get_bone_global_pose(bone).origin
	var body_height:float = player.capsule.shape.height
	var point := player.global_position+Vector3.UP*clampf(hand.y-player.global_position.y,.34,body_height-.34)
	var reach := .405 if bone==gait.joints.Head else .52
	if distance > 1.25 or -global_basis.z.dot(delta.normalized()) < .68 or hand.distance_to(point) > reach \
			or not _clear(global_position+Vector3.UP*1.28,point) or not _clear(hand,point):
		message("Bite missed" if bone==gait.joints.Head else "Swipe missed")
		return
	contacts += 1
	var damage := 22 if gait.upright_build else 10
	player_hp = maxi(0,player_hp-damage)
	player_flash = .31
	message("You took %d damage" % damage)

# The native navigator validates the finite yard floor. An out-of-bounds
# query, missing route or failed motion guard gives no movement permission.
func _ready_floor(box:AABB) -> bool:
	return box.position.x >= -20. and box.end.x <= 20. and box.position.z >= -15. and box.end.z <= 18.

func _visible_target(eye:float) -> bool:
	var in_lane := absf(player.position.x+1.3)<3.86 and player.position.z>2. and player.position.z<17.
	return in_lane and absf(player.position.y)<=.36 and distance<=11. and _clear(global_position+Vector3.UP*eye,
		player.global_position+Vector3.UP*(.83 if player.duck else 1.28))

func _route(dt:float,profile:int,near:bool,offset:Vector3) -> Vector3:
	if not _nav.set_agent(1,global_position,player.global_position,profile,true): return Vector3.ZERO
	var budget:Dictionary = _nav.advance(dt,_ready_floor,Callable())
	work += int(budget.route_work)
	max_work = maxi(max_work,budget.route_work)
	route_state = _nav.state(1)
	if route_state not in ["following","planning","arrived"]: return Vector3.ZERO
	if near: return offset
	var waypoint:Vector3 = _nav.steering_target(1)-global_position
	waypoint.y = 0.
	return waypoint

func _approach(dt:float,offset:Vector3,can_see:bool) -> void:
	if not can_see:
		if pressure: pressure.stop()
		lost += dt
		state = LOST
		speed = 0.
		if lost >= 1.:
			alert = -1.
			_nav.clear()
		return
	lost = 0.
	if alert < 0. and distance <= NOTICE: alert = 0.
	if alert < 0.:
		state = WAIT
		return
	alert += dt
	var curving := pressure != null and pressure.moving_turns
	if alert < (.10 if curving else .46):
		state = ALERT
		return
	var near := distance <= (.77 if injury and injury.arms==3 else REACH)
	var heading := offset
	var route_ready := near
	var circle := curving and near and -global_basis.z.dot(offset) < .99*distance
	if not near or circle:
		var waypoint := _route(dt,0,near,offset)
		route_ready = waypoint.length_squared()>.0001
		if route_ready: heading = waypoint
	if heading.length_squared() < .00001: return
	var target_yaw := atan2(-heading.x,-heading.z)
	speed = 0.
	if not curving:
		if pressure and pressure.turn(self,target_yaw,dt):
			state = TURN
			return
		rotation.y = rotate_toward(rotation.y,target_yaw,dt*(2.08 if alert < 1.45 else 3.65))
		if -global_basis.z.dot(heading.normalized()) < (.99 if near else .91):
			state = TURN
			return
	if near and not circle:
		if curving and pressure.turn_time >= 0.:
			pressure.stop()
			_begin_blend(.15)
		state = DRAG
		if recovery <= 0. and heavy_age>1.47 and (gait.resistant or light_age>.83):
			if pressure: pressure.commit(self)
			_begin_blend(.21)
			attack = 0.
		return
	if not route_ready:
		if pressure: pressure.stop()
		state = BLOCKED
		return
	var pace := smoothstep(1.13,1.88,travelled)
	var check_speed := 1.-.55*Gait.pulse(light_age,.16,.27,.68)-.87*Gait.pulse(heavy_age,.26,.64,1.36)
	if gait.resistant:
		check_speed = 1.-.13*Gait.pulse(light_age,.16,.21,.53)-.57*Gait.pulse(heavy_age,.24,.49,1.27)
	var wanted := pressure.advance_speed(travelled,distance,pace,check_speed,dt,gait.resistant) if pressure else lerpf(.70,Marks.PACE,pace)*check_speed
	if gait.bad_leg!=0.:
		var limit := injury.speed_factor(travelled,gait.bad_leg)*(.78 if gait.resistant else 1.)
		wanted = minf(wanted,limit*check_speed)
	speed = minf(wanted,(distance-(.70 if injury and injury.arms==3 else .93))/dt)
	var direction := heading.normalized()
	var gap := wrapf(target_yaw-rotation.y,-PI,PI)
	if curving:
		# Keep some forward momentum as the hips catch up. Inside reach
		# step around the player instead of pressing into their capsule.
		var bend := signf(gap)*PI*.5 if circle else clampf(gap*.56,-1.44,1.44)
		direction = direction.rotated(Vector3.UP,-bend)
		speed = minf(wanted,.48) if circle else minf(speed,lerpf(3.4,.85,smoothstep(.22,1.52,absf(gap))))
	guards += 1
	if not _nav.guard_motion(1,direction,speed*dt):
		if pressure: pressure.stop()
		speed = 0.
		state = BLOCKED
		return
	state = CHASE if pace > .15 else DRAG
	if gait.bad_leg!=0.: state = LIMP
	if curving:
		if absf(gap)>.31 or circle or pressure.turn_time>=0.:
			state = TURN
			pressure.start_step(self,gap)
		var rate := lerpf(1.65,3.54,smoothstep(.07,.58,absf(gap)))
		if gait.resistant: rate *= .87
		rotation.y = rotate_toward(rotation.y,target_yaw,dt*rate)
	velocity = direction*speed
	velocity.y = -.16
	var prior := global_position
	_motor.move_grounded(self,dt)
	var step := global_position-prior
	step.y = 0.
	travelled += step.length()
	speed = step.length()/dt
	if curving and state==TURN:
		pressure.advance_step(self,step/dt,gap,dt)

func tick(dt:float) -> void:
	age += dt
	_timer -= dt
	if _timer <= 0.: note = ""
	player_flash = maxf(0.,player_flash-dt)
	hit_flash = maxf(0.,hit_flash-dt)
	var location:Vector3 = ragdoll.links[0].global_position if ragdoll else global_position
	var delta := player.global_position-location
	delta.y = 0.
	distance = delta.length()
	if hp <= 0:
		if ragdoll:
			falling += dt
			ragdoll.follow()
			if falling>=1.82: state = DEAD
			return
		if state != DEAD:
			falling += dt
			if injury and injury.down>=Injury.DROP:
				if _mix_age<_mix_length:
					injury.crawl_pose(gait,age,-1.,true)
					_blend(dt)
			elif injury and injury.down>=0.:
				injury.fall_step(self,dt)
				if injury.down>=Injury.DROP: _begin_blend(.51)
				state = FALL
			else: gait.fall.pose(gait,falling,forward_fall)
			if falling >= 1.82: state = DEAD
		return
	if player_hp<=0 and attack<0.:
		state = DOWN
		return
	light_age += dt
	heavy_age += dt
	recovery -= dt
	if injury and injury.down>=0.:
		injury.crawl_tick(self,dt,delta)
		if impact and injury.down>=Injury.RISE: impact.apply(gait,dt)
		return
	if _retreat_time>0.:
		_step_back(dt,delta)
	elif attack < 0.:
		_approach(dt,delta,_visible_target(1.49))
	if attack >= 0.:
		var last := attack
		attack += dt
		if pressure:
			pressure.attack_pose(self,dt)
			if gait.resistant: impact.apply(gait,dt)
			if impact: impact.fit_reach(self)
			return
		var t := 5.86+minf(attack,SWING)
		strike.pose_at(t,Route.path(t).inverse())
		_blend(dt)
		state = ATTACK
		if last < CONTACT and attack >= CONTACT: _contact()
		if attack >= SWING:
			attack = -1.
			recovery = .62
			_begin_blend(.27)
		return
	var curved := pressure != null and pressure.moving_turns
	var stepping := curved and pressure.turn_time>=0.
	if curved:
		var lead := 0.
		if alert>=0. and state!=LOST and heavy_age>=1.46 and light_age>=.71:
			lead = clampf(wrapf(atan2(-delta.x,-delta.z)-rotation.y,-PI,PI),-.98,.98)*smoothstep(0.,.20,alert)
		pressure.gaze = move_toward(pressure.gaze,lead,dt*6.4)
		gait.upright(age,true,travelled,light_age,heavy_age,stepping,pressure.weight_shift,pressure.gaze)
	else:
		gait.upright(age,true,travelled,light_age,heavy_age)
	if heavy_age<1.46: state = STAGGER
	elif light_age<.71: state = HIT
	elif not curved and state in [WAIT,ALERT,TURN,LOST]:
		var look := clampf(wrapf(atan2(-delta.x,-delta.z)-rotation.y,-PI,PI),-.87,.87)*smoothstep(.01,.32,alert)
		var head:int = gait.joints.Head
		actor.set_bone_pose_rotation(head,Quaternion(Vector3.UP,look)*actor.get_bone_pose_rotation(head))
		if state==TURN and not pressure:
			var step := sin(TAU*(alert-.46)/.51)
			for leg in gait.legs:
				var lift := maxf(0.,step*leg.s)
				leg.foot.y += .059*lift
				gait._leg(leg,actor.get_bone_pose(gait.joints.Pelvis).basis,actor.get_bone_pose(gait.joints.Pelvis).origin,0.,0.)
	if injury and injury.arms: injury.arms_pose(gait,age)
	if not stepping: _blend(dt)
	if impact: impact.apply(gait,dt)
	if pressure and pressure.turn_time>=0.:
		if stepping: pressure.finish_step(self)
		else: pressure.footwork(self)
	if impact and distance<1.6: impact.fit_reach(self)
