# SPDX-License-Identifier: 0BSD
# In-place motion for Humanoid57. Original motion data CC0-1.0.
# All motor inputs are in metres, radians and seconds.
# No player, source mesh, per-part transforms or second animation clock.
extends RefCounted

const Profile = preload("humanoid_57.gd")
const CYCLE := 1.40
const ANKLE := .09
const TOE_PIVOT := -.14418
const HEEL_PIVOT := .0761
# Uniform cubic B-spline, 5% intervals. Each control gives forward progress
# in strides, sole clearance in metres and boot pitch in degrees. Pad across
# the wrap with unwrapped progress so position, speed and acceleration join.
const FOOT: Array[Vector3] = [
	Vector3(-.075,.018,13.),
	Vector3(-.016,.005,13.), Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3.ZERO, Vector3.ZERO, Vector3.ZERO, Vector3.ZERO,
	Vector3(0.,0.,-6.), Vector3(0.,0.,-12.), Vector3(0.,0.,-22.), Vector3(0.,0.,-33.),
	Vector3(.016,.010,-40.), Vector3(.075,.028,-39.), Vector3(.180,.046,-32.), Vector3(.327,.060,-21.),
	Vector3(.500,.066,-8.), Vector3(.673,.059,3.), Vector3(.820,.040,9.), Vector3(.925,.018,13.),
	Vector3(.984,.005,13.), Vector3(1.,0.,0.)
]
const SWING := [-.95, -.97, -.62, -.08, .55, .97, .92, .57, .06, -.55]
const FLEX := [18., 16., 16., 19., 24., 28., 27., 25., 23., 21.]

var rig:Profile
var joints:Dictionary
var rest:Array[Transform3D]
var legs:Array[Leg]
var time := 0.
var phase := .25
var amount := 0.
var direction := Vector3.FORWARD
var ready := 0.
var look := 0.
var _interval := 0.
var _previous := Vector4.ZERO
var _heading := Vector3.FORWARD
var _settling := false
var _epoch := -1
var ticks := 0

# Independent actor inputs. Targets are local to the moving actor and in
# metres. A caller without floor queries gets a flat plane at the origin.
var floor_y := Vector2.ZERO
var ground_up := Vector3.UP
var _previous_up := Vector3.UP
var _up := Vector3.UP
var tread := 0.
var left_step := Vector3.ZERO
var right_step := Vector3.ZERO
var step_drop := 0.
var step_beat := 0.
var step_side := 0.
var ascent := true
var ladder_frame := Transform3D.IDENTITY
var _last_floor := Vector2.ZERO
var _last_left := Vector3.ZERO
var _last_right := Vector3.ZERO
var _ladder := Transform3D.IDENTITY
var _last_ladder := Transform3D.IDENTITY
var _low := 0.
var _run := 0.
var _flight := 0.
var _impact := 0.
var _impact_time := 1.
var _landing := 0.
var _grounded := true
var _fall := 0.
var _surface := Vector4.ZERO
var _prior_surface := Vector4.ZERO
var _travel := Vector4.ZERO
var _prior_travel := Vector4.ZERO
var _stroke := 0.
var _last_stroke := 0.
var _last_terrain := Vector4.ZERO
var _terrain := Vector4.ZERO
var _left := Vector3.ZERO
var _right := Vector3.ZERO
var _height := Vector2.ZERO
var action_name := "Idle"
var sample_low := 0.
var sample_beat := 0.

func terrain(y:Vector2, mix:float, drop:float, beat:float, balance:float, left:Vector3, right:Vector3, up:bool) -> void:
	floor_y = y
	tread = mix
	step_drop = drop
	step_beat = beat
	step_side = balance
	left_step = left
	right_step = right
	ascent = up

class Leg:
	var s:float
	var hip:int
	var knee:int
	var ankle:int
	var toe:int
	var clavicle:int
	var upper:int
	var cap:int
	var elbow:int
	var twist:int
	var hand:int
	var thigh:Vector3
	var shin:Vector3
	var a:float
	var b:float
	var socket:Vector3
	var foot:Vector3
	var boot:Basis
	var roll:float
	var t:float
	var sole:Vector3

	func _init(profile:Profile, tag:String) -> void:
		s = -1. if tag=="_L" else 1.
		var j := profile.joints
		hip = j["Thigh"+tag]
		knee = j["Shin"+tag]
		ankle = j["Foot"+tag]
		toe = j["Toe"+tag]
		clavicle = j["Clavicle"+tag]
		upper = j["UpperArm"+tag]
		cap = j["Deltoid"+tag]
		elbow = j["Forearm"+tag]
		twist = j["Twist"+tag]
		hand = j["Hand"+tag]
		thigh = profile.get_bone_rest(knee).origin
		shin = profile.get_bone_rest(ankle).origin
		a = thigh.length()
		b = shin.length()
		thigh /= a
		shin /= b

func _init(profile:Profile) -> void:
	rig = profile
	joints = profile.joints
	for i in profile.get_bone_count(): rest.append(profile.get_bone_rest(i))
	for tag in Profile.SIDES: legs.append(Leg.new(profile,tag))

static func track(keys:Array,t:float) -> float:
	var u := t*keys.size()
	var k := floori(u)
	var value:float = keys[k]
	return cubic_interpolate(value,keys[(k+1)%keys.size()],keys[k-1],keys[(k+2)%keys.size()],u-k)

func advance(dt:float, velocity:Vector3, pitch:float, raised:bool, epoch:int,
		low:=0., grounded:=true, vertical:=0., water:=false, ladder:=false) -> void:
	velocity.y = 0.
	var speed := velocity.length()
	var moving := speed>.01
	var target := velocity/speed if moving else direction
	var cut := epoch!=_epoch
	var climbing := float(ladder)
	var swimming := float(water and not ladder)
	var flat := grounded and not ladder and not water
	var airborne := not grounded and not water and not ladder
	var run_target := smoothstep(1.7,3.8,speed)*(1.-low)
	var drive := smoothstep(.1,2.7,speed)
	if cut:
		_low = low
		_run = run_target
		_flight = float(airborne)
		_impact_time = 1.
		_grounded = not airborne
		_fall = 0.
		_stroke = 0.
		_travel = Vector4(climbing,swimming,drive,0.)
	_prior_surface = _surface
	_prior_travel = _travel
	_last_stroke = _stroke
	_last_terrain = _terrain
	_last_floor = _height
	_previous_up = _up
	_last_left = _left
	_last_right = _right
	_last_ladder = _ladder
	_low = move_toward(_low,low,dt*4.4)
	_run = move_toward(_run,run_target,dt*4.8)
	_flight = move_toward(_flight,float(airborne),dt*(8. if airborne else 16.))
	if flat and not _grounded:
		_landing = smoothstep(1.2,6.,_fall)
		_impact_time = 0.
	if airborne:_fall = maxf(_fall,-vertical)
	else:_fall = 0.
	_grounded = not airborne
	_impact_time += dt
	_impact = _landing*smoothstep(0.,.079,_impact_time)*(1.-smoothstep(.079,.335,_impact_time))
	_surface = Vector4(smoothstep(0.,1.,_low),_run,_flight,_impact)
	var next_climb := move_toward(_travel.x,climbing,dt*7.)
	# Let the recovery finish as the feet take the load on the bank.
	var next_swim := move_toward(_travel.y,swimming,dt*(4. if water else 2.7))
	_travel = Vector4(next_climb,next_swim,move_toward(_travel.z,drive,dt*2.7),
		move_toward(_travel.w,clampf(vertical/6.,-1.,1.),dt*10.))
	if next_swim>0.:_stroke += dt*lerpf(2.9,5.75,_travel.z)
	if ladder:
		_ladder = ladder_frame
		if _prior_travel.x==0.:_last_ladder = _ladder
	_terrain = Vector4(tread,step_drop,step_beat,step_side) if flat and tread>0. else Vector4.ZERO
	_height = floor_y if flat else Vector2.ZERO
	_up = ground_up if flat and tread<=0. and ground_up.y>.63 else Vector3.UP
	if _terrain.x>0.:
		_left = left_step
		_right = right_step
		if _last_terrain.x==0.:
			_last_left = _left
			_last_right = _right
	if cut:
		_prior_surface = _surface
		_prior_travel = _travel
		_last_ladder = _ladder
		_last_terrain = _terrain
		_last_floor = _height
		_previous_up = _up
		_last_left = _left
		_last_right = _right
	var stride := clampf(speed/lerpf(1.26,.75,_low),0.,1.)
	if cut:
		_epoch = epoch
		time = 0.
		amount = stride
		phase = .25
		direction = target
		look = clampf(pitch,-.68,.56)
		ready = float(raised)
	_interval = dt
	phase = fposmod(phase,1.)
	_previous = Vector4(phase,amount,look,ready)
	_heading = direction
	time += dt
	ticks += 1
	look = move_toward(look,clampf(pitch,-.68,.56),dt*2.7)
	ready = move_toward(ready,float(raised),dt*4.5)
	if not moving and amount>=.999:_settling = true
	if moving or amount==0.:_settling = false
	if moving:
		if amount==0.: direction = target
		direction = direction.move_toward(target,dt*10.)
		var rate := speed/(_length(direction)*(1.-.33*_surface.x))
		phase += minf(rate,lerpf(1.15,1.68,_run))*dt
	elif amount==0.:
		phase = .25
	amount = move_toward(amount,stride,dt*(5.6 if moving else 2.9))
	if ladder:action_name = "Climb"
	elif water:action_name = "Swim"
	elif airborne:action_name = "Jump" if vertical>0. else "Fall"
	elif _impact>.02:action_name = "Land"
	elif tread>.01:action_name = "Steps"
	elif low>.1:action_name = "Crouch walk" if moving else "Crouch"
	elif _run>.2:action_name = "Sprint"
	else:action_name = "Walk" if moving else "Idle"

# Shorter, quicker steps sideways. Each foot stays on its side of the centre.
static func _length(dir:Vector3) -> float:
	return CYCLE-.50*absf(dir.x)-.24*maxf(0.,dir.z)

func _joint(id:int, axes:Basis) -> void:
	rig.set_bone_pose(id,Transform3D(axes,rest[id].origin))

func sample(alpha:float) -> Basis:
	var state := _previous.lerp(Vector4(phase,amount,look,ready),alpha)
	var dir := _heading.lerp(direction,alpha)
	var clock := time-_interval*(1.-alpha)
	var w := smoothstep(0.,1.,state.y)
	var p := fposmod(state.x,1.)
	var wave := TAU*p
	var stride := -dir.z*w
	var breath := sin(clock*1.63-.3)+.15*sin(clock*3.26)
	var ease := (1.-w)*sin(clock*.89+.7)
	var move := _prior_surface.lerp(_surface,alpha)
	var travel := _prior_travel.lerp(_travel,alpha)
	var steps := _last_terrain.lerp(_terrain,alpha)
	var floor_at := _last_floor.lerp(_height,alpha)
	var slope := _up!=Vector3.UP or _previous_up!=Vector3.UP
	var incline := Basis(Quaternion(Vector3.UP,_previous_up.lerp(_up,alpha).normalized())) if slope else Basis.IDENTITY
	var low := move.x
	var run := move.y*w
	var air := move.z
	var impact := move.w
	var climb := travel.x
	var swim := travel.y
	var stroke := lerpf(_last_stroke,_stroke,alpha)
	var ladder := _last_ladder.interpolate_with(_ladder,alpha) if climb>0. else Transform3D.IDENTITY
	var turn := lerpf(cos(wave-.12)*stride,steps.z*w,steps.x)
	var weight := lerpf(sin(wave-.21)*w,steps.w*w,steps.x)
	var lean := .032+.058*w-.012*breath+.17*run+.17*impact+.082*air
	lean += steps.x*(.18 if ascent else .068)
	lean = lerpf(lean,1.055+.018*turn,low)
	sample_low = low
	sample_beat = lerpf(cos(wave)*w,steps.z*w,steps.x)
	var sway := .031*weight+.017*ease
	var yaw := (.100+.056*run)*turn+.018*ease
	var hips := Basis.from_euler(Vector3(-.052-.36*low,yaw,.047*weight+.021*ease))
	var root := Vector3(sway,.969+.0016*breath-w*(.016+.014*cos(2.*wave-.51)),.012-.015*w)
	root.y += run*(.035-.027*cos(2.*wave))-.115*impact-.037*air
	root = root.lerp(Vector3(.041*weight,.513+.012*weight*weight,.156),low)
	root.y += minf(.12,.5*(floor_at.x+floor_at.y))*(1.-steps.x)
	root.y -= steps.x*steps.y
	root.z -= .028*steps.x
	var chest := Basis.from_euler(Vector3(-lean,-(.114+.056*run)*turn+.009*breath,-.039*weight-.026*ease))
	var face := Basis.from_euler(Vector3(.73*state.z-.02-.012*w*sin(2.*wave)-.079*low-.08*impact,.035*ease-.015*turn,.009*weight))
	if climb>0.:
		var rail := ladder.basis.orthonormalized()
		var beat := sin((-ladder.origin.y/ladder.basis.y.length()-.215)*PI/.28)
		root = root.lerp(rail*Vector3(.026*beat,.914,-.05),climb)
		hips = hips.slerp(rail,climb)
		chest = chest.slerp(rail*Basis.from_euler(Vector3(-.14,.074*beat,0.)),climb)
		face = face.slerp(rail*Basis(Vector3.RIGHT,.16),climb)
	var upright := chest
	if swim>0.:
		var drive := travel.z
		var roll := .20*cos(stroke)*drive
		var swim_axis := Basis.from_euler(Vector3(-.18-.92*drive,0.,roll))
		root = root.lerp(Vector3(0.,.97+.19*drive+.018*sin(stroke),.075+.31*drive),swim)
		hips = hips.slerp(swim_axis,swim)
		chest = chest.slerp(swim_axis,swim)
		face = face.slerp(Basis.from_euler(Vector3(-.11*drive,0.,-.45*roll)),swim)
	# Solve both ankle goals before choosing pelvis height. Keep the legs
	# within their actual reach instead of stretching a boot on heel strike.
	for l in legs:
		l.t = fposmod(p+(.5 if l.s<0. else 0.),1.)
		l.socket = hips*rest[l.hip].origin
		# Recover the trailing boot first. Hold the supporting boot still
		# until the other foot has returned under the hip.
		var contact := w
		if _settling:
			contact = smoothstep(.43,1.,state.y) if l.t>=.5 else smoothstep(0.,.54,state.y)
		if steps.x==1.:
			l.foot = _last_left.lerp(_left,alpha) if l.s<0. else _last_right.lerp(_right,alpha)
			l.roll = 0.
			l.boot = Basis(Vector3.UP,-l.s*.068)
			l.sole = l.foot-Vector3.UP*ANKLE
		else:
			if climb==1. or swim==1.:
				# The traversal target completely replaces the walking arc.
				l.foot = Vector3.ZERO
				l.boot = Basis.IDENTITY
				l.roll = 0.
			else:_plant(l,dir,contact)
			if low+run+air+steps.x+swim+climb>0. or floor_at!=Vector2.ZERO:
				_adjust_foot(l,root,dir,move,travel,ladder,stroke,steps.x,floor_at,alpha,w)
			if slope:
				l.foot += incline.y*ANKLE-Vector3.UP*ANKLE
				l.boot = incline*l.boot
		if swim+climb>=1.:continue
		var d := l.foot-l.socket-root
		var limit := l.a+l.b-.002
		var height := sqrt(maxf(0.,limit*limit-d.x*d.x-d.z*d.z))
		# Ease into the reach limit before the knee locks. The quadratic
		# join matches both slopes and never exceeds either height.
		var ceiling := l.foot.y-l.socket.y+height
		var width := .017*w
		var overlap := width-absf(root.y-ceiling)
		root.y = minf(root.y,ceiling)
		if overlap>0.:root.y -= overlap*overlap/(4.*width)
	rig.set_bone_pose(joints.Pelvis,Transform3D(hips,root))
	var lumbar := hips.slerp(chest,.32+.55*low)
	var spine := hips.slerp(chest,.72+.22*low)
	_joint(joints.Lumbar,hips.transposed()*lumbar)
	_joint(joints.Spine,lumbar.transposed()*spine)
	_joint(joints.Chest,spine.transposed()*chest)
	var neck := chest.slerp(face,.46-.29*low)
	_joint(joints.Neck,chest.transposed()*neck)
	_joint(joints.Head,neck.transposed()*face)
	for l in legs:
		_leg(l,hips,root,low,climb+swim)
		if climb<1. and swim<1.:_arm(l,stride,w,breath,smoothstep(0.,1.,state.w),state.z,move,steps)
		else:_joint(l.clavicle,Basis.IDENTITY)
		if swim>0. and swim>=climb:_swim_arm(l,chest,upright,swim,travel.z,stroke)
		elif climb>0.:_climb_arm(l,chest,ladder,climb)
	return face

static func _foot_track(t:float) -> Vector3:
	var u := t*20.
	var i := mini(19,floori(u))
	var v := u-i
	var q := 1.-v
	var vv := v*v
	var vvv := vv*v
	return (FOOT[i]*(q*q*q)+FOOT[i+1]*(4.-6.*vv+3.*vvv)+
		FOOT[i+2]*(1.+3.*v+3.*vv-3.*vvv)+FOOT[i+3]*vvv)/6.

func _plant(l:Leg, dir:Vector3, w:float) -> void:
	# The support point moves backwards at exactly the motor speed. Only
	# the free foot advances to the next contact. Roll about the sole.
	var t := l.t
	var side := absf(dir.x)
	# Centre lateral travel about mid-stance so the trailing foot cannot
	# cross under the planted one during a change of direction.
	var arc := _foot_track(t)
	var along := (.245+.055*side-t+arc.x)*_length(dir)
	var spread := lerpf(.119,.086,w)+side*w*.256
	var offset := dir*(along*w)
	var lift := arc.y*w
	if _settling:lift += minf(.033,absf(along)*.13)*4.*w*(1.-w)
	l.roll = deg_to_rad(arc.z)*(-dir.z)*w
	var toe_out := Basis(Vector3.UP,-l.s*(.125-.064*w))
	# Transfer the pivot in the air so the ankle does not kink as pitch
	# crosses zero. During support the heel or toe remains fixed.
	var pivot_z := TOE_PIVOT if l.roll<0. else HEEL_PIVOT
	if t>.72 and t<.94:
		var transfer := smoothstep(.72,.94,t)
		pivot_z = lerpf(TOE_PIVOT,HEEL_PIVOT,transfer if dir.z<=0. else 1.-transfer)
	var pivot := Vector3(0.,-ANKLE,pivot_z)
	l.boot = toe_out*Basis(Vector3.RIGHT,l.roll)
	l.sole = Vector3(l.s*spread,lift,.018*l.s*(1.-w))+offset
	l.foot = l.sole+Vector3.UP*ANKLE+toe_out*pivot-l.boot*pivot

# The two sides take alternating rungs. Evaluate against ladder height so
# pausing or reversing motion never advances a separate climbing clock.
static func _rung(rail:Transform3D, y:float, parity:float) -> Vector2:
	var spacing := .28*rail.basis.y.length()
	var base := .215*rail.basis.y.length()+rail.origin.y
	var pair := ((y-base)/spacing-parity)*.5
	var k := floorf(pair)
	var lift := smoothstep(.25,.75,pair-k)
	var rung := clampf(2.*(k+lift)+parity,0.,11.)
	return Vector2(base+spacing*rung,4.*lift*(1.-lift))

static func _rail_point(rail:Transform3D, x:float, depth:float, height:float) -> Vector3:
	var side := rail.basis.x.normalized()
	var lateral := clampf(-rail.origin.dot(side),-.135,.135)
	var p := rail.origin+side*(lateral+x)+rail.basis.z.normalized()*depth
	p.y = height
	return p

func _adjust_foot(l:Leg,root:Vector3,dir:Vector3,move:Vector4,travel:Vector4,
		rail:Transform3D,stroke:float,stairs:float,ground:Vector2,alpha:float,w:float) -> void:
	var s := l.s
	var toe := Basis(Vector3.UP,-s*.068)
	var low := move.x
	var run := move.y*w
	var air := move.z
	if low>0.:
		# Shorten the stride around its support point. Open the knees
		# and bring the heels under the hips as the seat moves back.
		var planted := l.sole
		planted.z = .67*planted.z-.018
		planted.x = lerpf(.143*s,planted.x,absf(dir.x))
		planted.y *= .68
		# As the shin tips forward in a low stance, rock the rear boot
		# around its toe instead of folding the ankle flat under the knee.
		var tilt := -.68*smoothstep(.018,.285,planted.z)
		var outward := Basis(Vector3.UP,-s*.19)
		var low_boot := outward*Basis(Vector3.RIGHT,tilt)
		var pivot := Vector3(0.,-ANKLE,TOE_PIVOT)
		l.foot = l.foot.lerp(planted+Vector3.UP*ANKLE+outward*pivot-low_boot*pivot,low)
		l.boot = l.boot.slerp(low_boot,low)
		l.roll = lerpf(l.roll,tilt,low)
	if run>0.:
		# Short ground contact, heel fold on recovery, then reach.
		var t := l.t
		var support := smoothstep(.32,1.,t)
		var lift := sin(PI*clampf((t-.31)/.69,0.,1.))
		var heel := smoothstep(.29,.55,t)*(1.-smoothstep(.55,.88,t))
		var ankle := Vector3(s*.089,ANKLE+.115*lift*lift+.225*heel,0.)
		ankle += dir*((.16-t+support)*1.84)
		l.foot = l.foot.lerp(ankle,run)
		l.roll = lerpf(l.roll,-.95*heel,run)
		l.boot = l.boot.slerp(toe*Basis(Vector3.RIGHT,-.95*heel),run)
	l.foot.y += (ground.x if s<0. else ground.y)*(1.-stairs)
	if stairs>0.:
		var step := _last_left.lerp(_left,alpha) if s<0. else _last_right.lerp(_right,alpha)
		l.foot = l.foot.lerp(step,stairs)
		l.boot = l.boot.slerp(toe,stairs)
		l.roll *= 1.-stairs
	if air>0.:
		var tuck := .5+.5*travel.w
		var ankle := Vector3(.127*s,.12+.14*tuck+.04*s,.042-.19*s)
		l.foot = l.foot.lerp(ankle,air)
		l.boot = l.boot.slerp(toe*Basis(Vector3.RIGHT,-.18-.21*tuck+.14*s),air)
		l.roll *= 1.-air
	if travel.x>0.:
		var rung := _rung(rail,.188,0. if s>0. else 1.)
		var goal := _rail_point(rail,.137*s,.17+.115*rung.y,rung.x+ANKLE)
		l.foot = l.foot.lerp(goal,travel.x)
		l.boot = l.boot.slerp(rail.basis.orthonormalized(),travel.x)
		l.roll *= 1.-travel.x
	if travel.y>0.:
		var kick := sin(2.*stroke-.42)*s
		var tread_leg := Vector3(.060*s,-.745+.10*s*cos(stroke),.21+.095*s*sin(stroke))
		var flutter := Vector3(.036*s,-.27+.14*kick,.728+.036*kick)
		l.foot = l.foot.lerp(root+l.socket+tread_leg.lerp(flutter,travel.z),travel.y)
		l.boot = l.boot.slerp(toe*Basis(Vector3.RIGHT,-.36-.93*travel.z+.11*kick),travel.y)
		l.roll *= 1.-travel.y
	l.sole = l.foot-Vector3.UP*ANKLE
	if travel.x+travel.y>0.:
		var hip := root+l.socket
		# A hard release at the first dry tick dropped both shoulders by
		# 11 cm on the pool ramp. Restore the ground target progressively.
		var supported := hip+(l.foot-hip).limit_length(l.a+l.b-.006)
		l.foot = supported if travel.x>0. else l.foot.lerp(supported,smoothstep(0.,.65,travel.y))

# Shoulder to elbow, then elbow to wrist. The entry, catch, pull and
# recovery travel around the shoulder on the same continuous loop. A
# world-space wrist target used to fold the elbow back past the sleeve
# when the shoulder overtook the hand during recovery.
const SWIM_UPPER: Array[Vector3] = [
	Vector3(0.11,-0.22,-1), Vector3(0.48,-0.41,-0.88),
	Vector3(0.67,-0.82,-0.1), Vector3(0.4,-0.54,0.9),
	Vector3(0.28,0.02,0.96), Vector3(0.56,0.6,0.71),
	Vector3(0.88,0.5,-0.05), Vector3(0.6,0.24,-0.82)]
const SWIM_FORE: Array[Vector3] = [
	Vector3(-0.12,-0.39,-1), Vector3(-0.38,-0.88,-0.39),
	Vector3(-0.42,-0.95,0.25), Vector3(-0.28,-0.85,0.56),
	Vector3(0.09,-0.55,0.87), Vector3(0.25,-0.97,0.1),
	Vector3(0.09,-0.76,-0.62), Vector3(-0.08,-0.29,-1)]
const SWIM_ROLL := [1.05,.68,-.32,-1.03,-1.15,-.62,.49,1.02]

static func _stroke_axis(keys:Array[Vector3], k:int, t:float) -> Vector3:
	return keys[k].cubic_interpolate(keys[(k+1)%8],keys[k-1],keys[(k+2)%8],t)

func _swim_arm(l:Leg,chest:Basis,upright:Basis,weight:float,drive:float,stroke:float) -> void:
	var phase := fposmod(stroke/TAU+(.5 if l.s<0. else 0.),1.)
	var k := floori(phase*8.)
	var t := phase*8.-k
	var sweep := sin(phase*TAU)
	var upper := Vector3(.56,-.88,-.11).lerp(_stroke_axis(SWIM_UPPER,k,t),drive)
	var lower := Vector3(-.25+.36*sweep,-.12,-.94).lerp(_stroke_axis(SWIM_FORE,k,t),drive)
	upper.x *= l.s
	lower.x *= l.s
	upper = upper.normalized()
	lower = lower.normalized()
	var axis := l.s*Vector3.RIGHT
	var clavicle := rig.get_bone_pose(l.clavicle).basis
	var collar := chest*clavicle
	var arm := Basis(Quaternion(axis,collar.transposed()*upper))
	var bend := Basis(Quaternion(axis,(collar*arm).transposed()*lower))
	var twist := lerpf(.14+.24*sweep,track(SWIM_ROLL,phase),drive)
	if weight<1.:
		# Blend both ends in the same frame. Otherwise the rising chest
		# swings the walking arm backwards again on the way out of water.
		var walking := collar.transposed()*upright*clavicle*rig.get_bone_pose(l.upper).basis
		var blend := lerpf(weight,smoothstep(0.,1.,weight),.4)
		arm = walking.slerp(arm,blend)
		bend = rig.get_bone_pose(l.elbow).basis.slerp(bend,blend)
		twist = lerpf(-.21,twist,blend)
	_joint(l.upper,arm)
	var cap := rest[l.cap]
	cap.origin += Vector3(-l.s*.013,-.005,0.)
	cap.basis = Basis.IDENTITY.slerp(arm,.55)
	rig.set_bone_pose(l.cap,cap)
	_joint(l.elbow,bend)
	_joint(l.twist,Basis(Vector3.RIGHT,twist))
	_joint(l.hand,Basis(Vector3.UP,-l.s*.078))

func _climb_arm(l:Leg,chest:Basis,rail:Transform3D,weight:float) -> void:
	var s := l.s
	var rung := _rung(rail,1.596,1. if s>0. else 0.)
	var goal := _rail_point(rail,s*(.205+.035*rung.y),.098+.113*rung.y,rung.x-.078)
	var facing := rail.basis.orthonormalized()
	goal = goal.lerp(facing*Vector3(.32*s,1.21,-.328),smoothstep(2.07,2.77,-rail.origin.y/rail.basis.y.length()))
	var guide := facing*Vector3(s*.66,-.93,.55)
	var shoulder := rig.get_bone_global_pose(l.upper)
	var axis := s*Vector3.RIGHT
	var a := rest[l.elbow].origin.length()
	var b := rest[l.twist].origin.length()+rest[l.hand].origin.length()
	var line := goal-shoulder.origin
	var distance := clampf(line.length(),.094,a+b-.004)
	line = line.normalized()
	var along := (a*a-b*b+distance*distance)/(2.*distance)
	var elbow := line*along+guide.slide(line).normalized()*sqrt(maxf(0.,a*a-along*along))
	var arm := shoulder.basis.slerp(Basis(Quaternion(chest*axis,elbow.normalized()))*chest,weight)
	var collar := rig.get_bone_pose(l.clavicle).basis
	var local := (chest*collar).transposed()*arm
	_joint(l.upper,local)
	var cap := rest[l.cap]
	cap.origin += Vector3(-s*.013,-.005,0.)
	cap.basis = Basis.IDENTITY.slerp(local,.55)
	rig.set_bone_pose(l.cap,cap)
	var fore := (line*distance-elbow).normalized()
	var bend := Basis(Quaternion(axis,arm.transposed()*fore))
	_joint(l.elbow,bend if weight==1. else rig.get_bone_pose(l.elbow).basis.slerp(bend,weight))
	_joint(l.twist,Basis(Vector3.RIGHT,-.21-.65*weight))
	_joint(l.hand,Basis(Vector3.UP,s*(-.078+.26*weight)))

func _leg(l:Leg, hips:Basis, root:Vector3, low:float, traverse:float) -> void:
	var line := l.foot-root-l.socket
	var distance := line.length()
	var axis := line/distance
	var along := (l.a*l.a-l.b*l.b+distance*distance)/(2.*distance)
	var forward := Vector3((.105+.25*low)*l.s,0.,-1.)
	if traverse>0.:forward = forward.slerp(hips*forward,minf(1.,traverse))
	var pole := forward.slide(axis).normalized()
	var knee := axis*along+pole*sqrt(maxf(0.,l.a*l.a-along*along))
	var upper := Basis(Quaternion(l.thigh,knee.normalized()))
	var lower := Basis(Quaternion(l.shin,(line-knee).normalized()))
	_joint(l.hip,hips.transposed()*upper)
	_joint(l.knee,upper.transposed()*lower)
	_joint(l.ankle,lower.transposed()*l.boot)
	_joint(l.toe,Basis(Vector3.RIGHT,-minf(0.,l.roll)*.18))

func _arm(l:Leg, stride:float, w:float, breath:float, high:float, pitch:float, move:Vector4, steps:Vector4) -> void:
	var swing := track(SWING,l.t)*stride
	var s := l.s
	swing = lerpf(swing,-steps.z*s*w,steps.x)
	var lift := lerpf(-.057+.013*breath+.012*swing,-.012,high)
	_joint(l.clavicle,Basis(Vector3.BACK,s*lift))
	var pitch_arm := lerpf(-.055+.273*swing+.012*breath+.018*s,.36+.23*pitch+.065*swing,high)
	pitch_arm += move.y*(.035+.36*swing)+move.z*(.06+.35*s)-.12*move.w
	pitch_arm = lerpf(pitch_arm,.85+.14*swing-.09*s,move.x)
	var arm := Basis(Vector3.RIGHT,pitch_arm)*Basis(Vector3.BACK,s*(-1.36+.037*w+.082*high+.18*move.x+.25*move.z))
	_joint(l.upper,arm)
	var cap := rest[l.cap].origin+Vector3(-s*.013,-.005,0.)
	rig.set_bone_pose(l.cap,Transform3D(Basis.IDENTITY.slerp(arm,.55),cap))
	var flex := lerpf(.288,deg_to_rad(track(FLEX,l.t)),w)
	flex = lerpf(flex,1.31+.31*pitch,high)
	flex = lerpf(flex,1.48+.09*swing,move.y)
	flex = lerpf(flex,1.22+.16*high,move.x)
	flex = lerpf(flex,1.02,move.z*.76)
	var fore := Basis(Vector3.BACK,-s*(.188+.195*high))*Basis(Vector3.UP,s*flex)
	_joint(l.elbow,fore)
	_joint(l.twist,Basis(Vector3.RIGHT,-.21+.047*swing+.32*high))
	_joint(l.hand,Basis(Vector3.UP,s*(-.078+.033*swing-.069*high)))
