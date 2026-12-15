# SPDX-License-Identifier: 0BSD
extends SceneTree
## No real gateway or public listing. --directory-live uses a random, isolated
## Forge test room with synthetic data. ENet always uses loopback.
const Directory=preload("res://addons/hub/server_directory.gd")
const Advertiser=preload("res://addons/hub/public_host.gd")
const Browser=preload("res://addons/hub/server_browser.gd")
const Session=preload("res://addons/addon_game_session/session_service.gd")
const Adapter=preload("res://addons/addon_network_peer/network_peer.gd")
const Context=preload("res://addons/tf_runtime/engine/world_context.gd")
const Registry=preload("res://addons/ui_sets/registry.gd")
const Build=preload("res://addons/world_runtime/build_identity.gd")
var failures:=0
var row:={"name":"Forest test","ip":"1.1.1.1","v":1,"id":"a".repeat(64),"port":29871,"used":1,"capacity":3}

class LocalDirectory extends "res://addons/hub/server_directory.gd":
	func start(advert:Dictionary={},_room:String=ROOM)->void:
		listing=advert.duplicate()
		published=not listing.is_empty()
		online=true
	func tick(_delta:float)->void:pass

class TestGateway extends RefCounted:
	var address:="1.1.1.1"
	var refused:=false
	var calls:Array=[]
	var deleted:=0
	func discover(_timeout:int)->int:return UPNP.UPNP_RESULT_SUCCESS
	func get_gateway()->RefCounted:return self
	func is_valid_gateway()->bool:return true
	func query_external_address()->String:return address
	func add_port_mapping(port:int,internal:int,_name:String,proto:String,seconds:int)->int:
		calls.append([port,internal,proto,seconds])
		return FAILED if refused else UPNP.UPNP_RESULT_SUCCESS
	func delete_port_mapping(port:int,proto:String)->int:
		if port==29871 and proto=="UDP":deleted+=1
		return UPNP.UPNP_RESULT_SUCCESS

class TestLoader extends "res://addons/world_runtime/world_session.gd":
	var selected:Dictionary={}
	func _enter_tree()->void:pass
	func _ready()->void:pass
	func begin_public_join(address:String,port:int,token:String,_provider_id:String="example.game_session",listed:bool=false,_retrying:bool=false)->Dictionary:
		selected={"ip":address,"port":port,"id":token,"listed":listed}
		return {"ok":true}

class PanelSession extends "res://addons/addon_game_session/session_service.gd":
	var request:Dictionary={}
	func host_world(_parent:Node,_port:int,_capacity:int=8,_address:String="127.0.0.1",listing:Dictionary={})->Dictionary:
		request=listing
		return {"ok":true}

class TestHost extends "res://addons/addon_game_session/session_service.gd":
	var last_close:=""
	var last_phase:=""
	func _native_signature()->PackedByteArray:return "host".sha256_buffer()
	func _trace_host_join(peer:int,step:String,reason:String="")->void:
		super._trace_host_join(peer,step,reason)
		if step=="closed":
			last_close=reason
			last_phase=_world_joins[peer].phase

# Stop at the real receiver's acknowledgement. No manifest or saved world
# is written and no worker receives any bulk data.
class ReceiverGate extends Node:
	var acknowledged:=false
	var nonce:PackedByteArray
	func receive_control(_peer:int,fields:Array)->bool:
		acknowledged=fields==["world_receiver_ready",1,nonce]
		return acknowledged
	func status()->Dictionary:return {}
	func stop()->void:pass

func check(result:bool,label:String)->void:
	if not result:failures+=1
	print("PASS " if result else "FAIL ",label)

func _initialize()->void:
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	run.call_deferred()

func run()->void:
	check(preload("res://addons/hub/settings.gd").DEFAULTS.public_host,"public hosting defaults on")
	test_directory()
	await test_ui()
	await test_gateway()
	await test_admission()
	if "--directory-live" in OS.get_cmdline_user_args():await test_live()
	print("SERVER_DIRECTORY failures=",failures)
	quit(1 if failures else 0)

func event(data:Dictionary,sender:String="host")->Dictionary:
	return {"type":"event","event":Directory.ANNOUNCE,"peer_id":sender,"data":data}

func test_directory()->void:
	var directory:=Directory.new()
	directory._receive({"type":"ready"})
	directory._receive(event(row))
	check(directory.rows.size()==1 and Directory.valid(directory.rows.host),"announcements produce a joinable row")
	var tag:="1".repeat(16)+"/"+"2".repeat(16)
	var advertised:=row.duplicate()
	advertised.build=tag
	directory._receive(event(advertised))
	check(directory.rows.host.build==tag and Build.compare_tags(tag,tag)=="Core matches","the browser preserves both core fingerprints")
	check(Build.compare_tags(tag,tag.replace("1","3"))=="Libraries differ" and Build.compare_tags(tag,tag.replace("2","3"))=="Scripts differ","native and script differences are distinct")
	advertised.build="bad\nvalue"
	directory._receive(event(advertised))
	check(not directory.rows.host.has("build") and Build.compare_tags(tag,"")=="Unknown","legacy or malformed hints never claim a match or block admission")
	check(Build.session_scripts().length()==64,"the source checkout resolves every core script fingerprint")
	for ip:String in ["0.0.0.0","127.0.0.1","::1","10.0.0.1","192.168.10.2","100.64.10.1","172.30.0.1","169.254.0.1","224.1.2.3","255.255.255.255","01.1.1.1","localhost"]:
		var bad:=row.duplicate()
		bad.ip=ip
		directory._receive(event(bad,"other"))
	for pair:Array in [["id",""],["id",false],["capacity",9],["used",4],["used",-1],["port",1040.5],["port",65536],["name","bad\nname"],["name",[]],["v",2]]:
		var bad:=row.duplicate()
		bad[pair[0]]=pair[1]
		directory._receive(event(bad,"other"))
	check(directory.rows.size()==1,"local, malformed, incompatible and over-capacity endpoints are ignored")
	var update:=row.duplicate()
	update.used=2
	update.token="never forwarded"
	directory._receive(event(update))
	check(directory.rows.host.used==2 and not directory.rows.host.has("token"),"one row per sender and only public fields")
	directory._receive({"type":"event","event":Directory.WITHDRAW,"peer_id":"other"})
	check(directory.rows.has("host"),"withdrawal is scoped to the Forge sender")
	directory._expire(Time.get_ticks_msec()+Directory.STALE_MS)
	check(directory.rows.is_empty(),"lost heartbeat expires without a goodbye")
	directory._receive(event(row))
	directory._receive({"type":"presence","peers":[]})
	check(directory.rows.is_empty(),"departed peers disappear on presence change")
	directory.stop()

func test_ui()->void:
	var session:=PanelSession.new()
	var panel:Control=session.create_panel()
	root.add_child(panel)
	panel.public_host.set_pressed_no_signal(true)
	panel.upnp.set_pressed_no_signal(false)
	panel.server_name.text="Birch Island"
	await panel._host()
	check(session.request=={"name":"Birch Island","upnp":false},"public and UPnP preferences are independent")
	panel.public_host.set_pressed_no_signal(false)
	await panel._host()
	check(session.request.is_empty(),"private Host action requests no registration")
	panel.free()
	var original:=Registry.session_id
	for theme:String in ["shipped","survey","expedition"]:
		Registry.session_id=theme
		var worlds=load("res://demo/worlds.gd").new()
		worlds.preview_mode=true
		root.add_child(worlds)
		worlds.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var join_world:Button=worlds.server_browser.join_world
		check(not join_world.is_visible_in_tree(),"My worlds hides invitation joining · "+theme)
		worlds.world_tabs.current_tab=2
		await process_frame
		check(worlds.world_tabs.get_tab_title(2)=="Servers" and worlds.server_browser.visible and worlds.server_browser.directory._net==null,"third tab in offline preview · "+theme)
		check(join_world.is_visible_in_tree() and join_world.disabled,"Servers shows Join a world, disabled in preview · "+theme)
		var username:LineEdit=worlds.server_browser.find_child("Username",true,false)
		check(username!=null and username.is_visible_in_tree() and username.max_length==22,"server browser has an editable bounded username · "+theme)
		check(preload("res://addons/hub/settings.gd").clean_player_name("  Ліс\nLeaf\u202e ")=="ЛісLeaf","username accepts international letters and excludes control characters")
		if theme=="shipped" and "--server-preview" in OS.get_cmdline_user_args():await preview(worlds.server_browser)
		worlds.world_tabs.current_tab=1
		check(not join_world.is_visible_in_tree(),"Create world hides invitation joining · "+theme)
		worlds._set_creation_busy(true)
		check(worlds.world_tabs.is_tab_disabled(2),"generation blocks switching to servers · "+theme)
		worlds.free()
	Registry.session_id=original
	var loader:=TestLoader.new()
	root.add_child(loader)
	var browser:=Browser.new(loader)
	browser.directory=LocalDirectory.new()
	root.add_child(browser)
	browser.directory._receive(event(row))
	browser._render()
	browser.servers.get_root().get_first_child().select(0)
	browser.join.pressed.emit()
	check(loader.selected=={"ip":row.ip,"port":row.port,"id":row.id,"listed":true} and not loader._join_fields.visible,"Join starts the listed connection without asking for an invitation")
	# A failed join can spend many timer ticks draining resource requests.
	var guest:=Session.new()
	guest.mode="world_downloading"
	loader._joining_service=guest
	loader._join_pending=true
	loader._join_assets_busy=true
	loader._set_join_busy(true)
	loader._public_join_failed("Transport disconnected")
	await process_frame
	guest.mode="idle"
	loader._public_join_state_changed()
	loader._refresh_join_progress()
	check(loader._join_timer.is_stopped() and loader._join_dialog.get_ok_button().disabled,"cleanup stops elapsed updates and keeps retry disabled until safe")
	loader._join_assets_busy=false
	await process_frame
	await process_frame
	check(loader._join_dialog.visible and not loader._join_dialog.get_ok_button().disabled and "disconnected" in loader._join_message.text and "download" in loader._join_message.text,"a listed failure stays visible with its original phase after teardown")
	check("same game build" in loader._join_failure_text("native_mismatch"),"library mismatch gives the player a concrete correction")
	loader.selected.clear()
	loader._join_dialog.confirmed.emit()
	check(loader.selected.get("listed",false) and loader.selected.id==row.id and not "disconnected" in loader._join_message.text,"retry uses the selected listing and clears the old failure")
	loader._join_dialog.hide()
	browser.directory.stop()
	browser._render()
	check(browser.join.disabled and not browser.join_world.disabled,"invitations work without a public directory or selection")
	browser.join_world.pressed.emit()
	check(loader._join_dialog.visible and loader._listed_server.is_empty() and loader._join_fields.visible,"Join a world opens the private invitation form after a listed join")
	loader._join_dialog.hide()
	browser.directory.start()
	var full:=row.duplicate()
	full.used=3
	browser.directory._receive(event(full))
	browser._render()
	browser.servers.get_root().get_first_child().select(0)
	check(browser.join.disabled and browser.join.text=="Server full","full servers cannot be joined")
	browser.hide()
	check(browser.directory.rows.is_empty() and not browser.is_processing(),"hidden browser stops discovery and clears stale rows")
	browser.free()
	loader.free()

func preview(browser:Browser)->void:
	var folder:=""
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):folder=argument.trim_prefix("--check-evidence-dir=")
	if folder.is_empty() or DisplayServer.get_name()=="headless":return
	var loader:=TestLoader.new()
	browser._session=loader
	browser.directory._receive({"type":"ready"})
	for title:String in ["Birch Island","Highland Coast","Cedar Valley"]:
		var data:=row.duplicate()
		data.name=title
		data.used=browser.directory.rows.size()+1
		data.port+=data.used
		browser.directory._receive(event(data,title))
	browser._render()
	browser.servers.get_root().get_first_child().select(0)
	if "--join-failure-preview" in OS.get_cmdline_user_args():
		root.add_child(loader)
		loader.join_listed_server(browser.directory.rows["Birch Island"])
		loader._joining_service=Session.new()
		loader._joining_service.mode="world_waiting"
		loader._join_pending=true
		loader._set_join_busy(true)
		loader._public_join_failed("native_mismatch")
		await process_frame
		await process_frame
		check(loader._join_dialog.visible and "same game build" in loader._join_message.text,"the failed listed join explains a native mismatch above the retry controls")
	await process_frame
	await RenderingServer.frame_post_draw
	var jpg:=root.get_texture().get_image().save_jpg_to_buffer(0.9)
	check(jpg.size()>0 and jpg.size()<=384*1024,"server browser preview fits the receipt limit")
	if jpg.size()<=384*1024:
		var file:=FileAccess.open(folder.path_join("servers.jpg"),FileAccess.WRITE)
		file.store_buffer(jpg)
		file.close()
	browser._session=null
	loader.free()

func until(predicate:Callable)->bool:
	var deadline:=Time.get_ticks_msec()+4000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
	return predicate.call()

func test_gateway()->void:
	var host:=Advertiser.new()
	var gateway:=TestGateway.new()
	host.directory=LocalDirectory.new()
	host._mapping=Advertiser.Gateway.new()
	host._mapping.upnp=gateway
	root.add_child(host)
	host.start(29871,3,1,{"name":row.name,"upnp":true})
	check(await until(func():return host.directory.published) and host.directory.listing.ip==row.ip,"gateway result is published asynchronously")
	host._renew_at=0
	await process_frame
	var request:=[29871,29871,"UDP",Advertiser.LEASE_SECONDS]
	check(await until(func():return host._worker==null) and gateway.calls==[request,request],"finite UDP mapping is renewed on the game port")
	var host_ref:WeakRef=weakref(host)
	host.stop()
	check(await until(func():return host_ref.get_ref()==null) and gateway.deleted==1,"stop removes exactly the owned mapping")
	var cancelled:=Advertiser.new()
	cancelled.directory=LocalDirectory.new()
	cancelled._mapping=Advertiser.Gateway.new()
	cancelled._mapping.upnp=gateway
	root.add_child(cancelled)
	cancelled.start(29871,3,1,{"name":row.name,"upnp":true})
	var cancelled_ref:WeakRef=weakref(cancelled)
	cancelled.stop()
	check(await until(func():return cancelled_ref.get_ref()==null) and gateway.deleted==2,"stopping during discovery cleans up late success")
	var refused:=Advertiser.new()
	var refused_ref:WeakRef=weakref(refused)
	gateway.refused=true
	refused.directory=LocalDirectory.new()
	refused._mapping=Advertiser.Gateway.new()
	refused._mapping.upnp=gateway
	root.add_child(refused)
	refused.start(29871,3,1,{"name":row.name,"upnp":true})
	check(await until(func():return refused.directory.published) and refused.status.contains("Manual UDP"),"gateway refusal still allows a manually forwarded listing")
	refused.stop()
	check(await until(func():return refused_ref.get_ref()==null) and gateway.deleted==2,"never delete a refused mapping")

func test_admission()->void:
	var a:="a".repeat(64)
	var b:="b".repeat(64)
	check(Build.signature({"x":a,"y":b})==Build.signature({"y":b,"x":a}) and Build.signature({"x":a})!=Build.signature({"x":a,"y":a}),"library evidence ignores enumeration order and preserves multiplicity")
	check(Build.signature({}).is_empty() and Build.signature({"x":"UNKNOWN"}).is_empty(),"unknown builds defer to normal full verification")
	var session:=TestHost.new()
	var host:=Adapter.new()
	var client:=Context.new("client")
	client.packages.discover_project()
	check(client.packages.activate("example.game_session").ok,"actual browser provider activates without a loaded world")
	var guest:RefCounted
	for provider:Dictionary in client.packages.entries("game.session"):
		if provider.id=="example.game_session":guest=provider.value
	if guest==null:
		check(false,"browser session available")
		client.close()
		return
	var probe:=PacketPeerUDP.new()
	probe.bind(0,"127.0.0.1")
	var port:=probe.get_local_port()
	probe.close()
	host.activate()
	var context:=Context.new("server")
	check(session._open_transport(context,root,host,true,2,"127.0.0.1",true).ok and host.start_server(root,port),"session listens on a real loopback socket")
	session.mode="hosting"
	session._public_host=true
	session._leases[1]={"entity":1,"generation":1,"state":"active","peer":0,"expires":0}
	check(session.grant_listed_player(row.id).is_empty(),"private checkpoint host never grants a public request")
	var advert:=Advertiser.new()
	advert.directory=LocalDirectory.new()
	advert.directory.start(row)
	session._advertiser=advert
	advert.status_changed.connect(session.changed.emit)
	root.add_child(advert)
	advert.set_process(false)
	check(session.grant_listed_player("b".repeat(64)).is_empty(),"stale listing IDs cannot reserve slots")
	check(guest.begin_world_join(root,port,row.id,"127.0.0.1",true).ok,"browser connects without receiving an invitation")
	check(await until(func():return guest.principal==1001) and session._world_joins.size()==1 and client.scene==null,"listed HELLO receives a fresh principal and enters the normal checkpoint bootstrap")
	check(host._grants.is_empty() and session.grant_listed_player(row.id).is_empty(),"one-use grant consumed and occupied slots protected")
	check(guest.stop() and await until(func():return session._leases.size()==1),"cancelling the download releases the public slot")
	check(session.last_phase=="checkpoint" and session.last_close=="transport_closed","an unexplained disconnect retains the last host phase without inventing a client reason")
	var build:Node=root.get_node("BuildIdentity")
	var original:PackedByteArray=build.native_signature
	build.native_signature="other build".sha256_buffer()
	check(guest.begin_world_join(root,port,row.id,"127.0.0.1",true).ok and await until(func():return guest.principal==1002),"retry receives a distinct principal")
	if session._peers.size()==1:
		var peer:int=session._peers.keys()[0]
		var nonce:String=session._peers[peer].nonce
		var world:="world".sha256_text()
		check(session._control(peer,["world_context",nonce,{"world":world},Vector3i.ZERO,Vector3i.ONE,Vector3.ZERO]),"host queues context for the real browser client")
		var offer:={"world":world.sha256_buffer()}
		session._offer_world(peer,["world_offer",1,nonce.hex_decode(),offer])
		check(not offer.has("join_v1"),"diagnostics leave the actual native offer untouched")
		check(await until(func():return guest.last_error=="native_mismatch" and session._leases.size()==1) and guest._world_joins.is_empty(),"different native libraries fail before a download and release the slot")
		check(session.last_phase=="offered" and session.last_close=="client_reported_native_mismatch","the host receives the client's bounded failure code over ENet before shutdown")
	check(await until(func():return guest.mode=="idle"),"the failed attempt drains before another retry")
	build.native_signature=session._native_signature()
	check(guest.begin_world_join(root,port,row.id,"127.0.0.1",true).ok and await until(func():return guest.principal==1003),"a matching guest can retry on the same host")
	if session._peers.size()==1:
		var peer:int=session._peers.keys()[0]
		var nonce:String=session._peers[peer].nonce
		var world:="world".sha256_text()
		var gate:=ReceiverGate.new()
		gate.nonce=nonce.hex_decode()
		root.add_child(gate)
		session._world_joins[peer].flow=gate
		var codec:RefCounted=ClassDB.instantiate("NativeSessionWorld")
		var manifest:PackedByteArray=codec.encode_manifest(world.sha256_buffer(),1,0,[
			{"key":"root","codec":"test.native","version":1,"flags":3,"bytes":4,"digest":"test".sha256_buffer()}])
		var offer:Dictionary=codec.inspect_manifest(manifest)
		offer.manifest_bytes=manifest.size()
		check(offer.ok and session._control(peer,["world_context",nonce,{"world":world},Vector3i.ZERO,Vector3i.ONE,Vector3.ZERO]),"matching guest receives context with a native offer")
		session._offer_world(peer,["world_offer",1,gate.nonce,offer])
		check(await until(func():return is_instance_valid(gate) and gate.acknowledged) and guest.mode=="world_downloading","matching libraries reach the real native download worker")
		guest.report_join_end("Join cancelled")
		check(await until(func():return session._leases.size()==1 and guest.mode=="idle") and session.last_close=="client_reported_cancelled" and session.last_phase=="downloading","guest cancellation is distinguished from a lost connection and releases the download")
		check(guest.last_error.is_empty(),"the expected close after cancellation does not trigger a second failure")
	build.native_signature=original
	client.close()
	check(session.stop() and not advert.directory.published,"Leave withdraws the listing and stops public admission")
	context.close()
	await process_frame

func test_live()->void:
	var room:="tf/check-"+Crypto.new().generate_random_bytes(12).hex_encode()
	var host:=Directory.new()
	var browser:=Directory.new()
	host.start(row,room)
	browser.start({},room)
	var deadline:=Time.get_ticks_msec()+15000
	while browser.rows.is_empty() and Time.get_ticks_msec()<deadline:
		host.tick(0)
		browser.tick(0)
		await process_frame
	check(host.published and browser.rows.values()==[row],"isolated Forge room delivers real registration")
	host.set_used(2)
	browser.refresh()
	deadline=Time.get_ticks_msec()+5000
	while not browser.rows.is_empty() and browser.rows.values()[0].used!=2 and Time.get_ticks_msec()<deadline:
		host.tick(0)
		browser.tick(0)
		await process_frame
	check(not browser.rows.is_empty() and browser.rows.values()[0].used==2,"Forge refresh updates slot usage")
	host.stop()
	deadline=Time.get_ticks_msec()+5000
	while not browser.rows.is_empty() and Time.get_ticks_msec()<deadline:
		browser.tick(0)
		await process_frame
	check(browser.rows.is_empty(),"Forge host removal reaches browser")
	browser.stop()
