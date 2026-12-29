# SPDX-License-Identifier: 0BSD
# A request is enough to create a resident region. Leave terrain unsampled so
# retirement cannot put it in the density cache. Each case owns a fresh world.
extends SceneTree

var failures := 0
var checks := 0


func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)


func focus(column: Vector2i) -> Vector3:
	return Vector3(column.x * 4 + 0.5, 40, column.y * 4 + 0.5)


func resident_ids(water: RefCounted) -> PackedInt32Array:
	# A final map-wide invalidation marks all remaining depths as edited.
	# Ask the production archive API for the complete coordinate set.
	water.invalidate(AABB(Vector3.ZERO, Vector3(2000, 256, 2000)), true)
	var coords: PackedInt32Array = water.edited_region_coordinates()
	var result := PackedInt32Array()
	for i in range(0, coords.size(), 3):
		result.append((coords[i] * 500 + coords[i + 2]) * 64 + coords[i + 1])
	result.sort()
	return result


func exercise(center: Vector2i, edits: Array, budget: int) -> void:
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	var coast := PackedInt32Array()
	var held := PackedInt32Array()
	for x in range(maxi(0, center.x - 6), mini(500, center.x + 7)):
		for z in range(maxi(0, center.y - 6), mini(500, center.y + 7)):
			if x >= 35 and z >= 35 and x < 465 and z < 465:
				continue
			var retain := false
			for edit: Vector3i in edits:
				if absi(x - edit.x) <= 2 and absi(z - edit.z) <= 2:
					retain = true
			for y in range(7, 11):
				var id := (x * 500 + z) * 64 + y
				coast.append(id)
				if retain:
					held.append(id)
	var count := 0
	for step in coast.size() + 1:
		var result: Dictionary = water.update_ocean_residency(focus(center), budget)
		check(result.ok and result.retired == 0 and result.admitted <= budget, "admission bound")
		count += result.admitted
		if result.admitted == 0:
			break
	check(count == coast.size(), "clipped coastal window at " + str(center))
	for edit: Vector3i in edits:
		water.invalidate(AABB(Vector3(edit) * 4.0 + Vector3.ONE, Vector3.ONE * 0.25), true)
	check(water.statistics().ocean_edited_regions == edits.size(), "all test edits hit distinct live regions")
	var released := 0
	for step in count + 1:
		var result: Dictionary = water.update_ocean_residency(Vector3(1000, 40, 1000), budget)
		check(result.ok and result.admitted == 0 and result.retired <= budget, "retirement bound")
		released += result.retired
		if result.retired == 0:
			break
	check(released + held.size() == count, "pristine retirement count")
	check(resident_ids(water) == held, "exact protected columns and depths at " + str(center))


func _initialize() -> void:
	exercise(Vector2i(12, 250), [Vector3i(12, 7, 250), Vector3i(12, 9, 250), Vector3i(15, 10, 248)], 4)
	exercise(Vector2i.ZERO, [Vector3i(0, 9, 0)], 1)
	exercise(Vector2i(499, 499), [Vector3i(499, 9, 499)], 32)
	exercise(Vector2i(0, 499), [Vector3i(0, 8, 499)], 4)
	exercise(Vector2i(499, 0), [Vector3i(499, 9, 0)], 4)
	for edge in [40, 41, 458, 459]:
		exercise(Vector2i(edge, 225), [], 1)
		exercise(Vector2i(225, edge), [], 32)
	exercise(Vector2i(-6, 250), [Vector3i(0, 7, 250)], 4)
	exercise(Vector2i(505, 250), [Vector3i(499, 10, 250)], 4)
	print("OCEAN_RESIDENCY_HALO checks=", checks, " failures=", failures)
	quit(1 if failures else 0)
