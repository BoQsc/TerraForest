# SPDX-License-Identifier: 0BSD
extends Node
## First autoload. Only a source game can prepare its own imports. An exported
## game already has them, and editor, script and test processes own their setup.
const CheckProcess = preload("res://addons/world_runtime/check_process.gd")
const INDEXES := ["uid_cache.bin", "global_script_class_cache.cfg", "extension_list.cfg"]
const RECEIPT := ".godot/terraforest_imports.sha256"
const LOG := ".godot/terraforest_import.log"
const RESTART := "TERRAFOREST_IMPORT_RESTART"
const NON_RESOURCES := [
	"log", "md", "py", "pyc", "pyw", "cpp", "hpp", "h", "dll", "exe",
	"cmd", "ps1", "lib", "so", "bak", "tmp",
]

var root := ProjectSettings.globalize_path("res://").simplify_path()
var pending: PackedScene
var worker: Thread
var status: Label
var retry: Button
var before: Dictionary
var restarted := false
var checking := false

func _init() -> void:
	var args := OS.get_cmdline_args()
	checking = OS.has_environment("TF_CHECK_RUNNER") and "--check-source-imports" in OS.get_cmdline_user_args()
	if not OS.has_feature("editor") or Engine.is_editor_hint() or Engine.is_embedded_in_editor():
		return
	if not FileAccess.file_exists("res://project.godot") or FileAccess.file_exists("res://project.binary"):
		return
	if not checking and (DisplayServer.get_name() == "headless" or OS.has_environment("TF_CHECK_RUNNER")):
		return
	if "--script" in args or "-s" in args or "--local-test-client" in OS.get_cmdline_user_args():
		return
	# Multiplayer.cmd deliberately shares another revision's import directory.
	if root.ends_with("/.build/pushed_play") or DirAccess.open(root).is_link(".godot"):
		return
	restarted = OS.get_environment(RESTART) == root
	OS.unset_environment(RESTART)
	var started := Time.get_ticks_msec()
	before = snapshot(root)
	if current(root, before):
		print("SOURCE_IMPORT current ms=", Time.get_ticks_msec() - started)
		before = {}
		return
	# Godot has selected the startup scene but has not loaded its dependencies
	# yet. Substitute an empty scene for this process only. In particular, do
	# not let --continue-last start loading a world with the old indexes.
	var scene: String = ProjectSettings.get_setting("application/run/main_scene")
	for arg in args:
		if arg.get_extension().to_lower() in ["tscn", "scn"]:
			scene = ProjectSettings.localize_path(arg) if arg.is_absolute_path() else "res://" + arg
			break
	var placeholder := Node.new()
	placeholder.name = "PreparingSource"
	pending = PackedScene.new()
	pending.pack(placeholder)
	placeholder.free()
	pending.take_over_path(scene)

func _ready() -> void:
	if pending == null:
		return
	Engine.max_fps = 60
	var center := CenterContainer.new()
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var column := VBoxContainer.new()
	column.custom_minimum_size.x = 800
	column.add_theme_constant_override("separation", 20)
	center.add_child(column)
	status = Label.new()
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status.add_theme_font_size_override("font_size", 22)
	column.add_child(status)
	retry = Button.new()
	retry.text = "Retry"
	retry.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	retry.custom_minimum_size = Vector2(180, 44)
	retry.pressed.connect(_start)
	column.add_child(retry)
	if restarted:
		_failed("The project changed again after import. Finish editing the files and retry.")
	else:
		_start()

func _start() -> void:
	if worker != null:
		return
	retry.hide()
	status.text = "Preparing TerraForest assets…"
	worker = Thread.new()
	if worker.start(_prepare) != OK:
		worker = null
		_failed("Could not start the asset check.")
		return
	while worker.is_alive():
		await get_tree().process_frame
	var error: String = worker.wait_to_finish()
	worker = null
	if not error.is_empty():
		_failed(error)
		return
	# The engine loaded UID, script-class and extension indexes before autoloads.
	# Reopen once so all three are current, keeping Steam's continue request.
	var args := restart_arguments(root)
	if checking:
		# The protected driver owns the next process in unattended checks.
		print("SOURCE_IMPORT prepared continue_last=", "--continue-last" in args)
	else:
		OS.set_environment(RESTART, root)
		OS.set_restart_on_exit(true, args)
	get_tree().quit()

func _exit_tree() -> void:
	if worker != null:
		worker.wait_to_finish()

func _failed(message: String) -> void:
	status.text = "TerraForest could not prepare the project.\n" + message
	push_error(message)
	retry.show()
	if checking:
		get_tree().quit(1)

static func restart_arguments(folder: String) -> PackedStringArray:
	# Godot consumes some flags (including --path) before get_cmdline_args.
	# Use the original Windows arguments when the extension is already indexed.
	if ClassDB.class_exists("NativeWorldArchive"):
		var native = ClassDB.instantiate("NativeWorldArchive")
		if native.has_method("process_arguments"):
			var original: PackedStringArray = native.process_arguments()
			if not original.is_empty():
				return with_project_path(folder, original.slice(1))
	return with_project_path(folder, OS.get_cmdline_args() + PackedStringArray(["--"]) + OS.get_cmdline_user_args())

static func with_project_path(folder: String, args: PackedStringArray) -> PackedStringArray:
	for i in args.size():
		if args[i] in ["--", "++"]:
			break
		if args[i] == "--path" and i + 1 < args.size():
			args[i + 1] = folder
			return args
	return PackedStringArray(["--path", folder]) + args

func _prepare() -> String:
	var lock := TCPServer.new()
	if lock.listen(16000 + posmod(root.to_lower().hash(), 16000), "127.0.0.1") != OK:
		return "Another import may be running. Wait for it to finish and retry."
	if DirAccess.make_dir_recursive_absolute(root.path_join(".godot")) != OK:
		return "The project cache is not writable."
	var start := before if not before.is_empty() and not restarted else snapshot(root)
	before = {}
	if start.is_empty():
		return "Could not read the project files."
	if current(root, start):
		return ""
	var log_path := root.path_join(LOG)
	# A failed reimport can update Godot's source checksum while leaving the
	# previous output in place. A second --import can then report no errors.
	# Preserve the original diagnosis until the source or cache changes.
	if receipt_text(root) == "failed " + start.fingerprint:
		return "Fix the failed import before retrying. See " + log_path
	var log_file := FileAccess.open(log_path, FileAccess.WRITE)
	if log_file == null:
		return "Cannot write " + log_path
	log_file.close()
	var output: Array = []
	var code := CheckProcess.execute(["--headless", "--path", root, "--log-file", log_path, "--import"], output)
	var log_text := FileAccess.get_file_as_string(log_path)
	var recipes := PackedStringArray()
	var after := snapshot(root, recipes)
	if not import_succeeded(code, log_text, output):
		if code == OK and not after.is_empty() and after.inputs == start.inputs and not log_text.is_empty():
			save_receipt(root, "failed " + after.fingerprint)
		return "Godot import failed. See " + log_path
	if after.is_empty() or after.inputs != start.inputs:
		return "Source files changed during import. Finish editing the files and retry."
	if not after.complete:
		return "Missing Godot import indexes. See " + log_path
	for file in recipes:
		if FileAccess.file_exists(file.trim_suffix(".import")) and not valid_recipe(file):
			return "Missing or invalid import for " + file.get_file().trim_suffix(".import") + ". See " + log_path
	if not save_receipt(root, after.fingerprint):
		return "Cannot save the import check."
	return ""

static func import_succeeded(code: int, log_text: String, output: Array) -> bool:
	# The editor may report an importer or script error but still exit with 0.
	return code == OK and not log_text.is_empty() and "ERROR:" not in log_text and "ERROR:" not in "\n".join(output)

static func valid_recipe(file: String) -> bool:
	var config := ConfigFile.new()
	if config.load(file) != OK or not config.get_value("remap", "valid", true):
		return false
	var importer: String = config.get_value("remap", "importer", "")
	if importer.is_empty():
		return false
	if importer in ["keep", "skip"]:
		return true
	for destination: String in config.get_value("deps", "dest_files", []):
		if not FileAccess.file_exists(destination) or FileAccess.get_size(destination) <= 0:
			return false
	return true

static func save_receipt(folder: String, value: String) -> bool:
	var receipt := FileAccess.open(folder.path_join(RECEIPT), FileAccess.WRITE)
	if receipt == null:
		return false
	receipt.store_string(value)
	receipt.close()
	return receipt_text(folder) == value

static func receipt_text(folder: String) -> String:
	var path := folder.path_join(RECEIPT)
	return FileAccess.get_file_as_string(path) if FileAccess.file_exists(path) else ""

static func current(folder: String, state: Dictionary) -> bool:
	return not state.is_empty() and state.complete and receipt_text(folder) == state.fingerprint

static func snapshot(folder: String, recipes := PackedStringArray()) -> Dictionary:
	var inputs := PackedStringArray([Engine.get_version_info().string])
	var outputs := PackedStringArray()
	var directories: Array[String] = [folder]
	var imported := folder.path_join(".godot/imported")
	var complete := DirAccess.dir_exists_absolute(imported)
	if complete:
		directories.append(imported)
	while not directories.is_empty():
		var path: String = directories.pop_back()
		var dir := DirAccess.open(path)
		if dir == null or dir.list_dir_begin() != OK:
			return {}
		while true:
			var name := dir.get_next()
			if name.is_empty():
				break
			if name.begins_with(".") or name == "__pycache__":
				continue
			var file := path.path_join(name)
			if dir.current_is_dir():
				if not dir.is_link(name) and not FileAccess.file_exists(file.path_join(".gdignore")) \
						and not FileAccess.file_exists(file.path_join("project.godot")):
					directories.append(file)
				continue
			if name.get_extension().to_lower() in NON_RESOURCES:
				continue
			var stamp := "%s|%d|%d" % [file, FileAccess.get_modified_time(file), FileAccess.get_size(file)]
			# The editor may legitimately produce sidecars and compiled assets
			# during import. It must not bless a concurrent edit to their sources.
			if path == imported or name.ends_with(".import") or name.ends_with(".uid"):
				outputs.append(stamp)
				if name.ends_with(".import"):
					recipes.append(file)
			else:
				inputs.append(stamp)
		dir.list_dir_end()
	for index: String in INDEXES:
		var file := folder.path_join(".godot").path_join(index)
		if not FileAccess.file_exists(file) or FileAccess.get_size(file) <= 0:
			complete = false
		else:
			outputs.append(index + FileAccess.get_sha256(file))
	inputs.sort()
	outputs.sort()
	var source := "\n".join(inputs).sha256_text()
	return {"inputs": source, "complete": complete, "fingerprint": (source + "\n".join(outputs)).sha256_text()}
