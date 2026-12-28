# SPDX-License-Identifier: 0BSD
# Capture the same monophonic samples and cue ticks without desktop playback.
extends RefCounted

var suite:SceneTree
var bus := -1
var previous := 0
var count := 0
var audio := PackedByteArray()
var cursor := 0.
var hits:Array[int] = []
var clips:Array[String] = []
var peak := 0.

func setup(owner:SceneTree,yard:Node) -> bool:
	suite = owner
	AudioServer.add_bus()
	bus = AudioServer.bus_count-1
	AudioServer.set_bus_name(bus,"VoiceCheck")
	AudioServer.set_bus_mute(bus,true)
	owner.stage.audio_listener_enable_3d = true
	var memory := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	var start := Time.get_ticks_usec()
	yard.command(KEY_F5)
	var request := Time.get_ticks_usec()-start
	while yard._voice_loading:await owner.process_frame
	var voice = yard.infected.voice
	suite.check(voice!=null,"F5 loads local actor voice")
	if not voice:
		close(yard)
		return false
	voice.bus = AudioServer.get_bus_name(bus)
	print("VOICE request_us=",request," ready_us=",Time.get_ticks_usec()-start," retained=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	for clip in voice.clips:
		suite.check(clip is AudioStreamWAV and clip.format==AudioStreamWAV.FORMAT_16_BITS and clip.mix_rate==24000 and not clip.stereo,"mono 24 kHz voice")
	return true

func observe(foe:Node,tick:int,pcm:PackedByteArray) -> void:
	var v = foe.voice
	if v.serial!=previous:
		previous = v.serial
		clips.append(v.LABEL[v.cue])
		if v.reactions!=count:
			hits.append(tick)
			count = v.reactions
		print("VOICE tick=",tick," cue=",clips.back()," gain=",snappedf(v.volume_db,.1)," pitch=",snappedf(v.pitch_scale,.001)," hp=",foe.hp)
		if not pcm.is_empty():
			audio = v.stream.data
			cursor = 0.
	if v.cue>=0 and v._wait>0.:
		var head:Vector3 = foe.actor.global_transform*foe.actor.get_bone_global_pose(foe.gait.joints.Head).origin
		suite.check(v.global_position.distance_to(head)<.001,"voice follows skull")
	if pcm.is_empty():return
	# One 60 Hz block, sampled at the active pitch and distance. Starting
	# a new performance replaces the previous tail just like the live node.
	var gain := db_to_linear(v.volume_db)
	for sample in 400:
		var k := int(cursor)*2
		var value := 0.
		if k+3<audio.size():
			value = lerpf(audio.decode_s16(k),audio.decode_s16(k+2),cursor-floorf(cursor))
			cursor += v.pitch_scale
		var pos := tick*800+sample*2
		value = (pcm.decode_s16(pos)+value*gain)*.69
		peak = maxf(peak,absf(value))
		pcm.encode_s16(pos,roundi(clampf(value,-32767.,32767.)))

func check_round(foe:Node) -> void:
	suite.check(hits==[269,400,533] and count==3,"no reaction on a miss, one per landed strike")
	suite.check("notice" in clips and ("rush" in clips or "pant" in clips),"notice and pursuit")
	suite.check("hurt" in clips and "snarl" in clips and clips.back()=="last" and clips.count("last")==1,"heavy variants, single death, no later calls")
	suite.check(foe.voice.max_polyphony==1 and peak<32767.,"single voice and unclipped mix")
	print("VOICE order=",clips," hits=",hits," peak=",peak)

func check_states(yard:Node) -> void:
	var foe = yard.infected
	var v = foe.voice
	yard.command(KEY_T)
	await suite.practice(yard,1)
	suite.check(v.reactions==0 and v.cue==v.NOTICE,"new round clears death and notices player")
	foe.restart()
	yard.player.reset_at(Vector3(-2.6,.004,3.8),PI)
	yard.character.reset_pose()
	await suite.practice(yard,28)
	suite.check(v.cue==v.RATTLE,"idle breath beyond notice distance")
	yard.pause_lab(true)
	suite.check(v.stream_paused,"pause stops the voice")
	yard.pause_lab(false)
	yard.command(KEY_T)
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.player.reset_at(Vector3(-2.6,.004,12.71),PI)
	yard.character.reset_pose()
	foe.rotation.y = 0.
	foe.recovery = 5.
	await suite.practice(yard,36)
	yard.request_straight()
	await suite.practice(yard,22)
	suite.check(v.reactions==1 and v.cue==v.GRUNT,"punch cuts off notice")
	await suite.practice(yard,34)
	yard.request_straight()
	await suite.practice(yard,22)
	suite.check(v.reactions==2 and v.cue==v.GASP,"second punch changes vocal")
	await suite.practice(yard,36)
	yard.request_shove()
	await suite.practice(yard,23)
	suite.check(v.reactions==2 and v.cue==v.PANT,"shove drives air out without pain")
	yard.command(KEY_T)
	await suite.practice(yard,1)
	yard.player.reset_at(Vector3(-2.6,.004,12.71),PI)
	yard.character.reset_pose()
	foe.rotation.y = 0.
	foe.recovery = 1.5
	await suite.practice(yard,102)
	suite.check(v.cue==v.LUNGE,"attack windup")
	yard.command(KEY_BRACKETLEFT)
	suite.check(v.reactions==1 and v.cue==v.GRUNT,"limb hit interrupts attack")
	yard.command(KEY_BRACKETRIGHT)
	await suite.practice(yard,139)
	suite.check(foe.injury.down>=foe.injury.RISE and v.reactions==2,"leg collapse keeps voice")
	yard.command(KEY_BACKSPACE)
	await suite.practice(yard,8)
	suite.check(foe.hp==0 and v.cue==v.LAST and v.reactions==3,"last breath after collapse")
	yard.command(KEY_F5)
	suite.check(foe.voice==null and v.is_queued_for_deletion(),"F5 off releases the voice")
	yard._select_sample(2)
	print("VOICE state checks complete")

func sample_bank(v:AudioStreamPlayer3D,save:bool) -> void:
	var data := PackedByteArray()
	var gap := PackedByteArray()
	gap.resize(3600)
	for clip in v.clips:
		if not data.is_empty():data.append_array(gap)
		data.append_array(clip.data)
	suite.check(data.size()+44<=576*1024,"listening sample allowance")
	if suite.failures:return
	var script := ProjectSettings.globalize_path("res://tools/encode_humanoid_motion.py")
	var encoder := OS.execute_with_pipe("py.exe",PackedStringArray(["-3","-B",script,"--voice-sample"]))
	suite.check(not encoder.is_empty(),"voice sample encoder")
	if suite.failures:return
	var pipe:FileAccess = encoder.stdio
	pipe.store_32(data.size())
	suite.check(pipe.store_buffer(data),"voice sample encoder input")
	var size := pipe.get_32()
	suite.check(size>0 and size<=224*1024,"listening MP3 allowance")
	var result := PackedByteArray()
	while not suite.failures and result.size()<size:
		var part := pipe.get_buffer(mini(32768,size-result.size()))
		if part.is_empty():break
		result.append_array(part)
	pipe.close()
	suite.check(result.size()==size,"complete listening MP3")
	if not save or suite.failures:return
	var path:String = suite.receipt.path_join("zombie-a")
	var demo := AudioStreamWAV.new()
	demo.format = AudioStreamWAV.FORMAT_16_BITS
	demo.mix_rate = 24000
	demo.data = data
	suite.check(demo.save_to_wav(path+".wav")==OK,"write listening sample")
	var mp3 := FileAccess.open(path+".mp3",FileAccess.WRITE)
	suite.check(mp3!=null and mp3.store_buffer(result),"write listening MP3")

func close(yard:Node) -> void:
	if yard.infected and yard.infected.voice:yard.command(KEY_F5)
	suite.stage.audio_listener_enable_3d = false
	AudioServer.remove_bus(bus)
