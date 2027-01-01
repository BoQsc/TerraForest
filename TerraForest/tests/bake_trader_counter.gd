# SPDX-License-Identifier: 0BSD
extends SceneTree
## Offline specialist bake for the two published UI keys. No project import needed.
const DIR := "res://addons/player_runtime/counter_art/"
const PAGES := {"items": Vector2i(448,448), "print": Vector2i(600,640), "contours": Vector2i(360,540)}

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var start := args.find("--counter-inputs")
	if start < 0 or args.size() < start + 4:
		printerr("Run authoring/trader_counter/bake.py with the original sheet.")
		quit(1)
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	PortableCompressedTexture2D.set_keep_all_compressed_buffers(true)
	for page: String in PAGES:
		start += 1
		var art := Image.load_from_file(args[start])
		if not art or art.get_size() != PAGES[page] or art.get_format() != Image.FORMAT_RGBA8:
			quit(1)
			return
		var tex := PortableCompressedTexture2D.new()
		tex.create_from_image(art, PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
		var path := DIR + page + ".res"
		if ResourceSaver.save(tex, path, ResourceSaver.FLAG_COMPRESS) != OK:
			quit(1)
			return
		var copy := ResourceLoader.load(path, "", ResourceLoader.CACHE_MODE_IGNORE) as Texture2D
		var reopened := copy.get_image() if copy else null
		if not reopened or reopened.get_data() != art.get_data():
			printerr("Counter texture changed on disk ", page)
			quit(1)
			return
		print(page, " ", FileAccess.get_sha256(path))
	for source in ["tests/bake_trader_counter.gd","addons/player_runtime/trader_counter_art.gd","addons/player_runtime/trader_counter.gd"]:
		var uid: String = "res://" + source + ".uid"
		if not FileAccess.file_exists(uid):
			FileAccess.open(uid, FileAccess.WRITE).store_line(ResourceUID.id_to_text(ResourceUID.create_id()))
	print("COUNTER ART verified")
	quit()
