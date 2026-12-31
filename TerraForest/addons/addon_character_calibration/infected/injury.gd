# SPDX-License-Identifier: 0BSD
# Original injury, pull and ankle bite poses CC0-1.0.
extends RefCounted

const Gait = preload("struggle.gd")
const DROP := .96
const RISE := 1.38
const STRIKE := .54
const REACH := 1.035
const BITE_DAMAGE := 16
const BITE_DURATION := 1.07
const BITE_RECOVERY := .57
const STAGGER_WAIT := 1.46
enum { IGNORE, BRUISE, DISABLE, LIMP, BUCKLE }
var strain:=0
var last_blow:=-10.
var arms := 0
var leg_hits := 0
var bruises := 0
var down := -1.
var pulled := 0.
var phase := 0.
var bites := 0
var attempts := 0
var flinch := 10.
var planted := 0.
var shape:CollisionShape3D

func reset(collider:CollisionShape3D,motion:Gait) -> void:
	shape = collider
	strain=0
	last_blow=-10.
	motion.bad_leg = 0.
	arms = 0
	leg_hits = 0
	bruises = 0
	down = -1.
	pulled = 0.
	phase = 0.
	bites = 0
	attempts = 0
	flinch = 10.
	planted = 0.
	_capsule(0.)

func _capsule(u:float) -> void:
	var proxy := shape.shape as CapsuleShape3D
	proxy.height = lerpf(1.74,1.20,u)
	shape.rotation.x = u*PI*.5
	shape.position = Vector3(0.,proxy.radius+(proxy.height*.5-proxy.radius)*cos(shape.rotation.x),-.015*u)

# Classify before the host applies damage. Only commit the result for a
# surviving, accepted hit. This keeps both health systems independent.
func limb_result(arm:bool,right:bool,heavy:bool,grounded:bool)->int:
	var flag:=1<<(int(right)+(0 if arm else 2))
	if (arm and (arms&flag)!=0) or (not arm and grounded):return IGNORE
	if not heavy and (bruises&flag)==0:return BRUISE
	if arm:return DISABLE
	return LIMP if leg_hits==0 else BUCKLE

func apply_limb(result:int,motion:Gait,arm:bool,right:bool)->void:
	if result==IGNORE:return
	var flag:=1<<(int(right)+(0 if arm else 2))
	if result==BRUISE:
		bruises|=flag
		return
	bruises&=~flag
	if result==DISABLE:arms|=flag
	else:
		leg_hits+=1
		if result==LIMP:motion.bad_leg=1. if right else -1.
		else:down=0.

func record_blow(t:float,head:bool,heavy:bool,upright:bool,since_stagger:float,interrupt:bool)->bool:
	if t-last_blow>.9:strain=0
	last_blow=t
	strain+=2 if head else 1
	var stagger:=heavy or strain>=(4 if upright else 3)
	if upright and since_stagger<STAGGER_WAIT:
		strain=0
		stagger=false
	if stagger or interrupt:strain=0
	return stagger

func hit(body:CharacterBody3D,arm:bool,right:bool,amount:int,heavy:bool,bone:=-1,point:=Vector3.ZERO,force:=Vector3.ZERO) -> void:
	if body.hp<=0 or body.player_hp<=0: return
	if bone<0:
		var segment:Gait.Leg = body.gait.legs[int(right)]
		bone = segment.upper if arm else segment.knee
		point = body.actor.global_transform*body.actor.get_bone_global_pose(bone).origin
	var side := 1. if right else -1.
	var physical:bool=body.gait.resistant and not force.is_zero_approx()
	var result:=limb_result(arm,right,heavy or not physical,down>=0.)
	if physical:body.melee_hit(bone,point,force,side,heavy,true,result>=DISABLE)
	else:body.receive(amount,heavy,side,bone,point,force)
	if body.hp<=0 or result==IGNORE:return
	apply_limb(result,body.gait,arm,right)
	if result==BRUISE:
		body.message(("Right" if right else "Left")+(" arm bruised" if arm else " leg bruised"))
		return
	if result==LIMP:body._begin_blend(.20)
	if result==BUCKLE:
		body.state = body.BUCKLE
		if body.impact: body.impact.elapsed = 1.
		body.gait.fall.begin(body.gait)
		body._nav.clear()
		body.route_state = "idle"
		body.pressure.stop()
		body.speed = 0.
		body.velocity = Vector3.ZERO
		body.message("Legs gave way")
		return
	body.message(("Right" if right else "Left")+(" arm disabled" if arm else " leg injured"))

# Aim at the actual upper/lower limb segments. Core hits retain the
# original punch and tool volumes. One gesture may hit just one target.
func aimed_hit(body:CharacterBody3D,origin:Vector3,aim:Vector3,extent:float,heavy:bool,force:=Vector3.ZERO) -> bool:
	var rig:Skeleton3D = body.actor
	var local := rig.global_transform.affine_inverse()
	var a := local*origin
	var b := local*(origin+aim*extent)
	var best := INF
	var point := Vector3.ZERO
	var arm := false
	var right := false
	var bone := -1
	var motion:Gait = body.gait
	for l in motion.legs:
		for upper in [true,false]:
			var p := rig.get_bone_global_pose(l.upper if upper else l.hip).origin
			var q := rig.get_bone_global_pose(l.elbow if upper else l.knee).origin
			var r := rig.get_bone_global_pose(l.hand if upper else l.ankle).origin
			for i in 2:
				var pair := Geometry3D.get_closest_points_between_segments(a,b,p if i==0 else q,q if i==0 else r)
				var gap := pair[0].distance_to(pair[1])
				if gap > (.094 if upper else .109): continue
				var score := a.distance_to(pair[0])+gap*1.6
				if score>=best: continue
				best = score
				point = pair[1]
				arm = upper
				right = l.s>0.
				bone = (l.upper if i==0 else l.elbow) if upper else (l.hip if i==0 else l.knee)
	if best==INF or not body._clear(origin,rig.global_transform*point): return false
	if body.ragdoll:
		body.ragdoll.push(bone,rig.global_transform*point,force)
		body.message("Body struck")
	else: hit(body,arm,right,24 if heavy else 12,heavy,bone,rig.global_transform*point,force)
	return true

# Leave an injured arm hanging from the shoulder. If the right arm is
# lost, transfer the swipe to the left before checking its actual wrist.
func arms_pose(motion:Gait,t:float,striking:=false) -> void:
	var rig:Skeleton3D = motion.rig
	var left := motion.legs[0]
	var right := motion.legs[1]
	if striking and arms==2:
		var mirror := Basis.FLIP_X
		var bones := [right.clavicle,right.upper,right.cap,right.elbow,right.twist,right.hand]
		var i := 0
		for id in [left.clavicle,left.upper,left.cap,left.elbow,left.twist,left.hand]:
			motion._joint(id,mirror*rig.get_bone_pose(bones[i]).basis*mirror)
			i += 1
	elif not striking and arms==2:
		var reach := Basis(Vector3.RIGHT,1.31+.17*sin(t*4.6))*Basis(Vector3.BACK,1.33)
		motion._joint(left.upper,reach)
		motion._joint(left.cap,Basis.IDENTITY.slerp(reach,.55))
		motion._joint(left.elbow,Basis(Vector3.UP,-.27))
	for i in 2:
		if (arms & (1<<i))==0: continue
		var l := motion.legs[i]
		var sag := .11*sin(5.3*t+l.s)+.06*sin(8.7*t)
		motion._joint(l.clavicle,Basis(Vector3.BACK,-.24*l.s))
		var hanging := Basis(Vector3.RIGHT,-.16+sag)*Basis(Vector3.BACK,-1.36*l.s)
		var upper := rig.get_bone_global_pose(l.clavicle).basis.transposed()*hanging
		motion._joint(l.upper,upper)
		motion._joint(l.cap,Basis.IDENTITY.slerp(upper,.55))
		motion._joint(l.elbow,Basis(Vector3.UP,l.s*(.31+.4*sag)))
		motion._joint(l.twist,Basis(Vector3.RIGHT,-.91))
		motion._joint(l.hand,Basis(Vector3.BACK,-.27*l.s))

func speed_factor(d:float,side:float) -> float:
	var u := fposmod(d/Gait.STRIDE+.25+(.45 if side<0. else 0.),1.)
	return .44+.61*Gait.pulse(u,.36,.73,1.)

func fall_pose(motion:Gait,t:float)->void:
	motion.fall.pose(motion,t,true,arms==2)
	# Keep the torso centred over the shrinking body.
	var hips:int = motion.joints.Pelvis
	var pos := motion.rig.get_bone_pose_position(hips)
	pos.z += .51*smoothstep(.24,.99,t)
	motion.rig.set_bone_pose_position(hips,pos)

func fall_step(body:CharacterBody3D,dt:float) -> void:
	down += dt
	_capsule(smoothstep(.24,.87,down))
	fall_pose(body.gait,down)
	if down>=DROP:
		body._begin_blend(RISE-DROP)
		body.state = body.CRAWL
		body.floor_max_angle = acos(.85)
		body.recovery = .5

func pull_speed() -> float:
	if arms==3: return 0.
	var u := fposmod(phase*(2. if arms==0 else 1.),1.)
	var effort := .26+.85*Gait.pulse(u,.33,.51,.89)
	return (.93 if arms==0 else .69)*effort

func crawl_tick(body:CharacterBody3D,dt:float,offset:Vector3) -> void:
	if down<DROP:
		fall_step(body,dt)
		return
	down += dt
	flinch += dt
	body.speed = 0.
	body.state = body.CRAWL
	if body.attack<0. and down>=RISE and flinch>.48:
		if not body._visible_target(.35):
			body.state = body.LOST
			body._nav.clear()
			body.route_state = "idle"
		elif body.distance<=REACH and -body.global_basis.z.dot(offset)>.89*body.distance:
			if body.recovery<=0.: body.attack = 0.
		elif arms!=3:
			_pull(body,dt,offset)
	if flinch<.48: body.state = body.HIT
	if body.attack>=0.:
		body.state = body.LOW_BITE
		body.attack += dt
	planted = move_toward(planted,1. if body.speed<.01 else 0.,dt*4.1)
	crawl_pose(body.gait,body.age,body.attack)
	body._blend(dt)
	if body.attack>=STRIKE and body.attack-dt<STRIKE:
		attempts += 1
		var jaw:Transform3D = body.actor.global_transform*body.actor.get_bone_global_pose(body.gait.joints.Head)
		var mouth := jaw*Vector3(0.,.052,-.106)
		var ankle:Vector3 = body.player.global_position+Vector3.UP*.29
		if body.distance<=1.12 and -body.global_basis.z.dot(offset)>.82*body.distance \
				and mouth.distance_to(ankle)<.36 and body._clear(mouth,ankle) \
				and body._clear(body.global_position+Vector3.UP*.32,ankle):
			var damage := BITE_DAMAGE if body.gait.upright_build else 12
			body.player_hp = maxi(0,body.player_hp-damage)
			body.player_flash = .31
			body.message("Ankle bite   -%d HP" % damage)
			bites += 1
		else: body.message("Bite missed")
	if body.attack>=BITE_DURATION:
		body.attack = -1.
		body.recovery = BITE_RECOVERY

func _pull(body:CharacterBody3D,dt:float,offset:Vector3) -> void:
	var near:bool = body.distance<=REACH
	var heading:Vector3 = body._route(dt,1,near,offset)
	if heading.length_squared()<.0001:
		body.state = body.BLOCKED
		return
	var yaw := atan2(-heading.x,-heading.z)
	var gap := angle_difference(body.rotation.y,yaw)
	var bend := signf(gap)*PI*.5 if near else clampf(gap*.52,-1.34,1.34)
	var direction := heading.normalized().rotated(Vector3.UP,-bend)
	var desired := pull_speed()*(1.-.56*smoothstep(.35,1.6,absf(gap)))
	body.guards += 1
	if not body._nav.guard_motion(1,direction,desired*dt):
		body.state = body.BLOCKED
		return
	body.rotation.y = rotate_toward(body.rotation.y,yaw,dt*1.72)
	var previous := body.global_position
	body.velocity = direction*desired+Vector3.DOWN*.16
	# Match the world's horizontal crawler. No stair step assist.
	body.move_and_slide()
	var advance := body.global_position-previous
	advance.y = 0.
	var distance := advance.length()
	body.speed = distance/dt
	body.travelled += distance
	pulled += distance
	phase = fposmod(phase+distance/(.69 if arms==0 else .44),1.)

func crawl_pose(motion:Gait,t:float,attack:float,dead:=false) -> void:
	var j:Dictionary = motion.joints
	var rig:Skeleton3D = motion.rig
	# Release the twisting effort on death, regardless of which part
	# of the pull was interrupted.
	var drive := -.77 if dead else sin(TAU*phase)
	var pulse := .16 if dead else cos(TAU*phase)
	var push := Gait.pulse(attack-.23,.30,.34,.64)
	var recoil := Gait.pulse(flinch,.09,.13,.51)
	var brace := Gait.pulse(attack,.16,.22,.46)
	var lift := .042*absf(drive)+.013*sin(t*3.)+.064*brace-.052*recoil-.032*push
	var sway := .038*drive
	var pelvis := Basis.from_euler(Vector3(-1.49,.104*drive,.058*pulse))
	var root := Vector3(sway,.154+.007*pulse,.055+.047*brace-.244*push+.052*recoil)
	var arch := .32+lift*2.35
	if dead:
		lift = 0.
		arch = -.04
		root.y = .146
	rig.set_bone_pose(j.Pelvis,Transform3D(pelvis,root))
	motion._joint(j.Lumbar,Basis.from_euler(Vector3(arch*.39,.094*pulse,.05*drive)))
	motion._joint(j.Spine,Basis.from_euler(Vector3(arch*.38,.10*pulse,.08*drive)))
	motion._joint(j.Chest,Basis.from_euler(Vector3(arch*.23,-.13*pulse,-.145*drive)))
	motion._joint(j.Neck,Basis.from_euler(Vector3(.46+lift,-.06*pulse,-.14)))
	motion._joint(j.Head,Basis.from_euler(Vector3(.42-.18*push,-.085*drive,-.10)))
	if dead:
		motion._joint(j.Neck,Basis.from_euler(Vector3(-.277,.51,-.14)))
		motion._joint(j.Head,Basis.from_euler(Vector3(.04,.77,-.08)))
	# Legs trail behind the hips. The injured side drags with a
	# splayed boot and a much smaller knee response.
	for l in motion.legs:
		var weak := l.s==motion.bad_leg
		var fold := (.004 if weak else .025)*(.5+.5*drive*l.s)
		var out := Basis(Vector3.UP,l.s*((.24 if weak else .115)+.035*pulse))
		var hip_y := root.y+(pelvis*motion.rest[l.hip].origin).y
		var knee_y := .082+fold
		var thigh := out*Basis(Vector3.RIGHT,-acos((hip_y-knee_y-.014)/.45))
		var shin := out*Basis(Vector3.RIGHT,-acos((knee_y-.14+.014)/.44))
		var boot := out*Basis(Vector3.RIGHT,-2.14)*Basis(Vector3.BACK,l.s*(.55 if weak else .29))
		motion._joint(l.hip,pelvis.transposed()*thigh)
		motion._joint(l.knee,thigh.transposed()*shin)
		motion._joint(l.ankle,shin.transposed()*boot)
		motion._joint(l.toe,Basis.IDENTITY)
	var chest := rig.get_bone_global_pose(j.Chest).basis
	for i in 2:
		var u := fposmod(phase+(.5 if i==1 and arms==0 else 0.),1.)
		var limp := (arms & (1<<i))!=0
		var swing := clampf((u-.56)/.44,0.,1.)
		var arc := sin(PI*swing)
		var sweep := u-smoothstep(0.,1.,swing)
		var target := Vector3((.264+.11*arc)*motion.legs[i].s,.065+.102*arc*arc,-.855+sweep*(.69 if arms==0 else .44))
		if limp or dead:
			target = Vector3(.35*motion.legs[i].s,.078 if dead and not limp else .072,-.09 if limp else -.63)
		else:
			# Set the weight down even if pursuit stopped halfway through
			# a pull. Reach for the ankle during the forward drive.
			var clutch := Gait.pulse(attack-.08,.30,.51,.85)
			var side:float = motion.legs[i].s
			target = target.lerp(Vector3(.26*side,.068,-.77),planted)
			target = target.lerp(Vector3(.136*side,.17,-.94),clutch)
		_arm(motion,motion.legs[i],chest,target,limp)

# Two-link solve from the moving shoulder. Keep the elbow above
# the slab and turn the palm along the floor at ground contact.
func _arm(motion:Gait,l:Gait.Leg,chest:Basis,target:Vector3,limp:bool) -> void:
	motion._joint(l.clavicle,Basis.IDENTITY)
	var shoulder := motion.rig.get_bone_global_pose(l.upper).origin
	var line := target-shoulder
	var axis := line.normalized()
	var length := clampf(line.length(),.10,.556)
	var along := (.30*.30-.26*.26+length*length)/(2.*length)
	var pole := Vector3(l.s,-.52,.47).slide(axis).normalized()
	var radius := sqrt(maxf(0.,.09-along*along))
	# The elbow lies on a circle around the shoulder-wrist axis.
	# Rotate around that circle to clear the slab, preserving both
	# bone lengths and the wrist target when the torso goes slack.
	var height := shoulder.y+axis.y*along
	if height+pole.y*radius<.082:
		var up := Vector3.UP.slide(axis)
		var y := clampf((.082-height)/maxf(.00001,radius*up.length()),-1.,1.)
		up = up.normalized()
		pole = up*y+pole.slide(up).normalized()*sqrt(maxf(0.,1.-y*y))
	var elbow := axis*along+pole*radius
	var upper := _frame(elbow,l.s)
	var fore := _frame(axis*length-elbow,l.s)
	var local := chest.transposed()*upper
	motion._joint(l.upper,local)
	motion._joint(l.cap,Basis.IDENTITY.slerp(local,.55))
	motion._joint(l.elbow,upper.transposed()*fore)
	motion._joint(l.twist,Basis.IDENTITY)
	var palm := Basis(Vector3.UP,l.s*(-1.09 if limp else 1.26))*Basis(Vector3.RIGHT,-1.57)
	motion._joint(l.hand,fore.transposed()*palm)

static func _frame(direction:Vector3,side:float) -> Basis:
	var x := direction.normalized()*side
	var z := x.cross(Vector3.UP).normalized()
	return Basis(x,z.cross(x),z)*Basis(Vector3.RIGHT,-1.57)
