# SPDX-License-Identifier: 0BSD
## Fixed native placements and vehicle controller. No world files, user input or editor.
extends SceneTree

const Doors = preload("res://addons/structures/door_catalog.gd")
const Furniture = preload("res://addons/structures/furniture_catalog.gd")
const Storage = preload("res://addons/structures/storage_catalog.gd")
const ModelBake = preload("res://addons/tf_runtime/engine/model_bake.gd")
const Cache = preload("res://addons/tf_ranger/parked_prototype_cache.gd")
const N := 8
const STEPS := 144
var folder := ""
var errors := 0
var render := false
var camera := Camera3D.new()

class Fixture extends Node:
	var terrain := {"changed_since_save":false}
	var persistence := self
	var structures = preload("res://addons/structures/structures_world.gd").new()
	func register_components(_components: Array) -> bool:
		return true

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):
			folder = arg.trim_prefix("--check-evidence-dir=")
	render = "--isolated-render" in args
	if not "--temporary" in args or folder.is_empty():
		quit(2)
		return
	run.call_deferred()

func check(ok: bool, what: String) -> void:
	if not ok:
		errors += 1
		push_error(what)

func light() -> void:
	root.add_child(camera)
	camera.fov = 43
	camera.look_at_from_position(Vector3(3.2,3.8,11),Vector3(-0.2,0.55,-0.6))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("a6baca")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("e9edff")
	env.ambient_light_energy = 0.62
	camera.environment = env
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-48,-34,0)
	sun.shadow_enabled = true
	sun.light_energy = 1.65
	root.add_child(sun)
	var ground := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(70,80)
	ground.mesh = plane
	ground.position.y = -0.003
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("998e7c")
	ground.material_override = mat
	root.add_child(ground)

func shot(file: String) -> void:
	if not render:return
	await RenderingServer.frame_post_draw
	var bytes := root.get_texture().get_image().save_jpg_to_buffer(.92)
	check(bytes.size()>4096 and bytes.size()<2*1024*1024,"capture size")
	if bytes.size()<2*1024*1024:
		FileAccess.open(folder.path_join(file+".jpg"), FileAccess.WRITE).store_buffer(bytes)

func ray(a: Vector3,b: Vector3,layer := 2) -> Dictionary:
	return root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(a,b,layer))

func interactions(entries: Array, car: RigidBody3D) -> void:
	var batch: Node3D = entries[1].collection
	var chest := preload("res://addons/structures/props/chest_motion.gd").new()
	var before: PackedByteArray = batch.capture_snapshot()
	var original: RID = batch.collision_body_for(1)
	var obstruction := StaticBody3D.new()
	var shelf := CollisionShape3D.new()
	var shelf_shape := BoxShape3D.new()
	shelf_shape.size = Vector3(1.5,.1,.4)
	shelf.shape = shelf_shape
	obstruction.add_child(shelf)
	obstruction.collision_layer = 2
	obstruction.position = Vector3(-1.6,1.15,0)
	root.add_child(obstruction)
	await physics_frame
	await physics_frame
	chest.open(batch,1)
	check(chest.rig==null and not batch.is_instance_visual_hidden(1),"overhead obstruction keeps the closed chest visible")
	obstruction.free()
	await physics_frame
	chest.open(batch,1)
	check(batch.is_instance_visual_hidden(1) and chest.rig!=null,"only one chest while open")
	if chest.rig!=null:
		chest.tween.custom_step(.32)
		await physics_frame
		await physics_frame
		check(chest.rig.get_node("Hinge").rotation.x < -1.3,"lid lifts toward back")
		check(ray(Vector3(-1.6,1.12,.8),Vector3(-1.6,1.12,-.7)).get("collider")==chest.lid,"raised lid intercepts ray")
		check(ray(Vector3(-1.6,.33,1),Vector3(-1.6,.33,0)).get("rid")==original,"native chest remains selectable")
		chest.close()
		chest.tween.custom_step(.12)
		chest.open(batch,1)
		chest.tween.custom_step(.32)
		check(batch.is_instance_visual_hidden(1),"reopening cancels closing")
	var shape_counts := []
	for i in [2,3,4]:
		var entry: Dictionary = entries[i]
		var rid: RID = entry.collection.collision_body_for(1)
		var count := PhysicsServer3D.body_get_shape_count(rid)
		shape_counts.append(count)
		check(count==entry.mesh.get_meta("collision_boxes").size(),"native compound collision")
		for box: AABB in entry.mesh.get_meta("collision_boxes"):
			check(box.has_volume() and entry.mesh.get_aabb().grow(.001).encloses(box),"box fits model")
	print("SHAPES ",shape_counts)
	check(ray(Vector3(0,1,0),Vector3(0,.5,0)).get("collider")==entries[2].collection,"solid tabletop")
	check(ray(Vector3(0,.33,1),Vector3(0,.33,-1)).is_empty(),"clear below table")
	check(ray(Vector3(1.55,1,0),Vector3(1.55,.18,0)).get("collider")==entries[3].collection,"solid seat")
	check(ray(Vector3(3,.6,1),Vector3(3,.6,-1)).get("collider")==entries[4].collection,"solid back of case")
	var chassis: CollisionShape3D = car.get_node("ChassisCollision")
	for sign_z in [-1,1]:
		var bumper := ray(car.to_global(Vector3(0,.4,3*sign_z)),car.to_global(Vector3(0,.4,sign_z)),1)
		check(bumper.get("collider")==car and absf(car.to_local(bumper.position).z-chassis.position.z-sign_z*chassis.shape.size.z/2)<.01,"front and rear bumper contacts")
	for i in 4:
		var wheel: MeshInstance3D = car.wheel_spin_pivots[i].get_node("Visual")
		var box := wheel.transform*wheel.get_aabb()
		check(absf(box.size.y-.932)<.015 and absf(box.get_center().y)<.01,"wheel fit and radius "+str(box))
		check(absf(car.wheel_spin_pivots[i].rotation.x)>.01 and (i>=2)==is_zero_approx(car.wheel_steer_pivots[i].rotation.y),"front steering and wheel roll")
	var door: MeshInstance3D = car.driver_door_visual
	var closed := door.global_transform
	var center := door.get_aabb().get_center()
	car.open_driver_door()
	car._door_tween.custom_step(1.4)
	var gap := car.to_local(door.to_global(center)).x-car.to_local(closed*center).x
	print("SUV door clearance ",gap," chassis ",chassis.shape.size)
	check(car.driver_door_open and gap>.25,"driver door swings away from cabin")
	camera.look_at_from_position(Vector3(2.5,2.1,7.7),Vector3(-.2,1.05,3.2))
	await shot("open")
	car.hide()
	camera.look_at_from_position(Vector3(-.65,1.8,2.35),Vector3(-1.6,.68,0))
	await shot("lid")
	car.close_driver_door()
	car._door_tween.custom_step(1.1)
	check(not car.driver_door_open and closed.is_equal_approx(door.global_transform),"driver door closes flush")
	chest.close()
	if chest.tween:chest.tween.custom_step(.32)
	await process_frame
	check(not batch.is_instance_visual_hidden(1) and not is_instance_valid(chest.rig) and before==batch.capture_snapshot(),"chest restores one native model and unchanged placement")

class Viewer extends Node:
	# Load the two inventory screens only after sampling the placement fixture.
	var player_hud = load("res://addons/player_runtime/player_hud.gd").new()
	var ui = load("res://addons/player_runtime/storage.gd").new()
	func _clear_motion() -> void:
		pass

func shared_chest(batch: Node3D) -> void:
	# Two independent local presentations of a confirmed shared open. The
	# coop_containers probe exercises the host's decision and stale requests.
	const Rules = preload("res://addons/player_runtime/container_rules.gd")
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	var saved := PackedByteArray()
	var placement: PackedByteArray = batch.capture_snapshot()
	var viewers := []
	for i in 2:
		var viewer := Viewer.new()
		viewers.append(viewer)
		root.add_child(viewer)
		viewer.add_child(viewer.player_hud)
		var ui = viewer.ui
		ui.game = viewer
		ui.collection = batch
		if i==1:
			var world = preload("res://addons/structures/structures_world.gd").new()
			viewer.add_child(world)
			check(world.prepare(),"second chest scene")
			ui.collection = Storage.register(world).collection
			var pose: PackedFloat32Array = batch.get_instance(1)
			pose[3] += 12 # Separate the two local physics spaces in this fixture.
			check(ui.collection.upsert_instances(PackedInt64Array([1]),pose),"client placement")
		ui.store = ClassDB.instantiate("NativeContainerStore")
		check(ui.store.configure(viewer.player_hud.inventory,Rules.CAPACITY,16,Rules.PICK_ITEM),"stocked chest store")
		viewer.add_child(ui)
		ui.set_process(false)
		if i==0:
			check(ui.store.seed_contents(1,PackedInt64Array([201,7])),"stocked chest")
			saved = ui.store.capture_storage_snapshot()
		else:
			check(ui.store.restore_storage_snapshot(saved),"restore native contents for second viewer")
		ui.present_shared(Storage.KEY,1)
		check(ui.opened and ui.box_state.slots[0].count==7 and ui.collection.is_instance_visual_hidden(1),"shared view opens the correct stocked chest")
		if ui.chest_motion.rig:ui.chest_motion.tween.custom_step(.32)
	for viewer in viewers:
		var ui = viewer.ui
		check(ui.chest_motion.rig!=null and ui.chest_motion.rig.get_node("Hinge").rotation.x < -1.3,"independent shared lid is raised")
		ui.close()
		if ui.chest_motion.tween:ui.chest_motion.tween.custom_step(.32)
		check(not ui.collection.is_instance_visual_hidden(1) and ui.store.capture_storage_snapshot()==saved,"closing preserves saved contents")
		viewer.free()
	check(batch.capture_snapshot()==placement,"shared UI leaves placement bytes intact")

func run() -> void:
	light()
	var fixture := Fixture.new()
	root.add_child(fixture)
	fixture.add_child(fixture.structures)
	check(fixture.structures.prepare(),"structures init")
	var door = preload("res://addons/structures/door_interaction.gd").new()
	var start := Time.get_ticks_usec()
	var bytes := OS.get_static_memory_usage()
	var objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var entries := [Doors.register(fixture.structures),Storage.register(fixture.structures)]
	entries.append_array(Furniture.register(fixture.structures))
	check(entries.size()==5 and door.prepare(fixture),"register five collections")
	var points := [Vector3(-3.7,0,0),Vector3(-1.6,0,0),Vector3(0,0,0),Vector3(1.55,0,0),Vector3(3,0,0)]
	var counts := []
	for i in entries.size():
		var entry: Dictionary = entries[i]
		var mesh: Mesh = entry.mesh
		counts.append([mesh.get_surface_count(),mesh.get_faces().size()/3])
		var ids := PackedInt64Array()
		var poses := PackedFloat32Array()
		for j in N:
			var p: Vector3 = points[i] + Vector3(0,0,-6*j)
			ids.append(j+1)
			var facing := -1 if i==3 or i==4 else 1
			poses.append_array(PackedFloat32Array([facing,0,0,p.x,0,1,0,p.y,0,0,facing,p.z]))
		entry.collection.upsert_instances(ids,poses)
	fixture.structures.set_model_focus(Vector3.ZERO)
	var car: RigidBody3D = load("res://addons/tf_ranger/car.tscn").instantiate()
	car.freeze = true
	# Disable controller polling but leave the chassis in the physics space.
	car.disable_mode = CollisionObject3D.DISABLE_MODE_KEEP_ACTIVE
	car.process_mode = Node.PROCESS_MODE_DISABLED
	car.position = Vector3(-0.7,.716,3.35)
	car.rotation.y = 1.08
	root.add_child(car)
	car.set_controls_enabled(false)
	var parts := ModelBake.visible_parts(car)
	var parked := Cache.parts(parts)
	var setup := {"us":Time.get_ticks_usec()-start,"bytes":OS.get_static_memory_usage()-bytes,
		"objects":int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects,"shapes":counts,
		"live_parts":parts.size(),"parked_parts":parked.size()}
	print("SETUP ", JSON.stringify(setup))
	check(parked.size()==1 and Cache.current,"parked prototype is current")
	var display := Node3D.new()
	display.transform = Transform3D(Basis(Vector3.UP,-.75),Vector3(3.4,.716,-3))
	root.add_child(display)
	for part: Dictionary in parked:
		var visual := MeshInstance3D.new()
		visual.mesh = part.mesh
		visual.material_override = part.material
		visual.transform = part.transform
		display.add_child(visual)
	for frame in 20:
		await physics_frame
		await process_frame
	var active: Dictionary = door.for_collection(door.collection)
	var closed: PackedFloat32Array = door.collection.get_instance(1)
	var body: RID = door.collection.collision_body_for(1)
	check(body.is_valid(),"real door body")
	for entry: Dictionary in entries:
		for id in range(1,N+1):
			check(entry.collection.collision_body_for(id).is_valid(),"resident collision "+str(id))
	var rid := root.get_viewport_rid()
	if render:RenderingServer.viewport_set_measure_render_time(rid,true)
	var cpu := 0
	var draws := []
	var triangles := []
	var gpu := []
	var submit := []
	var frames := []
	var previous := Time.get_ticks_usec()
	var visibility := 0
	var motion := 0
	var busy_objects := int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var peak_objects := 0
	for tick in STEPS:
		start = Time.get_ticks_usec()
		if tick%72==0:
			for id in range(1,N+1):
				check(door.start_swing(active,id,AABB()).ok,"toggle")
		door.update(1.0/60)
		car._front_left_angle = .28*sin(tick*.04)
		car._front_right_angle = car._front_left_angle
		car.linear_velocity = car.global_basis.z * 5.0
		car._update_wheel_visuals(1.0/60)
		cpu += Time.get_ticks_usec()-start
		visibility += active.visuals.size()
		motion += int(door.state.moving_count())
		peak_objects = maxi(peak_objects,int(Performance.get_monitor(Performance.OBJECT_COUNT))-busy_objects)
		if render:await RenderingServer.frame_post_draw
		else:await process_frame
		var now := Time.get_ticks_usec()
		frames.append(now-previous)
		previous = now
		if render:
			gpu.append(RenderingServer.viewport_get_measured_render_time_gpu(rid))
			submit.append(RenderingServer.viewport_get_measured_render_time_cpu(rid))
			draws.append(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
			triangles.append(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	check(door.collection.get_instance(1)==closed and not door.state.is_moving(1),"return to closed")
	check(door.collection.collision_body_for(1)==body and visibility==motion and motion>0,"one moving visual per hinge and stable bodies")
	var metrics := {"ticks":STEPS,"placements":entries.size()*N,"motion":motion,"cpu_us":cpu,"peak_bytes":OS.get_static_memory_peak_usage(),"object_growth":peak_objects,"setup":setup,"gpu":gpu,"submit":submit,"draws":draws,"primitives":triangles,"frame_us":frames}
	FileAccess.open(folder.path_join("cost.json"),FileAccess.WRITE).store_string(JSON.stringify(metrics))
	print("COST ",cpu," us, moving=",motion," peak=",metrics.peak_bytes," objects=",peak_objects)
	await shot("parked")
	await interactions(entries,car)
	car.free()
	display.free()
	camera.look_at_from_position(Vector3(2.4,2.1,8.2),Vector3(0,1,0))
	await shot("closed")
	check(door.start_swing(active,1,AABB()).ok,"reopen")
	for tick in 32:door.update(1.0/60)
	await physics_frame
	await physics_frame
	var mid: Transform3D = door._pose(door.collection.get_instance(1))
	var center := mid*Vector3(.5,1,0)
	var hit := root.world_3d.direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(center+mid.basis.z,center-mid.basis.z,2))
	check(hit.get("rid")==body and door.aimed_id(hit)==1,"intermediate physical and interaction hit")
	await shot("moving")
	shared_chest(entries[1].collection)
	fixture.free()
	await process_frame
	print("WORLD_PROPS failures=",errors)
	quit(0 if errors==0 else 1)
