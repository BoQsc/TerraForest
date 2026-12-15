# SPDX-License-Identifier: 0BSD
extends RefCounted
## Nested checks may run from a headless coordinator, a pack or a temporary project.
## Every Windows check gets its own private desktop, even inside a headless check.

static func _command(args:PackedStringArray) -> PackedStringArray:
	var engine := OS.get_executable_path()
	var headless := false
	for flag in args:
		if flag in ["--", "++"]:
			break
		if flag == "--display-driver":
			headless = false
			break
		if flag == "--headless":
			headless = true
	var runner := OS.get_environment("TF_CHECK_RUNNER")
	# Manual source preparation can still run the headless importer without Python.
	if OS.get_name() != "Windows" or (headless and runner.is_empty()):
		return PackedStringArray([engine]) + args
	var python := OS.get_environment("TF_CHECK_PYTHON")
	if runner.is_empty():
		runner = ProjectSettings.globalize_path("res://tools/godot_process.py")
	if not runner.is_absolute_path() or not FileAccess.file_exists(runner):
		push_error("Missing protected Godot runner. Start the check from tools/run_godot_check.py.")
		return PackedStringArray()
	if python.is_empty():
		python = "python.exe"
	return PackedStringArray([python, "-B", runner, "--child", engine]) + args

static func start(args:PackedStringArray) -> int:
	var command := _command(args)
	if command.is_empty():
		return -1
	return OS.create_process(command[0], command.slice(1), false)

static func execute(args:PackedStringArray, output:Array) -> int:
	var command := _command(args)
	if command.is_empty():
		return -1
	return OS.execute(command[0], command.slice(1), output, true, false)
