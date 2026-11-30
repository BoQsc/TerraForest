# SPDX-License-Identifier: 0BSD
extends SceneTree
const Context = preload("res://addons/tf_runtime/engine/world_context.gd")
const Vehicles = preload("res://addons/tf_vehicles/vehicle_world.gd")
const Command = preload("res://addons/tf_runtime/api/command.gd")
var failures := 0
var checks := 0
func check(value: bool, message: String) -> void:
	checks += 1
	if not value: failures += 1
	print("PASS " if value else "FAIL ",message)
func _initialize() -> void: run.call_deferred()

func fixture() -> Dictionary:
	var context := Context.new("server")
	var vehicle := Vehicles.new(); root.add_child(vehicle)
	var ready := vehicle.initialize_native()
	var pose := Transform3D(Basis.IDENTITY,Vector3(100,50,100))
	var identity: int = vehicle.fleet.spawn_module(pose,"example.fixture.v1",PackedByteArray([9,2,6])) if ready else 0
	for actor: int in [11,22]: ready = vehicle.register_actor(actor,func()->Vector3:return pose.origin) and ready
	var revision := func()->int:return vehicle.seat_revision
	ready = context.commands.register(vehicle.claim_seat,revision,&"vehicles") and ready
	ready = context.commands.register(vehicle.release_seat,revision,&"vehicles") and ready
	var started: Dictionary = context.packages.start_project()
	var entries: Array = context.packages.entries("transport.adapter")
	var adapter: RefCounted
	for entry: Dictionary in entries:
		if entry.id == "example.loopback": adapter = entry.value
	if adapter != null:
		adapter.peer_disconnected.connect(vehicle.release_seat)
	return {"context":context,"vehicle":vehicle,"adapter":adapter,"identity":identity,"ready":ready and started.ok and identity>0}

func packet(adapter: RefCounted, id: int, handler: Callable, args: Array, revision: int) -> PackedByteArray:
	var operation: StringName = preload("res://addons/tf_runtime/engine/command_dispatch.gd").operation_for(handler,&"vehicles")
	return adapter.encode(Command.new(id,operation,args,revision))

func dispose(value: Dictionary) -> void:
	value.context.close(); value.vehicle.free()

func run() -> void:
	var automatic := Context.new("server")
	automatic.packages.start_project()
	var discovered: Array = automatic.packages.entries("transport.adapter")
	var integrated: RefCounted
	for entry: Dictionary in discovered:
		if entry.id=="example.loopback": integrated=entry.value
	check(integrated!=null and integrated.admit(50,99),"the real addon attaches to its owning commands during activation with no host-side addon ID branch")
	automatic.close()
	var first := fixture()
	var commands: RefCounted = first.context.commands
	var idle_available: bool = commands.has_method("authority_idle")
	check(idle_available,"command boundary exposes its actual idle state for safe external adapter lifecycle")
	check(first.ready and first.adapter != null,"an independent loopback addon is discovered and attached to existing headless authority")
	if first.adapter == null or not idle_available: dispose(first); finish(); return
	var wire: RefCounted = first.adapter
	var vehicle: Node = first.vehicle
	var saved: PackedByteArray = vehicle.capture_snapshot()
	check(commands.authority_idle() and wire.admit(1,11) and wire.admit(2,22),"host admission binds independent peers to authoritative actors")
	check(not wire.admit(1,22) and not wire.admit(3,11),"duplicate peer and live actor takeover are refused")
	var claim := packet(wire,1,vehicle.claim_seat,[first.identity],0)
	var events: Array = []
	var observer := func(_actor:int,_op:StringName,_id:int,_result:Dictionary)->void:
		events.append({"idle":commands.authority_idle(),"disable":first.context.packages.disable("example.loopback").ok})
	commands.committed.connect(observer)
	var accepted: Dictionary = wire.receive(1,claim)
	check(accepted.ok and vehicle.occupant(first.identity)==11,"a serialized command reaches the actual native-backed seat authority")
	check(events.size()==1 and not events[0].idle and not events[0].disable and first.context.packages.is_active("example.loopback"),"in-flight publication refuses adapter disable without disturbing the accepted command")
	check(wire.receive(1,claim)==accepted and events.size()==1,"duplicate wire delivery returns its original receipt without a second mutation/event")
	check(wire.receive(2,claim).reason=="stale_revision" and vehicle.occupant(first.identity)==11,"stale second-peer input leaves authority unchanged")
	var competing := packet(wire,1,vehicle.claim_seat,[first.identity],1)
	check(not wire.receive(2,competing).ok and vehicle.occupant(first.identity)==11,"contested ownership is refused by the same domain handler")
	check(wire.receive(1,packet(wire,2,vehicle.release_seat,[],1)).ok and vehicle.occupant(first.identity)==0,"the original reflected boolean release handler works through the adapter")
	var reclaimed := packet(wire,1,vehicle.claim_seat,[first.identity],2)
	var claimed: Dictionary = wire.receive(2,reclaimed)
	check(claimed.ok and vehicle.occupant(first.identity)==22,"a refused request ID can retry against the next valid revision")
	check(wire.receive(2,competing).reason=="conflicting_retry","a changed payload cannot reuse a committed request ID")
	check(wire.receive(1,packet(wire,4,vehicle.release_seat,[],3)).reason=="skipped_request","out-of-order request IDs are refused without consuming the gap")
	check(wire.disconnect_peer(2) and vehicle.occupant(first.identity)==0,"disconnect releases the host-owned seat through the actual host callback")
	check(wire.admit(2,22,true) and wire.receive(2,reclaimed)==claimed and vehicle.occupant(first.identity)==0,"explicit reconnect preserves retry history without repeating the old claim")
	var rejoined := packet(wire,2,vehicle.claim_seat,[first.identity],4)
	check(wire.receive(2,rejoined).ok and vehicle.occupant(first.identity)==22,"a resumed actor continues with its next ordered command")
	var oversized := PackedByteArray(); oversized.resize(Command.MAX_PACKET_BYTES+1)
	var revision: int = vehicle.seat_revision
	check(wire.receive(2,oversized).reason=="invalid_packet" and wire.receive(2,var_to_bytes([1,3,&"vehicles.release_seat",revision,[],11])).reason=="invalid_packet" and vehicle.seat_revision==revision,"oversized packets and actor fields in command payloads cannot mutate authority")
	check(wire.receive(999,rejoined).reason=="peer_unavailable","a packet cannot supply its own admitted peer identity")
	check(vehicle.capture_snapshot()==saved,"transport-shaped seat operations preserve canonical native fleet bytes")
	var transcript: Array[Dictionary] = wire.transcript()
	var borrowed: Array[Dictionary] = wire.transcript(); borrowed[0].actor=999
	check(wire.transcript()[0].actor==11,"readback cannot alter the recorded command history")
	commands.committed.disconnect(observer); observer=Callable()
	var second := fixture()
	check(second.ready and second.adapter != null,"a second independent headless host uses the same addon without presentation services")
	var replayed: Dictionary = second.adapter.replay(transcript)
	check(replayed.ok and replayed.events==transcript.size() and second.adapter.transcript()==transcript,"recorded admission/commands/disconnect/reconnect reproduce every result through the same handlers")
	check(second.vehicle.seat_revision==revision and second.vehicle.actor_seat(22)==vehicle.actor_seat(22) and second.vehicle.capture_snapshot()==saved,"replay produces equal authority ownership/revision and exact native persistent bytes")
	check(not second.adapter.replay(transcript).ok,"replay cannot reset or overwrite a live command stream")
	check(first.context.packages.disable("example.loopback").ok and vehicle.occupied_vehicle_ids().is_empty() and wire.receive(2,rejoined).reason=="adapter_unavailable","disabling the addon detaches peers and makes retained old instances inert")
	check(first.context.packages.is_active("terraforest.vehicle_runtime") and first.context.packages.activate("example.loopback").ok,"disabling a transport addon preserves domain providers and it can reactivate independently")
	var fresh: RefCounted = first.context.packages.entries("transport.adapter")[0].value
	fresh.peer_disconnected.connect(vehicle.release_seat)
	check(fresh!=wire and fresh.admit(7,22,true) and fresh.receive(7,rejoined).ok and vehicle.occupied_vehicle_ids().is_empty(),"reactivation binds a fresh adapter while the host retains old receipts safely")
	check(vehicle.capture_snapshot()==saved,"disable/reactivate never rewrites saved vehicle content")
	var bounded := fixture()
	var external := RefCounted.new()
	var deferred: Array = []
	var external_observer := func(_actor:int,_op:StringName,_id:int,_result:Dictionary)->void:deferred.append(bounded.context.packages.disable("example.loopback").ok)
	bounded.context.commands.committed.connect(external_observer)
	var external_operation: StringName = bounded.context.commands.operation_for(bounded.vehicle.claim_seat,&"vehicles")
	check(bounded.context.commands.bind_actor(external,11) and bounded.context.commands.execute(external,Command.new(1,external_operation,[bounded.identity],0)).ok and deferred==[false],"another command consumer also defers addon disable until shared publication is idle")
	bounded.context.commands.committed.disconnect(external_observer); external_observer=Callable()
	bounded.context.commands.unbind_actor(external); bounded.vehicle.release_seat(11)
	for index: int in range(256): bounded.adapter.admit(0,0)
	check(bounded.adapter.transcript().size()==256 and not bounded.adapter.admit(1,11) and bounded.vehicle.occupied_vehicle_ids().is_empty(),"recording capacity is bounded and exhaustion refuses work before mutation")
	dispose(bounded); dispose(second); dispose(first)
	check(wire.receive(2,rejoined).reason=="adapter_unavailable","closed host leaves no usable adapter authority")
	finish()

func finish() -> void:
	print("ADDON_LOOPBACK checks=",checks," failures=",failures)
	quit(int(failures>0))
