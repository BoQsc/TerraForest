# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_scene_process.gd"
var _original_scene_id:=0
var _reported_error:=""
func player_count()->int:return 2
func game_server()->void:
	check(await wait_until(func()->bool:return not read("observer_prepared").is_empty() and not read("writer_prepared").is_empty(),120000),"owned-world clients prepare the protected existing checkpoint")
	check(session.host(root,port,2).ok,"ownership proof starts the production dedicated authority")
	write("invitations",{"writer":session.grant_player(),"observer":session.grant_player()})
	check(await wait_until(func()->bool:return read("writer_joined").get("ok",false) and read("observer_joined").get("ok",false),120000),"normal Join opens a fresh verified view and joins beside another real client")
	check(active_count()==2 and source.native_owner.physical_positions().size()==2,"owned-world handoff creates one authoritative body per remote principal")
	write("ownership_leave",{"ok":true})
	check(await wait_until(func()->bool:return read("writer_returned").get("ok",false),120000),"normal Leave finishes reloading the owned world without publishing received state")
	write("server_done",{"ok":true})
func bind_scene(value:Node)->void:
	world=value;session=null;source=null
	for provider:Dictionary in world.package_context.packages.entries("game.session"):session=provider.value
	for provider:Dictionary in world.package_context.packages.entries("replication.source"):
		if provider.value.required:source=provider.value
func joined_view()->bool:
	var current:Node=current_scene
	if current!=null and current.scene_file_path=="res://demo/world.tscn":current.terrain.backend.disk_cache.byte_limit=8*1024*1024
	if current==null or current.get_instance_id()==_original_scene_id or not current.get_meta("session_view",false):return false
	# Bound the cache before this new scene reaches terrain preparation. This
	# affects only the test-owned derived cache, never a save or game default.
	current.terrain.backend.disk_cache.byte_limit=8*1024*1024
	if current.loading_active:return false
	for provider:Dictionary in current.package_context.packages.entries("game.session"):
		if not provider.value.last_error.is_empty() and provider.value.last_error!=_reported_error:
			_reported_error=provider.value.last_error;print("OWNERSHIP_ADMISSION ",_reported_error)
		if provider.value.mode=="joined":return true
	return false
func returned_view(received:int)->bool:
	var current:Node=current_scene
	if current==null or current.get_instance_id()==received or current.get_meta("session_view",false):return false
	if current.scene_file_path!="res://demo/world.tscn":return false
	current.terrain.backend.disk_cache.byte_limit=8*1024*1024
	return not current.loading_active
func game_client()->void:
	check(await wait_until(func()->bool:return not read("invitations").is_empty(),120000),"owned-world invitation arrives through the bounded harness")
	var token:String=read("invitations")[role].token
	if role=="observer":
		check(session.join(root,port,token).ok and await wait_until(func()->bool:return session.mode=="joined",15000),"independent data client joins while another changes scene ownership")
		write("observer_joined",{"ok":session.mode=="joined"})
		await wait_until(func()->bool:return not read("ownership_leave").is_empty(),120000)
		session.stop();return
	_original_scene_id=world.get_instance_id();current_scene=world
	var checkpoint:PackedByteArray=world.terrain.backend.snapshot_codec.checkpoint_identity()
	var personal:PackedByteArray=world.package_context.state_owner("player_loadout").capture_storage_snapshot()
	world.session_menu.set_open(true);world.session_menu.show_page("Multiplayer");await process_frame;await process_frame
	var browser:Control=world.session_menu.pages.Multiplayer.get_child(0)
	var panel:Control=browser.tools["example.game_session"].control
	panel.port.value=port;panel.token.text=token;panel._join()
	var joined:bool=await wait_until(joined_view,120000)
	check(joined,"normal Multiplayer Join replaces the owned scene with a verified read-only session view")
	if not joined:return
	bind_scene(current_scene)
	check(world.terrain.backend.generation_view and world.terrain.backend.readonly_snapshot and world.motion_driver!=null,"received game state belongs to a separately pinned view with its own movement binding")
	check(world.terrain.backend.snapshot_codec.checkpoint_identity()==checkpoint and world.package_context.state_owner("player_loadout").capture_storage_snapshot()==personal,"fresh admission preserves the exact owned checkpoint and personal inventory")
	check(await wait_until(func()->bool:return source.native_owner.actor_state(session.entity).get("baseline",false),10000),"normal scene handoff obtains the actual authoritative player baseline")
	write("writer_joined",{"ok":true})
	await wait_until(func()->bool:return not read("ownership_leave").is_empty(),120000)
	var received:=world.get_instance_id()
	check(session.stop(),"normal Leave releases the projected sources and requests owned-world return")
	var returned:bool=await wait_until(func()->bool:return returned_view(received),120000)
	check(returned,"normal Leave replaces the received view with a fresh owned scene")
	if not returned:return
	bind_scene(current_scene)
	check(world.motion_driver==null and not world.player.has_meta("_tf_player_integrator") and session.mode=="idle","owned scene returns to its original offline integration owner")
	check(world.terrain.backend.snapshot_codec.checkpoint_identity()==checkpoint and world.package_context.state_owner("player_loadout").capture_storage_snapshot()==personal,"owned-world return restores personal state while its disk checkpoint remains exact")
	write("writer_returned",{"ok":true})
	await wait_until(func()->bool:return not read("server_done").is_empty(),15000)
