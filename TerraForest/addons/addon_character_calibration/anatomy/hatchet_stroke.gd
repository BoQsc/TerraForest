# SPDX-License-Identifier: 0BSD
# One-handed B trial in the F1 yard. Original pose and foley CC0-1.0.
extends RefCounted

const Motion = preload("tool_motion.gd")
const Seat = preload("hatchet.gd")
const CONTACT := 27./60.
const CHECK := .092
const RATE := 24000

# This is a presentation gesture. The mannequin still solves the fitted
# elbow and keeps the pickup rigidly attached to the original palm.
var grip := true
var support:RefCounted
var rest:RefCounted
var arc:RefCounted
var twist := Transform3D.IDENTITY
var active := false
var elapsed := 0.
var caught := false
var stone := false
var hits := 0
var misses := 0
var contact:RefCounted
var _judged := false
var _air := false
var _lift := false
var _display := 0.
var _draw := 0.
var _inertia := Vector2.ZERO
var _look := Vector2.ZERO
var _hurt := 0.
var _duration := 0.
var _ready := Motion.frame(Vector3(.163,-.123,-.218),Vector3(-.068,1.,-.08),Vector3(-.88,-.11,-1.))
var _cock := Motion.frame(Vector3(.245,-.022,-.236),Vector3(.32,1.,.34),Vector3(-.23,-.02,-1.))
# Same contact calibration as Original. The cutting edge bisects the sight.
var _bite := Motion.frame(Vector3(.150,-.060,-.388),Vector3(-.39,.82,-.20),Vector3(-.51,-.45,-1))
var _stop := Motion.frame(Vector3(.146,-.075,-.377),Vector3(-.43,.79,-.245),Vector3(-.55,-.48,-1.))
var _out := Motion.frame(Vector3(.164,-.090,-.287),Vector3(-.265,.88,-.20),Vector3(-.49,-.25,-1.))
var _past := Motion.frame(Vector3(.052,-.150,-.365),Vector3(-.66,.44,-.58),Vector3(-.48,-.82,-.7))
var _low := Motion.frame(Vector3(.153,-.152,-.303),Vector3(-.285,.78,-.356),Vector3(-.60,-.48,-1.))

func equip(yard:Node) -> void:
	if not contact:contact = preload("hatchet_contact.gd").new(yard,yard.character.held_visual)
	bind_carry(yard.character)

func bind_carry(actor:Node) -> void:
	rest = actor.body.carry_pose
	_look = Vector2(actor.look_yaw,actor.look_pitch)
	_inertia = Vector2.ZERO
	_draw = 0.
	hits = 0
	misses = 0
	twist = Transform3D.IDENTITY
	actor.presentation.gesture = self
	actor.presentation.invalidate_pose()

func clear(yard:Node) -> void:
	contact.clear()
	if yard.presentation.gesture==self:yard.presentation.gesture = null
	yard.presentation.invalidate_pose()
	active = false
	caught = false
	_hurt = 0.
	twist = Transform3D.IDENTITY

func start() -> void:
	if active:return
	active = true
	caught = false
	stone = false
	elapsed = 0.
	_display = 0.
	_judged = false
	_air = false
	_lift = false
	_duration = 1.04

func tick(yard:Node,fx:Control,dt:float) -> void:
	contact.advance(dt)
	# Stage one voice per physics step on the first draw. Even a click
	# at equip has 19 ticks before the first sound.
	if _draw>0. and fx.sounds.size()<6:
		fx.add_wave(sound(fx.sounds.size()-3))
	_carry(yard.character,dt)
	if not active:return
	elapsed += dt
	if not _air and elapsed>=CONTACT-.132:
		_air = true
		fx.cue(fx.SWISH)
	if not _judged and elapsed+.00001>=CONTACT:
		_judged = true
		var before:int = yard.infected.hp
		var result:int = yard.resolve_contact(2,0.,true)
		caught = result!=yard.Contact.AIR
		stone = result==yard.Contact.STONE
		if caught:
			hits += 1
			if not stone:_duration = 1.17
			if result==yard.Contact.FLESH:fx.cue(fx.CHOP)
			if result==yard.Contact.FLESH and yard.infected.impact and (yard.infected.hp<before or yard.infected.impact.on_body):
				contact.land(yard.infected)
		else:misses += 1
	if caught and not stone and not _lift and elapsed>CONTACT+.205:
		_lift = true
		fx.cue(fx.PULL)
	if elapsed>=_duration:active = false

# No contact decision is made on a render frame.
func _carry(c:Node,dt:float)->void:
	_draw = minf(1.,_draw+dt*4.)
	var now := Vector2(c.look_yaw,c.look_pitch)
	var velocity := Vector2(wrapf(now.x-_look.x,-PI,PI),now.y-_look.y)/maxf(.001,dt)
	if c.body.using_view_arms():velocity.y=0.
	_look = now
	_inertia = _inertia.lerp(velocity.limit_length(4.)*.023,1.-exp(-dt*12.))

func advance(c:Node,dt:float) -> void:
	_display = elapsed
	if not contact:
		_carry(c,dt)
		return
	if active and c.interpolate_motion:
		_display -= (1.-Engine.get_physics_interpolation_fraction())/60.
		if _judged:_display = maxf(_display,CONTACT)

func pose_third(_rig:Node3D,_pitch:float) -> void:
	pass

func feedback(view:Camera3D,hurt:float) -> void:
	_hurt = hurt
	var t := _display-CONTACT
	var hit := 0.
	var pull := 0.
	var swing := 0.
	if active:
		swing = smoothstep(-.21,-.086,t)*(1.-smoothstep(-.086,0.,t))
		if caught:
			hit = smoothstep(.0,.024,t)*(1.-smoothstep(.025,.17,t))
			if not stone:pull = sin(PI*clampf((t-.18)/.27,0.,1.))
	view.h_offset = -.043*hurt-.009*swing+.019*hit+.006*pull
	view.v_offset = -.037*hurt-.008*swing+.029*hit-.009*pull

func wrist(base:Transform3D,beat:float,centre:Vector3,offset:Vector3) -> Transform3D:
	# Keep breathing, footfalls and landing from the carry pose. Delay the
	# head slightly on a turn, rotating about the grip instead of the wrist.
	var hold := base.interpolate_with(_ready,.62*smoothstep(0.,1.,_draw))
	var seat := hold*Seat.SOCKET
	var lag := Basis(Vector3.UP,-_inertia.x)*Basis(Vector3.RIGHT,-_inertia.y-.029*beat)
	hold.basis = lag*hold.basis
	if arc and arc.style and not arc.previous:
		# Turn about the socket. Moving the whole wrist right loses the
		# knuckles off screen, especially with a narrow viewport.
		var draw := smoothstep(.04,1.,_draw)
		hold.basis = Basis(Vector3.FORWARD,.22*draw)*hold.basis
		seat += Vector3(.018,.035,-.047)*draw
	hold.origin = seat-hold.basis*Seat.SOCKET+Vector3(.009,-.035,.016)*_hurt
	var target := hold
	var yaw := 0.
	if active and arc and arc.style:
		target = arc.single(hold,_bite,_display,CONTACT,_duration,caught,2,stone)
		yaw = arc.yaw
	elif active:
		var t := _display
		var after := t-CONTACT
		if after<0.:
			var load_back := smoothstep(.0,.276,t)
			var drive := pow(clampf((t-.26)/(CONTACT-.26),0.,1.),1.85)
			target = hold.interpolate_with(_cock,load_back).interpolate_with(_bite,drive)
			target.origin.y += .10*drive*(1.-drive)
			yaw = lerpf(-.117*load_back,.35,smoothstep(.204,CONTACT,t))
		elif stone:
			var recoil := sin(62.*after)*exp(-17.*after)
			target = _bite.interpolate_with(_out,smoothstep(.03,.20,after))
			target.origin += Vector3(.009,.028,.041)*recoil
			target = target.interpolate_with(hold,smoothstep(.21,_duration-CONTACT,after))
			yaw = .233*(1.-smoothstep(0.,.35,after))
		elif caught:
			# Brake, seat the edge, pry out, then let the head sink once.
			var bite := smoothstep(0.,.042,after)
			var lift := smoothstep(CHECK,.333,after)
			var settle := smoothstep(.34,_duration-CONTACT,after)
			target = _bite.interpolate_with(_stop,bite).interpolate_with(_out,lift)
			target.origin.y += .017*sin(PI*lift)-.032*sin(PI*settle)
			target = target.interpolate_with(hold,settle)
			yaw = (.35+.015*bite-.23*lift)*(1.-settle)
		else:
			# A miss carries across and down. The head has to be lifted back.
			var through := 1.-pow(1.-clampf(after/.168,0.,1.),1.72)
			var collect := smoothstep(.151,.364,after)
			var settle := smoothstep(.31,_duration-CONTACT,after)
			target = _bite.interpolate_with(_past,through).interpolate_with(_low,collect)
			target = target.interpolate_with(hold,settle)
			yaw = (.35+.102*through-.34*collect)*(1.-settle)
	var turn := Basis(Vector3.UP,yaw)
	var pivot := centre-offset*.68
	twist = Transform3D(turn,pivot-turn*pivot)
	return target

# A short filtered rush of air, a layered edge/handle thump and the
# quieter friction of lifting free. Mono signed 16-bit, generated once.
static func sound(kind:int) -> AudioStreamWAV:
	var wav := AudioStreamWAV.new()
	wav.mix_rate = RATE
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	var rng := RandomNumberGenerator.new()
	rng.seed = 8271+kind
	var data := PackedByteArray()
	data.resize(int(RATE*.48))
	var low := 0.
	var mid := 0.
	for i in range(0,data.size(),2):
		var t := float(i)/(2.*RATE)
		var n := rng.randf_range(-1.,1.)
		var air := smoothstep(.003,.101,t)*(1.-smoothstep(.105,.209,t))
		mid += (.28+.36*air)*(n-mid)
		low += .054*(mid-low)
		var sample := 0.
		match kind:
			0:sample = air*(low*.67+mid*.17)
			1:
				var crack := (n-mid)*.54*exp(-168.*t)+(mid-low)*.55*exp(-46.*t)
				var haft := .37*sin(TAU*(87.*t+1.6*(1.-exp(-72.*t))))+.18*sin(1169.*t)
				var edge := .079*(sin(9777.*t)+.67*sin(12870.*t))*exp(-43.*t)
				sample = crack+edge+(low*.97+haft)*exp(-21.*t)
			2:
				var rasp := .16*exp(-absf(t-.043)*54.)+.12*exp(-absf(t-.092)*73.)
				sample = (mid+low*.54)*rasp
		var envelope := smoothstep(0.,.00061,t)*(1.-smoothstep(.19,.239,t))
		data.encode_s16(i,roundi(clampf(sample,-.93,.93)*30000.*envelope))
	wav.data = data
	return wav
