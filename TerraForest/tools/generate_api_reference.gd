# SPDX-License-Identifier: 0BSD
extends SceneTree
## Invoked by the admitted Python preparation step. Runtime and tooling share
## the exact same parser/reflection model; no duplicated manifest schema here.
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
const Description = preload("res://addons/tf_runtime/engine/api_description.gd")
var _scripts:Array[Script]=[]
var _compile_only:=false


func _initialize() -> void:
	_extract.call_deferred()

func _extract() -> void:
	var args := OS.get_cmdline_user_args()
	if args.size() != 2: printerr("Expected request and output paths"); quit(2); return
	var request: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	if not request is Dictionary: quit(2); return
	if request.get("manifests", []).size() > Manifest.MAX_PACKAGES: printerr("Package limit exceeded"); quit(2); return
	_compile_only=request.get("mode")=="compile"
	var result := {"schema": 1, "engine": Engine.get_version_info(), "packages": [], "scripts": [], "native": [], "headers": request.get("headers", []), "errors": [], "types": {}}
	for type: int in range(TYPE_MAX): result.types[str(type)] = type_string(type)
	for path: String in request.get("manifests", []):
		var parsed := Manifest.read_manifest(path)
		if parsed.ok: result.packages.append(parsed.manifest)
		else: result.errors.append({"path": path, "reason": parsed.reason})
	if request.get("mode", "reference") in ["reference", "compile"]:
		for path: String in request.get("extensions", []):
			var status := GDExtensionManager.load_extension(path)
			if status not in [GDExtensionManager.LOAD_STATUS_OK, GDExtensionManager.LOAD_STATUS_ALREADY_LOADED]: result.errors.append({"path": path, "reason": "Extension unavailable"})
		for path: String in request.get("scripts", []):
			var script: Script = load(path)
			if script == null or (not script.can_instantiate() and not script.is_abstract()): result.errors.append({"path": path, "reason": "Script compilation unavailable"})
			else:
				_scripts.append(script)
				result.scripts.append({"path":path} if request.get("mode")=="compile" else Description.describe_script(script))
		for identity: StringName in ClassDB.get_class_list():
			if request.get("mode", "reference")=="reference" and ClassDB.class_get_api_type(identity) == ClassDB.API_EXTENSION:
				var entry := Description.describe_class(identity)
				if entry.methods.any(func(method: Dictionary): return not method.has("args") or not method.has("return")):
					result.errors.append({"class": identity, "reason": "Complete development native signatures required"})
				result.native.append(entry)
		result.native.sort_custom(func(a: Dictionary, b: Dictionary): return a.name < b.name)
	else:
		var host := preload("res://addons/tf_runtime/engine/package_host.gd").new()
		host.role = request.get("role", "client")
		for data: Dictionary in result.packages:
			# Trust is irrelevant here: dependency validation does not load code.
			var staged: Dictionary = host.stage_manifest({"ok": true, "manifest": data}, true)
			if not staged.ok: result.errors.append(staged)
		for data: Dictionary in result.packages:
			var validated: Dictionary = host.validate_dependencies(data.id)
			if not validated.ok: result.errors.append(validated)
		host.close()
	var output := FileAccess.open(args[1], FileAccess.WRITE)
	if output == null: quit(2); return
	output.store_string(JSON.stringify(result, "\t")); output.close()
	print("SCRIPT_COMPILATION" if request.get("mode")=="compile" else "API_REFERENCE", " errors=", result.errors.size())
	_finish.call_deferred(int(not result.errors.is_empty()))

func _finish(status:int)->void:
	# Break the inspector's compiled-resource graph after serializing the actual
	# definitions. No source file or game-process resource is modified.
	# Autoloads belong to this inspector process too. Run their normal teardown
	# while the original definitions are still available.
	for child:Node in root.get_children():child.free()
	for source:Script in _scripts:
		if source==get_script() or source.resource_path==get_script().resource_path:continue # The compiler driver is still executing.
		source.source_code="extends "+source.get_instance_base_type()+"\n"
		if source.reload(_compile_only)!=OK:push_error("Inspector resource release failed: "+source.resource_path)
	_scripts.clear()
	await process_frame
	await process_frame
	quit(status)
