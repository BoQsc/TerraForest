# SPDX-License-Identifier: 0BSD
extends SceneTree
## Offline asset build. Run with the protected Godot process after build_stillwood.py.
const BANK := "res://addons/stillwood/"
const BUNDLE := BANK + "library.res"

# Use the yard's own deterministic synthesis. Match the replay's .82 pitch
# offline so the pooled players can always run at their normal speed.
static func pick_audio() -> Dictionary:
	var yard := preload("res://addons/addon_character_calibration/anatomy/pick_stone.gd")
	var air:AudioStreamWAV = yard.Stroke.sound(0)
	var input := air.data
	var pitched := PackedByteArray()
	pitched.resize(2*ceili((input.size()/2.-1.)/yard.RUSH_PITCH))
	var cursor := 0.
	var pos := 0
	while (int(cursor)+1)*2<input.size():
		var offset := int(cursor)*2
		var sample := lerpf(input.decode_s16(offset),input.decode_s16(offset+2),cursor-floorf(cursor))
		pitched.encode_s16(pos,roundi(sample))
		cursor += yard.RUSH_PITCH
		pos += 2
	air.data = pitched
	return {"work/pick":yard._granite(false),"work/pick-air":air}

# A separate role leaves the Stillwood bank and the Ranger fallback intact.
# Start with the approved edit. Vary only the close report and the decay,
# without changing a shared player's pitch or allocating voices on a shot.
static func bake_korven(local:bool)->int:
	var name:="redwood_quarry" if local else "timber_heavy"
	var path:="res://authoring/ranged_weapons/audio/"+name+".wav"
	var input:=FileAccess.get_file_as_bytes(path)
	var source:=AudioStreamWAV.load_from_buffer(input)
	if not source or source.stereo or source.format!=AudioStreamWAV.FORMAT_16_BITS or source.mix_rate!=32000 or source.data.size()!=44800:
		return ERR_INVALID_DATA
	var voices:Array[AudioStream]=[]
	for rate:int in [32000,31360,32704]:
		var data:=input.duplicate()
		if rate!=32000:
			# The master is canonical mono PCM. Leave the attack at sample zero.
			if data.size()!=source.data.size()+44 or data.slice(44)!=source.data:return ERR_INVALID_DATA
			var frames:=19200
			data.resize(44+frames*2)
			data.encode_u32(4,data.size()-8)
			data.encode_u32(40,frames*2)
			var direction:=1. if rate<32000 else -1.
			for i in frames:
				var pos:=44+2*i
				var t:=float(i)/32000.
				var gain:=1.+direction*(smoothstep(.007,.028,t)*.065-smoothstep(.058,.093,t)*.15)
				gain*=1.-smoothstep(.50,.60,t)
				data.encode_s16(pos,roundi(data.decode_s16(pos)*gain))
		var stream:=AudioStreamWAV.load_from_buffer(data,{"compress/mode":2})
		if not stream or stream.format!=AudioStreamWAV.FORMAT_QOA:return ERR_INVALID_DATA
		stream.mix_rate=rate
		voices.append(stream)
	var result:=Resource.new()
	result.set_meta("voices",voices)
	result.set_meta("source_hash",FileAccess.get_sha256(path))
	return ResourceSaver.save(result,"res://addons/addon_clyoan_weapons/"+name+".res")

func _initialize() -> void:
	var local:="--bake-korven-local" in OS.get_cmdline_user_args()
	if local or "--bake-korven" in OS.get_cmdline_user_args():
		var status:=bake_korven(local)
		print("KORVEN AUDIO status=",status)
		quit(status)
		return
	if "--render-pick" in OS.get_cmdline_user_args():
		var waves := pick_audio()
		for key:String in waves:
			var filename := "granite" if key=="work/pick" else "pick-air"
			var path := BANK+"audio/work/"+filename+".wav"
			if waves[key].save_to_wav(path)!=OK:
				push_error("Cannot render "+path)
				quit(1)
				return
			print(key," ",FileAccess.get_sha256(path))
		print("STILLWOOD PICK rendered")
		quit()
		return
	for path in ["tools/bake_stillwood.gd","tests/stillwood_cost.gd","tests/stillwood.gd",
			"tests/stillwood_owners.gd","tests/stillwood_activity.gd",
			"tests/stillwood_island.gd","tests/stillwood_session_cost.gd",
			"addons/world_runtime/sound_observer.gd",
			"addons/stillwood/mixer.gd","addons/stillwood/world.gd"]:
		if FileAccess.file_exists("res://"+path) and not FileAccess.file_exists("res://"+path+".uid"):
			var sidecar := FileAccess.open("res://"+path+".uid",FileAccess.WRITE)
			sidecar.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
			sidecar.close()
	if "--bake" not in OS.get_cmdline_user_args():
		quit()
		return
	var index = JSON.parse_string(FileAccess.get_file_as_string(BANK+"cues.module.json"))
	var bank := Resource.new()
	var groups := {}
	var count := 0
	var pick := pick_audio()
	for key: String in index.cues:
		var cue: Dictionary = index.cues[key]
		var sounds: Array[AudioStream] = []
		for file: String in cue.files:
			if FileAccess.get_sha256(BANK+file) != index.sha256[file]:
				push_error("Outdated file "+file)
				quit(1)
				return
			var data := FileAccess.get_file_as_bytes(BANK+file)
			var stream: AudioStream
			if cue.loop:
				stream = AudioStreamOggVorbis.load_from_buffer(data)
				if stream: stream.loop = true
			else:
				# Keep the approved fall and the listening study chops lossless.
				var codec := 0 if cue.source=="felling" or pick.has(key) else 2
				stream = AudioStreamWAV.load_from_buffer(data,{"compress/mode":codec})
			if stream==null or stream.get_length()<=0:
				push_error("Invalid recording "+file)
				quit(1)
				return
			sounds.append(stream)
			count += 1
		groups[key] = sounds
	for key:String in pick:
		if not groups.has(key) or groups[key].size()!=1 or groups[key][0].data!=pick[key].data:
			push_error("Re-render the approved Survivor audio for "+key)
			quit(1)
			return
	bank.set_meta("groups",groups)
	bank.set_meta("index_sha256",FileAccess.get_sha256(BANK+"cues.module.json"))
	var err := ResourceSaver.save(bank,BUNDLE)
	print("STILLWOOD BUILD ",count," recordings, status ",err)
	quit(err)
