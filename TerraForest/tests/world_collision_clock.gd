# SPDX-License-Identifier: 0BSD
extends SceneTree
## A bounded, local collision witness for the simulation clock. A placement
## edit and the lifetime of its physics proxy are different revisions.
const N := 96

class Placements extends RefCounted:
	const ASSET := "res://addons/structures/prefabs/doorway_model.tres"
	const IDS := [9000000001,22,33]
	const COUNTERS := ["selection_queries","selection_node_visits","body_builds",
			"body_evictions","shape_builds","shape_reuses"]
	const WIDTH := 7
	var batches: Array[Node3D] = []
	var revision := PackedInt64Array()
	var generation := PackedInt64Array()
	var bodies: Array[RID] = []
	var changes := PackedInt64Array()
	var used := 0
	var reads := 0
	var deep_reads := 0
	var first_post: AABB
	var points := PackedVector3Array()
	var moved := PackedFloat32Array()

	func packed(point: Vector3) -> PackedFloat32Array:
		return PackedFloat32Array([1,0,0,point.x,0,1,0,point.y,0,0,1,point.z])

	func bind(parent: Node) -> bool:
		var mesh: Mesh = load(ASSET)
		var boxes: Array[AABB] = mesh.get_meta("collision_boxes").duplicate()
		first_post = boxes[0]
		# Two independent batches deliberately reuse all three placement IDs.
		# The fixed watch set belongs to this test, never a world-wide scan.
		for group in 2:
			var batch: Node3D = ClassDB.instantiate("NativeStaticBatch")
			if batch == null:
				return false
			batches.append(batch)
			parent.add_child(batch)
			var p := Vector3(0,3,-40-group*16)
			points.append(p)
			if not batch.configure_collision_only() or not batch.configure_asset("architecture/doorway/v1",mesh):
				return false
			if not batch.upsert_instances(PackedInt64Array(IDS),
					packed(p)+packed(p+Vector3.RIGHT*8)+packed(p+Vector3.RIGHT*16)):
				return false
			# Two resident compounds of three parts, one new compound per step.
			if not batch.configure_compound_collision(boxes,64,3,8,6,3):
				return false
			batch.set_collision_focus(p)
		revision.resize(6)
		revision.fill(-1)
		bodies.resize(6)
		generation.resize(6)
		changes.resize(128*WIDTH)
		moved = packed(points[0]+Vector3.RIGHT)
		return sample(0,0,false)

	func commands(tick: int) -> bool:
		var a: Node3D = batches[0]
		match tick:
			9:
				if not a.upsert_instances(PackedInt64Array([IDS[0]]),moved):
					return false
			15:
				if not a.remove_instances(PackedInt64Array([IDS[0]])):
					return false
			16:
				if not a.upsert_instances(PackedInt64Array([IDS[0]]),packed(points[0])):
					return false
			26:
				a.set_collision_focus(points[0]+Vector3.RIGHT*16)
			40:
				# Restore an edit in the same tick. The two revisions must survive.
				var ids := PackedInt64Array([22])
				if not a.upsert_instances(ids,packed(points[0]+Vector3.RIGHT*9)) or not sample(tick,1,false):
					return false
				if not a.upsert_instances(ids,packed(points[0]+Vector3.RIGHT*8)):
					return false
			53:
				a.set_collision_focus(points[0])
			63:
				batches[1].set_collision_focus(points[1]+Vector3.RIGHT*16)
			70:
				batches[1].set_collision_focus(points[1])
			_:
				return true
		return sample(tick,2,false)

	func sample(tick: int, phase: int, deep: bool) -> bool:
		for group in batches.size():
			var batch: Node3D = batches[group]
			var rev: int = batch.survey_revision_id()
			var mask := 0
			for i in IDS.size():
				var slot := group*IDS.size()+i
				var rid: RID = batch.collision_body_for(IDS[i])
				reads += 1
				if rid.is_valid():
					mask |= 1<<i
				if rev < revision[slot]:
					return false
				if rid == bodies[slot] and rev == revision[slot]:
					continue
				if rid != bodies[slot]:
					if bodies[slot].is_valid() and batch.placement_for_body(bodies[slot]) != 0:
						return false
					if rid.is_valid() and batch.placement_for_body(rid) != IDS[i]:
						return false
					generation[slot] += 1
					bodies[slot] = rid
				revision[slot] = rev
				if used+WIDTH > changes.size():
					return false
				changes[used] = tick
				changes[used+1] = phase
				changes[used+2] = group
				changes[used+3] = IDS[i]
				changes[used+4] = rev
				changes[used+5] = generation[slot]
				changes[used+6] = int(rid.is_valid())
				used += WIDTH
			if deep and not verify_members(batch,group,mask,tick):
				return false
		return true

	func verify_members(batch: Node3D, group: int, mask: int, tick: int) -> bool:
		var ids: PackedInt64Array = batch.collision_identities()
		var stats: Dictionary = batch.collision_stats()
		deep_reads += 1
		if ids.size() != stats.resident_bodies or ids.size() > 2 or stats.resident_shapes != 3*ids.size():
			return false
		for id in ids:
			var index := IDS.find(id)
			if index < 0 or (mask & (1<<index)) == 0:
				return false
			mask ^= 1<<index
		if mask != 0:
			return false
		# The third post has geometry but no resident proxy at the initial focus.
		if tick == 6 or tick == 96:
			var post := first_post
			post.position += points[group]
			if not batch.is_collision_region_ready(post) or not ids.has(IDS[0]) or ids.has(33):
				return false
			post.position.x += 16
			if batch.is_collision_region_ready(post):
				return false
		return true

	func totals() -> PackedInt64Array:
		var result := PackedInt64Array()
		for batch in batches:
			var stats: Dictionary = batch.collision_stats()
			if stats.pending_bodies != 0 or stats.selection_pending or stats.resident_bodies != 2 or stats.resident_shapes != 6:
				return PackedInt64Array()
			for name in COUNTERS:
				result.append(stats[name])
		return result

	func records() -> PackedInt64Array:
		return changes.slice(0,used)

	func dispose() -> void:
		for batch in batches:
			batch.free()
		batches.clear()

func _initialize() -> void:
	run.call_deferred()

func run() -> void:
	if DisplayServer.get_name() != "headless" or "--temporary" not in OS.get_cmdline_user_args():
		quit(1)
		return
	# Count ticks rather than draws. Startup can deliver several physics
	# signals before the first process signal on a slow machine.
	await process_frame
	var watched := Placements.new()
	var valid := watched.bind(root)
	var tick := 0
	var start := Engine.get_physics_frames()
	while valid and tick <= N:
		await physics_frame
		valid = Engine.get_physics_frames() == start+tick+1
		if tick > 0:
			valid = valid and watched.sample(tick,3,true)
		if tick == N:
			break
		tick += 1
		valid = valid and watched.commands(tick)
	if valid:
		valid = watched.deep_reads == 192 and watched.reads == 636 and watched.used == 38*Placements.WIDTH
		valid = valid and watched.totals() == PackedInt64Array([7,7,8,6,3,21,3,3,4,2,3,9])
		valid = valid and watched.generation == PackedInt64Array([7,3,4,3,1,2])
		valid = valid and watched.revision == PackedInt64Array([7,7,7,2,2,2])
		print("COLLISION_RECORDS ",watched.totals()," ",watched.records())
	watched.dispose()
	print("COLLISION_CLOCK passed=",valid," steps=",tick," reads=",watched.reads)
	quit(0 if valid else 1)
