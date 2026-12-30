# SPDX-License-Identifier: 0BSD
# Offline preparation only. A game provider would ship the packed result.
extends RefCounted

const HOME := "res://authoring/ranged_weapons/"

static func catalog() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(HOME + "weapon_hands.json"))

static func prepare(data: Dictionary, weapon: String, variant: String) -> PackedScene:
	var spec: Dictionary = data.weapons.get(weapon, {})
	if spec.is_empty() or not spec.variants.has(variant):
		return null
	var source := load(HOME + spec.variants[variant]) as PackedScene
	if not source:
		return null
	var stage := source.instantiate()
	var result: PackedScene
	if stage.get_meta("survivor_sha256", "") == data.source.sha256 and _strip_stage(stage, spec, data.hand_nodes_relative_to_assembly):
		result = PackedScene.new()
		if result.pack(stage) != OK:
			result = null
	stage.free()
	return result

static func _strip_stage(stage: Node, spec: Dictionary, hands: Dictionary) -> bool:
	var assembly := stage.get_node_or_null(spec.assembly) as Node3D
	if not assembly:
		return false
	for side in ["left", "right"]:
		var surface := assembly.get_node_or_null(hands[side]) as MeshInstance3D
		if not surface or not surface.mesh:
			return false
		if spec.skeletons_relative_to_assembly:
			var rig := assembly.get_node_or_null(spec.skeletons_relative_to_assembly[side]) as Skeleton3D
			if not rig or surface.get_node_or_null(surface.skeleton) != rig or not surface.skin:
				return false
	var guides := assembly.get_node_or_null("Guides")
	if guides:
		guides.free()
	var player: AnimationPlayer
	if spec.animation_player:
		player = stage.get_node_or_null(spec.animation_player) as AnimationPlayer
		if not player or not player.has_animation(spec.animation):
			return false
		# Preserve bone, prop and assembly keys without the lens, effects or sound.
		# The original take and its autoplay library are shared with the review scene.
		var clip := player.get_animation(spec.animation).duplicate() as Animation
		for i in range(clip.get_track_count() - 1, -1, -1):
			var path := clip.track_get_path(i)
			if path.get_name(0) != assembly.name:
				clip.remove_track(i)
			elif not stage.has_node(NodePath(path.get_concatenated_names())):
				return false
		clip.loop_mode = Animation.LOOP_NONE
		player.autoplay = ""
		for key in player.get_animation_library_list():
			player.remove_animation_library(key)
		var library := AnimationLibrary.new()
		if library.add_animation(spec.animation, clip) != OK or player.add_animation_library("", library) != OK:
			return false
	for node in stage.get_children():
		if node != assembly and node != player:
			node.free()
	return true
