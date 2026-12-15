# SPDX-License-Identifier: 0BSD
extends SceneTree
## Real native root/sidecar pinning; fixtures are tiny owned archives, not worlds.
var failures:=0
func check(ok:bool,label:String)->void:
	print("PASS " if ok else "FAIL ",label)
	if not ok:failures+=1
func _initialize()->void:run.call_deferred()
func native(name:String)->RefCounted:return ClassDB.instantiate(name)
func folder(name:String)->String:
	var path:=ProjectSettings.globalize_path("user://"+name);DirAccess.make_dir_recursive_absolute(path);return path
func pose(x:float)->PackedFloat32Array:return PackedFloat32Array([1,0,0,x,0,1,0,0,0,0,1,0])
func run()->void:
	for extension in ["tf_runtime/tf_runtime","structures/structures","world_runtime/world_runtime","tf_vehicles/vehicle_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var reader_path:="";var reader_identity:="";var barrier:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--generation-reader="):reader_path=argument.trim_prefix("--generation-reader=")
		if argument.begins_with("--generation-identity="):reader_identity=argument.trim_prefix("--generation-identity=")
		if argument.begins_with("--generation-barrier="):barrier=argument.trim_prefix("--generation-barrier=")
	if not reader_path.is_empty():await read_generation(reader_path,reader_identity.hex_decode(),barrier);return
	var path:=folder("identity").path_join("root.trw")
	var writer:=native("NativeWorldArchive");var view:=native("NativeWorldArchive");var rival:=native("NativeWorldArchive")
	check(writer.acquire(path),"one native root writer acquired")
	var a:PackedByteArray=writer.encode({"terrain":PackedByteArray([1]),"optional_unknown":PackedByteArray([7,9])})
	check(writer.publish(path,a)==OK,"first verified native root published")
	var identity:PackedByteArray=writer.checkpoint_identity()
	check(identity.size()==32 and view.acquire_view(path,identity),"explicit verified immutable root view opens alongside writer")
	check(not rival.acquire(path,true) and not rival.acquire(path),"legacy read-only and writer leases remain exclusive")
	check(not rival.acquire_view(path,PackedByteArray([1])),"malformed checkpoint identity refused")
	var bad:=identity.duplicate();bad[0]^=1
	check(not rival.acquire_view(path,bad),"different checkpoint identity refused before view admission")
	var b:PackedByteArray=writer.encode({"terrain":PackedByteArray([2]),"optional_unknown":PackedByteArray([7,9])})
	check(writer.publish(path,b)==OK and writer.checkpoint_identity()!=identity,"writer publishes next root while old reader remains pinned")
	check(view.read(path)==a and view.checkpoint_identity()==identity,"old immutable root and identity survive publication and backup replacement")
	check(view.read(path+".bak").is_empty() and view.publish(path,b)==ERR_UNAUTHORIZED,"view cannot escape its root or write received state")
	var exposed:PackedByteArray=view.read(path);exposed[0]^=1
	check(view.read(path)==a,"caller byte mutation cannot corrupt the pinned root")
	check(writer.publish(path,a)==OK and writer.publish(path,b)==OK and view.read(path)==a,"old generation survives multiple root/backup rotations")
	descriptor_admission(view)
	view.release();writer.release()
	check(rival.acquire(path,true),"legacy read-only owner works after writer release")
	rival.release()
	var directory:=folder("blocks");var store:=native("NativeBlockRegionStore");var reader:=native("NativeBlockRegionStore")
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld")
	blocks.set_cells(PackedInt32Array([1,0,0,1]));var first:PackedByteArray=blocks.capture_region(Vector3i.ZERO)
	check(store.open_store(directory).ok and store.publish_region(first,PackedByteArray()).ok,"owned native block fixture published")
	var pin:PackedByteArray=store.pin_checkpoint().checkpoint
	check(reader.open_generation(directory,pin).ok,"checkpoint manifest OS pin admits a reader beside its writer")
	blocks.set_cells(PackedInt32Array([1,1,0,2]));var second:PackedByteArray=blocks.capture_region(Vector3i.ZERO)
	check(store.publish_region(second,first.slice(first.size()-32)).ok,"writer advances region catalog independently of its pinned view")
	var release:Dictionary=store.release_checkpoint(pin)
	check(release.ok and release.get("retained_view",false),"reclamation preserves a checkpoint with an active OS reader")
	for i in 3:store.collect_garbage(256)
	check(reader.read_checkpoint_region(pin,Vector3i.ZERO).bytes==first,"old region remains exact after writer publication and garbage collection")
	check(not reader.publish_region(second,first.slice(first.size()-32)).ok,"generation-only store refuses mutation")
	reader.close();release=store.release_checkpoint(pin)
	check(release.ok and release.checkpoint_file_removed,"last reader release permits ordinary checkpoint retirement")
	check(not reader.open_generation(directory,pin).ok,"retired generation cannot be admitted from orphan metadata")
	store.close();blocks.free()
	var model_directory:=folder("models");var model_store:=native("NativeModelRegionStore");var model_reader:=native("NativeModelRegionStore")
	var model:Node3D=ClassDB.instantiate("NativeStaticBatch");model.configure_collision_only();model.configure_asset("test/session",BoxMesh.new());model.upsert_instances(PackedInt64Array([1]),pose(1))
	first=model.capture_region(Vector3i.ZERO)
	check(model_store.open_store(model_directory,"test/session").ok and model_store.publish_region(first,PackedByteArray()).ok,"owned model checkpoint fixture uses the actual native model store")
	pin=model_store.pin_checkpoint().checkpoint
	check(model_reader.open_generation(model_directory,"test/session",pin).ok,"model generation reader pins its asset-specific manifest")
	model.upsert_instances(PackedInt64Array([1]),pose(2));second=model.capture_region(Vector3i.ZERO)
	check(model_store.publish_region(second,first.slice(first.size()-32)).ok and model_store.release_checkpoint(pin).get("retained_view",false),"model writer advances without retiring its pinned old generation")
	check(model_reader.read_checkpoint_region(pin,Vector3i.ZERO).bytes==first,"model reader retains exact IDs/transforms across publication")
	model_reader.close();check(model_store.release_checkpoint(pin).ok,"model checkpoint retires after reader exit")
	model_store.close();model.free()
	var baselines:=native("NativeLocationBaselineStore")
	check(baselines.world_identity().is_empty(),"legacy uninitialized native world identity remains absent without writes")
	await composite_view()
	definition_profiles()
	quit(1 if failures else 0)

func definition_profiles()->void:
	var a:Node3D=ClassDB.instantiate("NativeStaticBatch");var b:Node3D=ClassDB.instantiate("NativeStaticBatch")
	var mesh_a:=BoxMesh.new();var mesh_b:=BoxMesh.new();var bounds:=AABB(Vector3(-.5,0,-.5),Vector3.ONE)
	check(a.configure_asset("test/definition",mesh_a) and a.configure_collision(bounds,64,16,4) and b.configure_collision_only() and b.configure_asset("test/definition",mesh_b) and b.configure_collision(bounds,96,32,8),"actual model owners configure the same collision definition with independent render/budget policies")
	var identity:PackedByteArray=a.definition_identity()
	check(identity.size()==32 and identity==b.definition_identity(),"configured geometry/collision identity is independent of RIDs, presentation role and residency budgets")
	a.upsert_instances(PackedInt64Array([1]),pose(3));a.set_collision_focus(Vector3(12,0,0))
	check(a.definition_identity()==identity,"instance motion and focus do not redefine a shared model definition")
	check(b.configure_collision(AABB(Vector3(-1,0,-.5),Vector3(2,1,1)),96,32,8) and b.definition_identity()!=identity,"changed actual collision bounds invalidate model content admission")
	b.configure_collision(bounds,96,32,8);mesh_b.size=Vector3(2,1,1)
	check(b.definition_identity()!=identity,"changed authored mesh geometry is discovered without a manual physics/package field list")
	a.free();b.free()
	var fleet:RefCounted=ClassDB.instantiate("NativeVehicleFleet")
	var first:Node3D=ClassDB.instantiate("NativeParkedVehicleRenderer");var second:Node3D=ClassDB.instantiate("NativeParkedVehicleRenderer")
	root.add_child(first);root.add_child(second)
	var parts:Array=[{"mesh":BoxMesh.new(),"transform":Transform3D.IDENTITY}]
	var shape_a:=BoxShape3D.new();var shape_b:=BoxShape3D.new();shape_a.size=Vector3(2,1,3);shape_b.size=shape_a.size
	check(first.configure(fleet,parts,2,"builtin.car.v1") and second.configure(fleet,parts,2,"builtin.car.v1") and first.configure_collision(shape_a,Transform3D.IDENTITY) and second.configure_collision(shape_b,Transform3D.IDENTITY),"parked definition proof uses real independent native shape RIDs")
	var vehicle_identity:PackedByteArray=first.definition_identity()
	check(vehicle_identity.size()==32 and second.definition_identity()==vehicle_identity,"parked collision admission reads actual native shape data rather than process-local handles")
	check(first.collision_identity("builtin.car.v1",shape_a,Transform3D.IDENTITY)==vehicle_identity,"live and parked vehicle compositions share the same actual shape identity without a duplicate descriptor")
	shape_b.size=Vector3(2.2,1,3)
	check(second.definition_identity()!=vehicle_identity,"changed parked chassis geometry invalidates the actual collision definition")
	first.free();second.free()

func descriptor_admission(archive:RefCounted)->void:
	var script=load("res://addons/world_runtime/world_identity.gd")
	var host:RefCounted=script.new();var legacy:RefCounted=script.new();var lineage:=PackedByteArray();lineage.resize(32);lineage.fill(4)
	var physics:="actual physics owner".sha256_text();var content:="actual content owner".sha256_text();var codecs:="actual codec owner".sha256_text()
	check(host.configure(archive,lineage,physics,content,codecs) and legacy.configure(archive,PackedByteArray(),physics,content,codecs),"world descriptor binds native checkpoint and owner fingerprints without persistent identity writes")
	check(not host.configure(archive,lineage,physics,content,codecs),"epoch anchor cannot silently reconfigure")
	var descriptor:Dictionary=host.descriptor();var original:Dictionary=legacy.descriptor()
	check(legacy.compare(descriptor,true).ok and legacy.session_world()==lineage.hex_encode() and legacy.descriptor()==original,"verified legacy reader adopts lineage only in session memory")
	for field:String in ["checkpoint","physics","content","codecs"]:
		var bad:=descriptor.duplicate();bad[field]="different owner".sha256_text()
		check(not legacy.compare(bad,true).ok,"admission refuses different "+field+" before spawn")
	var foreign:=descriptor.duplicate();foreign.world="foreign lineage".sha256_text()
	check(not host.compare(foreign).ok,"persisted world lineage conflict refuses equal-checkpoint admission")
	foreign=descriptor.duplicate();foreign.extra=1
	check(not host.compare(foreign).ok,"unexpected descriptor fields refuse admission")
	foreign=descriptor.duplicate();foreign.protocol+=1
	check(not host.compare(foreign).ok,"different session protocol refuses admission")
	descriptor.physics="caller mutation"
	check(host.descriptor().physics==physics,"descriptor callers cannot change the frozen native owner anchor")

func codec()->RefCounted:
	var value:=native("NativeStructuresSnapshot");value.configure_assets(PackedStringArray(["test/session"]));return value
func composite_view()->void:
	var path:=folder("compound").path_join("world.trw")
	var source:=codec();var writer:=native("NativeRegionWorldArchive");var raw:=native("NativeWorldArchive")
	var view:=native("NativeRegionWorldArchive");view.configure(native("NativeWorldArchive"),codec())
	var blocks:Node3D=ClassDB.instantiate("NativeBlockWorld");blocks.set_cells(PackedInt32Array([1,0,0,1]))
	var model:Node3D=ClassDB.instantiate("NativeStaticBatch");model.configure_collision_only();model.configure_asset("test/session",BoxMesh.new());model.upsert_instances(PackedInt64Array([1]),pose(1))
	var original:PackedByteArray=source.encode(blocks.capture_snapshot(),{"test/session":model.capture_snapshot()})
	var sections:Dictionary={"terrain":PackedByteArray([1]),"structures":original,"opaque_future":PackedByteArray([7,9])}
	check(writer.configure(raw,source) and writer.acquire(path) and writer.publish_sections(path,sections)==OK,"actual compound writer publishes block/model checkpoint references")
	var identity:PackedByteArray=writer.checkpoint_identity()
	check(view.acquire_view(path,identity) and view.decode(view.read(path)).sections.structures==original,"compound generation view pins all referenced native owners before admission")
	for revision in range(2,5):
		blocks.set_cells(PackedInt32Array([1,revision,0,revision]));model.upsert_instances(PackedInt64Array([1]),pose(revision))
		sections.structures=source.encode(blocks.capture_snapshot(),{"test/session":model.capture_snapshot()})
		check(writer.publish_sections(path,sections)==OK,"compound writer publishes revision"+str(revision)+" with an old reader")
	check(view.decode(view.read(path)).sections.structures==original,"compound old geometry survives retirement beyond current and backup roots")
	check(view.decode(view.read(path)).sections.opaque_future==PackedByteArray([7,9]),"unknown optional data remains exact in immutable generation")
	var barrier:=folder("reader_barrier");var expected:PackedByteArray=writer.checkpoint_identity()
	var arguments:=PackedStringArray(["--headless","--path",ProjectSettings.globalize_path("res://"),"--script",get_script().resource_path,"--log-file",barrier.path_join("engine.log"),"--","--generation-reader="+path,"--generation-identity="+expected.hex_encode(),"--generation-barrier="+barrier])
	var child:=preload("res://addons/world_runtime/check_process.gd").start(arguments)
	check(child>0,"fresh owned reader process starts while the original writer holds its exclusive lease")
	var deadline:=Time.get_ticks_msec()+15000
	while child>0 and OS.is_process_running(child) and not FileAccess.file_exists(barrier.path_join("ready")) and Time.get_ticks_msec()<deadline:await process_frame
	var ready:=FileAccess.file_exists(barrier.path_join("ready"));check(ready,"separate process admits complete verified block/model view")
	if ready:
		for revision in range(5,8):
			blocks.set_cells(PackedInt32Array([1,revision,0,revision]));model.upsert_instances(PackedInt64Array([1]),pose(revision))
			sections.structures=source.encode(blocks.capture_snapshot(),{"test/session":model.capture_snapshot()})
			check(writer.publish_sections(path,sections)==OK,"writer publication advances with a reader in another process")
		var release:=FileAccess.open(barrier.path_join("verify"),FileAccess.WRITE);release.store_8(1);release.close()
	deadline=Time.get_ticks_msec()+15000
	while child>0 and OS.is_process_running(child) and Time.get_ticks_msec()<deadline:await process_frame
	if child>0 and OS.is_process_running(child):OS.kill(child)
	check(FileAccess.file_exists(barrier.path_join("passed")),"separate process retains exact old geometry and opaque state after repeated writer saves")
	view.release();writer.release();blocks.free();model.free()

func read_generation(path:String,identity:PackedByteArray,barrier:String)->void:
	var view:=native("NativeRegionWorldArchive");view.configure(native("NativeWorldArchive"),codec())
	if not view.acquire_view(path,identity):quit(2);return
	var before:PackedByteArray=view.decode(view.read(path)).sections.structures
	var ready:=FileAccess.open(barrier.path_join("ready"),FileAccess.WRITE);ready.store_8(1);ready.close()
	var deadline:=Time.get_ticks_msec()+15000
	while not FileAccess.file_exists(barrier.path_join("verify")) and Time.get_ticks_msec()<deadline:await process_frame
	var decoded:Dictionary=view.decode(view.read(path))
	var passed:bool=FileAccess.file_exists(barrier.path_join("verify")) and decoded.get("ok",false) and decoded.sections.structures==before and decoded.sections.opaque_future==PackedByteArray([7,9]) and view.checkpoint_identity()==identity
	view.release()
	if passed:
		var output:=FileAccess.open(barrier.path_join("passed"),FileAccess.WRITE);output.store_8(1);output.close()
	quit(0 if passed else 1)
