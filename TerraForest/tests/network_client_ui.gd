# SPDX-License-Identifier: 0BSD
extends "res://tests/network_document.gd"
## The authority is headless; two independent rendered clients use the actual
## addon factory and real buttons. No full game/world or personal save is opened.
const Replica=preload("res://addons/addon_network_peer/document_replica.gd")
var link:RefCounted
var document:RefCounted
var panel:Control
func stamp()->Dictionary:return {"hash":Replica.digest(document.capture_state()),"revision":document.revision()}
func both(suffix:String)->bool:return not read("writer_"+suffix).is_empty() and not read("observer_"+suffix).is_empty()
func matches(value:Dictionary)->bool:return not value.is_empty() and link.ready and link.revision==int(value.revision) and Replica.digest(document.capture_state())==value.hash
func run_server()->void:
	var context:=create_context("server")
	check(context!=null,"rendered clients use the ordinary native authority provider")
	if context==null:return
	document=context.packages.entries("editor.tool")[0].value
	check(document.open_asset(1,load("res://addons/structures/prefabs/brick_cottage.tres"),{"id":"brick_cottage"}).ok,"existing cottage supplies the unchanged native preview")
	check(context.commands.register(document.edit,document.revision,&"building"),"rendered edits use the same reflected callable")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",true) and adapter.attach(context.commands) and adapter.start_server(root,port),"headless authority starts the production document stream")
	adapter.command_applied.connect(func(_peer:int,_request:Command,_result:Dictionary):write("committed",stamp()))
	var bounds:AABB=document.document_stats().bounds
	var target:=Vector3i(int(ceil(bounds.end.x)),int(floor(bounds.position.y)),int(floor(bounds.get_center().z)))
	var initial:=stamp();initial.writer=adapter.grant(1);initial.observer=adapter.grant(2);initial.target=[target.x,target.y,target.z];write("ready",initial)
	check(await wait_until(func()->bool:return both("done"),30000),"both real rendered clients finish edit/refusal/refresh validation")
	check(document.document.get_cell(target)==33,"visible writer button changes the actual authoritative native cell")
	check(link.stats().changes_sent==2 and link.stats().snapshots_sent==4,"one normal edit uses two changes; explicit refresh alone adds two snapshots")
	link.close();link=null;document=null;context.close()
func capture()->void:
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	var bytes:=image.save_jpg_to_buffer(.75)
	check(bytes.size()<=128*1024,"rendered proof remains inside its declared 128 KiB image bound")
	if bytes.size()<=128*1024:
		var file:=FileAccess.open(output.path_join(role+".jpg"),FileAccess.WRITE);file.store_buffer(bytes);file.close()
func run_client()->void:
	check(await wait_until(func()->bool:return not read("ready").is_empty()),"rendered client observes authority readiness")
	var initial:=read("ready");var context:=create_context("server")
	if initial.is_empty() or context==null:check(false,"rendered native context is available");return
	document=context.packages.entries("editor.tool")[0].value;check(document.new_scene(1).ok,"rendered client starts with an independent native document")
	link=Replica.new();check(link.configure(adapter,document,document.edit,&"building",false),"rendered view uses the production replica")
	panel=adapter.create_document_panel(link,document);root.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);panel.offset_left=24;panel.offset_top=20;panel.offset_right=-24;panel.offset_bottom=-20
	check(panel.add_button.disabled and panel.view!=null and not panel.is_processing(),"factory view blocks edits until synchronized and has no recurring callback")
	check(adapter.start_client(root,port,initial[role]) and await wait_until(func()->bool:return matches(initial)),"complete authority state arrives through the normal live transport")
	check(panel.preview.capture_snapshot()==document.capture_preview() and not panel.add_button.disabled,"visible preview is the exact authoritative native document")
	for axis in 3:panel.coordinates[axis].value=initial.target[axis]
	panel.material_picker.select(1)
	if role=="observer":
		var before:PackedByteArray=document.capture_state();panel.add_button.pressed.emit()
		check(await wait_until(func()->bool:return panel.feedback.text=="This document is owned by another author."),"actual observer button shows authoritative ownership refusal")
		check(document.capture_state()==before and panel.preview.capture_snapshot()==document.capture_preview(),"refused visible edit cannot alter local native state or preview")
		write("observer_refused",{"ok":true})
	else:
		check(await wait_until(func()->bool:return not read("observer_refused").is_empty()),"writer waits for the separate observer's refusal")
		panel.add_button.pressed.emit()
		check(await wait_until(func()->bool:return panel.feedback.text=="Edit committed."),"actual writer button receives its native authoritative receipt")
	check(await wait_until(func()->bool:return matches(read("committed"))),"both visible clients converge after the committed edit")
	check(panel.preview.capture_snapshot()==document.capture_preview(),"each rendered preview contains that same committed native geometry")
	var before_refresh:PackedByteArray=document.capture_state();panel.refresh_button.pressed.emit()
	check(not link.ready and panel.add_button.disabled and document.capture_state()==before_refresh,"Refresh disables editing while preserving the valid visible document")
	check(await wait_until(func()->bool:return link.ready and link.stats().snapshots_applied==2),"explicit visible refresh completes an independent validated snapshot")
	check(matches(read("committed")) and panel.preview.capture_snapshot()==document.capture_preview(),"refreshed visible state stays byte-identical to the authority")
	for index in 4:await process_frame
	await capture()
	panel.hide();check(panel.view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"hidden client view stops viewport rendering")
	panel.free();panel=null;await process_frame
	check(link.updated.get_connections().is_empty() and link.unavailable.get_connections().is_empty(),"closing a client view releases its replica subscriptions")
	write(role+"_done",{"checks":checks,"failures":failures,"transport":adapter.stats(),"replica":link.stats()})
	link.close();link=null;document=null;context.close()
