# SPDX-License-Identifier: 0BSD
# Gesture key poses CC0-1.0. No gameplay mutation or input handling.
extends RefCounted

const Figure=preload("../mannequin.gd")
const S=preload("../scale.gd")
const Palm=preload("palm_item.gd")
const Hatchet=preload("hatchet.gd")
const Motion=preload("tool_motion.gd")
const Straight=preload("right_straight.gd")

var rest:RefCounted
var carry:=Palm.new()
var _reading:=Palm.up_frame(Vector3(-.15,.88,-1.))
var twist:=Transform3D.IDENTITY
var grip:=false
var pole:=Vector3(-1.,-.51,.35)
var support:RefCounted:
	get:return self if _left else null
var _left:=false
var details:=preload("supply_details.gd").new()
var _reach:Mesh
var _pinch:Mesh
var _working:Mesh
var _book:=false
var _old:Mesh
var _saved:Mesh
var _verb:=""
var _elapsed:=0.
var _duration:=0.
var _raise:=0.
var _tip:=0.
var _full_body:=false
var active:bool:
	get:return not _verb.is_empty()

func prepare(c:Node)->void:
	rest=c.study_hands.rest
	carry.prepare(c)
	if not _reach:_reach=Straight.make_gesture(rest.left,c.body.open_left_hand().surface_get_array_len(0),Straight.Shape.SUPPORT)

func fit(c:Node,span:float,action:String)->void:
	_book=action=="book"
	var verb:=action
	if action in ["tin","berries"]:
		verb="serve"
		if not _pinch:_pinch=Straight.make_gesture(rest.left,c.body.open_left_hand().surface_get_array_len(0),Straight.Shape.PINCH)
	elif action=="book":verb="read"
	carry.fit(c.held_visual,span,verb,c.body.local_view and c.body.reach>=.999,c.held_item)
	details.fit(c.held_visual,c.body.parts.HandL,action)

func begin(c:Node,action:String)->void:
	_verb=action
	_elapsed=0.
	_raise=0.
	_tip=0.
	_full_body=c.third
	_left=action in ["pickup","interact","read","serve"]
	grip=c.body.gripping and (c.body.carry_pose!=carry or not carry.palm_up) and action in ["pickup","interact"]
	_duration=1.30
	if _left:
		var hand:MeshInstance3D=c.body.parts.HandL
		_saved=hand.mesh
		_old=rest.left
		_working=_pinch if action=="serve" else _reach
		rest.left=_working
		hand.mesh=_working
		hand.set_blend_shape_value(0,0.)
		if action in ["pickup","interact"]:_duration=.64 if action=="pickup" else .51
	c.presentation.gesture=self
	c.presentation.invalidate_pose()

func cancel(c:Node)->void:
	if not active:return
	if _left:
		if rest.left==_working:rest.left=_old
		if c.body.parts.HandL.mesh==_working:c.body.parts.HandL.mesh=_saved
		_working=null
		_saved=null
		_old=null
	details.clear()
	_left=false
	_verb=""
	c.presentation.gesture=null
	c.presentation.invalidate_pose()

func advance(c:Node,dt:float)->void:
	_elapsed+=dt
	if _elapsed>=_duration-.000001:
		cancel(c)
		return
	var t:=_elapsed/_duration
	_raise=smoothstep(.02,.42,t)*(1.-smoothstep(.64,.99,t))
	_tip=smoothstep(.29,.50,t)*(1.-smoothstep(.58,.78,t))
	if _left:
		var open:=smoothstep(.025,.35,t)*(1.-smoothstep(.47,.67,t))
		if _verb=="read":open=_raise
		if _verb=="serve":open=smoothstep(.08,.31,t)*(1.-smoothstep(.64,.88,t))
		c.body.parts.HandL.set_blend_shape_value(0,open)
		if _verb=="read" or _verb=="serve":details.animate(t)
	c.presentation.invalidate_pose()

func _at_mouth(mouth:Vector3,third:bool)->Transform3D:
	if _verb=="drink":
		# Tip about the spout rather than letting it orbit about the wrist.
		var axis:=Vector3(-.25,.84,-.09).normalized().slerp(Vector3(-.40,-.22,.93).normalized(),_tip)
		var offset:=Vector3(.06,-.015,-.10)*(1.-_tip)
		var spout:=mouth+offset
		var elbow:=Vector3(-.86,.24,-1.).lerp(Vector3(-.72,.84,-.45) if third else Vector3(-.90,.43,-.68),_tip)
		return Motion.frame(spout-axis*carry.rim.distance_to(Hatchet.SOCKET),axis,elbow)
	if third:
		# Cradle the food against the turned-in palm, fingers toward the
		# cheek. Pivot around the bite instead of holding a level tray.
		var fingers:=Vector3(-.56,.84,-.10).normalized()
		var inward:=Vector3(-.36,-.016,.93).slide(fingers).normalized()
		var cradle:=Basis(fingers.cross(-inward),fingers,-inward)
		var target:=mouth+Vector3(.012,-.008,-carry.radius*.79)+Vector3(.024,-.042,-.065)*(1.-_tip)
		return Transform3D(cradle,target-cradle*carry.hold)
	var up:=carry.frame(Vector3(-.79,.16,-.72))
	var bite:=mouth+Vector3(.032,-.032,-.055)*(1.-_tip)
	bite+=Vector3(.016,-.024,-carry.bite_depth)
	return Transform3D(up,bite-up*carry.hold)

func _page(centre:Vector3)->Transform3D:
	var basis:=_reading
	if _verb=="read":basis*=carry.page_frame.transposed()
	return Transform3D(basis,centre-basis*carry.hold)

func wrist(base:Transform3D,_beat:float,_centre:Vector3,_offset:Vector3)->Transform3D:
	if _verb=="pickup" or _verb=="interact":
		base.origin+=Vector3(.042,-.052,.011)*_raise
		return base
	var target:Transform3D
	match _verb:
		"read":target=_page(Vector3(.069 if _book else .023,-.064,-.351))
		"serve":
			var axes:=carry.frame(Vector3(-.66,.03,-1.))
			var seat:=Vector3(.076,-.086,-.338)-axes*carry.rim
			target=Transform3D(axes,seat)
		"drink":target=_at_mouth(Vector3(.042,-.067,-.124),false)
		"eat":target=_at_mouth(Vector3(.025,-.081,-.099),false)
		_:target=_page(Vector3(.01,-.11,-.31))
	var pose:=base.interpolate_with(target,_raise)
	# With a portion the container stays close. Extending it through the
	# bite arc would lock the elbow before the other hand can reach in.
	var arc:=Vector3(.016,.016,-.024) if _verb=="serve" else Vector3(.049,.028,-.074)
	pose.origin+=arc*4.*_raise*(1.-_raise)
	return pose

# Keep the tin or wrapper in the right hand. Approach its top with
# the left fingertips, pinch a portion, lift and recover independently.
func _serve(base:Transform3D,right:Transform3D,mouth:Vector3)->Transform3D:
	var t:=_elapsed/_duration
	var take:=smoothstep(.02,.33,t)*(1.-smoothstep(.71,.99,t))
	var eat:=smoothstep(.34,.62,t)
	var aligned:=Straight.Rest.mirror_trial and not _full_body
	var start:=Vector3(.68,.21,-.70) if aligned else Vector3(.91,.16,-.42)
	var finish:=Vector3(.78,.60,-.18) if aligned else Vector3(.73,.63,.24)
	var reach:=start.normalized().slerp(finish.normalized(),eat)
	var side:=reach.cross(Vector3.UP).normalized()
	var pose:=Basis(side,reach,side.cross(reach))
	if aligned:
		pose*=Basis(Vector3.UP,.39)
		mouth.z=-.194
	var pinch:=right*carry.rim+Vector3(-.012,.010,0.)
	var tip:=pinch.lerp(mouth,eat)+Vector3(-.025,.038,0.)*4.*eat*(1.-eat)
	var wrist:=tip-pose*details._portion.position
	return base.interpolate_with(Transform3D(pose,wrist),take)

func off_hand(base:Transform3D,right:Transform3D)->Transform3D:
	var pose:Transform3D
	# Relax the original low hand, then rotate the forearm toward the
	# supported item. Preserve the contact point under the fingertips.
	if _verb=="serve":
		pose=_serve(base,right,Vector3(-.021,-.079,-.112))
		pole=-pose.basis.y+Vector3(-.16,-.09,.04)
		return pose
	if _verb=="read":
		# Follow the page plane. Support the outward leaf of the book or
		# the lower left of the single envelope from behind.
		var page:=right.basis*carry.page_frame
		var x:=carry.page_size.x*(1.12 if _book else .41)
		var z:=.024+(-.5 if _book else .5)*carry.page_size.y
		var edge:=right*carry.hold+page*Vector3(x,-.029,z)
		# Follow the moving edge, but aim at its final reading orientation.
		# A tilted envelope can cross 180 degrees relative to the resting
		# wrist and reverse the shortest rotation mid-reach.
		var basis:=(_reading if not _full_body else page)*Basis(Vector3.BACK,.36)
		pose=Transform3D(basis,edge-basis.y*.086)
	else:
		var down:=-.34 if _verb=="pickup" else .08
		var axis:=Vector3(.3,down,-1.).normalized()
		var lateral:=Vector3(.77,.35,.08).slide(axis).normalized()
		var depth:=.434-.095*smoothstep(.46,.79,_elapsed/_duration)
		pose=Transform3D(Basis(lateral,axis,lateral.cross(axis)),Vector3(-.085,down*.39,-depth))
	var result:=base.interpolate_with(pose,_raise)
	pole=-result.basis.y+Vector3(-.16,-.09,.04)
	result.origin.y-=.036*4.*_raise*(1.-_raise)
	return result

func _solve(rig:Figure,right:bool,target:Transform3D,weight:float)->void:
	var upper:Node3D=rig.parts.UpperArmR if right else rig.parts.UpperArmL
	var fore:Node3D=rig.parts.ForearmR if right else rig.parts.ForearmL
	var hand:Node3D=rig.parts.HandR if right else rig.parts.HandL
	var start:=upper.position
	var goal:=hand.transform.interpolate_with(target,weight)
	var wrist:=start+(goal.origin-start).limit_length(S.ARM+S.FOREARM-.001)
	var elbow_guide:=Vector3(1. if right else -1.,-.85,.29)
	var guide:=(fore.position-start).normalized().lerp(elbow_guide,weight)
	# Use the nearest elbow on the two-bone solution circle. Align the
	# forearm to the metacarpals without sliding food away from the lips.
	var straight:Vector3=wrist-goal.basis.y*S.FOREARM-start
	guide=guide.lerp(straight.normalized(),.78*weight)
	var joint:=Figure.hinge(start,wrist,guide,S.ARM,S.FOREARM)
	upper.basis=Figure.frame(joint-start)
	fore.transform=Transform3D(Figure.frame(wrist-joint),joint)
	hand.transform=Transform3D(goal.basis,wrist)

func pose_third(rig:Figure,pitch:float)->void:
	if not _full_body:return
	var head:Node3D=rig.parts.Head
	var centre:=head.position
	if _verb in ["pickup","interact"]:
		var goal:=Vector3(-.065,-.14,-.52)
		var dip:=-.38 if _verb=="pickup" else .0
		var aim:=Basis(Vector3.RIGHT,clampf(pitch+dip,-1.1,.6))
		var pose:=Transform3D(aim*Figure.frame(Vector3(.31,-.1,-.94)),centre+aim*goal)
		_solve(rig,false,pose,_raise)
		return
	var nod:=.36 if _verb=="read" else .12
	if _verb=="drink":nod-=.30*_tip
	head.basis=Basis(Vector3.RIGHT,-nod*_raise)*head.basis
	if _verb=="serve":
		var axes:=carry.frame(Vector3(-.62,.04,-1.))
		_solve(rig,true,Transform3D(axes,centre+Vector3(.068,-.258,-.31)-axes*carry.rim),_raise)
		var left:Node3D=rig.parts.HandL
		var goal:=_serve(left.transform,rig.parts.HandR.transform,centre+head.basis*Vector3(-.019,-.086,-.119))
		_solve(rig,false,goal,1.)
	elif _verb in ["read","use"]:
		_solve(rig,true,_page(centre+Vector3(.024,-.26,-.33)),_raise)
		if _left:
			var hand:Node3D=rig.parts.HandL
			var pose:=off_hand(hand.transform,rig.parts.HandR.transform)
			_solve(rig,false,pose,1.)
	else:
		var mouth:=centre+head.basis*Vector3(.014,-.079,-.112)
		_solve(rig,true,_at_mouth(mouth,true),_raise)
