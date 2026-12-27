# SPDX-License-Identifier: 0BSD
# Original pose and movement data CC0-1.0.
extends RefCounted

# A separate low stance for the clothed study rig. All points here are in
# the player's frame. This solver reads travel but never moves the capsule.
const Figure=preload("../mannequin.gd")
const S=preload("../scale.gd")
const SIDES:=[-1.,1.]
const WIDTH:=.155
const STEP:=.355

# Resolve node names once. Keep the arm, leg and marker keys paired.
class Limb:
	var thigh:Node3D
	var shin:Node3D
	var boot:Node3D
	var upper:Node3D
	var lower:Node3D
	var hand:Node3D
	var sole_key:String
	var shoulder_key:String
	var elbow_key:String
	var wrist_key:String

	func _init(p:Dictionary,tag:String)->void:
		thigh=p["Thigh"+tag]
		shin=p["Shin"+tag]
		boot=p["Boot"+tag]
		upper=p["UpperArm"+tag]
		lower=p["Forearm"+tag]
		hand=p["Hand"+tag]
		sole_key="Sole"+tag
		shoulder_key="Shoulder"+tag
		elbow_key="Elbow"+tag
		wrist_key="Wrist"+tag

var _limbs:Array[Limb]
var amount:=0.
var _lower:=0.
var _feet:Array[Vector3]=[Vector3.ZERO,Vector3.ZERO]
var _swing:=-1
var _source:=Vector3.ZERO
var _landing:=Vector3.ZERO
var _time:=0.
var _drive:=Vector3.ZERO
var _planting:=false
var _period:=0.
var _new_stance:=true
var _support:=0.
var _beat:=0.

func _init(parts:Dictionary)->void:
	_limbs=[Limb.new(parts,"L"),Limb.new(parts,"R")]

func clear()->void:
	for limb in _limbs:limb.boot.basis=Basis.IDENTITY
	amount=0.
	_lower=0.
	_swing=-1
	_new_stance=true

func blend(dt:float,target:float,reach:float)->float:
	if target==1. and amount==1.:return 1.
	var seconds:=lerpf(.18,.245,reach)
	# Switching to third person while already crouched should reveal the low pose.
	_lower=target if _lower==0. and target>.8 else move_toward(_lower,target,dt/seconds)
	if _lower<=0.:
		clear()
		return 0.
	amount=smoothstep(0.,1.,_lower)
	return amount

func _start(dir:Vector3,speed:float)->void:
	var across:=absf(dir.x)
	var distance:=STEP-.176*across
	var width:=WIDTH+.048*across
	# Lift the trailing foot first. Lead outwards on a side step.
	var behind:=(_feet[1]-_feet[0]).dot(dir)-dir.x*(2.*width+.02)
	_swing=1 if behind<0. else 0
	var planted:=_feet[1-_swing]
	var side:float=SIDES[_swing]
	var along:=planted.dot(dir)
	var lead:=along+side*width*dir.x
	_period=clampf((.5*distance+lead)/speed,.204,.47)
	# After a turn the supporting boot may already be near the edge
	# of the stance. Land before it trails further than 35 cm.
	var room:=sqrt(maxf(0.,.35*.35-planted.length_squared()+along*along))
	_period=minf(_period,maxf(.16,(along+room)/speed))
	_drive=dir*speed
	_planting=false
	_time=0.
	_source=_feet[_swing]
	_landing=Vector3(side*width,0.,0.)+dir*(.5*distance+speed*_period)
	# Compare the two contacts in the same frame before either foot moves.
	_landing.x=planted.x+side*clampf(side*(_landing.x-planted.x),.181,.51)

func _step(dt:float,travel:Vector3,stride:float,ready:float)->void:
	var speed:=travel.length()
	if _new_stance:
		# The tool side trails. Choose the stance once so changing items
		# or lowering the hands cannot drag a planted foot.
		_feet[0]=Vector3(-WIDTH,0.,-.078 if ready>0. else 0.)
		_feet[1]=Vector3(WIDTH,0.,.103 if ready>0. else 0.)
		_new_stance=false
	_support=0.
	if _swing<0 and speed>.01:_start(travel/speed,speed)
	if _swing>=0:
		# A planted boot cancels the motor's exact displacement. Move only
		# the free boot and let it finish its arc if movement is released.
		var delta:=travel*dt
		_feet[1-_swing]-=delta
		if _planting or travel.distance_squared_to(_drive)>.25*_drive.length_squared():
			# On release or reversal put the foot down where it actually is.
			# Extending the original arc would throw it past the other shin.
			_planting=true
			var foot:=_feet[_swing]-delta
			foot.y=maxf(0.,foot.y-dt*.525)
			_feet[_swing]=foot
			_support=-SIDES[_swing]*sqrt(foot.y/.039)*stride
			if foot.y==0.:_swing=-1
		else:
			_source-=delta
			_landing-=delta
			_time+=dt
			var t:=minf(_time/_period,1.)
			var arc:=sin(PI*t)
			var foot:=_source.lerp(_landing,smoothstep(.06,.94,t))
			foot.y=.039*arc*arc
			_feet[_swing]=foot
			_support=-SIDES[_swing]*arc*stride
			if t>=1.:_swing=-1
	_beat=clampf((_feet[0].z-_feet[1].z)/STEP,-1.,1.)*stride

func solve(rig:Figure,dt:float,travel:Vector3,pitch:float)->void:
	var ready:=rig.reach
	var stride:=rig.stride
	var stairs:=rig._step_blend if rig.on_steps else 0.
	_step(dt,travel,stride,ready)
	var w:=amount
	var motion:=_beat
	var shift:=_support
	if stairs>0.:
		motion=lerpf(motion,rig._step_beat*stride,stairs)
		shift=lerpf(shift,rig._step_balance*stride,stairs)
	var centre:=(_feet[1]+_feet[0])*.5
	var bias:=clampf(centre.z,-.075,.075)*(1.-stairs)*(.91-.69*stride)
	var sway:=.035*shift+centre.x*.44*(1.-stairs)
	var hip:=Vector3(sway+.014*ready*(1.-stride),.557+.014*shift*shift-.005*stride,.186+bias)
	if stairs>0.:hip.y-=stairs*rig._step_drop
	var roll:=-.039*shift-.027*ready
	var lean:=.86+.024*stride-.020*shift*shift
	var twist:=-.16*ready*(1.-.56*stride)-.156*motion+.032*shift
	var nod:=.107+.018*motion*motion
	var beat:=motion
	var gait:=0.
	if w<1.:
		gait=sin(rig.phase)*stride
		var tall:=Vector3(-.023*cos(rig.phase)*stride,S.HIP-(.013+.060*gait*gait)*stride,0.)
		hip=tall.lerp(hip,w)
		lean=lerpf((.081+.021*gait*gait)*stride,lean,w)
		twist=lerpf(-.106*gait,twist,w)
		roll=lerpf(-.025*cos(rig.phase)*stride,roll,w)
		nod=lerpf(.04*stride,nod,w)
		beat=lerpf(gait,motion,w)
	var chest:=Basis(Vector3.BACK,roll)*Basis(Vector3.RIGHT,-lean)*Basis(Vector3.UP,twist)
	var shoulder:=hip+chest.y*(S.SHOULDER-S.HIP)
	# Tilt the neck forward from the collar, then lift the face to look
	# along the path. Don't carry the full spine pitch into the head.
	var head:=Basis(Vector3.RIGHT,-nod)
	var neck:=(head*Vector3(0,S.EYE-S.SHOULDER,-.018*stride)).lerp(
		Vector3(-.009*shift,.136,-.112),w)
	var eyes:=shoulder+neck
	var p:=rig.parts
	rig.arm_state=Vector4(w,beat,.164,ready)
	var anchors:=rig.anchors
	anchors.Hip=hip
	anchors.Eyes=eyes
	anchors.Crown=eyes+Vector3.UP*.12
	p.Pelvis.position=hip
	p.Torso.transform=Transform3D(chest,hip)
	p.Head.transform=Transform3D(head,eyes)
	p.Neck.transform=Transform3D(Figure.frame(neck),shoulder)
	var toe:=w*(.16+.065*(1.-stride))*(1.-stairs)
	for i in 2:
		var side:float=SIDES[i]
		var leg:Vector3=_feet[i]+Vector3(0,.09+rig.foot_y[i],0)
		if w<1.:
			var dir:=travel.normalized()
			var length:=.25*rig.STRIDE_LENGTH*gait*(.64+.36*gait*gait)
			var high:=Vector3(side*(.111+dir.x*gait*.194),.09+.0825*maxf(0.,cos(rig.phase)*side)*stride+rig.foot_y[i],dir.z*length*side)
			leg=high.lerp(leg,w)
		if stairs>0.:leg=leg.lerp(rig._step_feet[i],stairs)
		var root:=hip+Vector3.RIGHT*(.098*side)
		leg=root+(leg-root).limit_length(.89995)
		var limb:=_limbs[i]
		var knee:=Figure.hinge(root,leg,Vector3(side*(.125+.155*w),0,-1),.45,.45)
		limb.thigh.transform=Transform3D(Figure.frame(knee-root),root)
		limb.shin.transform=Transform3D(Figure.frame(leg-knee),knee)
		limb.boot.transform=Transform3D(Basis(Vector3.UP,-side*toe),leg)
		anchors[limb.sole_key]=leg-Vector3.UP*.09
		_arm(rig,limb,side,shoulder+chest.x*(side*S.SPAN*.5),eyes,knee,beat*side,pitch)

func _arm(rig:Figure,limb:Limb,side:float,top:Vector3,eyes:Vector3,knee:Vector3,beat:float,pitch:float)->void:
	var tool:=side>0. and rig.gripping
	var lead:=side<0.
	var raise:=rig.reach
	# Lead with the elbow. Track the outside of the moving knee and let the
	# forearm swing about that elbow instead of reaching for a fixed point.
	var space:=clampf(side*(knee.x-top.x)+.132,.101,.153)
	var back:=.041 if tool else (.061 if not lead else -.030)
	back+=beat*(.059 if tool else .104)
	var elbow:=top+Vector3(side*space,-sqrt(S.ARM*S.ARM-back*back-space*space),back)
	var up:=.014 if tool else lerpf(-.067,.068 if lead else .012,raise)
	up=maxf(up-.04*beat,clampf(knee.y+.128-elbow.y,-.087,.119))
	var inward:=(-.032 if tool else (.066 if lead else .026))*raise
	var wrist:=elbow+Vector3(-side*inward,up,-sqrt(S.FOREARM*S.FOREARM-up*up-inward*inward))
	var view:=Basis.IDENTITY
	if amount<1.:
		view=Basis(Vector3.RIGHT,clampf(pitch,-.64,.52))
		var relaxed:=rig._swing(side,beat,.164,0.) if not rig.gripping else Vector3(side*.085,-.522+.068*absf(beat),-.079+beat*.164)
		var high:=eyes-top+view*Vector3(.18*side,-.226,-.393)
		var reach:=relaxed.lerp(high,raise).limit_length(S.ARM+S.FOREARM-.001)
		var high_elbow:=Figure.hinge(top,top+reach,rig._arm_pole(side,raise),S.ARM,S.FOREARM)
		# Interpolate bone directions, preserving both segment lengths.
		var lower:=(top+reach-high_elbow).slerp(wrist-elbow,amount)
		elbow=top+(high_elbow-top).slerp(elbow-top,amount)
		wrist=elbow+lower
	var fore:=wrist-elbow
	limb.upper.transform=Transform3D(Figure.frame(elbow-top),top)
	limb.lower.transform=Transform3D(Figure.frame(fore),elbow)
	var hand:Basis
	if tool:
		hand=Basis(Vector3.RIGHT,-.144*amount)*Figure.frame(fore,fore.cross(Vector3.RIGHT))
	else:
		var fingers:=fore.normalized()+Vector3(-.085*side,-.18,-.04)
		hand=Figure.frame(fingers)*Basis(Vector3.UP,side*1.22)
		if amount<1.:
			var raised_axis:=view*Vector3(-.25*side,.60,-.79)
			var high:=rig._hanging_hand(side,beat).slerp(Figure.frame(raised_axis)*Basis(Vector3.UP,-side*.37),raise)
			hand=high.slerp(hand,amount)
	limb.hand.transform=Transform3D(hand,wrist)
	var anchors:=rig.anchors
	anchors[limb.shoulder_key]=top
	anchors[limb.elbow_key]=elbow
	anchors[limb.wrist_key]=wrist
