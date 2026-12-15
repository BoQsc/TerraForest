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
var gameplay_signature := ""
# A cheap preflight for the core shared game. Admission still verifies the full
# world, installed providers, dependencies, physics settings and content.
const SESSION_SCRIPTS := [
	"addon_game_session/session_service.gd", "addon_game_session/player_bridge.gd",
	"addon_game_session/world_activity.gd", "addon_game_session/server_chat.gd",
	"addon_network_peer/network_peer.gd", "addon_network_peer/wire.gd",
	"addon_coop_gameplay/gameplay_domain.gd", "addon_coop_gameplay/world_source.gd",
	"addon_coop_gameplay/inventory_source.gd", "addon_coop_gameplay/construction_actions.gd",
	"world_runtime/world_services.gd", "player_runtime/player_driver.gd",
	"player_runtime/world_attack.gd", "player_runtime/item_catalog.gd",
	"player_runtime/world_item_use.gd", "tf_vehicles/vehicle_client.gd",
	"tf_vehicles/vehicle_placement.gd", "tf_vehicles/vehicle_radial.gd",
]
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
	_publish.call_deferred(snapshot, signature(hashes), session_scripts())

static func session_scripts() -> String:
	var hashes := PackedStringArray()
	for file: String in SESSION_SCRIPTS:
		var path := "res://addons/" + file
		if not FileAccess.file_exists(path):return ""
		var digest := FileAccess.get_sha256(path)
		if digest.length() != 64:return ""
		hashes.append(digest)
	return "".join(hashes).sha256_text()

static func local_tag() -> String:
	var tree := Engine.get_main_loop() as SceneTree
	var build := tree.root.get_node_or_null("BuildIdentity") if tree != null else null
	if build == null or not build.complete:return ""
	var native: String = build.native_signature.hex_encode().left(16)
	var scripts: String = build.gameplay_signature.left(16)
	return native + "/" + scripts if not native.is_empty() or not scripts.is_empty() else ""

static func valid_tag(tag: Variant) -> bool:
	if not tag is String or tag.length() > 33:return false
	var parts: PackedStringArray = tag.split("/")
	if parts.size() != 2 or tag == "/":return false
	for part: String in parts:
		if not part.is_empty() and (part.length() != 16 or not part.is_valid_hex_number(false) or part.begins_with("-") or part.begins_with("+")):return false
	return true

static func compare_tags(local: String, remote: String) -> String:
	if not valid_tag(local) or not valid_tag(remote):return "Unknown"
	var a := local.split("/")
	var b := remote.split("/")
	if a[0] != "" and b[0] != "" and a[0] != b[0]:return "Libraries differ"
	if a[1] != "" and b[1] != "" and a[1] != b[1]:return "Scripts differ"
	return "Core matches" if a == b and a[0] != "" and a[1] != "" else "Partial check"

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

func _publish(snapshot: String, libraries := PackedByteArray(), scripts := "") -> void:
	revision = snapshot
	native_signature = libraries
	gameplay_signature = scripts
	complete = true
	resolved.emit(snapshot)

func _exit_tree() -> void:
	if _worker != null and _worker.is_started():
		_worker.wait_to_finish()
