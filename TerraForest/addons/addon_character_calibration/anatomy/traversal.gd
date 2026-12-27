# SPDX-License-Identifier: 0BSD
# Original study poses CC0-1.0. All parts stay in body space. The motor
# supplies the ladder it already hit and remains the only movement owner.
extends RefCounted

const Figure=preload("../mannequin.gd")
const S=preload("../scale.gd")
# tools/bake_ladder.gd places twelve 65 mm treads on 280 mm centres.
const FIRST:=.215
const SPACE:=.28
const LAST:=11
var ladder:=Transform3D.IDENTITY
var swim_speed:=0.
var _stroke:=0.
var _swimming:=false

func reset()->void:
	_swimming=false
	_stroke=0.
	swim_speed=0.

func _arm(rig:Figure,tag:String,shoulder:Vector3,wrist:Vector3,guide:Vector3,palm:Basis)->void:
	var hand:=shoulder+(wrist-shoulder).limit_length(S.ARM+S.FOREARM-.001)
	var elbow:=Figure.hinge(shoulder,hand,guide,S.ARM,S.FOREARM)
	rig.bone("UpperArm"+tag,shoulder,elbow)
	rig.bone("Forearm"+tag,elbow,hand)
	if rig.swimming:
		# Follow the forearm at the back of the stroke instead of folding
		# the palm forward through the wrist as the elbow recovers.
		var axis:=(hand-elbow).normalized()
		var angle:=palm.y.angle_to(axis)
		if angle>.50:
			var align:=Quaternion(palm.y,axis)
			palm=Basis(Quaternion.IDENTITY.slerp(align,1.-.50/angle))*palm
	rig.parts["Hand"+tag].transform=Transform3D(palm,hand)
	rig.anchors["Shoulder"+tag]=shoulder
	rig.anchors["Elbow"+tag]=elbow
	rig.anchors["Wrist"+tag]=hand

func _leg(rig:Figure,tag:String,root:Vector3,ankle:Vector3,guide:Vector3)->void:
	var foot:=root+(ankle-root).limit_length(.899)
	var knee:=Figure.hinge(root,foot,guide,.45,.45)
	rig.bone("Thigh"+tag,root,knee)
	rig.bone("Shin"+tag,knee,foot)
	rig.parts["Boot"+tag].position=foot
	rig.anchors["Sole"+tag]=foot-Vector3.UP*.09

func _trunk(rig:Figure,hip:Vector3,chest:Basis,eyes:Vector3,head:Basis)->Vector3:
	var centre:=hip+chest.y*(S.SHOULDER-S.HIP)
	rig.anchors={"Hip":hip,"Eyes":eyes,"Crown":eyes+head.y*.12}
	rig.parts.Pelvis.position=hip
	rig.parts.Torso.transform=Transform3D(chest,hip)
	rig.bone("Neck",centre,eyes)
	rig.parts.Head.transform=Transform3D(head,eyes)
	return centre

# Each hand has alternate rungs. Hold a stationary rung for half a cycle
# while the other hand lifts clear. Descending retraces the same contacts.
func _rung(height:float,target:float,parity:float,scale:float)->Vector2:
	var pair:=((height+target)/scale-FIRST-SPACE*parity)/(2.*SPACE)
	var index:=floorf(pair)
	var u:=smoothstep(.25,.75,pair-index)
	var rung:=clampf(2.*(index+u)+parity,0.,LAST)
	return Vector2((FIRST+SPACE*rung)*scale-height,4.*u*(1.-u))

func _climb(rig:Figure)->void:
	var height:=-ladder.origin.y
	var scale:=ladder.basis.y.length()
	var side_axis:=ladder.basis.x
	var normal:=ladder.basis.z
	var lateral:=clampf(-ladder.origin.dot(side_axis),-.135,.135)
	var face:=Basis(side_axis,Vector3.UP,normal)
	var beat:=sin((height/scale-FIRST)*PI/SPACE)
	var hip:=Vector3.UP*(S.HIP-.045)+side_axis*(.025*beat)-normal*.058
	var chest:=face*Basis(Vector3.RIGHT,-.16)*Basis(Vector3.UP,.055*beat)
	var eyes:=Vector3.UP*S.EYE-normal*.129+side_axis*(.015*beat)
	var shoulder:=_trunk(rig,hip,chest,eyes,face*Basis(Vector3.RIGHT,.15))
	var centre:=ladder.origin+Vector3.UP*height+side_axis*lateral
	var top:=smoothstep(3.12*scale,3.54*scale,height+1.5)
	var release:=smoothstep(2.07*scale,2.77*scale,height)
	for side:int in [-1,1]:
		var tag:="R" if side>0 else "L"
		var hand:=_rung(height,1.596,1. if side>0 else 0.,scale)
		var boot:=_rung(height,.188,0. if side>0 else 1.,scale)
		# Complete the step onto the ledge instead of reaching above the
		# final rail. The motor takes over the exit at the original height.
		var wrist:=centre+side_axis*(side*(.205+.035*hand.y))+normal*(.098+.113*hand.y)
		wrist.y=hand.x-.078
		# Rise onto the final tread. Once the rail is below reach, free
		# the arm into a balanced, slightly bent extension.
		var free:=face*Vector3(.32*side,1.21,-.328)
		wrist=wrist.lerp(free,release)
		var fingers:=Vector3(-.12*side,1.-.82*top,-.68-.24*top-.24*hand.y)
		var guide:=face*Vector3(.66*side,-.93,.55)
		_arm(rig,tag,shoulder+chest.x*(side*S.SPAN*.5),wrist,guide,face*Figure.frame(fingers))
		var ankle:=centre+side_axis*(side*.137)+normal*(.17+.115*boot.y)
		ankle.y=boot.x+.09
		_leg(rig,tag,hip+Vector3.RIGHT*(.098*side),ankle,face*Vector3(.48*side,0.,-1.))

func _swim(rig:Figure,dt:float,speed:float)->void:
	if not _swimming:reset()
	_swimming=true
	swim_speed=move_toward(swim_speed,smoothstep(.22,2.7,speed),dt*2.7)
	var drive:=swim_speed
	_stroke=fmod(_stroke+dt*lerpf(2.9,5.75,drive),TAU)
	var stretch:=cos(_stroke)
	var sweep:=sin(_stroke)
	var roll:=.19*stretch*drive
	var chest:=Basis(Vector3.RIGHT,-.18-.88*drive)*Basis(Vector3.UP,roll)
	var eyes:=Vector3(0,S.EYE-.076*drive+.011*sweep,0)
	var centre:=eyes+Vector3(0,-.214,.062+.057*drive)
	var hip:=centre-chest.y*(S.SHOULDER-S.HIP)
	_trunk(rig,hip,chest,eyes,Basis(Vector3.RIGHT,-.09*drive)*Basis(Vector3.BACK,-.08*stretch*drive))
	var kick:=sin(_stroke*2.-.42)
	for side:int in [-1,1]:
		var tag:="R" if side>0 else "L"
		var phase:float=stretch*side
		var pull:float=sweep*side
		var top:=centre+chest.x*(side*S.SPAN*.5)
		# Reach forward, draw the palm under the water, sweep out and
		# recover above it. At rest use shorter sculling arcs on both sides.
		var paddle:=Vector3(side*(.30+.108*pull),1.36+.043*phase,-.303-.075*phase)
		var arc:=Vector3(side*(.291+.119*maxf(0.,-pull)-.138*phase),1.43-.186*pull,-.175-.401*phase)
		var wrist:=paddle.lerp(arc,drive)
		var guide:=Vector3(side,.15-.78*pull,.35)
		var fingers:=Vector3(side*(.16-.41*phase),-.17-.38*pull,-1.).normalized()
		var lateral:=fingers.cross(Vector3.UP).normalized()
		var palm:=Figure.frame(fingers,lateral)*Basis(Vector3.UP,side*(.12-.29*pull))
		_arm(rig,tag,top,wrist,guide,palm)
		var root:=hip+Vector3.RIGHT*(side*.098)
		var tread:=Vector3(.065*side,-.764+.098*phase,.232+.094*pull)
		var flutter:=Vector3(.034*side,-.283+kick*.143*side,.766+.041*side*kick)
		_leg(rig,tag,root,root+tread.lerp(flutter,drive),Vector3(.15*side,-drive,drive-1.))

func solve(rig:Figure,dt:float,travel:Vector3)->void:
	# Presentation interpolates the entire solved body once. No second
	# camera-relative wrist solve that would slide a hand along a rung.
	rig.arm_state=Vector4.ZERO
	if rig.climbing:
		_swimming=false
		_climb(rig)
	else:_swim(rig,dt,Vector2(travel.x,travel.z).length())
