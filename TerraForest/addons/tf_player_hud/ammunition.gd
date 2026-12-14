# SPDX-License-Identifier: 0BSD
extends Label

func _ready() -> void:
	horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size.x = 340
	add_theme_font_size_override("font_size", 22)
	hide()

func present_ammunition(title: String, count: int, capacity: int, reserve: int, pending: bool) -> void:
	var dimensions := get_viewport_rect().size
	text = "%s  %02d / %d   ·   %d reserve%s" % [title, count, capacity, reserve, "   RELOADING" if pending else ""]
	size = get_combined_minimum_size()
	position = Vector2(maxf(24, dimensions.x - size.x - 30), maxf(24, dimensions.y - 210))
