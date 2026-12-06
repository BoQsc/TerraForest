# SPDX-License-Identifier: 0BSD
extends SceneTree
const SaveStore = preload("res://addons/tf_runtime/engine/save_store.gd")
var failures := 0
var assertions := 0

class Owner extends RefCounted:
	func capture() -> PackedByteArray: return PackedByteArray([1])
	func restore(_bytes: PackedByteArray) -> bool: return true
	func validate_snapshot(_bytes: PackedByteArray) -> bool: return true

class StateOwner extends "res://addons/tf_runtime/api/state_provider.gd":
	func _init(stable_name: String) -> void: super(stable_name)
	func capture_state() -> PackedByteArray: return PackedByteArray([31])
	func validate_state(payload: PackedByteArray, schema: int) -> bool: return schema==1 and payload==PackedByteArray([31])
	func restore_state(payload: PackedByteArray, schema: int) -> bool: return validate_state(payload,schema)

func _initialize() -> void: call_deferred("run")
func check(ok: bool, label: String) -> void:
	assertions += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)
func sha(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes); return hash.finish()
func record(key: String, payload: PackedByteArray, flags: int = 0) -> Dictionary:
	return {"key": key, "codec": "test.native", "version": 1, "flags": flags, "bytes": payload.size(), "digest": sha(payload)}
func resign(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new(); hash.start(HashingContext.HASH_SHA256); hash.update(bytes.slice(0, 80)); hash.update(bytes.slice(112))
	var value := hash.finish()
	for i: int in 32: bytes[80+i] = value[i]
	return bytes

func addon_model_baseline()->void:
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	var definition:Dictionary=JSON.parse_string(FileAccess.get_file_as_string("res://addons/addon_building_props/models.json"))[0]
	var model=preload("res://addons/tf_content/model_state.gd").new()
	var restored=preload("res://addons/tf_content/model_state.gd").new()
	check(model.prepare_definition(definition,"res://addons/addon_building_props") and restored.prepare_definition(definition,"res://addons/addon_building_props"),"actual addon model owners use the original admitted mesh and native snapshot codec")
	var store:=SaveStore.new();var host=preload("res://addons/tf_runtime/engine/package_host.gd").new();host.saves=store
	var scope=preload("res://addons/tf_runtime/api/package_context.gd").new(host,"example.building_props",1)
	var private_owner:=StateOwner.new("example.building_props.private_fixture")
	check(scope.provide_state(model) and scope.provide_state(private_owner),"actual optional model and private state register through one ordinary package scope")
	var activation:Dictionary=store.prepare_activation([scope])
	check(activation.ok and store.commit_activation(activation) and model.place(1,Transform3D(Basis.IDENTITY,Vector3(810,52,912))).ok,"actual native addon placement enters its original package-owned save record")
	var saved:Dictionary=store.capture().sections;var selected:Dictionary=store.public_sections(saved);var name:=SaveStore.State.section_name(model.identity)
	check(selected.ok and selected.sections.keys()==[name] and selected.sections[name]==saved[name],"actual public-world baseline automatically includes addon model instances and excludes private package state")
	var record:Dictionary=SaveStore.State.decode_record(selected.sections[name]) if selected.sections.has(name) else {}
	check(record.get("ok",false) and restored.restore_state(record.payload,record.schema) and restored.capture_state()==model.capture_state(),"independent native addon model owner restores exact public-baseline stable IDs and transforms")
	store.close();host.close();model.close();restored.close()

func run() -> void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	if not ClassDB.class_exists("NativeSessionWorld"):
		check(false, "native session-world owner registered"); quit(1); return
	var native: RefCounted = ClassDB.instantiate("NativeSessionWorld")
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var public_owner := Owner.new(); var private_owner := Owner.new(); var store := SaveStore.new()
	check(store.register_components([
		{"name":"harvested_trees", "capture":public_owner.capture, "restore":public_owner.restore, "validator":public_owner, "empty":PackedByteArray(), "public_state":true},
		{"name":"player_loadout", "capture":private_owner.capture, "restore":private_owner.restore, "validator":private_owner, "empty":PackedByteArray()}]), "public policy reuses actual save registrations")
	var snapshot := {"terrain":PackedByteArray([4,5,6]), "harvested_trees":PackedByteArray([7,8]), "player_loadout":"secret inventory".to_utf8_buffer(), "unknown_addon":"secret credential".to_utf8_buffer(), "chest_contents":"private chest".to_utf8_buffer()}
	var selected: Dictionary = store.public_sections(snapshot)
	check(selected.ok and selected.sections == {"harvested_trees":snapshot.harvested_trees}, "actual registration discovers public state without a second owner list; unknown and private sections excluded")
	check(not selected.sections.has("player_loadout"), "an undeclared registration remains private by default")
	check(not store.public_sections({}).ok, "missing required declared-public snapshot fails closed")
	check(not store.register_components([{"name":"invalid_visibility","capture":private_owner.capture,"restore":private_owner.restore,"validator":private_owner,"empty":PackedByteArray(),"public_state":1}]),"disclosure policy rejects truthy non-boolean configuration")
	check(snapshot.player_loadout == "secret inventory".to_utf8_buffer() and snapshot.size() == 5, "filtering preserves original private save bytes")
	var state_store := SaveStore.new()
	var host := preload("res://addons/tf_runtime/engine/package_host.gd").new(); host.saves=state_store
	var scope := preload("res://addons/tf_runtime/api/package_context.gd").new(host,"proof",1)
	var public_state := StateOwner.new("proof.public"); public_state.public_state=true
	var private_state := StateOwner.new("proof.private")
	check(scope.provide_state(public_state) and scope.provide_state(private_state),"package public policy uses the actual state-provider registration contract")
	var activation: Dictionary=state_store.prepare_activation([scope])
	check(activation.ok and state_store.commit_activation(activation),"actual package states activate through the existing save transaction")
	var saved_states: Dictionary=state_store.capture().sections
	var frozen_policy: RefCounted=state_store.public_projection()
	var state_sections: Dictionary=state_store.public_sections(saved_states)
	var public_name: String=SaveStore.State.section_name(public_state.identity)
	check(state_sections.ok and state_sections.sections.keys()==[public_name] and state_sections.sections[public_name]==saved_states[public_name],"registered public package state is discovered automatically; private package state is excluded")
	var removal: Dictionary=state_store.prepare_removal(["proof"])
	check(removal.ok and state_store.commit_removal(removal),"public package deactivation retains its real opaque save records")
	check(state_store.public_sections(state_store.capture().sections).sections.is_empty() and state_store.capture().sections.size()==2,"dormant public and private records remain saved without being disclosed")
	check(frozen_policy.select(saved_states).sections==state_sections.sections,"pinned source policy stays exact after live owner removal without reading mutable registrations")
	state_store.close(); host.close()
	addon_model_baseline()
	var sections: Dictionary = selected.sections.duplicate(); sections["terrain"] = snapshot.terrain
	var root: PackedByteArray = archive.encode(sections); var raw: PackedByteArray = archive.encode(snapshot)
	check(not root.is_empty() and sha(root) != sha(raw), "public view digest is distinct from raw private compound checkpoint")
	if root.is_empty() or raw.is_empty(): quit(1); return
	var a := record("root", root, 3); var b := record("terrain/region_1", PackedByteArray([9,10]))
	var world := sha("stable world lineage".to_utf8_buffer())
	var manifest: PackedByteArray = native.encode_manifest(world, 17, 91, [a,b])
	var decoded: Dictionary = native.decode_manifest(manifest)
	check(decoded.ok and decoded.world == world and decoded.epoch == 17 and decoded.watermark == 91 and decoded.profile == 1, "native public manifest binds lineage, authority epoch and baseline watermark")
	if not decoded.ok: quit(1); return
	check(decoded.records == [a,b] and decoded.bytes == root.size()+2 and decoded.identity == sha(manifest), "opaque product metadata round trips with canonical identity")
	check(native.encode_manifest(world,17,91,[b,a]) == manifest, "manifest identity ignores dictionary/source insertion order")
	check(native.encode_manifest(world,18,91,[a,b]) != manifest and native.encode_manifest(world,17,92,[a,b]) != manifest, "new epoch or catch-up watermark changes view identity")
	check(native.encode_manifest(PackedByteArray(),17,91,[a,b]).is_empty() and native.encode_manifest(world,0,91,[a,b]).is_empty(), "missing lineage or authority epoch rejected")
	check(native.encode_manifest(world,17,-1,[a,b]).is_empty(), "negative baseline watermark rejected")
	check(native.encode_manifest(world,17,91,[a,a]).is_empty(), "duplicate product keys rejected")
	check(native.encode_manifest(world,17,91,[b]).is_empty(), "a critical public root is required")
	var bad := a.duplicate(); bad.flags = 2
	check(native.encode_manifest(world,17,91,[bad,b]).is_empty(), "root cannot be outside readiness fence")
	bad = b.duplicate(); bad.flags = 3
	check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "multiple roots rejected")
	for key: String in ["../root", "a/../root", "/absolute", "c:/secret", "a\\secret", "a//b", "UPPER", "a/", "é"]:
		bad = b.duplicate(); bad.key = key
		check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "noncanonical or path-like remote key rejected: "+key)
	bad = b.duplicate(); bad.bytes = "2"
	check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "product length type is checked before conversion")
	bad = b.duplicate(); bad.bytes = 16777217
	check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "single-product storage bound enforced")
	bad = b.duplicate(); bad.digest = a.digest
	check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "same digest cannot advertise conflicting sizes")
	bad = b.duplicate(); bad.flags = 4
	check(native.encode_manifest(world,17,91,[a,bad]).is_empty(), "unknown disclosure/readiness flags rejected")
	var too_many: Array = []; too_many.resize(16385)
	check(native.encode_manifest(world,17,91,too_many).is_empty(), "record count rejected before table materialization")
	var oversized: Array = []
	for i: int in 33:
		var value := record("r%02d" % i, ("product%d" % i).to_utf8_buffer(), 3 if i == 0 else 0); value.bytes = 16777216; oversized.append(value)
	check(native.encode_manifest(world,17,91,oversized).is_empty(), "logical world delivery bound enforced independently of manifest length")
	var mutated := manifest.duplicate(); mutated[-1] ^= 1
	check(not native.decode_manifest(mutated).ok, "manifest corruption rejected")
	for offset: int in [4,8,12,72,112,124,128]:
		mutated = manifest.duplicate(); mutated.encode_u32(offset, 0xffffffff)
		check(not native.decode_manifest(resign(mutated)).ok, "rehashed malformed field rejected at offset%d" % offset)
	check(not native.decode_manifest(manifest.slice(0,-1)).ok, "truncated metadata rejected")
	mutated = manifest.duplicate(); mutated.append(0)
	check(not native.decode_manifest(resign(mutated)).ok, "rehashed trailing metadata rejected")
	store.close()
	print("COOP_MANIFEST assertions=",assertions," failures=",failures)
	quit(0 if failures == 0 else 1)
