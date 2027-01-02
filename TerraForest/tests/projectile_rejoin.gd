# SPDX-License-Identifier: 0BSD
extends "res://tests/projectile_surfaces.gd"
## Two isolated native placement sets. Use production ENet, session activation,
## the control lane and a retained invitation. No world files or user input.
const Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
const Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
const Session=preload("res://addons/addon_game_session/session_service.gd")
const Activity=preload("res://addons/addon_game_session/world_activity.gd")
var server:=Adapter.new()
var client:=Adapter.new()
var host:=Session.new()
var guest:=Session.new()
var mirror:=Fixture.new()
var other:=Combat.new()
var port_number:=0
var peer:=0
var feedback:=0
var server_dispatch:=Dispatch.new()
var client_dispatch:=Dispatch.new()

func interest_position(_id: int) -> Vector3: return mirror.camera.position

func setup(scene: Fixture, owner: Node, session: RefCounted) -> Node3D:
	root.add_child(scene)
	scene.combat=owner
	scene.world_attack.game=scene
	scene.camera=Camera3D.new()
	for child in [scene.player,scene.terrain,scene.structures,scene.world_vehicle,owner,scene.camera]:
		scene.add_child(child)
	owner.set_physics_process(false)
	owner.game=scene
	scene.world_attack.durability=ClassDB.instantiate("NativeWorldDurability")
	assert(scene.structures.prepare())
	var batch:Node3D=Windows.register(scene.structures).collection
	place(batch,1,Transform3D.IDENTITY)
	place(batch,2,Transform3D(Basis.IDENTITY,Vector3(3,0,0)))
	place(batch,227,Transform3D(Basis.IDENTITY,Vector3(-3,0,0)))
	var sash:=place_casement(scene)
	if scene==mirror:sash.set_collision_focus(Vector3(0,200,0))
	owner.prepare_impacts()
	session.activity=Activity.new()
	session.activity.game=scene
	session.activity._session=weakref(session)
	session.activity._bridge=weakref(self)
	return batch

func until(predicate: Callable) -> bool:
	var deadline:=Time.get_ticks_msec()+4500
	while not predicate.call() and Time.get_ticks_msec()<deadline:
		if host._peers.has(peer): host._publish_boards()
		await process_frame
	return predicate.call()

func connect_player(ticket: String) -> bool:
	if not client.start_client(root,port_number,ticket): return false
	if not await until(client.connected): return false
	peer=0
	for candidate:int in server._peers:
		if server._peers[candidate].actor==42: peer=candidate
	if not peer: return false
	# Both native scenes start at the same checkpoint. Enter the ordinary
	# activation step after the geometry fence, with no simulated actors.
	guest.mode="ready"
	guest._nonce="window-replay-"+str(peer)
	guest.principal=42
	host._peers[peer]={"state":"catching_up","principal":42,"nonce":guest._nonce}
	host._leases[42]={"state":"admitting","peer":peer,"entity":2,"generation":1}
	host._activate_peer(peer)
	return await until(func():return guest.mode=="joined")

func exercise() -> void:
	var replica:=setup(mirror,other,guest)
	window=setup(game,combat,host)
	# Both scenes share one physics space. Only the host owns hit tests.
	replica.set_collision_focus(Vector3(0,200,0))
	combat.set_projectile_surfaces(true)
	other.set_projectile_surfaces(false)
	other.firearm_impact.connect(func(_hit):feedback+=1)
	var probe:=PacketPeerUDP.new()
	probe.bind(0,"127.0.0.1")
	port_number=probe.get_local_port()
	probe.close()
	server.activate()
	client.activate()
	check(server.acquire_session(host,server_dispatch,2) and client.acquire_session(guest,client_dispatch,2),"native session leases")
	check(server.start_server(root,port_number),"loopback session starts")
	host._transport=weakref(server)
	host._server=true
	host.mode="hosting"
	host.principal=1
	guest._transport=weakref(client)
	server.session_packet.connect(host._packet)
	client.session_packet.connect(guest._packet)
	server.peer_left.connect(host._peer_left)
	host.social.admitted(1,1,1)
	combat.session_effect=host.activity._queue_effect
	var admitted:=await connect_player(server.grant(42))
	check(admitted,"ENet guest crosses the activation fence")
	if not admitted:return
	for i in 12:await physics_frame
	var eye:=Vector3(.4,1.15,1)
	shoot(eye)
	check(await until(func():return other.glass.stage(1)==1) and feedback==1,"guest sees one confirmed crack with local trial disabled")
	var saved:PackedByteArray=other.glass.capture_snapshot()
	var offer:=Crypto.new().generate_random_bytes(32).hex_encode()
	host._leases[42].return_offer=offer
	client.stop()
	server.disconnect_session_peer(host,peer)
	check(host._leases[42].state=="retained" and host._peers.is_empty(),"disconnect retains the principal without an active recipient")
	shoot(eye)
	check(combat.glass.stage(1)==2 and other.glass.stage(1)==1,"host breaks the window while the guest is offline")
	other.glass.restore_snapshot(saved)
	var returned:=await connect_player(offer)
	check(returned and client.actor==42 and host.grant_returning_player(offer).is_empty(),"one-use return reconnects the original principal")
	if not returned:return
	check(await until(func():return other.glass.stage(1)==2) and replica.is_instance_visual_hidden(1) and feedback==1,"return replaces stale glazing without replaying impact effects")
	mirror.camera.position=Vector3(250,0,0)
	shoot(eye+Vector3.RIGHT*3)
	check(await until(func():return other.glass.stage(2)==1) and feedback==1,"distant glass updates silently")
	check(other.glass.capture_snapshot()==combat.glass.capture_snapshot() and other.hits==0,"replica matches the host and grants no damage")
	await replay_pages(replica,eye)

func replay_pages(replica:Node3D,eye:Vector3)->void:
	var before:PackedByteArray=combat.glass.capture_snapshot()
	var bytes:=before.duplicate()
	var ids:=PackedInt64Array()
	var poses:Array[Transform3D]=[]
	for i in 224:
		ids.append(i+3)
		poses.append(Transform3D(Basis.IDENTITY, Vector3(1000+i*3,0,0)))
		var record:=before.slice(0,17)
		record.encode_s64(0,i+3)
		bytes.append_array(record)
	check(window.upsert_transforms(ids,poses) and replica.upsert_transforms(ids,poses) and combat.glass.restore_snapshot(bytes),"native window history exceeds one control frame")
	for i in 10: await physics_frame
	host.activity.replay(peer)
	check(host._peers[peer].has("window_replay"),"late join stays within the bounded control frame")
	shoot(eye+Vector3.RIGHT*3)
	check(await until(func():return other.glass.records.size()==226 and other.glass.stage(2)==2) and combat.glass.capture_snapshot()==other.glass.capture_snapshot(),"a live break during a paged replay takes precedence")
	mirror.camera.position=Vector3.ZERO
	var from:=eye-Vector3.RIGHT*3
	check(strike(melee_actor(0,from)) and await until(func():return other.glass.stage(227)==1) and feedback==2,"guest sees a single host punch crack the glass")
	check(strike(melee_actor(1,from)) and await until(func():return other.glass.stage(227)==2) and feedback==3 and replica.is_instance_visual_hidden(227) and other.hits==0,"a pickaxe shatters the same pane for the guest without a shot")
	var sash:Node3D=mirror.structures.model(CASEMENT)
	var inside:=SASH_POSE*Vector3(.28,1,-1)
	check(strike(melee_actor(5,inside,Vector3.BACK)) and await until(func():return feedback==4) and not sash.is_instance_visual_hidden(1) and replica.is_instance_visual_hidden(1),"guest sees a shovel crack the casement independently of the stock window")
	shoot(inside,Vector3.BACK)
	check(await until(func():return sash.is_instance_visual_hidden(1)) and feedback==5 and other.glass.capture_snapshot()==combat.glass.capture_snapshot(),"a shot finishes the melee crack for both players")
	var current:PackedByteArray=other.glass.capture_snapshot()
	guest._client_control(["window_state",17,true,before])
	guest._client_control(["window_state",0,true,PackedByteArray([2])])
	check(current==other.glass.capture_snapshot(),"incomplete or misordered window pages cannot replace the last complete state")
	var rejected:int=host._stats.rejected
	var sent:=guest._control(1,["window_state",0,true,PackedByteArray()])
	check(sent and await until(func():return host._stats.rejected>rejected) and combat.glass.capture_snapshot()==current,"the guest cannot clear authoritative window history")

func run() -> void:
	await exercise()
	combat.session_effect=Callable()
	if server.peer_left.is_connected(host._peer_left):server.peer_left.disconnect(host._peer_left)
	if server.session_packet.is_connected(host._packet):server.session_packet.disconnect(host._packet)
	if client.session_packet.is_connected(guest._packet):client.session_packet.disconnect(guest._packet)
	client.stop()
	server.stop()
	client.release_session(guest)
	server.release_session(host)
	server_dispatch.close()
	client_dispatch.close()
	host.activity=null
	guest.activity=null
	combat.effects.free()
	other.effects.free()
	mirror.free()
	game.free()
	await process_frame
	print("PROJECTILE_REJOIN failures=",failures)
	quit(1 if failures else 0)
