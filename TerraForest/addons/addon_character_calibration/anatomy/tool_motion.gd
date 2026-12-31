# SPDX-License-Identifier: 0BSD
# Original pose data CC0-1.0. Both lab views share timing and item state.
extends RefCounted

const Hatchet=preload("hatchet.gd")
const Straight=preload("right_straight.gd")
const Bucket=preload("bucket_pose.gd")
const Third=preload("third_person.gd")

# Contact and return marks in sixtieths of a second. Match the actions
# already used by the game. One motion, fitted by the carried handle.
const SWING:={
	1:Vector2(50,102),2:Vector2(34,66),3:Vector2(28,60),
	4:Vector2(6,16.8),5:Vector2(34,84),6:Vector2(26,66),
}
const PLACE:=Vector2(26,54) # FP_Place_Relaxed
const SCOOP:=Vector2(58.2,144)
const POUR:=Vector2(73.2,168)
enum Action { NONE, STRIKE, POINT, BUCKET, PUNCH }
enum Contact { AIR, STONE, FLESH, WOOD, SOIL }
var _third:=Third.new()
var _full_body:=false
var bucket:=Bucket.new()
var support:Bucket
var kind:=Action.NONE
var item:=0
var elapsed:=0.
var contact:=0.
var duration:=0.
var resisted := false
var hard_stop := false
var arc:RefCounted
var active:bool:
	get:return kind!=Action.NONE
var _gesture:Mesh
var _saved:Mesh
var _hidden:=false
var _hold:=false
var _source:Mesh
var rest:RefCounted
var twist:=Transform3D.IDENTITY
var grip:=false
var yaw:=0.

# Construct the whole hand frame once from the desired handle and cutting
# directions. Changing a model never moves the fingers or the socket.
static func frame(seat:Vector3,handle:Vector3,edge:Vector3)->Transform3D:
	var y:=handle.normalized()
	var x:=edge.slide(y).normalized()
	var palm:=Basis(x,y,x.cross(y))*Hatchet.shaft_frame().transposed()
	return Transform3D(palm,seat-palm*Hatchet.SOCKET)

var _load:=frame(Vector3(.265,.014,-.244),Vector3(.38,1.,.08),Vector3(0,0,-1))
# The middle of the original hatchet cutting edge crosses the aim ray
# at the contact mark, before the wrist follows through below it.
var _bite:=frame(Vector3(.150,-.060,-.388),Vector3(-.39,.82,-.20),Vector3(-.51,-.45,-1))
var _past:=frame(Vector3(.131,-.082,-.381),Vector3(-.432,.80,-.343),Vector3(-.54,-.48,-1))
var _free:=frame(Vector3(.159,-.103,-.336),Vector3(-.30,.86,-.286),Vector3(-.60,-.26,-1))

# Build this once when the study human is shown, outside the input path.
func prepare(c:Node)->void:
	if c.study_hands==null or c.study_hands.current==_source:return
	_source=c.study_hands.current
	rest=c.study_hands.rest
	_third.prepare(c.body)
	_gesture=Straight.make_gesture(_source,c.body.open_right_hand().surface_get_array_len(0),Straight.Shape.POINT)

func release()->void:
	_hold=false

func start(c:Node,point:bool,hold:=false)->void:
	if active:return
	resisted = false
	hard_stop = false
	item=c.held_item
	_full_body=c.third and not c.body.local_view
	var marks:Vector2
	if point:
		kind=Action.POINT
		marks=PLACE
		if not _full_body:
			_saved=c.body.parts.HandR.mesh
			prepare(c)
	elif _full_body and item==0:
		kind=Action.PUNCH
		marks=Vector2(Straight.CONTACT,Straight.DURATION)*60.
	elif item==401 and bucket.prepare(c):
		kind=Action.BUCKET
		support=bucket
		bucket.begin(c)
		marks=POUR if bucket.pouring else SCOOP
	elif SWING.has(item):
		kind=Action.STRIKE
		marks=SWING[item]
	else:return
	elapsed=0.
	contact=marks.x/60.
	duration=marks.y/60.
	_hold=hold
	if _full_body:
		if point or kind==Action.PUNCH:_third.begin(c.body,point,item!=0)
	c.presentation.gesture=self
	c.presentation.invalidate_pose()

func cancel(c:Node,completed:=false)->void:
	if not active:return
	if _full_body:_third.end()
	_full_body=false
	if support:
		support.end(c,completed)
		support=null
	var hand:MeshInstance3D=c.body.parts.HandR
	if _saved and hand.mesh==_gesture:hand.mesh=_saved
	if _hidden:c._update_grip()
	if _saved and rest.right==_gesture:rest.right=_saved
	_hidden=false
	_saved=null
	kind=Action.NONE
	c.presentation.gesture=null
	c.presentation.invalidate_pose()

# One owner per action. The sliding pick advances with lab contact checks.
# Other gestures advance on presentation. Neither changes recorded poses.
func advance(c:Node,dt:float)->void:
	elapsed+=dt
	if _hold:elapsed=minf(elapsed,contact)
	if item!=c.held_item or not c.body.human or _full_body!=c.third or _full_body==c.body.local_view \
			or (not _full_body and (c.body.reach<.999 or (not c.hands and not c.action_presenter()))) or (c.player and (c.player.swimming or c.player.climbing)):
		cancel(c)
		return
	if elapsed>=duration-.000001:
		cancel(c,true)
		return
	grip=item!=0
	if support:support.advance(c,elapsed,_full_body)
	if kind==Action.POINT and not _full_body:
		var hand:MeshInstance3D=c.body.parts.HandR
		grip=item!=0 and (elapsed<.115 or elapsed>.785)
		if grip:
			if _hidden:
				hand.mesh=_saved
				c._update_grip()
				_hidden=false
		else:
			if item:
				c.held_visual.visible=false
				_hidden=true
			elif c.body.empty_pose:rest.right=_gesture
			if hand.mesh!=_gesture:hand.mesh=_gesture
			hand.set_blend_shape_value(0,smoothstep(.045,.31,elapsed)*(1.-smoothstep(.57,.84,elapsed)))
	c.presentation.invalidate_pose()

func pose_third(rig:Node3D,pitch:float)->void:
	if not _full_body:return
	match kind:
		Action.STRIKE:_third.swing(rig,pitch,elapsed,contact,duration,item)
		Action.PUNCH:_third.punch(rig,pitch,elapsed)
		Action.POINT:_third.point(rig,pitch,elapsed,item!=0)
		Action.BUCKET:_third.lift(rig,support)

func wrist(base:Transform3D,beat:float,centre:Vector3,offset:Vector3)->Transform3D:
	var target:Transform3D
	if support:
		target=support.wrist(base)
		yaw=.26*support.weight
	elif kind==Action.STRIKE and arc and arc.style:
		target=arc.single(base,_bite,elapsed,contact,duration,resisted,item,hard_stop)
		yaw=arc.yaw
	elif kind==Action.STRIKE:target=_strike(base)
	else:target=_point(base,beat)
	var pivot:=centre-offset*.68
	var turn:=Basis(Vector3.UP,yaw)
	twist=Transform3D(turn,pivot-turn*pivot)
	return target

# Keep both ends continuous with the actual breathing/walking pose.
# The arm loads first, accelerates late, then the head carries past
# contact for a few frames before the wrist lifts it out again.
func _strike(base:Transform3D)->Transform3D:
	var t:=elapsed/contact
	var back:=(elapsed-contact)/(duration-contact)
	# A confirmed blow checks the head briefly, then rejoins the same
	# recovery. The contact clock and the next legal input never change.
	if resisted and back>0.:
		back *= smoothstep(.035,.31,back)
	var load_amount:=smoothstep(0.,.61,t)
	var x:=clampf((t-.61)/.39,0.,1.)
	var drive:=x*x/.82 if x<.82 else 1.-(1.-x)*(1.-x)/.18
	var settle:=smoothstep(.26,1.,back)
	var target:Transform3D
	if t<1.:
		target=base.interpolate_with(_load,load_amount).interpolate_with(_bite,drive)
		target.origin.y+=.112*drive*(1.-drive)
	elif hard_stop:
		var ring := sin(67.*(elapsed-contact))*exp(-19.*(elapsed-contact))
		target = _bite.interpolate_with(_free,smoothstep(.0,.32,back))
		target.origin += Vector3(.005,.023,.036)*ring
	elif back<.12:target=_bite.interpolate_with(_past,smoothstep(0.,.12,back))
	elif back<.42:target=_past.interpolate_with(_free,smoothstep(.12,.42,back))
	else:target=_free
	target=target.interpolate_with(base,settle)
	var lead:=smoothstep(.52,.98,t)*(1.-smoothstep(.09,.91,back))
	yaw=.35*lead-.083*load_amount*(1.-smoothstep(.55,.82,t))
	if item==4:
		# The assembly tool uses the game's short work tap.
		target=base.interpolate_with(target,.28)
		yaw*=.28
	return target

func _point(base:Transform3D,beat:float)->Transform3D:
	var t:=elapsed
	var reach:=smoothstep(.035,contact,t)*(1.-smoothstep(.51,.87,t))
	yaw=0.
	if item:
		# Pass below the bottom of the view before changing surfaces. The
		# actual slot, inventory and player grip stay selected throughout.
		var lower:float=maxf(1.-smoothstep(0.,.24,t),smoothstep(.675,.90,t))
		var low:=Transform3D(Basis(Vector3.RIGHT,-.65)*base.basis,Vector3(.258,-.36,-.104))
		if grip:return base.interpolate_with(low,clampf(2.*(1.-lower),0.,1.))
		base=rest.wrist(1.,beat)
		base.origin=base.origin.lerp(low.origin,clampf(lower*2.,0.,1.))
	var aim:=Vector3(-.53,.48,-.77).normalized()
	var across:=Vector3(.85,.21,-.47).slide(aim).normalized()
	var target:=Transform3D(Basis(across,aim,across.cross(aim)),Vector3(.145,-.101,-.272))
	var pose:=base.interpolate_with(target,reach)
	pose.origin.y-=.03*4.*reach*(1.-reach)
	yaw=.115*reach
	return pose
