# SPDX-License-Identifier: 0BSD
extends SceneTree
const State = preload("res://addons/tf_runtime/api/state_provider.gd")
const Store = preload("res://addons/tf_runtime/engine/save_store.gd")
const World = preload("res://addons/tf_runtime/engine/world_context.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
var failures := 0
var checks := 0

class Counter extends State:
	var payload := PackedByteArray([7, 0, 255, 9])
	var reject := false
	var busy := false
	var captures := 0
	func quiesce() -> bool: return not busy
	func capture_state() -> PackedByteArray:
		captures += 1
		return payload
	func validate_state(value: PackedByteArray, version: int) -> bool: return not reject and version == 1 and value.size() == 4
	func restore_state(value: PackedByteArray, version: int) -> bool:
		if not validate_state(value, version): return false
		payload = value; return true

class Legacy extends RefCounted:
	var payload := PackedByteArray([1, 2])
	var captures := 0
	func capture() -> PackedByteArray:
		captures += 1
		return payload
	func validate_snapshot(value: PackedByteArray) -> bool: return value.size() == 2
	func restore(value: PackedByteArray) -> bool:
		if not validate_snapshot(value): return false
		payload = value; return true

func check(value: bool, label: String) -> void:
	checks += 1; print("PASS " if value else "FAIL ", label)
	if not value: failures += 1

func _initialize() -> void:
	var stage := ""; var path := ""
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--state-stage="): stage = argument.trim_prefix("--state-stage=")
		if argument.begins_with("--state-file="): path = argument.trim_prefix("--state-file=")
	if stage.is_empty(): run.call_deferred()
	else: run_process.call_deferred(stage, path)

## Separate OS processes exercise the disk boundary without creating a playable
## world. The admitted launcher owns this one tiny archive under .build.
func run_process(stage: String, path: String) -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var allowed := ProjectSettings.globalize_path("res://.build/migration_p04/fresh_process/").replace("\\", "/")
	path = path.replace("\\", "/")
	if stage not in ["write", "read"] or not path.begins_with(allowed) or path.contains(".."):
		check(false, "fixture path must remain inside its admitted owner"); quit(1); return
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var provider := Counter.new("boats.state"); provider.payload = PackedByteArray([9, 8, 7, 6])
	provider.references = PackedStringArray(["fishing.state", "vehicles.fleet"])
	var key := State.section_name(provider.identity)
	if stage == "write":
		check(not FileAccess.file_exists(path), "writer never overwrites an existing fixture")
		if failures: quit(1); return
		var packet := State.encode_record(provider, provider.payload)
		var bytes: PackedByteArray = archive.encode({"terrain": PackedByteArray([42]), key: packet, "legacy_unknown": PackedByteArray([255, 3])})
		var file := FileAccess.open(path, FileAccess.WRITE)
		check(file != null and not bytes.is_empty(), "disabled package archive is ready for fresh-process restoration")
		if file != null: file.store_buffer(bytes); file.close()
	else:
		var decoded: Dictionary = archive.decode(FileAccess.get_file_as_bytes(path))
		check(decoded.get("ok", false), "fresh process validates the actual stored archive")
		if not decoded.get("ok", false): quit(1); return
		var world := World.new()
		check(world.saves.begin_restore(decoded.sections, 31) and world.saves.advance_restore(0), "missing optional package restores dormant in a fresh process")
		var dormant: Dictionary = world.saves.capture()
		check(dormant.sections[key] == decoded.sections[key] and dormant.sections.legacy_unknown == PackedByteArray([255, 3]), "fresh-process capture keeps unavailable and legacy bytes exact")
		var scope := preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "boats", 1)
		var restored := Counter.new("boats.state")
		check(scope.provide_state(restored), "newly constructed provider enters a package-owned state scope")
		var plan: Dictionary = world.saves.prepare_activation([scope])
		check(plan.ok and world.saves.commit_activation(plan) and restored.payload == provider.payload and restored.references == provider.references, "new provider restores bytes and cross-references after process restart")
		scope._revoke(); world.close()
	print("PACKAGE_SAVE_PROCESS stage=", stage, " checks=", checks, " failures=", failures)
	quit(int(failures > 0))

## Setup keeps its historical bound. The world adapter accounts for native
## and package state in a single archive, reserving terrain's own section.
static func world_capacity() -> Dictionary:
	var world := World.new()
	var store := world.saves
	var host := preload("res://addons/world_runtime/world_persistence.gd").new(store)
	var scope := preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "limits", 7)
	var owner := Counter.new("limits.state")
	var legacy := Legacy.new()
	var template := {"name": "", "capture": legacy.capture, "restore": legacy.restore,
			"validator": legacy, "empty": PackedByteArray([0, 0])}
	var limit := ClassDB.class_get_integer_constant("NativeWorldArchive", "MAX_SECTIONS") - 1
	var rows: Array[Dictionary] = []
	for index in limit:
		var row := template.duplicate()
		row.name = "assembly_%04d" % index
		rows.append(row)
	var result := {}
	result.setup = store.register_components(rows.slice(0,127)) and not store.register_components(rows.slice(127,128)) and store.providers.size()==127
	var supplied: bool = scope.provide_state(owner)
	var plan: Dictionary = store.prepare_activation([scope])
	result.active = supplied and plan.ok and store.commit_activation(plan)
	var collision := template.duplicate()
	collision.name = State.section_name(owner.identity)
	result.collision = not host.register_components([rows[127], collision]) and store.providers.size()==127
	var dormant := {"opaque_legacy": PackedByteArray([1, 2, 3])}
	result.restore = store.begin_restore(dormant, 52) and store.advance_restore(0)
	result.overflow = not host.register_components(rows.slice(127,limit-1)) and store.providers.size()==127
	result.capacity = host.register_components(rows.slice(127,limit-2)) and store.providers.size()==limit-2
	result.full = not host.register_components(rows.slice(limit-2,limit-1))
	var saved: Dictionary = store.capture()
	var data: Dictionary = saved["sections"]
	result.preserved = data.size()==limit and data.get("opaque_legacy")==dormant.opaque_legacy and data.has(collision.name)
	data["terrain"] = PackedByteArray([42])
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var bytes: PackedByteArray = archive.encode(data)
	result.reopened = not bytes.is_empty() and archive.decode(bytes).get("sections", {})==data
	scope._revoke()
	world.close()
	return result

func ownership_edges() -> void:
	var world := World.new()
	var scope := preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "limits", 1)
	var state := Counter.new("limits.state")
	var supplied: bool = scope.provide_state(state)
	var plan: Dictionary = world.saves.prepare_activation([scope])
	check(supplied and plan.ok and world.saves.commit_activation(plan), "owned state fixture enters the actual shared store")
	check(world.saves.begin_restore({}, 91) and world.saves.advance_restore(0), "owned state fixture establishes a writable epoch")
	state.identity = "limits.changed"
	check(world.saves.capture().epoch == -1, "changed provider identity cannot publish bytes under its old archive key")
	check(not world.saves.prepare_removal(["limits"]).ok, "changed provider identity cannot corrupt dormant state during removal")
	state.identity = "limits.state"
	var legacy := Legacy.new()
	var entry := {"name": State.section_name(state.identity), "capture": legacy.capture, "restore": legacy.restore, "validator": legacy, "empty": PackedByteArray([0, 0])}
	check(not world.saves.register_components([entry]), "legacy registration cannot take an active package's state key")
	scope._revoke(); world.close()
	world = World.new()
	scope = preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "limits", 2)
	scope.provide_state(state)
	var components: Array[Dictionary] = []
	for index: int in range(126):
		var component := entry.duplicate(); component.name = "legacy_%03d" % index; components.append(component)
	var registered: bool = world.saves.register_components(components)
	plan = world.saves.prepare_activation([scope])
	check(registered and plan.ok and world.saves.commit_activation(plan), "legacy and package owners retain the original 127-section fixture")
	entry.name = "last_legacy"
	check(world.saves.register_components([entry]) and world.saves.providers.size()==127,"all127 legacy components coexist with an active package state owner")
	entry.name = "one_too_many"
	check(not world.saves.register_components([entry]), "legacy registration cannot exceed its setup provider limit")
	scope._revoke(); world.close()
	world = World.new()
	scope = preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "limits", 3)
	scope.provide_state(state); plan = world.saves.prepare_activation([scope])
	check(plan.ok and world.saves.register_components([entry]), "registration can change after an activation has been prepared")
	check(not world.saves.commit_activation(plan), "an intervening registration invalidates a prepared state transaction")
	scope._revoke(); world.close()
	world = World.new()
	var dormant := {}
	var capacity := 127
	if ClassDB.class_get_integer_constant_list("NativeWorldArchive").has("MAX_SECTIONS"):
		capacity=ClassDB.class_get_integer_constant("NativeWorldArchive","MAX_SECTIONS")-1
	for index: int in range(capacity): dormant["opaque_%04d" % index] = PackedByteArray([3, 2, 1])
	check(world.saves.begin_restore(dormant, 92) and world.saves.advance_restore(0), "a full archive of unavailable state remains writable without dropping bytes")
	scope = preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages, "limits", 4)
	scope.provide_state(state)
	check(not world.saves.prepare_activation([scope]).ok, "new package state cannot exceed capacity occupied by dormant records")
	check(not world.saves.register_components([entry]), "new legacy state cannot displace dormant records to bypass capacity")
	scope._revoke(); world.close()

func capture_quiescence() -> void:
	var plain := State.new("plain.state")
	check(plain.has_method("quiesce") and plain.call("quiesce")==true,"ordinary synchronous state owners inherit ready capture without extra addon definitions")
	var world := World.new()
	var scope := preload("res://addons/tf_runtime/api/package_context.gd").new(world.packages,"capture",1)
	var ready := Counter.new("capture.ready"); var pending := Counter.new("capture.pending"); var legacy := Legacy.new()
	var entry := {"name":"legacy_capture","capture":legacy.capture,"restore":legacy.restore,"validator":legacy,"empty":legacy.payload}
	check(world.saves.register_components([entry]) and scope.provide_state(ready) and scope.provide_state(pending),"capture barrier uses real legacy and registered state owners")
	var plan: Dictionary=world.saves.prepare_activation([scope])
	check(plan.ok and world.saves.commit_activation(plan) and world.saves.begin_restore({},23) and world.saves.advance_restore(0),"capture barrier owners restore through the actual shared Save store")
	var before: Dictionary=world.saves.capture()
	var counts := [legacy.captures,ready.captures,pending.captures]
	pending.busy=true
	check(world.saves.capture().is_empty() and [legacy.captures,ready.captures,pending.captures]==counts,"one busy state owner defers the whole snapshot before any legacy or other state capture")
	var backend=preload("res://addons/volumetric_terrain/terrain_backend.gd").new()
	backend.snapshot_codec=ClassDB.instantiate("NativeWorldArchive");backend.snapshot_capture=world.saves.capture
	var generation: int=backend._capture_generation
	check(backend._capture_snapshot().is_empty() and backend._capture_generation==generation,"deferred state capture creates no fake component generation")
	check(not backend.submit({"kind":"save"}) and backend.jobs.is_empty(),"manual Save leaves its existing caller queued rather than publishing an incomplete worker job")
	# Before-fix reproduction may have admitted one in-memory job. No worker
	# was started, no path was opened, and no bytes can leave this test owner.
	backend.jobs.clear();backend._save_reserved=false
	pending.busy=false
	var drained: Dictionary=world.saves.capture()
	check(drained==before and legacy.captures==counts[0]+1 and ready.captures==counts[1]+1 and pending.captures==counts[2]+1,"drained preparation reopens capture with exact original legacy/state bytes and epoch")
	check(not backend._capture_snapshot().is_empty() and backend._capture_generation==generation+1,"drained preparation resumes the same canonical snapshot generation boundary")
	backend.snapshot_capture=Callable();scope._revoke();world.close()

func run() -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	capture_quiescence()
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var provider := Counter.new("boats.state"); provider.references = PackedStringArray(["fishing.state", "vehicles.fleet"])
	var packet := State.encode_record(provider, provider.payload)
	var decoded := State.decode_record(packet)
	check(decoded.ok and decoded.identity == provider.identity and decoded.payload == provider.payload and decoded.references == provider.references, "opaque bytes and cross-package references round-trip exactly")
	var broken := packet.duplicate(); broken.resize(broken.size() - 1)
	check(not State.decode_record(broken).ok, "truncated state rejected")
	broken = packet.duplicate(); broken.encode_u16(4, 2)
	check(not State.decode_record(broken).ok, "unsupported envelope format rejected")
	broken = packet.duplicate(); broken.encode_u32(16, 0xffffffff)
	check(not State.decode_record(broken).ok, "oversized declared payload rejected before slicing")
	var name := State.section_name(provider.identity)
	var sections := {"terrain": PackedByteArray([42]), name: packet, "unavailable_legacy": PackedByteArray([5, 6, 7])}
	var root_bytes: PackedByteArray = archive.encode(sections)
	check(not root_bytes.is_empty() and archive.decode(root_bytes).sections[name] == packet, "existing native archive carries new state without changing legacy format")
	var store := Store.new(); var legacy := Legacy.new()
	var entry := {"name": "existing", "capture": legacy.capture, "restore": legacy.restore, "validator": legacy, "empty": PackedByteArray([0, 0])}
	check(store.register_components([entry]), "legacy provider registration uses shared store")
	check(not store.register_components([entry]) and store.providers.size() == 1, "duplicate legacy registration rejects atomically")
	sections["existing"] = PackedByteArray([8, 9])
	check(store.begin_restore(sections, 19) and store.advance_restore(0) and legacy.payload == PackedByteArray([8, 9]), "legacy restore preserves its original callback and epoch")
	var captured := store.capture()
	check(captured.epoch == 19 and captured.sections[name] == packet and captured.sections.unavailable_legacy == sections.unavailable_legacy, "disabled package and unknown legacy sections survive capture unchanged")
	broken = packet.duplicate(); broken.encode_u32(8, 123)
	var future := Store.new()
	check(future.begin_restore({name: broken}, 20) and future.advance_restore(0) and future.capture().sections[name] == broken, "unavailable future payload schema remains opaque and byte-exact")
	provider.required = true; var required := State.encode_record(provider, provider.payload); provider.required = false
	var missing := Store.new()
	check(not missing.begin_restore({name: required}, 21) and missing.capture().epoch == -1, "required missing provider refuses restoration and subsequent capture")
	var invalid := Store.new()
	check(not invalid.begin_restore({name: packet.slice(0, 8)}, 22), "malformed owned envelope cannot become a writable save")
	var opaque := Store.new()
	check(opaque.begin_restore({name: PackedByteArray([1, 2])}, 22) and opaque.advance_restore(0) and opaque.capture().sections[name] == PackedByteArray([1, 2]), "unmarked legacy bytes remain opaque even when their name resembles a new state section")
	var directory := "user://package_save_%d" % OS.get_process_id()
	DirAccess.make_dir_recursive_absolute(directory)
	var code := "extends RefCounted\nconst State = preload(\"res://addons/tf_runtime/api/state_provider.gd\")\nclass Counter extends State:\n\tvar bytes = PackedByteArray([1, 2, 3, 4])\n\tvar reject = false\n\tvar activated_bytes = PackedByteArray()\n\tvar late_registration_rejected = false\n\tfunc capture_state() -> PackedByteArray: return bytes\n\tfunc validate_state(value: PackedByteArray, version: int) -> bool: return not reject and version == 1 and value.size() == 4\n\tfunc restore_state(value: PackedByteArray, version: int) -> bool:\n\t\tif not validate_state(value, version): return false\n\t\tbytes = value\n\t\treturn true\nvar state = Counter.new(\"boats.state\")\nvar context\nvar permitted = true\nfunc prepare(scope):\n\tcontext = scope\n\treturn context.provide_state(state) and context.provide(\"state.test\", \"boat\", state)\nfunc activate():\n\tif not permitted: return false\n\tstate.late_registration_rejected = not context.provide(\"late\", \"late\", self) and not context.provide_state(Counter.new(\"boats.late\"))\n\tstate.activated_bytes = state.bytes.duplicate()\n\treturn true\nfunc quiesce(): return true\nfunc deactivate(): context = null\n"
	var path := directory.path_join("entry.gd")
	var file := FileAccess.open(path, FileAccess.WRITE); file.store_string(code); file.close()
	var definition := {"schema": 2, "api": 2, "id": "boats", "version": "1.0.0", "activation": "live", "entry": "entry.gd"}
	var world := World.new()
	check(world.saves.begin_restore({name: packet}, 23) and world.saves.advance_restore(0), "fresh session loads dormant saved addon state")
	check(world.packages.stage_manifest(Manifest.normalize(definition, directory.path_join("module.json")), true).ok and world.packages.activate("boats").ok, "activation restores saved state before publishing the provider")
	var active: RefCounted = world.packages.entries("state.test")[0].value
	check(active.bytes == provider.payload, "reactivated provider receives exact earlier opaque data")
	check(active.activated_bytes == provider.payload, "entry activation observes restored state before starting its work")
	check(active.late_registration_rejected, "activation cannot add unprepared providers or unrestored state")
	check(active.references == provider.references, "saved cross-package references reach the restored provider")
	active.bytes = PackedByteArray([9, 8, 7, 6]); active.reject = true
	var revision: int = world.packages.revision
	check(not world.packages.disable("boats").ok and world.packages.is_active("boats") and world.packages.revision == revision, "failed capture keeps package active without publishing removal")
	active.reject = false
	check(world.packages.disable("boats").ok, "successful removal captures current state before releasing the instance")
	var disabled: Dictionary = world.saves.capture()
	check(State.decode_record(disabled.sections[name]).payload == PackedByteArray([9, 8, 7, 6]), "saving while disabled retains latest state")
	check(State.decode_record(disabled.sections[name]).references == provider.references, "disable preserves cross-package references after reactivation")
	# NativeWorldArchive requires String section keys; dot assignment inserts a
	# StringName in Godot. Match the production terrain worker's indexed write.
	disabled.sections["terrain"] = PackedByteArray([42])
	var disk_bytes: PackedByteArray = archive.encode(disabled.sections)
	check(not disk_bytes.is_empty(), "disabled snapshot remains encodable by the unchanged archive")
	var disk_path := directory.path_join("saved.trw")
	file = FileAccess.open(disk_path, FileAccess.WRITE); file.store_buffer(disk_bytes); file.close()
	world.close(); world = null; active = null
	var restarted := World.new()
	var from_disk: Dictionary = archive.decode(FileAccess.get_file_as_bytes(disk_path))
	var disk_ok: bool = from_disk.get("ok", false)
	var restore_ok: bool = disk_ok and restarted.saves.begin_restore(from_disk.sections, 24)
	check(disk_ok and restore_ok and restarted.saves.advance_restore(0), "new world context restores disabled data from actual archive bytes (bytes=%d decoded=%s restore=%s)" % [disk_bytes.size(), disk_ok, restore_ok])
	restarted.packages.stage_manifest(Manifest.normalize(definition, directory.path_join("module.json")), true)
	check(restarted.packages.activate("boats").ok and restarted.packages.entries("state.test")[0].value.bytes == PackedByteArray([9, 8, 7, 6]), "reactivation after session restart restores modified state")
	var refused_path := directory.path_join("refused.gd")
	file = FileAccess.open(refused_path, FileAccess.WRITE); file.store_string(code.replace("var permitted = true", "var permitted = false")); file.close()
	var refused := World.new()
	var loaded: bool = refused.saves.begin_restore({name: packet}, 25) and refused.saves.advance_restore(0)
	var refused_definition := definition.duplicate(); refused_definition.entry = "refused.gd"
	var staged: Dictionary = refused.packages.stage_manifest(Manifest.normalize(refused_definition, directory.path_join("module.json")), true)
	check(loaded and staged.ok and not refused.packages.activate("boats").ok and refused.packages.entries("state.test").is_empty() and refused.saves.capture().sections[name] == packet, "refused activation retains the original dormant bytes and publishes no provider")
	refused.close(); DirAccess.remove_absolute(refused_path)
	restarted.close(); store.close(); future.close(); missing.close(); invalid.close(); opaque.close()
	DirAccess.remove_absolute(path); DirAccess.remove_absolute(disk_path); DirAccess.remove_absolute(directory)
	ownership_edges()
	var mixed := world_capacity()
	check(mixed.size()==9 and not mixed.values().has(false), "world registration shares the archive with legacy and dormant owners " + str(mixed))
	print("PACKAGE_SAVE_RETENTION checks=", checks, " failures=", failures)
	quit(int(failures > 0))
