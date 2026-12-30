# SPDX-License-Identifier: 0BSD
extends SceneTree
## The runtime consumes only the seven approved 512 px mip chains and small icons.
const Pack = preload("res://addons/structures/textures/town_and_yard/catalog.gd")
const SOURCE := "res://reviews/block_materials/town_and_yard/"

func _initialize() -> void:
	root.set_flag(Window.FLAG_NO_FOCUS, true)
	if not OS.get_cmdline_user_args().has("--temporary"):
		quit(2)
		return
	for path in ["res://tests/bake_town_yard.gd", Pack.ROOT + "catalog.gd"]:
		if not FileAccess.file_exists(path + ".uid"):
			FileAccess.open(path + ".uid", FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	if not bake():
		push_error("Town & Yard approval, bake or layer verification failed")
		quit(1)
		return
	print("TOWN_YARD_BAKE verified")
	quit()

func bundle(path: String, images: Array[Image]) -> bool:
	var texture := Resource.new()
	texture.set_meta("ids", PackedStringArray(Pack.IDS))
	texture.set_meta("images", images)
	if not FileAccess.file_exists(path):
		if ResourceSaver.save(texture, path, ResourceSaver.FLAG_COMPRESS) != OK:
			return false
	var restored: Resource = ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE)
	if restored == null or restored.get_meta("ids") != PackedStringArray(Pack.IDS):
		return false
	var saved: Array = restored.get_meta("images")
	if saved.size() != images.size():
		return false
	for i in images.size():
		if saved[i].get_data() != images[i].get_data():
			return false
	return true

func bake() -> bool:
	var record: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + "approval.json"))
	var source: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SOURCE + "pack.json"))
	if record.reviewed_catalogue_sha256 != FileAccess.get_sha256(SOURCE + "pack.json") or record.approved.size() != Pack.IDS.size():
		return false
	var images: Array[Image] = []
	var icons: Array[Image] = []
	var provenance := {"license": "CC0-1.0", "creator": source.creator, "source": SOURCE,
		"approval": FileAccess.get_sha256(SOURCE + "approval.json"), "layers": []}
	for i in Pack.IDS.size():
		var entry: Dictionary = record.approved[i]
		var key: String = Pack.IDS[i]
		var desc: Dictionary = source.textures[key]
		if entry.id != key or desc.name != Pack.NAMES[i] or entry.sha256 != FileAccess.get_sha256(SOURCE + desc.file):
			return false
		var art := Image.new()
		if art.load_png_from_buffer(FileAccess.get_file_as_bytes(SOURCE + desc.file)) != OK:
			return false
		var r: Array = desc.region
		var tile := art.get_region(Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3])))
		tile.convert(Image.FORMAT_RGB8)
		tile.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		if tile.generate_mipmaps() != OK:
			return false
		var layer := Image.create_from_data(512, 512, true, Image.FORMAT_RGB8, tile.get_data().slice(tile.get_mipmap_offset(1)))
		var icon := Image.create_from_data(32, 32, true, Image.FORMAT_RGB8, tile.get_data().slice(tile.get_mipmap_offset(5)))
		images.append(layer)
		icons.append(icon)
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		hash.update(layer.get_data())
		provenance.layers.append({"id": key, "appearance": Pack.FIRST + i, "source_png": desc.file,
			"source_sha256": entry.sha256, "region": r, "rgb8_mips_sha256": hash.finish().hex_encode()})
	if not bundle(Pack.BUNDLE, images) or not bundle(Pack.ICONS, icons):
		return false
	provenance.surfaces_sha256 = FileAccess.get_sha256(Pack.BUNDLE)
	provenance.icons_sha256 = FileAccess.get_sha256(Pack.ICONS)
	var path := Pack.ROOT + "provenance.json"
	var content := JSON.stringify(provenance, "  ") + "\n"
	if not FileAccess.file_exists(path):
		FileAccess.open(path, FileAccess.WRITE).store_string(content)
	return FileAccess.get_file_as_string(path) == content
