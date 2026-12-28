# SPDX-License-Identifier: 0BSD
# One continuous lab performance. Original level-ground motion data CC0-1.0.
extends "shamble.gd"

const Score = preload("encounter.gd")
# Per boot: touch down, leave ground, time of the ground target, extra
# forward reach (m), flight clearance (m). Never move a planted target.
# During the pivot the inside foot opens, outside follows, inside resets.
const RIGHT := [
	[-.35,.51,.08,.055,.071], [1.05,2.24,1.73,.012,.082],
	[2.62,3.24,3.01,-.065,.044], [3.64,3.96,3.79,.015,.082],
	[4.36,4.64,4.47,.014,.091], [5.08,5.36,5.19,.014,.081],
	[5.84,6.17,6.02,.024,.094], [6.43,7.77,6.56,.225,.070],
	[8.17,9.20,8.64,.015,.083], [9.47,10.64,9.65,.21,.076],
	[11.09,11.95,11.52,.055,.071], [12.49,13.35,12.92,.055,.071]
]
const LEFT := [
	[-.98,-.294,-.637,-.085,.004], [.42,1.11,.76,-.085,.009],
	[1.75,1.92,1.77,-.064,.047], [2.28,2.66,2.49,.044,.038],
	[3.04,3.56,3.33,.115,.046], [4.04,4.29,4.14,-.024,.053],
	[4.76,5.01,4.86,-.024,.053], [5.48,5.75,5.58,-.024,.056],
	[6.15,7.21,6.33,-.105,.016], [7.71,8.31,7.97,-.029,.013],
	[8.89,10.13,9.01,.053,.011], [10.47,11.16,10.81,-.085,.004],
	[11.87,12.56,12.21,-.085,.004], [13.27,13.96,13.61,-.085,.004]
]

var _targets:Array[Array] = [[],[]]
var _left_ids := PackedInt32Array()
var _relaxed:Array[Quaternion]
var _clench:Array[Quaternion]
var _flexing := false
var _turn := 0.
var _run_mix := 0.
var _wind := 0.
var _hit := 0.
var _follow := 0.
var _grab := 0.
var _stride_wave := 0.
var _rush := 0.
var _drive := 0.
var _launch := 0.

func _init(profile:Profile) -> void:
	super(profile)
	for digit in FINGERS:
		for k in 3:
			var id:int = joints[digit+str(k+1)+"_L"]
			_left_ids.append(id)
			_relaxed.append(profile.get_bone_pose_rotation(id))
			_clench.append(Quaternion(Vector3.BACK,deg_to_rad([32.,69.,36.][k])))
	for leg in legs:
		var right := leg.s > 0.
		var track_keys := RIGHT if right else LEFT
		for key in track_keys:
			var anchor := Score.path(key[2])
			var width := .145 if key[2] > 6.3 and key[2] < 10. else .114
			var pursuit:bool = key[0] >= 3.64 and key[0] < 5.84
			if pursuit: width = .061 if right else .079
			anchor.origin += anchor.basis*Vector3(leg.s*width,0.,-key[3])
			var turnout := .084 if right else .155
			if pursuit: turnout = .041 if right else .088
			anchor.basis *= Basis(Vector3.UP,-leg.s*turnout)
			_targets[int(right)].append(anchor)

static func envelope(t:float, a:float, b:float, c:float, d:float) -> float:
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func sample(alpha:float) -> Basis:
	var t := clampf(time-_interval*(1.-alpha),0.,Score.LENGTH)
	return pose_at(t,rig.transform.inverse())

func pose_at(t:float,local:Transform3D) -> Basis:
	_turn = envelope(t,1.28,1.94,2.37,3.26)
	# The body commits before the first step. Restore the authored
	# braking pose as the right boot takes the weight for the strike.
	_rush = envelope(t,3.09,3.67,5.71,6.19)
	_launch = envelope(t,3.13,3.48,3.6,4.18)
	_run_mix = envelope(t,5.46,5.71,5.71,6.43)
	var cycle := TAU*(t-3.64)/.72
	_drive = cos(cycle+.31)
	# A broad right hook from pursuit, then a two-handed snatch at walking speed.
	_grab = smoothstep(7.86,8.68,t)
	var a := t - (8.78 if t>8. else 5.86)
	_wind = envelope(a,0.,.36,.38,.72)
	_hit = envelope(a,.38,.72,.76,1.16)
	_follow = envelope(a,.715,.94,1.04,1.59)
	var strike := _hit+.66*_follow
	var shuffle := 1.-envelope(t,1.35,1.9,3.16,3.9)-envelope(a,.10,.53,1.39,1.94)
	var beat := .25+t/1.40
	if t>=3.:
		beat = (t-3.68)/.72 if t<7. else (t-8.17)/1.40
		if t>10.: beat = (t-11.09)/1.40
	var wave := TAU*beat
	var breath := sin(t*2.2)
	_stride_wave = sin(wave-.08)
	var shift := sin(wave-.43)*shuffle + .78*sin((t-1.86)*TAU/.81)*envelope(t,1.81,2.10,2.84,3.27)
	var drop := pow(maxf(0.,-sin(wave+.24)),2.)*shuffle
	var push := cos(wave-.53)*shuffle
	var twist := (-.28*_wind+.30*_hit+.49*_follow)*(1.-.84*_grab)
	var hips := Basis.from_euler(Vector3(-.066,.095*push+.42*twist,.044*shift))
	var root := Vector3(.045*shift+.008*breath+.045*strike,.943-.042*drop-.012*push+.004*breath,.018)
	root.y += _run_mix*(.034*cos(2.*wave+.72)-.028) - .07*strike - .036*_wind
	root.z += .06*_wind-.131*strike
	if _rush > 0.:
		# Compress over the loaded leg, with a deeper catch on the weak
		# side. Keep the pelvis driving forward rather than springing up.
		var transfer := sin(cycle+.34)
		var load_y := .884-.017*sin(2.*cycle-.26)+.007*transfer-.051*_launch
		var running_hips := Basis.from_euler(Vector3(-.219,.11*_drive,.022*transfer))
		hips = hips.slerp(running_hips,_rush)
		root = root.lerp(Vector3(.021*transfer,load_y,-.049-.034*_launch),_rush)
	for l in legs:
		l.socket = hips*rest[l.hip].origin
		_place(l,t,local)
		var d := l.foot-l.socket-root
		var limit := l.a+l.b-.006
		var ceiling := l.foot.y-l.socket.y+sqrt(maxf(0.,limit*limit-d.x*d.x-d.z*d.z))
		var overlap := maxf(0.,.024-absf(root.y-ceiling))
		root.y = minf(root.y,ceiling)-overlap*overlap/.096
	rig.set_bone_pose(joints.Pelvis,Transform3D(hips,root))
	for l in legs: _leg(l,hips,root,0.,0.)
	var lean := .24*_run_mix+.32*strike-.072*_wind+.135*_grab*_wind
	var lumbar := Vector3(-.137-.067*drop-.42*lean,-.05+.28*twist,-.088-.06*shift)
	var spine := Vector3(-.123-.38*lean,.12-.17*push+.35*twist+.16*_turn,-.046+.043*push)
	var chest := Vector3(-.067+.024*breath-.2*lean,.07+.22*_turn+.39*twist,.054-.08*_wind)
	var neck := Vector3(.028+.35*lean,-.086+.19*_turn,-.142)
	var head := Vector3(.247+.056*push+.4*lean,-.088+.38*_turn-.66*twist,
		-.20+.031*breath+.043*shift+.17*maxf(_turn,_run_mix))
	if _rush > 0.:
		# Counter-rotate the ribs against the pelvis. Extend the neck
		# from a rounded upper back so the gaze stays on the target.
		lumbar = lumbar.lerp(Vector3(-.244-.065*_launch,-.09*_drive,-.018),_rush)
		spine = spine.lerp(Vector3(-.272,-.115*_drive+.065,-.047),_rush)
		chest = chest.lerp(Vector3(-.128+.018*sin(2.*cycle),-.063*_drive+.056,.026),_rush)
		neck = neck.lerp(Vector3(.197,.044*_drive-.04,-.03),_rush)
		head = head.lerp(Vector3(.45+.06*_launch,.099*_drive-.08,-.034),_rush)
	_joint(joints.Lumbar,Basis.from_euler(lumbar))
	_joint(joints.Spine,Basis.from_euler(spine))
	_joint(joints.Chest,Basis.from_euler(chest))
	_joint(joints.Neck,Basis.from_euler(neck))
	_joint(joints.Head,Basis.from_euler(head))
	_reach(breath,wave,shuffle,drop)
	return rig.get_bone_global_pose(joints.Head).basis

func _place(l:Leg,t:float,local:Transform3D) -> void:
	var right := l.s > 0.
	var keys := RIGHT if right else LEFT
	var targets := _targets[int(right)]
	var k := 0
	while t >= keys[k+1][0]: k += 1
	var key:Array = keys[k]
	var start:Transform3D = targets[k]
	var end:Transform3D = targets[k+1]
	var u := clampf((t-key[1])/(keys[k+1][0]-key[1]),0.,1.)
	if key[1] >= 3.24 and key[1] <= 5.75 and t > 3.09:
		_recover_boot(l,t,local,start,end,key,u,right)
		return
	var swing := sin(PI*u)
	var landing := .94 if key[4] <= .016 else .99
	var step := local*(start if u == 0. else start.interpolate_with(end,smoothstep(0.,landing,u)))
	step.origin.y = key[4]*swing*swing
	step.origin.x += l.s*.027*swing*swing*smoothstep(0.,.08,landing-u)
	var roll := -.28 if not right else -.44
	roll -= .32*_run_mix
	# Lift the heel before leaving support, with the toe pivot fixed.
	var end_time:float = key[1]
	var pitch := roll*envelope(t,end_time-.14,end_time+.035,end_time+.055,end_time+.64*(keys[k+1][0]-end_time))
	if right: pitch += .12*smoothstep(.72,.96,u)
	if k>0 and right: pitch += .12*(1.-smoothstep(0.,.093,t-key[0]))
	l.roll = pitch
	l.boot = step.basis*Basis(Vector3.RIGHT,l.roll)
	var pivot := Vector3(0.,-ANKLE,TOE_PIVOT if pitch<0. else HEEL_PIVOT)
	l.sole = step.origin
	l.foot = l.sole+Vector3.UP*ANKLE+step.basis*pivot-l.boot*pivot

# Fold the heel behind the thigh on release, then skim forward under
# the body. The trailing ankle recovers lower and lands a little sooner.
func _recover_boot(l:Leg,t:float,local:Transform3D,start:Transform3D,end:Transform3D,
		key:Array,u:float,right:bool) -> void:
	var progress := smoothstep(.052,.956,u)
	var step := local*(start if u == 0. else start.interpolate_with(end,progress))
	var release := smoothstep(key[1]-.12,key[1],t)
	var fold := (.57 if right else .42)+.23*_rush
	l.roll = -fold*release*(1.-smoothstep(.20,.80,u))
	if right:
		var landing := .12 if key[1] == 5.36 else .064
		l.roll += landing*smoothstep(.74,.97,u)+.064*(1.-smoothstep(0.,.072,t-key[0]))
	var clearance := smoothstep(0.,.32,u)*(1.-smoothstep(.32,.98,u))
	step.origin.y = key[4]*clearance
	l.boot = step.basis*Basis(Vector3.RIGHT,l.roll)
	var pivot := Vector3(0.,-ANKLE,TOE_PIVOT if l.roll<0. else HEEL_PIVOT)
	l.sole = step.origin
	l.foot = l.sole+Vector3.UP*ANKLE+step.basis*pivot-l.boot*pivot

func _reach(breath:float,wave:float,w:float,drop:float) -> void:
	var extend := sin(wave-.85)*w
	var recover := _hit + _follow*(1.-_hit)
	for l in legs:
		var right := l.s > 0.
		var lift := 1.64+.115*extend+.038*breath if right else .34-.23*extend+.05*breath
		var bend := .24-.12*extend if right else .16
		var arc := 0.
		# Brake into the existing attack windup.
		lift = lerpf(lift, (1.14 if right else .82) - l.s*.72*cos(wave),_run_mix)
		bend = lerpf(bend,.87+.25*l.s*_stride_wave,_run_mix)
		arc += .41*_turn
		if right:
			lift = lerpf(lift,1.63-.73*_grab,_wind)
			arc -= (1.47-.95*_grab)*_wind
			bend = lerpf(bend,.63+.45*_grab,_wind)
			lift = lerpf(lift,2.19,_hit)
			lift = lerpf(lift,1.09+.33*_grab,_follow)
			arc += (1.-_grab)*(.14*_hit+.73*_follow)+_grab*(.23*_hit+.15*_follow)
			bend = lerpf(bend,.085,_hit)
			bend = lerpf(bend,.91,_follow)
		else:
			lift = lerpf(lift,1.49-.55*_grab,_wind)
			lift = lerpf(lift,-.56+2.67*_grab,_hit)
			lift = lerpf(lift,.17+1.15*_grab,_follow)
			arc += _grab*(.48*_wind-.33*_hit-.22*_follow)
			bend = lerpf(bend,.59+.49*_grab,_wind)
			bend = lerpf(bend,.14,_hit)
			bend = lerpf(bend,.68,_follow)
		var collar := .055+.047*extend if right else .12
		var spread := -1.29 if right else 1.34
		if _rush > 0.:
			# Right claw poised against the ribs. Left elbow sweeps
			# behind the hip, with limited forward recovery.
			lift = lerpf(lift,1.42-.41*_drive if right else .46+.63*_drive,_rush)
			bend = lerpf(bend,1.03+.16*_drive if right else .77+.12*_drive,_rush)
			arc = lerpf(arc,.105 if right else -.055,_rush)
			spread = lerpf(spread,-l.s*1.445,_rush)
			collar = lerpf(collar,-.035*l.s-.046*_drive,_rush)
		_joint(l.clavicle,Basis(Vector3.BACK,collar))
		var upper := Basis(Vector3.UP,arc)*Basis(Vector3.RIGHT,lift)*Basis(Vector3.BACK,spread)
		_joint(l.upper,upper)
		var offset := rest[l.cap].origin+Vector3(-l.s*.013,-.005,0.)
		rig.set_bone_pose(l.cap,Transform3D(Basis.IDENTITY.slerp(upper,.55),offset))
		_joint(l.elbow,Basis(Vector3.BACK,-.19 if right else .11)*Basis(Vector3.UP,l.s*bend))
		var roll := -1.17+.12*extend if right else -.14
		roll = lerpf(roll,-.62,_run_mix)
		roll = lerpf(roll,-1.16 if right else -.72,_rush)
		if not right: roll -= .95*_grab*maxf(recover,_wind)
		_joint(l.twist,Basis(Vector3.RIGHT,roll))
		var wrist := Basis(Vector3.UP,.03+.055*breath if right else .07)
		if right: wrist *= Basis(Vector3.BACK,.35+.19*extend-.1*drop+.21*_wind-.31*_follow)
		if _rush > 0.: wrist = wrist.slerp(Basis(Vector3.BACK,.14 if right else -.13),_rush)
		_joint(l.hand,wrist)
	for i in 4:
		var curl := .45+.38*sin(wave+2.35+.24*i)*w+.085*breath
		curl = lerpf(curl,.35+.13*i+.09*_drive,_rush)
		curl = lerpf(curl,.05,maxf(_hit,_wind))
		curl = lerpf(curl,1.,_follow)
		for k in 3:
			var id := 3*i+k
			rig.set_bone_pose_rotation(_finger_ids[id],_open[id].slerp(_closed[id],curl))
	if _grab*recover > 0. or _flexing:
		for id in _left_ids.size():
			var left := _relaxed[id].slerp(Quaternion.IDENTITY,.84*_grab*_hit)
			rig.set_bone_pose_rotation(_left_ids[id],left.slerp(_clench[id],_grab*_follow))
		_flexing = _grab*recover > 0.
