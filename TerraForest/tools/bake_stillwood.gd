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

func _initialize() -> void:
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
