# SPDX-License-Identifier: 0BSD
extends RefCounted
## Owner-private contact events reuse the existing admitted delivery path.
## The actual reflected result callable is only a bounded recovery fallback.
const Wire=preload("res://addons/addon_network_peer/wire.gd")
var _profiles:WeakRef
var _results:Dictionary={}
var _starts:Dictionary={}
var _waiting:Dictionary={}
var _polls:Dictionary={}
var _outbox:Dictionary={}
var _early:Dictionary={}
var _seen:Dictionary={}
var _sequence:=0
var presented_contacts:=0
var fallback_queries:=0
var last_contact:Dictionary={}
func attach(profiles:RefCounted)->void:_profiles=weakref(profiles)
func _owner()->RefCounted:return _profiles.get_ref() if _profiles!=null else null
func reserve(actor:int)->String:
	if _results.size()>=256:
		for ticket:String in _results:
			if _results[ticket].result.status!="preparing":_results.erase(ticket);_outbox.erase(ticket);break
	if _results.size()>=256:return ""
	var ticket:=Crypto.new().generate_random_bytes(16).hex_encode()
	_results[ticket]={"actor":actor,"result":{"ok":true,"changed":false,"revision":_owner().schema_version,"status":"preparing"}}
	return ticket
func complete(actor:int,ticket:String,landed:bool,reason:String="",damage:Dictionary={},target:Dictionary={},finish_usec:int=0)->void:
	if not _results.has(ticket) or _results[ticket].actor!=actor or _results[ticket].result.status!="preparing":return
	var contact:Dictionary={}
	# Native targets also contain scene owners and private bookkeeping. Only
	# the existing effects' small semantic surface description crosses this API.
	for key:String in ["kind","position","normal","material","material_id","impact_material","surface","species","asset","destroyed","repairing"]:
		if target.has(key):contact[key]=target[key]
	_results[ticket].result={"ok":true,"changed":false,"revision":_owner().schema_version,"status":"done","landed":landed,"reason":reason.left(256),"damage":damage.duplicate(true),"contact":contact}
	# A guest can finish its animation before the host, even after the
	# terrain receipt. Send a duration since the two clocks are unrelated.
	var remaining:=finish_usec-Time.get_ticks_usec()
	if remaining>0:_results[ticket].result.recovery_ms=mini(6000,ceili(remaining/1000.0))
	if _owner()._server:
		var profiles:=_owner()
		var session:RefCounted=profiles._session.get_ref() if profiles._session!=null else null
		# The glass transition already delivers one impact to every viewer.
		if session!=null and landed and contact.get("material")!="glass" and contact.has("position") and contact.has("normal") and contact.kind in ["terrain","block","tree","cover","model","zombie"]:
			var principal:int=profiles._principal_for_profile(actor)
			if principal>0:
				var surface:=contact.duplicate()
				surface.erase("position")
				var cue:=0
				if contact.kind=="terrain" and profiles.presentation()!=null:
					cue=profiles.presentation().shovel_action(principal)
				session.publish_action_effect(["tool",principal,cue,contact.position,surface])
		_sequence=(_sequence%0xffffffff)+1
		_outbox[ticket]={"sequence":_sequence,"deadline":Time.get_ticks_msec()+15000}
		_flush(ticket)
func contact_result(actor:int,ticket:String)->Dictionary:
	return _results[ticket].result.duplicate(true) if _results.has(ticket) and _results[ticket].actor==actor else {"ok":false,"reason":"Contact result unavailable"}
func request(slot:int,revision:int,clip:String,repairing:bool,identity:int)->Dictionary:
	if _starts.size()+_waiting.size()>=4:return {"ok":false,"reason":"Waiting for previous tool contacts"}
	var result:Dictionary=_owner().submit_action(_owner().begin_gather,[slot,revision,clip,repairing])
	if result.get("ok",false):
		var profiles:=_owner()
		var session:RefCounted=profiles._session.get_ref() if profiles._session!=null else null
		if session!=null and not profiles._server and identity>0:
			var context:RefCounted=profiles._context()
			var world:Node=context.scene if context!=null else null
			if world!=null and world.get("motion_driver")!=null and world.equipped_tool==1:
				world.motion_driver.await_pickaxe_contact(identity,session.view)
		if result.get("pending",false):_starts[result.request]=identity
		else:_track(result,identity)
	return result
func _track(result:Dictionary,identity:int)->void:
	if result.get("ok",false) and result.get("ticket") is String:
		_waiting[result.ticket]={"identity":identity,"poll":-1,"deadline":Time.get_ticks_msec()+15000}
		if _early.has(result.ticket):
			var early:Dictionary=_early[result.ticket];_early.erase(result.ticket);_accept(result.ticket,early)
	else:_present(result,identity)
func receipt(request_id:int,result:Dictionary)->bool:
	if _starts.has(request_id):
		var identity:int=_starts[request_id];_starts.erase(request_id);_track(result,identity);return true
	if not _polls.has(request_id):return false
	var ticket:String=_polls[request_id];_polls.erase(request_id)
	if not _waiting.has(ticket):return true
	_waiting[ticket].poll=-1
	if result.get("status","")=="preparing":_waiting[ticket].deadline=Time.get_ticks_msec()+15000;return true
	_accept(ticket,result);return true
func receive_private(peer:int,packet:Dictionary)->bool:
	if peer!=1 or packet.kind!=Wire.Kind.CHANGE:return false
	var decoded:Dictionary=Wire.decode_value(packet.body)
	if not decoded.get("ok",false) or not decoded.value is Array or decoded.value.is_empty() or not decoded.value[0] is String or decoded.value[0]!="contact.v1":return false
	var fields:Array=decoded.value
	if _owner()==null or _owner()._server:return true
	if fields.size()!=3 or not fields[1] is String or fields[1].length()!=32 or not fields[1].is_valid_hex_number(false) or not fields[2] is Dictionary or fields[2].get("status","")!="done":
		_owner().last_error="Invalid private contact delivery";return true
	_accept(fields[1],fields[2]);return true
func _accept(ticket:String,result:Dictionary)->void:
	if result.get("status","")=="done" and not _valid_contact(result):
		_owner().last_error="Invalid private contact presentation";return
	if _seen.has(ticket):return
	if not _waiting.has(ticket):
		if not _starts.is_empty() and _early.size()<8:_early[ticket]=result.duplicate(true)
		return
	var pending:Dictionary=_waiting[ticket];_waiting.erase(ticket)
	if pending.poll>=0:_polls.erase(pending.poll)
	_seen[ticket]=true
	while _seen.size()>64:_seen.erase(_seen.keys()[0])
	_present(result,pending.identity)
func _valid_contact(result:Dictionary)->bool:
	if result.has("recovery_ms") and (not result.recovery_ms is int or result.recovery_ms<0 or result.recovery_ms>6000):return false
	if not result.get("ok") is bool or not result.get("landed") is bool or not result.get("reason") is String or result.reason.length()>256 or not result.get("damage") is Dictionary or not result.get("contact") is Dictionary:return false
	var damage:Dictionary=result.damage;var contact:Dictionary=result.contact
	if damage.has("target"):
		if not damage.target is String or not damage.get("remaining") is int or not damage.get("maximum") is int or damage.remaining<0 or damage.maximum<1 or damage.remaining>damage.maximum:return false
	if result.landed and contact.get("kind","") not in ["terrain","tree","cover","block","model","zombie"]:return false
	for key:String in ["position","normal"]:
		if contact.has(key) and (not contact[key] is Vector3 or not contact[key].is_finite()):return false
	for key:String in ["material","impact_material","surface","asset"]:
		if contact.has(key) and (not contact[key] is String or contact[key].length()>256):return false
	for key:String in ["material_id","species"]:
		if contact.has(key) and not contact[key] is int:return false
	for key:String in ["destroyed","repairing"]:
		if contact.has(key) and not contact[key] is bool:return false
	return true
func _flush(ticket:String)->void:
	if not _outbox.has(ticket) or not _results.has(ticket):return
	var row:Dictionary=_results[ticket];var profiles:=_owner()
	if row.actor==1:
		_accept(ticket,row.result);_outbox.erase(ticket);return
	if profiles.deliver_private(row.actor,_outbox[ticket].sequence,["contact.v1",ticket,row.result]):_outbox.erase(ticket)
	elif Time.get_ticks_msec()>int(_outbox[ticket].deadline):_outbox.erase(ticket) # Cached result remains recoverable.
func advance(_tick:int)->void:
	if _owner()==null:return
	for ticket:String in _outbox.keys().slice(0,16):_flush(ticket)
	for ticket:String in _waiting.keys():
		var pending:Dictionary=_waiting[ticket]
		if Time.get_ticks_msec()<=pending.deadline:continue
		if pending.poll>=0:
			_polls.erase(pending.poll);_waiting.erase(ticket);_present({"ok":false,"reason":"Contact feedback timed out; inspect the authoritative world"},pending.identity);continue
		fallback_queries+=1;pending.deadline=Time.get_ticks_msec()+5000
		var result:Dictionary=_owner().submit_action(contact_result,[ticket])
		if result.get("pending",false):pending.poll=result.request;_polls[result.request]=ticket
		elif result.get("status","")!="preparing":_accept(ticket,result)
func _present(result:Dictionary,identity:int)->void:
	var profiles:=_owner();var context:RefCounted=profiles._context() if profiles!=null else null
	var world:Node=context.scene if context!=null else null
	if world==null:return
	var reason:String=result.get("reason","")
	if not reason.is_empty():world._show_lake_notice(reason)
	if not profiles._server and identity>0 and world.get("motion_driver")!=null:
		var contact:Dictionary=result.get("contact",{})
		world.motion_driver.finish_pickaxe_contact(identity,result.get("landed",false) and contact.get("kind")=="terrain" and contact.get("destroyed",false),result.get("recovery_ms",0))
	if result.get("status","")!="done":return
	var damage:Dictionary=result.get("damage",{})
	if world.get("player_hud")!=null and damage.has("target"):world.player_hud.show_target_damage(damage.target,damage.remaining,damage.maximum)
	var attack:RefCounted=world.get("world_attack");var landed:bool=result.get("landed",false)
	if attack!=null:
		attack.last_hit=landed
		if landed:
			var target:Dictionary=result.contact
			# The owner may be just before or just after visual contact.
			# Never apply an old ticket to a new swing or to another tool.
			if target.kind=="terrain" and identity>0 and attack.pending.get("identity")==identity and attack.pending.get("item")==5:
				var tools:Node=world.get("tool_view")
				if tools and tools.presenter and tools.presenter.has_method("impact"):tools.presenter.impact(identity,"terrain",target.get("material",""))
			# The hosting world already heard its canonical spatial sound.
			if target.get("material")!="glass":
				if not profiles._server or target.get("repairing",false):attack.break_sound(target,true)
				attack.contact_effect.emit(target)
		attack.impact_resolved.emit(identity,landed)
	last_contact=result.duplicate(true);presented_contacts+=1
func release(actor:int)->void:
	for ticket:String in _results:
		if _results[ticket].actor==actor and _results[ticket].result.status=="preparing":complete(actor,ticket,false,"Player disconnected before contact")
	for ticket:String in _outbox.keys():
		if _results[ticket].actor==actor:_outbox.erase(ticket)
func close()->void:
	_results.clear();_starts.clear();_waiting.clear();_polls.clear();_outbox.clear();_early.clear();_seen.clear();last_contact.clear()
