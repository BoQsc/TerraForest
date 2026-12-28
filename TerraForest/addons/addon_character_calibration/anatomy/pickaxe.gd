# SPDX-License-Identifier: 0BSD
# Original two-hand motion CC0-1.0. All coordinates in the optical frame.
extends RefCounted

const Hatchet = preload("hatchet.gd")
const REAR := Vector3(-.012,-.117,0.)
const GUIDE := Vector3(-.012,-.003,0.)
const TIP := Vector3(.123811,.124069,.000624)
const SCALE := .665/.35
const MIRROR := Basis.FLIP_X
const LEFT_SOCKET := MIRROR*Hatchet.SOCKET
const AIR := 0
const STONE := 1
const FLESH := 2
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
		return guide
	func _shortfall(v:Vector3,reach:float) -> float:
		return -v.z-sqrt(maxf(0.,reach*reach-v.x*v.x-v.y*v.y))
	func off_hand(_base:Transform3D,guide:Transform3D) -> Transform3D:
		return guide*offset

var support := ButtGrip.new()
var rest := support
var carry:RefCounted
var grip := false
var twist := Transform3D.IDENTITY
var mounted := false
var response := AIR
var motion:RefCounted
var arc:RefCounted
var haft:RefCounted
var axe := false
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

func mount(c:Node,clock:RefCounted,long_axe:=false) -> void:
	if mounted:return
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
	mounted = true
	c.presentation.gesture = self
	c.presentation.invalidate_pose()

func release(c:Node) -> void:
	if not mounted:return
	if haft:haft.release()
	if c.study_hands.rest.left==left:c.study_hands.rest.left = _open
	if c.body.parts.HandL.mesh==left:c.body.parts.HandL.mesh = _open
	if c.held_item==(2 if axe else 1):
		c.held_visual.transform = _attachment
		if axe:c.held_visual.mesh = _saved
	_saved = null
	if c.presentation.gesture==self:c.presentation.gesture = null
	c.presentation.invalidate_pose()
	mounted = false
	_swing = false
	twist = Transform3D.IDENTITY

func begin(c:Node) -> void:
	if not mounted:return
	if axe:
		motion.contact = 44./60.
		motion.duration = 94./60.
	elif haft and haft.quick:
		motion.contact = 38./60.
		motion.duration = 84./60.
	response = AIR
	_clock = 0.
	_swing = true
	c.presentation.gesture = self

# The F8 pick owns a single physics clock. Resolve the real target before
# sampling the closing frame, including when several draws share a tick.
func drive_tick(c:Node,dt:float) -> void:
	if not _swing or not motion.active or not haft or not haft.drive_pick:return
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
	if motion.active:
		if _swing and haft and haft.drive_pick:
			_clock = motion.elapsed
			if c.interpolate_motion and _clock>0.:
				_clock += _step*Engine.get_physics_interpolation_fraction()
		else:_step_clock(c,dt)
	var now := Vector2(c.look_yaw,c.look_pitch)
	var delta := Vector2(wrapf(now.x-_look.x,-PI,PI),now.y-_look.y)
	_sway = _sway.lerp((delta/maxf(.001,dt)).limit_length(3.)*.017,1.-exp(-dt*11.))
	_look = now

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
	if haft:
		var hand:Transform3D = haft.sample(target,_clock if _swing else 0.,motion.contact if _swing else CONTACT,
				motion.duration if _swing else FINISH,response,support)
		var spin := Basis(Vector3.UP,haft.yaw)
		var root := centre-offset*.5
		twist = Transform3D(spin,root-spin*root)
		return hand
	elif revised and _swing:
		target = arc.heavy(target,_bite,_clock,motion.contact,motion.duration,response)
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
			if response==STONE:
				# A hard stop kicks back up the haft, then rings out.
				var rebound := sin(62.*after)*exp(-after*18.)
				stop.origin += Vector3(.002,.012,.021)*rebound
				stop.basis = Basis(Vector3.RIGHT,.038*rebound)*stop.basis
				target = stop.interpolate_with(_out,smoothstep(.087,.38,after))
			elif response==FLESH:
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
