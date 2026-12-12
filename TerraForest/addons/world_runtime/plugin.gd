# SPDX-License-Identifier: 0BSD
@tool
extends EditorPlugin

class RevisionExport extends EditorExportPlugin:
	const Identity = preload("build_identity.gd")
	var revision := ""

	func _get_name() -> String:
		return "TerraForestBuildIdentity"

	func _export_begin(_features: PackedStringArray, _debug: bool, _path: String, _flags: int) -> void:
		revision = Identity.source_revision(ProjectSettings.globalize_path("res://"))
		# Virtual file only. An export must never leave a stamp in the checkout.
		add_file(Identity.PACK_PATH, revision.to_utf8_buffer(), false)

	func _export_end() -> void:
		if revision != Identity.UNKNOWN and revision != Identity.source_revision(ProjectSettings.globalize_path("res://")):
			get_export_platform().add_message(EditorExportPlatform.EXPORT_MESSAGE_ERROR, "Build identity",
				"Git revision or modification status changed during export. Export again from stable sources.")

var exporter := RevisionExport.new()

func _enter_tree() -> void:
	add_export_plugin(exporter)

func _exit_tree() -> void:
	remove_export_plugin(exporter)
