# SPDX-License-Identifier: 0BSD
# Survivor authoring limits in degrees and centimetres. Model-specific art
# controls, independent of items, camera and the runtime pose solver.
extends RefCounted

const Hand = preload("../hand_rig/hand_controls.gd")
const BODY = ["Crouch %","Lean","Turn","Side bend","Look across","Look up"]
const ARM = ["Outward cm","Height cm","Forward cm","Elbow guide","Shoulder lift"]
const SPAN = [Vector2(0,100),Vector2(-12,48),Vector2(-46,46),Vector2(-21,21),
	Vector2(-57,57),Vector2(-36,38),Vector2(-36,52),Vector2(-56,54),Vector2(-8,58),
	Vector2(-32,42),Vector2(-8,19)]
const COUNT := 64
const WIDTH := 29
const NAMES = ["Rest","Ready","Reach","Lift","Low","Carry"]
const SOCKET = ["L","R"]
const MIN_BEND := 10.
const MAX_BEND := 142.
const SPEED = [110.,95.,150.,100.,180.,160.,124.,136.,136.,150.,70.]
var rest := {}
var length := Vector2.ZERO
var leg := Vector2.ZERO
var evaluations := 0

func bind(bones:Array) -> bool:
	rest.clear()
	for row in bones:
		rest[row[0]]=Vector3(row[2],row[3],row[4])
	for side in SOCKET:
		var s:String="_"+side
		length=Vector2(rest["Forearm"+s].length(),rest["Twist"+s].length()+rest["Hand"+s].length())
		leg=Vector2(rest["Shin"+s].length(),rest["Foot"+s].length())
		# The fitted grip shader has its hinge 26 cm back from the wrist.
		if not length.is_equal_approx(Vector2(.30,.26)) or absf(leg.x-.45)>.001 or absf(leg.y-.44)>.001:return false
	return bones.size()==57

static func offset(side:int) -> int:
	return 6+side*WIDTH

static func channel(i:int) -> int:
	return i if i<6 else 6+(i-6)%WIDTH

static func span(i:int) -> Vector2:
	var k:=channel(i)
	return SPAN[k] if k<11 else Hand.limits(k-11)

static func label(i:int) -> String:
	if i<6:return BODY[i]
	var k:=channel(i)
	return ("Left " if i<35 else "Right ")+(ARM[k-6] if k<11 else Hand.label(k-11))

# Original poses are CC0-1.0.
static func preset(k:int) -> Array:
	var a:Array=[
		[0,2,0,0,0,0], [3,6,0,0,0,0], [10,13,-13,1,7,-4],
		[0,-4,0,0,0,13], [82,34,7,0,-5,-13], [7,7,0,0,0,-6]][k].duplicate()
	for side in 2:
		var right:=side==1
		var m:Array=[
			[9,-53,9,14,0,0,3,-8],
			[-3,-21,32,14,0,4,0,3],
			[-6,-4,52,10,1,2,-3,19] if right else [7,-30,29,18,0,5,0,5],
			[4,32,35,13,5,0,0,7],
			[1,-25,40,16,2,6,0,12],
			[-3,-15,36,13,0,3,1,6]][k]
		a.append_array(m)
		a.append_array(Hand.preset("Relaxed").slice(3))
	return a

static func wrist_load(flex:float,side:float,roll:float)->Vector3:
	return Vector3(flex/(50. if flex<0 else 55.),side/(22. if side<0 else 25.),roll/115.)

static func request_error(a:Array) -> String:
	if a.size()!=COUNT:return "Expected a complete body and two hands"
	for i in COUNT:
		if typeof(a[i]) not in [TYPE_INT,TYPE_FLOAT] or not is_finite(a[i]):return label(i)+" must be finite"
		var bounds:=span(i)
		if a[i]<bounds.x or a[i]>bounds.y:return "%s outside %s to %s"%[label(i),bounds.x,bounds.y]
	if Vector3(a[1]/48.,a[2]/46.,a[3]/21.).length_squared()>1.18:
		return "Spine at combined limit. Reduce lean, turn or side bend."
	if absf(a[2]+a[4])>82. or absf(a[1]-a[5])>72.:
		return "Gaze at limit. Share the turn or lift the chest."
	for side in 2:
		var j:=offset(side)+5
		var why:=Hand.reject(a.slice(j,j+24))
		var who:="Left " if side==0 else "Right "
		if why:return who+why
		# Flexion, deviation and axial twist share a limited working range.
		var bend:=wrist_load(a[j],a[j+1],a[j+2])
		if bend.length_squared()>1.00001:return who+"wrist at combined limit. Ease deviation or turn the forearm."
	return ""

# Reconstruct the triangle in its bend plane, keeping both links rigid.
# Transport a known pole from forward to aim. Projecting world down fails
# when the target passes underneath the shoulder.
static func joint(base:Vector3,tip:Vector3,pole:Vector3,segments:Vector2) -> Vector3:
	var d:=base.distance_to(tip)
	var aim:=(tip-base)/d
	var along:=(segments.x*segments.x-segments.y*segments.y+d*d)/(2.*d)
	var height:=sqrt(maxf(0.,segments.x*segments.x-along*along))
	return base+aim*along+pole.slide(aim).normalized()*height

# Avoid losing a small rotation to an almost-parallel shortcut. All
# uses are unit vectors and their opposite directions are outside the rig.
static func arc(start:Vector3,finish:Vector3)->Quaternion:
	var axis:=start.cross(finish)
	return Quaternion(axis.x,axis.y,axis.z,1.+start.dot(finish)).normalized()

static func angles(x:float,y:float,z:float) -> Basis:
	return Basis.from_euler(Vector3(deg_to_rad(x),deg_to_rad(y),deg_to_rad(z)))

func trunk(a:Array,world:Dictionary) -> void:
	var seat:float=a[0]*.01
	var pelvis:=Transform3D(angles(-a[1]*.18,a[2]*.16,0),rest.Pelvis+Vector3(0,-.008-.36*seat,.205*seat))
	world.Root=Transform3D.IDENTITY
	world.Pelvis=pelvis
	var parent:=pelvis
	var i:=0
	for key in ["Lumbar","Spine","Chest","Neck","Head"]:
		var w:float=[.41,.74,1.,1.,1.][i]
		var gaze:float=[0.,0.,0.,.42,1.][i]
		var basis:=angles(-a[1]*w+a[5]*gaze,a[2]*w+a[4]*gaze,-a[3]*w)
		parent=Transform3D(basis,parent*rest[key])
		world[key]=parent
		i+=1

func legs(world:Dictionary,side:int) -> Dictionary:
	var s:String="_"+SOCKET[side]
	var sign_side:=1. if side else -1.
	var hip:Vector3=world.Pelvis*rest["Thigh"+s]
	var ankle:Vector3=rest.Pelvis+rest["Thigh"+s]+rest["Shin"+s]+rest["Foot"+s]
	var knee:=joint(hip,ankle,Vector3(.145*sign_side,0,-1),leg)
	var upper:=(knee-hip).normalized()
	var lower:=(ankle-knee).normalized()
	var bend:=rad_to_deg(upper.angle_to(lower))
	var tilt:=rad_to_deg(lower.angle_to(Vector3.DOWN))
	var flex:=rad_to_deg(upper.angle_to(-world.Pelvis.basis.y))
	if bend>130. or tilt>40. or flex>116. or hip.distance_to(ankle)>leg.x+leg.y:
		return {"error":"Leg at limit. Reduce crouch or return toward centre."}
	world["Thigh"+s]=Transform3D(Basis(arc(rest["Shin"+s].normalized(),upper)),hip)
	world["Shin"+s]=Transform3D(Basis(arc(rest["Foot"+s].normalized(),lower)),knee)
	world["Foot"+s]=Transform3D(Basis.IDENTITY,ankle)
	return {"hip":hip,"knee":knee,"ankle":ankle,"bend":bend,"tilt":tilt,"flex":flex}

func arm(a:Array,world:Dictionary,side:int) -> Dictionary:
	var j:=offset(side)
	var s:String="_"+SOCKET[side]
	var who:="Right " if side else "Left "
	var out:=Vector3.RIGHT if side else Vector3.LEFT
	var sign_side:=out.x
	var chest:Transform3D=world.Chest
	var delta:=Vector3(a[j]*sign_side,a[j+1],-a[j+2])*.01
	var d:=delta.length()
	var lo:=sqrt(length.length_squared()+2.*length.x*length.y*cos(deg_to_rad(MAX_BEND)))
	var hi:=sqrt(length.length_squared()+2.*length.x*length.y*cos(deg_to_rad(MIN_BEND)))
	if d<lo-.000001 or d>hi+.000001:
		return {"error":who+"reach. "+("Move the hand away from the shoulder." if d<lo else "Bring the wrist closer or lean in."),
			"reach_cm":Vector2(lo,hi)*100.}
	var aim:=delta/d
	if aim.z>.27 or (aim.dot(out)<-.64 and aim.z>-.48):
		return {"error":who+"shoulder at limit. Move the wrist forward."}
	var rise:float=a[j+4]+13.*smoothstep(.08,.47,delta.y)
	var advance:float=11.*smoothstep(.24,.53,-delta.z)
	var collar:=Transform3D(chest.basis*angles(0,advance*sign_side,rise*sign_side),chest*rest["Clavicle"+s])
	var shoulder:Vector3=collar*rest["UpperArm"+s]
	var tip:=shoulder+chest.basis*delta
	var guide:=Basis(arc(Vector3.FORWARD,aim))*Basis(Vector3.BACK,sign_side*deg_to_rad(a[j+3]))*Vector3.DOWN
	var elbow:=joint(shoulder,tip,chest.basis*guide,length)
	var upper:=(elbow-shoulder).normalized()
	var lower:=(tip-elbow).normalized()
	var lift:=rad_to_deg(upper.angle_to(-chest.basis.y))
	if lift>154. or upper.dot(chest.basis.z)>.66 or upper.dot(chest.basis*out)<-.54:
		return {"error":who+"upper arm at limit. Lower the hand or guide the elbow out."}
	var hinge:=upper.cross(lower).normalized()*sign_side
	var neutral:=Basis(lower.cross(hinge),lower,hinge)
	var roll:=neutral*Basis(Vector3.UP,deg_to_rad(a[j+7]*sign_side))
	var hand:=roll*Basis(Vector3.BACK,deg_to_rad(a[j+6]*sign_side))*Basis(Vector3.RIGHT,-deg_to_rad(a[j+5]))
	var socket:=Basis(Vector3.BACK*sign_side,out,Vector3.UP)
	var arm_frame:=Basis(arc(chest.basis*out,upper))*chest.basis
	var fore:=Basis(arc(upper,lower))*arm_frame
	var turn:=arc(Vector3.UP,hand.transposed()*lower)
	var end:=arc(hand.transposed()*lower,hand.transposed()*upper)*turn
	world["Clavicle"+s]=collar
	world["UpperArm"+s]=Transform3D(arm_frame,shoulder)
	world["Deltoid"+s]=Transform3D(collar.basis.slerp(arm_frame,.55),shoulder)
	world["Forearm"+s]=Transform3D(fore,elbow)
	world["Twist"+s]=Transform3D(fore.slerp(roll*socket.transposed(),.72),elbow+lower*rest["Twist"+s].length())
	world["Hand"+s]=Transform3D(hand*socket.transposed(),tip)
	return {"shoulder":shoulder,"elbow":elbow,"tip":tip,"wrist":Transform3D(hand,tip),
		"turn":turn,"end":end,"bend":rad_to_deg(upper.angle_to(lower)),"lift":lift,
		"reach":d/hi,"guide":chest.basis*guide,"palm":tip+hand.y*.094}

static func gap(a:Vector3,b:Vector3,c:Vector3,d:Vector3) -> float:
	var p:=Geometry3D.get_closest_points_between_segments(a,b,c,d)
	return p[0].distance_to(p[1])

static func clearance(arms:Array,legs_pose:Array,w:Dictionary) -> String:
	var face:Vector3=w.Head*Vector3(0,.068,-.032)
	var centre:Vector3=w.Chest*Vector3(0,.01,0)
	for side in 2:
		var a:Dictionary=arms[side]
		var b:Dictionary=arms[1-side]
		var who:="Right " if side else "Left "
		var start:Vector3=a.shoulder.lerp(a.elbow,.4)
		for edge in [[start,a.elbow,.051],[a.elbow,a.tip,.042],[a.tip,a.palm,.056]]:
			var c:Vector3=edge[0]
			var d:Vector3=edge[1]
			var r:float=edge[2]
			if Geometry3D.get_closest_point_to_segment(face,c,d).distance_to(face)<.116+r:
				return who+"arm meets the head. Move forward or outward."
			if gap(c,d,centre,w.Pelvis.origin)<.136+r:
				return who+"arm meets the torso. Guide the elbow outward."
			for leg_pose in legs_pose:
				if gap(c,d,leg_pose.hip,leg_pose.knee)<.078+r:
					return who+"arm meets a thigh. Raise the hand."
			if gap(c,d,b.shoulder,b.elbow)<.052+r or gap(c,d,b.elbow,b.tip)<.040+r:
				return who+"arm crosses the opposite arm. Increase spacing."
	return ""

func solve(a:Array) -> Dictionary:
	evaluations+=1
	var reason:=request_error(a)
	if reason:return {"error":reason}
	var world:={}
	trunk(a,world)
	var limbs:=[]
	var lower:=[]
	for side in 2:
		var leg_pose:=legs(world,side)
		if leg_pose.has("error"):return leg_pose
		lower.append(leg_pose)
		var limb:=arm(a,world,side)
		if limb.has("error"):return limb
		limbs.append(limb)
	reason=clearance(limbs,lower,world)
	if reason:return {"error":reason}
	return {"bones":world,"arms":limbs,"legs":lower}

static func blend(a:Array,b:Array,t:float) -> Array:
	var result:=[]
	var u:=smoothstep(0.,1.,t)
	for i in COUNT:result.append(a[i] if a[i]==b[i] else lerpf(a[i],b[i],u))
	return result
