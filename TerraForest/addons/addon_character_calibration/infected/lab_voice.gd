# SPDX-License-Identifier: 0BSD
# One spatial voice per lab opponent. Vocal samples CC0-1.0, see vocals/NOTICE.txt.
extends AudioStreamPlayer3D

enum { RATTLE, WHEEZE, NOTICE, RUSH, PANT, LUNGE, GRUNT, GASP, HURT, SNARL, LAST }
const LABEL := ["rattle","wheeze","notice","rush","pant","lunge","grunt","gasp","hurt","snarl","last"]
const FOLDER := "res://addons/addon_character_calibration/infected/vocals/"
var clips:Array[AudioStreamWAV]
# Peak-normalized edits. Keep the quiet breaths below a committed attack.
const TRIM := [-10.,-10.,-3.,-6.,-7.,-4.,-5.,-5.,-4.,-3.,-3.]
var cue := -1
var serial := 0
var reactions := 0
var _wait := 0.
var _lock := 0.
var _noticed := false
var _attacking := false
var _moving := false
var _breaths := 0
var _lunges := 0
var _light := 0
var _heavy := 0
var _rng := RandomNumberGenerator.new()
var _camera:Camera3D

# Request and collect each WAV explicitly. Preloading inside the
# background script load left one outstanding object per edit at exit.
static func samples(tree:SceneTree) -> Array[AudioStreamWAV]:
	var requests:Array[String] = []
	var bank:Array[AudioStreamWAV] = []
	for label in LABEL:
		var path:String = FOLDER+label+".wav"
		if ResourceLoader.load_threaded_request(path,"AudioStreamWAV")==OK:
			requests.append(path)
	for path in requests:
		while ResourceLoader.load_threaded_get_status(path)==ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			await tree.process_frame
		var clip := ResourceLoader.load_threaded_get(path) as AudioStreamWAV
		if clip:bank.append(clip)
	if bank.size()!=LABEL.size():bank.clear()
	return bank

func setup(camera:Camera3D,seed_value:int,bank:Array[AudioStreamWAV]) -> void:
	clips = bank
	_camera = camera
	_rng.seed = seed_value
	max_polyphony = 1
	# Explicit falloff keeps the replay mix and the live distance curve
	# together. The 3D player still provides direction at the listener.
	attenuation_model = AudioStreamPlayer3D.ATTENUATION_DISABLED
	reset()

func reset() -> void:
	stop()
	cue = -1
	serial = 0
	reactions = 0
	_wait = .28
	_lock = 0.
	_noticed = false
	_attacking = false
	_moving = false
	_breaths = 0
	_lunges = 0
	_light = 0
	_heavy = 0

func _follow(body:Node) -> void:
	position = body.actor.get_bone_global_pose(body.gait.joints.Head).origin
	var meters := global_position.distance_to(_camera.global_position)
	volume_db = TRIM[cue] - linear_to_db(maxf(1.,meters/1.65))

func _say(body:Node,id:int,rate:float,pause:float) -> void:
	# Attacks cut across a breath. Damage always interrupts, including
	# during a grab. A single mouth never layers two simultaneous cues.
	stop()
	cue = id
	serial += 1
	stream = clips[id]
	pitch_scale = rate*_rng.randf_range(.961,1.034)
	_wait = stream.get_length()/pitch_scale+pause
	_follow(body)
	play()

func react(body:Node,amount:int,head:bool) -> void:
	if amount==0:
		_say(body,PANT,.86,.63)
		_lock = .42
		return
	reactions += 1
	if body.hp<=0:
		_say(body,LAST,.91,0.)
	elif amount>=20:
		_say(body,HURT if _heavy%2==0 else SNARL,.91 if head else .98,.51)
		_heavy += 1
	else:
		_say(body,GRUNT if _light%2==0 else GASP,.98 if head else .90,.48)
		_light += 1
	_lock = .73 if amount>=20 else .33

func advance(body:Node,dt:float) -> void:
	if cue>=0 and _wait>0.:_follow(body)
	_wait -= dt
	_lock -= dt
	if body.hp<=0 or body.player_hp<=0:return
	var aware:bool = body.alert>=0.
	var striking:bool = body.state==body.ATTACK or body.state==body.LOW_BITE
	var chasing:bool = body.state==body.CHASE or body.state==body.CRAWL or body.state==body.LIMP
	var notice := aware and not _noticed
	var attack := striking and not _attacking
	var hurry := chasing and not _moving
	_noticed = aware
	_attacking = striking
	_moving = chasing
	if _lock>0.:return
	if attack:
		_say(body,LUNGE if _lunges%2==0 else RUSH,.93 if body.state==body.LOW_BITE else 1.03,.86)
		_lunges += 1
	elif notice:
		_say(body,NOTICE,.92,1.08)
		_lock = .92
	elif striking or body.state==body.STAGGER or body.state==body.HIT:return
	elif hurry or _wait<=0.:
		var id := RUSH if _breaths%2==1 else PANT
		if not chasing:id = WHEEZE if _breaths%2==1 else RATTLE
		_breaths += 1
		var rest := _rng.randf_range(.62,1.35) if chasing else _rng.randf_range(1.38,3.2)
		_say(body,id,.87 if body.state==body.CRAWL else .97,rest)
		_lock = .63 if chasing else .17
