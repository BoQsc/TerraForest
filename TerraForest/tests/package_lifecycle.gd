# SPDX-License-Identifier: 0BSD
extends SceneTree
const Host = preload("res://addons/tf_runtime/engine/package_host.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
const World = preload("res://addons/tf_runtime/engine/world_context.gd")
var failures := 0
var checks := 0
var fixture := "user://package_lifecycle_%d" % OS.get_process_id()

func check(value: bool, label: String) -> void:
	checks += 1
	print("PASS " if value else "FAIL ", label)
	if not value: failures += 1

func definition(identity: String, requires: Dictionary = {}, providers: Array = []) -> Dictionary:
	return {"schema": 2, "api": 2, "id": identity, "version": "1.0.0", "activation": "live", "requires": requires, "providers": providers}

func add(host: RefCounted, value: Dictionary, trusted: bool = false) -> Dictionary:
	return host.stage_manifest(Manifest.normalize(value, fixture.path_join("module.json")), trusted)

func _initialize() -> void: run.call_deferred()

func run() -> void:
	var a := World.new(); var b := World.new("server")
	var host: RefCounted = a.packages
	check(Manifest.read_manifest("res://addons/tf_runtime/module.json").ok, "actual JSON numeric API values normalize correctly")
	check(host != b.packages and b.packages.role == "server", "worlds own separate hosts without player services")
	DirAccess.make_dir_recursive_absolute(fixture.path_join("addon_download"))
	var manifest_file := FileAccess.open(fixture.path_join("addon_download/module.json"), FileAccess.WRITE)
	manifest_file.store_string(JSON.stringify(definition("download.boats"))); manifest_file.close()
	var discovery := Host.new()
	check(discovery.discover(fixture)[0].ok and not discovery.is_active("download.boats"), "folder discovery stages a downloaded package without activating it")
	check(discovery.activate("download.boats").ok and discovery.disable("download.boats").ok, "downloaded data package activates and disables explicitly")
	discovery.close()
	for value: Variant in [null, [], {"api": true, "id": "bad"}, {"api": 2, "schema": 2, "id": 17}, definition("../bad")]:
		check(not Manifest.normalize(value).ok, "malformed manifest rejected before admission")
	var invalid := definition("bad.entry"); invalid.entry = "../escape.gd"
	check(not Manifest.normalize(invalid).ok, "entry traversal rejected")
	invalid = definition("bad.range", {"dependency": {"min": "2.0.0", "before": "1.0.0"}})
	check(not Manifest.normalize(invalid).ok, "invalid version interval rejected")
	var legacy := {"api": 1, "id": "old.pack", "version": "legacy descriptive metadata", "providers": [{"capability": "vehicle", "id": "old.car"}]}
	check(not add(host, legacy).ok and add(host, legacy, true).ok, "legacy executable content requires explicit trust")
	check(host.activate("old.pack").ok and not host.disable("old.pack").ok, "unqualified API 1 remains restart-only")
	check(add(b.packages, legacy, true).ok and not b.packages.activate("old.pack").ok, "unqualified API 1 remains client-only")
	var needs := {"vehicles": {"min": "1.0.0", "before": "2.0.0"}}
	check(add(host, definition("boats", needs, [{"capability": "vehicle", "id": "boat"}])).ok, "boats staged before dependency is present")
	check(not host.activate("boats").ok and host.entries("vehicle").size() == 1, "missing dependency publishes nothing")
	check(add(host, definition("vehicles", {}, [{"capability": "vehicle.system", "id": "standard"}])).ok, "vehicle system admitted")
	check(add(host, definition("weather", {}, [{"capability": "weather", "id": "rain"}])).ok and host.activate("weather").ok, "independent package activated")
	check(host.activate("boats").ok and host.is_active("vehicles") and host.entries("vehicle").size() == 2, "dependency closure publishes atomically")
	var bridge := preload("res://addons/world_runtime/runtime_modules.gd").new(host)
	check(bridge.entries("vehicle").size() == 1, "untrusted schema-2 metadata cannot enter executable legacy consumers")
	var previous: int = host.revision
	check(host.activate("boats").ok and host.revision == previous, "repeated activation is idempotent")
	check(host.disable("vehicles").disabled == ["boats", "vehicles"] and host.is_active("weather"), "hard dependents disable child-first; weather remains live")
	check(host.activate("boats").ok, "disabled packages can reactivate")
	check(add(host, definition("duplicate", {}, [{"capability": "vehicle", "id": "boat"}])).ok and not host.activate("duplicate").ok and host.is_active("boats"), "provider collision leaves prior active state intact")
	var cycle := Host.new()
	add(cycle, definition("cycle.a", {"cycle.b": {"min": "1.0.0"}})); add(cycle, definition("cycle.b", {"cycle.a": {"min": "1.0.0"}}))
	check(not cycle.activate("cycle.a").ok and cycle.registered_providers().is_empty(), "cycles rejected before executing entries")
	var incompatible := definition("future", {"vehicles": {"min": "2.0.0"}})
	check(add(host, incompatible).ok and not host.activate("future").ok, "dependency versions checked")
	var optional_host := Host.new()
	var optional := definition("optional.consumer")
	optional.optional = {"optional.provider": {"min": "2.0.0"}}
	add(optional_host, optional); add(optional_host, definition("optional.provider"))
	check(optional_host.activate("optional.consumer").ok, "absent optional dependencies do not prevent activation")
	check(not optional_host.activate("optional.provider").ok and optional_host.is_active("optional.consumer"), "later incompatible optional provider cannot invalidate an active consumer")
	optional_host.close()
	var simultaneous := definition("optional.together", {"optional.consumer": {"min": "1.0.0"}, "optional.provider": {"min": "1.0.0"}})
	add(optional_host, simultaneous)
	check(not optional_host.activate("optional.together").ok and optional_host.registered_providers().is_empty(), "optional version constraints also cover the newly staged dependency closure")
	DirAccess.make_dir_recursive_absolute(fixture)
	var source := "extends RefCounted\nsignal event(payload)\nsignal ready_event\nsignal pair(a, b)\nvar context\nvar received = 0\nvar occupied = false\nfunc prepare(scope):\n\tcontext = scope\n\treturn scope.provide(\"service\", scope.package_id, self) and scope.subscribe(event, receive) and scope.subscribe(ready_event, receive_ready) and scope.subscribe(pair, receive_pair)\nfunc activate(): return true\nfunc quiesce(): return not occupied\nfunc deactivate(): context = null\nfunc receive(_payload): received += 1\nfunc receive_ready(): received += 10\nfunc receive_pair(a, b): received += a + b\n"
	var path := fixture.path_join("entry.gd")
	var file := FileAccess.open(path, FileAccess.WRITE); file.store_string(source); file.close()
	var executable := definition("live.entry"); executable.entry = "entry.gd"
	check(not add(host, executable).ok and add(host, executable, true).ok, "schema 2 code is never run merely by discovering its folder")
	check(host.activate("live.entry").ok, "code entry registers its actual provider and owned subscription")
	var entry: Variant = host.entries("service")[0].value
	var scope: RefCounted = entry.context
	var delayed: Callable = scope._subscriptions[0].callback
	entry.event.emit(9)
	check(entry.received == 1, "committed subscription receives events")
	entry.ready_event.emit(); entry.pair.emit(2, 3)
	check(entry.received == 16, "signal arity comes from actual zero- and two-argument signals")
	entry.occupied = true; previous = host.revision
	check(not host.disable("live.entry").ok and host.is_active("live.entry") and host.revision == previous and not scope.cancelled, "unsafe disable leaves prior publication and scope intact")
	entry.occupied = false
	check(host.disable("live.entry").ok and scope.cancelled and host.entries("service").is_empty(), "safe disable revokes registrations and scope")
	delayed.call(10); entry.event.emit(11)
	check(entry.received == 16 and not scope.provide("service", "late", {}), "queued stale callbacks and registrations cannot survive disable")
	check(host.activate("live.entry").ok and host.entries("service")[0].value != entry, "reactivation creates a fresh instance and scope")
	var failed_path := fixture.path_join("failed.gd")
	file = FileAccess.open(failed_path, FileAccess.WRITE); file.store_string(source.replace("func activate(): return true", "func activate(): return false")); file.close()
	var failed := definition("failed.entry", {"new.dependency": {"min": "1.0.0"}}); failed.entry = "failed.gd"
	add(host, definition("new.dependency")); add(host, failed, true)
	previous = host.revision
	check(not host.activate("failed.entry").ok and not host.is_active("new.dependency") and host.revision == previous, "failed activation rolls back newly prepared dependency closure")
	check(host.entries("service").size() == 1 and host.is_active("weather"), "rollback preserves unrelated active providers")
	a.close(); b.close(); cycle.close(); optional_host.close()
	check(host.registered_providers().is_empty(), "session close releases restart-only and live scopes")
	entry = null; scope = null; delayed = Callable()
	DirAccess.remove_absolute(path); DirAccess.remove_absolute(failed_path)
	DirAccess.remove_absolute(fixture.path_join("addon_download/module.json")); DirAccess.remove_absolute(fixture.path_join("addon_download")); DirAccess.remove_absolute(fixture)
	discovery_checks()
	world_service_checks()
	print("PACKAGE_LIFECYCLE checks=", checks, " failures=", failures)
	quit(int(failures > 0))

func discovery_checks() -> void:
	var host := Host.new()
	var available: bool = host.has_method("start_project") and host.has_method("activate_discovered")
	check(available, "project discovery activates dependency-ordered addons without a central folder list")
	if not available: return
	var root_path := fixture.path_join("discovery")
	var definitions := {
		"a_child": definition("sample.child", {"sample.base": {"min": "1.0.0"}}, [{"capability": "sample.content", "id": "sample.child"}]),
		"b_independent": definition("sample.independent", {}, [{"capability": "sample.content", "id": "sample.independent"}]),
		"c_server": definition("sample.server"),
		"d_broken": definition("sample.broken", {"sample.missing": {"min": "1.0.0"}}),
		"y_base": definition("sample.base"),
		"z_code": definition("sample.code")}
	definitions.c_server["role"] = "server"
	definitions.z_code["entry"] = "entry.gd"
	for folder: String in definitions:
		var path := root_path.path_join(folder)
		DirAccess.make_dir_recursive_absolute(path)
		var file := FileAccess.open(path.path_join("module.json"), FileAccess.WRITE)
		file.store_string(JSON.stringify(definitions[folder])); file.close()
	var discovered: Array = host.discover(root_path)
	check(discovered.size() == 6 and discovered.filter(func(row):return row.ok).size() == 5 and not host.contains("sample.code"), "ordinary discovery never trusts downloaded executable entries")
	var first: Dictionary = host.activate_discovered(PackedStringArray(["sample.base"]))
	check(not host.is_active("sample.base") and not host.is_active("sample.child") and host.is_active("sample.independent"), "disabled dependencies stay inactive while an independent addon starts")
	check(not host.is_active("sample.server") and not host.is_active("sample.broken") and first.failures.size() == 1, "role mismatch is skipped and missing dependencies report an isolated failure")
	var second: Dictionary = host.activate_discovered()
	check(host.is_active("sample.child") and host.is_active("sample.base") and second.activated == ["sample.base", "sample.child"], "dependency order comes from manifests rather than folder order")
	var revision: int = host.revision
	var repeated: Array = host.discover(root_path)
	check(repeated.filter(func(row):return row.ok).size() == 5 and host.revision == revision, "unchanged rediscovery is idempotent and does not republish live providers")
	check(host.activate_discovered().activated.is_empty() and host.revision == revision, "repeated startup does not restart already active addons")
	var replacement: Dictionary = definitions.b_independent.duplicate(true); replacement.version = "1.1.0"
	var path := root_path.path_join("b_independent/module.json")
	var file := FileAccess.open(path, FileAccess.WRITE); file.store_string(JSON.stringify(replacement)); file.close()
	var changed: Array = host.discover(root_path)
	check(changed.filter(func(row):return not row.ok).size() == 2 and host.manifest("sample.independent").version == "1.0.0" and host.is_active("sample.independent"), "changed installed bytes cannot silently replace active definitions")
	check(host.disable("sample.base").disabled == ["sample.child", "sample.base"] and host.is_active("sample.independent"), "discovered addon dependency removal preserves unrelated live content")
	host.close()
	var server := Host.new(); server.role = "server"; server.discover(root_path); server.activate_discovered()
	check(server.is_active("sample.server") and server.is_active("sample.child"), "headless discovery activates shared and server packages without player services")
	server.close()
	for folder: String in definitions:
		DirAccess.remove_absolute(root_path.path_join(folder).path_join("module.json"))
		DirAccess.remove_absolute(root_path.path_join(folder))
	DirAccess.remove_absolute(root_path); DirAccess.remove_absolute(fixture)
	var session := World.new()
	var project: RefCounted = session.packages
	var started: Dictionary = project.start_project()
	check(started.ok and project.is_active("terraforest.runtime") and project.is_active("terraforest.vehicle_runtime") and project.is_active("terraforest.vehicles"), "actual bundled addon folders discover and activate through the same host")
	var rangers: Array = project.entries("vehicle").filter(func(entry: Dictionary): return entry.id == "terraforest.ranger.v1")
	check(rangers.size() == 1 and rangers[0].module == "terraforest.vehicles", "automatic startup preserves the existing Ranger provider identity")
	check(project.is_active("example.boats") and project.is_active("example.boat_fishing") and project.entries("vehicle").size()==2,"real boat and dependent are also discovered without replacing Ranger")
	session.close()

func world_service_checks() -> void:
	var first := World.new(); var second := World.new("server")
	var Context = preload("res://addons/tf_runtime/api/package_context.gd")
	var scope: RefCounted = Context.new(first.packages,"sample.services",1)
	var available: bool = "world" in scope and "queries" in first
	check(available,"addon activation exposes its actual world services without a manual API or per-addon attach list")
	if not available: first.close();second.close();return
	var query := preload("res://addons/tf_runtime/api/world_queries.gd").new()
	first.queries=query
	var other_scope: RefCounted = Context.new(second.packages,"sample.services",1)
	check(scope.world==first and scope.world.commands==first.commands and scope.world.saves==first.saves and scope.world.queries==query and other_scope.world==second,"activation resolves the same instance-bound commands/save/queries and never another world's services")
	var standalone := Host.new();var no_world: RefCounted = Context.new(standalone,"sample.standalone",1)
	check(no_world.world==null,"a standalone package host has no implicit game or process-global world")
	scope._revoke()
	check(scope.world==null and other_scope.world==second,"revoked activation loses service access without affecting another world")
	var directory := fixture.path_join("world_services")
	DirAccess.make_dir_recursive_absolute(directory)
	var path := directory.path_join("entry.gd")
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_string("extends RefCounted\nvar context\nvar ticks=0\nfunc prepare(scope):\n\tcontext=scope\n\tvar world=scope.world\n\treturn world!=null and scope.provide(\"sample.service\",scope.package_id,self) and scope.subscribe(world.authority_tick,on_tick)\nfunc on_tick(_tick,_delta):ticks+=1\nfunc activate():return true\nfunc quiesce():return true\nfunc deactivate():pass\n");file.close()
	var definition := definition("sample.services");definition.entry="entry.gd"
	var parsed:Dictionary=Manifest.normalize(definition,directory.path_join("module.json"))
	check(first.packages.stage_manifest(parsed,true).ok and second.packages.stage_manifest(parsed,true).ok and first.packages.activate("sample.services").ok and second.packages.activate("sample.services").ok,"the same entry attaches itself through its activation context in independent client/server worlds")
	var a:RefCounted=first.packages.entries("sample.service")[0].value
	var b:RefCounted=second.packages.entries("sample.service")[0].value
	var previous:=Engine.physics_ticks_per_second
	check(first.start_simulation(60,30) and first.advance_simulation(1.0/30)==1 and a.ticks==1 and b.ticks==0,"the actual authority clock reaches only callbacks owned by that world")
	var old_context:RefCounted=a.context
	check(first.packages.disable("sample.services").ok and old_context.world==null and first.advance_simulation(1.0/30)==1 and a.ticks==1,"disable removes owned callbacks and invalidates retained service access")
	check(first.packages.activate("sample.services").ok and first.packages.entries("sample.service")[0].value!=a,"reenable creates a new activation over the same host services")
	var next:RefCounted=first.packages.entries("sample.service")[0].value
	first.advance_simulation(1.0/30)
	check(next.ticks==1 and a.ticks==1 and next.context.world==first,"reactivation receives new ticks without reviving stale subscriptions")
	var first_reference: WeakRef = weakref(first)
	first.close();first=null
	check(first_reference.get_ref()==null and next.context.world==null and Engine.physics_ticks_per_second==previous,"retained addon/context cannot keep a closed world or its global physics demand alive")
	second.close();standalone.close();second=null;other_scope=null;no_world=null
	DirAccess.remove_absolute(path);DirAccess.remove_absolute(directory);DirAccess.remove_absolute(fixture)
