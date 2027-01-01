# SPDX-License-Identifier: 0BSD
extends Node3D
## Stillwood. Put an action in the listener's hands or at its physical source.
## Decoding and allocation of players belong to preparation, never to an impact.
const ROOT := "res://addons/stillwood/"
const Assets = preload("res://addons/tf_content/asset_library.gd")
const ROUTES := ["Effects","Weapons","Ambience","Voices","UI"]
const TRAIL := ["sole/track","sole/track-run"]
const GRASS := ["sole/needles","sole/needles-run"]
const STONE := ["sole/stone","sole/stone-run"]
const FOOTSTEPS := {
	"rock":STONE, "stone":STONE, "grass":GRASS, "leaves":GRASS, "soil":TRAIL,
	"wood":["sole/boards","sole/boards-run"], "snow":["sole/snow","sole/snow-run"],
	"water":["sole/wade","sole/wade-run"], "metal":["sole/grate","sole/grate-run"],
	"mud":["sole/mire","sole/mire-run"]
}
const CLOSE := 10
const SPATIAL := 22
const AIR := 3
const CAP := CLOSE + SPATIAL + AIR
const MAX_LOOPS := 8

class Channel:
	var node: Node
	var handle := 0
	var key := ""
	var priority := 0
	var loop := false
	var pending := false
	var gain := 0.0

var random := RandomNumberGenerator.new()
var listener := Vector3.ZERO
var enabled := true
var played := 0
var dropped := 0
var bytes := 0
var _korven_db := 10.5
var _serial := 0
var _flush_scheduled := false
var _channels: Array[Channel] = []
var _cues: Dictionary[String,Dictionary] = {}

func prepare() -> bool:
	if not _channels.is_empty(): return false
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(ROOT+"cues.module.json"))
	if not sheet is Dictionary or sheet.get("format") != 1 or not sheet.get("cues") is Dictionary: return false
	if sheet.cues.is_empty() or sheet.cues.size() > 200: return false
	var library: Resource = load(ROOT+"library.res")
	if not library or library.get_meta("index_sha256","") != FileAccess.get_sha256(ROOT+"cues.module.json"): return false
	var grouped: Dictionary = library.get_meta("groups",{})
	var built: Dictionary[String,Dictionary] = {}
	for key: String in sheet.cues:
		var row: Dictionary = sheet.cues[key]
		if row.bus not in ROUTES or row.files.is_empty() or row.files.size()>16: return false
		if not grouped.has(key) or grouped[key].size() != row.files.size(): return false
		# Retain the already parsed row, excluding authoring-only data.
		var cue := row
		cue.erase("files")
		cue.erase("source")
		cue.priority = int(cue.priority)
		cue.bus = StringName("TerraForest"+str(cue.bus))
		cue.last = -1
		cue.choices = grouped[key]
		for stream in cue.choices:
			if not stream or stream.get_length()<=0: return false
			if stream is AudioStreamOggVorbis and not stream.loop: return false
		built[key] = cue
	_cues = built
	bytes = FileAccess.open(ROOT+"library.res",FileAccess.READ).get_length()
	# Separate variation history for the shooter and nearby players.
	for key:String in ["gun/korven","gun/korven-spatial"]:
		var id:="audio.korven.local" if key=="gun/korven" else "audio.korven"
		var path:=Assets.role(id,"gameplay")
		if path.is_empty():continue
		var bank:=load(path) as Resource
		if bank and bank.has_meta("voices"):
			var rifle:Dictionary=built["gun/automatic"].duplicate()
			rifle.choices=bank.get_meta("voices")
			_cues[key]=rifle
			bytes+=FileAccess.open(path,FileAccess.READ).get_length()
	random.randomize()
	for bus: String in ROUTES:
		if AudioServer.get_bus_index("TerraForest"+bus) >= 0: continue
		AudioServer.add_bus()
		var index := AudioServer.bus_count-1
		AudioServer.set_bus_name(index,"TerraForest"+bus)
		AudioServer.set_bus_send(index,"TerraForestEffects" if bus=="Weapons" else "Master")
		if bus=="Weapons": set_volume(bus,.37)
	_calibrate_korven()
	for i in CAP:
		var slot := Channel.new()
		if i >= CLOSE and i < CLOSE+SPATIAL:
			slot.node = AudioStreamPlayer3D.new()
			slot.node.playback_type = AudioServer.PLAYBACK_TYPE_STREAM
		else:
			slot.node = AudioStreamPlayer.new()
		add_child(slot.node)
		_channels.append(slot)
	return true

func near(key: String, trim := 0.0) -> int:
	return _start(key,listener,true,trim)

func at(key: String, point: Vector3, trim := 0.0) -> int:
	return _start(key,point,false,trim)

func prepare_shift_bell() -> void:
	if _cues.has("shelter/bell"): return
	var tone := AudioStreamWAV.new()
	tone.format = AudioStreamWAV.FORMAT_16_BITS
	tone.mix_rate = 22050
	tone.data = ClassDB.instantiate("NativeBlackridge").chime()
	_cues["shelter/bell"] = {"bus":&"TerraForestEffects","choices":[tone],"last":-1,
		"db":0.0,"reach":38.0,"priority":85,"loop":false}

func set_blast_reach(metres: float) -> void:
	# Only new voices inherit the current barrel simulation radius.
	if is_finite(metres) and metres>0 and _cues.has("fight/blast"):
		_cues["fight/blast"].reach = metres

func step(surface: String, point: Vector3, running: bool, local: bool, laden := false) -> int:
	var key: String = FOOTSTEPS.get(surface,TRAIL)[int(running)]
	var h := _start(key,point,local,0.0)
	if h and laden: _start("carry/straps",point,local,-3)
	return h

func _start(key: String, point: Vector3, local: bool, trim: float) -> int:
	if not enabled or not _cues.has(key) or not point.is_finite() or not is_finite(trim): return 0
	var cue: Dictionary = _cues[key]
	if not local and (cue.reach <= 0 or listener.distance_squared_to(point) > cue.reach*cue.reach):
		dropped += 1
		return 0
	var bed: bool = local and cue.loop
	var first := (CLOSE+SPATIAL if bed else 0) if local else CLOSE
	var end := (CAP if bed else CLOSE) if local else CLOSE+SPATIAL
	var free_slot := -1
	var steal := -1
	var weakest: int = cue.priority
	var loops := 0
	for i in range(first,end):
		var item := _channels[i]
		if not item.handle or (not item.pending and not item.node.playing):
			if free_slot < 0: free_slot = i
			if not cue.loop: break
		elif item.loop: loops += 1
		elif item.priority < weakest:
			weakest = item.priority
			steal = i
	var index := free_slot if free_slot>=0 else steal
	if index<0 or (not local and cue.loop and loops>=MAX_LOOPS):
		dropped += 1
		return 0
	var slot := _channels[index]
	var n: int = cue.choices.size()
	var variant := 0
	if n>1:
		if cue.last<0: variant = random.randi_range(0,n-1)
		else: variant = (cue.last+random.randi_range(1,n-1)) % n
	cue.last = variant
	var player := slot.node
	if slot.handle: player.stop()
	player.stream = cue.choices[variant]
	slot.gain = _korven_db if local and key=="gun/korven" else cue.db
	player.volume_db = slot.gain + clampf(trim,-60,0)
	player.bus = cue.bus
	if not local:
		player.global_position = point
		player.unit_size = clampf(cue.reach*.115,2.0,12.0)
		player.max_distance = cue.reach
	_serial += 1
	slot.handle = _serial*CAP + index
	slot.key = key
	slot.priority = cue.priority
	slot.loop = cue.loop
	# The study leaves 240 ms before contact for offline editing. In play
	# contact is already confirmed, so allow just 12 ms for the transient.
	# A world reset can cancel contacts or ambience in the same physics tick.
	# Start them on the scene queue before the frame's audio update.
	slot.pending = cue.loop or (local and key.begins_with("sole/"))
	if slot.pending:
		# The pool already records pending starts. Queue at most one callback,
		# even if the same channel is stopped and reused many times this tick.
		if not _flush_scheduled:
			_flush_scheduled = true
			_flush_voices.call_deferred()
	else: player.play(.228 if key=="work/chop" else 0.0)
	played += 1
	return slot.handle

func _flush_voices() -> void:
	_flush_scheduled = false
	if not enabled or not is_inside_tree(): return
	for slot in _channels:
		if slot.pending:
			slot.pending = false
			slot.node.play()

func _lookup(handle: int) -> Channel:
	if handle <= 0 or _channels.is_empty(): return null
	var slot := _channels[handle % CAP]
	return slot if slot.handle==handle else null

func update_loop(handle: int, point: Vector3, trim := 0.0) -> bool:
	var slot := _lookup(handle)
	if not slot or not slot.loop or not point.is_finite() or not is_finite(trim): return false
	if slot.node is AudioStreamPlayer3D:
		if point.distance_to(listener)>slot.node.max_distance:
			stop(handle)
			return false
		slot.node.global_position = point
	slot.node.volume_db = slot.gain + clampf(trim,-60,0)
	return true

func stop(handle: int) -> bool:
	var slot := _lookup(handle)
	if slot==null: return false
	slot.node.stop()
	slot.node.stream = null
	slot.handle = 0
	slot.pending = false
	slot.key = ""
	return true

func stop_sound(key: String) -> void:
	for slot in _channels:
		if slot.key==key: stop(slot.handle)

func clear() -> void:
	for slot in _channels:
		if slot.handle: stop(slot.handle)
	for key: String in _cues: _cues[key].last = -1

func set_enabled(value: bool) -> void:
	enabled = value
	if not enabled: clear()

func set_volume(bus: String, value: float) -> void:
	if bus not in ROUTES or not is_finite(value) or value<0 or value>1: return
	var index := AudioServer.get_bus_index("TerraForest"+bus)
	if index<0: return
	AudioServer.set_bus_mute(index,value==0)
	AudioServer.set_bus_volume_db(index,linear_to_db(maxf(.0001,value)))
	if not _channels.is_empty() and bus in ["Weapons","Effects"]: _calibrate_korven()

func _calibrate_korven() -> void:
	# Match the local KORVEN master at 37% Weapons and 80% Effects.
	# Above that point keep 5% of further dB increases for burst headroom.
	var buses := AudioServer.get_bus_volume_db(AudioServer.get_bus_index("TerraForestWeapons"))
	buses += AudioServer.get_bus_volume_db(AudioServer.get_bus_index("TerraForestEffects"))
	_korven_db = 10.5 - .95 * maxf(0.0, buses - linear_to_db(.37 * .8))
	# A live slider change also affects the tails of previous rounds.
	for i in mini(CLOSE,_channels.size()):
		var slot := _channels[i]
		if slot.key=="gun/korven" and slot.node.playing:
			slot.node.volume_db += _korven_db - slot.gain
			slot.gain = _korven_db

func _exit_tree() -> void:
	clear()
