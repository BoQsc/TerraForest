# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const VehicleWorld = preload("res://addons/tf_vehicles/vehicle_world.gd")
const Queries = preload("res://addons/world_runtime/vehicle_world_queries.gd")
const Manifest = preload("res://addons/tf_runtime/engine/package_manifest.gd")
const BOATS := "example.boats"
const KIND := "example.boats.rowboat.v1"
const FISHING := "example.boat_fishing"
var checks := 0
var failures := 0
class Terrain extends Node:
	var available := true
	func is_collision_region_ready(_bounds: AABB) -> bool: return available
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)
func _initialize() -> void: run.call_deferred()
func finish() -> void:
	print("BOATS_PROOF checks=",checks," failures=",failures)
	quit(int(failures>0))
func fixture(disabled: PackedStringArray = PackedStringArray()) -> Dictionary:
	var context := Context.new("server")
	var terrain := Terrain.new(); root.add_child(terrain)
	var parent := Node3D.new(); root.add_child(parent)
	var queries := Queries.new(terrain); queries.bind_physics(parent.get_world_3d()); context.queries = queries
	var vehicle := VehicleWorld.new(); parent.add_child(vehicle)
	vehicle.packs.registry = context.packages
	context.packages.start_project(disabled)
	vehicle.request_scene(KIND)
	var ok := vehicle.configure_pool(parent,queries)
	ok = context.saves.register_components([{"name":"vehicles","capture":vehicle.capture_snapshot,"restore":vehicle.restore_snapshot,"validator":vehicle.fleet,"empty":PackedByteArray()}]) and ok
	ok = context.saves.begin_restore({},1) and context.saves.advance_restore(0) and ok
	return {"context":context,"vehicle":vehicle,"queries":queries,"parent":parent,"terrain":terrain,"ok":ok}
func close_fixture(value: Dictionary) -> void:
	value.context.close(); value.queries.bind_physics(null); value.queries.bind_water(null,AABB())
	value.parent.free(); value.terrain.free()
func state_provider(host: RefCounted) -> RefCounted:
	for entry: Dictionary in host.entries("boat.fishing"):
		if entry.id==FISHING: return entry.value
	return null
# A bounded synthetic basin encoded in the retained v2 water format. Native
# restoration and native water queries run unchanged; no mocked depth function.
func basin() -> RefCounted:
	GDExtensionManager.load_extension("res://addons/volumetric_water/volumetric_water.gdextension")
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var bytes := PackedByteArray(); bytes.resize(32+catalog.size()+9*9076); bytes.fill(0)
	bytes.encode_u32(0,0x31575256); bytes.encode_u32(4,2); bytes.encode_u32(8,catalog.size()); bytes.encode_u32(12,9); bytes.encode_u64(16,9*512*125000)
	for index in catalog.size(): bytes[32+index] = catalog[index]
	var region := 0
	for x in range(9,12):
		for z in range(9,12):
			var offset := 32+catalog.size()+region*9076; region+=1
			bytes.encode_u64(offset,(x<<24)|(10<<12)|z); bytes.encode_u32(offset+8,1); bytes.encode_u32(offset+12,1); offset+=16
			for index in 512:
				bytes.encode_u16(offset+index*12+2,500); bytes.encode_u64(offset+index*12+4,125000)
			for index in 729: bytes.encode_float(offset+6144+index*4,1.0)
	var water: RefCounted = ClassDB.instantiate("NativeRegionalWater")
	return water if water.restore_snapshot(bytes) else null
func seated_crew(boat:RigidBody3D)->void:
	var activity:=preload("res://addons/addon_game_session/world_activity.gd").new()
	var driver:={"car":boat,"seat":0,"look":[301,302,303]}
	var guest:={"car":boat,"seat":1,"look":[304,305,306]}
	activity._show_rider(driver);activity._show_rider(guest)
	check(driver.visual.position.z==boat.get_node("RearSeat").position.z and guest.visual.position.z==boat.get_node("FrontSeat").position.z and driver.visual.clothing.worn[1]==302 and guest.visual.clothing.worn[1]==305,"two different outfits follow the actual rowboat benches")
	if "--crew-preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		var camera:=Camera3D.new();boat.add_child(camera)
		camera.position=Vector3(3.9,1.8,1.6);camera.look_at(boat.to_global(Vector3(0,.35,0)),Vector3.UP)
		camera.fov=52;camera.current=true
		var light:=DirectionalLight3D.new();boat.add_child(light);light.rotation=Vector3(-.75,.9,0)
		var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("82b0c1")
		env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color.WHITE;env.ambient_light_energy=.7
		camera.environment=env
		for i in 4:await process_frame
		await RenderingServer.frame_post_draw
		var view:Image=root.get_texture().get_image()
		view.resize(960,540,Image.INTERPOLATE_LANCZOS)
		var jpg:=view.save_jpg_to_buffer(.9)
		for arg:String in OS.get_cmdline_user_args():
			if arg.begins_with("--check-evidence-dir=") and jpg.size()<=160*1024:
				var handle:=FileAccess.open(arg.trim_prefix("--check-evidence-dir=").path_join("crew.jpg"),FileAccess.WRITE)
				handle.store_buffer(jpg);handle.close()
				check(not jpg.is_empty(),"rowboat preview inside receipt allowance")
		light.free();camera.free()
	activity._hide_rider(driver);activity._hide_rider(guest)
	await process_frame
	check(not boat.has_meta("_tf_seated_cabin") and not driver.has("visual") and not guest.has("visual"),"departing crew leave no fittings in a pooled boat")

func run() -> void:
	var installed := FileAccess.file_exists("res://addons/addon_boats/module.json") and FileAccess.file_exists("res://addons/addon_boat_fishing/module.json")
	check(installed,"real boat and dependent fishing folders exist as ordinary discoverable addons")
	var guard_host := Context.new()
	check(guard_host.packages.has_method("guard_removal"),"package removal supports bounded domain quiescence guards")
	guard_host.close()
	if not installed: finish(); return
	var first := fixture(PackedStringArray([BOATS]))
	check(first.ok and not first.context.packages.is_active(BOATS) and not first.context.packages.is_active(FISHING) and not first.vehicle.packs.vehicles.has(KIND),"disabled boats and their hard dependent remain absent at startup")
	check(first.context.packages.activate(FISHING).ok and first.vehicle.packs.vehicles.has(KIND),"activating the dependent admits boats and updates the existing vehicle catalog live")
	var service: Node = first.vehicle
	var pose := Transform3D(Basis.IDENTITY,Vector3(42,44,42))
	var identity: int = service.fleet.spawn_module(pose,KIND)
	service.request_scene(KIND); service.packs.take(KIND)
	check(identity>0 and service.activation.admit(identity,true),"actual rowboat scene and adapter instantiate through the generic vehicle pool")
	if not service.activation.residents.has(identity): close_fixture(first); finish(); return
	var boat: RigidBody3D = service.activation.residents[identity]
	check(boat.freeze and boat.mass==180 and service.adapter(boat).physics_rate()==60,"the boat is parked and uses the shared sixty-Hz host cadence")
	await seated_crew(boat)
	var state: RefCounted = state_provider(first.context.packages)
	check(state!=null and state.select_boat(identity),"dependent addon stores a real selected-boat reference")
	boat.set_paint(Color(.15,.55,.8,1)); boat.boat_name="Kept afloat"
	check(service.activation.sync_records(),"shared fleet captures the boat's actual appearance and name")
	var live_state: PackedByteArray = service.fleet.get_record(identity).state
	var fish_bytes: PackedByteArray = state.capture_state()
	var actor := Node3D.new(); first.parent.add_child(actor); actor.global_position=pose.origin
	check(service.register_actor(77,actor.get_global_position) and service.claim_seat(77,identity).ok,"ordinary actor authority can occupy the real boat")
	check(service.seat_count(KIND)==2 and service.register_actor(78,actor.get_global_position) and service.claim_seat(78,identity,1).ok,"a second actor takes the rowboat passenger bench")
	check(service.register_actor(79,actor.get_global_position) and not service.claim_seat(79,identity,1).ok and not service.claim_seat(79,identity,2).ok,"the rowboat rejects occupied and missing seats")
	check(service.unregister_actor(78) and service.unregister_actor(79) and service.occupant(identity)==77,"a departing passenger leaves the rower in control")
	var occupied_bytes: PackedByteArray = service.capture_snapshot()
	check(not first.context.packages.disable(BOATS).ok and first.context.packages.is_active(FISHING) and service.capture_snapshot()==occupied_bytes and is_instance_valid(boat),"occupied disable defers before touching dependent state, bodies or fleet bytes")
	var attempts: Array = []
	var during_release := func(_actor: int,_vehicle: int,_seat: int,occupied: bool,_revision: int):
		if not occupied: attempts.append(first.context.packages.disable(BOATS))
	service.seat_changed.connect(during_release)
	check(service.release_seat(77),"ordinary seat release makes the boat available for retirement")
	service.seat_changed.disconnect(during_release); during_release=Callable()
	check(attempts.size()==1 and not attempts[0].ok and is_instance_valid(boat),"live removal defers during seat-release notification even after the seat becomes empty")
	boat.boat_name="Uncheckpointed"
	check(not first.context.packages.disable(BOATS).ok and service.fleet.get_record(identity).state==live_state,"unsynchronized live state defers removal without rewriting the saved record")
	boat.boat_name="Kept afloat"
	# A second independent descriptor proves kind-local retirement and resource reuse.
	var other_manifest := {"schema":2,"api":2,"id":"proof.independent","version":"1.0.0","activation":"live","providers":[{"capability":"vehicle","id":"proof.independent.skiff","name":"Independent skiff","scene":"res://addons/addon_boats/rowboat.tscn","adapter":"res://addons/addon_boats/boat_adapter.gd"}]}
	check(first.context.packages.stage_manifest(Manifest.normalize(other_manifest),true).ok and first.context.packages.activate("proof.independent").ok,"an independent descriptor joins the already-running catalog")
	var other: int = service.fleet.spawn_module(Transform3D(Basis.IDENTITY,Vector3(60,44,42)),"proof.independent.skiff")
	service.request_scene("proof.independent.skiff"); service.packs.take("proof.independent.skiff")
	check(service.activation.admit(other,true) and service.activation.sync_records(),"independent vehicle has its own actual body and saved state")
	var other_body: RigidBody3D = service.activation.residents[other]
	var other_preparation: RefCounted = service.packs.preparation["proof.independent.skiff"]
	var other_scene: PackedScene = service.packs.take("proof.independent.skiff")
	var independent: RefCounted = first.context.packages.entries("transport.adapter")[0].value
	var prior: PackedByteArray = service.capture_snapshot()
	var disabled: Dictionary = first.context.packages.disable(BOATS)
	check(disabled.ok and disabled.disabled==[FISHING,BOATS],"disabling boats cascades dependent-first while the runtime remains installed")
	check(not is_instance_valid(boat) and not service.activation.parked_views.has(KIND) and not service.packs.vehicles.has(KIND) and not service.activation.residents.has(identity),"removed kind releases its live body, parked rendering, collider and catalog entry")
	check(is_instance_valid(other_body) and service.activation.residents[other]==other_body and service.packs.preparation["proof.independent.skiff"]==other_preparation and service.packs.take("proof.independent.skiff")==other_scene,"independent body, loaded scene and preparation object survive unchanged")
	check(service.capture_snapshot()==prior and service.fleet.get_record(identity).state==live_state and not service.activation.admit(identity,true),"absent boat retains exact persistent identity, pose and opaque state without admission")
	check(not service.claim_seat(77,identity).ok,"a dormant missing-kind record cannot grant a live seat")
	check(not state.select_boat(other),"a retained dependent provider is inert after its activation is revoked")
	check(first.context.packages.is_active("example.loopback") and first.context.packages.entries("transport.adapter")[0].value==independent and independent.admit(401,401),"the independent real loopback addon keeps its provider and authority connection")
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var captured: Dictionary = first.context.saves.capture()
	var bytes: PackedByteArray = archive_bytes(archive,captured.sections)
	check(captured.epoch==1 and not bytes.is_empty() and archive.decode(bytes).ok,"normal native archive saves while boat and dependent are disabled")
	if bytes.is_empty(): close_fixture(first); finish(); return
	var saved_sections: Dictionary = archive.decode(bytes).sections
	var next := fixture(PackedStringArray([BOATS]))
	check(next.ok and next.context.saves.begin_restore(saved_sections,2) and next.context.saves.advance_restore(0),"a fresh world restores the disabled-boat archive without its providers")
	check(archive_bytes(archive,next.context.saves.capture().sections)==bytes,"saving again while absent preserves the complete native archive byte-for-byte")
	check(next.context.packages.activate(FISHING).ok and next.vehicle.fleet.get_record(identity).state==live_state,"live reactivation discovers the saved boat kind without rewriting its bytes")
	next.vehicle.request_scene(KIND); next.vehicle.packs.take(KIND)
	check(next.vehicle.activation.admit(identity,true),"reactivation reconstructs the same saved boat through ordinary admission")
	var restored: RigidBody3D = next.vehicle.activation.residents.get(identity)
	check(restored!=null and restored.boat_name=="Kept afloat" and restored.paint.is_equal_approx(Color(.15,.55,.8,1)) and restored.global_transform.is_equal_approx(pose),"restored appearance, name and pose match the actual boat")
	var fresh_state: RefCounted = state_provider(next.context.packages)
	check(fresh_state!=state and fresh_state.capture_state()==fish_bytes and fresh_state.selected_boat==identity,"dependent state restores the selected-boat reference into a fresh provider")
	check(not state.select_boat(identity),"old revoked state stays inert after a new activation exists")
	await motion_checks(next,restored)
	# Explicit process stages use only the runner-owned path, never a player save.
	for argument: String in OS.get_cmdline_user_args():
		if argument.begins_with("--boats-write="):
			var file := FileAccess.open(argument.trim_prefix("--boats-write="),FileAccess.WRITE)
			check(file!=null,"runner-owned absent-state archive opens for restart proof")
			if file!=null: file.store_buffer(bytes); file.close()
		if argument.begins_with("--boats-read="):
			await restart_checks(FileAccess.get_file_as_bytes(argument.trim_prefix("--boats-read=")))
	close_fixture(next); close_fixture(first)
	await process_frame
	finish()
func motion_checks(value: Dictionary, boat: RigidBody3D) -> void:
	var water := basin()
	check(water!=null and is_equal_approx(water.depth_at(Vector3(42,43,42)),1.0),"actual native basin supplies coherent water depth for the boat")
	if water==null or boat==null: return
	var catalog: PackedByteArray = ClassDB.instantiate("NativeLakeCatalog").encode([])
	var before: PackedByteArray = water.capture_snapshot(catalog)
	value.queries.bind_water(water,AABB(Vector3.ZERO,Vector3(2000,256,2000)))
	var codec: Script = load("res://addons/addon_boats/boat_state.gd")
	var state_before: PackedByteArray = value.vehicle.adapter(boat).capture_state(boat)
	var unknown := state_before.duplicate(); unknown.encode_u16(4,2)
	check(not value.vehicle.adapter(boat).restore_state(boat,unknown) and not value.vehicle.adapter(boat).restore_state(boat,PackedByteArray([0])) and value.vehicle.adapter(boat).capture_state(boat)==state_before,"unknown and corrupt boat state refuse restoration without changing live appearance")
	check(not codec.decode(codec.encode(Color(NAN,0,0,1),"bad")).ok,"nonfinite appearance cannot produce a restorable boat record")
	boat.freeze=false; boat.set_physics_process(true)
	for tick in 180: await physics_frame
	print("BOAT_MOTION settled position=",boat.global_position," linear=",boat.linear_velocity," angular=",boat.angular_velocity," upright=",boat.global_basis.y.dot(Vector3.UP)," waiting=",boat.waiting," depth=",water.depth_at(boat.global_position-Vector3.UP*.25)," frozen=",boat.freeze," sleeping=",boat.sleeping)
	check(not boat.waiting and absf(boat.global_position.y-(44+.25-.5/1.5))<.15 and boat.global_basis.y.dot(Vector3.UP)>.95,"actual rigid body settles upright at the native buoyancy equilibrium")
	check(is_equal_approx(boat._gravity,float(ProjectSettings.get_setting("physics/3d/default_gravity"))),"buoyancy uses the body's actual project gravity rather than an Earth-gravity constant")
	boat.gravity_scale=.5
	for tick in 120: await physics_frame
	check(is_equal_approx(boat._gravity,float(ProjectSettings.get_setting("physics/3d/default_gravity"))*.5) and not boat.waiting and absf(boat.global_position.y-(44+.25-.5/1.5))<.15,"actual gravity changes reconfigure the hull and preserve equilibrium without a second integrator")
	boat.gravity_scale=1
	var origin := boat.global_position
	check(boat.set_drive(.5,.2) and not boat.set_drive(NAN,0) and not boat.set_drive(2,0),"direct finite bounded drive commands need no local input device")
	for tick in 90: await physics_frame
	print("BOAT_MOTION drive position=",boat.global_position," linear=",boat.linear_velocity," angular=",boat.angular_velocity," upright=",boat.global_basis.y.dot(Vector3.UP)," waiting=",boat.waiting," depth=",water.depth_at(boat.global_position-Vector3.UP*.25)," frozen=",boat.freeze," sleeping=",boat.sleeping)
	check(boat.global_position.distance_to(origin)>.35 and absf(boat.angular_velocity.y)>.01,"native buoyancy and Godot integration produce thrust and steering motion")
	check(boat.linear_velocity.dot(boat.global_basis.z)>.1,"boat thrust follows the existing positive-Z vehicle placement and exit convention")
	check(not value.context.packages.disable(BOATS).ok,"moving unparked boat defers live disable until safely parked")
	value.queries.bind_water(null,AABB())
	for tick in 4: await physics_frame
	var held := boat.global_transform
	for tick in 12: await physics_frame
	check(boat.waiting and boat.global_transform.is_equal_approx(held) and boat.linear_velocity.is_zero_approx(),"unavailable water holds the body rather than treating missing water as dry")
	value.queries.bind_water(water,AABB(Vector3.ZERO,Vector3(2000,256,2000)))
	for tick in 15: await physics_frame
	print("BOAT_MOTION resume position=",boat.global_position," linear=",boat.linear_velocity," angular=",boat.angular_velocity," upright=",boat.global_basis.y.dot(Vector3.UP)," waiting=",boat.waiting," depth=",water.depth_at(boat.global_position-Vector3.UP*.25)," frozen=",boat.freeze," sleeping=",boat.sleeping)
	check(not boat.waiting and boat.global_position.distance_to(held.origin)>.01,"returning water resumes the held body through the same queries")
	check(water.capture_snapshot(catalog)==before,"boat observations and motion leave native water quantities and save bytes unchanged")
	boat.set_drive(0,0); value.vehicle.adapter(boat).restore_parked(boat,boat.global_transform)
	check(value.vehicle.activation.sync_records() and value.context.packages.disable(BOATS).ok,"safely parked boat can disable after motion and restoration")
func archive_bytes(archive: RefCounted, sections: Dictionary) -> PackedByteArray:
	var complete := sections.duplicate()
	# NativeWorldArchive requires a terrain section. This tiny host fixture owns
	# no terrain simulation; retain the same opaque sentinel across every save.
	complete["terrain"]=PackedByteArray([84,70,66,80])
	return archive.encode(complete)

func restart_checks(bytes: PackedByteArray) -> void:
	var archive: RefCounted = ClassDB.instantiate("NativeWorldArchive")
	var decoded: Dictionary = archive.decode(bytes)
	check(not bytes.is_empty() and decoded.ok,"second process validates the first process's actual stored archive")
	if not decoded.ok: return
	var value := fixture(PackedStringArray([BOATS]))
	check(value.context.saves.begin_restore(decoded.sections,3) and value.context.saves.advance_restore(0) and archive_bytes(archive,value.context.saves.capture().sections)==bytes,"fresh process preserves absent boat and dependent bytes exactly")
	check(value.context.packages.activate(FISHING).ok,"fresh process activates the dependent and boat through normal discovery")
	var id: int = value.vehicle.fleet.first_of_kind(KIND)
	value.vehicle.request_scene(KIND); value.vehicle.packs.take(KIND)
	check(id>0 and value.vehicle.activation.admit(id,true) and value.vehicle.activation.residents[id].boat_name=="Kept afloat" and state_provider(value.context.packages).selected_boat==id,"fresh process reconstructs actual boat appearance and dependent reference")
	close_fixture(value)
