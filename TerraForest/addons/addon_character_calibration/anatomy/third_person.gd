# SPDX-License-Identifier: 0BSD
# Original movement data CC0-1.0. All directions are in player space (-Z forward).
extends RefCounted

const Figure=preload("../mannequin.gd")
const S=preload("../scale.gd")
const Straight=preload("right_straight.gd")
const Bucket=preload("bucket_pose.gd")

var _fist:ArrayMesh
var _point:ArrayMesh
var _left_point:ArrayMesh
var _hand:MeshInstance3D
var _saved:Mesh
var _centre:=Vector3.ZERO
var _half:=Vector3.ZERO

# Build the digit blends once with the survivor. Never read a hand back
# from the renderer, create a mesh, or rebuild a grip on a mouse press.
func prepare(rig:Figure)->void:
	var right:=rig.open_right_hand()
	var left:=rig.open_left_hand()
	var count:int=right.surface_get_array_len(0)
	_fist=Straight.make_gesture(right,count,Straight.Shape.FIST)
	_point=Straight.make_gesture(right,count,Straight.Shape.POINT)
	_left_point=Straight.make_gesture(left,left.surface_get_array_len(0),Straight.Shape.POINT)

func begin(rig:Figure,pointing:bool,left:bool)->void:
	_hand=rig.parts.HandL if left else rig.parts.HandR
	_saved=_hand.mesh
	_hand.mesh=_left_point if left else (_point if pointing else _fist)
	_hand.set_blend_shape_value(0,0.)

func end()->void:
	if not _hand:return
	if _hand.mesh==_point or _hand.mesh==_left_point or _hand.mesh==_fist:_hand.mesh=_saved
	_hand=null
	_saved=null

# Turn about the spine rather than orbiting the hips or the chase camera.
# The arm roots travel with the vest and the gaze stays on the work.
func _turn(rig:Figure,yaw:float,dip:float,roll:float)->void:
	var p:=rig.parts
	var torso:Node3D=p.Torso
	var neck:Node3D=p.Neck
	var head:Node3D=p.Head
	var nod:=Basis(Vector3.RIGHT,-dip)
	torso.basis=nod*torso.basis*Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,roll)
	_centre=torso.position+torso.basis.y*(S.SHOULDER-S.HIP)
	_half=torso.basis.x*(S.SPAN*.5)
	var rise:=Basis(Vector3.RIGHT,-dip*.36)*(head.position-neck.position)
	head.transform=Transform3D(Basis(Vector3.RIGHT,-dip*.23)*head.basis,_centre+rise)
	neck.transform=Transform3D(Figure.frame(rise),_centre)

# Blend the two link directions independently. The elbow leads the tool head.
# Always rebuild from this frame's gait, never the previous frame of the action.
func _arm(rig:Figure,right:bool,upper:Vector3,lower:Vector3,w:float,roll:float,flex:=0.)->void:
	var p:=rig.parts
	var a:Node3D=p.UpperArmR if right else p.UpperArmL
	var b:Node3D=p.ForearmR if right else p.ForearmL
	var hand:Node3D=p.HandR if right else p.HandL
	var top:=_centre+_half if right else _centre-_half
	# Once extended, the authored directions fully determine the arm.
	# Only read and blend the gait during the entry and recovery.
	var u:=upper.normalized()
	var f:=lower.normalized()
	if w<1.:
		u=a.basis.y.slerp(u,w)
		f=b.basis.y.slerp(f,w)
	var across:=f.cross(Vector3.RIGHT)*(1. if right else -1.)
	var goal:=Basis(Vector3.RIGHT,flex)*Figure.frame(f,across)*Basis(Vector3.UP,roll)
	if w<1.:
		var palm:=Basis(Quaternion(b.basis.y,f))*hand.basis
		goal=palm.slerp(goal,w)
	var elbow:=top+u*S.ARM
	a.transform=Transform3D(Figure.frame(u),top)
	b.transform=Transform3D(Figure.frame(f),elbow)
	hand.transform=Transform3D(goal,elbow+f*S.FOREARM)

func _guard(rig:Figure,w:float,retract:float)->void:
	_arm(rig,false,Vector3(-.34,-.88,-.36+.44*retract),
		Vector3(.24,.69+.26*retract,-.86),w,-.32)

func punch(rig:Figure,pitch:float,t:float)->void:
	var wind:=smoothstep(0.,.068,t)*(1.-smoothstep(.068,.155,t))
	var drive:=Straight._drive(t)
	var back:=smoothstep(.19,.254,t)*.17+smoothstep(.227,.402,t)*.83
	var strike:=drive*(1.-back)
	var arm:=smoothstep(0.,.095,t)*(1.-smoothstep(.26,Straight.DURATION,t))
	var lead:=smoothstep(.038,.172,t)*(1.-smoothstep(.213,.425,t))
	_hand.set_blend_shape_value(0,smoothstep(0.,.098,t)*(1.-smoothstep(.262,.448,t)))
	_turn(rig,.54*lead-.14*wind,.098*lead-.032*wind,.062*lead)
	var aim:=Basis(Vector3.RIGHT,clampf(pitch,-.55,.47)*strike)
	var u:=Vector3(.32,-.86,.13).lerp(Vector3(-.105,-.095,-1.),strike)
	var f:=Vector3(-.24,.62,-.80).lerp(Vector3(-.36,.18,-1.),strike)
	_arm(rig,true,aim*u,aim*f,arm,-.20-1.06*strike)
	_guard(rig,smoothstep(0.,.14,t)*(1.-smoothstep(.235,.47,t)),lead)

func swing(rig:Figure,pitch:float,t:float,hit:float,finish:float,item:int)->void:
	# Carry the tool out to the side on the load. Drive the head forward
	# as the chest turns. Keep the arm moving past the contact mark.
	var wind:=t/hit
	var back:=(t-hit)/(finish-hit)
	if item==4:
		# Only six ticks to contact. The elbow stays low, with the
		# rotation coming from the forearm instead of an overhead lift.
		var work:=smoothstep(.06,1.08,wind)
		var tap:=smoothstep(0.,.83,wind)*(1.-smoothstep(.06,1.,back))
		_turn(rig,.075*tap,.036*tap,0.)
		var reach:=Basis(Vector3.RIGHT,clampf(pitch,-.40,.38)*.6)
		_arm(rig,true,reach*Vector3(.34,-.81,-.77),reach*Vector3(-.15,.42-.45*work,-1.),
			.83*tap,-.095,-.21*work)
		_guard(rig,.14*tap,work)
		return
	var raise:=smoothstep(0.,.58,wind)
	var shoulder:=smoothstep(.39,.94,wind)
	var drive:=smoothstep(.585,1.08,wind)
	var follow:=smoothstep(.0,.24,back)
	var release:=smoothstep(.26,1.,back)
	var weight:=raise*(1.-release)
	var turn:=(-.43*raise+.91*shoulder+.095*follow)*(1.-smoothstep(.16,.91,back))
	_turn(rig,turn,(-.072*raise+.235*shoulder+.046*follow)*(1.-release),
		(.143*raise-.217*shoulder)*(1.-release))
	var aim:=Basis(Vector3.RIGHT,clampf(pitch,-.54,.48)*drive)
	var u:=Vector3(.65,.24,-.79).lerp(Vector3(.56,-.335,-.91),shoulder)
	var f:=Vector3(.03,.93,-.33).normalized().slerp(Vector3(-.21,.04,-1.).normalized(),drive)
	u+=Vector3(-.13,-.46,.06)*follow
	f+=Vector3(-.14,-.31,.07)*follow
	var flex:=(.045-.325*drive)*(1.-.4*follow)
	_arm(rig,true,aim*u,aim*f,weight,-.13-.19*drive,flex)
	_guard(rig,smoothstep(0.,.62,wind)*(1.-smoothstep(.18,.93,back)),shoulder)

func point(rig:Figure,pitch:float,t:float,left:bool)->void:
	var side:=-1. if left else 1.
	var w:=smoothstep(.035,.43,t)*(1.-smoothstep(.51,.89,t))
	_hand.set_blend_shape_value(0,smoothstep(.04,.31,t)*(1.-smoothstep(.57,.84,t)))
	_turn(rig,side*.26*w,.035*w,0.)
	var aim:=Basis(Vector3.RIGHT,clampf(pitch,-.69,.55))
	_arm(rig,not left,aim*Vector3(-side*.16,-.05,-1.),aim*Vector3(-side*.26,.08,-1.),w,-.95*side)
	if left:_arm(rig,true,Vector3(.30,-.91,.16),Vector3(0,-.40,-1.),w,0.)
	else:_guard(rig,.42*w,w)

# Work from the physical bail. Rotate the pail around its ears, then fit
# the supporting hand to the moving floor of the pail, as in first person.
func lift(rig:Figure,bucket:Bucket)->void:
	var w:=bucket.lift
	var tip:=bucket.tip/deg_to_rad(100.)
	_turn(rig,-.11*w,(.14 if not bucket.pouring else .035)*w,.02*w)
	var right:Node3D=rig.parts.HandR
	var left:Node3D=rig.parts.HandL
	# Lift the bail from the elbow. Keeping the hand in line with the
	# forearm requires the bail to swing relative to the pail.
	var axes:=bucket.grip_basis()
	var lead:=.48 if bucket.pouring else .12
	var upper:=Vector3(-.19,-.81+lead*tip,-.56-.30*tip)
	var elbow:Node3D=rig.parts.ForearmR
	var start:Node3D=rig.parts.UpperArmR
	var root:=_centre+_half
	var u:=start.basis.y.slerp(upper.normalized(),w)
	var f:=elbow.basis.y.slerp(axes.y,w)
	var joint:=root+u*S.ARM
	start.transform=Transform3D(Figure.frame(u),root)
	elbow.transform=Transform3D(Figure.frame(f),joint)
	var palm:=right.basis.slerp(axes,w)
	palm=Basis(Quaternion(palm.y,f))*palm
	right.transform=Transform3D(palm,joint+f*S.FOREARM)
	var support:=bucket.off_hand(left.transform,right.transform,_centre-_half)
	_support(rig,support,bucket.pole,bucket.weight)

func _support(rig:Figure,pose:Transform3D,pole:Vector3,w:float)->void:
	var p:=rig.parts
	var a:Node3D=p.UpperArmL
	var b:Node3D=p.ForearmL
	var hand:Node3D=p.HandL
	var top:=_centre-_half
	var wrist:=top+(pose.origin-top).limit_length(S.ARM+S.FOREARM-.001)
	var elbow:=Figure.hinge(top,wrist,(b.position-top).normalized().lerp(pole,w),S.ARM,S.FOREARM)
	a.transform=Transform3D(Figure.frame(elbow-top),top)
	b.transform=Transform3D(Figure.frame(wrist-elbow),elbow)
	hand.transform=Transform3D(pose.basis,wrist)
