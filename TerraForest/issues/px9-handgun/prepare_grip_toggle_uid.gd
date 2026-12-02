# SPDX-License-Identifier: 0BSD
extends SceneTree
## Targeted source identity maintenance; no editor-wide imports or captures.
func _initialize() -> void:
	var path := "res://addons/characters/runtime/px9_grip_preview.gd"
	if FileAccess.file_exists(path+".uid"):
		print("GRIP_UID existing identity retained")
		quit(0)
		return
	# GDScript's saver does not implement set_uid. Ask Godot's UID service for
	# the identity and write its standard sidecar, without importing other work.
	var identity := ResourceUID.create_id()
	var sidecar := FileAccess.open(path+".uid",FileAccess.WRITE)
	if sidecar == null or identity == ResourceUID.INVALID_ID:
		push_error("Grip preview identity generation failed")
		quit(1)
		return
	sidecar.store_line(ResourceUID.id_to_text(identity))
	sidecar.close()
	ResourceUID.add_id(identity,path)
	print("GRIP_UID ",ResourceUID.id_to_text(identity))
	quit(0)
