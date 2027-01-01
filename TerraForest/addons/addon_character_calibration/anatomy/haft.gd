# SPDX-License-Identifier: 0BSD
# Original two-hand performance CC0-1.0. Optical space, metres.
extends RefCounted

const Fit = preload("hatchet.gd")
const Stroke = preload("swing_arc.gd")
const SCALE := .665/.35
const LEFT := Basis.FLIP_X*Fit.SOCKET
const Contact = preload("tool_motion.gd").Contact
const STONE := Contact.STONE
const FLESH := Contact.FLESH

var axe := false
var lap_clearance := 0.
var previous := false
var drive_pick := false
var diagonal := false
var loaded_pick := false
var chop := false
var wrist_study := false
var quick := false
var tool:MeshInstance3D
var right:MeshInstance3D
var left:MeshInstance3D
var original:Mesh
var fitted:Mesh
var eye:Camera3D
var near:float
var guide:Vector3
var seat:Vector3
var frame := Fit.shaft_frame().transposed()
var ready:Transform3D
var dip:Transform3D
var load_pose:Transform3D
var strike:Transform3D
var through:Transform3D
var free:Transform3D
var yaw := 0.
var low := 0.
var high := 0.
var home := 0.

# The playable set is the default. The yard can still replay earlier
# takes or opt into unapproved candidates without changing world selection.
func configure(cutting:bool,spade:bool,old_drive:=false,working_axe:=true,
		roll_wrists:=true,diagonal_pick:=false,loaded:=false)->void:
	drive_pick = not (cutting or previous or old_drive)
	quick = drive_pick and not spade
	chop = working_axe and cutting
	wrist_study = working_axe and roll_wrists
	diagonal = diagonal_pick and quick
	loaded_pick = loaded and diagonal

func mount(c:Node,cut:bool,tip:Vector3) -> void:
	axe = cut
	tool = c.held_visual
	left = c.body.parts.HandL
	right = c.body.parts.HandR
	original = right.mesh
	eye = c.view
	near = eye.near
	# Both lifts pass beside the eyes. Restore the lens on dismount.
	if not c.third:eye.near = minf(near,.023)
	var pair = c.study_hands.sliding_grip()
	fitted = pair.right
	right.mesh = fitted
	left.mesh = pair.left
	# On pickup slide the lower hand back to the flare. The upper hand
	# raises the head, runs down the wood and closes above the other fist.
	low = -.148 if axe else -.141
	high = .022 if axe else .028
	home = -.1 if axe else -.095
	if axe:
		ready = Stroke.shaft(Vector3(-.025,-.156,-.283),Vector3(.64,.455,-.62),Vector3(-.38,-.1,-1.))
		dip = Stroke.shaft(Vector3(-.105,-.18,-.294),Vector3(.77,.275,-.58),Vector3(-.29,-.48,-1.))
		load_pose = Stroke.shaft(Vector3(.071,.032,-.281),Vector3(.67,.58,.47),Vector3(-.68,.12,-.85))
		strike = Stroke.shaft(Vector3.ZERO,Vector3(.48,.39,-.79),Vector3(-.84,-.43,-.65))
		through = Stroke.shaft(Vector3(-.208,-.259,-.243),Vector3(-.31,-.23,-.92),Vector3(-.85,-.7,.12))
		free = Stroke.shaft(Vector3(-.173,-.267,-.167),Vector3(.59,.15,-.76),Vector3(-.49,-.49,-.76))
	else:
		ready = Stroke.shaft(Vector3(-.041,-.137,-.299),Vector3(.58,.52,-.63),Vector3(-.28,-.05,-1.))
		dip = Stroke.shaft(Vector3(-.098,-.174,-.284),Vector3(.705,.27,-.67),Vector3(-.07,-.35,-1.))
		load_pose = Stroke.shaft(Vector3(-.082,.116,-.29),Vector3(.439,.53,.73),Vector3(-.2,.82,-.56))
		strike = Stroke.shaft(Vector3.ZERO,Vector3(.352,.58,-.74),Vector3(-.56,-.52,-.72))
		through = Stroke.shaft(Vector3(-.129,-.325,-.255),Vector3(.25,-.16,-.95),Vector3(-.65,-.88,.1))
		free = Stroke.shaft(Vector3(-.122,-.246,-.157),Vector3(.48,.08,-.87),Vector3(-.26,-.66,-.81))
	if chop:
		# Carry outside the right hip. Raise the heel across the ribs and
		# let the blade trail above the right shoulder before it comes over.
		ready = Stroke.shaft(Vector3(.004,-.163,-.291),Vector3(.66,.492,-.6),Vector3(-.62,-.13,-1.))
		load_pose = Stroke.shaft(Vector3(.057,-.016,-.315),Vector3(.493,.734,.56),Vector3(-.45,.29,-.9))
		strike = Stroke.shaft(Vector3.ZERO,Vector3(.358,.469,-.807),Vector3(-.69,-.61,-.58))
		through = Stroke.shaft(Vector3(-.143,-.262,-.284),Vector3(-.35,-.145,-.928),Vector3(-.7,-.71,.32))
		free = Stroke.shaft(Vector3(-.049,-.229,-.245),Vector3(.652,.135,-.73),Vector3(-.35,-.4,-.78))
	if diagonal:
		ready = Stroke.shaft(Vector3(.015,-.172,-.288),Vector3(.51,.647,-.566),Vector3(-.19,-.36,-1.))
		load_pose = Transform3D(pick_plane(2.26,.714),Vector3(-.086,.046,-.196))
		strike.basis = pick_plane(.72,.69)*Basis(Vector3.UP,.36)
		through = Transform3D(pick_plane(-.19,.69)*Basis(Vector3.UP,.36),Vector3(-.258,-.17,-.287))
		free = Stroke.shaft(Vector3(-.066,-.281,-.236),Vector3(.47,.077,-.89),Vector3(-.57,-.72,-.34))
	if loaded_pick:
		# Carry the head with the high hand. Leave the left heel on the
		# flare throughout, including while the other hand comes back up.
		home = -.136
		high = .041
		ready = Stroke.shaft(Vector3(-.022,-.144,-.269),Vector3(.588,.529,-.611),Vector3(-.39,-.27,-1.))
		load_pose = Transform3D(pick_plane(2.12,.66),Vector3(-.076,.011,-.244))
		strike.basis = pick_plane(.77,.63)*Basis(Vector3.UP,.27)
		through = Transform3D(pick_plane(-.19,.63)*Basis(Vector3.UP,.27),Vector3(-.143,-.235,-.206))
		free = Stroke.shaft(Vector3(-.064,-.238,-.258),Vector3(.53,.19,-.84),Vector3(-.46,-.56,-.74))
	var end := strike.basis*((tip-Vector3(-.012,low,0.))*SCALE)
	strike.origin = Vector3(-end.x,-end.y,-.224)

func physics_drive() -> bool:
	return drive_pick or chop

# Shared angular phase. Start the pull with the lower grip, then release
# the head. It is still accelerating when the physics clock reaches steel.
static func axe_drive(p:float) -> float:
	var x := maxf(0.,(p-.544)/.456)
	return x*x*(.62+.38*x)

func _chop_pose(hold:Transform3D,p:float,drop:float,dt:float,u:float,response:int) -> Transform3D:
	if p<1.:
		var rise := smoothstep(.015,.55,p)
		var wind := smoothstep(.065,.596,p)
		var pull := smoothstep(.446,1.08,p)/smoothstep(.446,1.08,1.)
		var knob := hold.origin.lerp(load_pose.origin,rise).lerp(strike.origin,pull)
		knob += Vector3(.012,-.015,-.062)*sin(PI*rise)+Vector3(.043,.024,-.039)*sin(PI*pull)
		var turn := hold.basis.slerp(load_pose.basis,wind).slerp(strike.basis,drop)
		return Transform3D(Basis(Vector3.FORWARD,-.13*sin(PI*wind))*turn,knob)
	var target := strike
	var draw := 0.
	if response==Contact.AIR:
		# Free follow-through keeps cutting across the left thigh.
		var coast := 1.-pow(1.-minf(1.,dt/.16),2.23)
		target = strike.interpolate_with(through,coast)
		draw = smoothstep(.123,.592,u)
	elif response==STONE:
		var ring := sin(69.*dt)*exp(-17.*dt)
		target.origin += Vector3(.003,.019,.04)*ring
		target.basis = Basis(Vector3.RIGHT,.095*ring)*target.basis
		draw = smoothstep(.042,.56,u)
	else:
		var bind := response==Contact.WOOD
		var sink := 1.-pow(1.-minf(1.,dt/(.043 if bind else .093)),2.)
		target = strike.interpolate_with(through,(.041 if bind else .223)*sink)
		draw = smoothstep(.192 if bind else .102,.61,u)
		# Rock the knob with the edge buried, pivoting about the bevel.
		if bind:
			var pry := sin(PI*smoothstep(.04,.40,u))
			var pivot := target*(Vector3(.101,.284,0.)*SCALE)
			var lever := Basis(Vector3.RIGHT,-.124*pry)
			target = Transform3D(lever*target.basis,pivot+lever*(target.origin-pivot))
	target = target.interpolate_with(free,draw)
	target.origin += Vector3(-.034,-.016,.057)*sin(PI*draw)
	var return_t := smoothstep(.456,1.,u)
	target = target.interpolate_with(hold,return_t)
	target.origin += Vector3(.068,-.007,-.021)*sin(PI*return_t)
	return target

func release() -> void:
	if eye:eye.near = near
	if right and right.mesh==fitted:right.mesh = original
	eye = null
	fitted = null
	right = null
	left = null
	tool = null
	original = null

func _finish(hold:Transform3D,dt:float,u:float,response:int) -> Transform3D:
	var result := strike
	# At steep pitch, screen-down points into the player's lap. Redirect
	# the two return controls around the knees before fitting either grip.
	# Nothing changes on the approach or at the instant of contact.
	var bottom := through
	var recover := free
	if lap_clearance>0.:
		bottom.origin = through.origin.lerp(Vector3(-.165,-.04,-.333),lap_clearance)
		bottom.basis = Basis(Vector3.RIGHT,.29*lap_clearance)*through.basis
		recover.origin = free.origin.lerp(Vector3(-.14,-.066,-.27),lap_clearance)
	if response==STONE:
		var ring := sin(62.*dt)*exp(-dt*18.)
		result.origin += Vector3(.001,.009,.021)*ring
		result.basis = Basis(Vector3.RIGHT,.045*ring)*result.basis
		# The first recoil starts the withdrawal. Avoid a dead pause
		# at the aiming point once the vibration has died away.
		result = result.interpolate_with(recover,smoothstep(.06 if quick else .15,.55,u))
	elif response==FLESH:
		# Let the edge sink, hang up, then roll the handle to prise it free.
		var sink := smoothstep(0.,.079,dt)
		if quick:
			var plunge := minf(1.,dt/.046)
			sink = plunge*(2.-plunge)
		result = strike.interpolate_with(bottom,.114*sink)
		var haul := smoothstep(.118 if quick else .225,.633,u)
		var lever := sin(PI*haul)
		result = result.interpolate_with(recover,haul)
		result.origin += Vector3(.046,.027,.071)*lever
		result.basis = Basis(Vector3.FORWARD,.19*lever)*result.basis
	elif drive_pick:
		# No collision. Keep the closing velocity through the aim point.
		# Turn the head low, then bring the butt back around the hip.
		var span := 7./60. if quick else 10./60.
		if loaded_pick:span=14.1/60.
		elif diagonal:span=7.7/60.
		var coast := 1.-pow(1.-minf(1.,dt/span),2.86 if quick else 2.14)
		result = strike.interpolate_with(bottom,coast)
		var arc := Vector3(0.,.143,-.022) if quick else Vector3(.03,.095,-.011)
		if loaded_pick:arc = Vector3(-.056,.012,.014)
		elif diagonal:arc = Vector3(-.012,.003,-.012)
		result.origin += arc*coast*(1.-coast)
		var collect := smoothstep(.037 if quick else .081,.605,u)
		result = result.interpolate_with(recover,collect)
		result.origin += Vector3(-.052,-.015,.026)*sin(PI*collect)
	elif not axe and not previous:
		# Match the accelerating drop. Start pulling the knob back
		# before the tip bottoms out, carrying it round into the return.
		var coast := 1.-pow(1.-minf(1.,dt/.225),1.83)
		var round_out := smoothstep(.124,.64,u)
		result = strike.interpolate_with(bottom,coast).interpolate_with(recover,round_out)
		result.origin += Vector3(-.052,-.015,.026)*sin(PI*round_out)
	else:
		# Unopposed momentum takes the axe past the opposite thigh.
		var coast := 1.-pow(1.-minf(1.,dt/(.208 if axe else .19)),2.)
		result = strike.interpolate_with(bottom,coast)
		result = result.interpolate_with(recover,smoothstep(.28,.65,u))
	var return_t := smoothstep(.485,1.,u)
	result = result.interpolate_with(hold,return_t)
	result.origin += Vector3(.051,.021,-.04)*sin(PI*return_t)
	return result

# Swing in an inclined plane about the lower grip. The shaft and striking
# point stay perpendicular as the upper hand slides down to join the lower.
static func pick_plane(angle:float,bank:float) -> Basis:
	var up := Vector3(sin(bank),cos(bank),0.)
	var handle := up*sin(angle)+Vector3.FORWARD*cos(angle)
	var edge := Vector3.FORWARD*sin(angle)-up*cos(angle)
	return Basis(edge,handle,edge.cross(handle))

static func loaded_drive(p:float) -> float:
	var x := maxf(0.,(p-.497)/.503)
	return x*x*(.15+.85*x)

func _diagonal_lift(hold:Transform3D,p:float) -> Transform3D:
	# The butt rises first. It is already pulling across the chest
	# while the head is still going up behind the right shoulder.
	var wind := smoothstep(.042,.614,p)
	var rise := smoothstep(0.,.505,p)
	var pull := clampf((p-.432)/.568,0.,1.)
	var x := maxf(0.,(p-.524)/.476)
	var drop := x*x*(.47+.53*x*x)
	var knob := hold.origin.lerp(load_pose.origin,rise)
	knob += Vector3(.014,-.027,-.03)*sin(PI*rise)
	knob = knob.lerp(strike.origin,pull*pull)
	knob += Vector3(.146,-.019,-.057)*sin(PI*pull*pull)
	var turn := hold.basis.slerp(load_pose.basis,wind).slerp(strike.basis,drop)
	return Transform3D(turn,knob)

func _pick_lift(hold:Transform3D,p:float,wind:float,drop:float) -> Transform3D:
	# Roll through the first pull in one sweep. The lower hand crests
	# ahead of the steel, already hauling forward as the point turns.
	var rise := smoothstep(0.,.533,p)
	var pull := smoothstep(.378,1.08,p)/smoothstep(.378,1.08,1.)
	var position := hold.origin.lerp(load_pose.origin,rise).lerp(strike.origin,pull)
	position += Vector3(.026,-.058,-.053)*sin(PI*rise)
	position += Vector3(.076,-.055,-.065)*sin(PI*pull)
	if quick:
		# Carry the butt around the shoulder, then pull it down with the
		# sliding hand. Both wrists keep moving as the steel re-enters.
		# Tuck the butt in first so the arm solver never has to check
		# the pull at full extension and then suddenly release it.
		position.z += .017*smoothstep(.48,.64,p)*(1.-smoothstep(.64,.85,p))
		position += Vector3(.007,.023,0.)*smoothstep(.65,.78,p)*(1.-smoothstep(.78,.97,p))
	if drive_pick and p>.69:
		# A forward swing foreshortens in the lens. Keep the grips high
		# until the final pull, with a little angular lag in the steel.
		# Both offsets vanish at contact with a nonzero closing speed.
		var x := (p-.69)/.31
		var follow := x*x*(1.-x)
		position += Vector3(.105,.223,.057)*follow
		drop -= .55*x*follow
	var turn := hold.basis.slerp(load_pose.basis,wind).slerp(strike.basis,drop)
	# Let the head describe a loop on the right, instead of retracing
	# the lift. The roll passes through neutral at full extension.
	turn = Basis(Vector3.FORWARD,.137*sin(PI*wind))*turn
	return Transform3D(turn,position)

# Keep the lift broad and spend only the last 13 ticks on the throw.
# Remap the whole pose, including fingers, shoulders and lens, with a
# continuous slope at release and no easing into the collision.
func _phase(ratio:float) -> float:
	if loaded_pick or not quick or ratio>=1.:return minf(1.,ratio)
	var x := maxf(0.,(ratio-.65)/.35)
	return .85*ratio+.15*x*x*(1.76-.76*x)

func sample(hold:Transform3D,t:float,mark:float,end:float,response:int,support:RefCounted,body_pose:=Transform3D.IDENTITY) -> Transform3D:
	var p := _phase(t/mark)
	var dt := maxf(0.,t-mark)
	var u := dt/(end-mark)
	var crest := .58 if axe else .6
	var wind := smoothstep(.115,crest,p)
	var drive := clampf((p-crest)/(1.-crest),0.,1.)
	var drop := drive*drive*(1.68-.68*drive)
	var reset := smoothstep(.25,.92,u)
	var target:Transform3D
	if chop:
		wind = smoothstep(.065,.596,p)
		drop = axe_drive(p)
	if body_pose!=Transform3D.IDENTITY:
		target = body_pose
	elif chop:
		target = _chop_pose(hold,p,drop,dt,u,response)
	elif loaded_pick and t<mark:
		# The butt starts up under the right shoulder and pulls forward
		# before the head comes over. Keep the point moving through the mark.
		var raise := smoothstep(.024,.493,p)
		var pull := smoothstep(.412,1.115,p)/smoothstep(.412,1.115,1.)
		var knob := hold.origin.lerp(load_pose.origin,raise).lerp(strike.origin,pull)
		knob += Vector3(.052,-.026,-.036)*sin(PI*raise)+Vector3(.058,.024,-.041)*sin(PI*pull)
		var basis := hold.basis.slerp(load_pose.basis,smoothstep(.062,.534,p))
		target = Transform3D(basis.slerp(strike.basis,loaded_drive(p)),knob)
	elif diagonal and t<mark:
		target = _diagonal_lift(hold,p)
	elif t<mark and not axe and not previous:
		wind = smoothstep(.033,.579,p)
		drive = maxf(0.,(p-.554)/.446)
		drop = drive*drive*(1.105-.105*drive)
		target = _pick_lift(hold,p,wind,drop)
	elif t<mark:
		# The butt starts first. Its pull changes direction while the
		# steel is still travelling up behind the shoulder.
		target = hold.interpolate_with(dip,smoothstep(0.,.175,p))
		target = target.interpolate_with(load_pose,wind)
		target = target.interpolate_with(strike,drop)
		target.origin += Vector3(.034,-.012,-.064)*sin(PI*wind)
		target.origin += Vector3(-.034 if axe else .045,-.073,-.064)*sin(PI*drive)
		if axe:
			# Hips turn first, drawing the knob across the ribs before
			# the edge whips diagonally through the sight.
			target.origin += Vector3(-.087,-.032,-.023)*sin(PI*drive)
			target.basis = Basis(Vector3.FORWARD,-.25*sin(PI*wind))*target.basis
	else:
		target = _finish(hold,dt,u,response)
	var catch := smoothstep(.04,.31,p)*(1.-smoothstep(.59,.89,u))
	var gather := smoothstep(.075,.316,p)*(1.-smoothstep(.54,.975,u))
	var slide:float
	seat = Vector3(-.012,lerpf(home,low,catch),0.)
	if loaded_pick:
		# Keep leverage until the shoulders have started to unwind.
		# Carry, slide, catch and re-grip use the same distances in both views.
		slide = smoothstep(.562,.982,p)*(1.-smoothstep(.20,.72,u))
		guide = Vector3(-.012,lerpf(lerpf(.022,high,gather),low+.070,slide),0.)
	else:
		# The old diagonal feeds early to keep the butt clear of the lens.
		var early_feed := diagonal and body_pose==Transform3D.IDENTITY
		var feed_start := .27 if early_feed else (.51 if axe else .425)
		slide = smoothstep(feed_start,.905 if early_feed else .965,p)*(1.-smoothstep(.24,.624,u))
		guide = Vector3(-.012,lerpf(lerpf(-.009,high,gather),low+.061,slide),0.)
	var brace := wind*(1.-drop)
	var push := drop*(1.-reset)
	if loaded_pick:
		var turn_back := smoothstep(.018,.445,p)
		var unwind := smoothstep(.424,.973,p)
		brace = turn_back*(1.-unwind)
		push = unwind*(1.-reset)
		yaw = .212*(1.-turn_back*(1.-reset))-.31*brace+.37*push
	elif not axe and not previous:
		# Lead the blade with the shoulder. Keep turning through the
		# handoff from the lift to the drive.
		var lead := smoothstep(.515,1.,p)
		push = lead*(1.-reset)
		brace = wind*(1.-lead)
	if chop:
		var lead := smoothstep(.49,1.,p)
		push = lead*(1.-smoothstep(.17,.8,u))
		brace = wind*(1.-lead)
	support.spread = 0. if axe else .78*smoothstep(.3,.55,p)*(1.-smoothstep(.704,.925,p))
	if chop:support.spread = .68*brace
	if chop:yaw = -.235*brace+.46*push
	elif not loaded_pick:
		yaw = -.42*brace+.39*push if diagonal else (-.41 if axe else -.29)*brace+(.46 if axe else .29)*push
	# The lower fingers feed and catch the butt, then relax once the
	# upper hand has retaken the weight. The two releases never coincide.
	var loose := sin(PI*catch)
	if loaded_pick:loose*=.22
	var feed := .15*(1.-catch)+.84*loose
	right.set_blend_shape_value(0,.66*sin(PI*slide))
	var palm := Basis(Vector3.UP,.33+.17*brace-.22*push-.14*sin(PI*slide))*frame
	var turn := 1.05-(.48 if axe else .89)*brace+(.32 if axe else -.31)*push
	# Settle the heel on the lift, brace during the descent and let the
	# palm follow the steel only when the edge actually runs past the aim.
	support.rolling = wrist_study and physics_drive()
	support.diagonal = diagonal
	support.loaded_pick = loaded_pick
	if support.rolling:
		var carry := smoothstep(.04,.63,p)*(1.-smoothstep(.63,1.014,p+u))
		var close := smoothstep(.735,1.032,p+u)*(1.-smoothstep(.27,.83,u))
		var coast := 0.
		if response==Contact.AIR:
			var release := minf(1.,u/.208)
			coast = release*(1.68-.68*release)*(1.-smoothstep(.208,.62,u))
		var wrap := (.35 if axe else .55)-(.56 if axe else .78)*carry+(.87 if axe else .22)*close
		wrap += (1.58 if axe else .49)*coast-.085*loose
		if loaded_pick and body_pose==Transform3D.IDENTITY:
			# Roll the heel under the haft as the elbow drops below it.
			wrap += .426*smoothstep(.15,.43,p)*(1.-smoothstep(.659,.90,p))
		if body_pose!=Transform3D.IDENTITY:
			var swing := smoothstep(.69 if axe else .89,1.,p)*(1.-smoothstep(.13,.5,u))
			wrap = (-1.08 if axe else -.62)-.52*loose-(1.38 if axe else .79)*swing+.2*brace
		support.roll = wrap-turn-.46*loose
		support.along = palm.transposed().y
		var ease := smoothstep(.024,.20,u)*(1.-smoothstep(.34,.61,u))
		feed += .23*ease+.21*sin(PI*coast)
	left.set_blend_shape_value(0,feed)
	var heel := Basis(Vector3.UP,turn+.46*loose)*Basis.FLIP_Z*frame*Basis.FLIP_X
	var a := Transform3D(palm,(guide-seat)*SCALE-palm*Fit.SOCKET)
	var b := Transform3D(heel,-(heel*LEFT))
	support.offset = a.affine_inverse()*b
	var axes := palm.transposed().scaled(Vector3.ONE*SCALE)
	tool.transform = Transform3D(axes,Fit.SOCKET-axes*guide)
	return target*a

func transfer(view:Camera3D,clock:RefCounted) -> void:
	var p := _phase(clock.elapsed/clock.contact)
	var load_up := smoothstep(.145,.605,p)*(1.-smoothstep(.61,.99,p))
	var brace := sin(PI*clampf(p/.32,0.,1.))
	var u:float = (clock.elapsed-clock.contact)/(clock.duration-clock.contact)
	var lean := sin(PI*smoothstep(0.,.61,u))*(.32 if clock.resisted else 1.)
	if chop:
		view.h_offset += .014*load_up-.012*lean
		view.v_offset += .018*load_up-.007*brace-.014*lean
		return
	view.h_offset += (.023 if axe else .009)*load_up-(.024 if axe else .008)*lean
	view.v_offset += (.012 if axe else .021)*load_up-.012*brace-.022*lean
