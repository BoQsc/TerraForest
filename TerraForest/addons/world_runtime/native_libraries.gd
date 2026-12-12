# SPDX-License-Identifier: 0BSD
extends RefCounted

## Match the active debug/release and platform feature set in each loaded descriptor.
static func selected_path(path: String) -> String:
	var config := ConfigFile.new()
	if config.load(path) != OK or not config.has_section("libraries"):
		return ""
	var selected := ""
	var specificity := -1
	for features: String in config.get_section_keys("libraries"):
		var tags := features.split(".")
		var matches := true
		for tag: String in tags:
			matches = OS.has_feature(tag) and matches
		if matches and tags.size() > specificity:
			selected = str(config.get_value("libraries", features))
			specificity = tags.size()
	if not selected.is_empty() and not selected.is_absolute_path():
		selected = path.get_base_dir().path_join(selected)
	return selected

static func launch_hashes(extensions: PackedStringArray, folder := "") -> Dictionary:
	var hashes := {}
	for descriptor in extensions:
		var path := selected_path(descriptor)
		if not folder.is_empty() and path.begins_with("res://"):
			# Pack-only installs retain addons/... and executable exports can flatten the DLLs.
			path = folder.path_join(path.trim_prefix("res://"))
			if not FileAccess.file_exists(path):
				path = folder.path_join(path.get_file())
		var digest := FileAccess.get_sha256(path) if not path.is_empty() and FileAccess.file_exists(path) else ""
		hashes[descriptor.get_file()] = digest if digest.length() == 64 else "UNKNOWN"
	return hashes
