# SPDX-License-Identifier: 0BSD
extends RefCounted
## One resident pool and navigation budget for the entire server. Clients
## render the latest complete set. A missing packet cannot strand a resident.
const Target=preload("res://addons/characters/runtime/zombie_target.gd")
const LIMIT:=16
const CLIP_BYTES:=44
const STRIDE:=25+CLIP_BYTES
var game:Node
var _bridge:WeakRef
var _session:WeakRef
var _players:Dictionary={}
var _views:Dictionary={}
var _started:=false
var _visible:=true
var _obstacle:Callable
var _navigation:Callable
var _scan_time:=0.0
var _scan_index:=0

func attach(scene:Node,session:RefCounted,bridge:RefCounted)->void:
	game=scene;_session=weakref(session);_bridge=weakref(bridge)
	_visible=scene.zombies.visible
	_obstacle=scene.zombies.obstacle_provider
	_navigation=scene.zombies.navigation_interest

func client_begin()->void:
	if _started:return
	_started=true;game.zombies.hide()

func _hit(damage:float,id:int)->void:
	if not _players.has(id) or not game.zombies.session_targets.has(_players[id].target):return
	var row:Dictionary=_players[id]
	if not row.life.damage(damage):return
	var life:Dictionary=row.life.snapshot()
	if life.dead:row.recover=4.0
	_session.get_ref().spawn_notice(id,"Defeated · recovering in 4 seconds" if life.dead else "Zombie hit · %.0f health remaining"%life.health)

func simulate(delta:float,rides:Dictionary)->void:
	var host:Node3D=game.zombies
	if not _started:
		_started=true
		host.process_mode=Node.PROCESS_MODE_INHERIT
		# PlayerBridge already pins collision around all admitted players.
		host.navigation_interest=Callable()
		host.obstacle_provider=Callable()
	var bridge:RefCounted=_bridge.get_ref()
	var session:RefCounted=_session.get_ref()
	host.session_targets.clear()
	for id:int in bridge._actors:
		if id!=session.principal and not session.social.players.has(id):continue
		var actor:CharacterBody3D=bridge.authoritative_body(id)
		if not is_instance_valid(actor):continue
		if not _players.has(id):
			var target:=Target.new();actor.add_child(target)
			target.attacked.connect(_hit.bind(id))
			var life:RefCounted=ClassDB.instantiate("NativePlayerLife")
			life.set_spawn(actor.global_position,0.0)
			_players[id]={"target":target,"life":life,"recover":0.0}
		var row:Dictionary=_players[id]
		if row.recover>0:
			row.recover=maxf(0,row.recover-delta)
			if row.recover>0:continue
			row.life.respawn()
			session.spawn_notice(id,"Recovered · 100 health")
		if not rides.has(id):host.session_targets.append(row.target)
	var count:int=host.session_targets.size()
	_scan_time-=delta
	if _scan_time<=0 and count>0 and (host.population==null or not host.population.busy()):
		_scan_index=(_scan_index+1)%count;_scan_time=2.0
	host.session_population_focus=host.session_targets[_scan_index%count].global_position if count>0 else Vector3.INF
	var ready:bool=game.terrain.world_ready and not game.terrain.pending_edit and not game.loading_active and not game.shutdown_requested
	host.update(delta,game.player.global_position,ready and count>0,count>0)

func snapshot()->PackedByteArray:
	var bytes:=PackedByteArray([0])
	var session:RefCounted=_session.get_ref()
	var active:Dictionary={}
	for zombie:CharacterBody3D in game.zombies.residents:
		if not is_instance_valid(zombie) or not zombie.alive:continue
		var id:int=zombie.get_meta("world_zombie_id",zombie.get_instance_id())
		var key:="z%d"%id
		active[key]=true
		if session._spawn_poses.has(key):session._spawn_poses[key][3]=zombie.global_transform
		var pos:=zombie.global_position
		var clip:PackedByteArray=String(zombie._current_clip).get_file().to_utf8_buffer()
		if clip.size()>CLIP_BYTES:clip.clear()
		var base:=bytes.size();bytes.resize(base+STRIDE)
		bytes.encode_s64(base,id)
		bytes.encode_float(base+8,pos.x);bytes.encode_float(base+12,pos.y);bytes.encode_float(base+16,pos.z)
		bytes.encode_float(base+20,zombie.global_rotation.y)
		bytes[base+24]=clip.size()
		for i in clip.size():bytes[base+25+i]=clip[i]
		bytes[0]+=1
		if bytes[0]==LIMIT:break
	for key:String in session._spawn_poses.keys():
		if key.begins_with("z") and not active.has(key):session._spawn_poses.erase(key)
	return bytes

func receive(bytes:PackedByteArray)->void:
	if bytes.is_empty() or bytes[0]>LIMIT or bytes.size()!=1+bytes[0]*STRIDE:return
	var next:Dictionary={}
	for i in bytes[0]:
		var base:=1+i*STRIDE
		var id:=bytes.decode_s64(base)
		var pose:=Transform3D(Basis(Vector3.UP,bytes.decode_float(base+20)),Vector3(bytes.decode_float(base+8),bytes.decode_float(base+12),bytes.decode_float(base+16)))
		var size:=bytes[base+24]
		if size>CLIP_BYTES or id<=0 or not pose.is_finite():return
		var clip:=bytes.slice(base+25,base+25+size).get_string_from_utf8()
		next["z%d"%id]={"pose":pose,"clip":clip if not clip.is_empty() else "Zombie_Idle"}
	var spawner:RefCounted=game.session_menu.spawner
	for key:String in spawner._replicas.keys():
		if key.begins_with("z") and not next.has(key):
			var old:Node=spawner._replicas[key]
			if is_instance_valid(old):old.queue_free()
			spawner._replicas.erase(key);spawner._requests.erase(key)
			_session.get_ref()._spawn_poses.erase(key)
	_views=next

func present(delta:float)->void:
	var spawner:RefCounted=game.session_menu.spawner
	for key:String in _views:
		var row:Dictionary=_views[key]
		if not is_instance_valid(spawner._replicas.get(key)):spawner.present_spawn(key,"zombie",row.pose)
		var model:Node3D=spawner._replicas.get(key)
		if not is_instance_valid(model):continue
		model.global_transform=model.global_transform.interpolate_with(row.pose,1.0-exp(-delta*18))
		if not model.has_meta("session_animation"):continue
		var animation:AnimationPlayer=model.get_meta("session_animation")
		if not is_instance_valid(animation):continue
		if String(animation.current_animation).get_file()!=row.clip:
			for name:String in animation.get_animation_list():
				if name.get_file()==row.clip:animation.play(name,.12);break
		animation.advance(delta)

func depart(id:int)->void:
	if not _players.has(id):return
	var target:Node3D=_players[id].target
	game.zombies.session_targets.erase(target)
	for zombie:CharacterBody3D in game.zombies.residents:
		if is_instance_valid(zombie) and zombie.target==target:zombie.set_behavior_target(null)
	if is_instance_valid(target):target.queue_free()
	_players.erase(id)

func close()->void:
	for id:int in _players.keys():depart(id)
	if not is_instance_valid(game):return
	game.zombies.visible=_visible
	game.zombies.obstacle_provider=_obstacle;game.zombies.navigation_interest=_navigation
	game.zombies.session_population_focus=Vector3.INF
	_views.clear()
