# SPDX-License-Identifier: 0BSD
# In-memory authoring check. No player, project import, export or world.
extends SceneTree

const Builder = preload("weapon_hand_assembly.gd")

func _initialize() -> void:
	call_deferred("_verify")

func _verify() -> void:
	var data := Builder.catalog()
	var source_path: String = Builder.HOME + data.source.file
	var valid: bool = FileAccess.get_sha256(source_path.simplify_path()) == data.source.sha256
	valid = valid and not Builder.prepare(data, "empty", "standard")
	valid = valid and not Builder.prepare(data, "voran", "missing")
	for id in data.weapons:
		var spec: Dictionary = data.weapons[id]
		for variant in spec.variants:
			var source := load(Builder.HOME + spec.variants[variant]) as PackedScene
			var packed := Builder.prepare(data, id, variant)
			if not packed:
				quit(1)
				return
			var control := source.instantiate()
			var grip := packed.instantiate()
			root.add_child(grip)
			var ok := _check(control, grip, data, spec)
			print("Weapon hands ", id, "/", variant, " passed=", ok)
			valid = valid and ok
			grip.free()
			control.free()
	quit(0 if valid else 1)

func _check(control: Node, grip: Node, data: Dictionary, spec: Dictionary) -> bool:
	var assembly := grip.get_node(spec.assembly) as Node3D
	if assembly.has_node("Guides") or grip.get_child_count() != (2 if spec.animation else 1):
		return false
	for child in grip.find_children("*", "", true, false):
		if child is Camera3D or child is Light3D or child is AudioStreamPlayer or child.get_script():
			return false
	for side in ["left", "right"]:
		var path: String = data.hand_nodes_relative_to_assembly[side]
		var skin := assembly.get_node(path) as MeshInstance3D
		var original := control.get_node(spec.assembly + "/" + path) as MeshInstance3D
		if skin.mesh != original.mesh or skin.get_parent().transform != original.get_parent().transform:
			return false
		if spec.animation:
			var rig := assembly.get_node(spec.skeletons_relative_to_assembly[side]) as Skeleton3D
			if skin.get_node(skin.skeleton) != rig or rig.get_bone_count() != 18 or skin.skin.get_bind_count() != 18:
				return false
	if not spec.animation:
		return not grip.has_node("AnimationPlayer") and assembly.has_node("Pistol")
	var player := grip.get_node(spec.animation_player) as AnimationPlayer
	var original_player := control.get_node(spec.animation_player) as AnimationPlayer
	var clip := player.get_animation(spec.animation)
	if player.is_playing() or player.autoplay != &"" or original_player.autoplay != StringName(spec.animation):
		return false
	if clip.loop_mode != Animation.LOOP_NONE or clip.get_track_count() != 10:
		print("Unexpected assembly track count ", clip.get_track_count())
		return false
	var idle := assembly.transform
	player.play(spec.animation)
	player.seek(1.95, true)
	var moved := not assembly.transform.is_equal_approx(idle)
	player.seek(clip.length, true)
	return moved and assembly.transform.is_equal_approx(idle)
