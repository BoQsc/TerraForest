# SPDX-License-Identifier: 0BSD
extends SceneTree
## Offline original mesh authoring only. Never loaded by the package or gameplay.
const DEST := "res://authoring/desert_content/package/models/"
var surface: SurfaceTool
var triangles := 0
var failed := false

func _initialize() -> void:
	build.call_deferred()

func begin() -> void:
	surface = SurfaceTool.new()
	surface.begin(Mesh.PRIMITIVE_TRIANGLES)
	triangles = 0

func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color) -> void:
	var normal := (c - a).cross(b - a).normalized()
	for point: Vector3 in [a, b, c]:
		surface.set_normal(normal)
		surface.set_color(tint)
		surface.add_vertex(point)
	triangles += 1

func branch(a: Vector3, b: Vector3, radius: float, tip: float, tint: Color) -> void:
	var axis := (b - a).normalized()
	var across := axis.cross(Vector3.RIGHT if absf(axis.dot(Vector3.UP)) > 0.9 else Vector3.UP).normalized()
	var side := axis.cross(across).normalized()
	for i in 5:
		var angle := TAU * float(i) / 5.0
		var next := TAU * float(i + 1) / 5.0
		var u := across * cos(angle) + side * sin(angle)
		var v := across * cos(next) + side * sin(next)
		var color := tint.darkened(0.06 * float(i % 3))
		triangle(a + u * radius, b + u * tip, b + v * tip, color)
		triangle(a + u * radius, b + v * tip, a + v * radius, color)
		triangle(a, a + u * radius, a + v * radius, color)
		triangle(b, b + v * tip, b + u * tip, color)

func save_mesh(name: String) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.roughness = 0.96
	var mesh := surface.commit()
	mesh.surface_set_material(0, material)
	var bounds := mesh.get_aabb()
	mesh.set_meta("collision_boxes", [bounds])
	mesh.set_meta("authored_size", bounds.size)
	mesh.set_meta("authored_scale", 1.0)
	mesh.set_meta("triangle_count", triangles)
	mesh.set_meta("asset_license", "CC0-1.0")
	if ResourceSaver.save(mesh, DEST + name + ".tres") != OK:
		failed = true
	print(name, ": ", triangles, " triangles; ", bounds.size, " metres")
	surface = null

func build() -> void:
	DirAccess.make_dir_recursive_absolute(DEST)
	begin()
	for stem in 7:
		var angle := float(stem) * 2.399963
		var reach := 0.34 + 0.045 * float(stem % 3)
		var elbow := Vector3(cos(angle) * reach * 0.4, 0.23 + 0.02 * float(stem % 2), sin(angle) * reach * 0.4)
		var end := Vector3(cos(angle) * reach, 0.54 + 0.055 * float(stem % 4), sin(angle) * reach)
		var tint := Color("82705a").lightened(0.025 * float(stem % 3))
		branch(Vector3.ZERO, elbow, 0.025, 0.016, tint)
		branch(elbow, end, 0.016, 0.004, tint)
		for fork in 2:
			var joint := elbow.lerp(end, 0.4 + 0.23 * float(fork))
			var direction := angle + (-0.75 if fork == 0 else 0.8)
			var twig := joint + Vector3(cos(direction) * 0.16, 0.12, sin(direction) * 0.16)
			branch(joint, twig, 0.008, 0.002, tint.lightened(0.04))
	save_mesh("dry_shrub")
	begin()
	var wood := Color("8b7b63")
	branch(Vector3(-0.65, 0.065, 0.04), Vector3(0.05, 0.12, -0.02), 0.075, 0.055, wood)
	branch(Vector3(0.05, 0.12, -0.02), Vector3(0.62, 0.08, 0.07), 0.055, 0.025, wood)
	branch(Vector3(-0.16, 0.1, 0.0), Vector3(-0.03, 0.31, 0.31), 0.035, 0.008, wood.lightened(0.03))
	branch(Vector3(0.22, 0.1, 0.0), Vector3(0.35, 0.19, -0.24), 0.026, 0.006, wood)
	save_mesh("deadwood")
	begin()
	var rings: Array[PackedVector3Array] = []
	for level in 3:
		var ring := PackedVector3Array()
		for i in 9:
			var angle := TAU * float(i) / 9.0
			var radius: float = [0.85, 1.0, 0.48][level] * (1.0 + 0.12 * sin(float(i) * 2.3 + float(level)))
			ring.append(Vector3(cos(angle) * radius * 0.62, [0.0, 0.28, 0.56][level] + (0.03 * sin(float(i) * 1.8) if level > 0 else 0.0), sin(angle) * radius * 0.43))
		rings.append(ring)
	for level in 2:
		for i in 9:
			var next := (i + 1) % 9
			var tint := Color("9b8165").darkened(0.04 * float((i + level) % 4))
			triangle(rings[level][i], rings[level + 1][next], rings[level + 1][i], tint)
			triangle(rings[level][i], rings[level][next], rings[level + 1][next], tint)
	for i in 9:
		triangle(rings[2][i], rings[2][(i + 1) % 9], Vector3(0.03, 0.59, -0.02), Color("a48b6f"))
		triangle(rings[0][i], Vector3.ZERO, rings[0][(i + 1) % 9], Color("806c56"))
	save_mesh("weathered_rock")
	for path: String in ["res://authoring/desert_content/build_assets.gd", "res://authoring/desert_content/package/entry.gd", "res://tests/desert_content.gd"]:
		if not FileAccess.file_exists(path + ".uid"):
			var sidecar := FileAccess.open(path + ".uid", FileAccess.WRITE)
			sidecar.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	print("DESERT ASSETS BAKED" if not failed else "DESERT ASSET BAKE FAILED")
	quit(1 if failed else 0)
