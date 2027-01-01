# SPDX-License-Identifier: 0BSD
extends SceneTree
const Options = preload("res://addons/world_runtime/session_options.gd")
const Mixer = preload("res://addons/stillwood/mixer.gd")
const World = preload("res://addons/stillwood/world.gd")
const AssetLibrary = preload("res://addons/tf_content/asset_library.gd")
const PICK_ASSET := "audio.survivor_pick"
const INDEX := "res://addons/stillwood/cues.module.json"
const PICK_PCM := {
	"work/pick":"ddadae74297f2224582c2e489805b60bd21eed0384bff9502a2503b5c8b0c7b9",
	"work/pick-air":"62558b7b0fbe92b8ea258e963d284b0b64f8704c6a11a794555f92779d1b5844"
}
var failures := 0
var checks := 0

func verify(value: bool, label: String) -> void:
	checks += 1
	if not value:
		failures += 1
		print("FAIL ",label)

# Small in-memory host: no world, player input, caches or save path.
class Rig extends CharacterBody3D:
	signal attack_started(action: String)
	signal damaged(part: String, remaining: float)
	signal died
	signal movement_mode_changed(mode: String)
	signal attack_contact(action: String, damage: float, point: Vector3)
	var target: Node3D
	var alive := true

class Torch extends Node3D:
	var burning := false

class Hooks extends Node:
	signal tree_toppled(point: Vector3)
	signal density_ray_received(reply: Dictionary)
	signal equipped(item: int)
	signal handgun_event(event_name: String, details: Dictionary)
	signal item_use_finished(identity: int, cancelled: bool)
	signal menu_changed(open: bool)
	signal navigation_changed(tab: String)
	signal crafted(item: int)
	signal consumed(item: int)
	signal item_collected(inventory: RefCounted)
	signal gathered(inventory: RefCounted, species: int)
	signal transferred_water(inventory: RefCounted)
	var torch_effects: Node3D
	var inventory := RefCounted.new()
	var state := {"revision":1,"slots":[]}
	var native_revision := 1
	var probe_depth := 0.0
	var samples := 0
	var gate := false
	var changed_since_save := false
	var world_ready := true
	var epoch := 1
	var current := 229
	const Consumables = preload("res://addons/player_runtime/consumables.gd")
	func at_shift_gate(_point: Vector3) -> bool: return gate
	func depth_at(_point: Vector3) -> float:
		samples += 1
		return probe_depth

class Hands extends Hooks:
	signal pick_rush(identity:int)
	var human: Hooks = self

class Menu extends CanvasLayer:
	var built := false
	var developer := false
	func pauses_world() -> bool: return false

class Swing extends RefCounted:
	func animate_toggle(_batch, identity, _guard) -> Dictionary:
		return {"ok":identity>0, "open":identity==1}
	func get_instance(_identity) -> PackedFloat32Array:
		return PackedFloat32Array([1,0,0,2,0,1,0,3,0,0,1,4])

class Vitality extends RefCounted:
	var health := 100.0
	func damage(amount: float) -> bool:
		if amount <= 0.0: return false
		health -= amount
		return true
	func snapshot() -> Dictionary: return {"health":health,"dead":false}

class Fixture extends Node:
	var temporary_world := true
	var impact_effects: Node
	var player := CharacterBody3D.new()
	var camera := player
	var fly := false
	var app_focused := true
	var benchmark_enabled := false
	var combat: Node3D = load("res://addons/player_runtime/combat_world.gd").new()
	var zombies := Node3D.new()
	var terrain := Hooks.new()
	var session_menu := Menu.new()
	var tool_view := Hands.new()
	var player_hud := terrain
	var ecosystem := terrain
	var lakes := terrain
	var pickups := terrain
	var ground_interaction := terrain
	var quests := terrain
	var storage := {"opened":false,"panel":Control.new()}
	var structures := {"_models":{}}
	var world_vehicle := {"driving":false}
	var world_attack = preload("res://addons/player_runtime/world_attack.gd").new()
	var player_life = preload("res://addons/player_runtime/player_life.gd").new()
	var doors = preload("res://addons/structures/door_interaction.gd").new()
	var loading_active := false
	var shutdown_requested := false
	var player_view := {"entry":{"pending":false,"active":false}}

	func _show_lake_notice(_message: String) -> void: pass

	func _ready() -> void:
		# The full world normally parents this in Combat.prepare().
		combat.add_child(combat.effects)
		player_life.game = self
		player_life.state = Vitality.new()
		doors.game = self
		add_child(doors)
		add_child(storage.panel)
		storage.panel.hide()
		doors.set_physics_process(false)
		for node in [player,combat,zombies,terrain,session_menu,tool_view]: add_child(node)

func check_session() -> void:
	var game := Fixture.new()
	root.add_child(game)
	var adapter := World.new()
	game.add_child(adapter)
	adapter.attach(game)
	adapter.timer.stop()
	adapter.initialize()
	var playback: Mixer = adapter.audio
	verify(game.combat.sound_stage==adapter and playback.enabled,"session attached")
	var owners = load("res://tests/stillwood_owners.gd").new()
	owners.check_remote(game,adapter,verify)
	adapter.reset_world()
	owners.check_bell(game,adapter,verify)
	check_pick_audio(game,adapter,playback)
	adapter.reset_world()
	var actor := Rig.new()
	game.zombies.add_child(actor)
	var count := playback.played
	actor.attack_started.emit("lunge")
	actor.damaged.emit("arm",5)
	actor.died.emit()
	verify(playback.played==count+3,"live actor edges")
	game.player_hud.menu_changed.emit(true)
	game.tool_view.equipped.emit(229)
	game.tool_view.item_use_finished.emit(3,true)
	game.tool_view.item_use_finished.emit(4,false)
	verify(playback.played==count+5,"a finished gesture alone grants no consumption")
	game.player_hud.consumed.emit(229)
	verify(playback.played==count+6,"inventory and completed gesture")
	game.combat._shot_sound(Vector3.ZERO,9)
	game.tool_view.handgun_event.emit("case_eject",{})
	verify(playback.played==count+8 and game.combat.sound_stage==adapter,"one shot and one ejection on the shared mixer")
	adapter.reset_world()
	var far := Vector3.RIGHT*768
	var stage_before := playback.played
	game.combat._blast_sound(far)
	verify(playback.played==stage_before+1 and playback._channels[Mixer.CLOSE].key=="fight/blast" and playback._channels[Mixer.CLOSE].node.max_distance==3072,"remote explosions honor whole-world barrel simulation")
	game.combat.barrel_distance = 384
	game.combat._blast_sound(far)
	verify(playback.played==stage_before+1 and playback.dropped>0,"reduced simulation radius culls a distant blast")
	game.combat.barrel_distance = 3072
	adapter.reset_world()
	count = playback.played
	game.player_hud.menu_changed.emit(true)
	for tab in ["Backpack","Map","Map","Journal","Character","Backpack"]:
		game.player_hud.navigation_changed.emit(tab)
	verify(playback.played==count+5,"opening and repeated tabs do not click twice")
	verify(playback._channels[1].key=="kit/unfold" and playback._channels[2].key=="kit/fold","paper transitions")
	adapter.reset_world()
	count = playback.played
	game.world_attack.pending={"identity":52,"item":2}
	game.world_attack.impact_resolved.emit(51,false)
	game.world_attack.impact_resolved.emit(52,true)
	game.world_attack.contact_effect.emit({"kind":"tree","repairing":false})
	verify(playback.played==count,"ignored stale result and no duplicate landed contact")
	game.world_attack.impact_resolved.emit(52,false)
	game.world_attack.contact_effect.emit({"kind":"block","repairing":true})
	verify(playback.played==count+2 and playback._channels[0].key=="work/miss" and playback._channels[1].key=="work/hammer","swing and repair")
	adapter.reset_world()
	count = playback.played
	game.player_life.damage(0.0)
	game.player_life.damage(15.0)
	verify(playback.played==count+1 and playback._channels[0].key=="body/effort","positive damage only")
	game.player_life.damage(60.0)
	verify(playback.played==count+3 and playback._channels[2].key=="body/pulse","critical injury")
	adapter.reset_world()
	count = playback.played
	var swing := Swing.new()
	var door := {"state":swing,"collection":swing,"visuals":{},"definition":{"visual":{"source":"test"}}}
	game.doors.start_swing(door,0,AABB())
	verify(playback.played==count,"rejected door stays quiet")
	game.doors.start_swing(door,1,AABB())
	verify(playback.played==count+2 and playback._channels[Mixer.CLOSE].node.global_position==Vector3(2,3,4),"opening door at hinge")
	game.doors.start_swing(door,2,AABB())
	verify(playback.played==count+3,"no extra latch when closing")
	adapter.reset_world()
	count = playback.played
	game.world_vehicle.driving = true
	adapter._environment(Vector3.ZERO,false,false)
	verify(adapter._beds.has("vehicle/idle"),"vehicle ambience")
	adapter._environment(Vector3.ZERO,false,false)
	verify(playback.played==count+2 and playback._channels[0].key=="vehicle/door","only one entry")
	adapter.reset_world()
	adapter._environment(Vector3.ZERO,false,false)
	verify(playback.played==count+3,"no door on vehicle restore")
	adapter.reset_world()
	count = playback.played
	game.ecosystem.tree_toppled.emit(Vector3.ONE)
	await create_timer(.61).timeout
	verify(playback.played==count+1,"confirmed topple plays once")
	game.world_vehicle.driving = false
	adapter.reset_world()
	await check_actions(game,adapter,actor)
	adapter.reset_world()
	game.queue_free()
	await create_timer(.15).timeout

func check_actions(game: Fixture, host: World, actor: Rig) -> void:
	var m: Mixer = host.audio
	var p := Vector3.ZERO
	var seen := {}
	var mark := func(key: String) -> void:
		var found := false
		for channel in m._channels:
			if channel.handle and channel.key==key: found = true
		verify(found,key+" routed")
		if found: seen[key] = m._cues[key].choices.size()
	var count := m.played
	host._vertical(false,-2,p)
	host._vertical(true,0,p)
	host._vertical(false,-8,p)
	host.reset_world()
	host._vertical(true,0,p)
	verify(m.played==count,"small steps and stale falls are silent")
	host._vertical(false,-7,p)
	host._vertical(true,0,p)
	host._vertical(true,0,p)
	mark.call("sole/landing")
	verify(m.played==count+1,"landing once")
	game.lakes.probe_depth = .4
	host._vertical(false,-6,p)
	host._vertical(true,0,p)
	verify(m._channels[1].key=="sole/wade","water landing")
	game.lakes.probe_depth = 0.0
	host.reset_world()
	for i in 16: game.player_hud.state.slots.append({"count":1})
	for i in 3: host._contact("dirt",p,"walk",false)
	verify(not host._loaded and host._steps==0,"remote steps never borrow local pack")
	for i in 3: host._contact("wood",p,"run",true)
	mark.call("carry/straps")
	game.player_hud.state.slots[15].count = 0
	game.player_hud.state.revision += 1
	for i in 3: host._contact("wood",p,"run",true)
	verify(not host._loaded,"unloading updates on inventory revision")
	for i in 3: host._environment(p,false,false)
	verify(host._running==0,"brief jog resets")
	host.reset_world()
	for i in 14:
		host._contact("grass",p,"run",true)
		m.clear()
	count = m.played
	for i in 6: host._environment(p,false,false)
	mark.call("body/winded")
	verify(m.played==count+1,"one recovery after a sustained run")
	host.reset_world()
	game.world_attack.pending={"identity":9,"item":5}
	host.tool_contact({"kind":"terrain"},p,true)
	mark.call("work/scoop")
	game.world_attack.contact_effect.emit({"kind":"block","material":"stone","repairing":true})
	mark.call("work/drag")
	count = m.played
	game.world_attack.contact_effect.emit({"kind":"block","material":"stone","destroyed":false})
	verify(m.played==count,"no premature rubble")
	game.world_attack.contact_effect.emit({"kind":"block","material":"stone","position":p,"destroyed":true})
	mark.call("work/rubble")
	game.player_hud.crafted.emit(2)
	mark.call("work/hone")
	game.player_hud.crafted.emit(303)
	mark.call("care/dressing")
	host.reset_world()
	var other := RefCounted.new()
	var bag := game.player_hud.inventory
	count = m.played
	game.pickups.item_collected.emit(other)
	game.ground_interaction.gathered.emit(other,7)
	game.lakes.transferred_water.emit(other)
	verify(m.played==count,"another actor never triggers first-person inventory layers")
	game.pickups.item_collected.emit(bag)
	mark.call("cache/take")
	game.ground_interaction.gathered.emit(bag,7)
	mark.call("work/snap")
	game.ground_interaction.gathered.emit(bag,0)
	mark.call("work/stone")
	game.lakes.transferred_water.emit(bag)
	mark.call("care/flask")
	var torch := Torch.new()
	game.tool_view.add_child(torch)
	game.tool_view.human.torch_effects = torch
	torch.burning = true
	game.tool_view.equipped.emit(6)
	game.tool_view.equipped.emit(6)
	mark.call("camp/strike")
	verify(m._channels[5].key=="carry/sleeve","same burning torch does not ignite twice")
	host.reset_world()
	game.storage.opened = true
	game.storage.panel.show()
	mark.call("shelter/drawer")
	count = m.played
	game.storage.panel.hide()
	game.storage.panel.show()
	verify(m.played==count,"visibility alone cannot reopen a chest")
	game.storage.opened = false
	game.storage.panel.hide()
	verify(m.played==count+1,"closed chest")
	game.quests.gate = true
	game.doors.swing_started.emit(Vector3.ONE,true)
	mark.call("shelter/chain")
	mark.call("shelter/gate")
	verify(m._channels[Mixer.CLOSE+2].handle==0,"no ordinary wooden door under the mine gate")
	actor.movement_mode_changed.emit("crawling")
	mark.call("infected/drag")
	count = m.played
	actor.attack_contact.emit("left",5.,p)
	verify(m.played==count,"no breach against a player")
	actor.target = World.DoorTarget.new()
	game.zombies.add_child(actor.target)
	actor.attack_contact.emit("left",5.,p)
	mark.call("infected/breach")
	host.reset_world()
	host._set_condition(true,"Night")
	host._set_condition(true,"Rain")
	for i in 9: host._environment(p,true,false)
	mark.call("air/night")
	mark.call("air/rain")
	verify(host._beds.size()==2,"night replaces day")
	game.lakes.probe_depth = .42
	for i in 10: host._environment(p,true,false)
	mark.call("air/shore")
	verify(not host._beds.has("air/night"),"water fades the previous outdoor bed")
	game.world_vehicle.driving = true
	for i in 10: host._environment(p,true,false)
	verify(host._beds.size()==3,"weather, car and terrain within limit")
	for i in 21: host._environment(p,true,true)
	verify(host._beds.has("air/interior") and host._beds.has("vehicle/idle") and host._beds.size()==2,"rain and shore fade under a roof")
	game.lakes.probe_depth = NAN
	game.world_vehicle.driving = false
	host._set_condition(false,"Night")
	host._set_condition(false,"Rain")
	host.reset_world()
	host._environment(p,false,false)
	verify(host._beds.is_empty(),"no weather after disabling or unresolved shore")
	actor.alive = false
	actor.died.emit()
	game.player_hud.consumed.emit(229)
	host.reset_world()
	count = m.played
	actor.died.emit()
	game.player_hud.consumed.emit(229)
	verify(m.played==count+2,"no early impact or swallow")
	await create_timer(.9).timeout
	mark.call("body/fall")
	mark.call("care/swallow")
	verify(m.played==count+4,"reset cancels both stale tails")
	var variants := 0
	for n: int in seen.values(): variants += n
	verify(seen.size()==23 and variants==52,"all remaining actions and variants covered")
	print("ADDED actions=",seen.size()," variants=",variants)

func _initialize() -> void:
	run.call_deferred()

func check_redwood_mix(voices:Array)->void:
	# Measure the published decoder at the same rate as the listening comparison.
	for voice:AudioStreamWAV in voices:
		var playback:=voice.instantiate_playback()
		playback.start()
		var frames:=playback.mix_audio(AudioServer.get_mix_rate()/48000.,14400)
		playback.stop()
		if frames.size()!=14400:
			verify(false,"complete first 300 ms of KORVEN")
			continue
		var attack:=0.
		var tail:=0.
		var late:=0.
		var peak:=0.
		for i in frames.size():
			var sample:=frames[i].x
			peak=maxf(peak,absf(sample))
			if i<2400:attack+=sample*sample
			elif i>=9600:late+=sample*sample
			elif i>=4800:tail+=sample*sample
		attack=sqrt(attack/2400.)
		tail=sqrt(tail/4800.)
		# The diffuse return changes the 200-300 ms window of each recording.
		var target:float={32000:.04950,31360:.04656,32704:.05192}.get(voice.mix_rate,0.)
		verify(target>0. and absf(sqrt(late/4800.)-target)<.001,"Forest Air decay at preview level")
		verify(peak>.66 and peak<.72 and attack>.38 and attack<.46 and tail>.05 and tail<.075,"Redwood impact and Quarry mix at preview level")

func check_korven(host:World,m:Mixer)->void:
	var before:=failures
	var key:="gun/korven"
	if not m._cues.has(key):
		verify(false,"KORVEN gameplay bank loaded")
		return
	var asset:=load(AssetLibrary.role("audio.korven","gameplay"))
	var voices:Array=asset.get_meta("voices")
	verify(asset.get_meta("source_hash")==AssetLibrary.entries()["audio.korven"].source_hash and voices.size()==3,"approved Forest Air master")
	verify(not AssetLibrary.entries().has("audio.korven.local"),"single published KORVEN bank")
	# Reopening the resource can return a fresh metadata array. Compare the
	# actual streams held by both live routes with each approved recording.
	var local_bank:Array=m._cues[key].choices
	var spatial_bank:Array=m._cues["gun/korven-spatial"].choices
	verify(is_same(local_bank,spatial_bank) and local_bank.size()==voices.size(),"one live KORVEN bank")
	for i in voices.size():
		verify(is_same(local_bank[i],voices[i]) and is_same(spatial_bank[i],voices[i]),"both routes share the same recording")
	check_redwood_mix(voices)
	var prior:=not AssetLibrary.preferences.disabled.has("clyoan")
	AssetLibrary.preferences.enable("clyoan",true)
	var weapons:=AudioServer.get_bus_index("TerraForestWeapons")
	var effects:=AudioServer.get_bus_index("TerraForestEffects")
	var saved_weapons:=AudioServer.get_bus_volume_db(weapons)
	var saved_effects:=AudioServer.get_bus_volume_db(effects)
	m.set_volume("Weapons",.37)
	m.set_volume("Effects",.8)
	var previous:AudioStream
	var rates:={}
	m.clear()
	for i in 30:
		var count:=m.played
		host.gunshot(Vector3.ZERO,8,true)
		var slot:=m._channels[0]
		var voice:=slot.node.stream as AudioStreamWAV
		verify(m.played==count+1 and slot.key==key and not slot.pending,"one immediate local rifle report")
		verify(voice and voice!=previous and voice.format==AudioStreamWAV.FORMAT_QOA and not voice.stereo and voice.loop_mode==0,"distinct bounded KORVEN voices")
		verify(voice in voices,"local KORVEN uses only Redwood and Quarry")
		verify(slot.node.bus==&"TerraForestWeapons" and is_equal_approx(slot.node.volume_db,10.5) and slot.node.pitch_scale==1.,"rifle obeys the weapon bus")
		rates[voice.mix_rate]=true
		previous=voice
		m.stop(slot.handle)
	verify(rates.size()==3 and rates.has_all([32000,31360,32704]),"all three prepared variations")
	var local_last:int=m._cues[key].last
	var remote:=m._channels[Mixer.CLOSE]
	previous=null
	rates.clear()
	for i in 30:
		var count:=m.played
		host.gunshot(Vector3.ONE,8,false)
		verify(m.played==count+1 and m._cues[key].last==local_last,"one spatial report without disturbing the shooter's sequence")
		var spatial_voice:=remote.node.stream as AudioStreamWAV
		verify(spatial_voice in voices and spatial_voice!=previous and spatial_voice.format==AudioStreamWAV.FORMAT_QOA and not spatial_voice.stereo and spatial_voice.loop_mode==0,"distinct bounded spatial Forest Air voices")
		previous=spatial_voice
		rates[spatial_voice.mix_rate]=true
		if i<29:m.stop(remote.handle)
	verify(rates.size()==3 and rates.has_all([32000,31360,32704]),"all three prepared spatial variations")
	verify(remote.key=="gun/korven-spatial" and remote.node.volume_db==-2. and remote.node.bus==&"TerraForestWeapons","close remote KORVEN is spatial at its original gain")
	verify(remote.node.stream in voices and remote.node is AudioStreamPlayer3D and remote.node.global_position==Vector3.ONE,"nearby KORVEN uses Forest Air at the firing position")
	host.gunshot(Vector3(81,0,0),8,false)
	verify(m._channels[Mixer.CLOSE+1].key=="gun/valley","distant report stays spatial")
	AssetLibrary.preferences.enable("clyoan",false)
	host.gunshot(Vector3.ZERO,8,true)
	verify(m._channels[0].key=="gun/automatic" and m._channels[0].node.volume_db==-2.,"Ranger sound on opt-out")
	AssetLibrary.preferences.enable("clyoan",true)
	host.gunshot(Vector3.ZERO,8,true)
	verify(m._channels[1].key==key and m._channels[1].node.stream in voices,"live KORVEN return")
	host.gunshot(Vector3.ZERO,9,true)
	host.gunshot(Vector3.ZERO,7,true)
	verify(m._channels[2].key=="gun/sidearm" and m._channels[3].key=="gun/rifle","pistol and carbine unchanged")
	for index in [0,2,3]:
		var neighbor:=m._channels[index]
		verify(neighbor.node.stream in m._cues[neighbor.key].choices and neighbor.node.stream not in voices and neighbor.node.bus==&"TerraForestWeapons","fallback, pistol and carbine bank ownership")
	var local:=m._channels[1]
	var reference:float=local.node.volume_db+AudioServer.get_bus_volume_db(weapons)+AudioServer.get_bus_volume_db(effects)
	verify(reference>-.08 and reference<-.07,"Redwood and Quarry at the reference slider positions")
	m.set_volume("Weapons",1.)
	m.set_volume("Effects",1.)
	var full:float=local.node.volume_db
	verify(full>reference and full<.5,"louder sliders leave room for overlapping shots")
	host.gunshot(Vector3.ZERO,8,true)
	verify(is_equal_approx(m._channels[4].node.volume_db,full),"new rounds match active tails")
	verify(remote.node.volume_db==-2. and m._channels[0].node.volume_db==-2. and m._channels[2].node.volume_db==0. and m._channels[3].node.volume_db==0.,"only the local KORVEN has a new trim")
	m.set_volume("Weapons",.185)
	m.set_volume("Effects",.8)
	var reduced:float=local.node.volume_db+AudioServer.get_bus_volume_db(weapons)+AudioServer.get_bus_volume_db(effects)
	verify(is_equal_approx(reduced-reference,linear_to_db(.5)),"half Weapons halves the local report")
	m.set_volume("Effects",0.)
	verify(AudioServer.is_bus_mute(effects),"muted Effects still silences the report")
	m.set_volume("Weapons",0.)
	verify(AudioServer.is_bus_mute(weapons),"muted Weapons still silences the report")
	m.set_volume("Weapons",db_to_linear(saved_weapons))
	m.set_volume("Effects",db_to_linear(saved_effects))
	m.set_enabled(false)
	var muted:=m.played
	host.gunshot(Vector3.ZERO,8,true)
	verify(m.played==muted,"no report while muted")
	m.set_enabled(true)
	AssetLibrary.preferences.enable("clyoan",prior)
	if failures==before:
		print("PASS KORVEN variations, live fallback and spatial ownership")
		print("PASS shared Forest Air recordings with independent local and spatial histories")
		print("PASS calibrated local KORVEN gain, live sliders and unchanged neighboring cues")

func rifle_cost(host:World,m:Mixer)->void:
	# Dispatch and decode full shots without relying on the audio thread's clock.
	var probe=ClassDB.instantiate("NativeResourceUsage")
	var before:=OS.get_static_memory_usage()
	var objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var frames:=0
	var last:=0
	var repeats:=0
	var cycles:=0
	var cpu:=0
	var start:PackedInt64Array=probe.thread_work()
	for i in 300:
		host.gunshot(Vector3.ZERO,8,true)
		var slot:=m._channels[0]
		var stream:AudioStream=slot.node.stream
		if not stream:break
		if last==stream.get_instance_id():repeats+=1
		last=stream.get_instance_id()
		var playback:=stream.instantiate_playback()
		playback.start()
		var data:=playback.mix_audio(1.,ceili(AudioServer.get_mix_rate()*stream.get_length()))
		frames+=data.size()
		playback.stop()
		m.stop(slot.handle)
		if i%30==29:
			var done:PackedInt64Array=probe.thread_work()
			cycles+=done[0]-start[0]
			cpu+=done[1]-start[1]
			# Let the audio server release stopped voices between magazines.
			await create_timer(.18).timeout
			start=probe.thread_work()
	await create_timer(.6).timeout
	print("RIFLE_COST us=",cpu," cycles=",cycles," shots=",m.played," dropped=",m.dropped,
		" repeats=",repeats," frames=",frames," peak=",OS.get_static_memory_peak_usage(),
		" growth=",OS.get_static_memory_usage()-before," objects=",int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects)
	verify(m.played==300 and m.dropped==0 and frames>0,"all rounds started and decoded")

func check_selection() -> void:
	var prefs := "terraforest/audio"
	var saved := {}
	for key in [Options.KEY,Options.OFFSCREEN,prefs]:
		saved[key] = ProjectSettings.get_setting(key,null)
	ProjectSettings.set_setting(prefs,true)
	Options.set_arguments(PackedStringArray(),true)
	verify(Options.audio_path()=="res://addons/stillwood/world.gd","default game uses Stillwood without a switch")
	ProjectSettings.set_setting(prefs,false)
	verify(Options.audio_path().is_empty(),"disabled project audio")
	ProjectSettings.set_setting(prefs,true)
	Options.set_arguments(PackedStringArray(["--no-audio"]),true)
	verify(Options.audio_path().is_empty(),"explicit silence takes priority")
	for key in saved:
		ProjectSettings.set_setting(key,saved[key])

func check_pick_audio(game:Fixture,adapter:World,m:Mixer) -> void:
	var before := failures
	# Check the actual published index against the paths used by prepare().
	# The lab generators stay offline during normal gameplay.
	verify(AssetLibrary.role(PICK_ASSET,"lab")=="res://addons/addon_character_calibration/anatomy/pick_stone.gd","catalog granite generator")
	verify(AssetLibrary.role(PICK_ASSET,"swing")=="res://addons/addon_character_calibration/anatomy/hatchet_stroke.gd","catalog rush generator")
	verify(AssetLibrary.role(PICK_ASSET,"cues")==INDEX,"catalog points to the live cue sheet")
	verify(AssetLibrary.role(PICK_ASSET,"gameplay")==Mixer.ROOT+"library.res","catalog points to the live Stillwood bank")
	if failures==before:print("PASS published Survivor pick sources and gameplay bank")
	adapter.reset_world()
	var start := m.played
	game.world_attack.pending={"identity":71,"item":1}
	for serial in [70,71,71]:game.tool_view.pick_rush.emit(serial)
	game.world_attack.impact_resolved.emit(71,false)
	verify(m.played==start+1 and m._channels[0].key=="work/pick-air","one downswing on miss, no stone or duplicate air")
	adapter.reset_world()
	game.world_attack.pending={"identity":72,"item":1}
	game.tool_view.pick_rush.emit(72)
	var point:=Vector3(1,0,-1)
	var rock:={"kind":"cover","material":"stone","position":point}
	adapter.tool_contact(rock,point,true)
	game.world_attack.impact_resolved.emit(72,true)
	game.world_attack.contact_effect.emit(rock)
	adapter.tool_contact(rock,point,false)
	var local:=m._channels[1]
	var remote:=m._channels[Mixer.CLOSE]
	verify(m.played==start+4 and local.key=="work/pick" and remote.key==local.key and remote.node.global_position==point,"one stone impact per local and spatial request")
	verify(remote.node.stream==local.node.stream,"all listeners use the same granite")
	for key:String in PICK_PCM:
		var cue:Dictionary=m._cues[key]
		verify(cue.choices.size()==1 and cue.bus==&"TerraForestEffects",key+" has only one choice on Effects")
		var stream:AudioStreamWAV=cue.choices[0]
		var digest:=HashingContext.new()
		digest.start(HashingContext.HASH_SHA256)
		digest.update(stream.data)
		verify(stream.format==AudioStreamWAV.FORMAT_16_BITS and stream.mix_rate==24000 and not stream.stereo and digest.finish().hex_encode()==PICK_PCM[key],key+" approved lossless playback data")
	m.set_enabled(false)
	game.world_attack.pending={"identity":73,"item":1}
	game.tool_view.pick_rush.emit(73)
	adapter.tool_contact(rock,point,true)
	verify(m.played==start+4,"muted pick stays silent")
	m.set_enabled(true)
	game.world_attack.pending={}
	if failures==before:print("PASS approved granite and pick swing on local and spatial channels")

func check_footsteps(m: Mixer) -> void:
	var surfaces := {"grass":"needles","leaves":"needles","soil":"track","unknown":"track",
		"wood":"boards","stone":"stone","rock":"stone","metal":"grate",
		"water":"wade","snow":"snow","mud":"mire"}
	for surface: String in surfaces:
		var walk: String = "sole/"+surfaces[surface]
		var run_key := walk+"-run"
		for key in [walk,run_key]:
			var running: bool = key==run_key
			verify(m._cues[key].choices.size()>=2,key+" has alternate contacts")
			for clip: AudioStream in m._cues[key].choices:
				verify(clip.get_length()<=(.26 if running else .32),key+" single short contact")
				if running: verify(clip not in m._cues[walk].choices,key+" distinct performance")
			for local in [true,false]:
				var handle := m.step(surface,Vector3.RIGHT,running,local)
				var slot := m._lookup(handle)
				verify(slot!=null and slot.key==key and slot.pending==local and slot.node.pitch_scale==1.0,
					surface+" routes to "+key+" at recorded speed")
				m.stop(handle)

func run() -> void:
	check_selection()
	for script in ["world_runtime/world_session","player_runtime/world_attack","player_runtime/combat_world","world_ecosystem/world_ecosystem","characters/runtime/remote_avatar","player_runtime/player_hud","world_runtime/material_pickups","world_ecosystem/ground_interaction","volumetric_water/lake_world"]:
		var resource: GDScript = load("res://addons/"+script+".gd")
		verify(resource!=null and resource.can_instantiate(),script)
	var host := World.new()
	root.add_child(host)
	var m := Mixer.new()
	host.add_child(m)
	host.audio = m
	if not m.prepare():
		print("FAIL bank preparation")
		quit(1)
		return
	m.random.seed = 993
	if "--korven-cost" in OS.get_cmdline_user_args():
		await rifle_cost(host,m)
		host.queue_free()
		await create_timer(.2).timeout
		quit(1 if failures else 0)
		return
	var sheet = JSON.parse_string(FileAccess.get_file_as_string(INDEX))
	var count := 0
	for k: String in sheet.cues:
		var cue = m._cues[k]
		for s: AudioStream in cue.choices:
			verify(s.get_length()>.04 and s.get_length()<=12.0,k+" duration")
			verify((s is AudioStreamOggVorbis and s.loop) if cue.loop else (s is AudioStreamWAV and s.loop_mode==0),k+" loop")
			count += 1
		var previous: AudioStream
		var selected := {}
		for i in 96:
			if i>=4 and selected.size()==cue.choices.size(): break
			var h := m.near(k)
			var slot = m._lookup(h)
			verify(h>0 and slot!=null,k+" start")
			if slot:
				verify(slot.node is AudioStreamPlayer,k+" close")
				verify(cue.choices.size()==1 or previous!=slot.node.stream,k+" repeats")
				previous = slot.node.stream
				selected[previous] = true
				if slot.pending:
					await process_frame
					verify(not slot.pending and slot.node.playing,k+" started by next frame")
				verify(m.stop(h),k+" stop")
		verify(selected.size()==cue.choices.size(),k+" every stream is selectable")
	verify(count==sheet.sha256.size() and count>=100,"all performances")
	check_footsteps(m)
	verify(m.at("air/rain",Vector3.ZERO)==0,"no spatial environmental bed")
	verify(m.at("infected/rest",Vector3(100,0,0))==0,"distant voice culled")
	verify(m.at("infected/rest",Vector3.INF)==0 and m.near("unknown")==0,"invalid request")
	var near_id := m.step("wood",Vector3.ZERO,false,true,true)
	verify(m._lookup(near_id).key=="sole/boards","loaded step")
	verify(m._channels[1].key=="carry/straps","independent kit")
	var cancelled := m.near("air/conifers")
	verify(m._lookup(near_id).pending and m._lookup(cancelled).pending,"queued close step and ambience")
	m.clear()
	var current := m.near("air/rain")
	verify(current%Mixer.CAP==cancelled%Mixer.CAP and not m.stop(cancelled),"reused bed rejects stale handle")
	await process_frame
	verify(not m._channels[0].node.playing and m._lookup(near_id)==null,"reset cancels queued footstep")
	verify(m._lookup(current).node.playing and m._lookup(current).key=="air/rain","replacement started once")
	m.clear()
	var point := Vector3(2,0,-1)
	var distant := m.step("snow",point,false,false)
	verify(m._lookup(distant).node is AudioStreamPlayer3D and m._lookup(distant).node.global_position==point,"remote step")
	m.stop(distant)
	var h := m.at("camp/fire",point)
	verify(not m.stop(distant) and m.update_loop(h,point,-3),"stale handle")
	await process_frame
	await physics_frame
	verify(m._lookup(h).node.playing and not m._lookup(h).pending,"spatial fire starts after queued update")
	verify(not m.update_loop(h,point*30) and not m.stop(h),"out of range loop stopped")
	m.clear()
	for i in Mixer.MAX_LOOPS: verify(m.at("camp/fire",point)>0,"fire admitted")
	verify(m.at("camp/fire",point)==0,"loop cap")
	m.clear()
	for i in Mixer.CLOSE: verify(m.near("carry/brush")>0,"near admission")
	verify(m.near("carry/brush")==0,"equal priorities bounded")
	verify(m.near("work/chop")>0,"priority admission")
	m.set_enabled(false)
	verify(m.near("work/chop")==0 and m.at("infected/rest",point)==0,"mute")
	m.set_enabled(true)
	host._environment(point,true,false)
	verify(host._beds.has("air/conifers"),"forest entered")
	for i in 10: host._environment(point,true,true)
	verify(host._beds.keys()==["air/interior"],"interior replaces forest")
	m.clear()
	var before := m.played
	host.tool_contact({"kind":"tree"},point,true)
	verify(m.played==before+1 and m._channels[0].key=="work/chop" and m._channels[0].node is AudioStreamPlayer,"first person tree hit")
	host.tool_contact({"kind":"block","material":"wood"},point,false)
	verify(m._channels[Mixer.CLOSE].key=="work/hammer","wooden buildings distinct from trees")
	host.infected_idle(point)
	verify(host._idle_key=="infected/breath","breath comes from a close actor")
	host.stop_infected_idle()
	verify(m._channels[Mixer.CLOSE+1].handle==0,"interrupt idle variant")
	host.gunshot(point,9,true)
	host._handgun("magazine_seated",{})
	host.impact(point,"metal")
	host.gunshot(Vector3(81,0,0),7,false)
	host.explosion(point)
	verify(m.played==before+8,"actor and weapon routing")
	check_korven(host,m)
	m.clear()
	before = m.played
	host._tree_toppled(point)
	host._generation += 1
	host._tree_toppled(point)
	verify(m.played==before,"no early fall")
	await create_timer(.61).timeout
	verify(m.played==before+1 and m._channels[Mixer.CLOSE].key=="work/fall","reset cancelled only stale fall")
	m.clear()
	host.queue_free()
	await create_timer(.20).timeout
	await check_session()
	load("res://tests/stillwood_owners.gd").new().run(root,verify)
	print("STILLWOOD failures=",failures," checks=",checks," clips=",count)
	quit(0 if failures==0 else 1)
