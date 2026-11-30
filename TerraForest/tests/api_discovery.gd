# SPDX-License-Identifier: 0BSD
extends SceneTree
const Description = preload("res://addons/tf_runtime/engine/api_description.gd")
const Host = preload("res://addons/tf_runtime/engine/package_host.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
var failures := 0
var checks := 0

class BaseContract extends RefCounted:
	func inherited_method() -> int: return 1

class DerivedContract extends BaseContract:
	func own_method() -> int: return 2

func check(value: bool, label: String) -> void:
	checks += 1; print("PASS " if value else "FAIL ", label)
	if not value: failures += 1

func names(value: Dictionary, kind: String) -> Array:
	return value[kind].map(func(row: Dictionary): return row.name)

func _initialize() -> void:
	var derived := DerivedContract.new()
	var ancestry := Description.describe_script(derived.get_script())
	check(not ancestry.base_script.is_empty(), "script inheritance is discovered from its actual base resource")
	var script := GDScript.new()
	script.source_code = "extends RefCounted\n## Real source explanation.\nsignal launched(speed: float)\nvar speed: float = 3.0\nfunc sail(distance: float) -> float: return distance / speed\n"
	check(script.reload() == OK, "reflectable fixture compiles")
	var first := Description.describe_script(script)
	check("sail" in names(first, "methods") and "speed" in names(first, "properties") and "launched" in names(first, "signals"), "methods properties and signals discovered from definitions")
	check(first.comments.size() == 1 and first.comments[0].text == "Real source explanation.", "explanations remain beside actual code")
	var method: Dictionary = first.methods.filter(func(row: Dictionary): return row.name == "sail")[0]
	check(method.args[0].name == "distance" and method.args[0].type == TYPE_FLOAT and method.return.type == TYPE_FLOAT, "typed signatures require no duplicated API declaration")
	script.source_code = "extends RefCounted\nsignal docked(port: String)\nvar cargo: int = 2\nfunc sail(destination: String) -> bool: return not destination.is_empty()\nfunc dock() -> void: pass\n"
	check(script.reload() == OK, "modified real source recompiles")
	var second := Description.describe_script(script)
	check("dock" in names(second, "methods") and "cargo" in names(second, "properties") and "docked" in names(second, "signals"), "new members appear automatically")
	check("speed" not in names(second, "properties") and "launched" not in names(second, "signals") and second.source_sha256 != first.source_sha256, "removed members disappear and source identity changes")
	method = second.methods.filter(func(row: Dictionary): return row.name == "sail")[0]
	check(method.args[0].type == TYPE_STRING and method.return.type == TYPE_BOOL, "signature changes propagate automatically")
	var host := Host.new()
	var initial := host.describe_api()
	var value := {"schema": 2, "api": 2, "id": "boats", "version": "1.0.0", "activation": "live", "providers": [{"capability": "vehicle", "id": "boat", "draft": 0.5}]}
	check(host.stage_manifest(Manifest.normalize(value)).ok and host.describe_api() == initial, "staging does not publish API capabilities")
	check(host.activate("boats").ok and host.describe_api().providers[0].description.definition.draft == 0.5, "activation refreshes real provider description")
	check(host.disable("boats").ok and host.describe_api().providers.is_empty(), "disable automatically removes active description")
	check(host.forget("boats"), "inactive package can be replaced")
	value.providers[0].draft = 0.8
	check(host.stage_manifest(Manifest.normalize(value)).ok and host.activate("boats").ok and host.describe_api().providers[0].description.definition.draft == 0.8, "replacement metadata reflects new actual provider")
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	var native := Description.describe_class(&"NativeWorldArchive")
	check(not native.methods.is_empty() and native.methods.all(func(row: Dictionary): return row.has("args") and row.has("return")), "development native bindings expose complete signatures")
	check(native.get("constants",{}).get("MAX_SECTIONS")==ClassDB.class_get_integer_constant("NativeWorldArchive","MAX_SECTIONS"),"native constants are discovered from the actual bindings without a parallel definition")
	host.close()
	live_provider_checks()
	print("API_DISCOVERY checks=", checks, " failures=", failures)
	quit(int(failures > 0))

func live_provider_checks() -> void:
	var directory := "user://api_live_%d" % OS.get_process_id()
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):
			directory = ProjectSettings.localize_path(argument.trim_prefix("--check-evidence-dir=")).path_join("live_provider")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := directory.path_join("entry.gd")
	var lifecycle := "# SPDX-License-Identifier: 0BSD\nextends RefCounted\nfunc prepare(scope) -> bool: return scope.provide(\"service\",\"live\",self)\nfunc activate() -> bool: return true\nfunc quiesce() -> bool: return true\nfunc deactivate() -> void: pass\n"
	var first_source := lifecycle+"signal launched(speed: float)\nvar speed: float = 3.0\nfunc sail(distance: float) -> float: return distance / speed\n"
	var next_source := lifecycle+"signal docked(port: String)\nvar cargo: int = 2\nfunc sail(destination: String) -> bool: return not destination.is_empty()\nfunc dock() -> void: pass\n"
	var file := FileAccess.open(path,FileAccess.WRITE); file.store_string(first_source); file.close()
	var live := Host.new()
	var value := {"schema":2,"api":2,"id":"live.source","version":"1.0.0","activation":"live","entry":"entry.gd","providers":[]}
	var prepared: bool = live.stage_manifest(Manifest.normalize(value,directory.path_join("module.json")),true).ok and live.activate("live.source").ok
	check(prepared,"actual executable provider participates in source-owned API discovery")
	if not prepared:
		live.close(); DirAccess.remove_absolute(path); DirAccess.remove_absolute(directory); return
	var provider: RefCounted = live.entries("service")[0].value
	var original: Dictionary = live.describe_api()
	var revision: int = live.revision; var identity := provider.get_instance_id()
	var actual: Script = provider.get_script()
	actual.source_code = next_source
	check(actual.reload(true) == OK,"active provider recompiles its actual definition without reconstruction")
	var refreshed: Dictionary = live.describe_api()
	var definition: Dictionary = refreshed.providers[0].description
	check(live.is_active("live.source") and live.revision == revision and live.entries("service")[0].value.get_instance_id() == identity,"live definition inspection needs no package reactivation or manual registration refresh")
	check("dock" in names(definition,"methods") and "cargo" in names(definition,"properties") and "docked" in names(definition,"signals"),"active provider API discovers newly defined members without a lifecycle revision")
	check("speed" not in names(definition,"properties") and "launched" not in names(definition,"signals") and definition.source_sha256 == next_source.sha256_text(),"active provider API removes old members and follows the actual changed source identity")
	var signature: Dictionary = definition.methods.filter(func(row: Dictionary) -> bool: return row.name == "sail")[0]
	check(signature.args[0].type == TYPE_STRING and signature.return.type == TYPE_BOOL,"active provider API follows a changed actual method signature without duplicate definitions")
	definition.methods.clear()
	check(not live.describe_api().providers[0].description.methods.is_empty(),"returned live API descriptions cannot mutate subsequent inspection")
	actual.source_code = first_source
	check(actual.reload(true) == OK and live.describe_api() == original,"restoring the actual provider definition restores its API without a manual invalidation")
	check(live.disable("live.source").ok and live.describe_api().providers.is_empty(),"live source inspection retains package disable ownership")
	live.close(); provider = null; actual = null
	DirAccess.remove_absolute(path); DirAccess.remove_absolute(directory)
