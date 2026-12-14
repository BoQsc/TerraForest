# SPDX-License-Identifier: 0BSD
extends RefCounted
## Only the listen host can change roles. Names are presentation data, never identities.
signal roster_changed
signal message_received(line:String)
signal reset
const Settings=preload("res://addons/hub/settings.gd")
const HISTORY:=64
const LENGTH:=180
var players:Dictionary={}
var messages:=PackedStringArray()
var _session:WeakRef
var _last:Dictionary={}

func _init(session:RefCounted)->void:_session=weakref(session)
func local_id()->int:
	var session:RefCounted=_session.get_ref()
	return session.principal if session!=null and session.mode in ["hosting","joined"] else 0
func is_admin(id:int)->bool:return players.get(id,{}).get("admin",false)
func can_develop()->bool:return is_admin(local_id())
func is_owner()->bool:
	var session:RefCounted=_session.get_ref()
	return local_id()==1 and session._server and session.mode=="hosting"
func clear()->void:
	players.clear()
	messages.clear()
	_last.clear()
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
	players[id]={"name":title,"entity":entity,"generation":generation,"admin":false,"named":id==1}
	_publish()
func departed(id:int)->void:
	if id!=1 and players.get(id,{}).get("named",false):_presence(id,false)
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
		rows.append([id,row.entity,row.generation,row.name,row.admin])
	_broadcast(["roster",rows])
	roster_changed.emit()

func _clean(line:String)->String:
	var pattern:=RegEx.create_from_string("[\\p{C}\\p{Zl}\\p{Zp}]")
	return pattern.sub(line.left(LENGTH)," ",true).strip_edges()
func send(line:String)->String:
	var id:=local_id()
	if not players.has(id):return "Join or host a server to chat."
	var body:=_clean(line)
	if body.is_empty():return "Enter a message."
	var session:RefCounted=_session.get_ref()
	if session._server:return _say(id,body)
	return "" if session._control(1,["say",body]) else "Message could not be sent."
func _say(id:int,body:String)->String:
	var now:=Time.get_ticks_msec()
	if now-int(_last.get(id,-1000))<600:return "Please wait a moment before sending again."
	_last[id]=now
	_broadcast(["chat",id,body])
	_append(id,body)
	return ""
func _append(id:int,body:String)->void:
	_record("%s   %s"%[players[id].name,body])
func _record(line:String)->void:
	if messages.size()>=HISTORY:messages.remove_at(0)
	messages.append(line)
	message_received.emit(line)

func request(peer:int,fields:Array)->void:
	var session:RefCounted=_session.get_ref()
	var id:int=session.connection_principal(peer)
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
		"roster":
			if fields.size()!=2 or not fields[1] is Array or fields[1].size()>8:return
			var updated:Dictionary={}
			for row:Variant in fields[1]:
				if not row is Array or row.size()!=5 or not row[0] is int or not row[1] is int or not row[2] is int or not row[3] is String or not row[4] is bool:return
				if row[0]<=0 or updated.has(row[0]) or row[3].is_empty() or Settings.clean_player_name(row[3])!=row[3]:return
				updated[row[0]]={"entity":row[1],"generation":row[2],"name":row[3],"admin":row[4]}
			if not updated.has(local_id()):return
			players=updated
			roster_changed.emit()
		"presence":
			if fields.size()==3 and fields[1] is int and players.has(fields[1]) and fields[2] is bool:
				_announce(fields[1],fields[2])
		"chat":
			if fields.size()==3 and fields[1] is int and players.has(fields[1]) and fields[2] is String:
				_append(fields[1],_clean(fields[2]))
		"chat_wait":message_received.emit("Please wait a moment before sending again.")

func roster_lines()->PackedStringArray:
	var lines:=PackedStringArray()
	for id:int in players:
		var roles:=PackedStringArray()
		if id==local_id():roles.append("You")
		if id==1:roles.append("Owner")
		if is_admin(id):roles.append("Admin")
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
	var update:=_update_tag.bind(tag,entity,generation)
	roster_changed.connect(update)
	avatar.tree_exiting.connect(roster_changed.disconnect.bind(update),CONNECT_ONE_SHOT)
	update.call()
func _update_tag(tag:Label3D,entity:int,generation:int)->void:
	if not is_instance_valid(tag):return
	tag.visible=false
	for row:Dictionary in players.values():
		if row.entity==entity and row.generation==generation:
			tag.text=row.name
			tag.visible=true
			return
