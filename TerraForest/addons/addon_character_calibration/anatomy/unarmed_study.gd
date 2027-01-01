# SPDX-License-Identifier: 0BSD
# F1 yard only. Original first-person motion, sound and poses CC0-1.0.
extends RefCounted

const Straight = preload("right_straight.gd")
const NAMES := ["Original", "A   Responsive", "B   Grounded", "C   Heavy"]
# Time to contact, successful hold, return, time to load. Units are seconds.
const PUNCH = Straight.PUNCH
const PUSH = Straight.PUSH
const BACKSTEP := [.35,.51,.65]

var style := 0
var active := false
var _rush := false
var pushing := false
var contact := false
var surface := false
var hits := 0
var shoves := 0
var misses := 0
var elapsed := 0.
var marks:Vector4
var _judged := false
var _using := false
var _rest:RefCounted
var _open:Mesh
var _fist:ArrayMesh
var _flinch := 0.
var _struck := false
var _feedback:Feedback
var hatchet:RefCounted
var carrying := false
var regular := false
var splash:RefCounted
# Bare hands, pickaxe, hatchet, hammer, assembly tool, shovel, torch.
const STRENGTH := [.65,.93,1.,.75,.48,.84,.60]

func _prepare_splash(yard:Node) -> void:
	if not splash:splash = preload("hatchet_contact.gd").new(yard)

# Original hands, third person and standard tool gestures already own
# their timing. These use the same confirmed-contact feedback as F4.
func begin_regular(yard:Node) -> void:
	_rush = false
	if regular:return
	_prepare_feedback(yard)
	_feedback.ready_hands()
	_prepare_splash(yard)
	regular = true

func surface_hit(item:int) -> void:
	if not _feedback:return
	_feedback.kick = .58 if not item else (.32 if item==4 else .8)
	_feedback.queue_redraw()

func regular_hit(yard:Node,item:int) -> void:
	if item:
		yard._motion.resisted = true
		_feedback.sounds[Feedback.PUNCH].pitch_scale = .81 if item in [1,3,5] else .93
	_feedback.cue(Feedback.PUNCH)
	splash.land(yard.infected,STRENGTH[item],yard.eye_actual)

func engage(yard:Node) -> void:
	if _using:return
	_using = true
	var body = yard.body
	if _rest!=body.empty_pose:
		_rest = body.empty_pose
		_open = _rest.right
		_fist = Straight.make_gesture(_open,body.open_right_hand().surface_get_array_len(0),Straight.Shape.FIST)
	_prepare_feedback(yard)
	_feedback.ready_hands()

func _prepare_feedback(yard:Node) -> void:
	if not _feedback:
		_feedback = Feedback.new()
		yard.add_child(_feedback)
		_feedback.setup(yard.interactive)

func _release(yard:Node) -> void:
	if not active:return
	active = false
	if _rest.right==_fist:_rest.right = _open
	if yard.body.parts.HandR.mesh==_fist:yard.body.parts.HandR.mesh = _open
	yard.presentation.invalidate_pose()

func clear(yard:Node) -> void:
	if not _using and not carrying and not regular:return
	if splash:splash.clear()
	if regular:_feedback.sounds[Feedback.PUNCH].pitch_scale = 1.
	regular = false
	if carrying:
		hatchet.clear(yard)
		carrying = false
	_release(yard)
	_using = false
	_struck = false
	_flinch = 0.
	_feedback.reset()
	yard.view.h_offset = 0.
	yard.view.v_offset = 0.
	yard.presentation.invalidate_pose()

func leave(yard:Node) -> void:
	clear(yard)
	if splash:splash.release()
	if hatchet:hatchet.contact.release()
	if _feedback:_feedback.queue_free()

func select(yard:Node,index:int) -> void:
	clear(yard)
	style = index
	hits = 0
	shoves = 0
	misses = 0
	if style and yard._can_punch():engage(yard)

func start(yard:Node,shove:bool) -> void:
	if active or not style or not yard._can_punch() or yard._motion.active or yard.infected.player_hp<=0:return
	engage(yard)
	if not shove and yard.infected.shared_melee:_prepare_splash(yard)
	pushing = shove
	surface = false
	active = true
	_judged = false
	contact = false
	elapsed = 0.
	marks = PUSH[style-1] if shove else PUNCH[style-1]
	if not pushing:
		_rest.right = _fist
		yard.body.parts.HandR.mesh = _fist
		yard.body.parts.HandR.set_blend_shape_value(0,0.)
		yard.presentation.invalidate_pose()

func can_chop(yard:Node) -> bool:
	return style==2 and yard.character.held_item==2 and not yard.long_axe and not yard.character.third and yard.body.gripping \
		and yard._can_use() and not yard._motion.active

func _equip(yard:Node) -> void:
	if carrying:return
	if _using:clear(yard)
	_prepare_feedback(yard)
	if _feedback.sounds.size()>Feedback.SWISH:_feedback.sounds[Feedback.SWISH].pitch_scale = 1.
	if not hatchet:hatchet = preload("hatchet_stroke.gd").new()
	hatchet.arc = yard._motion.arc
	hatchet.equip(yard)
	carrying = true

func chop(yard:Node) -> void:
	if yard.infected.player_hp<=0:return
	_equip(yard)
	hatchet.start()

func busy() -> bool:
	return active or (carrying and hatchet.active)

func tick(yard:Node,dt:float) -> void:
	if splash:splash.advance(dt)
	if regular:
		var m = yard._motion
		if not _rush and m.arc and m.arc.style and m.active and not yard.character.third and m.item in [3,4,5,6] and not (m.item==5 and yard.pick and yard.pick.mounted):
			if _feedback.sounds.size()==Feedback.SWISH:
				_feedback.add_wave(preload("hatchet_stroke.gd").sound(0))
			var rate:float = [1.13,1.53,.81,1.24][m.item-3]
			if m.elapsed>=m.contact-.11/rate:
				_feedback.sounds[Feedback.SWISH].pitch_scale = rate
				_feedback.cue(Feedback.SWISH)
				_rush = true
		_feedback.advance(dt)
		return
	if not style:return
	if can_chop(yard):
		_equip(yard)
		_feedback.advance(dt)
		hatchet.tick(yard,_feedback,dt)
		return
	if carrying:clear(yard)
	if not yard._can_punch() or yard._motion.active:
		clear(yard)
		return
	engage(yard)
	_feedback.advance(dt)
	if yard.infected.player_hp<=0:
		_release(yard)
		return
	if not active:return
	elapsed += dt
	if not _judged and elapsed+.00001>=marks.x:
		_judged = true
		if pushing:
			contact = yard.infected.try_shove(yard,BACKSTEP[style-1])
			if contact:shoves += 1
		else:
			var hp:int = yard.infected.hp
			var result:int = yard.resolve_contact(0,1.)
			contact = result!=yard.Contact.AIR
			surface = contact and result!=yard.Contact.FLESH
			if contact:
				hits += 1
				if splash and result==yard.Contact.FLESH and yard.infected.impact and (yard.infected.hp<hp or yard.infected.impact.on_body):
					splash.land(yard.infected,STRENGTH[0],yard.eye_actual)
		if contact:
			if not surface:_feedback.cue(Feedback.SHOVE if pushing else Feedback.PUNCH)
		else:
			misses += 1
			yard.infected.message("Miss   /   Out of reach or off target")
	if elapsed>=marks.x+marks.y+marks.z:_release(yard)

# Run after the opponent resolves the swipe or bite on the same physics tick.
func react(foe:Node) -> void:
	if not _using and not carrying and not regular:return
	var hurt:bool = foe.player_flash>0.
	if hurt and not _struck:_feedback.cue(Feedback.HURT)
	_struck = hurt
	_flinch = smoothstep(0.,.28,foe.player_flash)

# Leave the fitted 05B pose completely alone at rest. The optical wrist
# travels about 20 cm from that pose, independently of world hit distance.
func present(yard:Node) -> void:
	if regular:
		if not yard.character.third:
			var m = yard._motion
			var kick:float = _feedback.kick
			var ring:float = yard.quarry.age if yard.quarry else 0.
			if m.active and m.resisted and yard.pick and yard.pick.mounted and yard.pick.haft and yard.pick.haft.physics_drive():
				# Sound and damage land on the sight crossing. Let the view
				# kick away from that frame, never before the steel arrives.
				ring = yard.pick.impact_age()
				kick *= smoothstep(0.,1./60.,ring)
			yard.view.h_offset = -.043*_flinch+.011*kick
			yard.view.v_offset = -.037*_flinch+.021*kick
			if m.active and m.kind==yard.Motion.Action.STRIKE:
				if yard.pick and yard.pick.mounted and yard.pick.haft:
					yard.pick.haft.transfer(yard.view,m)
				elif m.arc and m.arc.style:
					m.arc.transfer(yard.view,m.elapsed,m.contact,m.duration,m.resisted,m.item)
			if yard.pick and yard.pick.mounted and yard.pick.response==yard.pick.STONE:
				if ring<.2:yard.view.v_offset += .014*sin(82.*ring)*exp(-17.*ring)
		return
	if carrying:
		hatchet.feedback(yard.view,_flinch)
		if hatchet.contact.pending:hatchet.contact.place(yard.view,yard.character.held_visual)
		return
	if not _using:return
	var hurt := _flinch
	var kick := _feedback.kick
	yard.view.h_offset = -.043*hurt+.011*kick
	yard.view.v_offset = -.037*hurt+.021*kick
	if not active and hurt==0.:return
	Straight.pose_handling(yard.character,_rest,style,marks,elapsed,active,pushing,contact,surface,hurt)
	yard.presentation.invalidate_pose()

# Small contact tick around the sight. Damage uses a different, peripheral
# cue. Both follow resolved physics events, never the mouse button.
class Feedback extends Control:
	const PUNCH := 0
	const SHOVE := 1
	const HURT := 2
	const SWISH := 3
	const CHOP := 4
	const PULL := 5
	var tool_counts := Vector3i.ZERO
	const RATE := 24000
	var kick := 0.
	var pain := 0.
	var counts := Vector3i.ZERO
	var sounds:Array[AudioStreamPlayer] = []
	var _edge:GradientTexture2D
	var _live := false

	func setup(live:bool) -> void:
		_live = live
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		_edge = GradientTexture2D.new()
		_edge.gradient = Gradient.new()
		_edge.gradient.colors = PackedColorArray([Color("600d0500"),Color("8a1b10")])
		_edge.fill = GradientTexture2D.FILL_RADIAL
		_edge.fill_from = Vector2(.5,.5)
		_edge.fill_to = Vector2(1.,1.)
		_edge.gradient.set_offset(0,.39)
		_edge.width = 128
		_edge.height = 128
		# Damage is possible immediately. Empty-hand sounds can wait
		# until the fists are selected, especially on a hatchet-first bind.
		add_wave(null)
		add_wave(null)
		add_wave(thump(HURT))

	func ready_hands() -> void:
		if sounds[PUNCH].stream:return
		sounds[PUNCH].stream = thump(PUNCH)
		sounds[SHOVE].stream = thump(SHOVE)

	func add_wave(wave:AudioStreamWAV) -> void:
		var sound := AudioStreamPlayer.new()
		sound.stream = wave
		add_child(sound)
		sounds.append(sound)

	# Original short dry transients. Cache once, with a different attack
	# and body resonance for knuckles, cloth and an incoming blow.
	static func thump(kind:int) -> AudioStreamWAV:
		var wav := AudioStreamWAV.new()
		wav.mix_rate = RATE
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		var rng := RandomNumberGenerator.new()
		rng.seed = 558+kind
		var pcm := PackedByteArray()
		pcm.resize(RATE/2)
		var low := 0.
		var mid := 0.
		var pitch:float = [96.,72.,59.][kind]
		var crack:float = [.32,.09,.19][kind]
		for n in RATE/4:
			var t := float(n)/RATE
			var noise := rng.randf_range(-1.,1.)
			mid += .49*(noise-mid)
			low += .082*(mid-low)
			var snap := (noise-mid)*crack*exp(-154.*t)+(mid-low)*.34*exp(-64.*t)
			var chest := sin(TAU*(pitch*t+1.33*(1.-exp(-78.*t))))*.41+low*.78
			var value := (snap+chest*exp(-t*(23. if kind!=HURT else 16.)))*smoothstep(0.,.00068,t)
			pcm.encode_s16(n*2,roundi(clampf(value,-.91,.91)*30000.*(1.-smoothstep(.19,.25,t))))
		wav.data = pcm
		return wav

	func cue(kind:int) -> void:
		if kind>=SWISH:tool_counts[kind-SWISH] += 1
		else:counts[kind] += 1
		if kind==HURT:pain = 1.
		elif kind in [PUNCH,SHOVE,CHOP]:kick = 1.
		if _live:sounds[kind].play()
		queue_redraw()

	func reset() -> void:
		kick = 0.
		pain = 0.
		counts = Vector3i.ZERO
		tool_counts = Vector3i.ZERO
		for sound in sounds:sound.stop()
		queue_redraw()

	func advance(dt:float) -> void:
		if kick<=0. and pain<=0.:return
		kick = maxf(0.,kick-dt/.142)
		pain = maxf(0.,pain-dt/.39)
		queue_redraw()

	func _draw() -> void:
		if pain>0.:
			draw_texture_rect(_edge,Rect2(Vector2.ZERO,size),false,Color(1.,1.,1.,.72*pain))
		if kick>0.:
			var radius := 8.+4.*(1.-kick)
			for axis in [Vector2(1.,1.),Vector2(-1.,1.),Vector2(1.,-1.),Vector2(-1.,-1.)]:
				draw_line(size*.5+axis*radius,size*.5+axis*(radius+5.),Color(1.,.92,.76,kick),2.,true)
