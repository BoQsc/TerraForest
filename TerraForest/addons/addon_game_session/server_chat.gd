# SPDX-License-Identifier: 0BSD
extends RefCounted
## Only the listen host can change roles. Names are presentation data, never identities.
signal roster_changed
signal quality_changed
signal message_received(line:String)
signal party_message_received(line:String)
signal reset
const Settings=preload("res://addons/hub/settings.gd")
const Markers=preload("res://addons/player_runtime/map_markers.gd")
const HISTORY:=64
const LENGTH:=180
var players:Dictionary={}
var messages:=PackedStringArray()
var party_messages:=PackedStringArray()
var _session:WeakRef
var _links:Dictionary={}
var _roles:=ConfigFile.new()
var _role_path:=""
var _terrain:Node
var _saving:=false
var _last:Dictionary={}
var _invites:Dictionary={}
var _reservations:Dictionary={}
var _objectives:Dictionary={}
## Host only. Positive keys are confirmed world profiles. A movement-only
## session can resume the same retained principal, never a reused entity slot.
var _return_party:Dictionary={}
var _dormant_party:=0
var _next_job:=0
var _last_invitation:=0
var _teammates:Array=[]
var _sample_time:=-1
const PARTY_TIMEOUT_MS:=3000
var party_markers:Array=[]
var _marks:Dictionary={}
var _pending_marks:Dictionary={}

func _init(session:RefCounted)->void:_session=weakref(session)
func local_id()->int:
	var session:RefCounted=_session.get_ref()
	return session.principal if session!=null and session.mode in ["hosting","joined"] else 0
func is_admin(id:int)->bool:return players.get(id,{}).get("admin",false)
func can_develop()->bool:return is_admin(local_id())
func is_owner()->bool:
	var session:RefCounted=_session.get_ref()
	return local_id()==1 and session._server and session.mode=="hosting"

func start_host(scene:Node,world:PackedByteArray)->void:
	if scene==null:return
	if "terrain" in scene and scene.terrain is Node and scene.terrain.has_signal("autosave_due"):
		_terrain=scene.terrain
		_terrain.autosave_due.connect(_save_due)
		_terrain.autosave_started.connect(_save_started)
		_terrain.save_completed.connect(_saved)
	if world.is_empty() or not "temporary_world" in scene or scene.temporary_world:return
	_load_roles("user://server_admins/"+world.hex_encode()+".cfg")

func _load_roles(path:String)->void:
	_role_path=path
	_roles.clear()
	if FileAccess.file_exists(path) and _roles.load(path)!=OK:_role_path=""

func _save_role(profile:int,enabled:bool)->bool:
	if _role_path.is_empty() or profile<=0:return true
	if DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(_role_path.get_base_dir()))!=OK:return false
	_roles.set_value("admins",str(profile),enabled)
	var temporary:=_role_path+".tmp"
	if _roles.save(temporary)==OK and DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),ProjectSettings.globalize_path(_role_path))==OK:return true
	_load_roles(_role_path)
	return false

func _server_notice(line:String,keep:bool=false)->void:
	_broadcast(["announcement",line,keep])
	if keep:_record(line)
	else:message_received.emit(line)

func announce(text:String)->String:
	if not is_owner() and not can_develop():return "Server admin required."
	var body:=_clean(text)
	if body.is_empty():return "Usage  announce <message>"
	var session:RefCounted=_session.get_ref()
	if not session._server:return "" if session._control(1,["announce",body]) else "Announcement unavailable."
	_announce_as(local_id(),body)
	return ""

func _announce_as(id:int,body:String)->void:
	if not players.has(id) or (id!=1 and not is_admin(id)) or body.is_empty():return
	_server_notice("SERVER · "+players[id].name+"   "+body,true)

func _save_due()->void:_server_notice("Server autosave scheduled when the world is ready.")
func _save_started()->void:
	_saving=true
	_server_notice("Server autosave in progress…")
func _saved(ok:bool)->void:
	if not _saving:return
	_saving=false
	_server_notice("Server autosave complete." if ok else "Server autosave failed. Host, check world status.")

func sample_links(adapter:RefCounted)->void:
	var session:RefCounted=_session.get_ref()
	if not session._server or session._peers.is_empty() or not adapter.has_method("link_sample"):return
	var rows:Array=[]
	for peer:int in session._peers:
		var id:int=session.connection_principal(peer)
		if id<=0:continue
		var reading:Vector2i=adapter.link_sample(peer)
		if reading.x>=0:rows.append([id,reading.x,reading.y])
	_install_links(rows)
	_broadcast(["links",rows])

func _install_links(rows:Array)->void:
	if rows.size()>8:return
	var updates:Dictionary={}
	for item:Variant in rows:
		if not item is Array or item.size()!=3 or not item[0] is int or not item[1] is int or not item[2] is int:return
		if item[1]<0 or item[2]<0 or not players.has(item[0]):continue
		var quality:="Good" if item[1]<100 and item[2]<30 else ("Fair" if item[1]<200 and item[2]<60 else "Poor")
		updates[item[0]]="%d ms · %s"%[item[1],quality]
	if updates!=_links:
		_links=updates
		quality_changed.emit()

func clear()->void:
	if is_instance_valid(_terrain):
		_terrain.autosave_due.disconnect(_save_due)
		_terrain.autosave_started.disconnect(_save_started)
		_terrain.save_completed.disconnect(_saved)
	_terrain=null;_saving=false;_links.clear()
	_roles.clear();_role_path=""
	players.clear()
	messages.clear()
	party_messages.clear()
	_last.clear()
	_invites.clear()
	_reservations.clear()
	_objectives.clear()
	_return_party.clear()
	_dormant_party=0
	_last_invitation=0
	_teammates=[]
	_sample_time=-1
	_marks.clear()
	_pending_marks.clear()
	party_markers=[]
	roster_changed.emit()
	reset.emit()

func _unique(id:int,preferred:String)->String:
	var base:=Settings.clean_player_name(preferred)
	if base.is_empty():base="Player %d"%id
	elif base.to_lower()=="me" or base.is_valid_int():base="Player "+base.left(15)
	var used:Dictionary={}
	for other:int in players:
		if other!=id:used[players[other].name.to_lower()]=true
	var result:=base
	var suffix:=2
	while used.has(result.to_lower()):
		result=base.left(19).strip_edges()+" "+str(suffix)
		suffix+=1
	return result

func admitted(id:int,entity:int,generation:int)->void:
	var title:=_unique(id,Settings.player_name() if id==1 else "")
	players[id]={"name":title,"entity":entity,"generation":generation,"admin":false,"named":id==1,"party":0}
	if id==1:
		players[id].profile=1
		players[id].admin=_roles.get_value("admins","1",false)==true
		if players[id].admin:players[id].role_revision=1
	_restore_party(id,-id)
	_publish()

func profile_confirmed(id:int,profile:int)->void:
	if not _session.get_ref()._server or not players.has(id) or profile<=1:return
	players[id].profile=profile
	var changed:=_restore_party(id,profile)
	if players[id].has("role_revision"):
		if not _save_role(profile,players[id].admin):notice(1,"Could not save server permissions.")
	elif _roles.get_value("admins",str(profile),false)==true:
		players[id].admin=true;players[id].role_revision=1;changed=true
	if changed:_publish()

func expire_principal(id:int)->void:
	# Only the fallback for a retained body expires with that body.
	var leader:int=_return_party.get(-id,0)
	if _return_party.erase(-id) and leader<0 and not _return_party.values().has(leader):
		_reservations.erase(leader);_objectives.erase(leader)

func _restore_party(id:int,key:int)->bool:
	if not _return_party.has(key):return false
	var leader:int=_return_party[key]
	_return_party.erase(key)
	if party(id)!=0:
		if leader<0 and not _return_party.values().has(leader):_reservations.erase(leader);_objectives.erase(leader)
		return false
	if leader<0:
		# The entire party was offline. The first return takes leadership.
		_transfer_party(leader,id)
		leader=id
	elif party(leader)!=leader:return false
	players[id].party=leader
	_invites.erase(id)
	_share_existing_markers(id)
	return true

func departed(id:int)->void:
	_links.erase(id)
	if id!=1 and players.get(id,{}).get("named",false):_presence(id,false)
	if party(id)!=0:_return_party[players[id].get("profile",-id)]=party(id)
	_leave_party(id,true)
	_last.erase(id)
	if players.erase(id):_publish()
func _presence(id:int,joined:bool)->void:
	_broadcast(["presence",id,joined])
	_announce(id,joined)
func _announce(id:int,joined:bool)->void:
	_record("%s %s the server."%[players[id].name,"joined" if joined else "left"])
func _broadcast(frame:Array)->void:
	var session:RefCounted=_session.get_ref()
	for peer:int in session._peers:
		if session.connection_principal(peer)>0:session._control(peer,frame)
func _publish()->void:
	var rows:Array=[]
	for id:int in players:
		var row:Dictionary=players[id]
		rows.append([id,row.entity,row.generation,row.name,row.admin,row.party,row.get("lamp",false)])
	var session:RefCounted=_session.get_ref()
	for peer:int in session._peers:
		var id:int=session.connection_principal(peer)
		if id>0:
			var packet:=["roster",rows,invitation(id),reservation(id)]
			if not objective(id).is_empty():packet.append(objective(id))
			session._control(peer,packet)
	_roster_updated()

func _roster_updated()->void:
	if party(local_id())==0:party_messages.clear()
	_rebuild_team()
	_rebuild_markers()
	var invited:=invitation(local_id())
	if invited!=0 and invited!=_last_invitation:
		_record("%s invited you to a party. Y accept · N decline · Tab → Players"%players[invited].name)
	elif invited==0 and _last_invitation!=0 and party(local_id())==_last_invitation:
		message_received.emit("Joined %s’s party."%players[_last_invitation].name)
	_last_invitation=invited
	roster_changed.emit()

func party(id:int)->int:return players.get(id,{}).get("party",0)
func invitation(id:int)->int:return _invites.get(id,0)
func reservation(id:int)->Dictionary:return _reservations.get(party(id),{})
func objective(id:int)->Dictionary:return _objectives.get(party(id),{})
func set_objective(id:int,progress:Dictionary)->void:
	var leader:=party(id)
	if not _session.get_ref()._server or leader==0 or objective(id)==progress:return
	if progress.is_empty():_objectives.erase(leader)
	else:_objectives[leader]=progress
	_publish()

func notice(id:int,line:String)->void:
	var session:RefCounted=_session.get_ref()
	if not session._server or id<=0:return
	if id==local_id():_record(line);return
	for peer:int in session._peers:
		if session.connection_principal(peer)==id:session._control(peer,["party_notice",line]);return
func members(id:int)->Array:
	var leader:=party(id)
	if leader==0:return []
	return players.keys().filter(func(other:int):return party(other)==leader)

# Badge numbers use the same ordering on every player's map and compass.
# Names and membership come only from the reliable roster.
func _rebuild_team()->void:
	var local:=local_id()
	var ids:=members(local)
	ids.sort()
	var next:Array=[]
	for index in ids.size():
		var id:int=ids[index]
		if id==local:continue
		var row:Dictionary=players[id]
		var member:={"id":id,"number":index+1,"name":row.name,"entity":row.entity,"generation":row.generation,"leader":row.party,"position":Vector3.INF,"health":-1}
		for old:Dictionary in _teammates:
			if old.id==id and old.entity==row.entity and old.generation==row.generation and old.leader==row.party:
				member.position=old.position;member.health=old.health
				break
		next.append(member)
	_teammates=next

func update_team(fields:Array)->bool:
	var local:=local_id()
	if _teammates.is_empty() or fields.size()!=2 or not fields[0] is int or fields[0]!=party(local) or not fields[1] is Array or fields[1].size()>8:return false
	var samples:Dictionary={}
	for entry:Variant in fields[1]:
		if not entry is Array or entry.size()!=5 or not entry[0] is int or not entry[1] is int or not entry[2] is int:return false
		if not entry[3] is Vector3 or not entry[3].is_finite() or not entry[4] is int or entry[4]<0 or entry[4]>100:return false
		var id:int=entry[0]
		if samples.has(id) or party(id)!=fields[0] or players[id].entity!=entry[1] or players[id].generation!=entry[2]:return false
		samples[id]=entry
	for member:Dictionary in _teammates:
		var sample:Array=samples.get(member.id,[])
		member.position=sample[3] if not sample.is_empty() else Vector3.INF
		member.health=sample[4] if not sample.is_empty() else -1
	_sample_time=Time.get_ticks_msec()
	return true

func teammates()->Array:
	if _sample_time!=-1 and Time.get_ticks_msec()-_sample_time>PARTY_TIMEOUT_MS:
		for member:Dictionary in _teammates:
			member.position=Vector3.INF;member.health=-1
		_sample_time=-1
	return _teammates

# Each owner has a separate, temporary set. Never send the saved marker
# collection or let another player's active selection change local guidance.
func bind_markers(store:RefCounted)->void:
	if not store.marker_edited.is_connected(_marker_edited):
		store.marker_edited.connect(_marker_edited.bind(weakref(store)))

func _marker_edited(identity:int,created:bool,source:WeakRef)->void:
	var owner:=local_id()
	if party(owner)==0:return
	var marker:Dictionary=source.get_ref().find(identity)
	if not created and not _marks.has(owner):return
	if not _marks.has(owner):_marks[owner]=Markers.new()
	var pins:RefCounted=_marks[owner]
	if identity==0:pins.restore_snapshot(PackedByteArray())
	elif marker.is_empty():
		if not pins.unmark(identity):return
	elif created:
		pins.markers.append(marker.duplicate())
		pins.next_id=identity+1
	else:
		var shared:Dictionary=pins.find(identity)
		if shared.is_empty():return
		shared.merge(marker,true)
	_rebuild_markers()
	_queue_markers(owner)

func _rebuild_markers()->void:
	var local:=local_id()
	var ids:=members(local)
	ids.sort()
	if not _session.get_ref()._server:
		for owner:int in _marks.keys():
			if owner not in ids:
				_marks.erase(owner)
				_pending_marks.erase(owner)
	var visible:Array=[]
	for i in ids.size():
		var owner:int=ids[i]
		if not _marks.has(owner):continue
		for pin:Dictionary in _marks[owner].markers:
			visible.append({"owner":owner,"mine":owner==local,"number":i+1,"name":players[owner].name,
				"id":pin.id,"title":Markers.title(pin),"icon":pin.icon,"position":Vector3(pin.point.x,0,pin.point.y)})
	party_markers=visible

# One replaceable full set per owner and recipient (at most 64 markers).
# Retry refused control sends and recheck membership before every delivery.
func _queue_markers(owner:int,only:int=0)->void:
	var session:RefCounted=_session.get_ref()
	if not session._server:
		_pending_marks[owner]={1:owner}
		return
	for peer:int in session._peers:
		var id:int=session.connection_principal(peer)
		if id<=0 or id==owner or party(id)!=party(owner) or (only!=0 and id!=only):continue
		if not _pending_marks.has(owner):_pending_marks[owner]={}
		_pending_marks[owner][peer]=id

func flush_markers()->void:
	if _pending_marks.is_empty():return
	var session:RefCounted=_session.get_ref()
	for owner:int in _pending_marks.keys():
		var recipients:Dictionary=_pending_marks[owner]
		var leader:=party(owner)
		var packet:=["party_marks",owner if session._server else leader,_marks[owner].capture_snapshot()]
		for peer:int in recipients.keys():
			var id:int=recipients[peer]
			if leader==0 or party(id)!=leader or (session._server and session.connection_principal(peer)!=id) or session._control(peer,packet):
				recipients.erase(peer)
		if recipients.is_empty():_pending_marks.erase(owner)

func _receive_markers(owner:int,fields:Array)->void:
	var session:RefCounted=_session.get_ref()
	if fields.size()!=3 or not fields[1] is int or not fields[2] is PackedByteArray:return
	if owner==local_id() or party(owner)==0:return
	if session._server:
		if fields[1]!=party(owner):return
	elif party(owner)!=party(local_id()):return
	var pins:=Markers.new()
	if not pins.restore_snapshot(fields[2]) or pins.active_id!=0:return
	_marks[owner]=pins
	_rebuild_markers()
	if session._server:_queue_markers(owner)

# Only the gameplay authority can book a location. The roster carries a
# single pending job to its party, never another player's inventory or log.
func reserve(id:int,key:int,expedition:bool,restore_site:bool=false)->bool:
	if not _session.get_ref()._server or party(id)==0 or not reservation(id).is_empty():return false
	_next_job+=1
	_reservations[party(id)]={"serial":_next_job,"owner":id,"key":key,"expedition":expedition}
	if restore_site:
		_reservations[party(id)].restore_site=true
		_reservations[party(id)].author=id
	_publish()
	return true

func finish_reservation(id:int)->void:
	if _session.get_ref()._server and _reservations.erase(party(id)):_publish()

func _transfer_party(previous:int,next:int)->void:
	var progress:Dictionary=_objectives.get(previous,{})
	_objectives.erase(previous)
	if next!=0 and not progress.is_empty():_objectives[next]=progress
	for key:int in _return_party.keys():
		if _return_party[key]!=previous:continue
		if next==0:_return_party.erase(key)
		else:_return_party[key]=next
	var job:Dictionary=_reservations.get(previous,{})
	_reservations.erase(previous)
	if next!=0 and not job.is_empty():
		if job.owner==previous:job.owner=next
		_reservations[next]=job

func _leave_party(id:int,disconnected:bool=false)->void:
	_invites.erase(id)
	_marks.erase(id)
	_pending_marks.erase(id)
	var leader:=party(id)
	if leader==0:return
	var others:=members(id)
	others.erase(id)
	players[id].party=0
	if id==leader:
		for invited:int in _invites.keys():
			if _invites[invited]==leader:_invites.erase(invited)
		var next:=0
		if not others.is_empty():
			next=others[0]
			for other:int in others:players[other].party=next
		elif disconnected:
			_dormant_party-=1
			next=_dormant_party
		_transfer_party(leader,next)
	elif reservation(leader).get("owner",0)==id:_reservations[leader].owner=leader

func _share_existing_markers(id:int)->void:
	for owner:int in members(id):
		if _marks.has(owner):_queue_markers(owner,id)

func party_action(action:String,target:int=0)->String:
	var id:=local_id()
	if not players.has(id):return "Join a server first."
	var session:RefCounted=_session.get_ref()
	if session._server:return _change_party(id,action,target)
	return "" if session._control(1,["party",action,target]) else "Party request unavailable."

func _change_party(id:int,action:String,target:int)->String:
	var leader:=party(id)
	match action:
		"create":
			if leader!=0:return "Already in a party."
			_invites.erase(id)
			players[id].party=id
		"invite":
			if leader!=0 and leader!=id:return "Only the party leader can invite players."
			if target==id or not players.has(target) or party(target)!=0:return "Choose a player outside a party."
			if invitation(target)!=0:return "That player already has a pending invitation."
			_invites.erase(id)
			players[id].party=id
			_invites[target]=id
		"accept","decline":
			if target<=0 or invitation(id)!=target or party(target)!=target or leader!=0:return "Invitation no longer available."
			_invites.erase(id)
			if action=="accept":players[id].party=target
		"leave":
			if leader==0:return "You are not in a party."
			_leave_party(id)
		"kick":
			if leader!=id or target==id or party(target)!=id:return "Only the leader can remove a party member."
			_leave_party(target)
		_:return "Unknown party action."
	_publish()
	if action=="accept":_share_existing_markers(id)
	if action in ["accept","decline"]:
		notice(target,"%s %s your party invitation."%[players[id].name,"accepted" if action=="accept" else "declined"])
		if action=="decline":notice(id,"Party invitation declined.")
	return ""

func _clean(line:String,limit:int=LENGTH)->String:
	var pattern:=RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]")
	return pattern.sub(line.left(limit)," ",true).strip_edges()
func send(line:String,to_party:bool=false)->String:
	var id:=local_id()
	if not players.has(id):return "Join or host a server to chat."
	var leader:=party(id) if to_party else 0
	if to_party and leader==0:return "Join a party first."
	var body:=_clean(line)
	if body.is_empty():return "Enter a message."
	var session:RefCounted=_session.get_ref()
	if session._server:return _say(id,body,leader)
	var packet:=["party","say",leader,body] if to_party else ["say",body]
	return "" if session._control(1,packet) else "Message could not be sent."
func _say(id:int,body:String,leader:int=0)->String:
	var now:=Time.get_ticks_msec()
	if now-int(_last.get(id,-1000))<600:return "Please wait a moment before sending again."
	_last[id]=now
	var session:RefCounted=_session.get_ref()
	if leader!=0:
		# A listen host plays by the same membership rule as every guest.
		# A dedicated server has no local recipient or private transcript.
		for peer:int in session._peers:
			if party(session.connection_principal(peer))==leader:
				session._control(peer,["chat",id,body,leader])
		if party(local_id())==leader:_append(id,body,true)
		return ""
	# Only this path accepts public speech. _record also receives private
	# notices and guest echoes, which must stay out of the host transcript.
	if session!=null and session._server and session.mode=="hosting":
		var speaker:Dictionary=players[id]
		preload("res://addons/world_runtime/action_log.gd").record("session.chat",{
			"utc":Time.get_datetime_string_from_system(true)+"Z","name":speaker.name,
			"principal":id,"entity":speaker.entity,"generation":speaker.generation,
			"view":session.view,"text":body})
	_broadcast(["chat",id,body])
	_append(id,body)
	return ""
func _append(id:int,body:String,to_party:bool=false)->void:
	var line:="%s   %s"%[players[id].name,body]
	if not to_party:
		_record(line)
		return
	if party_messages.size()>=HISTORY:party_messages.remove_at(0)
	party_messages.append(line)
	party_message_received.emit(line)
func _record(line:String)->void:
	if messages.size()>=HISTORY:messages.remove_at(0)
	messages.append(line)
	message_received.emit(line)

func set_lamp(on:bool)->void:
	var session:RefCounted=_session.get_ref()
	if session._server:_lamp(local_id(),on)
	elif session.mode=="joined":session._control(1,["lamp",on])

func _lamp(id:int,on:bool)->void:
	if not players.has(id) or players[id].get("lamp",false)==on:return
	players[id].lamp=on
	_publish()

func request(peer:int,fields:Array)->void:
	var session:RefCounted=_session.get_ref()
	var id:int=session.connection_principal(peer)
	if fields[0]=="lamp":
		if fields.size()==2 and fields[1] is bool:_lamp(id,fields[1])
		return
	if fields[0]=="announce":
		if fields.size()==2 and fields[1] is String and is_admin(id):_announce_as(id,_clean(fields[1]))
		return
	if fields[0]=="party" and fields.size()==4 and fields[1] is String and fields[1]=="say":
		# Bind the sender to the connection. Never reinterpret a stale or
		# invalid private request as a public message.
		var leader:=party(id)
		if leader==0 or not fields[2] is int or fields[2]!=leader or not fields[3] is String:return
		var body:=_clean(fields[3])
		if not body.is_empty() and not _say(id,body,leader).is_empty():session._control(peer,["chat_wait",leader])
		return
	if fields[0]=="party_marks":
		_receive_markers(id,fields)
		return
	if fields[0]=="party":
		if not players.has(id) or fields.size()!=3 or not fields[1] is String or not fields[2] is int:return
		var error:=_change_party(id,fields[1],fields[2])
		if not error.is_empty():session._control(peer,["party_notice",error])
		return
	if not players.has(id) or fields.size()!=2 or not fields[1] is String:return
	if fields[0]=="nickname":
		if players[id].named:return
		players[id].name=_unique(id,fields[1])
		players[id].named=true
		_publish()
		_presence(id,true)
	elif fields[0]=="say":
		var body:=_clean(fields[1])
		if not body.is_empty():
			var error:=_say(id,body)
			if not error.is_empty():session._control(peer,["chat_wait"])
func receive(fields:Array)->void:
	match fields[0]:
		"links":
			if fields.size()==2 and fields[1] is Array:_install_links(fields[1])
		"announcement":
			if fields.size()!=3 or not fields[1] is String or not fields[2] is bool:return
			if fields[2]:_record(_clean(fields[1]))
			else:message_received.emit(_clean(fields[1]))
		"party_marks":
			if fields.size()==3 and fields[1] is int:_receive_markers(fields[1],fields)
		"roster":
			if fields.size() not in [4,5] or not fields[1] is Array or fields[1].size()>8 or not fields[2] is int or not fields[3] is Dictionary:return
			var updated:Dictionary={}
			for row:Variant in fields[1]:
				if not row is Array or row.size() not in [6,7] or (row.size()==7 and not row[6] is bool) or not row[0] is int or not row[1] is int or not row[2] is int or not row[3] is String or not row[4] is bool or not row[5] is int:return
				if row[0]<=0 or updated.has(row[0]) or row[3].is_empty() or Settings.clean_player_name(row[3])!=row[3]:return
				updated[row[0]]={"entity":row[1],"generation":row[2],"name":row[3],"admin":row[4],"party":row[5],"lamp":row.size()==7 and row[6]}
			var id:=local_id()
			if not updated.has(id):return
			for row:Dictionary in updated.values():
				if row.party!=0 and updated.get(row.party,{}).get("party",0)!=row.party:return
			var leader:int=updated[id].party
			if fields[2]!=0 and (leader!=0 or updated.get(fields[2],{}).get("party",0)!=fields[2]):return
			var job:Dictionary=fields[3]
			if not job.is_empty():
				if leader==0 or not job.get("serial") is int or job.serial<=0 or not job.get("key") is int or job.key<=0 or not job.get("expedition") is bool or not job.get("restore_site",false) is bool:return
				if not job.get("owner") is int or updated.get(job.owner,{}).get("party",0)!=leader:return
			if fields.size()==5:
				if leader==0 or not fields[4] is Dictionary:return
				var progress:Dictionary=fields[4]
				if not progress.get("key") is int or not progress.get("title") is String or progress.title.length()>96:return
				if not progress.get("left") is int or progress.left<0 or not progress.get("total") is int or progress.total<progress.left:return
			_objectives.clear()
			if fields.size()==5:_objectives[leader]=fields[4]
			players=updated
			_invites.clear();_reservations.clear()
			if fields[2]!=0:_invites[id]=fields[2]
			if not job.is_empty():_reservations[leader]=job
			_roster_updated()
		"party_notice":
			if fields.size()==2 and fields[1] is String:_record(_clean(fields[1]))
		"presence":
			if fields.size()==3 and fields[1] is int and players.has(fields[1]) and fields[2] is bool:
				_announce(fields[1],fields[2])
		"chat":
			if fields.size() not in [3,4] or not fields[1] is int or not players.has(fields[1]) or not fields[2] is String:return
			var to_party:=fields.size()==4
			if to_party:
				var leader:=party(local_id())
				if leader==0 or not fields[3] is int or fields[3]!=leader or party(fields[1])!=leader:return
			var body:=_clean(fields[2])
			if not body.is_empty():_append(fields[1],body,to_party)
		"chat_wait":
			var warning:="Please wait a moment before sending again."
			if fields.size()==1:message_received.emit(warning)
			elif fields.size()==2 and fields[1] is int and fields[1]!=0 and fields[1]==party(local_id()):party_message_received.emit(warning)

func roster_lines()->PackedStringArray:
	var lines:=PackedStringArray()
	for id:int in players:
		var roles:=PackedStringArray()
		if id==local_id():roles.append("You")
		if id==1:roles.append("Owner")
		roles.append("Local" if id==1 else _links.get(id,"Measuring…"))
		if is_admin(id):roles.append("Admin")
		if party(id)!=0:
			roles.append("Your party" if party(id)==party(local_id()) else "Party #%d"%party(id))
			if party(id)==id:roles.append("Leader")
		lines.append("#%d     %s      %s"%[id,players[id].name,"  ·  ".join(roles)])
	return lines

func admin(action:String,target:String)->String:
	if not is_owner():return "Only the server owner can change admins."
	if action not in ["add","remove"] or target.is_empty():return "Usage  admin add/remove me | #ID | name"
	var id:=0
	if target.to_lower()=="me":id=local_id()
	elif target.trim_prefix("#").is_valid_int():id=int(target.trim_prefix("#"))
	else:
		for candidate:int in players:
			if players[candidate].name.to_lower()==target.to_lower():id=candidate
	if not players.has(id):return "No connected player matches. Use players for IDs."
	if not _save_role(players[id].get("profile",0),action=="add"):return "Could not save server permissions."
	players[id].admin=action=="add"
	players[id].role_revision=int(players[id].get("role_revision",0))+1
	_publish()
	return "%s   %s"%[players[id].name,"Admin enabled" if is_admin(id) else "Admin removed"]

func tag_avatar(avatar:Node3D,entity:int,generation:int)->void:
	var tag:=Label3D.new()
	tag.name="PlayerName"
	tag.billboard=BaseMaterial3D.BILLBOARD_ENABLED
	tag.position.y=2.12
	tag.pixel_size=0.0035
	tag.font_size=42
	tag.outline_size=10
	tag.visibility_range_end=38
	tag.modulate=Color("dafff1")
	avatar.add_child(tag)
	var view:Node3D=instance_from_id(avatar.get_meta("_tf_player_view")) if avatar.has_meta("_tf_player_view") else null
	var lamp:SpotLight3D
	if view!=null:
		lamp=preload("res://addons/player_runtime/headlamp.gd").new()
		lamp.shadow_enabled=false
		lamp.distance_fade_enabled=true
		lamp.distance_fade_begin=50
		lamp.distance_fade_length=12
		view.add_child(lamp)
	var update:=_update_tag.bind(tag,entity,generation,lamp)
	roster_changed.connect(update)
	avatar.tree_exiting.connect(roster_changed.disconnect.bind(update),CONNECT_ONE_SHOT)
	update.call()
func _update_tag(tag:Label3D,entity:int,generation:int,lamp:SpotLight3D)->void:
	if is_instance_valid(lamp):lamp.visible=false
	if not is_instance_valid(tag):return
	tag.visible=false
	for row:Dictionary in players.values():
		if row.entity==entity and row.generation==generation:
			if is_instance_valid(lamp):lamp.visible=row.get("lamp",false)
			tag.text=row.name
			tag.visible=true
			return
