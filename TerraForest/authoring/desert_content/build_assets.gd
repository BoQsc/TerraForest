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

func triangle(a: Vector3, b: Vector3, c: Vector3, tint: Color, normals: Array[Vector3] = [], uvs: Array = []) -> void:
	var normal := (c - a).cross(b - a).normalized()
	var points: Array[Vector3] = [a, b, c]
	for index in 3:
		var point := points[index]
		surface.set_normal(normal if normals.is_empty() else normals[index])
		surface.set_color(tint)
		if not uvs.is_empty(): surface.set_uv(uvs[index])
		surface.add_vertex(point)
	triangles += 1

func sweep(points: Array[Vector3], radii: Array[float], sides: int, tint: Color, textured: bool = false) -> void:
	# Offline curved, tapered woody forms; no runtime mesh generation.
	var rings: Array[PackedVector3Array] = []
	for at in points.size():
		var tangent := (points[mini(at + 1, points.size() - 1)] - points[maxi(at - 1, 0)]).normalized()
		var across := tangent.cross(Vector3.RIGHT if absf(tangent.dot(Vector3.UP)) > 0.9 else Vector3.UP).normalized()
		var side := tangent.cross(across).normalized()
		var ring := PackedVector3Array()
		for edge in sides:
			var angle := TAU * float(edge) / float(sides)
			var warp := 1.0 + 0.11 * sin(float(edge) * 2.7 + float(at) * 1.3)
			if textured: warp = 1.0 + 0.045 * sin(angle * 3.0 + float(at) * 0.7) + 0.02 * sin(angle * 5.0)
			var end_wear := tangent * sin(float(edge) * 2.4) * radii[at] * 0.15 if textured and (at == 0 or at == points.size() - 1) else Vector3.ZERO
			ring.append(points[at] + (across * cos(angle) + side * sin(angle)) * radii[at] * warp + end_wear)
		rings.append(ring)
	for at in range(points.size() - 1):
		for edge in sides:
			var next := (edge + 1) % sides
			var color := tint.darkened(0.055 * float((edge + at * 2) % 4))
			if textured: color = tint
			var n0 := (rings[at][edge] - points[at]).normalized()
			var n1 := (rings[at + 1][edge] - points[at + 1]).normalized()
			var n2 := (rings[at + 1][next] - points[at + 1]).normalized()
			var n3 := (rings[at][next] - points[at]).normalized()
			var u0 := float(edge) / float(sides)
			var u1 := float(edge + 1) / float(sides)
			var v0 := points[0].distance_to(points[at]) / 1.3
			var v1 := points[0].distance_to(points[at + 1]) / 1.3
			triangle(rings[at][edge], rings[at + 1][edge], rings[at + 1][next], color, [n0,n1,n2], [Vector2(u0,v0),Vector2(u0,v1),Vector2(u1,v1)] if textured else [])
			triangle(rings[at][edge], rings[at + 1][next], rings[at][next], color, [n0,n2,n3], [Vector2(u0,v0),Vector2(u1,v1),Vector2(u1,v0)] if textured else [])
	for edge in sides:
		var cap_uv: Array[Vector2] = [Vector2(0.48,0.42),Vector2(0.48 + 0.04 * cos(TAU * edge / sides),0.42 + 0.04 * sin(TAU * edge / sides)),Vector2(0.48 + 0.04 * cos(TAU * (edge + 1) / sides),0.42 + 0.04 * sin(TAU * (edge + 1) / sides))]
		triangle(points[0], rings[0][edge], rings[0][(edge + 1) % sides], tint.darkened(0.2), [], cap_uv if textured else [])
		triangle(points[-1], rings[-1][(edge + 1) % sides], rings[-1][edge], tint.lightened(0.06), [], [cap_uv[0],cap_uv[2],cap_uv[1]] if textured else [])

func stone_triangle(a: Vector3, b: Vector3, c: Vector3) -> void:
	# Offline dominant-plane UVs: one ordinary texture sample, no runtime triplanar shader.
	var face := (c - a).cross(b - a).normalized()
	var axis := face.abs().max_axis_index()
	for point: Vector3 in [a,b,c]:
		var normal := Vector3((point.x - 0.08) / 0.37, (point.y - 0.19) / 0.16, (point.z + 0.04) / 0.18).normalized()
		var variation := 0.06 + 0.09 * (0.5 + 0.5 * sin(point.x * 7.0 + point.z * 5.0) * sin(point.y * 8.0 - point.z * 3.0))
		variation += 0.13 * clampf(1.0 - point.y / 0.18, 0.0, 1.0)
		surface.set_normal(normal.lerp(face, 0.18).normalized())
		surface.set_color(Color("eeeeea").darkened(variation * 0.6))
		surface.set_uv(Vector2(point.z,point.y) if axis == 0 else (Vector2(point.x,point.z) if axis == 1 else Vector2(point.x,point.y)))
		surface.add_vertex(point)
	triangles += 1

func save_mesh(name: String, albedo: Color, core: AABB) -> void:
	var material := StandardMaterial3D.new()
	material.vertex_color_use_as_albedo = true
	material.vertex_color_is_srgb = true
	material.albedo_color = albedo
	material.roughness = 0.96
	if name != "dry_shrub":
		material.albedo_texture = load("res://authoring/desert_content/package/textures/" + name + ".res")
		material.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var mesh := surface.commit()
	mesh.surface_set_material(0, material)
	var bounds := mesh.get_aabb()
	mesh.set_meta("collision_boxes", [core])
	mesh.set_meta("collision_policy", "solid_core_v1")
	mesh.set_meta("art_revision", "r2b" if name == "dry_shrub" else ("r4" if name == "deadwood" else "r3"))
	mesh.set_meta("authored_size", bounds.size)
	mesh.set_meta("authored_scale", 1.0)
	mesh.set_meta("triangle_count", triangles)
	mesh.set_meta("asset_license", "CC0-1.0")
	if ResourceSaver.save(mesh, DEST + name + ".tres") != OK:
		failed = true
	print(name, ": ", triangles, " triangles; ", bounds.size, " metres")
	surface = null

func build_deadwood() -> void:
	begin()
	var wood := Color("eee7dc")
	# A substantial fallen limb: broad curved trunk, rounded cross-sections and
	# broken stubs embedded into the trunk. No spear tips or flattened end wedges.
	sweep([Vector3(-0.62,0.17,0.08), Vector3(-0.42,0.19,0.035), Vector3(-0.16,0.205,-0.015), Vector3(0.10,0.18,0.015), Vector3(0.35,0.15,0.09), Vector3(0.60,0.13,0.18)], [0.13,0.165,0.16,0.132,0.105,0.075], 10, wood, true)
	sweep([Vector3(-0.23,0.22,-0.01), Vector3(-0.28,0.33,-0.08), Vector3(-0.35,0.42,-0.14)], [0.085,0.07,0.055], 6, wood.darkened(0.04), true)
	sweep([Vector3(0.24,0.16,0.06), Vector3(0.30,0.19,0.23), Vector3(0.34,0.21,0.33)], [0.065,0.05,0.038], 6, wood, true)
	save_mesh("deadwood", Color("c8c0b5"), AABB(Vector3(-0.34,0.065,-0.005),Vector3(0.65,0.035,0.04)))

func build() -> void:
	DirAccess.make_dir_recursive_absolute(DEST)
	if OS.get_cmdline_user_args().has("--deadwood-only"):
		build_deadwood()
		print("DESERT ASSETS BAKED" if not failed else "DESERT ASSET BAKE FAILED")
		quit(1 if failed else 0)
		return
	for name: String in ["deadwood", "weathered_rock"]:
		var source := "deadwood-r3.png" if name == "deadwood" else "weathered-rock-r3.png"
		var image := Image.load_from_file("res://authoring/desert_content/source_textures/" + source)
		image.resize(512, 512, Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGB8)
		image.generate_mipmaps()
		var texture := PortableCompressedTexture2D.new()
		texture.keep_compressed_buffer = true
		texture.create_from_image(image, PortableCompressedTexture2D.COMPRESSION_MODE_S3TC)
		if ResourceSaver.save(texture, "res://authoring/desert_content/package/textures/" + name + ".res") != OK: failed = true
	begin()
	var bark := Color("c4b197")
	sweep([Vector3(0,0,0), Vector3(0.01,0.07,-0.01), Vector3(-0.008,0.14,0.01), Vector3(0.01,0.23,0.035)], [0.052,0.044,0.035,0.02], 6, bark)
	for stem in 4:
		var angle := [0.15, 1.78, 3.42, 4.93][stem] as float
		var reach := [0.38, 0.27, 0.44, 0.32][stem] as float
		var height := [0.57, 0.69, 0.46, 0.62][stem] as float
		var base := Vector3(0.0, 0.12 + 0.02 * float(stem), 0.01)
		var bend := Vector3(cos(angle + 0.45) * reach * 0.3, height * 0.47, sin(angle + 0.45) * reach * 0.3)
		var shoulder := Vector3(cos(angle) * reach * 0.75, height * 0.8, sin(angle) * reach * 0.75)
		var end := Vector3(cos(angle - 0.18) * reach, height, sin(angle - 0.18) * reach)
		sweep([base,bend,shoulder,end], [0.026,0.019,0.011,0.003], 5, bark.darkened(0.035 * float(stem)))
		for fork in 3:
			var joint := bend.lerp(shoulder, 0.12 + 0.3 * float(fork))
			var direction := angle + (-0.9 if fork % 2 == 0 else 0.8)
			var length := 0.13 + 0.035 * float((stem + fork) % 3)
			var tip := joint + Vector3(cos(direction) * length, 0.06 + 0.05 * float(fork), sin(direction) * length)
			var middle := joint.lerp(tip, 0.53) + Vector3(0.018 * sin(float(stem + fork)), 0.035, -0.02)
			sweep([joint,middle,tip], [0.008,0.005,0.0015], 3, bark.lightened(0.025 * float(fork)))
	save_mesh("dry_shrub", Color("665640"), AABB(Vector3(-0.026,0.0,-0.026),Vector3(0.052,0.11,0.052)))
	build_deadwood()
	begin()
	var rings: Array[PackedVector3Array] = []
	for level in 4:
		var ring := PackedVector3Array()
		for i in 16:
			var angle := TAU * float(i) / 16.0
			var radial: float = [0.79, 1.0, 0.84, 0.41][level]
			var warp := 1.0 + 0.15 * sin(float(i) * 1.73) + 0.07 * sin(float(i) * 3.1 + float(level))
			var height: float = [0.0, 0.14, 0.39, 0.51][level]
			var point := Vector3(cos(angle) * 0.61 * radial * warp, height, sin(angle) * 0.42 * radial * warp)
			if level > 0:
				point += Vector3(0.06 * float(level), 0.055 * sin(float(i) * 1.4 + float(level)), -0.025 * float(level))
			ring.append(point)
		rings.append(ring)
	for level in 3:
		for i in 16:
			var next := (i + 1) % 16
			stone_triangle(rings[level][i], rings[level][next], rings[level + 1][i])
			stone_triangle(rings[level][next], rings[level + 1][next], rings[level + 1][i])
	for i in 16:
		stone_triangle(rings[3][i], rings[3][(i + 1) % 16], Vector3(0.13,0.55,-0.07))
		triangle(rings[0][i], Vector3.ZERO, rings[0][(i + 1) % 16], Color("8e8676"))
	save_mesh("weathered_rock", Color("c7c1b6"), AABB(Vector3(-0.23,0.01,-0.18),Vector3(0.59,0.33,0.34)))
	for path: String in ["res://authoring/desert_content/build_assets.gd", "res://authoring/desert_content/package/entry.gd", "res://tests/desert_content.gd"]:
		if not FileAccess.file_exists(path + ".uid"):
			var sidecar := FileAccess.open(path + ".uid", FileAccess.WRITE)
			sidecar.store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	print("DESERT ASSETS BAKED" if not failed else "DESERT ASSET BAKE FAILED")
	quit(1 if failed else 0)
