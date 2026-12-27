# SPDX-License-Identifier: 0BSD
extends SceneTree
## Offline asset build. Run with the protected Godot process after build_stillwood.py.
const BANK := "res://addons/stillwood/"
const BUNDLE := BANK + "library.res"

func _initialize() -> void:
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
				var codec := 0 if cue.source=="felling" else 2
				stream = AudioStreamWAV.load_from_buffer(data,{"compress/mode":codec})
			if stream==null or stream.get_length()<=0:
				push_error("Invalid recording "+file)
				quit(1)
				return
			sounds.append(stream)
			count += 1
		groups[key] = sounds
	bank.set_meta("groups",groups)
	bank.set_meta("index_sha256",FileAccess.get_sha256(BANK+"cues.module.json"))
	var err := ResourceSaver.save(bank,BUNDLE)
	print("STILLWOOD BUILD ",count," recordings, status ",err)
	quit(err)
