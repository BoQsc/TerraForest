# SPDX-License-Identifier: 0BSD
extends "res://addons/world_runtime/sound_observer.gd"
## Only the game bridge knows about world nodes. Material sampling, pause,
## cadence, fire residency and the user's volume controls stay with the host.
const Stage = preload("res://addons/stillwood/mixer.gd")
const DoorTarget = preload("res://addons/characters/runtime/obstacle_target.gd")
const SHORE_PROBES := [Vector3.LEFT,Vector3.FORWARD,Vector3.RIGHT,Vector3.BACK]
const HANDGUN := {"magazine_out":"gun/release","magazine_seated":"gun/seat",
	"slide_release":"gun/rack","case_eject":"gun/brass","dry_fire":"gun/empty"}
const CONTACT := {"metal":"work/metal","iron":"work/metal","wood":"work/hammer",
	"stone":"work/pick","rock":"work/pick","dirt":"work/dig","soil":"work/dig",
	"grass":"work/dig","vegetation":"carry/brush","leaves":"carry/brush","glass":"work/shatter"}
var _beds := {}
var _generation := 0
var _driving := false
var _tab := ""
var _idle_key := ""
var _night := false
var _rain := false
var _probe := 0
var _water_ticks := 0
var _shore_position := Vector3.INF
var _load_revision := -1
var _loaded := false
var _steps := 0
var _running := 0
var _rest_ticks := 0
var _fall_speed := 0.0
var _chest_open := false
var _torch := false
var _rushed_pick := 0

func _audio_label() -> String:
	return "Stillwood sound effects and ambience"

func add_controls() -> void:
	super.add_controls()
	if not game.session_menu.built: return
	var row := HBoxContainer.new()
	game.session_menu.pages["Audio"].add_child(row)
	var label := Label.new()
	label.text = "Ambience preview"
	row.add_child(label)
	for title: String in ["Night","Rain"]:
		var button := CheckButton.new()
		button.text = title
		button.tooltip_text = "Audio only for this session. Outdoors, after you resume."
		button.toggled.connect(_set_condition.bind(title))
		row.add_child(button)

func _set_condition(value: bool, condition: String) -> void:
	if condition=="Night": _night = value
	elif condition=="Rain": _rain = value

func initialize() -> void:
	initialized = true
	audio = Stage.new()
	audio.name = "Stillwood"
	add_child(audio)
	if not audio.prepare():
		push_error("Stillwood bank is absent or out of date")
		timer.stop()
		audio.queue_free()
		audio = null
		return
	_attach_world()
	game.ecosystem.tree_toppled.connect(_tree_toppled)
	game.world_attack.impact_resolved.connect(_swing)
	game.tool_view.pick_rush.connect(_pick_rush)
	game.world_attack.contact_effect.connect(_confirmed_contact)
	game.doors.swing_started.connect(_door)
	game.player_life.wounded.connect(_wounded)
	game.player_hud.navigation_changed.connect(_navigate)
	_driving = game.world_vehicle.driving
	if is_instance_valid(game.combat): game.combat.sound_stage = self
	game.tool_view.human.handgun_event.connect(_handgun)
	# Inventory owners confirm the action even if the animation was interrupted.
	game.player_hud.consumed.connect(_consumed)
	game.player_hud.crafted.connect(_crafted)
	game.pickups.item_collected.connect(_collected)
	game.ground_interaction.gathered.connect(_gathered)
	game.lakes.transferred_water.connect(_water_transfer)
	_chest_open = game.storage.opened
	game.storage.panel.visibility_changed.connect(_storage_changed)
	_torch = _lit()
	game.player_hud.menu_changed.connect(_pack)
	game.tool_view.equipped.connect(_equipped)
	game.zombies.child_entered_tree.connect(_watch_actor)
	for actor in game.zombies.get_children(): _watch_actor(actor)

func _watch_actor(actor: Node) -> void:
	if not actor is CharacterBody3D or not actor.has_signal("attack_started"): return
	if not actor.has_signal("damaged") or not actor.has_signal("died"): return
	# Recycling a visible rig must not leave duplicate signal connections.
	if actor.is_connected("attack_started",_rush.bind(actor)): return
	actor.connect("attack_started",_rush.bind(actor))
	actor.connect("damaged",_hurt.bind(actor))
	actor.connect("died",_last.bind(actor))
	if actor.has_signal("attack_contact"): actor.connect("attack_contact",_hit_obstacle.bind(actor))
	if actor.has_signal("movement_mode_changed"): actor.connect("movement_mode_changed",_movement.bind(actor))

func _hit_obstacle(_action: String, damage: float, point: Vector3, actor: Node3D) -> void:
	if damage > 0 and actor.target is DoorTarget:
		_play("infected/breach",point,false)

func _movement(mode: String, actor: Node3D) -> void:
	if mode=="crawling": _play("infected/drag",actor.global_position,false)

func _rush(_action: String, actor: Node3D) -> void:
	_play("infected/rush",actor.global_position,false)

func _hurt(_part: String, remaining: float, actor: Node3D) -> void:
	if remaining>0: _play("infected/hurt",actor.global_position,false)

func _last(actor: Node3D) -> void:
	_play("infected/last",actor.global_position,false)
	if not _audible() or actor.global_position.distance_squared_to(audio.listener)>32*32: return
	var generation := _generation
	# The body settles after the voice. A recycled rig may already be alive.
	await get_tree().create_timer(.56,false).timeout
	if generation==_generation and _audible() and is_instance_valid(actor) and actor.is_inside_tree() and not actor.alive:
		_play("body/fall",actor.global_position,false)

func _pick_rush(identity: int) -> void:
	var pending: Dictionary = game.world_attack.pending
	if identity<=0 or identity==_rushed_pick or pending.get("identity")!=identity or pending.get("item")!=1: return
	_rushed_pick = identity
	_play("work/pick-air",audio.listener,true)

func _swing(identity: int, hit: bool) -> void:
	# A missed Survivor pick already made its air sound on the downswing.
	if hit or identity==_rushed_pick: return
	var pending: Dictionary = game.world_attack.pending
	if pending.get("identity") == identity and pending.get("item") in [1,2,3,4,5,6]:
		_play("work/miss",audio.listener,true)

func _confirmed_contact(target: Dictionary) -> void:
	# The durability owner plays the impact. Only destruction adds debris.
	var stone: bool = target.get("material","") in ["stone","rock"]
	if target.get("repairing",false):
		_play("work/drag" if stone else "work/hammer",audio.listener,true)
	elif target.get("destroyed",false) and target.get("kind") in ["cover","block","model"]:
		if stone: _play("work/rubble",target.get("position",audio.listener),false)
		elif target.get("material")=="wood": _play("work/snap",target.get("position",audio.listener),false)

# The quest owns the strike and AI hearing. Warm the original procedural
# chime when the mine becomes resident, outside the contact path.
func prepare_shift_bell() -> void:
	if audio: audio.prepare_shift_bell()

func shift_bell(point: Vector3) -> void:
	if not _audible(): return
	# A player can load inside the mine before the session attaches audio.
	audio.prepare_shift_bell()
	_play("shelter/bell",point,false)

func _door(point: Vector3, opening: bool) -> void:
	if game.quests.at_shift_gate(point):
		if opening: _play("shelter/chain",point,false)
		_play("shelter/gate",point,false)
		return
	if opening: _play("shelter/latch",point,false)
	_play("shelter/door",point,false)

func _wounded(remaining: float) -> void:
	_play("body/effort",audio.listener,true)
	if remaining <= 25: _play("body/pulse",audio.listener,true)

func _navigate(tab: String) -> void:
	if _tab == "" or tab == _tab: return
	var was := _tab
	_tab = tab
	var key := "kit/press"
	if tab == "Map": key = "kit/unfold"
	elif was == "Map": key = "kit/fold"
	elif tab == "Backpack": key = "kit/release"
	_play(key,audio.listener,true)

func _pack(open: bool) -> void:
	_tab = "Backpack" if open else ""
	_play("cache/search" if open else "cache/zip",audio.listener,true)

func _lit() -> bool:
	var flame: Node3D = game.tool_view.human.torch_effects
	return is_instance_valid(flame) and flame.burning

func _equipped(item: int) -> void:
	var burning := item==6 and _lit()
	if burning and not _torch: _play("camp/strike",audio.listener,true)
	else: _play("carry/sleeve",audio.listener,true)
	_torch = burning

func _storage_changed() -> void:
	if not is_instance_valid(game) or not is_inside_tree() or not game.storage.panel.is_inside_tree(): return
	if _chest_open==game.storage.opened: return
	_chest_open = game.storage.opened
	_play("shelter/drawer",audio.listener,true)

func _collected(inventory: RefCounted) -> void:
	if inventory==game.player_hud.inventory: _play("cache/take",audio.listener,true)

func _gathered(inventory: RefCounted, species: int) -> void:
	if inventory!=game.player_hud.inventory: return
	match species:
		0: _play("work/stone",audio.listener,true)
		7: _play("work/snap",audio.listener,true)
		_: _collected(inventory)

func _water_transfer(inventory: RefCounted) -> void:
	if inventory==game.player_hud.inventory: _play("care/flask",audio.listener,true)

func _crafted(item: int) -> void:
	match item:
		1,2,5: _play("work/hone",audio.listener,true)
		101,103: _play("work/stone",audio.listener,true)
		301,302,303,304,305,306,204: _play("care/dressing",audio.listener,true)
		6: _play("work/snap",audio.listener,true)

func _audible() -> bool:
	return is_inside_tree() and audio!=null and audio.enabled and not suspended

func _consumed(item: int) -> void:
	if not _audible(): return
	var food: Dictionary = game.player_hud.Consumables.ITEMS.get(item,{})
	if food.get("xp",0)>0: _play("kit/unfold",audio.listener,true)
	elif food.get("food",0)>0:
		_play("care/bite",audio.listener,true)
		var generation := _generation
		await get_tree().create_timer(.79,false).timeout
		if generation==_generation and _audible(): _play("care/swallow",audio.listener,true)

func reset_world() -> void:
	_generation += 1
	_rushed_pick = 0
	_driving = game.world_vehicle.driving
	_tab = ""
	_idle_key = ""
	_probe = 0
	_water_ticks = 0
	_shore_position = Vector3.INF
	_load_revision = -1
	_loaded = false
	_steps = 0
	_running = 0
	_rest_ticks = 0
	_fall_speed = 0.0
	_chest_open = game.storage.opened
	_torch = _lit()
	_beds.clear()
	super.reset_world()

func tick() -> void:
	if not is_instance_valid(game): return
	if not initialized:
		if game.startup_complete and game.session_menu.built: initialize()
		return
	if epoch!=game.terrain.epoch: reset_world()
	if not audio.enabled or not active():
		if not suspended: reset_world()
		suspended = true
		return
	var body: CharacterBody3D = game.player
	var position := body.global_position
	audio.listener = game.camera.global_position
	if suspended:
		last_position = position
		cadence.reset()
		suspended = false
	if not pending.is_empty() and Time.get_ticks_msec()-pending.started>100: pending.clear()
	var velocity := body.velocity
	# The listener still turns, hears remote steps and updates the scene at rest.
	if position!=last_position or _fall_speed>0 or velocity.y < -4.5:
		var travel := position-last_position
		last_position = position
		if travel.length_squared()>4.0 or game.fly or game.world_vehicle.driving or body.has_meta("_tf_session_carrier"):
			_fall_speed = 0.0
			_running = 0
			cadence.reset()
		else:
			var grounded := body.is_on_floor()
			if _fall_speed>0 or velocity.y < -4.5: _vertical(grounded,velocity.y,position)
			var speed := Vector2(velocity.x,velocity.z).length()
			if cadence.advance(Vector2(travel.x,travel.z).length(),speed,grounded):
				footstep(position,"run" if speed>7 else "walk")
	elif cadence.walking:
		cadence.reset()
	if not _avatars.is_empty(): _remote_steps()
	soundscape_seconds += timer.wait_time
	if soundscape_seconds>=.25:
		soundscape_seconds = fmod(soundscape_seconds,.25)
		soundscape()

func _vertical(grounded: bool, vertical: float, point: Vector3) -> void:
	if not grounded:
		_fall_speed = maxf(_fall_speed,-vertical)
		return
	if _fall_speed >= 4.5:
		var depth: float = game.lakes.depth_at(point+Vector3.UP*.05)
		if is_finite(depth): _play("sole/wade" if depth>.03 else "sole/landing",point,true)
	_fall_speed = 0.0

func _carrying_pack() -> bool:
	var state: Dictionary = game.player_hud.state
	var revision := int(state.get("revision",-1))
	if revision==_load_revision: return _loaded
	_load_revision = revision
	_loaded = false
	var full := 0
	# Use the cached HUD rows. The first ten slots are the belt.
	var slots: Array = state.get("slots",[])
	for i in range(10,mini(32,slots.size())):
		if slots[i].count>0:
			full += 1
			if full>=6:
				_loaded = true
				break
	return _loaded

func _contact(surface: String, point: Vector3, gait: String, local: bool) -> void:
	var running := gait=="run"
	var straps := false
	if local:
		_steps += 1
		straps = _steps%3==0 and _carrying_pack()
		if running:
			_running = mini(14,_running+1)
			_rest_ticks = 0
	audio.step(surface,point,running,local,straps)

func _flame(point: Vector3) -> int:
	return audio.at("camp/fire",point)

func _environment(point: Vector3, occupied: bool, sheltered: bool) -> void:
	# At most one nearby water query per outdoor environment observation.
	var shore := false
	if game:
		if _driving != game.world_vehicle.driving:
			_driving = game.world_vehicle.driving
			_play("vehicle/door",point,true)
		if _running>0 and (game.fly or _driving): _running = 0
		if _running>0:
			_rest_ticks += 1
			if _rest_ticks>=3:
				if _running>=14 and not _driving: _play("body/winded",point,true)
				_running = 0
		if sheltered:
			_water_ticks = 0
		else:
			var test: Vector3 = point+SHORE_PROBES[_probe]*3.0-Vector3.UP*.55
			_probe = (_probe+1)%4
			var depth: float = game.lakes.depth_at(test)
			if is_finite(depth) and depth>.05 and depth<1.6:
				_water_ticks = 5
				_shore_position = point
			else: _water_ticks = maxi(0,_water_ticks-1)
			shore = _water_ticks>0 and point.distance_squared_to(_shore_position)<25.0
	# Keep one location bed, one weather bed and one running engine.
	_blend("air/conifers",occupied and not sheltered and not shore and not _night,point)
	_blend("air/interior",sheltered,point)
	_blend("air/shore",shore,point)
	_blend("air/night",_night and not sheltered and not shore,point)
	_blend("air/rain",_rain and not sheltered,point)
	_blend("vehicle/idle",_driving,point)

func _blend(key: String, wanted: bool, point: Vector3) -> void:
	if not _beds.has(key):
		# If all three slots are occupied, let the outgoing bed finish fading.
		if not wanted or _beds.size()>=Stage.AIR: return
		var handle: int = audio.near(key,-60)
		if handle==0: return
		_beds[key] = {"handle":handle,"db":-60.0}
	var layer: Dictionary = _beds[key]
	layer.db = move_toward(layer.db,0 if wanted else -60,7.5)
	if not wanted and layer.db<=-60:
		audio.stop(layer.handle)
		_beds.erase(key)
	elif not audio.update_loop(layer.handle,point,layer.db):
		_beds.erase(key)

func _tree_toppled(point: Vector3) -> void:
	if not audio or not audio.enabled or suspended: return
	if point.distance_squared_to(audio.listener)>135.0*135.0: return
	var generation := _generation
	# Let the final contact speak first. A reset invalidates delayed playback.
	await get_tree().create_timer(.50,false).timeout
	if is_inside_tree() and generation==_generation and not suspended:
		audio.at("work/fall",point)

func tool_contact(target: Dictionary, point: Vector3, local: bool) -> void:
	if not audio or suspended or not point.is_finite(): return
	var material := str(target.get("material",""))
	var key := "work/beam"
	if target.get("repairing",false): key = "work/hammer"
	else:
		match str(target.get("kind","")):
			"actor","zombie": key = "fight/strike"
			"tree": key = "work/chop"
			"terrain":
				key = CONTACT.get(material_at(point),"work/dig")
				if local and key=="work/dig" and game.world_attack.pending.get("item")==5:
					key = "work/scoop"
			"cover": key = "work/pick" if material=="stone" else "carry/brush"
			_: key = CONTACT.get(material,"work/beam")
	_play(key,point,local)

func _play(key: String, point: Vector3, local: bool) -> void:
	if not audio or suspended or not point.is_finite(): return
	if local: audio.near(key)
	else: audio.at(key,point)

func infected_idle(point: Vector3) -> void:
	if not audio: return
	var key := "infected/rest"
	# An actual nearby actor can be heard breathing. Never invent a threat.
	var distance: float = audio.listener.distance_squared_to(point)
	if distance < 8*8 and _idle_key != "infected/breath":
		key = "infected/breath"
	elif distance < 18*18 and _idle_key != "infected/cough" and audio.random.randf() < .28:
		key = "infected/cough"
	_idle_key = key
	_play(key,point,false)

func stop_infected_idle() -> void:
	if not audio: return
	for key in ["infected/breath","infected/cough","infected/rest"]: audio.stop_sound(key)

func flesh_hit(point: Vector3, local: bool) -> void:
	_play("fight/strike",point,local)

func gunshot(point: Vector3, weapon: int, local: bool) -> void:
	var key := "gun/sidearm" if weapon==9 else ("gun/automatic" if weapon==8 else "gun/rifle")
	if not audio:return
	if not local and point.distance_squared_to(audio.listener)>80*80: key = "gun/valley"
	elif weapon==8 and Stage.Assets.key_for(8)=="weapon.korven":
		var report:="gun/korven" if local else "gun/korven-spatial"
		if audio._cues.has(report):key=report
	_play(key,point,local)

func explosion(point: Vector3) -> void:
	if not _audible(): return
	if is_instance_valid(game) and is_instance_valid(game.combat):
		audio.set_blast_reach(game.combat.barrel_distance)
	_play("fight/blast",point,false)

func reload_action(seated: bool) -> void:
	_play("gun/seat" if seated else "gun/release",audio.listener,true)

func remote_reload(point: Vector3, event: String) -> void:
	if HANDGUN.has(event): _play(HANDGUN[event],point,false)

func impact(point: Vector3, material: String) -> void:
	var key := "strike/chip"
	match material:
		"flesh": key = "fight/strike"
		"metal","iron","copper": key = "strike/iron"
		"wood","foliage": key = "strike/pine"
	_play(key,point,false)

func _handgun(event: String, _details: Dictionary) -> void:
	if HANDGUN.has(event): _play(HANDGUN[event],audio.listener,true)

func _exit_tree() -> void:
	if is_instance_valid(game) and is_instance_valid(game.combat) and game.combat.sound_stage==self:
		game.combat.sound_stage = null
