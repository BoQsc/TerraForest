# SPDX-License-Identifier: 0BSD
extends "instrument.gd"
## Energy reports remaining food. The lung animation follows exertion only.
var health := -1.0
var energy := -1.0
var exertion := false
var phase := 0.0
var warning := ""

func _ready() -> void:
	setup(Vector2(536, 118), Vector2(0, 1))
	hud.survival_changed.connect(_sample)
	hud.menu_changed.connect(_menu)
	tick_every(0.15, _sample)

func _menu(_opened: bool) -> void:
	_sample()

func _sample() -> void:
	visible = playing()
	if not visible: return
	var life: Dictionary = {}
	if "player_life" in game and game.player_life.state != null:
		life = game.player_life.state.snapshot()
	var hp: float = hud.session_health * 0.01 if hud.session_health >= 0 else float(life.get("health", -1)) / maxf(1, life.get("maximum_health", 100))
	var food: Dictionary = hud.survival.snapshot()
	var ratio := float(food.food_ms) / maxf(1, food.food_max_ms)
	var effort: bool = "player" in game and Vector2(game.player.velocity.x, game.player.velocity.z).length() > 5.6
	var details := PackedStringArray()
	if ratio <= 0.2: details.append("Starving" if ratio <= 0 else "Hungry")
	for effect in food.effects:
		var seconds := ceili(food.effects[effect] * 0.001)
		details.append("%s %d:%02d" % [hud.Consumables.EFFECTS[effect].name, seconds / 60, seconds % 60])
	var caption := "  ·  ".join(details)
	if hp == health and ratio == energy and not effort and not exertion and caption == warning: return
	health = hp
	energy = ratio
	exertion = effort
	phase = phase + 0.75 if effort else 0.0
	warning = caption
	queue_redraw()

func _bar(y: float, amount: float, fill: Color, segments: int) -> void:
	plate(Rect2(36, y - 21, 364, 47), Color(0, 0, 0, 0.54), 13)
	plate(Rect2(35, y - 22, 364, 45), LIP, 12)
	plate(Rect2(35, y - 21, 363, 43), SHELL, 11)
	plate(Rect2(50, y - 16, 341, 32), INK, 7)
	var step := 324.0 / segments
	for i in segments:
		var x := 64 + step * i
		var width := step - 3.0
		draw_rect(Rect2(x, y - 12, width, 24), Color("24211c"))
		var progress := clampf(amount * segments - i, 0, 1)
		if progress <= 0: continue
		var end := width * progress
		draw_rect(Rect2(x, y - 12, end, 24), fill)
		draw_rect(Rect2(x, y - 12, end, 2), fill.lightened(0.18))
		draw_rect(Rect2(x, y + 9, end, 3), fill.darkened(0.25))

func _draw() -> void:
	_bar(33, health, Color("a54839"), 5)
	_bar(88, energy, Color("878037"), 4)
	for y in [33, 88]:
		draw_circle(Vector2(33, y), 32, INK, true, -1, true)
		draw_circle(Vector2(33, y), 30, SHELL, true, -1, true)
	draw_rect(Rect2(26, 13, 14, 40), PAPER)
	draw_rect(Rect2(13, 26, 40, 14), PAPER)
	draw_colored_polygon(PackedVector2Array([Vector2(29, 68), Vector2(47, 68), Vector2(35, 85), Vector2(47, 85), Vector2(21, 110), Vector2(29, 91), Vector2(18, 91)]), PAPER)
	var center := Vector2(472, 61)
	ring(center, 55)
	draw_circle(center, 45, SHELL, true, -1, true)
	draw_line(center + Vector2(0, -30), center + Vector2(0, -6), PAPER, 5, true)
	for side in [-1, 1]:
		var points := PackedVector2Array()
		for p in [Vector2(7,-17), Vector2(10,-22), Vector2(15,-21), Vector2(21,-14), Vector2(27,0), Vector2(29,17), Vector2(27,23), Vector2(21,24), Vector2(9,19), Vector2(5,14), Vector2(4,4)]:
			points.append(center + Vector2(side * p.x * (1.0 + 0.065 * sin(phase)), p.y))
		draw_colored_polygon(points, PAPER)
		draw_line(center + Vector2(0,-7), center + Vector2(side*9,2), PAPER, 5, true)
		draw_line(center + Vector2(side*5,-3), center + Vector2(side*14,8), SHELL, 2.5, true)
	if not warning.is_empty():
		draw_string_outline(ThemeDB.fallback_font, Vector2(3,-9), warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, 5, INK)
		draw_string(ThemeDB.fallback_font, Vector2(3,-9), warning, HORIZONTAL_ALIGNMENT_LEFT, -1, 17, PAPER)
