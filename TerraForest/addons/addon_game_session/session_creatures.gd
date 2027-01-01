# SPDX-License-Identifier: 0BSD
extends RefCounted
## One resident pool and navigation budget for the entire server. Clients
## render the latest complete set. A missing packet cannot strand a resident.
const Target=preload("res://addons/characters/runtime/zombie_target.gd")
const LIMIT:=16
const CLIP_BYTES:=44
const STRIDE:=25+CLIP_BYTES
const SleepClips=preload("res://addons/characters/runtime/zombie_sleeper.gd").LIBRARY
var game:Node
var _bridge:WeakRef
var _session:WeakRef
var _players:Dictionary={}
var _views:Dictionary={}
var _settling:Dictionary={}
var _started:=false
var _visible:=true
var _obstacle:Callable
var _navigation:Callable
var _scan_time:=0.0
var _scan_index:=0
var _profiles:WeakRef
const RETURN_SPAWN:="_tf_return_spawn"
const ZombieStyles=preload("res://addons/characters/runtime/zombie_style.gd")
const Zombie=ZombieStyles.Legacy
const GAITS=["Zombie_Walk_Drag_Right","Zombie_Alert_Walk","Zombie_Limp_L","Zombie_Limp_R"]
const BODY_BYTES:=14+15*14
const LOOT_RANGE:=48.0

func attach(scene:Node,session:RefCounted,bridge:RefCounted)->void:
	game=scene;_session=weakref(session);_bridge=weakref(bridge)
	_visible=scene.zombies.visible
	_obstacle=scene.zombies.obstacle_provider
	_navigation=scene.zombies.navigation_interest
	if session._server and scene.zombies.has_signal("vocal_changed"):
		scene.zombies.vocal_changed.connect(_vocal)
	for provider:RefCounted in session._domain_providers.values():
		if provider.has_method("owners") and provider.has_method("confirm_profile"):_profiles=weakref(provider);break

func _vocal(point:Vector3,playing:bool)->void:
	var session:RefCounted=_session.get_ref()
	if session!=null:session.publish_action_effect(["groan",0,0,point,playing])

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

# Only pose and identity are visible to nearby players. Contents travel
# through the same private viewing capability as other containers.
func body_pose(zombie:Node3D,point:Vector3)->PackedByteArray:
	var bytes:=PackedByteArray()
	bytes.resize(BODY_BYTES)
	for axis in 3:bytes.encode_float(axis*4,point[axis])
	var parts:=Zombie.PARTS.keys()
	var hidden:=0
	for i in 15:
		if i<14 and zombie.missing.get(parts[i],false):
			hidden|=1<<i
			continue
		var bone:String=Zombie.PARTS[parts[i]].bone if i<14 else "Hips"
		var rigid:PhysicalBone3D=zombie.physical_bones.get(bone)
		if not is_instance_valid(rigid):return PackedByteArray()
		var pose:=rigid.global_transform*rigid.body_offset.affine_inverse()
		var q:=pose.basis.orthonormalized().get_rotation_quaternion()
		var offset:=14+i*14
		for axis in 3:bytes.encode_half(offset+axis*2,pose.origin[axis]-point[axis])
		bytes.encode_half(offset+6,q.x);bytes.encode_half(offset+8,q.y)
		bytes.encode_half(offset+10,q.z);bytes.encode_half(offset+12,q.w)
	# The high bit selects Humanoid57. Existing unmarked poses are R4.
	bytes.encode_u16(12,hidden|(0x8000 if zombie.revision_id==ZombieStyles.Current.REVISION else 0))
	return bytes

func publish_bodies()->void:
	var session:RefCounted=_session.get_ref()
	if session._peers.is_empty():return
	var loot:Node=game.corpse_loot
	var bridge:RefCounted=_bridge.get_ref()
	var poses:Dictionary={}
	for peer:int in session._peers:
		var principal:int=session.connection_principal(peer)
		if principal<=0:continue
		var center:Vector3=bridge.interest_position(principal)
		var row:Dictionary=session._peers[peer]
		if not row.has("bodies"):row.bodies={}
		var nearby:Dictionary={}
		for id:int in loot.active:
			var point:Vector3=loot.search_point(id)
			if not point.is_finite() or center.distance_squared_to(point)>LOOT_RANGE*LOOT_RANGE:continue
			if not poses.has(id):poses[id]=body_pose(loot.active[id],point)
			if not poses[id].is_empty():nearby[id]=poses[id]
			if nearby.size()>=12:break
		for id:int in row.bodies.keys():
			if not nearby.has(id) and session._control(peer,["remains",id,PackedByteArray()]):row.bodies.erase(id)
		# Admit newly visible bodies before refreshing settling ones. Retain
		# only accepted messages, so backpressure is retried on the next tick.
		var sent:=0
		var pending:Array=[]
		for id:int in nearby:
			if not row.bodies.has(id):pending.append(id)
		# Updating an existing body moves it to the back so three settling
		# bodies cannot starve the others of their final pose.
		pending.append_array(row.bodies.keys())
		for id:int in pending:
			if sent>=3:break
			if not nearby.has(id) or row.bodies.get(id)==nearby[id]:continue
			if not row.bodies.has(id) and row.bodies.size()>=12:continue
			if session._control(peer,["remains",id,nearby[id]]):
				row.bodies.erase(id)
				row.bodies[id]=nearby[id];sent+=1

func receive_body(fields:Array)->void:
	if fields.size()!=3 or not fields[1] is int or fields[1]<=0 or not fields[2] is PackedByteArray:return
	var loot:Node=game.corpse_loot
	if not loot.remote_view:return
	var id:int=fields[1]
	var model:Node3D=loot.remote_bodies.get(id)
	var bytes:PackedByteArray=fields[2]
	if bytes.is_empty():
		_settling.erase(id)
		if is_instance_valid(model):model.queue_free()
		loot.remote_bodies.erase(id)
		return
	if bytes.size()!=BODY_BYTES:return
	var point:=Vector3(bytes.decode_float(0),bytes.decode_float(4),bytes.decode_float(8))
	var civilian:=(bytes.decode_u16(12)&0x8000)!=0
	var hidden:=bytes.decode_u16(12)&0x7fff
	if not point.is_finite() or point.length_squared()>1e12 or hidden&0xc001:return
	var parts:=Zombie.PARTS.keys()
	var bones:Dictionary={}
	for i in 15:
		if hidden&(1<<i):continue
		var offset:=14+i*14
		var local:=Vector3(bytes.decode_half(offset),bytes.decode_half(offset+2),bytes.decode_half(offset+4))
		var q:=Quaternion(bytes.decode_half(offset+6),bytes.decode_half(offset+8),bytes.decode_half(offset+10),bytes.decode_half(offset+12))
		if not local.is_finite() or local.length_squared()>16 or not q.is_finite() or absf(q.length_squared()-1.0)>.01:return
		var bone:String=Zombie.PARTS[parts[i]].bone if i<14 else "Hips"
		bones[bone]=Transform3D(Basis(q.normalized()),point+local)
	if not is_instance_valid(model):
		if loot.remote_bodies.size()>=12:return
		model=ZombieStyles.model(not civilian)
		model.process_mode=Node.PROCESS_MODE_DISABLED
		loot.add_child(model);loot.remote_bodies[id]=model
		for mesh:MeshInstance3D in model.find_children("Z_Cap_*","MeshInstance3D",true,false):mesh.hide()
		for animation:AnimationPlayer in model.find_children("*","AnimationPlayer",true,false):
			animation.stop();animation.active=false
		model.set_meta("rig",model.find_children("*","Skeleton3D",true,false)[0])
	# The search point is authoritative immediately. Only the displayed
	# skeleton blends between the eight-tick samples. Never run guest physics.
	var previous:Dictionary=model.get_meta("display_bones",{})
	var snap:=previous.is_empty() or point.distance_squared_to(model.global_position)>9.0
	model.global_position=point
	if snap:
		_settling.erase(id)
		_display_body(model,bones)
	else:
		_settling[id]={"model":model,"from":previous,"to":bones,"elapsed":0.0}
		_display_body(model,previous)
	if model.get_meta("missing",-1)!=hidden:
		for i in parts.size():
			var mesh:MeshInstance3D=model.find_child("Z_"+Zombie.PARTS[parts[i]].mesh,true,false)
			if mesh!=null:mesh.visible=(hidden&(1<<i))==0
		model.set_meta("missing",hidden)

func _display_body(model:Node3D,bones:Dictionary)->void:
	model.set_meta("display_bones",bones)
	var rig:Skeleton3D=model.get_meta("rig")
	var inverse:=rig.global_transform.affine_inverse()
	# Apply parents first. Keep intervening bones at their authored rest pose.
	for i in rig.get_bone_count():
		var bone:=String(rig.get_bone_name(i))
		if bones.has(bone):
			var pose:Transform3D=inverse*bones[bone]
			pose.basis=pose.basis.orthonormalized()*Basis.from_scale(rig.get_bone_global_rest(i).basis.get_scale())
			rig.set_bone_global_pose(i,pose)

func _present_bodies(delta:float)->void:
	for id:int in _settling.keys():
		var row:Dictionary=_settling[id]
		if not is_instance_valid(row.model) or row.model.is_queued_for_deletion():
			_settling.erase(id);continue
		row.elapsed+=delta
		var weight:float=clampf(row.elapsed*60.0/8.0,0.0,1.0)
		if weight>=1.0:
			_display_body(row.model,row.to)
			_settling.erase(id);continue
		var bones:Dictionary={}
		for bone:String in row.to:
			var end:Transform3D=row.to[bone]
			var start:Transform3D=row.from.get(bone,end)
			bones[bone]=start.interpolate_with(end,weight)
		_display_body(row.model,bones)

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
		# CLIP_BYTES is 44. Preserve the stride and all timing fields.
		bytes[base+24]=clip.size()|(128 if zombie.revision_id==ZombieStyles.Current.REVISION else 0)
		for i in clip.size():bytes[base+25+i]=clip[i]
		# Waking and recovering can both hold or reverse a pose. Use
		# the last two padding bytes for time. A temporary knockdown also
		# uses four preceding bytes for direction, rise progress, lead foot
		# and injured arms. Zero keeps ordinary crawl playback unchanged.
		if zombie.sleeper_active() and zombie.sleeper.phase=="waking" and clip.size()<=CLIP_BYTES-2:
			bytes.encode_u16(base+STRIDE-2,1+clampi(roundi(zombie.sleeper.cursor*1000),0,65534))
		elif zombie._current_clip=="Zombie_To_Crawl" and zombie.revision_id==ZombieStyles.Current.REVISION:
			var cursor:=0
			var landing:=0
			var support:=0
			if zombie._down_time>=0.:
				# The angle is fixed for the whole knockdown. Bit 15 separates
				# getting up from falling at the same clip position.
				landing=1+roundi((zombie._landing.angle+PI)*32766./TAU)
				if zombie.state=="getting_up":
					landing|=32768
					var u:float=(zombie._down_time-zombie.RISE_START)/(zombie.RISE_END-zombie.RISE_START)
					support=clampi(roundi(u*8191.),0,8191)|(zombie._landing.lead<<13)|(zombie.injury.arms<<14)
				cursor=1+clampi(roundi(zombie.animation_player.current_animation_position*1000),0,65534)
			bytes.encode_u16(base+STRIDE-6,support)
			bytes.encode_u16(base+STRIDE-4,landing)
			bytes.encode_u16(base+STRIDE-2,cursor)
		elif String(zombie._current_clip).get_file() in GAITS and zombie.animation_player!=null:
			# Short gait names leave four padding bytes. A nonzero phase code
			# distinguishes a paused gait from older snapshots without timing.
			var animation:AnimationPlayer=zombie.animation_player
			var phase:=animation.current_animation_position/maxf(.001,animation.current_animation_length)
			bytes.encode_half(base+STRIDE-4,clampf(animation.speed_scale,0.0,16.0))
			bytes.encode_u16(base+STRIDE-2,1+roundi(fposmod(phase,1.0)*65534.0))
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
		var kind:=ZombieStyles.DEFAULT_KIND if bytes[base+24]&128 else ZombieStyles.LEGACY_KIND
		var size:=bytes[base+24]&127
		if size>CLIP_BYTES or id<=0 or not pose.is_finite():return
		var clip:=bytes.slice(base+25,base+25+size).get_string_from_utf8()
		var wake_ms:=0
		if size<=CLIP_BYTES-2 and ((clip.begins_with("Zombie_Wake_") and SleepClips.has_animation(clip))
				or (kind==ZombieStyles.DEFAULT_KIND and clip=="Zombie_To_Crawl")):
			wake_ms=bytes.decode_u16(base+STRIDE-2)
		next["z%d"%id]={"kind":kind,"pose":pose,"clip":clip if not clip.is_empty() else "Zombie_Idle","wake_ms":wake_ms}
		if clip=="Zombie_To_Crawl" and wake_ms>0:
			var code:=bytes.decode_u16(base+STRIDE-4)
			if (code&32767)>0:
				next["z%d"%id].landing=code
				next["z%d"%id].support=bytes.decode_u16(base+STRIDE-6)
		if clip in GAITS and bytes.decode_u16(base+STRIDE-2)>0:
			var speed:=bytes.decode_half(base+STRIDE-4)
			if not is_finite(speed) or speed<0 or speed>16:return
			var row:Dictionary=next["z%d"%id]
			row.speed=speed;row.phase=(bytes.decode_u16(base+STRIDE-2)-1)/65534.0
	var spawner:RefCounted=game.session_menu.spawner
	for key:String in spawner._replicas.keys():
		if key.begins_with("z") and not next.has(key):
			var old:Node=spawner._replicas[key]
			if is_instance_valid(old):old.queue_free()
			spawner._replicas.erase(key);spawner._requests.erase(key)
			_session.get_ref()._spawn_poses.erase(key)
	_views=next

func present(delta:float)->void:
	if not _settling.is_empty():_present_bodies(delta)
	var spawner:RefCounted=game.session_menu.spawner
	for key:String in _views:
		var row:Dictionary=_views[key]
		var current:Node3D=spawner._replicas.get(key)
		if is_instance_valid(current) and current.get_meta("zombie_kind","")!=row.kind:spawner.forget_replica(key)
		if not is_instance_valid(spawner._replicas.get(key)):spawner.present_spawn(key,row.kind,row.pose)
		var model:Node3D=spawner._replicas.get(key)
		if not is_instance_valid(model):continue
		model.global_transform=model.global_transform.interpolate_with(row.pose,1.0-exp(-delta*18))
		if not model.has_meta("session_animation"):continue
		var animation:AnimationPlayer=model.get_meta("session_animation")
		if not is_instance_valid(animation):continue
		var changed:bool=String(animation.current_animation).get_file()!=row.clip
		if changed:
			if model.has_meta("session_fall"):model.remove_meta("session_fall")
			var posture:=SleepClips.has_animation(row.clip)
			if posture and not animation.has_animation_library("sleepers"):
				animation.add_animation_library("sleepers",SleepClips)
			if row.kind=="zombie_r4" and row.clip in GAITS and not animation.has_animation_library("drag_walk"):
				animation.add_animation_library("drag_walk",Zombie.DRAG_WALK)
				animation.add_animation_library("alert_walk",Zombie.ALERT_WALK)
			for name:String in animation.get_animation_list():
				if name.get_file()==row.clip:animation.play(name,0.0 if posture or row.wake_ms>0 else .12);break
		animation.speed_scale=row.get("speed",1.0)
		if row.has("phase") and String(animation.current_animation).get_file()==row.clip:
			var length:=animation.current_animation_length
			var phase:=animation.current_animation_position/maxf(.001,length)
			if changed or row.speed==0.0 or absf(wrapf(row.phase-phase,-.5,.5))>.2:
				animation.seek(row.phase*length,true)
			row.erase("phase")
		if row.wake_ms>0 and String(animation.current_animation).get_file()==row.clip:
			var cursor:=minf((row.wake_ms-1)*.001,animation.current_animation_length)
			if row.has("landing"):
				var code:int=row.landing
				var angle:=float((code&32767)-1)*TAU/32766.-PI
				var fall:RefCounted=model.get_meta("session_fall",null) if model.has_meta("session_fall") else null
				if fall==null or not is_equal_approx(fall.angle,angle):
					var pose:=ZombieStyles.Current.Driver.new(model.get_node("Rig"),417,false)
					fall=ZombieStyles.Current.Landing.new(pose.gait,pose.injury,pose.pressure,angle)
					model.set_meta("session_fall",fall)
				elif is_equal_approx(animation.current_animation_position,cursor):continue
				var support:int=row.support
				fall.lead=(support>>13)&1
				fall.injury.arms=support>>14
				fall.sample(animation,minf(ZombieStyles.Current.FLOOR_MARK,cursor),(support&8191)/8191. if (code&32768)!=0 else -1.)
			else:
				animation.seek(cursor,true)
			continue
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
	_settling.clear()
	for id:int in _players.keys():depart(id)
	if not is_instance_valid(game):return
	if game.zombies.has_signal("vocal_changed") and game.zombies.vocal_changed.is_connected(_vocal):
		game.zombies.vocal_changed.disconnect(_vocal)
	game.player.remove_meta(RETURN_SPAWN)
	game.player_life.dead=game.player_life.state.snapshot().dead
	game.player_hud.session_health=-1
	game.player_hud.refresh_survival()
	game.zombies.visible=_visible
	game.zombies.obstacle_provider=_obstacle;game.zombies.navigation_interest=_navigation
	game.zombies.session_population_focus=Vector3.INF
	_views.clear()
