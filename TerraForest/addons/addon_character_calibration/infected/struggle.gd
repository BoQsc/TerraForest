# SPDX-License-Identifier: 0BSD
# A's alternate pursuit and impact choreography. Original motion CC0-1.0.
extends "shamble.gd"

const Score = preload("impact_score.gd")
const Collapse = preload("collapse.gd")
const STEP := 1.56
const HEAVY_STEP := 1.30
const FIRST_CATCH := 1.715
var fall := Collapse.new()
var weighted := false
var bad_leg := 0.
var impact_side := -1.
var physical_hits := false
var resistant := false
var upright_build := false
var _running := 0.
var _cycle := 0.
var _load := 0.
var _swing := 0.
var _hit := 0.
var _whip := 0.
var _stagger := 0.
var _catch := 0.
var _reel := 0.

# Short impact and longer release. A separate delay for the head and
# arm lets the shoulders change direction first.
static func pulse(t:float, rise:float, hold:float, end:float) -> float:
	return smoothstep(0.,rise,t)*(1.-smoothstep(hold,end,t))

func perform(t:float,fast:bool,d:float) -> void:
	rig.position = Vector3.FORWARD*d
	var age := t-Score.fatal(fast)
	if age >= 0. and fall.active:
		fall.pose(self,age,fast)
		return
	if age < 0.: fall.active = false
	upright(t,fast,d,t-Score.first(fast),t-Score.second(fast))
	if age >= 0.:
		fall.begin(self)
		fall.pose(self,age,fast)

# The live yard supplies actual distance and independent times since
# impact. Only the original film owns a fixed sequence or translation.
func upright(t:float,fast:bool,d:float,a:float,b:float,stepping:=false,shift:=Vector3.ZERO,look:=0.) -> void:
	_running = smoothstep(1.052,1.87,d) if fast and bad_leg==0. else 0.
	_cycle = fposmod((d-FIRST_CATCH)/(HEAVY_STEP if resistant else STEP),1.)
	# The weak left leg buckles on contact. The torso is still moving
	# forward as the stronger foot races to get under the falling body.
	_load = pulse(_cycle-.54,.176,.19,.46)
	_swing = cos(TAU*(_cycle-.08))
	_hit = pulse(a,.117,.13,.55)-.26*pulse(a-.31,.19,.24,.63)
	_whip = pulse(a-.046,.112,.14,.56)-.32*pulse(a-.36,.16,.22,.59)
	_reel = pulse(b,.132,.16,.54)
	if physical_hits:
		# Leave room for the contact-specific rotation and head lag.
		_hit *= .4
		_whip *= .35
		_reel *= .48
	_stagger = pulse(b-.104,.35,.486,1.32)
	_catch = pulse(b-.21,.25,.44,1.08)
	if resistant:
		# Stay over the supporting boot. The ribs absorb a light strike
		# and the knees only give on a genuine loss of balance.
		_hit *= .36
		_whip *= .29
		_reel *= .52
		_stagger *= .33
		_catch *= .39
		_load *= .62
		_swing *= .64
	var p := fposmod(.25+d/STRIDE,1.)
	var wave := TAU*p
	var breath := sin(t*2.2)
	var transfer := sin(wave-.43)
	var drop := pow(maxf(0.,-sin(wave+.24)),2.)
	var push := cos(wave-.53)
	var pelvis := Vector3(-.066,.095*push,.044*transfer)
	var root := Vector3(.045*transfer+.008*breath,.943-.042*drop-.012*push+.004*breath,.018)
	if resistant:
		root.x *= .75
		root.y += .017*drop
	var buckle := 0.
	if bad_leg!=0.:
		buckle = pulse(fposmod(p+(.45 if bad_leg<0. else 0.),1.),.14,.20,.47)
		root += Vector3(-bad_leg*.048,-.074-.102*buckle,-.02)
		pelvis += Vector3(-.14-.09*buckle,0.,-.145*bad_leg*buckle)
	if _running > 0.:
		var carry := sin(TAU*(_cycle+.034))
		if resistant: carry *= .65
		var brace := pulse(_cycle,.108,.14,.38)
		var dip := .031*brace+.083*_load
		var forward := -.018-.039*carry-.023*_load
		root = root.lerp(Vector3(.041*carry+.012,.899-dip,forward),_running)
		pelvis = pelvis.lerp(Vector3(-.157-.055*_load,.154*_swing,.04*carry+.06*_load),_running)
	var side := -1. if fast else 1.
	if weighted:
		side = impact_side
		# Sit into the supporting hip. The shoulder catches up after
		# the boot lands, while the gaze stays ahead of the chest.
		root.y -= .035+.016*_running
		root.z -= .028*_running
		pelvis.x -= .052*_running
	if upright_build:
		# Stand over the good leg. The reach limit below still has the
		# last word as the trailing foot unloads.
		root.y += (.055+.055*_running) if bad_leg==0. else .024
		pelvis.x += .018+.108*_running
		pelvis.y *= .77
	root += Vector3(.044*side*_hit-.10*side*_stagger,-.04*_hit-.285*_stagger,.04*_hit+.025*_reel-.064*_catch)
	pelvis += Vector3(.066*_hit-.17*_catch,side*(.14*_hit-.16*_reel),-.11*side*_stagger)
	var hips := Basis.from_euler(pelvis)
	if stepping: root += shift
	for l in legs:
		l.socket = hips*rest[l.hip].origin
		if not stepping:
			if bad_leg!=0.: _wounded_step(l,p)
			elif _running < 1.: _boot(l,p,1.)
			if _running > 0.: _limp(l,d)
		var line := l.foot-l.socket-root
		var limit := l.a+l.b-.006
		var ceiling := l.foot.y-l.socket.y+sqrt(maxf(0.,limit*limit-line.x*line.x-line.z*line.z))
		var overlap := maxf(0.,.024-absf(root.y-ceiling))
		root.y = minf(root.y,ceiling)-overlap*overlap/.096
	rig.set_bone_pose(joints.Pelvis,Transform3D(hips,root))
	for l in legs: _leg(l,hips,root,.67*_stagger,0.)
	var lumbar := Vector3(-.137-.067*drop,-.05,-.088-.06*transfer)
	var spine := Vector3(-.123,.12-.17*push,-.046+.043*push)
	var chest := Vector3(-.067+.024*breath,.07,.054)
	if bad_leg!=0.:
		spine += Vector3(-.105-.149*buckle,bad_leg*.16,-bad_leg*(.135+.125*buckle))
	var neck := Vector3(.028,-.086,-.142)
	var head := Vector3(.247+.056*push,-.088,-.20+.031*breath+.043*transfer)
	if _running > 0.:
		# Right shoulder leads. The other side trails with the bad leg.
		lumbar = lumbar.lerp(Vector3(-.235-.058*_load,.07-.16*_swing,.054+.056*_load),_running)
		spine = spine.lerp(Vector3(-.225,.195-.109*_swing,.118+.039*_swing),_running)
		chest = chest.lerp(Vector3(-.12+.043*_swing,.138,.022),_running)
		neck = neck.lerp(Vector3(.112+.043*_load,-.174,.04),_running)
		head = head.lerp(Vector3(.43+.061*_load,-.219+.103*_swing,-.149-.072*_load),_running)
	if weighted:
		var lag := sin(TAU*(_cycle-.16))*_running
		if resistant: lag *= .55
		lumbar.x -= .046+.035*lag
		spine.z += .063*lag
		chest.y += .079*lag
		neck.x += .048+.053*_running
		head.x += .035*lag
		head.y -= .073*lag
		head.z -= .055*lag
	if upright_build:
		# Unfold the back without tipping the face towards the sky.
		# Keep the weaker shoulder and head slightly off axis.
		lumbar.x += .068+.116*_running
		spine.x += .059+.086*_running
		chest.x += .025+.04*_running
		neck.x -= .062+.073*_running
		head.x -= .087+.174*_running
		head.z *= .65
		spine.y *= .64
		chest.y *= .72
	# The shoulder turns away before the head whips across. After
	# the second blow the hand drops to arrest the fall.
	lumbar += Vector3(.09*_hit-.177*_catch+.10*_reel,.12*side*_hit,.174*side*_catch)
	spine += Vector3(.18*_hit-.11*_stagger+.224*_reel,side*(.27*_hit-.28*_reel),side*(-.22*_hit+.26*_reel))
	chest += Vector3(.16*_hit+.132*_reel,side*(.26*_hit-.33*_reel),side*(-.14*_hit+.17*_reel))
	neck += Vector3(.142*_whip-.20*_catch,.13*side*_whip,-.137*side*_whip)
	head += Vector3(.229*_whip-.123*_stagger+.36*_reel,side*(.313*_whip-.43*_reel),side*(.206*_reel-.12*_whip))
	chest.y += .24*look
	head.y += .76*look
	_joint(joints.Lumbar,Basis.from_euler(lumbar))
	_joint(joints.Spine,Basis.from_euler(spine))
	_joint(joints.Chest,Basis.from_euler(chest))
	_joint(joints.Neck,Basis.from_euler(neck))
	_joint(joints.Head,Basis.from_euler(head))
	_arms(breath,wave,drop)

func _wounded_step(l:Leg,p:float) -> void:
	var weak := l.s==bad_leg
	var f := fposmod(p+(.45 if l.s<0. else 0.),1.)
	var contact := .32 if weak else .71
	var u := clampf((f-contact)/(1.-contact),0.,1.)
	var swing := sin(PI*u)
	var z := (f-smoothstep(0.,1.,u)-contact*.5)*STRIDE+(.114 if weak else -.026)
	var lift := (.008 if weak else .085)*swing*swing
	l.roll = -.36*swing if weak else -.48*swing
	var out := Basis(Vector3.UP,-l.s*(.32 if weak else .06))
	l.boot = out*Basis(Vector3.RIGHT,l.roll)
	var toe := Vector3(0.,-ANKLE,TOE_PIVOT)
	l.foot = Vector3(l.s*(.128 if weak else .091),ANKLE+lift,z)+out*toe-l.boot*toe

# The right boot pushes for nearly half a stride. The left scuffs
# through, takes a short load on the forefoot and releases early.
func _limp(l:Leg,d:float) -> void:
	var sound := l.s > 0.
	var stride := HEAVY_STEP if resistant else STEP
	var f := _cycle if sound else fposmod(_cycle-.586,1.)
	var support := .48 if sound else .275
	if resistant: support += .055
	var u := clampf((f-support)/(1.-support),0.,1.)
	var travel := smoothstep(.012,.962,u)
	var z := (f-travel)*stride-(.345 if sound else .142)*(stride/STEP)
	var swing := sin(PI*u)
	var pitch:float
	var lift:float
	if sound:
		pitch = .115*(1.-smoothstep(0.,.086,f))+.115*smoothstep(.71,.97,u)
		pitch -= .84*smoothstep(.338,.545,f)*(1.-smoothstep(.2,.82,u))
		lift = .117*pulse(u,.34,.36,.95)
	else:
		pitch = -.49*smoothstep(.156,.34,f)*(1.-smoothstep(.24,.947,u))
		lift = .014*swing*swing
	if resistant:
		pitch *= .74
		lift *= .62
	var toe_out := Basis(Vector3.UP,-l.s*(.049 if sound else .205))
	var boot := toe_out*Basis(Vector3.RIGHT,pitch)
	var pivot := Vector3(0.,-ANKLE,TOE_PIVOT if pitch<0. else HEEL_PIVOT)
	var sole := Vector3(l.s*(.092+.021*swing*swing),lift,z)
	# The last regular right placement is already planted at launch.
	# Its next landing is the first long step of the pursuit.
	var mix := 1.
	if sound:
		mix = smoothstep(1.34,FIRST_CATCH,d)
	elif d < FIRST_CATCH+.586*stride:
		mix = smoothstep(1.054,1.208,d)
		sole.z -= .143*(1.-travel)
	l.roll = lerpf(l.roll,pitch,mix)
	l.boot = l.boot.slerp(boot,mix) if mix < 1. else boot
	l.sole = l.sole.lerp(sole,mix)
	l.foot = l.foot.lerp(sole+Vector3.UP*ANKLE+toe_out*pivot-boot*pivot,mix)

func _arms(breath:float,wave:float,drop:float) -> void:
	var extend := sin(wave-.85)
	var effort := sin(TAU*(_cycle-.14))
	if resistant:
		extend *= .65
		effort *= .59
	for l in legs:
		var right := l.s > 0.
		var lift := 1.64+.115*extend+.038*breath if right else .34-.23*extend+.05*breath
		var bend := .24-.12*extend if right else .16
		var spread := 1.29 if right else 1.34
		var collar := .055+.047*extend if right else .12
		var arc := 0.
		var wrist := .35+.19*extend-.1*drop if right else 0.
		if right:
			lift = lerpf(lift,1.81-.22*_swing+.118*_load,_running)
			bend = lerpf(bend,.48+.139*_swing-.12*_load,_running)
			spread = lerpf(spread,1.395,_running)
			arc = .21*_running
			collar = lerpf(collar,.015+.054*effort,_running)
			wrist = lerpf(wrist,.31+.085*effort,_running)
		else:
			# Dead weight below the dropped shoulder, swinging late.
			lift = lerpf(lift,.39+.254*effort-.139*_load,_running)
			bend = lerpf(bend,.175+.085*effort,_running)
			collar = lerpf(collar,.18,_running)
			wrist = -.27*_running
		lift += (-.61 if right else .14)*_hit+(-.46 if right else .12)*_reel
		if weighted:
			lift -= (.31+.129*effort)*_running if right else .105*_running
			if right: wrist += .14*_running
		if upright_build:
			# Let the elbow hang below the shoulder as the trunk rises.
			lift -= (.132+.255*_running) if right else .088
			spread -= .086 if right else .145
			if right: bend += .075
		lift = lerpf(lift,1.26 if right else 1.53,_catch)
		spread -= .24*_hit+.21*_reel+(.28 if right else .43)*_catch
		bend += (.49 if right else .26)*_whip+.19*_reel
		bend = lerpf(bend,.18,_catch)
		_joint(l.clavicle,Basis(Vector3.BACK,collar))
		var upper := Basis(Vector3.UP,arc)*Basis(Vector3.RIGHT,lift)*Basis(Vector3.BACK,-l.s*spread)
		_joint(l.upper,upper)
		var offset := rest[l.cap].origin+Vector3(-l.s*.013,-.005,0.)
		rig.set_bone_pose(l.cap,Transform3D(Basis.IDENTITY.slerp(upper,.55),offset))
		_joint(l.elbow,Basis(Vector3.BACK,-.19 if right else .11)*Basis(Vector3.UP,l.s*bend))
		_joint(l.twist,Basis(Vector3.RIGHT,-1.17+.12*extend if right else -.14-.47*_running))
		_joint(l.hand,Basis(Vector3.UP,.03+.055*breath if right else .07)*Basis(Vector3.BACK,wrist))
	for i in 4:
		var flex := .45+.38*sin(wave+2.35+.24*i)+.085*breath
		flex = lerpf(flex,.35+.113*i+.185*effort,_running)
		flex = clampf(flex+.3*_hit-.32*_catch,0.,1.)
		for k in 3:
			var id := 3*i+k
			rig.set_bone_pose_rotation(_finger_ids[id],_open[id].slerp(_closed[id],flex))
