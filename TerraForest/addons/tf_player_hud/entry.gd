# SPDX-License-Identifier: 0BSD
extends RefCounted
## The original player HUD. Inventory drag targets and world-owned overlays
## keep their existing controllers, while this package selects their display.
const SLOTS := ["action_hint", "interaction", "ground_hint", "controls", "survival", "target_health", "resource_feed", "ammunition"]
const SHARED := ["toolbelt", "world_info", "compass", "objectives", "notifications", "crosshair", "build_stamp"]

func prepare(context: RefCounted) -> bool:
	for slot: String in SLOTS:
		if not context.provide("player.hud", context.package_id + "." + slot,
				{"slot":slot, "factory":self, "priority":-100}):
			return false
	for slot: String in SHARED:
		if not context.provide("player.hud", context.package_id + "." + slot,
				{"slot":slot, "mode":"shared", "priority":-100}):
			return false
	return true

func activate() -> bool: return true
func quiesce() -> bool: return true
func deactivate() -> void: pass

func create_hud_part(slot: String, hud: CanvasLayer) -> Control:
	match slot:
		"ammunition": return preload("ammunition.gd").new()
		"target_health":
			var damage := preload("res://addons/player_runtime/target_durability.gd").new()
			damage.allowed = func() -> bool:
				return hud.enabled and not hud.inventory_open and not hud.developer_belt and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED
			return damage
		"resource_feed":
			var feed := preload("res://addons/player_runtime/resource_gain_feed.gd").new()
			feed.names = hud.tool_names.duplicate()
			feed.names.merge(hud.MATERIALS)
			feed.names.merge(hud.RESOURCES)
			feed.allowed = func() -> bool:
				return not hud.developer_belt and (not hud.resource_gains_allowed.is_valid() or hud.resource_gains_allowed.call())
			return feed
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match slot:
		"action_hint":
			label.position = Vector2(370, 912)
		"controls":
			label.position = Vector2(370, 1040)
		"interaction":
			label.position = Vector2(660, 580)
			label.size = Vector2(600, 32)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.add_theme_font_size_override("font_size", 22)
			label.hide()
		"ground_hint":
			label.position = Vector2(500, 800)
		"survival":
			label.position = Vector2(1530, 80)
			label.size = Vector2(365, 96)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			label.add_theme_font_size_override("font_size", 16)
	if slot in ["interaction", "ground_hint", "survival"]:
		label.add_theme_color_override("font_shadow_color", Color.BLACK)
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
	return label
