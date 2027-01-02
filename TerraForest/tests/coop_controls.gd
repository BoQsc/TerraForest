# SPDX-License-Identifier: 0BSD
extends SceneTree
const Items=preload("res://addons/player_runtime/item_catalog.gd")
## Real HUD/native inventory and private component delivery. No world, socket,
## fixture copy or hand-written slot serializer is needed for control checks.
var assertions:=0
var failures:=0
class Game extends Node:
	var player_hud=preload("res://addons/player_runtime/player_hud.gd").new()
	var pickups:Dictionary={"meshes":{0:BoxMesh.new(),1:BoxMesh.new()}}
	var terrain:Dictionary={"world_ready":true,"pending_edit":false,"changed_since_save":false}
	var world_vehicle:Dictionary={"driving":false}
	var app_focused:=true
	var loading_active:=false
	var shutdown_requested:=false
	var fly:=false
	func _clear_motion()->void:pass
class Queue extends RefCounted:
	var calls:Array=[]
	func transfer(source:int,destination:int,count:int,revision:int)->Dictionary:
		calls.append([source,destination,count,revision]);return {"ok":true,"pending":true}
	func craft(recipe:int,batches:int,revision:int,progression_revision:int)->Dictionary:
		calls.append([recipe,batches,revision,progression_revision]);return {"ok":true,"pending":true}
	func skill(identity:int,revision:int)->Dictionary:
		calls.append([identity,revision]);return {"ok":true,"pending":true}
	func equipment(taking:bool,source:int,destination:int,revision:int,equipment_revision:int)->Dictionary:
		calls.append([taking,source,destination,revision,equipment_revision]);return {"ok":true,"pending":true}
	func use(slot:int,revision:int,survival_revision:int)->Dictionary:
		calls.append([slot,revision,survival_revision]);return {"ok":true,"pending":true}
class Action extends RefCounted:
	var domain:RefCounted
	var inventory:RefCounted
	func revision()->int:return 1
	func move(_actor:int)->Dictionary:
		var idle:bool=domain.quiesce()
		var result:Dictionary=domain._complete_action({"inventory":inventory},inventory.transfer(0,1,1,inventory.snapshot().revision))
		result.merge({"quiescent":idle});return result
class ActionSession extends RefCounted:
	var mode:="joined"
	var view:=1
	var generation:=1
class BusyWorldSource extends RefCounted:
	var busy:=true
	func quiesce()->bool:return not busy
class ChatMenu extends Node:
	var game:={"player_hud":{"inventory_open":false}}
	func visible_ui()->bool:return false
class ViewSession extends "res://addons/addon_game_session/session_service.gd":
	var frames:Array=[]
	func _control(peer:int,fields:Array)->bool:
		frames.append([peer,fields.duplicate(true)]);return true
class ChatCapture extends Logger:
	var records:Array=[]
	var reports:Array=[]
	var stalls:Array=[]
	func _log_message(message:String,_error:bool)->void:
		if not message.begins_with("PLAYER_ACTION "):return
		var event:Variant=JSON.parse_string(message.trim_prefix("PLAYER_ACTION "))
		if event is Dictionary and event.get("event")=="session.chat":records.append(event)
		if event is Dictionary and event.get("event")=="session.report":reports.append(event)
		if event is Dictionary and event.get("event")=="session.peer_frame_gap":stalls.append(event)
func server_chat()->void:
	var capture:=ChatCapture.new()
	OS.add_logger(capture)
	var host:=ViewSession.new()
	host._server=true;host.mode="hosting";host.principal=1
	host.view=7
	var guest:=ViewSession.new()
	guest.mode="joined";guest.principal=1001
	host.social.admitted(1,1,1)
	host._peers[11]={"state":"active","principal":1001}
	host._peers[12]={"state":"admitting","principal":1002}
	host.social.admitted(1001,2,3)
	var avatar:=Node3D.new();root.add_child(avatar)
	var eyes:=Node3D.new();avatar.add_child(eyes);avatar.set_meta("_tf_player_view",eyes.get_instance_id())
	guest.social.tag_avatar(avatar,2,3)
	host._server_control(11,["lamp",true])
	host._server_control(11,["lamp",false,1])
	host._server_control(11,["nickname","  Fern\nLeaf  "])
	host._server_control(11,["nickname","Ignored"])
	host._server_control(12,["say","not admitted"])
	host._server_control(11,["say","spoof",1])
	check(host.social.messages==PackedStringArray(["FernLeaf joined the server."]) and not host.social.can_develop(),"one named join, no spoofed chat or implicit admin")
	guest.social.send("before roster")
	check(guest.frames.is_empty(),"chat waits for active membership")
	check("does not support" in guest.console_command("report","first") and guest.frames.is_empty(),"older hosts receive no unknown diagnostic commands")
	guest._world_joins[1]={"diagnostics":true}
	guest.view=6
	check("queued" in guest.console_command("report","stuck\n"+"a".repeat(64)) and guest.frames.size()==1,"private reports queue through session control")
	var report:Array=guest.frames[0][1]
	host._server_control(12,report)
	host._server_control(11,["play_report",-1,"bad","bad"])
	host._server_control(11,report)
	host._server_control(11,report)
	check(capture.reports.size()==2 and capture.reports[1].details.principal==1001 and capture.reports[1].details.name=="FernLeaf" and capture.reports[1].details.view==6 and capture.reports[1].details.local_view==7 and capture.reports[1].details.text=="stuck [credential redacted]","only one admitted report reaches the host, with real identity, both views and redaction")
	check(guest.console_command("report","again").begins_with("Please wait") and host.social.messages.size()==1 and capture.records.is_empty(),"reports have their own rate limit and never enter public chat")
	guest._sample_frame(10000000)
	guest._sample_frame(10600000)
	guest._sample_frame(11300000)
	host._server_control(11,guest.frames.back()[1])
	check(capture.stalls.size()==1 and capture.stalls[0].details.gap_ms==600 and guest.frames.size()==2 and "2 gaps" in guest.console_command("perf"),"a stalled guest sends bounded context and counts subsequent stalls during cooldown")
	guest.frames.clear()
	guest._world_joins.clear()
	host._server_control(11,["say","[b]hello[/b]\nworld"])
	host._server_control(11,["say","too soon"])
	check(host.social.messages.size()==2 and host.social.messages[-1]=="FernLeaf   [b]hello[/b] world","server stamps one plain-text message and limits bursts")
	host.social.admin("add","FernLeaf")
	var private_delivery:=true
	for frame:Array in host.frames:
		var decoded:Dictionary=host.Wire.decode_value(host.Wire.encode_value(frame[1]))
		private_delivery=private_delivery and frame[0]==11 and decoded.ok
		if decoded.ok:guest._client_control(decoded.value)
	check(private_delivery and guest.social.messages==host.social.messages and guest.social.can_develop(),"active peers receive matching role and chat over the bounded session codec")
	check(capture.records.size()==1,"only the accepted guest message reaches the host log, without a second copy from its echo")
	if capture.records.size()==1:
		var entry:Dictionary=capture.records[0].details
		check(entry.name=="FernLeaf" and entry.principal==1001 and entry.entity==2 and entry.generation==3 and entry.text=="[b]hello[/b] world","chat log uses the host roster and the accepted single-line body")
		check(entry.view==7 and entry.utc.ends_with("Z") and capture.records[0].elapsed_ms>=0,"chat reports correlate with world revisions and the gameplay clock")
	check(avatar.get_node("PlayerName").text=="FernLeaf" and avatar.get_node("PlayerName").visible,"remote name matches entity generation")
	var lamp:SpotLight3D=eyes.get_node("Headlamp")
	check(lamp.visible and not lamp.shadow_enabled and lamp.spot_range==24 and not host.social.players[1].get("lamp",false),"remote lamp follows the aimed view without changing another player")
	host._server_control(11,["lamp",false])
	guest._client_control(host.frames.back()[1])
	check(not lamp.visible,"switching off a shared lamp clears the remote beam")
	check("Only" in guest.social.admin("add","me") and not host.social.is_admin(1),"an admin cannot delegate owner permissions")
	host.social.admin("remove","#1001")
	check(not host.social.is_admin(1001) and not host.social.is_admin(1),"owner revokes access by player ID")
	host.social.admin("add","1001")
	var overlay:=preload("res://addons/player_runtime/server_hud.gd").new()
	var menu:=ChatMenu.new()
	overlay.menu=menu
	overlay.social=host.social
	for control in [overlay.title,overlay.log_view,overlay.entry]:overlay.add_child(control)
	host.social.message_received.connect(overlay._message)
	host.social.departed(1001)
	host.social.departed(1001)
	check(host.social.messages.size()==3 and host.social.messages[-1]=="FernLeaf left the server.","one leave uses the final roster name")
	overlay._process(0.09)
	check(overlay.visible and is_equal_approx(overlay.modulate.a,0.5) and not overlay.entry.visible and overlay.mode=="","passive chat fades in without opening input")
	overlay._process(4.5)
	check(overlay.modulate.a>0 and overlay.modulate.a<1,"passive chat fades out")
	overlay._message("more")
	overlay._process(1)
	check(overlay.modulate.a==1 and overlay.visible,"another line renews the popup")
	overlay._process(5)
	check(not overlay.visible and not overlay.is_processing(),"popup retires after five seconds")
	menu.game.player_hud.inventory_open=true
	overlay._message("new")
	overlay._process(6)
	check(not overlay.visible,"inventory defers chat")
	menu.game.player_hud.inventory_open=false
	overlay._process(0.2)
	check(overlay.visible and overlay.log_view.get_parsed_text()=="new","returning to play only shows new lines")
	overlay.mode="chat"
	overlay._display(host.social.messages)
	overlay._close(false,true)
	overlay._process(.5)
	check(overlay.visible and overlay.modulate.a==1 and overlay.log_view.get_parsed_text()=="\n".join(host.social.messages),"a guest waiting for its own echo keeps the conversation visible")
	overlay._message("FernLeaf   Delayed reply")
	check(overlay.log_view.get_parsed_text()=="\n".join(host.social.messages)+"\nFernLeaf   Delayed reply","a delayed reply appends without dropping earlier messages")
	overlay._process(5)
	check(not overlay.visible and overlay._recent.is_empty(),"the resumed conversation still expires normally")
	overlay._command("players")
	guest.social.receive(["party_notice","private response"])
	var sample:="a".repeat(64)
	check(overlay._command("say test "+sample).is_empty(),"console say uses the same public path")
	OS.remove_logger(capture)
	check(capture.records.size()==2 and capture.records[1].details.principal==1 and capture.records[1].details.text=="test [credential redacted]","log public host speech once with invitation redaction, excluding commands, private notices and presence")
	overlay.free();menu.free()
	check(not host.social.is_admin(1001),"disconnect expires admin rights")
	guest.social.clear()
	check(guest.social.messages.is_empty() and not avatar.get_node("PlayerName").visible,"changing server removes chat, tags and roles")
	avatar.free()

func party_chat()->void:
	var host:=ViewSession.new()
	host._server=true;host.mode="hosting";host.principal=1
	var guest:=ViewSession.new()
	guest.mode="joined";guest.principal=42
	var social:RefCounted=host.social
	social.admitted(1,1,1)
	for id in [42,43,44,45]:
		host._peers[id+10]={"state":"active","principal":id}
		social.admitted(id,id,1)
	host._peers[56]={"state":"admitting","principal":42}
	check(not social.send("unavailable",true).is_empty() and social.messages.is_empty(),"party chat never falls back to public speech")
	social._change_party(42,"invite",43)
	social._change_party(43,"accept",42)
	social._change_party(42,"invite",44)
	social.admin("add","45")
	social._change_party(45,"create",0)
	for frame:Array in host.frames:
		if frame[0]==52:guest._client_control(frame[1])
	host.frames.clear()
	var capture:=ChatCapture.new()
	OS.add_logger(capture)
	for peer in [54,55,56]:host._server_control(peer,["party","say",42,"not a member"])
	for packet in [["party","say",0,"public?"],["party","say",45,"wrong party"],["party","say",42,43],["party","say",42,"body",43]]:
		host._server_control(52,packet)
	check(host.frames.is_empty() and social.messages.is_empty(),"unadmitted, invited, other-party and malformed sends reach no one")
	check(guest.social.send("Camp\nby the lake",true).is_empty() and guest.social.party_messages.is_empty(),"guest awaits a single authoritative party echo")
	host._server_control(52,guest.frames[-1][1])
	var packet:=["chat",42,"Camp by the lake",42]
	check(host.frames==[[52,packet],[53,packet]] and social.party_messages.is_empty() and social.messages.is_empty(),"guest-only party sends only to members, excluding the host, invitee and outside admin")
	guest._client_control(packet)
	guest._client_control(["chat",45,"other party",42])
	guest._client_control(["chat",43,"old party",45])
	check(guest.social.party_messages==PackedStringArray(["Player 42   Camp by the lake"]) and guest.social.messages==PackedStringArray(["Player 43 accepted your party invitation."]),"party history checks the sender and party and stays separate from invitation notices")
	host.frames.clear()
	host._server_control(52,guest.frames[-1][1])
	host._server_control(52,["say","burst"])
	check(host.frames==[[52,["chat_wait",42]],[52,["chat_wait"]]],"both channels share the sender limit and only the sender gets the warning")
	social._change_party(42,"kick",43)
	host.frames.clear()
	host._server_control(53,["party","say",42,"stale"])
	host._server_control(52,["party","say",42,"still here"])
	check(host.frames==[[52,["chat_wait",42]]],"removed members cannot send to the old party")
	social._last.erase(42)
	host.frames.clear()
	host._server_control(52,["party","say",42,"still here"])
	check(host.frames==[[52,["chat",42,"still here",42]]],"removed members receive no later messages")
	social._change_party(42,"invite",1)
	social.party_action("accept",42)
	check(social.party_messages.is_empty(),"joining never replays private history")
	check(social.send("Meet here",true).is_empty() and social.party_messages.size()==1,"a member hosting the game sees their own private message once")
	OS.remove_logger(capture)
	check(capture.records.is_empty(),"party text never reaches the host public chat log")
	for i in 70:guest._client_control(["chat",42,"line %d"%i,42])
	check(guest.social.party_messages.size()==social.HISTORY and guest.social.party_messages[0].ends_with("line 6"),"party scrollback is bounded independently")
	host.frames.clear()
	social._change_party(42,"leave",0)
	for frame:Array in host.frames:
		if frame[0]==52:guest._client_control(frame[1])
	guest._client_control(packet)
	check(guest.social.party_messages.is_empty() and not guest.social.send("old draft",true).is_empty(),"leaving erases party history and rejects stale delivery and sends")
	social.clear()
	check(social.party_messages.is_empty(),"session reset forgets party messages")

func server_services()->void:
	var host:=ViewSession.new()
	host._server=true;host.mode="hosting";host.principal=1
	var path:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):path=arg.trim_prefix("--check-evidence-dir=").path_join("roles.cfg")
	if path.is_empty():return
	var s:RefCounted=host.social
	s._load_roles(path);s.admitted(1,1,1);s.admitted(42,2,1);s.profile_confirmed(42,125)
	host._peers[11]={"state":"active","principal":42}
	host._server_control(11,["announce","unapproved"])
	check(s.messages.is_empty(),"ordinary guests cannot broadcast announcements")
	s.admin("add","me");s.admin("add","42")
	host._server_control(11,["announce","Meeting at camp"])
	check(s.messages.size()==1 and s.messages[0].ends_with("Meeting at camp"),"approved announcements reach the host once")
	s.clear();s._load_roles(path);s.admitted(1,1,1);s.admitted(55,2,2)
	check(s.is_admin(1) and not s.is_admin(55),"host grant persists and guest body reuse grants no role")
	s.profile_confirmed(55,125)
	check(s.is_admin(55),"confirmed saved profile restores its admin permission")
	s.admin("remove","55");s.clear();s._load_roles(path);s.admitted(1,1,1);s.admitted(60,2,3);s.profile_confirmed(60,125)
	check(not s.is_admin(60),"revocation persists across restarts")
	s.receive(["links",[[60,54,9]]])
	check("54 ms · Good" in s.roster_lines()[1],"player list shows ping and link quality")
	s.receive(["links",[[60,60,95]]])
	check("Poor" in s.roster_lines()[1],"high latency variation lowers the quality indicator")
	host.frames.clear()
	s._save_due();s._save_started();s._saved(false);s._saved(true)
	check(host.frames.size()==3 and "failed" in host.frames[-1][1][1] and s.messages.is_empty(),"schedule and actual autosave result remain transient")

func party_reconnect()->void:
	var host:=ViewSession.new()
	host._server=true;host.mode="hosting";host.principal=1
	var social:RefCounted=host.social
	var domain:=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
	domain._server=true;domain._game_owner=weakref(host);domain._inventory=weakref(host)
	social.admitted(1,1,1)
	for id in [42,43,44]:
		host._peers[id]={"state":"active","principal":id}
		social.admitted(id,id,1)
		domain._connections[id]={"principal":id,"profile":id+100,"confirmed":false}
		check(domain.confirm_profile(id+100).ok,"gameplay confirms profile %d"%id)
	for id in [43,44]:
		social._change_party(42,"invite",id)
		social._change_party(id,"accept",42)
	social.reserve(43,123,false)
	social.admin("add","43")
	var pins:=preload("res://addons/player_runtime/map_markers.gd").new()
	pins.mark(Vector2(8,9));pins.activate(0)
	host._server_control(44,["party_marks",42,pins.capture_snapshot()])
	social.flush_markers()
	for id in [43,42]:
		host._peers.erase(id);domain._connections.erase(id)
		social.departed(id);social.expire_principal(id)
	check(social.members(44)==[44] and social.reservation(44).owner==44,"offline members do not block leadership or pending jobs")
	social.admitted(51,43,2)
	social.players[51].name="Player 43"
	social.profile_confirmed(51,301)
	check(social.party(51)==0,"a matching display name and reused body slot do not grant party access")
	host._peers[52]={"state":"active","principal":52}
	social.admitted(52,52,1)
	domain._connections[52]={"principal":52,"profile":143,"confirmed":false}
	check(social.party(52)==0 and domain.confirm_profile(143).ok and social.party(52)==44,"a confirmed profile under a new principal follows a leadership change")
	host.frames.clear()
	social.flush_markers()
	check(not social.is_admin(52) and social.reservation(52).key==123 and host.frames==[[52,["party_marks",44,pins.capture_snapshot()]]],"rejoin restores the shared job and current markers without restoring admin")
	social._change_party(44,"kick",52)
	social.departed(52);social.admitted(53,53,1);social.profile_confirmed(53,143)
	check(social.party(53)==0,"a kicked player cannot return by reconnecting")
	social.departed(44)
	social.admitted(54,54,1);social.profile_confirmed(54,142)
	social.admitted(55,55,1);social.profile_confirmed(55,144)
	check(social.members(54)==[54,55] and social.reservation(55).owner==54,"an entirely disconnected party reforms around the first returning member")
	social._change_party(55,"leave",0)
	social.departed(55);social.admitted(56,56,1);social.profile_confirmed(56,144)
	check(social.party(56)==0,"voluntary leave remains final")
	social._change_party(54,"invite",56);social._change_party(56,"accept",54)
	social.departed(56);social._change_party(54,"leave",0)
	social.admitted(57,57,1);social.profile_confirmed(57,144)
	check(social.party(57)==0 and social._reservations.is_empty(),"disbanding cancels outstanding returns")
	social.party_action("create")
	social.admitted(60,60,1)
	social.party_action("invite",60);social._change_party(60,"accept",1)
	social.departed(60);social.admitted(60,60,1)
	check(social.party(60)==1,"a retained principal resumes a movement-only party")
	social.departed(60);social.expire_principal(60)
	check(social._return_party.is_empty(),"unprofiled return expires with the retained body")
	social.departed(54);social.clear()
	check(social._return_party.is_empty(),"stopping the server forgets party returns")

func party_controls()->void:
	var host:=ViewSession.new()
	host._server=true;host.mode="hosting";host.principal=1
	var guest:=ViewSession.new()
	guest.mode="joined";guest.principal=42
	var roster:RefCounted=host.social
	roster.admitted(1,1,1)
	host._peers[11]={"state":"active","principal":42}
	host._peers[12]={"state":"active","principal":43}
	host._peers[13]={"state":"admitting","principal":44}
	roster.admitted(42,2,1);roster.admitted(43,3,1)
	host._server_control(13,["party","create",0])
	host._server_control(11,["party","accept",1])
	check(roster.party(42)==0 and roster.party(44)==0,"only admitted invited players can join")
	check(roster.party_action("invite",42)=="" and roster.invitation(42)==1 and roster.party(42)==0,"inviting creates a party without forcibly adding a member")
	for frame:Array in host.frames:
		if frame[0]==11:guest._client_control(frame[1])
	check(guest.social.invitation(42)==1 and "\n".join(guest.social.messages).count("invited you")==1,"private invitation displays once alongside the earlier rejected request")
	guest.social.party_action("accept",1)
	host._server_control(11,guest.frames[-1][1])
	check("accepted your party invitation" in roster.messages[-1],"leader sees an acceptance during play")
	host._server_control(11,["party","kick",1])
	host._server_control(11,["party","invite",43])
	check(roster.members(1)==[1,42] and roster.invitation(43)==0,"nonleaders cannot invite or remove members")
	host.frames.clear()
	check(roster.reserve(42,125,false) and not roster.reserve(1,126,false),"one pending job belongs to the whole party")
	for frame:Array in host.frames:
		var decoded:Dictionary=host.Wire.decode_value(host.Wire.encode_value(frame[1]))
		if frame[0]==11:guest._client_control(decoded.value)
		else:check(decoded.value[3].is_empty(),"outsiders do not receive the party reservation")
	check(guest.social.reservation(42).key==125 and guest.social.reservation(1).owner==42,"member sees the same job after wire decoding")
	roster.party_action("invite",43)
	host._server_control(12,["party","decline",1])
	check("declined your party invitation" in roster.messages[-1],"leader sees a decline during play")
	check(roster.invitation(43)==0 and roster.party(43)==0,"decline clears the pending invitation")
	roster.party_action("invite",43)
	roster.departed(1)
	check(roster.invitation(43)==0 and roster.party(42)==42 and roster.reservation(42).key==125,"leader departure transfers the reservation and invalidates outstanding invites")
	host._server_control(11,["party","invite",43])
	host._server_control(12,["party","accept",42])
	host._server_control(11,["party","kick",43])
	check(roster.party(43)==0 and roster.reservation(43).is_empty(),"removed player loses party access")
	host._server_control(11,["party","leave",0])
	check(roster.party(42)==0 and roster._reservations.is_empty(),"last member leaving clears the reservation")
	guest.social.clear()
	check(guest.social.members(42).is_empty() and guest.social.reservation(42).is_empty(),"server reset drops membership and pending quests")

func atomic_world_views()->void:
	var session:=ViewSession.new();var source:=BusyWorldSource.new()
	var journal:RefCounted=ClassDB.instantiate("NativeSessionJournal")
	var world:=PackedByteArray();world.resize(32);world.fill(7)
	check(journal.configure(world,1),"world-view control uses the real bounded native journal")
	session._server=true;session._world_source=source;session._world_journal=journal
	session._peers[11]={"state":"active"};session._peers[12]={"state":"catching_up"}
	session.view=3;session._send_view(11);session.view=4;session._send_view(11)
	check(session.frames.is_empty(),"busy world publication never sends a half-open world-view fence")
	check(session.has_method("_flush_views"),"deferred world view has an explicit lifecycle continuation")
	if not session.has_method("_flush_views"):return
	source.busy=false;session.call("_flush_views")
	check(session.frames==[[11,["view_begin",4,0]],[11,["view_world",4,0]],[11,["view_end",4]]],"publication readiness emits exactly one complete latest world view")
	session.frames.clear();session.call("_flush_views")
	check(session.frames.is_empty(),"completed world view does not repeat on idle presentation")
	source.busy=true;session._send_view(12);session._peers.erase(12);source.busy=false;session.call("_flush_views")
	check(session.frames.is_empty(),"removed peer cannot receive a previously deferred world view")
	session._world_journal=null;session._send_view(11)
	check(session.frames==[[11,["view_begin",4,0]],[11,["view_end",4]]],"ordinary session without public journal preserves its complete world-view fence")
	var site:=preload("res://addons/addon_coop_gameplay/world_source.gd").new()
	site._authority=true;site._journal=journal;session._public_host=true
	session._world_source=site;session._world_journal=journal;session.frames.clear()
	site.placement_started.connect(session._world_placement_started)
	check(site.reserve_location() and session.restoring_location() and session.frames==[[11,["location_hold",5]]],"reset holds guest prediction without sending a partial world view")
	var guest:=ViewSession.new();guest.mode="joined";guest.view=4
	guest._client_control(session.frames[0][1])
	check(guest.restoring_location(),"guest pauses movement while the host checkpoints")
	session.frames.clear()
	site.finish_location([]);session._flush_views()
	check(not session.restoring_location() and session.frames==[[11,["view_begin",5,0]],[11,["view_world",5,0]],[11,["view_end",5]]],"cancelled reset releases a complete unchanged world view")
	guest._client_control(["view_begin",5,0]);guest._client_control(["view_end",5])
	check(guest.restoring_location(),"receiving the view alone does not resume a guest")
	guest._check_view()
	guest._client_control(["location_hold",5])
	check(not guest.restoring_location() and guest.frames==[[1,["view_ready",5]]],"the installed view releases prediction and ignores an old hold")
class PendingActions extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var outcomes:Dictionary={}
	func _receipt(request:int,result:Dictionary)->void:
		outcomes[request]=result.duplicate(true);super._receipt(request,result)
class ActionOwner extends RefCounted:
	var inventory:RefCounted=Items.create_inventory()
	func revision()->int:return 1
	func select(_actor:int)->Dictionary:return {"ok":true,"changed":false,"revision":1}
	func move(_actor:int)->Dictionary:return inventory.transfer(0,1,1,inventory.snapshot().revision)
	func refuse(_actor:int)->Dictionary:return {"ok":false,"reason":"fixture_precondition"}
func check(ok:bool,label:String)->void:
	assertions+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
class CarriedSync extends "res://addons/addon_coop_gameplay/gameplay_domain.gd":
	var calls:Array=[]
	var view:=RefCounted.new()
	func presentation()->RefCounted:return view
	func action_ready()->bool:return true
	func submit_action(_handler:Callable,arguments:Array,_domain:StringName=&"gameplay")->Dictionary:
		calls.append(arguments.duplicate(true));return {"ok":true,"pending":true,"request":calls.size()}
func carried_slot_sync()->void:
	var hud:=preload("res://addons/player_runtime/player_hud.gd").new()
	root.add_child(hud)
	check(hud.inventory.grant(1,1,hud.inventory.get_revision()).ok,"carried selection fixture uses the actual HUD and native inventory")
	hud.active_slot=0;hud.active_item=1
	var sync:=CarriedSync.new();sync._controls=weakref(hud);sync._sync_carried()
	check(sync.calls.size()==1 and sync.calls[0][0]==0,"initial selected slot requires one ordinary presentation request")
	sync._receipt(sync._selection_request,{"ok":true})
	hud.inventory.consume(0,1,hud.inventory.get_revision());hud.active_item=0
	var native:PackedByteArray=hud.inventory.capture_storage_snapshot()
	sync._sync_carried()
	check(sync.calls.size()==1 and hud.inventory.capture_storage_snapshot()==native,"depleting the same selected slot does not enqueue a redundant presentation request ahead of normal interaction")
	var before:int=sync.calls.size()
	if sync._selection_request>=0:sync._receipt(sync._selection_request,{"ok":true})
	hud.active_slot=1;sync._sync_carried()
	check(sync.calls.size()==before+1 and sync.calls.back()[0]==1,"changing the selected slot still sends its new authoritative selection even with empty hands")
	sync._controls=null;hud.free()
func carried_refill()->void:
	var hud:=preload("res://addons/player_runtime/player_hud.gd").new()
	root.add_child(hud)
	var owner:RefCounted=Items.create_inventory()
	var sender:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	var receiver:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	var pickups:=preload("res://addons/world_runtime/material_pickups.gd").new()
	root.add_child(pickups)
	check(pickups.prepare(preload("res://addons/world_runtime/world_persistence.gd").new(),owner,false)
		and owner.grant(8,1,owner.get_revision()).ok and sender.bind_owner(2,owner)
		and receiver.bind_receiver(2,hud.inventory) and receiver.apply_records(sender.drain_records()),"authoritative rifle reaches the guest's private belt")
	hud.authoritative_inventory_received()
	hud.equip_inventory(0)
	var events:Array[int]=[]
	hud.tool_requested.connect(func(item:int):events.append(item))
	var revision:int=owner.get_revision()
	check(not pickups.drop_one(owner,0,revision-1,Vector3.ZERO).ok and sender.drain_records().is_empty()
		and hud.active_item==8 and events.is_empty(),"stale drop leaves the guest rifle equipped")
	check(pickups.drop_one(owner,0,revision,Vector3.ZERO).ok and hud.active_item==8
		and receiver.apply_records(sender.drain_records()),"guest waits for the host's confirmed drop")
	hud.authoritative_inventory_received()
	check(hud.active_item==0 and events==[0],"confirmed depletion clears the guest hands once")
	var reachable:=func(_point:Vector3):return true
	check(not pickups.collect_near(Vector3.UP*10,owner,reachable).ok and sender.drain_records().is_empty()
		and events==[0],"out-of-reach pickup leaves the guest empty-handed")
	check(pickups.collect_near(Vector3.ZERO,owner,reachable).ok and hud.active_item==0,"no speculative guest equip before inventory delivery")
	var packet:PackedByteArray=sender.drain_records()
	check(receiver.apply_records(packet),"authoritative refill reaches the private receiver")
	hud.authoritative_inventory_received()
	var restored:PackedByteArray=hud.capture_snapshot()
	receiver.apply_records(packet)
	hud.authoritative_inventory_received()
	check(hud.active_slot==0 and hud.active_item==8 and events==[0,8] and hud.capture_snapshot()==restored
		and restored==owner.capture_storage_snapshot(),"guest re-equips the refilled slot exactly once across duplicate delivery")
	hud.show_active_tool(hud.GroundCatalog.ITEMS[0])
	check(hud.active_item==hud.GroundCatalog.ITEMS[0] and events==[0,8],"unchanged belt refresh respects the ground tool override")
	hud.free();pickups.free()
func measure_refill()->void:
	# Match the world's synchronous show_active_tool callback. Count a manual
	# recovery separately so both implementations start every cycle equipped.
	var hud:=preload("res://addons/player_runtime/player_hud.gd").new()
	root.add_child(hud)
	hud.tool_requested.connect(hud.show_active_tool)
	hud.equip_inventory(0)
	var paints:=[0]
	hud.hud_refreshed.connect(func():paints[0]+=1)
	for cycles:int in [4,100,100]:
		var repairs:=0
		var elapsed:=0
		paints[0]=0
		var memory:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		for i in cycles:
			hud.inventory.consume(0,1,hud.inventory.get_revision())
			var start:=Time.get_ticks_usec()
			hud.refresh()
			elapsed+=Time.get_ticks_usec()-start
			hud.inventory.grant(1,1,hud.inventory.get_revision())
			start=Time.get_ticks_usec()
			hud.refresh()
			elapsed+=Time.get_ticks_usec()-start
			if hud.active_slot!=0:
				repairs+=1
				hud.equip_inventory(0)
		print("BELT_REFILL cycles=",cycles," refresh_us=",elapsed," manual=",repairs," paints=",paints[0],
			" objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects,
			" bytes_delta=",OS.get_static_memory_usage()-memory," peak_bytes=",OS.get_static_memory_peak_usage())
	hud.free()
func public_carried_views(game:Node)->void:
	var source=preload("res://addons/addon_coop_gameplay/actor_presentation.gd").new()
	var motion=preload("res://addons/addon_game_session/player_bridge.gd").new()
	var pawn:=CharacterBody3D.new();game.add_child(pawn);pawn.position=Vector3(10,2,10)
	var pivot:=Node3D.new();pawn.add_child(pivot);pawn.set_meta("_tf_player_view",pivot.get_instance_id())
	motion._authority=true;motion._actors[101]={"body":pawn,"entity":7,"generation":3,"owned":true}
	source._authority=true;source._motion=weakref(motion);source._scene=weakref(game)
	check(source.bind_owner(ClassDB.instantiate("NativeReplicatedValues")) and source.admit_actor(101,7,3,false),"public carried family binds the existing native codec and canonical actor generation")
	var inventory:RefCounted=Items.create_inventory();inventory.grant(1,1,0)
	var state:={"principal":101,"generation":3,"inventory":inventory,"origin":pawn.position}
	var original:PackedByteArray=inventory.capture_storage_snapshot()
	var old_actor:Dictionary=state.duplicate();old_actor.generation=2
	check(not source.select(old_actor,0).ok and not source.select(state,32).ok and source.native_owner.replication_baseline().is_empty(),"old actor generation and invalid slot cannot create public equipment or mutate an owner")
	check(source.select(state,0).ok and inventory.capture_storage_snapshot()==original and source.native_owner.get_value(14).value==1,"public selection resolves the actual owned slot without debiting or broadcasting its native inventory")
	source._tick=100;motion._current_tick=108;source.action(state)
	check(source.native_owner.get_value(15).value==100 and source.native_owner.replication_baseline().size()==112,"held item and accepted action use exactly two56-byte canonical native records")
	var receiver:RefCounted=ClassDB.instantiate("NativeReplicatedValues")
	check(receiver.apply_records(source.native_owner.drain_records()) and receiver.get_value(14).value==1 and receiver.get_value(15).value==100,"normal native codec transports held item and action unchanged without another script wire schema")
	source.present(0)
	var visual:Dictionary=source._visuals[7];var carried:Node3D=visual.root.get_ref()
	check(carried.get_parent()==pivot and visual.mesh.get_ref().visible and carried.rotation.x< -.1,"actual remote view mounts one held mesh on its admitted look pivot and presents a bounded swing cue")
	motion._current_tick=200;source.present(0)
	check(is_zero_approx(carried.rotation.x),"late or old action state cannot replay an expired swing")
	check(source.native_owner.drain_records().is_empty() and source.simulate(24,1) and source.native_owner.drain_records().is_empty(),"unchanged held state and stationary interest publish no redundant native records")
	inventory.consume(0,1,inventory.get_revision());source.simulate(25,1);source.present(0)
	check(source.native_owner.get_value(14).value==0 and not visual.mesh.get_ref().visible,"canonical inventory depletion immediately clears the public held image without another selection request")
	inventory.grant(1,1,inventory.get_revision());source.simulate(26,1);source.present(0)
	check(receiver.apply_records(source.native_owner.drain_records()) and receiver.get_value(14).value==1
		and visual.mesh.get_ref().visible,"observer sees the refilled tool on the same actor")
	inventory.consume(0,1,inventory.get_revision())
	check(inventory.extend_catalog(PackedInt64Array([16777217,2,0])) and inventory.grant(16777217,1,inventory.get_revision()).ok,"future package item fixture uses the real live native schema extension and an ID beyond float32 integer precision")
	source.select(state,0);source.present(0)
	check(source.native_owner.get_value(14).value==16777217 and visual.mesh.get_ref().mesh==game.pickups.meshes[0] and visual.mesh.get_ref().visible,"future held item keeps its exact integer ID and uses the existing universal mesh fallback without a router entry")
	var snapshot:PackedByteArray=source.native_owner.replication_baseline();source.retire_actor(101,7,2)
	check(source.native_owner.replication_baseline()==snapshot,"an old actor generation cannot retire the current player's public view")
	source.retire_actor(101,7,3)
	check(not source.native_owner.get_value(14).ok and not source.native_owner.get_value(15).ok,"real actor retirement publishes native tombstones for both public values")
	check(source.admit_actor(102,7,4,false),"a newer canonical actor generation can reuse its bounded public slot")
	state.principal=102;state.generation=4;source.select(state,0)
	check(source.native_owner.get_value(14).generation==4,"reused public slot carries the new generation rather than resurrecting the retired player")
	source.stop();motion._actors.clear();pawn.queue_free()
func equipment_projection_order(hud:Node,queue:RefCounted)->void:
	var carried:RefCounted=Items.create_inventory();carried.grant(301,1,0)
	var worn:RefCounted=Items.create_equipment(carried)
	var source:RefCounted=ClassDB.instantiate("NativeSessionInventory");var view:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	var equipment_source:RefCounted=ClassDB.instantiate("NativeSnapshotReplica");var equipment_view:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(source.bind_owner(2,carried) and view.bind_receiver(2,hud.inventory) and view.apply_records(source.drain_records()) and equipment_source.configure(worn,&"container_patch_state") and equipment_source.bind_owner(2,worn) and equipment_view.configure(hud.equipment,&"container_patch_state") and equipment_view.bind_receiver(2,hud.equipment) and equipment_view.apply_records(equipment_source.replication_baseline()),"real private inventory and equipment components establish one matching native HUD baseline")
	hud.refresh();hud.resource_feed.allowed=func()->bool:return true
	hud.resource_feed.reset(hud.inventory.snapshot(),hud.equipment.snapshot(1));hud.equipment_request=queue.equipment
	var queued:Dictionary=hud.move_equipment(false,0,0,hud.inventory.snapshot().revision,hud.equipment.snapshot(1).store_revision)
	print("GEAR_OBSERVER ",JSON.stringify({"phase":"queued","result":queued,"pending":hud._pending_profile,"gains":hud.resource_feed.active.map(func(entry:Dictionary)->Array:return [entry.item,entry.count]),"totals":hud.resource_feed.previous}))
	check(worn.drag_slots(1,carried,false,true,0,0,1,carried.snapshot().revision,worn.snapshot(1).store_revision).ok and view.apply_records(source.drain_records()),"actual authority commits clothing and first delivers only the changed carried owner")
	hud.authoritative_inventory_received()
	print("GEAR_OBSERVER ",JSON.stringify({"phase":"carried","pending":hud._pending_profile,"inventory_revision":hud.inventory.snapshot().revision,"equipment_revision":hud.equipment.container_patch_state().revision,"gains":hud.resource_feed.active.map(func(entry:Dictionary)->Array:return [entry.item,entry.count]),"totals":hud.resource_feed.previous}))
	check(not hud._pending_profile.is_empty() and not hud.resource_feed.active.any(func(entry:Dictionary)->bool:return entry.item==301),"partial private equipment delivery cannot invent a gain before its other canonical owner arrives")
	check(equipment_view.apply_records(equipment_source.drain_records()),"the second private component installs the original native worn record")
	hud.authoritative_equipment_received()
	print("GEAR_OBSERVER ",JSON.stringify({"phase":"worn","pending":hud._pending_profile,"inventory_revision":hud.inventory.snapshot().revision,"equipment_revision":hud.equipment.container_patch_state().revision,"gains":hud.resource_feed.active.map(func(entry:Dictionary)->Array:return [entry.item,entry.count]),"totals":hud.resource_feed.previous}))
	check(hud._pending_profile.get("kind","")=="equipment","private clothing projections arriving before the command receipt retain the normal action gate")
	hud.profile_action_receipt("equipment",{"ok":true})
	check(hud._pending_profile.is_empty() and not hud.resource_feed.active.any(func(entry:Dictionary)->bool:return entry.item==301),"completed normal equip never reports its existing clothing as another acquired item")
	hud.move_equipment(true,0,0,hud.inventory.snapshot().revision,hud.equipment.snapshot(1).store_revision)
	hud.profile_action_receipt("equipment",{"ok":true})
	check(hud._pending_profile.get("kind","")=="equipment","a clothing command receipt before private projections cannot complete the normal gesture early")
	check(worn.drag_slots(1,carried,true,false,0,0,1,carried.snapshot().revision,worn.snapshot(1).store_revision).ok and equipment_view.apply_records(equipment_source.drain_records()),"reverse normal transfer first delivers the empty native equipment record")
	hud.authoritative_equipment_received();check(view.apply_records(source.drain_records()),"reverse transfer finally delivers the canonical carried item")
	hud.authoritative_inventory_received()
	check(hud._pending_profile.is_empty() and not hud.resource_feed.active.any(func(entry:Dictionary)->bool:return entry.item==301),"opposite component arrival order also cannot count unequipped clothing as a new pickup")
	hud.equipment_request=Callable()
	var menu:=Node.new();hud.get_parent().add_child(menu);var page:=Control.new();menu.add_child(page)
	hud.mount_developer_pages(menu,{"Dev Bag":page});hud.transfer_request=queue.transfer;hud.refresh_developer_tabs()
	var developer_tab:Button
	for child:Node in hud.side_tabs.get_children():
		if child is Button and child.text=="Dev Bag":developer_tab=child
	check(developer_tab!=null and not developer_tab.visible,"shared authority hides unported developer inventory pages")
	hud.show_side("Dev Bag",false)
	check(hud.active_tab!="Dev Bag" and not hud.developer_panel.visible,"direct navigation cannot expose an unported developer inventory during shared play")
	hud.clear_transfer_binding(queue.transfer);hud.refresh_developer_tabs();hud.show_side("Dev Bag",false)
	check(developer_tab.visible and hud.active_tab=="Dev Bag" and hud.developer_panel.visible,"original offline developer inventory remains available after authority teardown")
	hud.show_side("Backpack");hud.developer_menu=null;menu.queue_free()
func run()->void:
	server_chat()
	party_chat()
	party_reconnect()
	server_services()
	party_controls()
	for extension in ["tf_runtime/tf_runtime","player_runtime/player_runtime"]:GDExtensionManager.load_extension("res://addons/"+extension+".gdextension")
	GDExtensionManager.load_extension("res://addons/world_runtime/world_runtime.gdextension")
	atomic_world_views()
	var game:=Game.new();root.add_child(game)
	game.player_hud.gameplay_construction=true;game.add_child(game.player_hud)
	var hud:Node=game.player_hud;hud.inventory_open=true
	var queue:=Queue.new();var initial:Dictionary=hud.inventory.snapshot()
	check(hud.transfer_stack(5,10,1,initial.revision).ok and hud.inventory.snapshot().slots[10].count==1,"offline transfer keeps the canonical native operation")
	var owner:RefCounted=hud.inventory.snapshot_view(hud.inventory.capture_storage_snapshot(),hud.inventory.snapshot().revision)
	var sender:RefCounted=ClassDB.instantiate("NativeSessionInventory");var receiver:RefCounted=ClassDB.instantiate("NativeSessionInventory")
	check(sender.bind_owner(2,owner) and receiver.bind_receiver(2,hud.inventory) and receiver.apply_records(sender.drain_records()),"real private component binds the canonical HUD inventory")
	hud.transfer_request=queue.transfer
	var before:PackedByteArray=hud.inventory.capture_storage_snapshot();var revision:int=hud.inventory.snapshot().revision
	hud.drop_stack("player",11,{"owner":hud.get_instance_id(),"side":"player","slot":10,"count":1,"revision":revision})
	check(queue.calls==[[10,11,1,revision]] and hud.inventory.capture_storage_snapshot()==before,"normal drag submits exactly its source/count/revision without a local mutation")
	check(not hud.transfer_stack(5,12,1,revision).ok and queue.calls.size()==1,"a second inventory gesture cannot race an unacknowledged transfer")
	check(owner.transfer(10,11,1,revision).ok and receiver.apply_records(sender.drain_records()),"authority commits once and real private records update the receiving owner")
	hud.authoritative_inventory_received()
	check(hud._pending_transfer.is_empty() and hud.inventory.snapshot().slots[11].count==1,"HUD clears pending state only after authoritative inventory publication")
	hud.equip_inventory(11)
	check(queue.calls.size()==2 and hud._pending_equip>=0 and hud.active_slot!=hud._pending_equip,"backpack equip waits for its real belt transfer")
	var request:Array=queue.calls[-1]
	check(owner.transfer(request[0],request[1],request[2],request[3]).ok and receiver.apply_records(sender.drain_records()),"equipping reuses the same native transfer and owner-only record")
	hud.authoritative_inventory_received()
	check(hud._pending_equip==-1 and hud.active_slot==request[1] and hud.active_item==hud.inventory.snapshot().slots[request[1]].item,"authoritative belt result equips the actual received item")
	var next:int=hud.inventory.snapshot().revision
	check(hud.transfer_stack(5,12,1,next).get("pending",false),"next valid gesture queues after the prior inventory fence")
	before=hud.inventory.capture_storage_snapshot();hud.inventory_transfer_receipt({"ok":false,"reason":"stale_revision"})
	check(hud._pending_transfer.is_empty() and hud.inventory.capture_storage_snapshot()==before and hud.message.text=="stale_revision","refused authority receipt unlocks controls without inventing inventory changes")
	hud.clear_transfer_binding(Callable())
	check(hud.transfer_request.is_valid(),"another component cannot clear this authority binding")
	hud.clear_transfer_binding(queue.transfer)
	check(not hud.transfer_request.is_valid() and hud._pending_transfer.is_empty(),"owning component releases controls and pending state on teardown")
	check(hud.transfer_stack(5,12,1,hud.inventory.snapshot().revision).ok,"offline transfer is restored after authority teardown")
	var crafting=preload("res://addons/player_runtime/crafting.gd");var brick:=-1
	for i in crafting.RECIPES.size():
		if crafting.RECIPES[i].outputs==[101,1]:brick=i;break
	hud.inventory.grant(201,4,hud.inventory.snapshot().revision);hud.refresh()
	before=hud.inventory.capture_storage_snapshot();var before_xp:PackedByteArray=hud.progression.capture_storage_snapshot()
	hud.craft_request=queue.craft;hud.skill_request=queue.skill;hud.craft_recipe(brick)
	check(hud._pending_profile.get("kind","")=="craft" and hud.inventory.capture_storage_snapshot()==before and hud.progression.capture_storage_snapshot()==before_xp,"normal crafting button queues without optimistic materials, output or XP")
	var count:int=queue.calls.size();hud.craft_recipe(brick)
	check(queue.calls.size()==count,"repeated crafting gesture waits for authoritative private publication")
	hud.profile_action_receipt("craft",{"ok":false,"reason":"stale_revision"})
	check(hud._pending_profile.is_empty() and hud.inventory.capture_storage_snapshot()==before and hud.progression.capture_storage_snapshot()==before_xp,"craft refusal unlocks UI and retains actual inventory and progression")
	hud.craft_recipe(brick);crafting.craft(hud.inventory,brick,1,hud.inventory.snapshot().revision,hud.progression);hud.authoritative_inventory_received()
	check(hud._pending_profile.get("kind","")=="craft","native crafting publication before its command receipt retains the normal action gate")
	hud.profile_action_receipt("craft",{"ok":true})
	check(hud._pending_profile.is_empty(),"normal crafting pending gesture clears on real native inventory publication")
	hud.progression.award(800,hud.progression.snapshot().revision);hud.authoritative_progression_received();before_xp=hud.progression.capture_storage_snapshot()
	var xp_revision:int=hud.progression.snapshot().revision
	check(hud.spend_skill(1,xp_revision).get("pending",false) and hud.progression.capture_storage_snapshot()==before_xp,"normal skills control queues against its current view without local rank mutation")
	hud.profile_action_receipt("skill",{"ok":true})
	check(hud._pending_profile.get("kind","")=="skill","a successful skill command receipt still waits for the actual private progression publication")
	hud.progression.spend(1,xp_revision);hud.authoritative_progression_received()
	check(hud._pending_profile.is_empty() and hud.progression.snapshot().skills[1]==1,"skill control resumes only after actual native progression publication")
	hud.transfer_request=queue.transfer;hud.clear_transfer_binding(queue.transfer)
	check(not hud.craft_request.is_valid() and not hud.skill_request.is_valid(),"authority teardown releases crafting and skills callbacks belonging to the same owner")
	hud.inventory.grant(301,1,hud.inventory.snapshot().revision);hud.inventory.grant(218,1,hud.inventory.snapshot().revision);hud.refresh()
	var clothing_slot:=-1;var food_slot:=-1
	for index in 32:
		var row:Dictionary=hud.inventory.snapshot().slots[index]
		if row.item==301:clothing_slot=index
		if row.item==218:food_slot=index
	hud.equipment_request=queue.equipment;hud.use_request=queue.use;before=hud.inventory.capture_storage_snapshot();var worn:PackedByteArray=hud.equipment.capture_storage_snapshot()
	check(hud.move_equipment(false,clothing_slot,0,hud.inventory.snapshot().revision,hud.equipment.snapshot(1).store_revision).get("pending",false) and hud.inventory.capture_storage_snapshot()==before and hud.equipment.capture_storage_snapshot()==worn,"normal clothing gesture queues without optimistic changes to either native owner")
	hud.authoritative_inventory_received()
	check(not hud._pending_profile.is_empty(),"one unchanged owner cannot release a pending cross-owner equipment gesture")
	hud.profile_action_receipt("equipment",{"ok":true})
	hud.equipment.drag_slots(1,hud.inventory,false,true,clothing_slot,0,1,hud.inventory.snapshot().revision,hud.equipment.snapshot(1).store_revision);hud.authoritative_inventory_received();hud.authoritative_equipment_received()
	check(hud._pending_profile.is_empty() and hud.equipment.snapshot(1).slots[0].item==301,"equipment gesture settles after both actual native owners publish")
	var condition:PackedByteArray=hud.survival.capture_storage_snapshot();hud.survival_active=func()->bool:return true
	hud.tick_survival()
	check(hud.survival.capture_storage_snapshot()==condition,"bound shared HUD timer never advances its local survival projection")
	before=hud.inventory.capture_storage_snapshot()
	check(hud.use_item(food_slot,hud.inventory.snapshot().revision) and hud.inventory.capture_storage_snapshot()==before and hud.survival.capture_storage_snapshot()==condition,"normal consumable gesture queues without local food debit or hunger mutation")
	hud.profile_action_receipt("use",{"ok":false,"reason":"already_full"})
	check(hud._pending_profile.is_empty() and hud.inventory.capture_storage_snapshot()==before,"refused consumable action retains inventory and unlocks normal controls")
	hud.transfer_request=queue.transfer;hud.clear_transfer_binding(queue.transfer)
	check(not hud.equipment_request.is_valid() and not hud.use_request.is_valid(),"owning authority releases equipment and consumable bindings on teardown")
	var driver:RefCounted=preload("res://addons/player_runtime/player_driver.gd").new();driver._game=weakref(game)
	check(not driver.inventory_available(),"shared menu cannot enable offline mutation fallback when player authority bindings are absent")
	hud.transfer_request=queue.transfer;hud.craft_request=queue.craft;hud.skill_request=queue.skill;hud.equipment_request=queue.equipment;hud.use_request=queue.use
	check(driver.inventory_available(),"shared menu discovers the actual complete authority-bound HUD instead of disabling it for every motion driver")
	hud.clear_transfer_binding(queue.transfer);driver._game=null
	var domain:RefCounted=preload("res://addons/addon_coop_gameplay/gameplay_domain.gd").new()
	var dispatcher:RefCounted=preload("res://addons/tf_runtime/engine/command_dispatch.gd").new();domain._commands=dispatcher
	var action:=Action.new();action.domain=domain;action.inventory=Items.create_inventory();action.inventory.grant(101,2,0)
	var token:=RefCounted.new();var Command=preload("res://addons/tf_runtime/api/command.gd")
	check(dispatcher.register(action.move,action.revision,&"proof") and dispatcher.bind_actor(token,1),"actual reflected dispatcher binds the local native-action result path")
	var first:Dictionary=dispatcher.execute(token,Command.new(1,&"proof.move",[],1))
	var second:Dictionary=dispatcher.execute(token,Command.new(2,&"proof.move",[],1))
	check(first.ok and second.ok and action.inventory.snapshot().slots[1].count==2,"two consecutive actual native actions produce valid committed receipts without faulting the dispatcher")
	check(not first.quiescent and not second.quiescent and domain.quiesce(),"local authority refuses lifecycle teardown while a reflected mutation is in flight")
	var bytes:PackedByteArray=action.inventory.capture_storage_snapshot()
	check(dispatcher.execute(token,Command.new(2,&"proof.move",[],1))==second and action.inventory.capture_storage_snapshot()==bytes,"native action receipt retry does not repeat the inventory mutation")
	delayed_craft_progression(hud,queue,brick)
	max_level_crafting(hud,queue,brick)
	equipment_projection_order(hud,queue)
	carried_slot_sync()
	carried_refill()
	if "--measure-refill" in OS.get_cmdline_user_args():measure_refill()
	public_carried_views(game)
	await client_action_window()
	domain.end();action.domain=null
	game.queue_free();await process_frame;await process_frame
	print("COOP_CONTROLS assertions=",assertions," failures=",failures)
	quit(0 if failures==0 else 1)

func client_action_window()->void:
	var Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
	var Dispatch=preload("res://addons/tf_runtime/engine/command_dispatch.gd")
	var host:RefCounted=Adapter.new();var client:RefCounted=Adapter.new();host.activate();client.activate()
	var authority:RefCounted=Dispatch.new();var receiver:RefCounted=Dispatch.new();var owner:=ActionOwner.new()
	owner.inventory.grant(101,8,owner.inventory.snapshot().revision)
	check(authority.register(owner.select,owner.revision,&"proof") and authority.register(owner.move,owner.revision,&"proof") and authority.register(owner.refuse,owner.revision,&"proof") and host.attach(authority) and client.attach(receiver),"pending user action binds the actual reflected dispatcher and original native inventory")
	var probe:=PacketPeerUDP.new();probe.bind(0,"127.0.0.1");var number:=probe.get_local_port();probe.close()
	check(host.start_server(root,number) and client.start_client(root,number,host.grant(2)),"pending user action uses the actual bounded ENet transport")
	var deadline:=Time.get_ticks_msec()+5000
	while not client.connected() and Time.get_ticks_msec()<deadline:await process_frame
	check(client.connected(),"pending user action authenticates its ordinary connection")
	var session:=ActionSession.new();var profiles:=PendingActions.new()
	profiles._session=weakref(session);profiles._port=client;profiles._client_ready=true;client.receipt.connect(profiles._receipt)
	var initial:PackedByteArray=owner.inventory.capture_storage_snapshot()
	var first:Dictionary=profiles.submit_action(owner.select,[],&"proof");var second:Dictionary=profiles.submit_action(owner.move,[],&"proof")
	check(first.get("pending",false) and second.get("pending",false) and second.request==first.request+1 and owner.inventory.capture_storage_snapshot()==initial,"one normal user action can wait behind a real in-flight presentation command without optimistic native mutation")
	if second.get("pending",false):
		check(not profiles.submit_action(owner.move,[],&"proof").ok,"a second waiting user action is refused at the fixed one-slot local bound")
		check(not profiles.quiesce(),"lifecycle quiescence waits while an unsent local intent still owns its bounded slot")
		deadline=Time.get_ticks_msec()+5000
		while not profiles.outcomes.has(second.request) and Time.get_ticks_msec()<deadline:
			profiles.advance_actions(Engine.get_physics_frames());await process_frame
		check(profiles.outcomes.get(second.request,{}).get("ok",false) and owner.inventory.snapshot().slots[1].count==1,"the retained normal intent commits once through the same actual wire and native owner after its prerequisite receipt")
		first=profiles.submit_action(owner.refuse,[],&"proof");second=profiles.submit_action(owner.move,[],&"proof")
		initial=owner.inventory.capture_storage_snapshot();deadline=Time.get_ticks_msec()+5000
		while not profiles.outcomes.has(second.get("request",-1)) and Time.get_ticks_msec()<deadline:
			profiles.advance_actions(Engine.get_physics_frames());await process_frame
		check(profiles.outcomes.has(first.request) and not profiles.outcomes[first.request].ok and profiles.outcomes.has(second.request) and not profiles.outcomes[second.request].ok and owner.inventory.capture_storage_snapshot()==initial,"refusing the prerequisite cancels the unsent next intent without skipped native IDs or an automatic mutation retry")
		first=profiles.submit_action(owner.select,[],&"proof");second=profiles.submit_action(owner.move,[],&"proof");profiles.outcomes.erase(second.request);session.view+=1
		deadline=Time.get_ticks_msec()+5000
		while not profiles.outcomes.has(second.request) and Time.get_ticks_msec()<deadline:
			profiles.advance_actions(Engine.get_physics_frames());await process_frame
		check(profiles.outcomes.has(second.request) and not profiles.outcomes[second.request].ok and owner.inventory.capture_storage_snapshot()==initial,"a changed world view cancels the unsent action instead of replaying its captured intent into a new view")
		deadline=Time.get_ticks_msec()+5000
		while client.pending_request()>0 and Time.get_ticks_msec()<deadline:await process_frame
		first=profiles.submit_action(owner.select,[],&"proof");second=profiles.submit_action(owner.move,[],&"proof");profiles.outcomes.erase(second.request);session.generation+=1
		profiles.advance_actions(Engine.get_physics_frames())
		check(profiles.outcomes.has(second.request) and not profiles.outcomes[second.request].ok and owner.inventory.capture_storage_snapshot()==initial,"a changed player generation cancels the unsent intent without spending inventory")
		deadline=Time.get_ticks_msec()+5000
		while client.pending_request()>0 and Time.get_ticks_msec()<deadline:await process_frame
		first=profiles.submit_action(owner.select,[],&"proof");second=profiles.submit_action(owner.move,[],&"proof");profiles.outcomes.erase(second.request)
		client.stop();profiles.advance_actions(Engine.get_physics_frames())
		check(profiles.outcomes.has(second.request) and not profiles.outcomes[second.request].ok and owner.inventory.capture_storage_snapshot()==initial,"closing the actual connection cancels the old epoch's unsent intent without replay or debit")
	deadline=Time.get_ticks_msec()+5000
	while not client._pending.is_empty() and Time.get_ticks_msec()<deadline:await process_frame
	client.receipt.disconnect(profiles._receipt);profiles._port=null;profiles._session=null
	check(client.stop() and host.stop(),"pending-action proof releases both ordinary transport owners")
	authority.close();receiver.close()

func delayed_craft_progression(hud:Node,queue:RefCounted,recipe:int)->void:
	var owner:RefCounted=preload("res://addons/player_runtime/progression_rules.gd").create()
	owner.restore_storage_snapshot(hud.progression.capture_storage_snapshot())
	var source:RefCounted=ClassDB.instantiate("NativeSnapshotReplica");var view:RefCounted=ClassDB.instantiate("NativeSnapshotReplica")
	check(source.configure(owner,&"snapshot") and view.configure(hud.progression,&"snapshot") and source.bind_owner(2,owner) and view.bind_receiver(2,hud.progression) and view.apply_records(source.replication_baseline()),"delayed crafting uses the real private native progression source and projection")
	hud.authoritative_progression_received();hud.inventory_open=true;hud.craft_request=queue.craft
	hud.inventory.grant(201,4,hud.inventory.snapshot().revision);hud.refresh()
	var xp:int=hud.progression.snapshot().xp;hud.craft_recipe(recipe)
	var result:Dictionary=preload("res://addons/player_runtime/crafting.gd").craft(hud.inventory,recipe,1,hud.inventory.snapshot().revision,owner)
	hud.authoritative_inventory_received();hud.profile_action_receipt("craft",result)
	check(result.ok and result.experience>0 and hud._pending_profile.get("kind","")=="craft" and hud.progression.snapshot().xp==xp,"inventory and receipt before earned private XP cannot unlock a normal crafting gesture early")
	check(view.apply_records(source.drain_records()),"delayed progression arrives through the original native snapshot codec")
	hud.authoritative_progression_received()
	check(hud._pending_profile.is_empty() and hud.progression.snapshot().xp==xp+result.experience,"actual earned XP publication completes the acknowledged normal crafting gesture")
	hud.craft_request=Callable()

func max_level_crafting(hud:Node,queue:RefCounted,recipe:int)->void:
	for step in 128:
		var state:Dictionary=hud.progression.snapshot()
		if state.level==state.maximum_level:break
		hud.progression.award(mini(1000000,int(state.next_level)-int(state.xp)),state.revision)
	var revision:int=hud.progression.snapshot().revision
	hud.inventory_open=true;hud.craft_request=queue.craft
	hud.inventory.grant(201,4,hud.inventory.snapshot().revision);hud.refresh()
	hud.craft_recipe(recipe)
	var result:Dictionary=preload("res://addons/player_runtime/crafting.gd").craft(hud.inventory,recipe,1,hud.inventory.snapshot().revision,hud.progression)
	hud.authoritative_inventory_received()
	check(result.ok and result.experience==0 and hud.progression.snapshot().level==hud.progression.snapshot().maximum_level and hud._pending_profile.get("kind","")=="craft","actual max-level crafting changes inventory but retains its command gate without inventing XP")
	hud.profile_action_receipt("craft",result)
	check(hud._pending_profile.is_empty() and hud.progression.snapshot().revision==revision,"zero-XP crafting completes after its receipt without waiting for an impossible progression revision")
	hud.craft_request=Callable()
