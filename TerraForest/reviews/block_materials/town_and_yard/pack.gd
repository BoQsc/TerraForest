# SPDX-License-Identifier: 0BSD
extends RefCounted
## Standalone four-layer banks for a caller-owned NativeBlockWorld.
## No registration, global settings, world file or save data.

const ID := "town_and_yard"
const BANKS := {
	"yard": ["fieldstone", "tarred_pine", "granite_setts", "corrugated_iron"],
	"town": ["kiln_tile", "oak_parquet", "linoleum", "tread_plate"],
}

func identity(bank: String) -> String:
	return ID + ".v1." + bank if BANKS.has(bank) else ""

func load_layers(bank: String) -> Array[Image]:
	if not BANKS.has(bank):
		return []
	var folder: String = get_script().resource_path.get_base_dir()
	var data = JSON.parse_string(FileAccess.get_file_as_string(folder.path_join("pack.json")))
	if not data is Dictionary or data.get("id") != ID or data.get("version") != 1:
		return []
	if data.get("banks", {}).get(bank) != BANKS[bank] or data.get("layer_size") != 1024:
		return []
	var layers: Array[Image] = []
	for key: String in BANKS[bank]:
		var entry: Dictionary = data.get("textures", {}).get(key, {})
		var path := "tiles/" + key + ".png"
		var region: Array = entry.get("region", [])
		if entry.get("file") != path or region.size() != 4:
			return []
		var bytes := FileAccess.get_file_as_bytes(folder.path_join(path))
		var hash := HashingContext.new()
		hash.start(HashingContext.HASH_SHA256)
		if bytes.is_empty() or hash.update(bytes) != OK or hash.finish().hex_encode() != entry.get("sha256"):
			return []
		var source := Image.new()
		if source.load_png_from_buffer(bytes) != OK or source.get_size() != Vector2i(1254, 1254):
			return []
		if source.detect_alpha() != Image.ALPHA_NONE:
			return []
		var rect := Rect2i(int(region[0]), int(region[1]), int(region[2]), int(region[3]))
		if not rect.has_area() or not Rect2i(Vector2i.ZERO, source.get_size()).encloses(rect):
			return []
		var tile := source.get_region(rect)
		tile.convert(Image.FORMAT_RGB8)
		tile.resize(1024, 1024, Image.INTERPOLATE_LANCZOS)
		layers.append(tile)
	return layers

func activate(blocks: Node3D, bank: String) -> bool:
	if not is_instance_valid(blocks) or not blocks.has_method("set_texture_layers"):
		return false
	var layers := load_layers(bank)
	return layers.size() == 4 and blocks.set_texture_layers(identity(bank), layers)
