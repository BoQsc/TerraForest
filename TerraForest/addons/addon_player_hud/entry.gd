# SPDX-License-Identifier: 0BSD
extends RefCounted

func prepare(context: RefCounted) -> bool:
	# Leave prompts, rewards and destination details available from other packs.
	for slot: String in ["minimap", "survival", "ammunition", "toolbelt"]:
		if not context.provide("player.hud", context.package_id + "." + slot,
				{"slot":slot, "factory":self, "priority":100}):
			return false
	for slot: String in ["world_info", "compass", "action_hint", "controls", "build_stamp"]:
		if not context.provide("player.hud", context.package_id + "." + slot,
				{"slot":slot, "mode":"hide", "priority":100}):
			return false
	# Keep the original cursor even if the classic package is turned off.
	return context.provide("player.hud", context.package_id + ".crosshair",
			{"slot":"crosshair", "mode":"shared", "priority":-110})

func activate() -> bool: return true
func quiesce() -> bool: return true
func deactivate() -> void: pass

func create_hud_part(slot: String, _hud: CanvasLayer) -> Control:
	match slot:
		"minimap": return preload("minimap.gd").new()
		"survival": return preload("vitals.gd").new()
		"ammunition": return preload("ammunition.gd").new()
		"toolbelt": return preload("toolbelt.gd").new()
	return null
