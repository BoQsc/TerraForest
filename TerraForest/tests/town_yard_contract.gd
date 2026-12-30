# SPDX-License-Identifier: 0BSD
extends SceneTree
## Exhaust the complete 16-bit address space, including v1-v3 and reserved words.
const Shapes = preload("res://addons/structures/shape_catalog.gd")
var checks := 0
var failures := 0
var blocks: Node3D

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL ", label)

func legacy(shape: int, rotation: int, material: int, finish: int) -> int:
	if finish < 0:
		if shape > 8:
			return 32768 | ((shape-9)<<8) | rotation | (material<<5)
		return (128 if shape==8 else shape) + rotation*8 + material*32
	var pose := (shape-1)*4 + rotation if shape <= 8 else 32+(shape-9)*24+rotation
	var payload := pose*32 + material*8 + finish
	return 16384 | (payload & 16383) | ((payload & 16384) << 1)

func codec() -> void:
	var seen := PackedByteArray()
	seen.resize(65536)
	var same := true
	var exact := true
	var count := 0
	for shape in range(1,37):
		for rotation in Shapes.rotation_count(shape):
			for material in 4:
				for finish in range(-1,15):
					var word: int = blocks.encode_block(shape,rotation,material,finish)
					if finish < 8:
						same = same and word == legacy(shape,rotation,material,finish)
					if word <= 0 or word > 65535 or seen[word] != 0:
						exact = false
						continue
					seen[word] = 1
					count += 1
					var version := 4 if finish >= 8 else (3 if finish >= 0 else (2 if shape > 8 else 1))
					exact = exact and blocks.decode_block(word) == {"shape":shape, "rotation":rotation,
						"material":material, "appearance":finish, "format":version}
	check(same, "25,344 legacy words unchanged")
	check(exact and count == 45056, "19,712 distinct new shape / mount / material / finish words")
	var valid := true
	for word in 65536:
		if (not blocks.decode_block(word).is_empty()) != (seen[word] == 1):
			valid = false
	check(valid, "all other words reserved")
	check(blocks.encode_block(1,0,0,15) == -1 and blocks.encode_block(1,0,0,4294967304) == -1, "bounds before narrowing")

func persistence(world: Node3D) -> void:
	var empty: PackedByteArray = blocks.capture_snapshot()
	var records := PackedInt32Array()
	for i in 16:
		for m in 4:
			var shape := 36 if m == 3 else 1
			records.append_array(PackedInt32Array([14+i, 1, m, blocks.encode_block(shape, 3, m, i-1)]))
	check(blocks.set_cells(records), "old and new coexist across a chunk join")
	var saved: PackedByteArray = blocks.capture_snapshot()
	var whole: PackedByteArray = world.capture_storage_snapshot()
	check(not whole.is_empty() and saved.decode_u32(4) == 4, "v4 only for new appearances")
	for version in [1,2,3,5]:
		var bad := saved.slice(0,-32)
		bad.encode_u32(4,version)
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(bad)
		bad.append_array(hash.finish())
		check(not blocks.restore_snapshot(bad) and saved == blocks.capture_snapshot(), "atomic version refusal %d" % version)
	var region: PackedByteArray = blocks.capture_region(Vector3i.ZERO)
	check(blocks.validate_region_snapshot(region) and blocks.unload_region(region) and blocks.restore_region(region,PackedByteArray()) and saved==blocks.capture_snapshot(), "mixed region paging")
	blocks.configure_history(1048576,32)
	check(blocks.set_cells(PackedInt32Array([29,1,3,0])) and blocks.undo() and saved==blocks.capture_snapshot(), "damage and undo")
	var prefab: Resource = ClassDB.instantiate("NativeBlockPrefab")
	check(prefab.configure(records) and prefab.get_material_counts() == PackedInt64Array([16,16,16,16]), "structural counts independent of finish")
	check(blocks.restore_snapshot(empty) and blocks.place_prefab(prefab,Vector3i.ZERO,1), "rotated mixed prefab")
	var ok := true
	for k in range(0,records.size(),4):
		var cell := Vector3i(-records[k+2],1,records[k])
		var part: Dictionary = blocks.decode_block(records[k+3])
		ok = ok and blocks.get_cell(cell) == blocks.encode_block(part.shape,0,part.material,part.appearance)
	check(ok, "all finish IDs survive yaw")
	check(world.restore_storage_snapshot(whole) and world.capture_storage_snapshot() == whole and blocks.capture_snapshot() == saved, "world storage round trip")
	var combat: RefCounted = ClassDB.instantiate("NativeCombatState")
	check(combat.support_probes(records,Vector3i.ZERO).size() == 64, "player support accepts both word ranges")
	var job := {"records": records, "center": Vector3.ZERO, "offset": 0}
	check(combat.set_blast_jobs([job]) and combat.validate_snapshot(combat.capture_storage_snapshot()), "pending destruction preserves all words")
	for m in 4:
		var baseline := -1
		var strength_ok := true
		for a in [-1,0,8,14]:
			var line := PackedInt32Array()
			var density := PackedFloat32Array()
			for x in 20:
				line.append_array(PackedInt32Array([x,1,1,blocks.encode_block(1,0,m,a)]))
				density.append(1)
			var unsupported: PackedInt32Array = combat.unsupported(line,Vector3i.ZERO,Vector3i(22,4,4),density)
			if a == -1:
				baseline = unsupported.size()
			strength_ok = strength_ok and baseline > 0 and unsupported.size() == baseline
		check(strength_ok, "same support strength for material %d" % m)

func roof() -> void:
	var empty: PackedByteArray = blocks.capture_snapshot()
	var exact := true
	var sampled := 0
	for shape in [15,17,19,20,22,24,25,26,27,32,33,34,35,36]:
		for rotation in 24:
			var reference := []
			for finish in [5,11]:
				blocks.restore_snapshot(empty)
				blocks.set_cells(PackedInt32Array([0,0,0,blocks.encode_block(shape,rotation,1,finish)]))
				blocks.flush_bakes()
				for child in blocks.get_children():
					if child is MeshInstance3D:
						var arrays: Array = child.mesh.surface_get_arrays(0)
						var channels: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
						if finish == 5:
							reference = arrays
						else:
							exact = exact and reference[Mesh.ARRAY_TEX_UV] == arrays[Mesh.ARRAY_TEX_UV] and reference[Mesh.ARRAY_VERTEX] == arrays[Mesh.ARRAY_VERTEX]
							for k in channels.size():
								var original := int(reference[Mesh.ARRAY_TEX_UV2][k].x)
								exact = exact and int(channels[k].x) == (35 if original == 9 else 7)
							sampled += 1
	check(exact and sampled == 336, "corrugated projection matches zinc, with timber underside in all mounts")
	blocks.restore_snapshot(empty)

func run() -> void:
	var uid := "res://tests/town_yard_contract.gd.uid"
	if not FileAccess.file_exists(uid):
		FileAccess.open(uid,FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	if not ClassDB.class_exists("NativeCombatState"):
		GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	var world := preload("res://addons/structures/structures_world.gd").new()
	root.add_child(world)
	if not world.prepare():
		quit(1)
		return
	blocks = world.blocks
	blocks.set_process(false)
	codec()
	roof()
	persistence(world)
	world.free()
	print("TOWN_YARD_CONTRACT checks=",checks," failures=",failures)
	quit(0 if failures == 0 else 1)
