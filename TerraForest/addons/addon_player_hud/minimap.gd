# SPDX-License-Identifier: 0BSD
extends "instrument.gd"
## North up. Sample the existing world map and its transparent survey layers
## directly. This view owns no terrain queries, map worker or viewport.
const CENTER := Vector2(132, 134)
const RADIUS := 119.0
const RANGE_METRES := 145.0
const MAP_METRES := 2000.0
const Compass = preload("res://addons/player_runtime/compass.gd")
var at := Vector2.ZERO
var heading := 0.0
var disc := PackedVector2Array()
var offsets := PackedVector2Array()
var surface := Polygon2D.new()
var pointer := Node2D.new()
var textures: Array[Texture2D] = []
var destination := Vector2.INF
var contacts := PackedVector2Array()
var party := PackedVector3Array()
var requested_epoch := -1

func _ready() -> void:
	inset = Vector2(46, 36)
	setup(Vector2(264, 268), Vector2.ZERO)
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	texture_repeat = CanvasItem.TEXTURE_REPEAT_DISABLED
	for i in 96:
		var direction := Vector2.RIGHT.rotated(TAU * i / 96.0)
		disc.append(CENTER + direction * RADIUS)
		offsets.append(direction * RANGE_METRES / MAP_METRES)
	surface.polygon = disc
	surface.show_behind_parent = true
	surface.material = material.duplicate()
	surface.material.set_shader_parameter("survey", true)
	surface.material.set_shader_parameter("center_px", CENTER)
	surface.material.set_shader_parameter("uv_per_pixel", RANGE_METRES / RADIUS / MAP_METRES)
	surface.hide()
	add_child(surface)
	pointer.position = CENTER
	pointer.use_parent_material = true
	pointer.draw.connect(_draw_pointer)
	add_child(pointer)
	RenderingServer.frame_pre_draw.connect(_orient)
	hud.menu_changed.connect(_menu)
	tick_every(0.08, _sample)

func _exit_tree() -> void:
	if RenderingServer.frame_pre_draw.is_connected(_orient):
		RenderingServer.frame_pre_draw.disconnect(_orient)

# Take the final camera direction just before rendering. Keep the arrow's
# drawing commands intact and rotate only its transform, including at ±π.
func _orient() -> void:
	if not is_visible_in_tree(): return
	var facing: Vector3 = -game.camera.global_basis.z
	if facing.x == 0.0 and facing.z == 0.0: return
	var angle := atan2(facing.x, -facing.z)
	if heading == angle: return
	heading = angle
	pointer.rotation = angle

func _menu(_opened: bool) -> void:
	_sample()

func _sample() -> void:
	visible = playing() and "world_map" in game and game.world_map.is_node_ready()
	if not visible: return
	var atlas: CanvasLayer = game.world_map
	if atlas.texture == null and game.temporary_world and requested_epoch != game.terrain.epoch:
		requested_epoch = game.terrain.epoch
		if atlas.worker == null: atlas.refresh_world()
	var point: Vector3 = game.player.global_position
	var position_xz := Vector2(point.x, point.z)
	var layers: Array[Texture2D] = [atlas.texture, atlas.water_survey.texture, atlas.model_survey.drawing_texture, atlas.block_survey.drawing_texture]
	var marker: Dictionary = game.destination_guide.destination
	var target := Vector2.INF
	if marker.has("position"):
		target = Vector2(marker.position.x, marker.position.z)
	var nearby := PackedVector2Array()
	for i in mini(32, game.quests.contacts.size()):
		var contact: Dictionary = game.quests.contacts[i]
		var offset := Vector2(contact.position.x, contact.position.z) - position_xz
		nearby.append(offset.limit_length(RANGE_METRES - 10))
		nearby.append(Vector2.ONE if contact.sleeping else Vector2.ZERO)
	var members := PackedVector3Array()
	for member: Dictionary in game.destination_guide.team:
		if not member.position.is_finite(): continue
		var offset := Vector2(member.position.x, member.position.z) - position_xz
		members.append(Vector3(offset.x, offset.y, member.number))
	if (at.distance_squared_to(position_xz) < 0.01
			and layers == textures and target == destination and contacts == nearby and party == members):
		return
	at = position_xz
	textures = layers
	surface.texture = textures[0]
	surface.visible = surface.texture != null
	surface.material.set_shader_parameter("center_uv", at / MAP_METRES)
	destination = target
	contacts = nearby
	party = members
	queue_redraw()

func _draw() -> void:
	ring(CENTER, 131)
	if not textures.is_empty() and textures[0] != null:
		var uv := PackedVector2Array()
		for offset in offsets: uv.append(at / MAP_METRES + offset)
		for i in range(1, textures.size()):
			if textures[i] != null:
				draw_colored_polygon(disc, Color("dad1af"), uv, textures[i])
		_draw_roads()
	else:
		draw_circle(CENTER, RADIUS, Color("282b25"))
		draw_string(ThemeDB.fallback_font, Vector2(0,198), "Survey pending", HORIZONTAL_ALIGNMENT_CENTER, size.x, 14, SILVER)
	for i in 4:
		draw_arc(CENTER, RADIUS - i * 5, 0, TAU, 96, Color(0,0,0,0.28 - 0.055*i), 6, true)
	for i in 36:
		var ray := Vector2.UP.rotated(TAU * i / 36)
		draw_line(CENTER + ray * 116, CENTER + ray * (104 if i % 9 == 0 else 112), SILVER if i % 9 == 0 else LIP, 1.6, true)
	draw_string_outline(ThemeDB.fallback_font, Vector2(0,51), "N", HORIZONTAL_ALIGNMENT_CENTER, size.x, 25, 4, INK)
	draw_string(ThemeDB.fallback_font, Vector2(0,51), "N", HORIZONTAL_ALIGNMENT_CENTER, size.x, 25, PAPER)
	if destination.is_finite():
		var marker := CENTER + (destination - at).limit_length(RANGE_METRES - 12) * RADIUS / RANGE_METRES
		draw_circle(marker, 7, INK, true, -1, true)
		draw_circle(marker, 4.5, GOLD, true, -1, true)
	for i in range(0, contacts.size(), 2):
		var pos := CENTER + contacts[i] * RADIUS / RANGE_METRES
		draw_circle(pos, 5, INK, true, -1, true)
		draw_circle(pos, 3.5, GOLD if contacts[i+1].x else Color("ee5443"), true, -1, true)

	# Use the same numbers as the party list. Keep the badge clear of the
	# heading arrow even when two people are standing on the same spot.
	for member: Vector3 in party:
		var offset := Vector2(member.x, member.y) * RADIUS / RANGE_METRES
		var direction := offset.normalized() if not offset.is_zero_approx() else Vector2.RIGHT
		var badge := CENTER + direction * clampf(offset.length(), 31, RADIUS - 14)
		if offset.length() < 31:
			draw_line(CENTER + offset, badge, Compass.PARTY_COLORS[int(member.z)-1], 2, true)
		Compass.badge(self, badge, int(member.z))

func _draw_pointer() -> void:
	var arrow := PackedVector2Array([Vector2(0,-18),Vector2(13,14),Vector2(0,8),Vector2(-13,14),Vector2(0,-18)])
	pointer.draw_colored_polygon(arrow, GOLD)
	pointer.draw_colored_polygon(PackedVector2Array([Vector2(0,-18),Vector2(13,14),Vector2(0,8)]), Color("c48c32"))
	pointer.draw_polyline(arrow, INK, 2, true)

func _draw_roads() -> void:
	# Clip the public map's line segments to the bezel. Large maps keep
	# their raster survey and skip this optional vector overlay.
	var roads: Array = game.world_map.roads
	if roads.size() > 256: return
	var pixels := RADIUS / RANGE_METRES
	for road: Dictionary in roads:
		var a := (Vector2(road.a.x, road.a.z) - at) * pixels
		var b := (Vector2(road.b.x, road.b.z) - at) * pixels
		var direction := (b - a).normalized()
		if direction == Vector2.ZERO: continue
		var along := a.dot(direction)
		var closest := a - along * direction
		var width := clampf(road.width * pixels, 2, 10)
		var reach := RADIUS - width * 0.5
		if closest.length_squared() >= reach * reach: continue
		var span := sqrt(reach * reach - closest.length_squared())
		var start := maxf(-span, along)
		var end := minf(span, b.dot(direction))
		if start >= end: continue
		var first := CENTER + closest + start * direction
		var last := CENTER + closest + end * direction
		draw_line(first, last, Color("2a251e"), width + 1.5, true)
		draw_line(first, last, Color("9b876a"), width, true)
