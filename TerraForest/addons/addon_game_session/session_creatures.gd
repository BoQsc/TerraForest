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
var _profiles:WeakRef
const RETURN_SPAWN:="_tf_return_spawn"

func attach(scene:Node,session:RefCounted,bridge:RefCounted)->void:
	game=scene;_session=weakref(session);_bridge=weakref(bridge)
	_visible=scene.zombies.visible
	_obstacle=scene.zombies.obstacle_provider
	_navigation=scene.zombies.navigation_interest
	for provider:RefCounted in session._domain_providers.values():
		if provider.has_method("owners") and provider.has_method("confirm_profile"):_profiles=weakref(provider);break

func _private(id:int,fields:Array)->bool:
	var session:RefCounted=_session.get_ref()
	if id==session.principal:
		receive_private(fields);return true
	if not session._leases.has(id) or session._leases[id].state!="active":return false
	return session._control(session._leases[id].peer,fields)

func receive_private(fields:Array)->void:
	if fields.size()!=4 or not is_instance_valid(game):return
	if fields[0]=="hit_feedback":
		if not fields[1] is int or not fields[2] is int or not fields[3] is bool or fields[1]<0 or fields[2]<1 or fields[1]>fields[2]:return
		game.player_hud.show_target_damage("Zombie",fields[1],fields[2])
		if fields[3] and game.combat.pistol_reticle!=null:game.combat.pistol_reticle.confirmed_hit()
		return
	if fields[0]!="vitals" or not fields[1] is int or fields[1]<0 or fields[1]>100 or not fields[2] is Vector3 or not fields[2].is_finite() or not fields[3] is bool:return
	var was_dead:bool=game.player_life.dead
	game.player_hud.session_health=fields[1];game.player_life.dead=fields[1]==0
	if game.player_life.dead:
		game.player.set_meta(RETURN_SPAWN,fields[2])
		game._clear_motion();game.world_attack.cancel();game.world_item_use.cancel()
		game.combat.cancel_reload();game.combat.cancel_session_input()
	elif was_dead or fields[3]:
		game.player.remove_meta(RETURN_SPAWN)
		if not _session.get_ref()._server:
			game.player.global_position=fields[2];game.player.velocity=Vector3.ZERO
		game._show_lake_notice("Awake again · your belongings are safe")
	game.player_hud.refresh_survival()

func _sync_life(id:int,row:Dictionary,returned:bool=false)->void:
	var status:Dictionary=row.life.snapshot()
	var body:CharacterBody3D=row.target.get_parent()
	if status.dead:
		body.set_meta(RETURN_SPAWN,status.spawn)
		if row.recover<=0:row.recover=2.0
	row.vitals=["vitals",ceili(status.health),status.spawn if status.dead else body.global_position,returned]
	if _private(id,row.vitals):row.vitals=[]

func _changed()->void:
	game.terrain.changed_since_save=true
	var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
	if profiles!=null:profiles.committed()

func hit_feedback(bullet:Dictionary,hit:Dictionary,xp:int)->void:
	var id:int=bullet.principal
	var actor:CharacterBody3D=_bridge.get_ref().authoritative_body(id)
	if not is_instance_valid(actor) or actor!=bullet.actor.body:return
	if xp>0:
		bullet.actor.award_experience(xp)
		_changed()
	var maximum:int=hit.zombie.PARTS.torso.health
	_private(id,["hit_feedback",clampi(ceili(hit.zombie.health),0,maximum),maximum,bullet.weapon==9])

func blast(center:Vector3)->void:
	for id:int in _players:
		var row:Dictionary=_players[id]
		if not is_instance_valid(row.target):continue
		var distance:float=row.target.global_position.distance_to(center)
		if distance<7 and not row.target.get_parent().has_meta("_tf_session_carrier"):_damage(id,80*(1-distance/7),"Blast")

func client_begin()->void:
	if _started:return
	_started=true;game.zombies.hide()

func _hit(damage:float,id:int)->void:
	if not _players.has(id) or not game.zombies.session_targets.has(_players[id].target):return
	_damage(id,damage,"Zombie")

func _damage(id:int,damage:float,source:String)->void:
	var row:Dictionary=_players[id]
	if not row.life.damage(damage):return
	var life:Dictionary=row.life.snapshot()
	_sync_life(id,row);_changed()
	_session.get_ref().spawn_notice(id,"Defeated · returning to spawn" if life.dead else "%s hit · %.0f health remaining"%[source,life.health])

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
			_players[id]={"target":target,"life":null,"recover":0.0,"bound":false,"vitals":[]}
		var row:Dictionary=_players[id]
		if not row.bound:
			var profiles:RefCounted=_profiles.get_ref() if _profiles!=null else null
			var owner:Dictionary=profiles.owners(id) if profiles!=null else {}
			if owner.has("life") or row.life==null:
				row.bound=owner.has("life")
				row.life=owner.life if row.bound else ClassDB.instantiate("NativePlayerLife")
				if not row.life.snapshot().has_spawn and row.life.set_spawn(actor.global_position,0.0):_changed()
				row.recover=0.0
				_sync_life(id,row)
		if not row.vitals.is_empty() and _private(id,row.vitals):row.vitals=[]
		if row.recover>0:
			row.recover=maxf(0,row.recover-delta)
			if row.recover>0:continue
			var binding:Dictionary=bridge._actors[id]
			if not bridge.native_owner.respawn_actor(binding.entity,binding.generation):
				row.recover=.25;continue
			if not row.life.respawn():row.recover=.25;continue
			_sync_life(id,row,true);_changed()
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
	if is_instance_valid(target) and is_instance_valid(target.get_parent()):target.get_parent().remove_meta(RETURN_SPAWN)
	game.zombies.session_targets.erase(target)
	for zombie:CharacterBody3D in game.zombies.residents:
		if is_instance_valid(zombie) and zombie.target==target:zombie.set_behavior_target(null)
	if is_instance_valid(target):target.queue_free()
	_players.erase(id)

func close()->void:
	for id:int in _players.keys():depart(id)
	if not is_instance_valid(game):return
	game.player.remove_meta(RETURN_SPAWN)
	game.player_life.dead=game.player_life.state.snapshot().dead
	game.player_hud.session_health=-1
	game.player_hud.refresh_survival()
	game.zombies.visible=_visible
	game.zombies.obstacle_provider=_obstacle;game.zombies.navigation_interest=_navigation
	game.zombies.session_population_focus=Vector3.INF
	_views.clear()
