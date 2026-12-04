# SPDX-License-Identifier: 0BSD
extends "res://tests/game_session_domain.gd"
const Options=preload("res://addons/world_runtime/session_options.gd")
var _data_host:=false
var _aim_position:=Vector3.ZERO
func player_count()->int:return 2 if "--game-headless-host" in OS.get_cmdline_user_args() else 3
func scene_focus()->Vector3:return world.focus if _data_host else world.player.global_position
func scene_diagnostics()->Dictionary:return {"loading":world.loading_active,"ready":world.terrain.world_ready}
func site_target(point:Vector3)->Vector3i:
	if not "--game-headless-host" in OS.get_cmdline_user_args():return super.site_target(point)
	var hit:Dictionary=world.structures.blocks.raycast_scene(point+Vector3(2,5,-.5),point+Vector3(2,-5,-.5),3)
	check(not hit.is_empty(),"ordinary placement fixture derives its target from the actual prepared collision")
	if hit.is_empty():return Vector3i(point.floor())+Vector3i(2,0,-1)
	_aim_position=hit.position
	return Vector3i((hit.position+hit.normal*.001).floor())
func site_details()->Dictionary:return {"aim":[_aim_position.x,_aim_position.y,_aim_position.z]}
func placement_input(asset:Resource)->Dictionary:
	if _data_host:return await super.placement_input(asset)
	world.app_focused=true
	check(world.place_authoring_variant(asset).ok and world.motion_driver.shared_asset()==asset,"normal workshop Place action selects the session-owned variant through its existing scene route")
	world.session_menu.set_open(false);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	key(KEY_R,true);key(KEY_R,false);key(KEY_R,true);key(KEY_R,false)
	check(world.structure_rotation==2,"ordinary R input rotates the shared preview")
	key(KEY_R,true);key(KEY_R,false);key(KEY_R,true);key(KEY_R,false)
	var aim:Array=read("domain_site").aim
	world.camera.look_at(Vector3(aim[0],aim[1],aim[2]))
	var hit:Dictionary=world._structure_target(false)
	check(not hit.is_empty() and hit.target==_placed_at,"ordinary camera ray chooses the host-granted site without moving the player")
	world._update_prefab_preview(.1)
	check(world.prefab_preview.visible,"session-owned building uses the original Construction preview")
	var responses:Array=[]
	var completed:=func(_operation:StringName,result:Dictionary)->void:
		if result.has("ticket"):responses.append(result)
	domain.completed.connect(completed)
	var click:=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_RIGHT;click.pressed=true
	Input.parse_input_event(click);Input.flush_buffered_events()
	click=InputEventMouseButton.new();click.button_index=MOUSE_BUTTON_RIGHT;click.pressed=false
	Input.parse_input_event(click);Input.flush_buffered_events()
	var received:bool=await wait_until(func()->bool:return not responses.is_empty(),15000)
	domain.completed.disconnect(completed)
	return responses[0] if received else {"ok":false,"reason":"Normal placement control produced no receipt"}
func open_world(slot:String)->bool:
	_data_host=DisplayServer.get_name()=="headless"
	if _data_host:
		world=load("res://addons/world_runtime/game_authority.gd").new();world.ground_enabled=false;root.add_child(world)
		world.prefab_library.directory=output.path_join(role+"_variants")
		return await world.open(slot,PackedByteArray(),true,output.path_join(role+"_cache"))
	Options.set_arguments(PackedStringArray(["--world-slot="+slot,"--snapshot-readonly","--temporary","--derived-cache="+output.path_join(role+"_cache")]),true)
	world=load("res://demo/world.tscn").instantiate()
	world.temporary_world=true;world.terrain.backend.generation_view=true
	world.terrain.backend.disk_cache.byte_limit=8*1024*1024
	world.prefab_library.directory=output.path_join(role+"_variants")
	root.add_child(world)
	return await wait_until(func()->bool:return not world.loading_active,100000) and world.terrain.backend.readonly_snapshot
func close_world()->void:
	if _data_host:world.close()
	else:world.shutdown_requested=true;await world.terrain.shutdown_after_edits()
	world.free();Options.reset()
func key(code:int,pressed:bool)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=pressed
	Input.parse_input_event(event);Input.flush_buffered_events()
func client_input(tick:int)->bool:
	if _data_host:return super.client_input(tick)
	world.app_focused=true;world.session_menu.set_open(false);Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	if tick==1:key(KEY_D,true)
	if tick==30:key(KEY_SPACE,true)
	if tick==34:key(KEY_SPACE,false)
	if tick==75:key(KEY_CTRL,true)
	if tick==90:key(KEY_CTRL,false)
	if tick==120:key(KEY_D,false)
	return world.motion_driver!=null
func admitted_server(writer:Dictionary,observer:Dictionary)->void:
	if not _data_host:check(world.motion_driver!=null and session.entity==1,"rendered listen-host retains its existing player and one native integrator")
	else:check(session.entity==0,"dedicated authority has no phantom local player")
	await super.admitted_server(writer,observer)
	await wait_until(func()->bool:return not read("writer_moved").is_empty() and not read("observer_moved").is_empty(),10000)
	await capture_players("server")
func after_motion_client()->void:
	await super.after_motion_client()
	if not _data_host:check(world.motion_driver!=null and not world.player_hud.enabled,"rendered remote client uses normal controls and the centrally restricted gameplay profile")
	if role=="writer":await capture_players("writer")
func capture_players(label:String)->void:
	if DisplayServer.get_name()=="headless":return
	var center:Vector3=source.interest_position(session.principal)
	if not center.is_finite():center=world.player.global_position
	var points:PackedVector3Array=source.native_owner.physical_positions()
	for avatar:Node3D in source._avatars.values():points.append(avatar.global_position)
	if not points.is_empty():
		center=Vector3.ZERO
		for point:Vector3 in points:center+=point
		center/=points.size()
	world.camera.global_position=center+Vector3(10,9,16);world.camera.look_at(center+Vector3(0,1,0))
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();image.resize(640,360)
	check(image.save_jpg(output.path_join(label+"_players.jpg"),.65)==OK,"bounded rendered player evidence captured from the actual shared island")
