# SPDX-License-Identifier: 0BSD
# Original two-hand motion CC0-1.0. Optical frame or player-local full body.
extends RefCounted

const Hatchet = preload("hatchet.gd")
const REAR := Vector3(-.012,-.117,0.)
const GUIDE := Vector3(-.012,-.003,0.)
const TIP := Vector3(.123811,.124069,.000624)
const SCALE := .665/.35
const MIRROR := Basis.FLIP_X
const LEFT_SOCKET := MIRROR*Hatchet.SOCKET
const Motion = preload("tool_motion.gd")
const Contact = Motion.Contact
const AIR := Contact.AIR
const STONE := Contact.STONE
const RUSH_LEAD := .135
const FLESH := Contact.FLESH
const WOOD := Contact.WOOD
const CONTACT := 50./60.
const FINISH := 102./60.

# The right hand leads up by the pick. Derive the left butt grip from
# that solved wrist. The opt-in stroke updates both seats before IK.
class ButtGrip extends RefCounted:
	var pole := Vector3(.4,-1.,0.)
	var right := Vector3(.66,-1.,.04)
	var follow := false
	var spread := 0.
	var offset:Transform3D
	# Start from the old two-arm reach solution. Only the supporting hand
	# moves around the wood. Never feed its new reach back into the swing.
	var rolling := false
	var diagonal := false
	var loaded_pick := false
	var roll := 0.
	var along:Vector3
	func roll_on_shaft(hand:Transform3D,axis:Vector3,shoulder:Vector3,limit:float) -> Transform3D:
		var radius := hand.basis*LEFT_SOCKET
		var pivot := hand.origin+radius
		var turn := Basis(axis,roll)
		if (pivot-turn*radius).distance_squared_to(shoulder)>limit*limit:
			# The wrist traces a circle normal to the shaft. Intersect it
			# with the sphere of reachable positions before the arm solve.
			var arm := pivot-shoulder
			var out := radius.slide(axis)
			var centre := arm.slide(axis)
			var scale := 2.*out.length()*centre.length()
			if scale<.000001:return hand
			var bound := (arm.length_squared()+radius.length_squared()-limit*limit-2.*arm.dot(axis)*radius.dot(axis))/scale
			var arc := acos(clampf(bound,-1.,1.))
			var mid := out.signed_angle_to(centre,axis)
			turn = Basis(axis,clampf(roll,mid-arc,mid+arc))
		hand.basis = turn*hand.basis
		hand.origin = pivot-hand.basis*LEFT_SOCKET
		return hand
	func elbow(_side:float) -> Vector3:
		return right
	# Find the nearest common reach limit along the sight line. Neither
	# elbow can then move the hand off the shaft, even when crouching.
	func fit_pair(guide:Transform3D,r:Vector3,l:Vector3,reach:float) -> Transform3D:
		var second := guide*offset
		var rear := second.origin
		# Let the elbows follow the palm roll when the shoulders turn.
		# Keep a downward bias through the change of direction.
		if follow:
			right = Vector3(.66,-1.,.04)-guide.basis.y*.56
			pole = Vector3(.4,-1.,0.)-second.basis.y*.54
			if spread>0.:
				pole.x -= spread*1.83
				right.x += spread*1.27
		guide.origin.z += maxf(0.,maxf(_shortfall(guide.origin-r,reach),_shortfall(rear-l,reach)))
		if rolling:
			second = roll_on_shaft(guide*offset,guide.basis*along,l,reach)
			# Keep the bend plane clear of the shoulder-to-wrist axis
			# when the lower grip passes beside the lens.
			if loaded_pick:pole = Vector3(.10,-1.12,.34)-second.basis.y
			else:pole = (Vector3(.42,-.02,.88) if diagonal else Vector3(.18,-.46,0.))-second.basis.y
			offset = guide.affine_inverse()*second
		return guide
	func _shortfall(v:Vector3,reach:float) -> float:
		return -v.z-sqrt(maxf(0.,reach*reach-v.x*v.x-v.y*v.y))
	func off_hand(_base:Transform3D,guide:Transform3D) -> Transform3D:
		return guide*offset

var support := ButtGrip.new()
var rest := support
var carry:Hatchet
var grip := false
var twist := Transform3D.IDENTITY
var mounted := false
var full_body := false
var strike_goal := Vector3.ZERO
var response := AIR
var motion:Motion
var arc:RefCounted
var haft:RefCounted
var axe := false
var shovel := false
var _saved:Mesh
var _axe_mesh:Mesh
var left:Mesh
var _open:Mesh
var _attachment:Transform3D
var _right:Basis
var _carry:Transform3D
var _gather:Transform3D
var _high:Transform3D
var _bite:Transform3D
var _past:Transform3D
var _out:Transform3D
var _clock := 0.
var _step := 0.
# WorldActions already splits the displayed interval exactly at impact.
# The yard instead drives its own physics clock and interpolates for display.
var presentation_clock := false
# Neither breathing nor a change in gait alters the rigid grip at rest.
# Save both palm seats before fit_pair rolls the lower hand for reach.
var _idle := false
var _ready_wrist:Transform3D
var _ready_offset:Transform3D
var _swing := false
var _sway := Vector2.ZERO
var _look := Vector2.ZERO

static func pose(seat:Vector3,handle:Vector3,edge:Vector3)->Transform3D:
	var y := handle.normalized()
	var x := edge.slide(y).normalized()
	return Transform3D(Basis(x,y,x.cross(y)),seat)

func _init() -> void:
	var frame := Hatchet.shaft_frame().transposed()
	_right = Basis(Vector3.UP,.33)*frame
	var rear := Basis(Vector3.UP,1.05)*Basis.FLIP_Z*frame*MIRROR
	var a := Transform3D(_right,(GUIDE-REAR)*SCALE-_right*Hatchet.SOCKET)
	var b := Transform3D(rear,-(rear*LEFT_SOCKET))
	support.offset = a.affine_inverse()*b
	_carry = pose(Vector3(-.117,-.187,-.278),Vector3(.79,.435,-.39),Vector3(-.09,-.02,-1.))
	_gather = pose(Vector3(-.095,-.198,-.260),Vector3(.80,.51,-.28),Vector3(.21,.22,-1.))
	_high = pose(Vector3(-.075,-.171,-.308),Vector3(.69,.78,.12),Vector3(.21,.57,-1.))
	_bite = pose(Vector3.ZERO,Vector3(.67,.415,-.61),Vector3(-.59,-.12,-.84))
	var head := _bite.basis*((TIP-REAR)*SCALE)
	_bite.origin = Vector3(-head.x,-head.y,-.221)
	_past = pose(Vector3(-.196,-.270,-.243),Vector3(.67,-.03,-.68),Vector3(-.76,-.66,-.75))
	_out = pose(Vector3(-.125,-.223,-.220),Vector3(.86,.18,-.34),Vector3(-.09,-.30,-1.))

func mount(c:Node,clock:Motion,long_axe:=false) -> void:
	if mounted:return
	if presentation_clock:c.body.shaft_motion=self
	full_body = c.third
	strike_goal = Vector3.ZERO
	motion = clock
	axe = long_axe
	arc = clock.arc
	_saved = c.held_visual.mesh
	var point := TIP
	if axe:
		const Axe = preload("long_axe.gd")
		if not _axe_mesh:_axe_mesh = Axe.new().make()
		c.held_visual.mesh = _axe_mesh
		point = Axe.EDGE
	var steel := _bite.basis*((point-REAR)*SCALE)
	_bite.origin = Vector3(-steel.x,-steel.y,-.221)
	carry = c.body.carry_pose
	_open = c.study_hands.rest.left
	left = c.study_hands.shaft_guide()
	if haft:
		haft.mount(c,axe,point)
		left = haft.left.mesh
	c.study_hands.rest.left = left
	c.body.parts.HandL.mesh = left
	_attachment = c.held_visual.transform
	var axes := _right.transposed().scaled(Vector3.ONE*SCALE)
	c.held_visual.transform = Transform3D(axes,Hatchet.SOCKET-axes*GUIDE)
	_look = Vector2(c.look_yaw,c.look_pitch)
	_sway = Vector2.ZERO
	_swing = false
	response = AIR
	_idle = false
	mounted = true
	c.presentation.gesture = self
	c.presentation.invalidate_pose()

func release(c:Node) -> void:
	if not mounted:return
	if c.body.shaft_motion==self:c.body.shaft_motion=null
	if full_body:c.presentation.invalidate_body_pose()
	full_body = false
	if haft:haft.release()
	if c.study_hands.rest.left==left:c.study_hands.rest.left = _open
	if c.body.parts.HandL.mesh==left:c.body.parts.HandL.mesh = _open
	if c.held_item==(5 if shovel else (2 if axe else 1)):
		c.held_visual.transform = _attachment
		if axe:c.held_visual.mesh = _saved
	_saved = null
	if c.presentation.gesture==self:c.presentation.gesture = null
	c.presentation.invalidate_pose()
	mounted = false
	_swing = false
	twist = Transform3D.IDENTITY

const QUICK := Vector2(38,84)
const CHOP := Vector2(40,90)
const THRUST := Vector2(23,66)
const DIG := Vector2(36,120)

func begin(c:Node) -> void:
	if not mounted:return
	var marks:Vector2 = Vector2(motion.contact,motion.duration)*60.
	if shovel:
		if not (full_body and presentation_clock):marks = DIG if haft.digging else THRUST
	elif axe:marks = CHOP if haft and haft.chop else Vector2(44,94)
	elif haft and haft.quick:marks = QUICK
	motion.contact = marks.x/60.
	motion.duration = marks.y/60.
	response = AIR
	_clock = 0.
	_idle = false
	_swing = true
	c.presentation.gesture = self

# The F8 pick and working axe own a single physics clock. Resolve the real target before
# sampling the closing frame, including when several draws share a tick.
func drive_tick(c:Node,dt:float) -> void:
	if not _swing or not motion.active or not haft or not haft.physics_drive():return
	_step = dt
	_step_clock(c,dt)
	if _swing and absf(motion.elapsed-motion.contact)<.000001:
		motion.elapsed = motion.contact
		_clock = motion.contact

# Use the same sub-frame time for the impact and the optical recoil.
func impact_age() -> float:
	return maxf(0.,_clock-motion.contact)

func _step_clock(c:Node,dt:float) -> void:
	motion.advance(c,dt)
	_clock = motion.elapsed
	_swing = motion.active
	if not _swing and mounted:c.presentation.gesture = self

func advance(c:Node,dt:float) -> void:
	if haft:
		haft.lap_clearance = 0. if c.body.using_view_arms() else c.body._stance_weight*smoothstep(.86,1.43,-c.look_pitch)
	if motion.active:
		if not presentation_clock and _swing and haft and haft.physics_drive():
			_clock = motion.elapsed
			if c.interpolate_motion and _clock>0.:
				_clock += _step*Engine.get_physics_interpolation_fraction()
		else:_step_clock(c,dt)
	if full_body:
		# Interpolated draws share the physics tick, never its previous
		# weight shift. Restore the gait once more at the end of recovery.
		if _swing or _clock>0.:c.presentation.invalidate_body_pose()
		if not _swing:_clock=0.
		return
	var now := Vector2(c.look_yaw,c.look_pitch)
	var delta := Vector2(wrapf(now.x-_look.x,-PI,PI),now.y-_look.y)
	if c.body.using_view_arms():delta.y=0.
	_sway = _sway.lerp((delta/maxf(.001,dt)).limit_length(3.)*.017,1.-exp(-dt*11.))
	_look = now

const Body = preload("../mannequin.gd")
const Scale = preload("../scale.gd")

# One rigid shaft in player space. The actual work ray stays under the
# motor's control. Keep the two palm seats fixed to the sliding grip.
func pose_third(rig:Node3D,pitch:float) -> void:
	if not full_body or not haft:return
	var p:Dictionary = rig.parts
	var torso:Node3D = p.Torso
	var hip:Vector3 = p.Pelvis.position
	var low := 1.-smoothstep(.565,.96,hip.y)
	var t:float = _clock if _swing else 0.
	var hit:float = motion.contact if _swing else CONTACT
	var end:float = motion.duration if _swing else FINISH
	var wind := minf(1.,t/hit)
	var after := maxf(0.,(t-hit)/(end-hit))
	var gather := smoothstep(.02,.65,wind)
	var fall := clampf((wind-.62)/.38,0.,1.)
	var drive := fall*fall
	var withdraw := smoothstep(.22,.96,after)
	var raise := gather*(1.-smoothstep(.59,.96,wind))
	var lean := smoothstep(.55,1.,wind)*(1.-withdraw)
	var load := smoothstep(.18,.56,wind)*(1.-smoothstep(.52,.92,wind))
	var carry := gather*(1.-withdraw)
	var effort:float = low*(1.-rig.stride if not rig.on_steps else 0.)
	var chop:bool = haft.chop
	var toss := 0.
	if shovel:
		load = smoothstep(.02,.49,wind)*(1.-smoothstep(.48,.98,wind))
		lean = smoothstep(.42,1.,wind)*(1.-smoothstep(.12,.53 if haft.digging else .77,after))
		if response==Contact.SOIL:
			toss = smoothstep(.26,.65,after)*(1.-smoothstep(.68,1.,after))
		raise = load+.66*toss
		carry = load+lean+toss
		effort = clampf(1.-rig.stride,0.,1.) if not rig.on_steps else 0.
	elif chop:
		gather = smoothstep(.015,.55,wind)
		drive = haft.axe_drive(wind)
		raise = gather*(1.-smoothstep(.495,.945,wind))
		load = smoothstep(.045,.528,wind)*(1.-smoothstep(.49,.936,wind))
		lean = smoothstep(.484,1.,wind)*(1.-smoothstep(.135,.82,after))
		carry = gather*(1.-smoothstep(.21,.98,after))
		effort = clampf(1.-rig.stride,0.,1.) if not rig.on_steps else 0.
	elif haft.diagonal:
		if haft.loaded_pick:
			# Hips turn before the drop. Keep the boots planted as the
			# knees absorb the stop, then straighten during extraction.
			load = smoothstep(0.,.405,wind)*(1.-smoothstep(.398,.836,wind))
			raise = smoothstep(.022,.46,wind)*(1.-smoothstep(.443,.895,wind))
			lean = smoothstep(.426,1.045,wind)*(1.-smoothstep(.17,.79,after))
			carry = load+lean
		effort = clampf(1.-rig.stride,0.,1.) if not rig.on_steps else 0.
	# Rise onto the rear leg, transfer over the front boot, then unload.
	# The gait supplies both contacts. No foot, camera or capsule translation.
	if effort>0. and carry>0.:
		if shovel:
			hip+=effort*Vector3(.053*raise-.037*lean,lerpf(-.024,.046,low)*load-lerpf(.109 if haft.digging else .047,.034,low)*lean+.038*toss,.05*raise-.089*lean)
		elif chop:
			# Sink into the rear leg in a standing wind-up. A low cutter
			# rises from the squat to make room for the returning haft.
			hip+=effort*Vector3(.048*load-.061*lean,lerpf(-.034,.072,low)*load-.054*lean,.043*load-.078*lean)
		elif haft.loaded_pick:
			var settle := sin(PI*smoothstep(0.,.208,after))
			hip+=effort*Vector3(.059*load-.064*lean,lerpf(-.037,.059,low)*load-lerpf(.074,.042,low)*lean-.015*settle,.064*load-.127*lean)
		elif haft.diagonal:
			hip+=effort*Vector3(.056*load-.048*lean,lerpf(-.034,.062,low)*load-.05*lean,.057*load-.101*lean)
		else:hip+=effort*Vector3(.048*load-.043*lean,.091*load-.046*lean,.052*load-.138*lean)
		p.Pelvis.position=hip
		torso.position=hip
		for side in [-1,1]:
			var tag := "L" if side<0 else "R"
			var root := hip+Vector3(.098*side,0,0)
			var boot:Vector3 = p["Boot"+tag].position
			var pole:Vector3 = p["Shin"+tag].position-p["Thigh"+tag].position
			var axis:Vector3 = boot-p["Thigh"+tag].position
			# Preserve the gait's bend plane when the player starts walking.
			var knee := Body.hinge(root,boot,pole.slide(axis.normalized()),.45,.45)
			rig.bone("Thigh"+tag,root,knee)
			rig.bone("Shin"+tag,knee,boot)
	var dip := (.44+.09*smoothstep(.32,.54,-pitch))*lean-.28*load
	var yaw := -.37*raise+.42*lean
	if shovel:
		dip = ((.66-.48*low) if haft.digging else (.22-.09*low))*lean-.075*load-.09*toss
		yaw = -.33*load-.21*lean-.48*toss
	elif chop:
		dip = (.29-.096*low+.23*smoothstep(.03,.61,-pitch))*lean-.12*load
		yaw = -.61*raise+.55*lean
	elif haft.loaded_pick:
		yaw = -.11-.43*raise+.58*lean
		dip = (.416+.092*smoothstep(.29,.57,-pitch))*lean-.177*load
	elif haft.diagonal:
		yaw = -.57*raise+.44*lean
	torso.basis=Basis(Vector3.RIGHT,-dip)*torso.basis*Basis(Vector3.UP,yaw)*Basis(Vector3.BACK,.065*raise-.04*lean)
	var centre := hip+torso.basis.y*(Scale.SHOULDER-Scale.HIP)
	var half := torso.basis.x*(Scale.SPAN*.5)
	var neck:Vector3 = p.Head.position-p.Neck.position
	neck=Basis(Vector3.RIGHT,-.32*dip)*neck
	p.Head.transform=Transform3D(Basis(Vector3.RIGHT,-.33*dip)*p.Head.basis,centre+neck)
	p.Neck.transform=Transform3D(Body.frame(neck),centre)

	var shaft:Transform3D
	if shovel:shaft = haft.body_shaft(centre,pitch,low,wind,after,strike_goal,response)
	elif chop:shaft = _axe_shaft(centre,pitch,low,gather,drive,wind,after)
	else:shaft = _pick_shaft(centre,pitch,low,gather,drive,wind,after,withdraw)
	var right:Transform3D = haft.sample(haft.ready,t,hit,end,response,support,shaft)
	var left_pose:Transform3D = right*support.offset
	# Let the supporting wrist turn around the wood before applying the
	# shared reach limit. Keep the elbow below the shoulder as the body turns.
	var pole := Vector3(-.26,-1.,.18)
	if haft.diagonal:
		var pivot := shaft.origin
		var axis := shaft.basis.y
		var shoulder := centre-half
		var fore := pivot-Body.hinge(shoulder,pivot,pole,Scale.ARM,Scale.FOREARM+.05)
		var turn := left_pose.basis.y.slide(axis).signed_angle_to(fore.slide(axis),axis)
		left_pose.basis=Basis(axis,turn)*left_pose.basis
		left_pose.origin=pivot-left_pose.basis*LEFT_SOCKET
	# Move the entire tool to the intersection of both arms' reach.
	# Clamping the wrists separately would pull the palms off the haft.
	const LIMIT := Scale.ARM+Scale.FOREARM-.002
	var correction := Vector3.ZERO
	for i in 4:
		var r := right.origin+correction-(centre+half)
		correction+=r.limit_length(LIMIT)-r
		var l := left_pose.origin+correction-(centre-half)
		correction+=l.limit_length(LIMIT)-l
		if r.length_squared()<=LIMIT*LIMIT and l.length_squared()<=LIMIT*LIMIT:break
	right.origin+=correction
	left_pose.origin+=correction
	var rear := Vector3(.42,-.57,.82)-right.basis.y*1.17 if shovel else Vector3(.95,-.85,.56)
	if haft.diagonal:rear-=right.basis.y*.7
	_grasp(rig,"R",centre+half,right,rear)
	var elbow := Vector3(-.86,-1.,.51)
	if haft.diagonal:elbow=pole
	elif support.rolling:
		left_pose = support.roll_on_shaft(left_pose,shaft.basis.y,centre-half,LIMIT)
		elbow = Vector3(-.82,-.7,.3)-left_pose.basis.y*.46
	_grasp(rig,"L",centre-half,left_pose,elbow)

func _diagonal_shaft(centre:Vector3,aim:Vector3,wind:float,after:float,tip:Vector3) -> Transform3D:
	var rest := Transform3D(haft.pick_plane(.98,.66),centre+Vector3(.028,-.295,-.312))
	if haft.loaded_pick:rest=Transform3D(haft.pick_plane(.966,.824),centre+Vector3(-.096,-.338,-.257))
	if wind<=0.:return rest
	var raised := Transform3D(haft.pick_plane(2.12,.717),centre+Vector3(.079,.193,-.271))
	if haft.loaded_pick:raised=Transform3D(haft.pick_plane(2.17,.659),centre+Vector3(.041,.15,-.289))
	var sight := atan2(aim.y-centre.y,maxf(.16,centre.z-aim.z))
	# On a high target, raise the head relative to the grip so the
	# drive wrist can stay below the forearm through the rebound.
	var angle := clampf(sight+.57+.30*smoothstep(-.17,.14,sight),-.41,1.08)
	var stop := Transform3D(haft.pick_plane(angle,.64),Vector3.ZERO)
	stop.origin=aim-stop.basis*tip
	if haft.loaded_pick and wind<1.:
		var up := smoothstep(.024,.493,wind)
		var pull := smoothstep(.413,1.115,wind)/smoothstep(.413,1.115,1.)
		var knob := rest.origin.lerp(raised.origin,up).lerp(stop.origin,pull)
		knob+=Vector3(.072,-.037,-.046)*sin(PI*up)+Vector3(.048,.026,-.035)*sin(PI*pull)
		var basis := rest.basis.slerp(raised.basis,smoothstep(.062,.534,wind))
		return Transform3D(basis.slerp(stop.basis,haft.loaded_drive(wind)),knob)
	if wind<1.:
		var up := smoothstep(0.,.59,wind)
		var pull := smoothstep(.45,1.10,wind)/smoothstep(.45,1.10,1.)
		var x := maxf(0.,(wind-.54)/.46)
		var knob := rest.origin.lerp(raised.origin,up).lerp(stop.origin,pull)
		knob+=Vector3(.084,-.02,-.058)*sin(PI*up)+Vector3(.04,.023,-.026)*sin(PI*pull)
		var basis := rest.basis.slerp(raised.basis,smoothstep(.04,.65,wind))
		return Transform3D(basis.slerp(stop.basis,x*x*(.62+.38*x)),knob)
	var pose := stop
	if response==AIR:
		var coast := 1.-pow(1.-minf(1.,after/.267),2.30)
		pose.basis=haft.pick_plane(angle-.84*coast,.64)
		pose.origin+=Vector3(-.16,-.121,.11)*coast
	else:
		var ring := sin(47.*after)*exp(-14.*after)
		var lift := smoothstep(.037,.37,after)
		pose.basis=haft.pick_plane(angle+.21*lift+.052*ring,.64)
		pose.origin+=Vector3(.053,.038,.127)*lift
	var back := smoothstep(.206,.97,after)
	pose=pose.interpolate_with(rest,back)
	pose.origin+=Vector3(-.065,-.142,.063)*sin(PI*back)
	return pose

func _pick_shaft(centre:Vector3,pitch:float,low:float,gather:float,drive:float,wind:float,after:float,withdraw:float) -> Transform3D:
	var ready := centre+Vector3(-.084,-.244,-.34)
	var raised := centre+Vector3(.105,.142,-.315)
	var rest_angle := .77
	var aim := Vector3(0,lerpf(1.68,1.,low),0)+Basis(Vector3.RIGHT,clampf(pitch,-.96,.42))*Vector3(0,0,-1.23)
	# A steep free stroke travels ahead of the knees. Pulling the butt
	# directly toward the feet would fold the wrists back into the face.
	aim.z=minf(-1.145,aim.z)
	aim.y=maxf(.27,aim.y)
	if strike_goal!=Vector3.ZERO:aim=strike_goal
	var tip:Vector3 = (TIP-Vector3(-.012,haft.low,0.))*SCALE
	if haft.diagonal:return _diagonal_shaft(centre,aim,wind,after,tip)
	var goal := clampf(atan2(aim.y-centre.y,maxf(.16,centre.z-aim.z))+.39,-.75,.89)
	var strike := _axes(goal,.025)
	var seat := ready.lerp(raised,gather)
	seat.x+=.112*sin(PI*gather)
	seat=seat.lerp(aim-strike*tip,smoothstep(.57,1.,wind))
	var angle := lerpf(lerpf(rest_angle,1.98,gather),goal,drive)
	var across := lerpf(lerpf(.73,.245,gather),.025,drive)
	if after>0.:
		if response!=AIR:
			# Short recoil into a resisted stop. Lever back before recovery.
			var lift := smoothstep(.016,.35,after)
			angle+=.26*lift+.052*sin(47.*after)*exp(-after*12.)
			seat+=Vector3(.026,.043,.125)*lift
		else:
			var coast := 1.-pow(1.-minf(1.,after/.24),2.)
			angle-=.42*coast
			seat+=Vector3(-.092,-.088,.041)*coast
		angle=lerpf(angle,rest_angle,withdraw)
		across=lerpf(across,.73,withdraw)
		seat=seat.lerp(ready,withdraw)+Vector3(-.04,-.075,.055)*sin(PI*withdraw)
	return Transform3D(_axes(angle,across),seat)

# A diagonal cut from the right shoulder. The edge, haft and both hands
# follow one rigid frame. The read-only goal never awards a contact.
func _axe_shaft(centre:Vector3,pitch:float,low:float,lift:float,drive:float,wind:float,after:float) -> Transform3D:
	var ready := centre+Vector3(-.052,-.267,-.345)
	var high := centre+Vector3(.178,.058,-.342)
	var aim := strike_goal
	if aim==Vector3.ZERO:
		var slope := tan(clampf(pitch,-.75,.41))
		aim = Vector3(0.,maxf(.27,lerpf(1.68,1.,low)+slope*1.01),-1.01)
	var angle := clampf(atan2(aim.y-centre.y,maxf(.16,centre.z-aim.z))+.29+.215*low,-.74,1.08)
	# Tilt the chopping plane so the bevel leads diagonally down and left.
	var tilt := -.53
	var stop := Basis(Vector3.BACK,tilt)*_axes(angle,.01)
	var edge := (preload("long_axe.gd").EDGE-Vector3(-.012,haft.low,0.))*SCALE
	var grip := ready.lerp(high,lift)+Vector3(.08,-.035,-.054)*sin(PI*lift)
	var pull := smoothstep(.48,1.,wind)
	grip=grip.lerp(aim-stop*edge,pull)+Vector3(.035,.058,-.092)*sin(PI*pull)
	var guard := pose(ready,Vector3(.63,.55,-.565),Vector3(-.2,-.25,-1.)).basis
	var top := pose(high,Vector3(.37,.84,.404),Vector3(-.66,.35,-.84)).basis
	var turn := guard.slerp(top,smoothstep(.064,.59,wind)).slerp(stop,drive)
	if after>0.:
		var haul := smoothstep(.11,.61,after)
		var reset := smoothstep(.456,1.,after)
		var bend := 0.
		if response==WOOD:
			haul = smoothstep(.192,.61,after)
			bend = -.048*smoothstep(0.,.044,after)-.115*sin(PI*smoothstep(.04,.40,after))
		elif response==STONE:
			haul = smoothstep(.042,.56,after)
			bend = .115*sin(57.*after)*exp(-14.*after)
		else:
			var free := response==AIR
			var coast := 1.-pow(1.-minf(1.,after/(.24 if free else .122)),2.35)
			bend = (-.81 if free else -.183)*coast
			grip+=Vector3(-.16,-.107,.046)*coast*(1. if free else .21)
		turn = Basis(Vector3.BACK,tilt)*_axes(angle+bend,.01)
		if response==WOOD:grip+=(stop*edge-turn*edge)*.78
		grip=grip.lerp(centre+Vector3(-.134,-.293,-.283),haul).lerp(ready,reset)
		grip+=Vector3(.056,-.062,.019)*sin(PI*reset)
		turn=turn.slerp(_axes(.14,.41),haul).slerp(guard,reset)
	return Transform3D(turn,grip)

static func _axes(angle:float,across:float) -> Basis:
	var along := Vector3(across,sin(angle),-cos(angle)).normalized()
	var edge := Vector3(0,-cos(angle),-sin(angle))
	return Basis(edge,along,edge.cross(along))

static func _grasp(rig:Node3D,tag:String,shoulder:Vector3,palm:Transform3D,pole:Vector3) -> void:
	var elbow := Body.hinge(shoulder,palm.origin,pole,Scale.ARM,Scale.FOREARM)
	rig.bone("UpperArm"+tag,shoulder,elbow)
	rig.bone("Forearm"+tag,elbow,palm.origin)
	rig.parts["Hand"+tag].transform=palm

func wrist(_base:Transform3D,beat:float,centre:Vector3,offset:Vector3) -> Transform3D:
	var revised:bool = arc!=null and arc.style!=0
	support.follow = revised
	if not revised:
		support.pole = Vector3(.4,-1.,0.)
		support.right = Vector3(.66,-1.,.04)
	var target:Transform3D = arc.ready if revised else _carry
	# The longer butt and shorter poll move the axe's centre left of
	# the pick's. Carry it further out, then converge on its own edge.
	if axe:target.origin += Vector3(.052,-.007,0.)
	if haft:
		support.follow = true
		target = haft.ready
	var draw := smoothstep(.02,carry.draw_span,carry.draw_time)
	var stride:float = lerpf(beat,carry.lag,.55)*(1.+carry.run)
	target.origin += Vector3(.009*stride+_sway.x,.008*stride+.003*sin(carry.breath)-_sway.y+carry.lift,.006*stride)
	target.origin += Vector3(.025,-.235,.028)*draw+Vector3(.0,-.013,.028)*carry.brake
	var yaw := 0.
	# The axe binds in wood. Keep the actual material separate so a
	# withdrawal from wood cannot trigger a flesh cue or blood.
	var resistance := (FLESH if axe else STONE) if response==WOOD else response
	if haft:
		if _idle:
			support.offset = _ready_offset
			return Transform3D(_ready_wrist.basis,_ready_wrist.origin+target.origin)
		if haft.chop or shovel:resistance = response
		var hand:Transform3D = haft.sample(target,_clock if _swing else 0.,motion.contact if _swing else CONTACT,
				motion.duration if _swing else FINISH,resistance,support)
		var spin := Basis(Vector3.UP,haft.yaw)
		var root := centre-offset*.5
		twist = Transform3D(spin,root-spin*root)
		if presentation_clock and not _swing:
			_idle = true
			_ready_wrist = Transform3D(hand.basis,hand.origin-target.origin)
			_ready_offset = support.offset
		return hand
	elif revised and _swing:
		target = arc.heavy(target,_bite,_clock,motion.contact,motion.duration,resistance)
		yaw = arc.yaw
	elif _swing:
		var t := _clock
		if t<.16:
			target = target.interpolate_with(_gather,smoothstep(0.,.16,t))
		elif t<.58:
			var lift := smoothstep(.16,.58,t)
			target = _gather.interpolate_with(_high,lift)
			target.origin.x += .025*sin(PI*lift)
		elif t<CONTACT:
			# Gravity and both shoulders accelerate the point into the sight.
			var u := clampf((t-.58)/(CONTACT-.58),0.,1.)
			var drive := u*u*(1.73-.73*u)
			target = _high.interpolate_with(_bite,drive)
			target.origin.z -= .028*sin(PI*drive)
		else:
			var after := t-CONTACT
			var stop := _bite
			if resistance==STONE:
				# A hard stop kicks back up the haft, then rings out.
				var rebound := sin(62.*after)*exp(-after*18.)
				stop.origin += Vector3(.002,.012,.021)*rebound
				stop.basis = Basis(Vector3.RIGHT,.038*rebound)*stop.basis
				target = stop.interpolate_with(_out,smoothstep(.087,.38,after))
			elif resistance==FLESH:
				# Sink a little, bind, then haul the head clear.
				stop = _bite.interpolate_with(_past,.129*smoothstep(0.,.07,after))
				target = stop.interpolate_with(_out,smoothstep(.17,.475,after))
				target.origin.z += .039*sin(PI*smoothstep(.17,.48,after))
			else:
				target = _bite.interpolate_with(_past,1.-pow(1.-minf(1.,after/.213),1.6))
				target = target.interpolate_with(_out,smoothstep(.22,.56,after))
			target = target.interpolate_with(_carry,smoothstep(.51,FINISH-CONTACT,after))
		yaw = -.19*smoothstep(.11,.54,t)+.40*smoothstep(.55,.89,t)-.21*smoothstep(.92,1.66,t)
	var turn := Basis(Vector3.UP,yaw)
	var pivot := centre-offset*.5
	twist = Transform3D(turn,pivot-turn*pivot)
	var palm := target.basis*_right
	return Transform3D(palm,target*((GUIDE-REAR)*SCALE)-palm*Hatchet.SOCKET)
