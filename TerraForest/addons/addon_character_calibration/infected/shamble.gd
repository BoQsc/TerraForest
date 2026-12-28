# SPDX-License-Identifier: 0BSD
# In-place gait for A on level ground. Original pose data CC0-1.0.
# Reuse Humanoid57's two-link solve and joint lengths, not its stride clock.
extends "../anatomy/survivor_locomotion.gd"

const STRIDE := .98
const FINGERS := ["Index", "Middle", "Ring", "Little"]
var _finger_ids := PackedInt32Array()
var _open:Array[Quaternion]
var _closed:Array[Quaternion]

func _init(profile:Profile) -> void:
	super(profile)
	# Fingers extend down local +X. Abduction about Y opens the index
	# toward the thumb (-Z) and the little finger toward +Z.
	for i in 4:
		for k in 3:
			_finger_ids.append(joints[FINGERS[i]+str(k+1)+"_R"])
			var fan := Basis(Vector3.UP, [.19,.058,-.068,-.215][i] if k==0 else 0.)
			var relaxed:float = [3.,9.,6.][k] + i * [2.,5.,3.][k]
			var flex:float = [20.,45.,21.][k] + i * [4.,7.,3.][k]
			_open.append((fan*Basis(Vector3.BACK,-deg_to_rad(relaxed))).get_rotation_quaternion())
			_closed.append((fan*Basis(Vector3.BACK,-deg_to_rad(flex))).get_rotation_quaternion())
	_joint(joints.Thumb1_R, Basis(Vector3.UP,.23)*Basis(Vector3.RIGHT,-.58))
	_joint(joints.Thumb2_R, Basis(Vector3.BACK,-.21))

# This study drives only forward motion. Translation belongs to the stage.
func advance(dt:float, velocity:Vector3, _pitch:float, _raised:bool, epoch:int,
		_low_input:=0., _supported:=true, _vertical:=0., _water:=false, _ladder_input:=false) -> void:
	var speed := maxf(-velocity.z,0.)
	var moving := float(speed > .001)
	if epoch != _epoch:
		_epoch = epoch
		time = 0.
		phase = .25
		amount = moving
	_interval = dt
	time += dt
	phase = fposmod(phase,1.)
	_previous = Vector4(phase,amount,0.,0.)
	phase += speed * dt / STRIDE
	amount = move_toward(amount,moving,dt*3.6)

func sample(alpha:float) -> Basis:
	var state := _previous.lerp(Vector4(phase,amount,0.,0.),alpha)
	var p := fposmod(state.x,1.)
	var w := smoothstep(0.,1.,state.y)
	var clock := time - _interval*(1.-alpha)
	var breath := sin(clock*2.2)
	var wave := TAU*p
	# Stay over the sound leg through the scrape. Sink on the brief
	# transfer to the weak side, then pitch the chest into the next step.
	var load := sin(wave-.43)*w
	var drop := pow(maxf(0.,-sin(wave+.24)),2.)*w
	var push := cos(wave-.53)*w
	var hips := Basis.from_euler(Vector3(-.066,.095*push,.044*load))
	var root := Vector3(.045*load+.008*breath,.943-.042*drop-.012*push+.004*breath,.018)
	for l in legs:
		l.socket = hips*rest[l.hip].origin
		_boot(l,p,w)
		var d := l.foot-l.socket-root
		var limit := l.a+l.b-.006
		var ceiling := l.foot.y-l.socket.y+sqrt(maxf(0.,limit*limit-d.x*d.x-d.z*d.z))
		var overlap := maxf(0.,.024-absf(root.y-ceiling))
		root.y = minf(root.y,ceiling)-overlap*overlap/.096
	rig.set_bone_pose(joints.Pelvis,Transform3D(hips,root))
	for l in legs: _leg(l,hips,root,0.,0.)
	_joint(joints.Lumbar, Basis.from_euler(Vector3(-.137-.067*drop, -.05, -.088-.06*load)))
	_joint(joints.Spine, Basis.from_euler(Vector3(-.123, .12-.17*push, -.046+.043*push)))
	_joint(joints.Chest, Basis.from_euler(Vector3(-.067+.024*breath, .07, .054)))
	_joint(joints.Neck, Basis.from_euler(Vector3(.028, -.086, -.142)))
	_joint(joints.Head, Basis.from_euler(Vector3(.247+.056*push, -.088, -.20+.031*breath+.043*load)))
	_reach(breath,wave,w,drop)
	return rig.get_bone_global_pose(joints.Head).basis

func _boot(l:Leg, p:float, weight:float) -> void:
	var drag := l.s < 0.
	# Right heel lands first. The left foot makes a short step, then
	# trails on its toe while the right carries the weight.
	var t := fposmod(p + (.45 if drag else 0.),1.)
	var support := .49 if drag else .615
	var u := clampf((t-support)/(1.-support),0.,1.)
	var swing := sin(PI*u)
	var lift := (.004 if drag else .071)*swing*swing*weight
	var progress := smoothstep(0.,1.,u)
	var forward := (.5*support-t+progress)*STRIDE + (-.085 if drag else .055)
	var pitch := -.29*smoothstep(.33,.56,t)*(1.-smoothstep(.72,1.,t)) if drag else (
		.13*(1.-smoothstep(0.,.105,t))-.45*smoothstep(.45,.68,t)
		+.58*smoothstep(.70,.98,t))
	l.roll = pitch*weight
	var toe_out := Basis(Vector3.UP,-l.s*(.16 if drag else .074))
	l.boot = toe_out*Basis(Vector3.RIGHT,l.roll)
	var pivot := Vector3(0.,-ANKLE,TOE_PIVOT if l.roll<0. else HEEL_PIVOT)
	l.sole = Vector3(l.s*(.113+.014*swing*weight),lift,lerpf(-.04*l.s,-forward,weight))
	l.foot = l.sole+Vector3.UP*ANKLE+toe_out*pivot-l.boot*pivot

func _reach(breath:float, wave:float, w:float, drop:float) -> void:
	var extend := sin(wave-.85)*w
	for l in legs:
		var reach := l.s > 0.
		var lift := 1.64+.115*extend+.038*breath if reach else .34-.23*extend+.05*breath
		_joint(l.clavicle, Basis(Vector3.BACK,.055+.047*extend if reach else .12))
		var upper := Basis(Vector3.RIGHT,lift)*Basis(Vector3.BACK,-1.29 if reach else 1.34)
		_joint(l.upper,upper)
		var offset := rest[l.cap].origin+Vector3(-l.s*.013,-.005,0.)
		rig.set_bone_pose(l.cap,Transform3D(Basis.IDENTITY.slerp(upper,.55),offset))
		_joint(l.elbow,Basis(Vector3.BACK,-.19 if reach else .11)*Basis(Vector3.UP,.24-.12*extend if reach else -.16))
		_joint(l.twist,Basis(Vector3.RIGHT,-1.17+.12*extend if reach else -.14))
		var wrist := Basis(Vector3.UP,.03+.055*breath if reach else .07)
		if reach: wrist *= Basis(Vector3.BACK,.35+.19*extend-.1*drop)
		_joint(l.hand,wrist)
	# The little finger starts closing first. Leave the thumb outside
	# the palm and the index open longest as the arm reaches forward.
	for i in 4:
		var curl := .45+.38*sin(wave+2.35+.24*i)*w+.085*breath
		for k in 3:
			var id := 3*i+k
			rig.set_bone_pose_rotation(_finger_ids[id],_open[id].slerp(_closed[id],curl))
