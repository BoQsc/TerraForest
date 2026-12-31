# SPDX-License-Identifier: 0BSD
## Open the actual CC0 sources without importing them into the game or loading a save.
extends SceneTree

const CATALOG := "res://authoring/clyoan/catalog.json"
const TILE := Vector2i(528, 400)
const SUBJECTS := {
	"Weathered-Door-02.glb": "Weathered Door 02",
	"Walnut-Door-03.glb": "Walnut Door 03",
	"Library-Bookcase-04.glb": "Library Bookcase 04",
	"IRONVAULT-M420.glb": "IRONVAULT M-420",
	"Walnut-Table-05.glb": "Walnut Table 05",
	"Walnut-Chair-01B.glb": "Walnut Chair 01B",
	"SUV-06-Static.glb": "SUV 06",
	"Wolf-01-Static.glb": "Wolf 01",
}

var studio := SubViewport.new()
var camera := Camera3D.new()
var caption := Label.new()
var sheet: Image
var output := ""
var rendered := 0

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			output = arg.trim_prefix("--check-evidence-dir=")
	if output.is_empty() or not "--temporary" in args:
		quit(2)
		return
	var uid := get_script().resource_path as String
	if not FileAccess.file_exists(uid + ".uid"):
		FileAccess.open(uid + ".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	run.call_deferred("--isolated-render" in args)

func setup_studio() -> void:
	studio.size = TILE
	studio.own_world_3d = true
	studio.msaa_3d = Viewport.MSAA_4X
	studio.render_target_update_mode = SubViewport.UPDATE_DISABLED
	root.add_child(studio)
	studio.add_child(camera)
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("e6e5df")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("eff3ff")
	env.ambient_light_energy = 0.58
	camera.environment = env
	for angle: Vector3 in [Vector3(-43,-32,0), Vector3(-28,136,0)]:
		var light := DirectionalLight3D.new()
		light.rotation_degrees = angle
		light.light_energy = 1.65 if angle.y < 0 else 0.82
		studio.add_child(light)
	studio.add_child(caption)
	caption.add_theme_font_size_override("font_size", 19)
	caption.add_theme_color_override("font_color", Color("203334"))
	caption.position = Vector2(18, 12)
	sheet = Image.create_empty(TILE.x * 4, TILE.y * 2, false, Image.FORMAT_RGBA8)

func capture(file: String, bounds: AABB) -> void:
	var view := Vector3(0.42, 0.25, 1)
	if file.begins_with("SUV"):
		view = Vector3(0.65, 0.38, 1)
	elif file.begins_with("Wolf"):
		view = Vector3(-0.45, 0.19, 1)
	elif file.contains("Table") or file.contains("Chair"):
		view = Vector3(0.56, 0.55, 1)
	var center := bounds.get_center()
	camera.look_at_from_position(center + view.normalized() * 12.0, center)
	var frame := camera.global_transform.affine_inverse() * bounds
	camera.size = maxf(frame.size.y, frame.size.x * TILE.y / TILE.x) * 1.24
	camera.position += camera.global_basis.y * camera.size * 0.045
	caption.text = SUBJECTS[file]
	studio.render_target_update_mode = SubViewport.UPDATE_ONCE
	await RenderingServer.frame_post_draw
	var tile := studio.get_texture().get_image()
	tile.convert(Image.FORMAT_RGBA8)
	var index := SUBJECTS.keys().find(file)
	sheet.blit_rect(tile, Rect2i(Vector2i.ZERO, TILE), Vector2i(index % 4, index >> 2) * TILE)
	rendered += 1

func inspect_model(row: Dictionary, render: bool) -> bool:
	var path: String = "res://" + row.path
	if row.terms != "CC0-1.0" or FileAccess.get_sha256(path) != row.sha256:
		return false
	var doc := GLTFDocument.new()
	var state := GLTFState.new()
	if doc.append_from_file(path, state) != OK:
		return false
	var scene := doc.generate_scene(state) as Node3D
	if scene == null:
		return false
	studio.add_child(scene)
	var parts := scene.find_children("*", "MeshInstance3D", true, false)
	var bounds := AABB()
	var triangles := 0
	var surfaces := 0
	for part: MeshInstance3D in parts:
		if part.mesh == null:
			scene.free()
			return false
		var box := part.global_transform * part.get_aabb()
		bounds = box if surfaces == 0 else bounds.merge(box)
		triangles += part.mesh.get_faces().size() / 3
		surfaces += part.mesh.get_surface_count()
	var clips := 0
	for player: AnimationPlayer in scene.find_children("*", "AnimationPlayer", true, false):
		player.stop()
		player.active = false
		for clip in player.get_animation_list():
			var animation := player.get_animation(clip)
			if clip != "RESET" and animation.length > 0 and animation.get_track_count() > 0:
				clips += 1
	print("SOURCE ", row.source, " meshes=", parts.size(), " surfaces=", surfaces,
		" triangles=", triangles, " clips=", clips, " bounds=", bounds)
	if render and path.get_file() in SUBJECTS:
		await capture(path.get_file(), bounds)
	scene.free()
	# Three existing weapon files have shorter local names. Use the upstream identity.
	return triangles > 0 and bounds.has_volume() and bounds.is_finite() \
		and clips == state.json.get("animations", []).size() and (clips > 0) == row.source.contains("Animated")

func run(render: bool) -> void:
	if render:
		setup_studio()
	else:
		root.add_child(studio)
		studio.add_child(camera)
		studio.add_child(caption)
	var catalog: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(CATALOG))
	var seen := {}
	var ok := true
	for package: Dictionary in catalog.packages:
		for path: String in package.notices:
			if FileAccess.get_sha256("res://" + path) != package.notices[path]:
				push_error("Changed notice " + path)
				ok = false
		for row: Dictionary in package.models:
			if seen.has(row.path) or not await inspect_model(row, render):
				push_error("Invalid Clyoan source " + row.path)
				ok = false
			seen[row.path] = true
	if render and ok and rendered == SUBJECTS.size():
		var data := sheet.save_jpg_to_buffer(0.94)
		if data.is_empty() or data.size() > 1536 * 1024:
			ok = false
		else:
			var file := FileAccess.open(output.path_join("clyoan.jpg"), FileAccess.WRITE)
			ok = file != null and file.store_buffer(data)
	studio.free()
	if ok and seen.size() == 38 and (not render or rendered == SUBJECTS.size()):
		print("CLYOAN PASS models=", seen.size(), " rendered=", rendered)
		quit(0)
	else:
		quit(1)
