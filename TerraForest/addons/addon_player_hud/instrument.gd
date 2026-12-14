# SPDX-License-Identifier: 0BSD
extends Control
## Reference layout uses a 1920 × 1080 canvas. Scale all dimensions together.
const INK := Color("181714")
const SHELL := Color("35312b")
const LIP := Color("665e4e")
const SILVER := Color("b4a994")
const PAPER := Color("efe9dc")
const GOLD := Color("f6bc45")
var hud: CanvasLayer
var game: Node
var corner := Vector2.ZERO
var inset := Vector2(40, 38)

func bind_hud(controller: CanvasLayer, _slot: String) -> bool:
	hud = controller
	game = hud.get_parent()
	return true

func setup(dimensions: Vector2, anchor: Vector2) -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	corner = anchor
	size = dimensions
	var finish := ShaderMaterial.new()
	finish.shader = preload("wear.gdshader")
	material = finish
	get_viewport().size_changed.connect(layout)
	layout()

func layout() -> void:
	var viewport := get_viewport_rect().size
	var settings := "terraforest/player_hud/"
	var factor := minf(viewport.x / 1920.0, viewport.y / 1080.0)
	scale = Vector2.ONE * factor * clampf(ProjectSettings.get_setting(settings + "scale", 1.0), 0.65, 1.6)
	modulate.a = clampf(ProjectSettings.get_setting(settings + "opacity", 1.0), 0.15, 1.0)
	var margin := inset * factor * clampf(ProjectSettings.get_setting(settings + "margin", 1.0), 0.25, 2.0)
	position = (corner * (viewport - size * scale) + (Vector2.ONE - 2.0 * corner) * margin).round()

func tick_every(seconds: float, callback: Callable) -> void:
	var timer := Timer.new()
	timer.wait_time = seconds
	timer.timeout.connect(callback)
	add_child(timer)
	timer.start()
	callback.call()

func playing() -> bool:
	if not hud.visible or hud.inventory_open or hud.developer_belt: return false
	if not "session_menu" in game: return true
	return not game.loading_active and not game.shutdown_requested and not game.session_menu.visible_ui() and not game.world_map.opened

func ring(center: Vector2, radius: float) -> void:
	draw_arc(center + Vector2(0, 3), radius - 4, 0, TAU, 96, Color(0, 0, 0, 0.6), 10, true)
	draw_arc(center, radius - 6, 0, TAU, 96, INK, 13, true)
	draw_arc(center, radius - 2, 0, TAU, 96, LIP, 2, true)
	draw_arc(center, radius - 5, 0, TAU, 96, SILVER, 3, true)
	draw_arc(center, radius - 5, PI * 1.05, PI * 1.78, 42, PAPER, 1.4, true)
	for i in 12:
		var at := center + Vector2.UP.rotated(i * TAU / 12.0) * (radius - 5)
		draw_circle(at, 1.7, INK)
		draw_circle(at + Vector2(-0.3, -0.5), 0.9, LIP)

func plate(rect: Rect2, color: Color, radius: int) -> void:
	var panel := StyleBoxFlat.new()
	panel.bg_color = color
	panel.set_corner_radius_all(radius)
	draw_style_box(panel, rect)
