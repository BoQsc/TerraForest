# SPDX-License-Identifier: 0BSD
@tool
extends Node
## One immutable launch snapshot, shared across world changes and returns to the browser.
signal resolved(value: String)
const PACK_PATH := "res://terraforest.revision"
const UNKNOWN := "UNKNOWN"
const NativeLibraries = preload("native_libraries.gd")
var revision := UNKNOWN
var native_signature := PackedByteArray()
var complete := false
var _worker: Thread

static func _git(root: String, args: PackedStringArray) -> String:
	var output := []
	var command := PackedStringArray(["--no-optional-locks", "-C", root]) + args
	if OS.execute("git", command, output, true, false) != 0:
		return ""
	return "".join(output).strip_edges()

static func validate(value: String) -> String:
	# Keep the committer's UTC offset in new stamps and accept older date-only packs.
	var timestamp := "[0-9]{4}-[0-9]{2}-[0-9]{2}(T([01][0-9]|2[0-3]):[0-5][0-9]:[0-5][0-9][+-][0-9]{2}:[0-5][0-9])?"
	var pattern := RegEx.create_from_string("^[0-9a-f]{40}([0-9a-f]{24})? " + timestamp + " (clean|modified)$")
	return value if pattern.search(value) != null else UNKNOWN

static func from_git(commit: String, status: String) -> String:
	# Porcelain v2 reports the HEAD used by status. Reject a concurrent checkout/commit.
	var rows := status.split("\n", false)
	if rows.is_empty() or rows[0].strip_edges() != "# branch.oid " + commit.get_slice(" ", 0):
		return UNKNOWN
	for row in rows:
		if not row.begins_with("# "):
			return validate(commit + " modified")
	return validate(commit + " clean")

static func source_revision(root: String) -> String:
	# A standalone source zip unpacked inside an unrelated repository has no identity.
	var project := root.simplify_path().trim_suffix("/")
	var local := project.path_join(".git")
	var parent := project.get_base_dir().path_join(".git")
	if not (DirAccess.dir_exists_absolute(local) or FileAccess.file_exists(local)
			or DirAccess.dir_exists_absolute(parent) or FileAccess.file_exists(parent)):
		return UNKNOWN
	if _git(project, ["ls-files", "--error-unmatch", "--", "project.godot"]) != "project.godot":
		return UNKNOWN
	var commit := _git(project, ["log", "-1", "--format=%H %cI"])
	if commit.is_empty():
		return UNKNOWN
	return from_git(commit, _git(project, ["status", "--porcelain=v2", "--branch", "--no-ahead-behind",
		"--untracked-files=normal", "--ignore-submodules=none"]))

func _ready() -> void:
	if not Engine.is_editor_hint() and DisplayServer.get_name() != "headless":
		start()

func start() -> void:
	if _worker != null:
		return
	_worker = Thread.new()
	# The editor executable can also run a PCK. Never borrow Git data from its working directory.
	var source := OS.has_feature("editor") and FileAccess.file_exists("res://project.godot") and not FileAccess.file_exists("res://project.binary")
	var root := ProjectSettings.globalize_path("res://") if source else ""
	var native_folder := ""
	if not source:
		var prefix: PackedStringArray = load("res://demo/world_launch.gd").engine_prefix()
		native_folder = prefix[1].get_base_dir() if prefix.size() == 2 and prefix[0] == "--main-pack" else OS.get_executable_path().get_base_dir()
	var collect := _collect.bind(root, native_folder, GDExtensionManager.get_loaded_extensions())
	if _worker.start(collect, Thread.PRIORITY_LOW) != OK:
		push_warning("Build metadata unavailable")
		_publish(UNKNOWN)

func _collect(root: String, native_folder: String, extensions: PackedStringArray) -> void:
	var snapshot := source_revision(root) if not root.is_empty() else packed_revision(PACK_PATH)
	var hashes := NativeLibraries.launch_hashes(extensions, native_folder)
	print("TerraForest build: ", snapshot, "  native_sha256=", JSON.stringify(hashes))
	_publish.call_deferred(snapshot, signature(hashes))

## Same multiset as the native portion of the final physics comparison.
## Reuse launch I/O. Missing evidence leaves the full admission check in charge.
static func signature(hashes: Dictionary) -> PackedByteArray:
	var digests := PackedStringArray()
	for digest: String in hashes.values():
		if digest.length() != 64 or not digest.is_valid_hex_number(false):
			return PackedByteArray()
		digests.append(digest)
	digests.sort()
	return "".join(digests).sha256_buffer() if not digests.is_empty() else PackedByteArray()

static func packed_revision(path: String) -> String:
	return validate(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else UNKNOWN

func _publish(snapshot: String, libraries := PackedByteArray()) -> void:
	revision = snapshot
	native_signature = libraries
	complete = true
	resolved.emit(snapshot)

func _exit_tree() -> void:
	if _worker != null and _worker.is_started():
		_worker.wait_to_finish()
