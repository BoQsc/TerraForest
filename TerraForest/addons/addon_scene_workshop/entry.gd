# SPDX-License-Identifier: 0BSD
extends "res://addons/tf_authoring/authoring_session.gd"
## Independent proof tool. The inherited native document, UI factory and state
## are real definitions; no host ID branch or separate API member list.

func create_panel() -> Control:
	var panel := super.create_panel()
	if panel!=null:
		panel.ready.connect(_libraries_ready.bind(panel),CONNECT_ONE_SHOT)
	return panel

func _libraries_ready(panel: Control) -> void:
	# The authoring host can move an existing view into a newly created tab.
	panel.tree_entered.connect(_bind_libraries.bind(panel))
	_bind_libraries(panel)

func _bind_libraries(panel: Control) -> void:
	# Subscriptions belong to the view. Closed workspaces retain no callbacks.
	var refresh := _refresh_libraries.bind(panel)
	catalog_changed.connect(refresh)
	panel.tree_exiting.connect(func():
		if catalog_changed.is_connected(refresh):
			catalog_changed.disconnect(refresh)
	,CONNECT_ONE_SHOT)
	_refresh_libraries(panel)

func _refresh_libraries(panel: Control) -> void:
	var context: RefCounted = _scope.get_ref() if _scope!=null else null
	var row: Node = panel.source_picker.get_parent()
	for child in row.get_children():
		if child.has_meta("editor_library"):
			row.remove_child(child)
			child.queue_free()
	if context==null or context.cancelled:
		return
	for provider in context.entries("editor.library"):
		var library: Variant = provider.get("value")
		if library is Object and library.has_method("create_browser"):
			var browser: Control = library.create_browser(panel)
			if browser!=null:
				browser.set_meta("editor_library",provider.id)
				row.add_child(browser)
