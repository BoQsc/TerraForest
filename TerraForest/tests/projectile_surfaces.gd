# SPDX-License-Identifier: 0BSD
extends SceneTree
## Fixed, disposable native placements. Exercise the normal projectile sweep.
const Combat = preload("res://addons/player_runtime/combat_world.gd")
const Windows = preload("res://addons/structures/window_catalog.gd")
const CASEMENT := "packs/woodcraft/casement/v1"
const SASH_POSE := Transform3D(Basis.IDENTITY, Vector3(-8,0,0))
const Doors = preload("res://addons/structures/door_catalog.gd")
class Fixture extends Node3D:
	var combat: Node
	var ground_enabled := false
	var storage := {"collection":null}
	var camera: Camera3D
	var player := CharacterBody3D.new()
	var structures = preload("res://addons/structures/structures_world.gd").new()
	var world_attack = preload("res://addons/player_runtime/world_attack.gd").new()
	var terrain := Terrain.new()
	var vegetation := {"trunk_collision": null}
	var ground_cover := {"rock_collision": null}
	var doors := Locks.new()
	var world_vehicle := Vehicles.new()
	var impact_effects: Node
	var zombies = self
	var ready_for_shot := true
	func _actor_collision_ready(_bounds: AABB) -> bool: return ready_for_shot
	func pick(_a: Vector3, _b: Vector3, _omit: Array) -> Dictionary: return {}
	class Vehicles extends Node:
		var car: Node3D
		var fleet_enabled := false
		func hit_identity(body: Object, _rid: RID) -> int: return 1 if body==car else 0
	class Locks extends RefCounted:
		var reinforced := false
		func lock_for(_batch: Node3D, _id: int) -> RefCounted: return self if reinforced else null
	class Terrain extends Node3D:
		var epoch := 1
		var backend := {"region_terrain":false}
		var changed_since_save := false

var game := Fixture.new()
var combat := Combat.new()
var failures := 0
var window: Node3D
var door: Node3D
var output := ""
var events := []

func _initialize() -> void: run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok: failures += 1
	print("PASS " if ok else "FAIL ", label)

func place(batch: Node3D, id: int, pose: Transform3D) -> void:
	var poses: Array[Transform3D] = [pose]
	check(batch.upsert_transforms(PackedInt64Array([id]), poses), "native placement %d" % id)
	batch.set_collision_focus(Vector3.ZERO)
	batch.set_render_focus(Vector3.ZERO)

func shoot(point: Vector3, direction := Vector3.FORWARD, weapon := 7, dt := .025) -> void:
	assert(combat.launch(point, direction, weapon))
	combat.step_projectiles(dt)

func damage(cell: Vector3i, maximum := 120) -> int:
	return game.world_attack.durability.damage(game.world_attack.block_key(cell), maximum)

func melee_actor(item: int, eye: Vector3, direction := Vector3.FORWARD) -> RefCounted:
	var actor = preload("res://addons/player_runtime/world_action_context.gd").new()
	actor.world=game
	actor.body=game.player
	actor.origin=eye
	actor.direction=direction
	actor.item=item
	if item:
		actor.inventory=preload("res://addons/player_runtime/item_catalog.gd").create_inventory()
		assert(actor.inventory.grant(item,1,actor.inventory.get_revision()).ok)
		actor.active_slot=0
	return actor

func strike(actor: RefCounted) -> bool:
	var hit:Dictionary=game.world_attack.target(actor)
	return not hit.is_empty() and game.world_attack.apply_target(hit,actor)

func melee_windows(eye: Vector3) -> void:
	var glass:=combat.glass
	var attack=game.world_attack
	var actor:=melee_actor(0,eye)
	var frame:Dictionary=attack.target(actor)
	check(frame.get("asset")==Windows.KEY,"the melee ray reaches a window placement")
	if frame.get("asset")!=Windows.KEY:return
	glass.restore_snapshot(PackedByteArray())
	actor.origin.x=0
	check(strike(actor) and glass.stage(1)==0 and attack.durability.damage(frame.key,frame.health)==5,"a punch on the centre rail only damages wood")
	actor.origin=eye
	window.set_removal_protected(1,true)
	check(not strike(actor) and glass.stage(1)==0,"protected glass refuses a punch")
	window.set_removal_protected(1,false)
	actor.origin.z=2
	check(not strike(actor) and glass.stage(1)==0,"a distant punch cannot crack glass")
	var prior:PackedByteArray=attack.durability.capture_storage_snapshot()
	actor.origin=eye
	combat.set_projectile_surfaces(false)
	check(strike(actor) and glass.stage(1)==0 and attack.durability.damage(frame.key,frame.health)==10,"disabling breakable glass retains the wood hit")
	combat.set_projectile_surfaces(true)
	attack.durability.restore_storage_snapshot(prior)
	var elapsed:=0
	for item:int in [0,1,2,5]:
		actor=melee_actor(item,eye)
		var count:=events.size()
		game.terrain.changed_since_save=false
		var start:=Time.get_ticks_usec()
		var cracked:=strike(actor) and glass.stage(1)==1
		var broken:=strike(actor) and glass.stage(1)==2
		elapsed+=Time.get_ticks_usec()-start
		check(cracked and broken and window.is_instance_visual_hidden(1) and game.terrain.changed_since_save and events.size()==count+2,"melee cracks then shatters the pane with item %d"%item)
		if broken:
			check(not strike(actor) and events.size()==count+2 and attack.durability.damage(frame.key,frame.health)==5,"an open pane absorbs no hit and leaves the wood intact")
			if item:check(actor.inventory.snapshot().slots[0].wear==2,"only landed pane hits wear the tool")
		attack.durability.restore_storage_snapshot(prior)
		glass.restore_snapshot(PackedByteArray())
		await process_frame
	print("MELEE_WINDOW strikes=8 us=",elapsed," peak=",OS.get_static_memory_peak_usage())
	actor=melee_actor(5,Vector3(-4,1.2,.25),Vector3.RIGHT)
	check(strike(actor) and glass.stage(2)==1 and glass.stage(1)==0,"a shovel cracks the reverse side of a rotated narrow pane")

func place_casement(scene: Fixture) -> Node3D:
	var mesh:Mesh=load("res://addons/structures/packs/woodcraft/models/casement.tres")
	var batch:Node3D=scene.structures.register_model(CASEMENT,mesh)
	check(batch.configure_compound_collision(mesh.get_meta("collision_boxes"),64,256,8,1792,56),"use the authored Twelve light casement collision")
	place(batch,1,SASH_POSE)
	return batch

func test_casement(sash:Node3D) -> void:
	var actor:=melee_actor(2,SASH_POSE*Vector3(0,1.1,-1),Vector3.BACK)
	var trim:Dictionary=game.world_attack.target(actor)
	check(trim.get("asset")==CASEMENT and trim.get("health")==120,"the inside swing reaches the Twelve light casement")
	if trim.get("asset")!=CASEMENT:return
	var count:=events.size()
	var started:=Time.get_ticks_usec()
	var bars:=strike(actor)
	for pos:Vector3 in [Vector3(.46,1,-1),Vector3(.26,.693,-1)]:
		actor.origin=SASH_POSE*pos
		bars=bars and strike(actor)
	print("CASEMENT three_dividers_us=",Time.get_ticks_usec()-started)
	var damage_to_trim:int=game.world_attack.durability.damage(trim.key,120)
	check(bars and damage_to_trim==90 and events.size()==count,"three hatchet hits on the wooden dividers leave 30 of 120")
	actor.origin=SASH_POSE*Vector3(.26,1,-1)
	var cracked:=strike(actor)
	print("CASEMENT four_hits_us=",Time.get_ticks_usec()-started," frame_damage=",game.world_attack.durability.damage(trim.key,120))
	check(cracked and events.size()==count+1 and events.back()[4].get("stage")==1 and game.world_attack.durability.damage(trim.key,120)==90,"the same hatchet cracks the glass from inside without taking the last 30 wood health")
	if events.size()!=count+1:return
	if game.camera:
		game.camera.position=SASH_POSE*Vector3(0,1,-1.7)
		game.camera.look_at(SASH_POSE*Vector3.UP)
		await capture("casement-cracked")
	var saved:=combat.glass.capture_snapshot()
	check(combat.glass.restore_snapshot(saved) and window.is_instance_visual_hidden(1) and not sash.is_instance_visual_hidden(1),"casement and stock window with the same placement number restore independently")
	actor=melee_actor(0,SASH_POSE*Vector3(.26,1,1))
	check(strike(actor) and sash.is_instance_visual_hidden(1) and events.back()[4].get("stage")==2,"an outside punch finishes the casement")
	var frame:MeshInstance3D=combat.glass.visuals.get(-1)
	check(frame!=null and frame.mesh.get_surface_count()==3 and frame.get_parent()==sash,"the broken casement retains timber, iron and brass")
	if game.camera:await capture("casement-broken")
	check(not strike(actor) and game.world_attack.durability.damage(trim.key,120)==90,"an open casement cannot charge another wood hit")
	sash.remove_instances(PackedInt64Array([1]))
	check(combat.glass.records.size()==2 and window.is_instance_visual_hidden(1),"removing the casement preserves both stock windows")

func measure() -> void:
	var pool := combat.holes
	var start_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var start_bytes := OS.get_static_memory_usage()
	for i in 96: pool.add(Vector3(i*.01, 1, 0), Vector3.BACK)
	var fresh := int(Performance.get_monitor(Performance.OBJECT_COUNT)) - start_objects
	var growth := OS.get_static_memory_usage() - start_bytes
	var start := Time.get_ticks_usec()
	for i in 4800: pool.add(Vector3(i%96*.01, 1, 0), Vector3.BACK)
	var placement := Time.get_ticks_usec() - start
	start = Time.get_ticks_usec()
	for i in 1200: pool._process(.01)
	var update := Time.get_ticks_usec() - start
	var sample := {"position":Vector3(.4,1,.1), "normal":Vector3.BACK, "collider":window, "rid":window.collision_body_for(1)}
	start = Time.get_ticks_usec()
	for i in 2400: combat.firearm_target(sample, Vector3.FORWARD)
	print("SURFACE_COST add4800_us=", placement, " tick1200_us=",update,
		" classify2400_us=",Time.get_ticks_usec()-start," pool=",pool.get_child_count(),
		" new_objects=",fresh," bytes=",growth," peak=",OS.get_static_memory_peak_usage())
	pool.clear()

func capture(label: String) -> void:
	if DisplayServer.get_name()=="headless": return
	var gpu := 0.0
	var cpu := 0.0
	for i in 30:
		await RenderingServer.frame_post_draw
		if i >= 10:
			gpu += RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())
			cpu += RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid())
	print("SURFACE_VIEW ",label," gpu_ms=",gpu/20," cpu_ms=",cpu/20," calls=",Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
	if output: root.get_texture().get_image().save_png(output.path_join(label+".png"))

func run() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="): output = arg.trim_prefix("--check-evidence-dir=")
	seed(802)
	root.add_child(game)
	for child in [game.player, game.terrain, game.structures, game.world_vehicle, combat]: game.add_child(child)
	combat.set_physics_process(false)
	combat.game = game
	game.combat = combat
	game.world_attack.game = game
	game.world_attack.durability = ClassDB.instantiate("NativeWorldDurability")
	assert(game.structures.prepare())
	window = Windows.register(game.structures).collection
	var sash:=place_casement(game)
	door = Doors.register(game.structures).collection
	var before_setup:=Time.get_ticks_usec()
	combat.prepare_impacts()
	print("IMPACT_PREPARATION us=",Time.get_ticks_usec()-before_setup)
	combat.session_effect = func(e: Array): events.append(e)
	place(window, 1, Transform3D.IDENTITY)
	place(window, 2, Transform3D(Basis(Vector3.UP, PI/2).scaled(Vector3(1,1,.5)),Vector3(-3,0,0)))
	place(door, 3, Transform3D(Basis.IDENTITY, Vector3(3,0,0)))
	var blocks = game.structures.blocks
	var wall: int = blocks.encode_block(1,0,2)
	var panel: int = blocks.encode_block(9,0,1)
	check(blocks.set_cells(PackedInt32Array([0,1,-2,wall, 5,1,0,panel, 5,0,0,panel, 5,-1,0,wall, 7,1,0,panel, 7,0,0,wall])),"native cover")
	if DisplayServer.get_name()!="headless":
		RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
		var camera := Camera3D.new()
		game.add_child(camera)
		game.camera=camera
		camera.position=Vector3(.55,1.25,2.1)
		camera.look_at(Vector3(0,1,0))
		var light := DirectionalLight3D.new()
		game.add_child(light)
		light.rotation_degrees=Vector3(-30,25,0)
	for i in 12: await physics_frame
	var from := Vector3(.4,1.15,1)
	var cell := Vector3i(0,1,-2)
	check(combat.projectile_surfaces,"surface damage starts enabled without a launch argument")
	combat.set_projectile_surfaces(false)
	shoot(from)
	shoot(from)
	check(combat.glass.stage(1)==0 and damage(cell)==0 and combat.holes.holes.size()==2,"standard shots stop at intact glass")
	var enable_bytes:=OS.get_static_memory_usage()
	var enable_objects:=int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var enable_start:=Time.get_ticks_usec()
	combat.set_projectile_surfaces(true)
	print("SURFACE_ENABLE us=",Time.get_ticks_usec()-enable_start," bytes=",OS.get_static_memory_usage()-enable_bytes," objects=",int(Performance.get_monitor(Performance.OBJECT_COUNT))-enable_objects)
	events.clear()
	await process_frame
	measure()
	await process_frame
	await capture("intact")
	var vehicle := RigidBody3D.new()
	vehicle.freeze=true
	game.add_child(vehicle)
	game.world_vehicle.car=vehicle
	vehicle.position=Vector3(10,1,0)
	combat.impact({"collider":vehicle,"position":vehicle.position+Vector3.BACK,"normal":Vector3.BACK},Vector3.FORWARD)
	var dent = combat.holes.holes.back().node if not combat.holes.holes.is_empty() else null
	vehicle.position.x+=1
	await process_frame
	await process_frame
	check(dent!=null and is_equal_approx(dent.global_position.x,11),"vehicle carries its impact")
	vehicle.free()
	await process_frame
	await process_frame
	check(dent!=null and not dent.visible,"retired vehicle loses the mark")
	combat.holes.clear()
	shoot(Vector3(3.5,1,1),Vector3.FORWARD,9)
	var mark = combat.holes.holes.back().node if not combat.holes.holes.is_empty() else null
	place(door, 3, Transform3D(Basis.IDENTITY,Vector3(4,0,0)))
	await process_frame
	await process_frame
	check(mark != null and is_equal_approx(mark.global_position.x,4.5), "marks follow the moving door")
	door.remove_instances(PackedInt64Array([3]))
	await process_frame
	await process_frame
	check(mark!=null and not mark.visible,"removed door leaves no floating mark")
	shoot(from)
	var glass = combat.get("glass")
	check(glass!=null and glass.stage(1)==1 and damage(cell)==0, "first shot cracks glass and stops")
	var overlay:MeshInstance3D=glass.visuals.get(1)
	await capture("cracked")
	shoot(from)
	check(glass!=null and glass.stage(1)==2 and window.is_instance_visual_hidden(1) and damage(cell)>0 and damage(cell)<18,"second shot breaks glass and reaches cover at reduced damage")
	check(is_instance_valid(overlay) and overlay==glass.visuals.get(1) and overlay.mesh==glass.frame and overlay.custom_aabb==AABB(),"shattering reuses one visible frame with its full bounds")
	await capture("broken")
	var prior := damage(cell)
	combat.set_projectile_surfaces(false)
	shoot(from)
	check(glass.stage(1)==2 and damage(cell)==prior+18,"saved opening stays open with trial off")
	combat.set_projectile_surfaces(true)
	prior=damage(cell)
	shoot(from)
	check(damage(cell)==prior+18,"clear opening no longer absorbs a shot")
	prior=damage(cell)
	shoot(Vector3(.01,1.15,1))
	check(damage(cell)==prior,"centre rail remains solid")
	var rail:MeshInstance3D=combat.holes.holes.back().node
	check(rail.mesh!=null and absf(rail.global_position.z-.083)<.001,"flat mark rests on the recessed timber rail")
	for y in [.29,.55,.81]:
		shoot(Vector3(.95,y,1))
	await capture("frame")
	window.set_removal_protected(2,true)
	shoot(Vector3(-2,1.2,.25),Vector3.LEFT)
	check(glass!=null and glass.stage(2)==0, "protected glazing resists damage")
	window.set_removal_protected(2,false)
	shoot(Vector3(-2,1.2,.25),Vector3.LEFT,9)
	check(glass!=null and glass.stage(2)==1, "rotated narrow window accepts pistol hit")
	game.ready_for_shot=false
	shoot(Vector3(-2,1.2,.25),Vector3.LEFT,9)
	game.ready_for_shot=true
	check(glass!=null and glass.stage(2)==1 and combat.projectiles.is_empty(),"unready collision refuses a second hit")
	shoot(Vector3(5.5,2,.5),Vector3.DOWN)
	check(damage(Vector3i(5,1,0),60)==18 and damage(Vector3i(5,0,0),60)>0 and damage(Vector3i(5,0,0),60)<18 and damage(Vector3i(5,-1,0))==0,"thin timber spends the only penetration")
	shoot(Vector3(7.5,2,.5),Vector3.DOWN,9)
	check(damage(Vector3i(7,0,0))==0,"pistol stops in timber")
	shoot(Vector3(7.5,2,.5),Vector3.DOWN,7,.005)
	combat.step_projectiles(.01)
	check(damage(Vector3i(7,0,0))>0 and damage(Vector3i(7,1,0),60)==28,"tick boundary cannot double-hit timber")
	var full: int=blocks.encode_block(1,0,1)
	var steel: int=blocks.encode_block(9,0,3)
	blocks.set_cells(PackedInt32Array([9,1,0,full, 9,0,0,wall, 11,1,0,steel, 11,0,0,wall]))
	shoot(Vector3(9.5,2.1,.5),Vector3.DOWN,8)
	shoot(Vector3(11.5,2.1,.5),Vector3.DOWN,8)
	check(damage(Vector3i(9,0,0))==0 and damage(Vector3i(11,0,0))==0,"solid wood and metal stop automatic rifle fire")
	var backing = combat.holes.holes.back().node
	blocks.set_cells(PackedInt32Array([11,1,0,0]))
	check(not backing.visible,"a demolished block leaves no floating mark")
	var trees := preload("res://addons/vegetation/vegetation_world.gd").new()
	game.add_child(trees)
	check(trees.enable_trunk_collision(),"native trunk proxy prepared")
	game.vegetation.trunk_collision=trees.trunk_collision
	place(trees.trunk_collision,77,Transform3D(Basis.IDENTITY,Vector3(14,0,0)))
	for i in 12: await physics_frame
	var count: int=combat.holes.holes.size()
	shoot(Vector3(14,1,1))
	var bark = combat.holes.holes.back().node
	check(combat.holes.holes.size()==count+1 and bark.visible and bark.get_child_count()==1,"a native trunk receives a projected impact")
	trees.trunk_collision.remove_instances(PackedInt64Array([77]))
	check(not bark.visible,"harvesting removes the bark mark")
	var rock: Node3D=ClassDB.instantiate("NativeStaticBatch")
	game.add_child(rock)
	game.ground_cover.rock_collision=rock
	check(rock.configure_asset("vegetation/boulder_proxy/v1",BoxMesh.new()) and rock.configure_collision_only() and rock.configure_collision(AABB(Vector3(-.26,-.12,-.2),Vector3(.52,.26,.4)),96,256,16),"native boulder proxy prepared")
	place(rock,78,Transform3D(Basis.IDENTITY,Vector3(16,1,0)))
	for i in 12: await physics_frame
	count=combat.holes.holes.size()
	shoot(Vector3(16,1,1))
	check(combat.holes.holes.size()==count+1 and combat.holes.holes.back().node.visible,"boulder outside the building catalog receives an impact")
	place(door,4,Transform3D(Basis.IDENTITY,Vector3(19,0,0)))
	blocks.set_cells(PackedInt32Array([19,1,-2,wall]))
	for i in 12: await physics_frame
	var doorstep := Vector3(19.5,1.1,1)
	var behind := Vector3i(19,1,-2)
	game.doors.reinforced=true
	shoot(doorstep)
	check(damage(behind)==0,"a reinforced door stops the rifle without consuming the lock")
	game.doors.reinforced=false
	shoot(doorstep)
	check(damage(behind)==5,"a plain wooden door transmits one reduced rifle hit")
	if glass!=null:
		var saved: PackedByteArray = glass.capture_snapshot()
		check(glass.restore_snapshot(PackedByteArray()) and not window.is_instance_visual_hidden(1),"empty legacy state restores intact window")
		var broken := false
		for e in events:
			if e[0]=="impact" and e[4].get("stage")==2:
				var wire=preload("res://addons/addon_network_peer/wire.gd")
				var packed: PackedByteArray=wire.encode_value(["action_fx",e])
				check(not packed.is_empty(),"window transition fits the session wire")
				combat.present_session_effect(e)
				combat.present_session_effect(e)
				broken=glass.stage(1)==2
		check(broken and damage(cell)==prior,"host break replay is idempotent and grants no damage")
		check(glass.restore_snapshot(saved) and glass.stage(1)==2 and glass.stage(2)==1,"save restores independent crack and break")
		check(not glass.restore_snapshot(saved.slice(1)) and glass.capture_snapshot()==saved,"malformed state is rejected atomically")
		await test_casement(sash)
		await melee_windows(from)
		window.remove_instances(PackedInt64Array([1,2]))
		await process_frame
		check(glass.capture_snapshot().is_empty(),"removed windows retire their damage")
	combat.session_effect=Callable()
	combat.effects.free()
	game.free()
	await process_frame
	print("PROJECTILE_SURFACES failures=",failures)
	quit(1 if failures else 0)
