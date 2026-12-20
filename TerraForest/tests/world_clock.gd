# SPDX-License-Identifier: 0BSD
extends SceneTree
## Exercise the shipped clock and public host API without an instrumented engine.
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const Vehicle = preload("res://addons/tf_vehicles/vehicle_client.gd")
const Population = preload("res://addons/tf_actors/actor_population.gd")
var failures := PackedStringArray()
var frames := PackedInt64Array()
var due := PackedInt32Array()

func _initialize() -> void:
	run.call_deferred()

func check(ok: bool, label: String) -> void:
	if not ok:
		failures.append(label)

func physics(frame: int, _delta: float) -> void:
	check(frames.is_empty() or frame == frames[-1]+1,"nonconsecutive physics")
	frames.append(frame)

func authority(tick: int, delta: float) -> void:
	check(tick == due.size()+1 and is_equal_approx(delta,1.0/30),"authority order")
	due.append(frames.size())

func advance(clock: Context, rate: int) -> void:
	# Exactly one authority interval at this demand.
	for i in range(rate / 30):
		await physics_frame
		check(Engine.physics_ticks_per_second == rate,"unexpected rate")
		clock.advance_simulation(1.0/rate)

func capacity(clock: Context) -> void:
	var owners: Array[RefCounted] = []
	for i in 128:
		owners.append(RefCounted.new())
		check(clock.schedule_physics(owners[i],90),"full roster")
	var extra := RefCounted.new()
	check(not clock.schedule_physics(extra,120) and Engine.physics_ticks_per_second == 90,"overflow")
	check(clock.schedule_physics(owners[0],120) and Engine.physics_ticks_per_second == 120,"update at capacity")
	owners[0] = null
	check(clock.schedule_physics(extra,75) and Engine.physics_ticks_per_second == 90,"recover expired slot")
	owners.clear()
	check(clock.schedule_physics(extra,0) and Engine.physics_ticks_per_second == 60,"drain")

func run() -> void:
	var prior := Engine.physics_ticks_per_second
	var host := Context.new()
	var server := Context.new("server")
	var car := Vehicle.new()
	root.add_child(car)
	var actor := Population.new()
	check(host.start_simulation(60,30) and not server.start_simulation(30,30),"exclusive host")
	host.physics_tick.connect(physics)
	host.authority_tick.connect(authority)
	# The host requests for the population. The vehicle uses its real exit hook.
	car.physics_schedule = host.schedule_physics
	check(host.schedule_physics(actor,90) and car.physics_schedule.call(car,120),"admission")
	await advance(host,120)
	root.remove_child(car)
	check(Engine.physics_ticks_per_second == 90,"vehicle departure")
	car.free()
	await advance(host,90)
	actor = null
	host.advance_simulation(0.0) # Expire the population without advancing time.
	await advance(host,60)
	check(frames.size() == 9 and due == PackedInt32Array([4,7,9]) and host.dropped_authority_ticks == 0,
			"physics or authority duplicated across demand changes")
	capacity(host)
	host.close()
	check(server.start_simulation(30,30) and not host.schedule_physics(root,120),"ownership transfer")
	server.authority_tick.connect(server.stop_simulation.unbind(2),CONNECT_ONE_SHOT)
	check(server.advance_simulation(.2) == 1 and server.dropped_authority_ticks == 2,"shutdown during catch-up")
	server.close()
	check(Engine.physics_ticks_per_second == prior,"restore")
	if failures.is_empty():
		print("WORLD_CLOCK passed frames=",frames.size()," authority=",due.size()," capacity=128")
	else:
		print("WORLD_CLOCK rejected ",failures)
	quit(int(not failures.is_empty()))
