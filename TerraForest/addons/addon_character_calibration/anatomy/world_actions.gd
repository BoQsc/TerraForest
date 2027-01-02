# SPDX-License-Identifier: 0BSD
# Presentation side of the host's local action contract. No inventory,
# damage queries, input bindings or knowledge of the yard in this class.
extends RefCounted

const Actor=preload("../player_view.gd")
const Motion=preload("tool_motion.gd")
const Straight=preload("right_straight.gd")
const Pick=preload("pickaxe.gd")
const Haft=preload("haft.gd")
const Spade=preload("spade.gd")
const Arc=preload("swing_arc.gd")
const Chop=preload("hatchet_stroke.gd")
const Grounded=Straight.PUNCH[Straight.GROUNDED-1]
const Push=Straight.PUSH[Straight.GROUNDED-1]
var pair:Pick
var _pick:Pick
var _axe:Pick
var _shovel:Pick
var _arc:Arc
var _hatchet:Chop
var _pushing:=false
var _soil:=true
var _response:=Motion.Contact.AIR
var _offset:=false
var _first:=false
var _armed_item:=0

signal contact(identity:int)
signal pick_rush(identity:int)
signal finished(identity:int,cancelled:bool)
signal item_use_finished(identity:int,cancelled:bool)
var permitted:Callable
var actor:Actor
var motion:=Motion.new()
var punch:=Straight.new()
var supplies:=preload("item_gesture.gd").new()
var use_identity:=0
var identity:=0
var _third:=false
var contacted:=false
var active:bool:
	get:return motion.active or punch.active or supplies.active

func _init(character:Actor)->void:
	actor=character

func prepare()->void:
	actor.presentation.reuse_stationary_legs=true
	motion.prepare(actor)
	supplies.prepare(actor)

func first_person()->bool:
	return actor.shared_motion and actor._world_player and actor.survivor and not actor.third and actor.body.local_view

func _paired(item:int)->bool:
	return item==1 or item==5 or (item==2 and actor.two_handed_axe)

func release_tool()->void:
	_armed_item=0
	if pair:
		pair.release(actor)
		pair=null
	if _hatchet and actor.presentation.gesture==_hatchet:
		actor.presentation.gesture=null
		actor.presentation.invalidate_pose()
	_clear_offset()

func _clear_offset()->void:
	if _offset:
		actor.view.h_offset=0.
		actor.view.v_offset=0.
		_offset=false

func _make_pair(item:int)->Pick:
	var grip:=Pick.new()
	grip.presentation_clock=true
	grip.shovel=item==5
	grip.haft=Spade.new() if grip.shovel else Haft.new()
	grip.haft.configure(item==2,grip.shovel)
	return grip

func _heave()->Arc:
	if not _arc:
		_arc=Arc.new()
		_arc.align_tools=true
		_arc.select(Arc.HEAVE)
	return _arc

# Mount only on the local world camera. The yard and remote bodies own
# their gestures. Never overwrite an item-use or reach animation.
func sync_tool(striking:=false)->void:
	var item:int=actor.held_item
	if not actor._world_player:return
	var optical:bool=first_person() and item>=0 and item<=6 and not actor.presentation.firearm
	if actor.body.stable_view_arms!=optical:actor.body.stable_view_arms=optical
	if _armed_item==0 and item!=1 and item!=2 and item!=5:return
	var ready:bool=optical and actor.body.gripping and actor.body.carry_pose!=null \
		and not actor.body.climbing and not actor.body.swimming
	if not ready or (not striking and not active and (not actor.hands or actor.body.reach<.999)):
		if pair or (_hatchet and actor.presentation.gesture==_hatchet):release_tool()
		return
	if active:return
	if _armed_item and (_armed_item!=item or (item==2 and (pair!=null)!=actor.two_handed_axe)):
		release_tool()
	_armed_item=item
	if _paired(item):
		if pair:return
		if not actor.body.arm_linkage and ClassDB.class_exists("NativeSurvivorArms"):
			actor.body.arm_linkage=ClassDB.instantiate("NativeSurvivorArms")
		match item:
			1:
				if not _pick:_pick=_make_pair(item)
				pair=_pick
			2:
				if not _axe:_axe=_make_pair(item)
				pair=_axe
			5:
				if not _shovel:_shovel=_make_pair(item)
				pair=_shovel
		pair.mount(actor,motion,item==2)
		if pair.shovel:pair.haft.prepare_soil(actor)
	elif item==2 and (not _hatchet or actor.presentation.gesture!=_hatchet):
		if not _hatchet:
			_hatchet=Chop.new()
			_hatchet.arc=_heave()
		_hatchet.bind_carry(actor)

func preview_dig(soil:bool)->void:
	_soil=soil

# The authority has already resolved the live ray. A preview never
# decides the result or grants another damage, wear or harvest event.
func impact(serial:int,kind:String,material:String)->void:
	if serial!=identity:return
	# A matching host receipt can lead the local contact mark. The shovel
	# samples its response only after that mark, including on passive actors.
	var shovel:=pair!=null and pair.shovel and motion.active and motion.item==5
	if not shovel and (not _first or not contacted):return
	if shovel and _response!=Motion.Contact.AIR:return
	if kind=="actor" or kind=="zombie":_response=Motion.Contact.FLESH
	elif kind=="terrain" and shovel:_response=Motion.Contact.SOIL
	elif material=="wood":_response=Motion.Contact.WOOD
	else:_response=Motion.Contact.STONE
	motion.resisted=true
	motion.hard_stop=_response==Motion.Contact.STONE
	if pair:
		pair.response=_response
		if _first and _response==Motion.Contact.SOIL:motion.duration=motion.contact+Spade.SCOOP_RECOVERY
	elif motion.item==2 and _hatchet and motion.active:
		_hatchet.caught=true
		_hatchet.stone=motion.hard_stop
		if not motion.hard_stop:motion.duration=1.17

func show_fill(amount:float)->void:
	motion.bucket.fill(actor,amount if actor.held_item==401 and actor.survivor else -1.)

func hold_supply(item:int,mesh:Mesh,span:float,action:String)->void:
	# A stack debit republishes the equipped slot. Retain the wrist and
	# attached mesh when only the count changed. A model swap still calls
	# hold_item directly to rebuild the new character's hand.
	if actor.held_item==item and actor.body.gripping and actor.body.carry_pose==supplies.carry \
			and actor._held_source==mesh and actor._supply_span==span and actor._supply_use==action:
		return
	actor.hold_item(item,mesh,span,action)

func fit_supply(span:float,action:String)->void:
	var body:Node3D=actor.body
	# Switching supplies can keep the same verb and presenter while the
	# fingers change. Refresh once without passing through an open hand.
	var refit:bool=body.gripping and body.carry_pose==supplies.carry
	supplies.fit(actor,span,action)
	body.carry_pose=supplies.carry
	if refit:body.refresh_grip()

func begin_use(serial:int,item:int)->bool:
	if active or serial<=0 or not available() or item!=actor.held_item or actor.body.carry_pose!=supplies.carry:return false
	use_identity=serial
	_third=actor.third
	supplies.begin(actor,supplies.carry.verb)
	return true

func reach_for(pickup:bool)->void:
	if active or not available():return
	release_tool()
	_third=actor.third
	supplies.begin(actor,"pickup" if pickup else "interact")

func bucket_use(pouring:bool)->bool:
	if active or not available() or actor.held_item!=401:return false
	motion.bucket.next_pour=pouring
	return strike(0,401)

func available()->bool:
	return actor.survivor and actor.body.human and actor.study_hands!=null and actor.visible \
		and (not actor.player or (not actor.player.climbing and not actor.player.swimming)) and actor.body.local_view!=actor.third

func unavailable_hint()->String:
	if not actor.survivor or not actor.body.human or not actor.study_hands:
		return "Enable Human survivor in Player settings to use items"
	if actor.player and actor.player.climbing:return "Leave the ladder before using an item"
	if actor.player and actor.player.swimming:return "Leave the water before using an item"
	return "Wait for the camera to return to the character"

func profile(item:int)->Dictionary:
	if not available() or item!=actor.held_item:return {}
	if item and (not Motion.SWING.has(item) or not actor.body.carry_pose):return {}
	if first_person():
		match item:
			0:
				var timing:Vector4=Push if actor.open_palm_strike else Grounded
				return {"clip":"right_straight","contact":timing.x,"duration":timing.x+timing.y+timing.z}
			1:return _timing(item,Pick.QUICK)
			2:
				if actor.two_handed_axe:return _timing(item,Pick.CHOP)
				return {"clip":"tool_2","contact":Chop.CONTACT,"duration":1.04}
			5:return _timing(item,Pick.DIG if _soil else Pick.THRUST)
	if item==0:return {"clip":"right_straight","contact":Straight.CONTACT,"duration":Straight.DURATION}
	return _timing(item,Motion.SWING[item])

func _timing(item:int,marks:Vector2)->Dictionary:
	return {"clip":"tool_"+str(item),"contact":marks.x/60.,"duration":marks.y/60.}

func strike(serial:int,item:int)->bool:
	if active or not available() or actor.held_item!=item:return false
	_third=actor.third
	_first=first_person() and (item==0 or Motion.SWING.has(item))
	_response=Motion.Contact.AIR
	motion.arc=null
	if _first:
		sync_tool(true)
		if _paired(item) and not pair:return false
		_pushing=item==0 and actor.open_palm_strike
		if item==3 or item==4 or item==6:motion.arc=_heave()
	if item==0 and not actor.third:
		if _pushing:
			punch.elapsed=0.
			punch.active=true
		else:punch.start(actor.body)
	else:
		motion.start(actor,false)
		if _third and item==5 and motion.active:
			# Use the yard's full-body shovel solve with the existing third
			# person clock. Replicas have no local camera or gameplay input.
			if pair:release_tool()
			if not _shovel:_shovel=_make_pair(item)
			pair=_shovel
			pair.mount(actor,motion)
			pair.haft.prepare_soil(actor)
		if pair and (_first or pair.full_body):
			if pair.shovel:pair.haft.digging=(actor.look_pitch<-.30 if _third else _soil)
			pair.begin(actor)
		elif _first and item==2 and _hatchet:
			_hatchet.start()
			motion.contact=Chop.CONTACT
			motion.duration=_hatchet._duration
			actor.presentation.gesture=_hatchet
	if not active:return false
	identity=serial
	contacted=false
	return true

func place()->bool:
	if not available() or active:return false
	release_tool()
	_third=actor.third
	motion.start(actor,true)
	return motion.active

func cancel()->void:
	release_tool()
	if not active and not identity and not use_identity:return
	supplies.cancel(actor)
	motion.cancel(actor)
	punch.cancel(actor.body)
	actor.presentation.invalidate_pose()
	_finish(true)

func _finish(cancelled:bool)->void:
	if pair and pair.shovel:
		if pair.full_body:release_tool()
		else:pair.haft.clear_soil()
	_clear_offset()
	_first=false
	_pushing=false
	if _hatchet:_hatchet.active=false
	_soil=true
	var previous:=identity
	identity=0
	contacted=false
	var use:=use_identity
	use_identity=0
	if previous:finished.emit(previous,cancelled)
	if use:item_use_finished.emit(use,cancelled)

func _draw(alpha:float,dt:float)->void:
	if _first:
		if _offset:
			actor.view.h_offset=0.
			actor.view.v_offset=0.
		_offset=true
		if _hatchet and actor.presentation.gesture==_hatchet:
			motion.advance(actor,dt)
			_hatchet.active=motion.active
			_hatchet.elapsed=motion.elapsed
			_hatchet._duration=motion.duration
	# The punch finishes both sleeves after applying its wrist targets.
	# Do not upload the intermediate relaxed pose to the same skin first.
	if punch.active and _first:
		punch.elapsed+=dt
		var marks:Vector4=Push if _pushing else Grounded
		if punch.elapsed>=marks.x+marks.y+marks.z:
			punch.cancel(actor.body)
			actor.draw_pose(alpha,dt)
		else:
			actor.draw_pose(alpha,dt,false,false)
			Straight.pose_handling(actor,actor.body.empty_pose,Straight.GROUNDED,marks,punch.elapsed,
				true,_pushing,_response!=Motion.Contact.AIR,_response!=Motion.Contact.FLESH,0.,actor.presentation.settled_legs())
		actor.presentation.invalidate_pose()
		return
	actor.draw_pose(alpha,dt)
	if motion.active and pair and pair.shovel and _response==Motion.Contact.SOIL:
		pair.haft.present_soil(motion,actor.presentation.global_basis.x)
	if punch.active:
		punch.sample(actor.body,actor.view.transform,dt)
		actor.presentation.invalidate_pose()
	elif _first and motion.active:
		if pair:pair.haft.transfer(actor.view,motion)
		elif motion.arc:motion.arc.transfer(actor.view,motion.elapsed,motion.contact,motion.duration,motion.resisted,motion.item)
		elif _hatchet and motion.item==2:_hatchet.feedback(actor.view,0.)

func present(alpha:float,dt:float)->void:
	if not available() or _third!=actor.third \
			or (permitted.is_valid() and not permitted.call()):
		cancel()
		actor.draw_pose(alpha,dt)
		return
	# Respect the player's hands-down preference. Lift before starting the clock.
	if not actor.third and actor.body.reach<.999:
		actor.draw_pose(alpha,dt,true)
		return
	# Split a long render interval at the actual pose. The host can replace
	# the equipped stack or unbind the action synchronously in the callback.
	if identity and not contacted:
		var remaining:=motion.contact-motion.elapsed
		# The lab plays the pick through the air eight ticks before contact.
		# Cross this mark once on the same clock, including after a hands-up delay.
		if _first and pair and motion.item==1 and remaining>Pick.RUSH_LEAD and remaining-dt<=Pick.RUSH_LEAD:
			pick_rush.emit(identity)
		if punch.active:remaining=((Push.x if _pushing else Grounded.x) if _first else Straight.CONTACT)-punch.elapsed
		if dt+.000001>=remaining:
			var serial:=identity
			_draw(alpha,maxf(remaining,0.))
			if not active:
				_finish(true)
				return
			contacted=true
			contact.emit(serial)
			if identity!=serial:return
			dt-=remaining
			if dt<.000001:return
	_draw(alpha,dt)
	if use_identity and not supplies.active:_finish(false)
	elif identity and not active:_finish(not contacted)
	elif not active and (_first or (pair and pair.full_body)):_finish(false)
