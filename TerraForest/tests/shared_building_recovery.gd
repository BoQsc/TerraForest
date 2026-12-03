# SPDX-License-Identifier: 0BSD
extends SceneTree
## Owned component checkpoints and the real scene-host save gate. No playable
## world creation or copies; independent-process recovery is a separate phase.
const SceneHost=preload("res://addons/world_runtime/world_session.gd")
var checks:=0
var failures:=0
class FailedHandoffHost:
	extends "res://addons/world_runtime/world_session.gd"
	var returned:=0
	func _return_to_world_browser()->void:returned+=1
class CheckpointTerrain:
	extends Node
	signal save_completed(ok:bool)
	var world_ready:=true
	var pending_edit:=false
	var latest_error:=""
	var accepted:=false
	var path:=""
	var saves:=0
	func save_world()->void:
		saves+=1
		var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
		var bytes:PackedByteArray=archive.encode({"terrain":PackedByteArray([1]),"proof":PackedByteArray([7,9,11])})
		var ok:bool=accepted and archive.acquire(path) and archive.publish(path,bytes)==OK
		archive.release()
		save_completed.emit.call_deferred(ok)
class CheckpointWorld:
	extends Node
	var terrain:=CheckpointTerrain.new()
	var loading_active:=false
	var shutdown_requested:=false
	var cancelled:=0
	func _cancel_edit_input()->void:cancelled+=1
	func _clear_motion()->void:pass
	func _init()->void:add_child(terrain)
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func run()->void:
	GDExtensionManager.load_extension("res://addons/tf_runtime/tf_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/player_runtime/player_runtime.gdextension")
	GDExtensionManager.load_extension("res://addons/structures/structures.gdextension")
	var folder:="user://tests/shared_building_checkpoint"
	DirAccess.make_dir_recursive_absolute(folder)
	var path:=ProjectSettings.globalize_path(folder.path_join("authority.bin"))
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var bytes:PackedByteArray=archive.encode({"terrain":PackedByteArray([1]),"proof":PackedByteArray([7,9,11])})
	check(archive.acquire(path) and archive.publish(path,bytes)==OK,"owned native checkpoint publishes before lease checks")
	archive.release()
	var a:RefCounted=ClassDB.instantiate("NativeWorldArchive");var b:RefCounted=ClassDB.instantiate("NativeWorldArchive");var writer:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	check(a.acquire(path,true) and b.acquire(path,true),"two read-only worlds can hold the same native snapshot without copying it")
	check(not writer.acquire(path) and a.publish(path,bytes)!=OK and FileAccess.get_file_as_bytes(path)==bytes,"shared readers exclude mutable writer ownership and cannot publish")
	a.release();check(not writer.acquire(path),"one remaining reader still protects the checkpoint")
	b.release();check(writer.acquire(path) and not a.acquire(path,true),"mutable ownership stays exclusive after readers leave")
	writer.release();check(a.acquire(path,true),"read-only ownership can resume after the writer exits");a.release()
	nested_readers(folder)
	var loader:=SceneHost.new();root.add_child(loader)
	var game:=CheckpointWorld.new();game.terrain.path=path;root.add_child(game)
	var arguments:=SceneHost.Options.arguments().duplicate()
	check(not await loader.checkpoint_session_view(game) and not game.shutdown_requested and game.cancelled==1,"failed save leaves the current world alive and refuses client ownership transition")
	check(FileAccess.get_file_as_bytes(path)==bytes and SceneHost.Options.arguments()==arguments,"failed transition preserves exact checkpoint bytes and immutable launch arguments")
	game.terrain.accepted=true
	check(await loader.checkpoint_session_view(game) and game.shutdown_requested and game.terrain.saves==2,"successful role transition locks gameplay only after the actual verified save-completed boundary")
	var restored:Dictionary=archive.decode(FileAccess.get_file_as_bytes(path))
	check(restored.get("ok",false) and restored.sections.proof==PackedByteArray([7,9,11]),"the saved checkpoint remains reopenable after ownership handoff preparation")
	var failed:=FailedHandoffHost.new();root.add_child(failed)
	failed._session_view={"provider":"example.shared_building"};failed._session_view_failed(game,"owned failure after native shutdown",true)
	check(game.shutdown_requested and failed.returned==1 and failed._session_view.is_empty(),"failed scene handoff keeps the retired world locked and returns through the world browser")
	check(FileAccess.get_file_as_bytes(path)==bytes,"failed post-shutdown handoff preserves the verified native checkpoint")
	failed.free()
	game.free();loader.free()
	var owner:RefCounted=ClassDB.instantiate("NativePlayerInventory");owner.register_item(101,1000);owner.grant(101,10,0)
	var personal:PackedByteArray=owner.capture_storage_snapshot()
	var view:RefCounted=owner.snapshot_view(personal,17)
	check(view!=null and view!=owner and view.snapshot().revision==17 and view.can_afford(PackedInt64Array([101,10]),17).ok,"host materials use a separate native view with the committed session revision")
	check(view.consume_items(PackedInt64Array([101,1]),17).ok and owner.capture_storage_snapshot()==personal,"mutating a received material view cannot charge personal inventory")
	owner.extend_catalog(PackedInt64Array([999,10,0]))
	check(view.grant(999,1,18).ok,"native views reuse the owner's live schema without duplicate item definitions")
	check(owner.snapshot_view(PackedByteArray([1,2]),20)==null and owner.snapshot_view(personal,-1)==null and owner.capture_storage_snapshot()==personal,"invalid snapshots/revisions refuse without changing the catalog owner")
	print("SHARED_BUILDING_RECOVERY checks=",checks," failures=",failures)
	quit(int(failures>0))

func nested_readers(folder:String)->void:
	var directory:=ProjectSettings.globalize_path(folder.path_join("regions"));DirAccess.make_dir_recursive_absolute(directory)
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld");blocks.set_cells(PackedInt32Array([0,0,0,1]))
	var storage:RefCounted=ClassDB.instantiate("NativeBlockRegionStore")
	check(storage.open_store(directory).ok,"owned mutable region fixture opens with original defaults")
	var published:Dictionary=storage.publish_block_snapshot(blocks.capture_snapshot())
	check(published.get("ok",false),"owned native region fixture publishes a complete checkpoint")
	storage.close()
	var a:RefCounted=ClassDB.instantiate("NativeBlockRegionStore");var b:RefCounted=ClassDB.instantiate("NativeBlockRegionStore")
	check(a.open_store(directory,false,true).ok and b.open_store(directory,false,true).ok and not storage.open_store(directory).ok,"region sidecars share read-only leases while excluding writers")
	var catalog:=FileAccess.get_file_as_bytes(directory.path_join("catalog.tfrc"));var pins:=FileAccess.get_file_as_bytes(directory.path_join("checkpoints.tfcp"))
	check(not a.publish_block_snapshot(blocks.capture_snapshot()).ok and not a.collect_garbage(1).ok and not a.pin_checkpoint().ok and FileAccess.get_file_as_bytes(directory.path_join("catalog.tfrc"))==catalog and FileAccess.get_file_as_bytes(directory.path_join("checkpoints.tfcp"))==pins,"read-only region owners reject publication, deletion and pin mutation before touching saved bytes")
	a.close();b.close()
	var model:Node3D=ClassDB.instantiate("NativeStaticBatch");model.configure_collision_only();model.configure_asset("fixture/model",BoxMesh.new());model.upsert_transforms(PackedInt64Array([7]),[Transform3D.IDENTITY])
	directory=ProjectSettings.globalize_path(folder.path_join("models"));DirAccess.make_dir_recursive_absolute(directory)
	var store:RefCounted=ClassDB.instantiate("NativeModelRegionStore");store.open_store(directory,"fixture/model")
	var snapshot:Dictionary=store.publish_snapshot(model.capture_snapshot());store.close()
	a=ClassDB.instantiate("NativeModelRegionStore");b=ClassDB.instantiate("NativeModelRegionStore")
	check(snapshot.get("ok",false) and a.open_store(directory,"fixture/model",false,true).ok and b.open_store(directory,"fixture/model",false,true).ok,"model sidecars propagate the shared read-only lease")
	if snapshot.get("checkpoint") is PackedByteArray:
		var hash:PackedByteArray=snapshot.checkpoint
		var cache:=directory.path_join("checkpoints").path_join(hash.hex_encode()+".tfmd")
		check(a.bake_metadata(hash).ok and not FileAccess.file_exists(cache) and not a.publish_snapshot(model.capture_snapshot()).ok,"read-only metadata can be derived in memory without baking into the saved model store")
	a.close();b.close();model.free()
	var codec:RefCounted=ClassDB.instantiate("NativeStructuresSnapshot");codec.configure_assets(PackedStringArray())
	var root_path:=ProjectSettings.globalize_path(folder.path_join("regional.bin"))
	var root:RefCounted=ClassDB.instantiate("NativeRegionWorldArchive");root.configure(ClassDB.instantiate("NativeWorldArchive"),codec)
	var sections:Dictionary={"terrain":PackedByteArray([1]),"structures":codec.encode(blocks.capture_snapshot(),{})}
	check(root.acquire(root_path) and root.publish_sections(root_path,sections)==OK,"actual regional world adapter publishes an owned root/checkpoint fixture")
	root.release();a=ClassDB.instantiate("NativeRegionWorldArchive");b=ClassDB.instantiate("NativeRegionWorldArchive")
	a.configure(ClassDB.instantiate("NativeWorldArchive"),codec);b.configure(ClassDB.instantiate("NativeWorldArchive"),codec)
	check(a.acquire(root_path,true) and b.acquire(root_path,true) and not root.acquire(root_path),"actual world adapter carries reader ownership through every region layer")
	var original:=FileAccess.get_file_as_bytes(root_path)
	check(a.decode(original).get("ok",false) and a.publish_sections(root_path,sections)!=OK and FileAccess.get_file_as_bytes(root_path)==original,"regional client root remains readable and cannot publish sidecar or world changes")
	a.release();b.release();blocks.free()
