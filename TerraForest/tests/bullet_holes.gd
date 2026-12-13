# SPDX-License-Identifier: 0BSD
extends SceneTree
## A gun impact leaves a bullet hole: placed on the surface, facing out, capped
## and expiring on its own.
var checks := 0
var failures := 0

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print(("PASS " if ok else "FAIL ") + label)

func _initialize() -> void:
	ProjectSettings.set_setting("terraforest/offscreen_session", true)
	var game = load("res://demo/world.tscn").instantiate()
	game.temporary_world = true
	game.terrain.backend.disk_cache.enabled = false
	root.add_child(game)
	current_scene = game
	run.call_deferred(game)

func run(game) -> void:
	var waited := 0.0
	while waited < 120.0 and game.loading_active:
		await create_timer(1.0).timeout
		waited += 1.0
	var combat = game.combat
	check(not game.loading_active and combat != null and combat.holes != null, "bullet hole pool is attached to combat after world load")
	if combat == null or combat.holes == null:
		quit(1)
		return
	var point: Vector3 = game.player.global_position + Vector3(0, 1, -3)
	combat.impact({"position": point, "normal": Vector3.UP}, Vector3.DOWN, 10, 4)
	var hole = null
	for entry: Dictionary in combat.holes.holes:
		if entry.node.visible and entry.node.global_position.distance_to(point) < 0.05: hole = entry.node
	check(hole != null, "a gun impact leaves a bullet hole at the hit point")
	# QuadMesh faces +Z. The soft impression also scales the quad.
	check(hole != null and hole.global_basis.z.normalized().dot(Vector3.UP) > 0.99, "the hole faces out along the surface normal")
	check(hole != null and hole.scale.x > 1.0, "a soft terrain hit leaves a wider impression")
	for i in 200:
		combat.holes.add(point, Vector3.UP)
	check(combat.holes.get_child_count() == 96, "bullet holes are capped at the pool size")
	check(hole != null and hole.scale.is_equal_approx(Vector3.ONE) and not hole.get_instance_shader_parameter("soft_ground"), "a hard hit resets the recycled soft mark")
	combat.holes._process(60.0)
	var visible_holes := 0
	for entry: Dictionary in combat.holes.holes:
		if entry.node.visible: visible_holes += 1
	check(visible_holes == 0, "holes expire after their lifetime")
	print("BULLET_HOLES checks=", checks, " failures=", failures)
	game.shutdown_requested = true
	await game.terrain.shutdown_after_edits()
	game.free()
	quit(1 if failures > 0 else 0)
