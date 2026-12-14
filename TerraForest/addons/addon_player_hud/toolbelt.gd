# SPDX-License-Identifier: 0BSD
extends "instrument.gd"
## A passive view of the ten existing inventory slots. The backpack and
## developer belt retain their own interactive controls and drag targets.
const STEP := 70.0
const BRASS := Color("dba64e")
const LEATHER := Color("302e28f5")
const LINING := Color("796c57")
const SELECTED_LINING := Color("a37c46")
const SHADOW := Color(0.035, 0.023, 0.012, 0.78)
var selected := -1
var icons := Node2D.new()
var labels := Node2D.new()

func _ready() -> void:
	setup(Vector2(728, 88), Vector2(0.5, 1))
	# Wear belongs to the leather. Keep this layer on the plain canvas material.
	icons.draw.connect(_draw_icons)
	add_child(icons)
	labels.draw.connect(_draw_labels)
	add_child(labels)
	hud.views_changed.connect(_fit)
	get_viewport().size_changed.connect(_fit, CONNECT_DEFERRED)
	hud.hud_refreshed.connect(_refresh)
	hud.menu_changed.connect(_menu)
	tick_every(0.1, _sync_visibility)
	_refresh()

func _fit() -> void:
	# All three parts have finished layout by this point. Keep the belt
	# centered when possible and use a second row at large HUD scales.
	layout()
	var vitals: Control = hud.presentation.view("survival", "addon.player_hud")
	var counter: Control = hud.presentation.view("ammunition", "addon.player_hud")
	var gap := 16 * scale.x
	var left := vitals.get_global_rect().end.x + gap if vitals != null else gap
	var right := counter.position.x - gap if counter != null else get_viewport_rect().size.x - gap
	if right - left >= size.x * scale.x:
		position.x = clampf(position.x, left, right - size.x * scale.x)
	else:
		for part: Control in [vitals, counter]:
			if part != null:
				position.y = minf(position.y, part.position.y - (34 + size.y) * scale.y)

func _sync_visibility() -> void:
	visible = playing() and hud.enabled

func _menu(_opened: bool) -> void:
	_sync_visibility()

func _refresh() -> void:
	_sync_visibility()
	selected = hud.active_slot
	if selected < 0 and hud.belt_cursor >= 0 and hud.belt_cursor < 10:
		# Scrolling onto an empty slot unequips the previous item.
		selected = hud.belt_cursor
	queue_redraw()
	icons.queue_redraw()
	labels.queue_redraw()

func _bevel(x: float, y: float, w: float, h: float, cut: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		Vector2(x+cut,y), Vector2(x+w-cut,y), Vector2(x+w,y+cut), Vector2(x+w,y+h-cut),
		Vector2(x+w-cut,y+h), Vector2(x+cut,y+h), Vector2(x,y+h-cut), Vector2(x,y+cut)]), color)

func _draw() -> void:
	if hud.state.is_empty() or hud.developer_belt: return
	_bevel(0, 4, 728, 84, 12, Color(0, 0, 0, 0.48))
	_bevel(0, 1, 728, 84, 12, INK)
	_bevel(2, 3, 724, 80, 11, LIP)
	_bevel(3, 5, 722, 77, 10, LEATHER)
	for end in [9, 719]:
		for y in [20, 66]:
			draw_circle(Vector2(end,y), 3.2, INK, true, -1, true)
			draw_circle(Vector2(end,y-1), 1.8, SILVER, true, -1, true)
	for i in 10:
		var x := 16 + i * STEP
		var active := selected == i
		var occupied: bool = hud.state.slots[i].count > 0
		_bevel(x, 8, 66, 70, 5, GOLD if active else LIP)
		_bevel(x+1, 8, 64, 69, 4, GOLD if active else INK)
		var lining := Color("594427") if active else Color("282620")
		if occupied: lining = SELECTED_LINING if active else LINING
		_bevel(x+3, 11, 60, 64, 3, lining)
		if active:
			draw_rect(Rect2(x+6, 8, 54, 2), PAPER)
			draw_colored_polygon(PackedVector2Array([Vector2(x+25, 2),Vector2(x+41, 2),Vector2(x+33, 11)]), GOLD)
		elif not occupied:
			draw_rect(Rect2(x+29, 43, 8, 2), LIP)
		var ratio: float = hud.belt[i].durability_ratio
		if ratio >= 0:
			draw_rect(Rect2(x+7, 68, 52, 4), INK)
			var tint := Color("c75b43") if ratio <= 0.25 else BRASS if ratio <= 0.6 else Color("a6a153")
			draw_rect(Rect2(x+8, 69, 50*ratio, 2), tint)

func icon_bounds(index: int, texture: Texture2D) -> Rect2:
	var dimensions := texture.get_size()
	dimensions *= 54.0 / maxf(dimensions.x, dimensions.y)
	var center := Vector2(51 + index * STEP, 41)
	return Rect2((center - dimensions * 0.5).round(), dimensions)

func _draw_icons() -> void:
	# Reuse the inventory's resolved textures, including package icons.
	for i in 10:
		var texture: Texture2D = hud.belt[i].item_texture
		if texture == null: continue
		var bounds := icon_bounds(i, texture)
		icons.draw_texture_rect(texture, Rect2(bounds.position + Vector2(1, 2), bounds.size), false, SHADOW)
		icons.draw_texture_rect(texture, bounds, false)

func _draw_labels() -> void:
	if hud.state.is_empty() or hud.developer_belt: return
	var font := ThemeDB.fallback_font
	for i in 10:
		var x := 16 + i * STEP
		var occupied: bool = hud.state.slots[i].count > 0
		var tint := GOLD if selected == i else PAPER if occupied else SILVER
		var key := str((i+1)%10)
		labels.draw_string_outline(font, Vector2(x+6, 28), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, 3, INK)
		labels.draw_string(font, Vector2(x+6, 28), key, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, tint)
		if not occupied: continue
		var slot: Button = hud.belt[i]
		if slot.item_texture == null:
			labels.draw_string(font, Vector2(x+4, 50), slot.item_label.text.left(7), HORIZONTAL_ALIGNMENT_CENTER, 58, 12, PAPER)
		var count: String = slot.count_label.text
		if count.is_empty(): continue
		var baseline := Vector2(x+4, 64 if slot.durability_ratio >= 0 else 71)
		labels.draw_string_outline(font, baseline, count, HORIZONTAL_ALIGNMENT_RIGHT, 55, 14, 4, INK)
		labels.draw_string(font, baseline, count, HORIZONTAL_ALIGNMENT_RIGHT, 55, 14, PAPER)
