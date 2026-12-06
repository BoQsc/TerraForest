# SPDX-License-Identifier: 0BSD
extends "res://tests/coop_terrain_world.gd"
## Real legacy root over existing immutable products; no generation/world copy.
## This closes identity/profile restoration only, not the crash/fault matrix.
func session()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("game.session"):return provider.value
	return null
func profiles()->RefCounted:
	for provider:Dictionary in world.package_context.packages.entries("gameplay.profiles"):return provider.value
	return null
func ready()->bool:
	var deadline:=Time.get_ticks_msec()+105000
	while not world.startup_complete and world.error.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	return world.startup_complete
func host()->bool:
	var service:RefCounted=session()
	if service==null:return false
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var port:=probe.get_local_port();probe.close()
	var begun:Dictionary=service.host_world(root,port,3)
	await process_frame;await process_frame
	return begun.get("ok",false) and service.mode=="hosting" and profiles()!=null and profiles().native_owner()!=null
func run()->void:
	var path:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--terrain-authority-config="):path=argument.trim_prefix("--terrain-authority-config=")
	var config:Variant=JSON.parse_string(FileAccess.get_file_as_string(path))
	if not config is Dictionary:quit(2);return
	for extension in ["tf_runtime/tf_runtime","world_runtime/world_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var decoded:Dictionary=archive.decode(FileAccess.get_file_as_bytes(config.source))
	check(decoded.get("ok",false) and decoded.sections.has("location_baselines_v1"),"existing protected native root supplies the explicit legacy compatibility control")
	if not decoded.get("ok",false):quit(1);return
	var sections:Dictionary=decoded.sections.duplicate()
	sections.erase("location_baselines_v1")
	# Refuse to manufacture an older identity for any existing player table.
	var has_players:=false
	for key:Variant in sections:
		if "profile" in String(key):has_players=true
	check(not has_players,"legacy control never strips or rekeys existing persistent player profiles")
	if has_players:quit(1);return
	var legacy:PackedByteArray=archive.encode(sections)
	check(not legacy.is_empty() and archive.decode(legacy).sections==sections,"canonical native codec changes only the absent optional identity manifest")
	var directory:=String(config.owned).path_join("worlds");DirAccess.make_dir_recursive_absolute(directory)
	var root_path:=directory.path_join(String(config.slot)+".trw")
	check(not FileAccess.file_exists(root_path),"legacy root is written only into this receipt's fresh native overlay")
	if FileAccess.file_exists(root_path):quit(1);return
	# Establish the existing native overlay ownership/lineage before publishing
	# the legacy control. Never fabricate its marker or overwrite a foreign root.
	var base:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var writer:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var acquired:bool=base.acquire_view(config.source,String(config.identity).hex_decode()) and writer.acquire_overlay(root_path,base)
	check(acquired,"canonical native leases establish the owned legacy overlay over the exact pinned original")
	if not acquired:writer.release();base.release();quit(1);return
	check(writer.publish(root_path,legacy)==OK,"legacy control publishes through the native atomic checkpoint writer")
	writer.release();base.release()
	var opened:bool=await open_host(config)
	var started:bool=opened and await ready()
	if not started:print("LEGACY_AUTHORITY_OPEN ",JSON.stringify({"opened":opened,"error":world.error,"stage":world.stage,"terrain_error":world.terrain.latest_error}))
	check(started,"actual writable authority restores the lineage-free native root and original product references")
	if not world.startup_complete:world.close();quit(1);return
	check(world.persistence.location_baselines.world_identity().is_empty(),"loading an older world does not silently mint a session identity")
	var inventory:PackedByteArray=world.player_inventory.capture_storage_snapshot()
	check(await host(),"ordinary session hosting prepares identity before creating native persistent-player owners")
	var identity:PackedByteArray=world.persistence.location_baselines.world_identity()
	check(identity.size()==32 and world.persistence.location_baselines.state().locations==0,"legacy host receives one stable native identity without inventing original location data")
	check(world.player_inventory.capture_storage_snapshot()==inventory,"legacy host preparation retains exact existing inventory without starter refill")
	var domain:RefCounted=profiles();var owner:RefCounted=domain.native_owner()
	var issued:Dictionary=domain.create_player(99)
	check(issued.get("ok",false) and issued.credential.size()==40,"real registered profile provider issues its world-bound native credential")
	if not issued.get("ok",false):session().stop();world.close();quit(1);return
	owner.release(99);var saved_profiles:PackedByteArray=owner.capture_storage_snapshot()
	check(session().stop() and owner.statistics().active==0,"ordinary session stop leaves no live profile binding before the owned compound save")
	world.shutdown_requested=true;check(await world.terrain.shutdown_after_edits(),"ordinary native compound save persists legacy identity and registered profile data together")
	world.close();world.queue_free();await process_frame;await process_frame
	check(await open_host(config) and await ready(),"fresh authority owners reopen the actual migrated native save")
	check(world.persistence.location_baselines.world_identity()==identity and world.player_inventory.capture_storage_snapshot()==inventory,"fresh legacy-world load restores the same identity and exact original inventory")
	check(await host(),"ordinary second hosting reuses the saved world identity")
	domain=profiles();owner=domain.native_owner()
	check(owner!=null and owner.capture_storage_snapshot()==saved_profiles,"fresh actual profile provider restores exact durable native profile and verifier records")
	var resumed:Dictionary=domain.authenticate(100,issued.credential)
	check(resumed.get("ok",false) and resumed.profile==issued.profile,"credential resumes the same profile against the persisted legacy-world identity")
	owner.release(100);session().stop();world.close();world.queue_free();await process_frame;await process_frame
	quit(0 if failures==0 else 1)
