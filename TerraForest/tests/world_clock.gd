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
	await live_turns()
	if failures.is_empty():
		print("WORLD_CLOCK passed frames=",frames.size()," authority=",due.size()," capacity=128")
	else:
		print("WORLD_CLOCK rejected ",failures)
	quit(int(not failures.is_empty()))

func live_turns() -> void:
	var prior := Engine.physics_ticks_per_second
	var host := Context.new()
	var other := Context.new("server")
	var car := RefCounted.new()
	var log := PackedInt64Array()
	var ticks := PackedInt32Array()
	var observe := func(frame: int, delta: float) -> void:
		log.append(frame)
		check(not host.advance_host(delta), "recursive host call")
	var deliver := func(tick: int, delta: float) -> void:
		check(is_equal_approx(delta, 1.0 / 30), "authority interval")
		ticks.append(tick)
		check(not host.advance_host(delta), "authority reentry")
	host.physics_tick.connect(observe)
	host.authority_tick.connect(deliver)
	check(not host.start_host(null, 60, 30) and host.start_host(self, 60, 30), "bind live host")
	check(not host.start_simulation() and not other.start_host(self, 60, 30), "no clock takeover")
	await process_frame
	check(not host.advance_host(1.0 / 30), "out of physics")
	await physics_frame
	for bad: float in [0.0, -1.0, NAN, INF, 60.01]:
		check(not host.advance_host(bad), "bad elapsed time")
	check(host.advance_simulation(1.0 / 30) == 0 and ticks.is_empty() and log.is_empty(), "manual bypass")
	check(host.advance_host(1.0 / 60) and not host.advance_host(1.0 / 60), "first turn only")
	check(ticks.is_empty() and log.size() == 1, "duplicate cannot advance time")
	check(host.schedule_physics(car, 120), "admit demand")
	car = null
	check(not host.advance_host(.2) and Engine.physics_ticks_per_second == 120, "no expiry on rejected turn")
	await physics_frame
	check(host.advance_host(1.0 / 120) and Engine.physics_ticks_per_second == 60, "expire on admitted turn")
	check(ticks.is_empty(), "preserve fractional interval")
	await physics_frame
	check(host.advance_host(1.0 / 60) and ticks == PackedInt32Array([1]), "next delivery")
	check(log.size() == 3 and log[2] == log[0] + 2, "one physical delivery per turn")
	host.physics_tick.disconnect(observe)
	host.authority_tick.disconnect(deliver)
	host.stop_simulation()
	check(not host.advance_host(1.0 / 60), "retired live host")
	check(host.start_simulation() and not host.start_host(self, 60, 30), "manual ownership")
	check(host.advance_simulation(1.0 / 60) == 0 and host.advance_simulation(1.0 / 60) == 1, "manual substeps")
	host.close()
	check(not host.start_host(self, 60, 30), "closed world")
	check(other.start_host(self, 30, 30), "server ownership")
	await physics_frame
	check(other.advance_host(1.0 / 30) and not other.advance_host(1.0 / 30) and other.authority_ticks == 1,
			"dedicated delivery")
	other.physics_tick.connect(other.stop_simulation.unbind(2), CONNECT_ONE_SHOT)
	await physics_frame
	check(not other.advance_host(1.0 / 30) and other.authority_ticks == 1, "stop inside physics")
	check(other.start_host(self, 30, 30), "restart after stop")
	other.authority_tick.connect(other.stop_simulation.unbind(2), CONNECT_ONE_SHOT)
	await physics_frame
	check(not other.advance_host(.2) and other.authority_ticks == 1 and other.dropped_authority_ticks == 2,
			"stop during bounded catch-up")
	other.close()
	check(Engine.physics_ticks_per_second == prior, "release live clock")
