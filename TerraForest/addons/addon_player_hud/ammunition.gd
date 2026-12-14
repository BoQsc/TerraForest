# SPDX-License-Identifier: 0BSD
extends "instrument.gd"
var loaded := -1
var spare := 0
var waiting := false

func _ready() -> void:
	setup(Vector2(344, 88), Vector2.ONE)
	hide()

func bottom_clearance() -> float:
	return get_viewport_rect().size.y - position.y + 35 * scale.y

func present_ammunition(_title: String, count: int, _capacity: int, reserve: int, pending: bool) -> void:
	if count == loaded and reserve == spare and pending == waiting: return
	loaded = count
	spare = reserve
	waiting = pending
	queue_redraw()

func _icon(at: Vector2, factor: float, angle: float) -> void:
	draw_set_transform(at, angle, Vector2.ONE * factor)
	draw_colored_polygon(PackedVector2Array([Vector2(-6,-9), Vector2(-4,-18), Vector2(0,-25), Vector2(4,-18), Vector2(6,-9)]), PAPER)
	draw_rect(Rect2(-7,-7,14,24), PAPER)
	draw_rect(Rect2(-7,19,14,4), PAPER)
	draw_rect(Rect2(-5,-5,2,18), SILVER)
	draw_set_transform(Vector2.ZERO)

func _draw() -> void:
	var shape := PackedVector2Array([Vector2(1,63),Vector2(38,5),Vector2(46,2),Vector2(330,2),Vector2(341,10),Vector2(341,74),Vector2(331,84),Vector2(12,84),Vector2(1,76),Vector2(1,63)])
	draw_colored_polygon(shape, Color("302e28f5"))
	draw_polyline(shape, INK, 4, true)
	draw_line(Vector2(43,4), Vector2(329,4), LIP, 1.5, true)
	_icon(Vector2(55,44), 1.22, 0.63)
	var text := "%d / %d" % [loaded, spare]
	var font := ThemeDB.fallback_font
	var pixels := 47
	while pixels > 24 and font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x > 181:
		pixels -= 1
	var baseline := Vector2(87, 43 + (font.get_ascent(pixels) - font.get_descent(pixels)) * 0.5)
	draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 181, pixels, 3, INK)
	draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 181, pixels, PAPER if loaded else GOLD)
	for i in 3:
		_icon(Vector2(288+i*16,44), 0.62, 0)
	if waiting:
		draw_string_outline(font, Vector2(0,-8), "RELOADING", HORIZONTAL_ALIGNMENT_RIGHT, 338, 17, 5, INK)
		draw_string(font, Vector2(0,-8), "RELOADING", HORIZONTAL_ALIGNMENT_RIGHT, 338, 17, PAPER)
