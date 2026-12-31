# SPDX-License-Identifier: 0BSD
# Presentation side of the host's local action contract. No inventory,
# damage queries, input bindings or knowledge of the yard in this class.
extends RefCounted

const Motion=preload("tool_motion.gd")
const Straight=preload("right_straight.gd")
signal contact(identity:int)
signal finished(identity:int,cancelled:bool)
signal item_use_finished(identity:int,cancelled:bool)
var permitted:Callable
var actor:Node3D
var motion:=Motion.new()
var punch:=Straight.new()
var supplies:=preload("item_gesture.gd").new()
var use_identity:=0
var identity:=0
var _third:=false
var contacted:=false
var active:bool:
	get:return motion.active or punch.active or supplies.active

func _init(character:Node3D)->void:
	actor=character

func prepare()->void:
	actor.presentation.reuse_stationary_legs=true
	motion.prepare(actor)
	supplies.prepare(actor)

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
	if item==0:return {"clip":"right_straight","contact":Straight.CONTACT,"duration":Straight.DURATION}
	if not Motion.SWING.has(item) or not actor.body.carry_pose:return {}
	var marks:Vector2=Motion.SWING[item]
	return {"clip":"tool_"+str(item),"contact":marks.x/60.,"duration":marks.y/60.}

func strike(serial:int,item:int)->bool:
	if active or not available() or actor.held_item!=item:return false
	_third=actor.third
	if item==0 and not actor.third:
		punch.start(actor.body)
	else:
		motion.start(actor,false)
	if not active:return false
	identity=serial
	contacted=false
	return true

func place()->bool:
	if not available() or active:return false
	_third=actor.third
	motion.start(actor,true)
	return motion.active

func cancel()->void:
	if not active and not identity and not use_identity:return
	supplies.cancel(actor)
	motion.cancel(actor)
	punch.cancel(actor.body)
	actor.presentation.invalidate_pose()
	_finish(true)

func _finish(cancelled:bool)->void:
	var previous:=identity
	identity=0
	contacted=false
	var use:=use_identity
	use_identity=0
	if previous:finished.emit(previous,cancelled)
	if use:item_use_finished.emit(use,cancelled)

func _draw(alpha:float,dt:float)->void:
	actor.draw_pose(alpha,dt)
	if punch.active:
		punch.sample(actor.body,actor.view.transform,dt)
		actor.presentation.invalidate_pose()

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
		var remaining:=Straight.CONTACT-punch.elapsed if punch.active else motion.contact-motion.elapsed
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
