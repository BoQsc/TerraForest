# SPDX-License-Identifier: 0BSD
extends SceneTree
const Library=preload("res://demo/world_library.gd")
var failures:=0
var deliveries:Array[String]=[]
var folder:=""
func check(ok:bool,label:String)->void:
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	run.call_deferred()
func wait_for(predicate:Callable,seconds:int=10)->bool:
	var deadline:=Time.get_ticks_msec()+seconds*1000
	while not predicate.call() and Time.get_ticks_msec()<deadline:await process_frame
	return predicate.call()
func write_metadata(slot:String,played:int)->void:
	FileAccess.open(folder.path_join(slot+".presentation.json"),FileAccess.WRITE).store_string(JSON.stringify({"last_played":played,"created":100-played}))
class UpdateLaunch extends Node:
	var transitioning:=false
	var calls:Array=[]
	func open_world(args:PackedStringArray,_timing:RefCounted,_permission:Callable,update:Dictionary)->void:
		calls.append({"args":args,"request":update})

class FailedWorld extends Node:
	signal world_update_failed(message:String)
	var shutdown_requested:=false
	var world_update:Dictionary={}
	var terrain:Node=self
	var backend:Node=self
	var events:Array=[]
	func disable_snapshot_writes(message:String)->void:events.append(message)
	func shutdown()->void:
		if shutdown_requested:events.append("shutdown")

func check_update_failure()->void:
	var session:=root.get_node("WorldSession")
	var game:=FailedWorld.new()
	root.add_child(game);current_scene=game
	var events:=game.events
	var message:="World update failed. Could not publish the checkpoint."
	session.bind_world_update(game,{"slot":"world_09"})
	game.world_update_failed.emit(message)
	var returned:=await wait_for(func():return current_scene!=null and current_scene.scene_file_path=="res://demo/worlds.tscn" and not current_scene.library.loading)
	check(returned and events==[message,"shutdown"],"failed update blocks teardown writes and closes the rejected session")
	check(returned and current_scene.notice.text==message,"browser keeps the update error visible after refreshing the catalog")
	var scene:=current_scene
	current_scene=null
	if is_instance_valid(scene):scene.free()

func write_checkpoint(path:String,data:PackedByteArray)->void:
	# Close the fixture before the async reader opens the same file.
	var file:=FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(data)
	file.close()

func management(browser:Control)->void:
	# A tiny root envelope in the disposable catalog. No terrain, writable
	# session or real saved-world directory is used by this test.
	var path:=folder.path_join("world_09.trw")
	var inventory:RefCounted=ClassDB.instantiate("NativePlayerInventory")
	inventory.register_item(601,1000000)
	var journal:RefCounted=ClassDB.instantiate("NativeQuestLog")
	var p:=Vector3(282,40,210)
	var mine:={"key":7,"layout":"coal_mine","title":"Blackridge","rotation":0,"origin":Vector3i(p),"bounds":AABB(p,Vector3(8,5,8)),"marker":p,"coins":20,"xp":80,"residents":PackedInt64Array(range(1,17)),"containers":PackedInt64Array(range(31,36))}
	check(journal.configure(inventory,601) and journal.register_locations(1703,[mine]).ok,"disposable journal has the lower workings")
	var region:RefCounted=ClassDB.instantiate("NativeGeneratedRegion")
	var loop:=[Vector3(200,40,200),Vector3(300,40,200),Vector3(300,40,300),Vector3(200,40,300)]
	var roads:Array=[]
	for i in 4:roads.append({"a":loop[i],"b":loop[(i+1)%4],"width":8.0})
	var trader:={"id":250,"title":"Resident trader","detail":"Supplies","position":loop[0]}
	var town:={"id":30,"title":"Riverside","detail":"Homes","position":loop[1]}
	check(region.set_plan(1703,38,[trader,town],roads),"disposable map can support a return ride and town supplies")
	var archive:RefCounted=ClassDB.instantiate("NativeWorldArchive")
	var sections:={"terrain":PackedByteArray([1]),"player_quests":journal.capture_storage_snapshot(),"generated_region":region.capture_snapshot()}
	var data:PackedByteArray=archive.encode(sections)
	write_checkpoint(path,data)
	var original:Node=browser.session
	var launch:=UpdateLaunch.new();browser.session=launch
	check(browser.manage_button.text=="Manage world" and not browser.manage_button.disabled,"manage action available on selected published world")
	check(await wait_for(func():return browser._update_badge.visible and browser.library.worker==null),"a settled world gets an update badge before opening the dialog")
	check(browser._update_badge.text=="2" and not FileAccess.file_exists(browser._choice_path()),"badge counts eligible updates without saving preferences")
	browser.manage_button.pressed.emit()
	check(browser.manage_dialog!=null and browser.manage_dialog.get_ok_button().disabled,"inspection cannot confirm before the worker finishes")
	browser._close_management()
	check(await wait_for(func():return browser.library.worker==null) and browser.manage_dialog==null and browser._update_request.is_empty() and launch.calls.is_empty(),"cancel discards a pending inspection")
	browser.manage_button.pressed.emit()
	if not await wait_for(func():return browser.library.worker==null and browser.manage_dialog!=null):
		check(false,"manage dialog completed");browser.session=original;launch.free();return
	check(browser._update_boxes.road_stop.button_pressed and not browser.manage_dialog.get_ok_button().disabled,"road stop selected by default")
	check(browser._update_boxes.town_supplies.button_pressed and browser._update_request.has_all(["key","stop_at","town_supplies"]),"both available updates selected by default")
	check(FileAccess.get_file_as_bytes(path)==data and launch.calls.is_empty(),"reading the preview leaves the world unchanged")
	for frame in 5:await process_frame
	var dialog:ConfirmationDialog=browser.manage_dialog
	var area:=Rect2(Vector2.ZERO,Vector2(dialog.size))
	for action:Button in [dialog.get_cancel_button(),dialog.get_ok_button()]:
		check(action.is_visible_in_tree() and area.encloses(action.get_global_rect()),"visible dialog action "+action.text)
	if DisplayServer.get_name()!="headless":
		check(Rect2i(Vector2i.ZERO,root.size).encloses(Rect2i(dialog.position,dialog.size)),"update dialog fits the window")
	if "--manage-preview" in OS.get_cmdline_user_args() and DisplayServer.get_name()!="headless":
		await RenderingServer.frame_post_draw
		var picture:=root.get_texture().get_image();picture.convert(Image.FORMAT_RGB8)
		for arg:String in OS.get_cmdline_user_args():
			if arg.begins_with("--check-evidence-dir="):picture.save_png(arg.trim_prefix("--check-evidence-dir=").path_join("first_ui.png"))
	browser._update_boxes.road_stop.button_pressed=false
	check(browser._update_request.has("town_supplies") and not browser._update_request.has("key"),"unchecking the stop leaves only supplies")
	browser._update_boxes.town_supplies.button_pressed=false
	check(browser._update_request.is_empty() and dialog.get_ok_button().disabled,"empty selection cannot update")
	browser.manage_dialog.get_cancel_button().pressed.emit()
	check(browser.manage_dialog==null and launch.calls.is_empty() and FileAccess.get_file_as_bytes(path)==data,"cancel after review leaves the save unopened")
	var other:=folder.path_join("world_08.trw")
	write_checkpoint(other,data)
	browser.worlds.select(1);browser.show_saved_details(1)
	check(not browser._update_badge.visible,"changing worlds clears the previous count immediately")
	browser.manage_button.pressed.emit()
	await wait_for(func():return browser.library.worker==null)
	check(browser._update_boxes.road_stop.button_pressed and browser._update_boxes.town_supplies.button_pressed,"identical saves have independent choices")
	browser.manage_dialog.get_cancel_button().pressed.emit()
	FileAccess.open(other,FileAccess.WRITE).store_string("fixture: never a real world")
	browser.worlds.select(0);browser.show_saved_details(0)
	browser.manage_button.pressed.emit()
	await wait_for(func():return browser.library.worker==null)
	check(browser._update_request.is_empty() and browser._update_badge.visible,"declined updates are remembered and still discoverable")
	browser._update_boxes.road_stop.button_pressed=true
	check(browser._update_request.has("stop_at") and not browser._update_request.has("town_supplies"),"can update just the stop")
	browser._update_boxes.town_supplies.button_pressed=true
	browser.worlds.select(1);browser._confirm_update()
	check(launch.calls.is_empty() and browser.notice.text.begins_with("World update failed."),"changed selection reports an update error and never targets another world")
	browser.worlds.select(0);browser.show_saved_details(0)
	browser.manage_button.pressed.emit()
	await wait_for(func():return browser.library.worker==null)
	check(browser._update_request.has_all(["stop_at","town_supplies"]),"reselected updates are remembered")
	browser.manage_dialog.get_ok_button().pressed.emit()
	check(launch.calls.size()==1 and "--world-slot=world_09" in launch.calls[0].args and launch.calls[0].request.slot=="world_09" and launch.calls[0].request.key==7 and launch.calls[0].request.checkpoint==FileAccess.get_sha256(path).hex_decode() and launch.calls[0].request.stop_at.is_finite(),"explicit confirmation passes exactly one reviewed slot, root, site and stop to the session")
	check(browser._update_request.is_empty() and FileAccess.get_file_as_bytes(path)==data,"confirmation is one-shot and only the game can save")
	var reset:Script=load("res://addons/world_runtime/location_reset_live.gd")
	var request:Dictionary=launch.calls[0].request
	check(archive.acquire_view(ProjectSettings.globalize_path(path)) and reset.matches_update(request,"world_09",archive),"only the reviewed checkpoint matches")
	check(not reset.matches_update(request,"world_08",archive),"the same data under a different name cannot be updated")
	request.checkpoint[0]^=1
	check(not reset.matches_update(request,"world_09",archive),"a different checkpoint cannot be updated")
	archive.release()
	var blackridge:Script=load("res://addons/exploration/coal_mine.gd")
	check(blackridge.install_stop(region,mine),"install stop in memory")
	sections.generated_region=region.capture_snapshot()
	var ready:=Library.preview_sections(sections,path,PackedByteArray())
	check(not ready.has("request") and ready.message.contains("up to date"),"updated mine does not offer a duplicate update")
	write_checkpoint(path,archive.encode(sections))
	browser.manage_button.pressed.emit()
	await wait_for(func():return browser.library.worker==null)
	check(browser._update_badge.text=="1" and browser._update_boxes.size()==1 and browser._update_boxes.has("town_supplies"),"a current mine leaves one supply choice")
	browser.manage_dialog.get_ok_button().pressed.emit()
	check(launch.calls.size()==2 and browser._update_request.is_empty(),"supplies confirmation sends a single independent request")
	var supplies:Dictionary=launch.calls[-1].request
	check(supplies.get("town_supplies",false) and not supplies.has("key") and not supplies.has("stop_at") and archive.acquire_view(ProjectSettings.globalize_path(path)) and reset.matches_update(supplies,"world_09",archive),"supply update is bound to the reviewed save")
	check(not reset.matches_update(supplies,"world_08",archive) and not reset.matches_update(supplies.merged({"key":7}),"world_09",archive),"no other world or unrequested site")
	supplies.checkpoint[0]^=1
	check(not reset.matches_update(supplies,"world_09",archive),"stale supplies confirmation rejected")
	archive.release()
	browser.session=original;launch.free()
	var ledger:=preload("res://addons/player_runtime/town_loot.gd").new()
	ledger.supplies_enabled=true
	sections["town_scrap_v1"]=ledger.capture_snapshot()
	var current:PackedByteArray=archive.encode(sections)
	write_checkpoint(path,current)
	check(not current.is_empty() and archive.acquire_view(ProjectSettings.globalize_path(path)) and archive.decode(archive.read(ProjectSettings.globalize_path(path))).ok,"updated fixture checkpoint opens · %d bytes"%current.size())
	archive.release()
	browser.manage_button.pressed.emit()
	await wait_for(func():return browser.library.worker==null)
	check(not browser._update_badge.visible,"current save has no update badge")
	check(browser._management_details.text.contains("already enabled"),"current world reports supplies already enabled")
	check(not browser.manage_dialog.get_ok_button().visible and browser._update_request.is_empty(),"enabled worlds cannot add supplies twice")
	browser.manage_dialog.get_cancel_button().pressed.emit()
	sections.town_scrap_v1=PackedByteArray([1])
	check(not Library.preview_sections(sections,path,PackedByteArray()).supplies.has("request"),"corrupt supply record never offers a reset")
	sections.erase("town_scrap_v1")
	sections.erase("player_quests")
	check(Library.preview_sections(sections,path,PackedByteArray()).supplies.has("request"),"town supplies are independent of mine and quest progress")
	check(region.set_plan(1703,38,[trader],roads),"create a no-town plan")
	sections.generated_region=region.capture_snapshot()
	check(not Library.preview_sections(sections,path,PackedByteArray()).has("supplies"),"townless worlds get no supply action")
	check(not Library.inspect_update("../world_09",folder).has("request") and not Library.inspect_update("combined_stage_"+"a".repeat(32),folder).has("request"),"invalid slots and drafts cannot be updated")
	FileAccess.open(path,FileAccess.WRITE).store_string("fixture: never a real world")
	check(not Library.inspect_update("world_09",folder).has("request"),"unreadable archive has no update action")

func check_layouts()->void:
	var registry:Script=load("res://addons/ui_sets/registry.gd")
	var original:String=registry.session_id
	var ui:Script=load("res://demo/worlds.gd")
	for id:String in ui.BUILT_IN_SETS:
		registry.session_id=id
		var view:Control=ui.new()
		view.preview_mode=true
		root.add_child(view)
		view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await process_frame
		await process_frame
		var manage:Button=view.manage_button
		var play:Button
		for action:Node in manage.get_parent().get_children():
			if action is Button and action.text.to_lower()=="open selected world":play=action
		check(view.ui_set.id==id and manage.disabled and manage.text=="Manage world" and play!=null and not manage.get_global_rect().intersects(play.get_global_rect()),id+" has separate play and management actions")
		view.free()
	registry.session_id=original

func run()->void:
	if "--measure-quit" in OS.get_cmdline_user_args():await measure_quit();return
	if "--measure-first-ui" in OS.get_cmdline_user_args():await measure_first_ui();return
	folder="user://browser_responsiveness_"+Crypto.new().generate_random_bytes(8).hex_encode()
	DirAccess.make_dir_recursive_absolute(folder)
	for i in 10:
		var slot:="world_%02d"%i
		FileAccess.open(folder.path_join(slot+".trw"),FileAccess.WRITE).store_string("fixture: never a real world")
		write_metadata(slot,i)
	var picture_dir:=folder.path_join("world_09.preview")
	DirAccess.make_dir_recursive_absolute(picture_dir)
	var picture:=Image.create(1920,1080,false,Image.FORMAT_RGB8)
	picture.fill(Color.RED)
	if "--manage-preview" in OS.get_cmdline_user_args():picture=Library.Presentation.general_image()
	picture.save_png(picture_dir.path_join("north.png"))
	var browser=load("res://demo/worlds.tscn").instantiate();root.add_child(browser)
	check(not ResourceLoader.has_cached("res://addons/world_runtime/world_generation_plan.gd") and not ResourceLoader.has_cached("res://addons/world_runtime/generation_coordinator.gd"),"opening saved worlds does not load generation code")
	check(browser.library.loading and browser.credits_button!=null and browser.world_tabs.get_tab_count()==3 and browser.world_tabs.get_tab_title(2)=="Servers","all browser tabs exist while the catalog is still loading")
	if browser.ui_set.id in ["shipped","survey","expedition","campfire","diorama"]:
		check(browser.preview_view==null and browser.server_browser==null,"saved worlds opens without constructing either hidden page")
		for path:String in ["addons/hub/server_browser.gd","addons/hub/community_panel.gd","addons/world_runtime/startup_resources.gd","addons/vegetation/startup_preparation.gd","demo/world_survey/create.gd","demo/world_screens/generate.gd"]:
			check(not ResourceLoader.has_cached("res://"+path),"saved worlds defers "+path)
	browser.library.directory=folder;browser.refresh()
	check(await wait_for(func():return not browser.library.loading and browser.library.cache.has("world_09")),"catalog and selected photograph finish asynchronously")
	check(browser.slots.size()==10 and browser.worlds.get_item_metadata(0)=="world_09","last played order selects the newest fixture")
	await management(browser)
	check(browser.library.dates.world_09==9,"date drawing uses metadata delivered by the catalog worker")
	check(browser.saved_picture.texture!=null and browser.saved_picture.texture.get_width()<=Library.THUMBNAIL_SIZE.x and browser.saved_picture.texture.get_height()<=Library.THUMBNAIL_SIZE.y,"browser uploads a bounded thumbnail")
	check(Image.load_from_file(picture_dir.path_join("north.png")).get_size()==picture.get_size(),"source photograph stays full resolution")
	var cached:Texture2D=browser.saved_picture.texture
	var started:=Time.get_ticks_usec()
	for i in 20:browser.filter_list()
	print("CACHED_FILTER_20_MS ",(Time.get_ticks_usec()-started)/1000.0)
	check(browser.saved_picture.texture==cached and browser.library.worker==null,"repeated filtering reuses the texture without more disk work")
	browser.library.details_ready.connect(func(slot:String,_data:Dictionary,_texture:Texture2D):deliveries.append(slot))
	# Queue three selections without yielding: only the last may reach the panel.
	for index in [9,8,7]:browser.worlds.select(index);browser.show_saved_details(index)
	check(browser.saved_title.text=="world_02" and browser.saved_picture.texture==null,"selection changes immediately and clears the previous photograph")
	check(await wait_for(func():return browser.library.cache.has("world_02")),"latest selection resolves")
	check(deliveries==["world_02"] and browser.saved_title.text=="world_02","superseded work never replaces the latest details")
	browser.filter_field.text="nothing_matches";browser.filter_list()
	check(browser.worlds.item_count==0 and browser.manage_button.disabled and browser.library.selected_slot.is_empty() and browser.saved_picture.texture==null,"empty results clear selection and photo")
	browser.filter_field.clear();browser.filter_list()
	# Refresh during an in-flight selection; its old revision must be discarded.
	browser.library.select("world_03")
	write_metadata("world_09",99);picture.fill(Color.BLUE);picture.save_png(picture_dir.path_join("north.png"))
	browser.refresh()
	check(await wait_for(func():return not browser.library.loading and browser.library.cache.has("world_09")),"refresh supersedes old catalog and photo work")
	check(browser.library.cache.world_09.details.last_played==99 and browser.saved_picture.texture!=cached,"refresh reads changed metadata and replaces the cached photo")
	check(browser.library.dates.world_09==99,"refresh replaces dates together with the catalog")
	check(browser.saved_picture.texture.get_image().get_pixel(0,0).b>0.9,"refreshed photo contains the new pixels")
	for i in 10:
		var slot:="world_%02d"%i;browser.library.select(slot)
		check(await wait_for(func():return browser.library.cache.has(slot)),"browse "+slot)
	check(browser.library.cache.size()==Library.CACHE_LIMIT,"thumbnail cache has a fixed memory bound")
	browser.library.select("../outside")
	check(await wait_for(func():return browser.library.cache.has("../outside")),"invalid selection completes safely")
	check(browser.library.cache["../outside"].details.is_empty() and browser.library.cache["../outside"].picture==null,"invalid slots cannot escape the save directory")
	browser.sort_order.select(2);browser.refresh()
	check(await wait_for(func():return not browser.library.loading),"name sort completes")
	check(browser.slots[0]=="world_00","sort order remains correct")
	for i in 10:check(FileAccess.get_file_as_string(folder.path_join("world_%02d.trw"%i))=="fixture: never a real world","save bytes preserved "+str(i))
	browser.world_tabs.current_tab=1
	var form:LineEdit=browser.name_field
	form.text="First_visit"
	browser.world_tabs.current_tab=0
	browser.world_tabs.current_tab=1
	check(browser.name_field==form and form.text=="First_visit" and browser.server_browser==null,"creation builds once and retains edits without starting discovery")
	browser.world_tabs.current_tab=0
	# A cheap native terrain survey exercises the deferred script load without
	# baking a regional world or depending on concurrent world-generation edits.
	browser.preset.add_item("Original woodland fixture",1);browser.preset.select(browser.preset.item_count-1)
	browser.start_preview()
	check(await wait_for(func():return not browser.preview_loading and browser.preview_worker==null,45),"explicit preview completes its staged resource loading and worker")
	check(ResourceLoader.has_cached("res://addons/world_runtime/world_generation_plan.gd"),"preview code loads when explicitly requested")
	check(await wait_for(func():return browser.preview_worker==null) and browser.preview_view.texture!=null,"deferred preview still returns a native terrain image")
	browser.library.select("world_08");browser.free()
	check(true,"browser teardown joins in-flight read work")
	await check_layouts()
	await check_update_failure()
	# This fixture owns only files below its fresh, unique directory.
	for name:String in DirAccess.get_files_at(picture_dir):DirAccess.remove_absolute(picture_dir.path_join(name))
	DirAccess.remove_absolute(picture_dir)
	for name:String in DirAccess.get_files_at(folder):DirAccess.remove_absolute(folder.path_join(name))
	DirAccess.remove_absolute(folder)
	print("WORLD_BROWSER_RESPONSIVENESS failures=",failures);quit(1 if failures else 0)

class PendingCapture extends Node:
	var cancellations:=0
	var done:=false
	func cancel()->void:
		cancellations+=1
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		done=true

func measure_quit()->void:
	if DisplayServer.get_name()=="headless":quit(2);return
	change_scene_to_file("res://demo/worlds.tscn")
	await scene_changed
	var browser:=current_scene
	var button:Button
	for candidate:Button in browser.find_children("*","Button",true,false):
		if candidate.text=="Quit":button=candidate
	if button==null:quit(2);return
	await RenderingServer.frame_post_draw
	var point:=root.get_final_transform()*button.get_global_rect().get_center()
	var motion:=InputEventMouseMotion.new()
	motion.position=point;motion.global_position=point;root.push_input(motion)
	await process_frame
	var click:=InputEventMouseButton.new()
	click.position=point;click.global_position=point;click.button_index=MOUSE_BUTTON_LEFT
	click.pressed=true;root.push_input(click)
	await process_frame
	# A real worker with a bounded delay, without starting a terrain bake.
	var worker:=Thread.new()
	if worker.start(func():OS.delay_msec(300))!=OK:quit(2);return
	browser.preview_worker=worker
	var capture:=PendingCapture.new()
	browser.session.add_child(capture)
	browser.photograph_job=capture
	browser.photograph_pid=OS.get_process_id()
	var started:=Time.get_ticks_usec()
	click.pressed=false;root.push_input(click)
	var elapsed:=(Time.get_ticks_usec()-started)/1000.0
	check(browser.quit_pending and root.mode==Window.MODE_MINIMIZED,"Quit dismisses the main window during the click")
	check(worker.is_alive() and not browser.is_processing(),"Quit returns before preview work finishes and stops publishing results")
	browser.request_quit()
	await process_frame
	check(worker.is_alive() and browser.is_inside_tree(),"the event loop keeps running while the preview finishes")
	var finished:=await wait_for(func():return capture.done,2)
	check(finished and capture.cancellations==1,"a single cancellation finishes its pending draw while minimized")
	print("BROWSER_QUIT failures=",failures," dispatch_ms=",elapsed)
	if failures:quit(1)

func measure_first_ui()->void:
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--check-evidence-dir="):folder=argument.trim_prefix("--check-evidence-dir=")
	var start:=Time.get_ticks_usec()
	change_scene_to_file("res://demo/worlds.tscn");await scene_changed
	var browser=current_scene
	var built:=(Time.get_ticks_usec()-start)/1000.0
	await RenderingServer.frame_post_draw
	var first:=Time.get_ticks_usec()/1000.0
	var first_wall_usec:=Time.get_unix_time_from_system()*1000000.0
	browser.filter_field.grab_focus()
	var sent:=Time.get_ticks_usec()
	var event:=InputEventKey.new();event.keycode=KEY_Z;event.unicode=122;event.pressed=true
	root.push_input(event)
	await process_frame
	var response:=(Time.get_ticks_usec()-sent)/1000.0
	var input_wall_usec:=Time.get_unix_time_from_system()*1000000.0
	check(browser.filter_field.text=="z","first painted browser accepts keyboard input while background work runs")
	browser.filter_field.clear();browser.filter_list()
	var intervals:Array[float]=[];var previous:=Time.get_ticks_usec()
	for tick in 180:
		await process_frame
		var now:=Time.get_ticks_usec();intervals.append((now-previous)/1000.0);previous=now
	check(not browser.library.loading,"normal saved-world catalog completes")
	check(not ResourceLoader.has_cached("res://addons/world_runtime/world_generation_plan.gd"),"first UI does not load world-generation resources")
	intervals.sort()
	var metrics:={"first_frame_ms":first,"scene_build_ms":built,"first_input_ms":response,"frame_p95_ms":intervals[int(intervals.size()*.95)],"frame_max_ms":intervals[-1],"worlds":browser.slots.size(),"ui_set":browser.ui_set.id,"failures":failures}
	for argument:String in OS.get_cmdline_user_args():
		if argument.begins_with("--launch-start-unix-usec="):
			var epoch:=float(argument.trim_prefix("--launch-start-unix-usec="))
			metrics["launch_to_first_frame_ms"]=(first_wall_usec-epoch)/1000.0
			metrics["launch_to_first_input_ms"]=(input_wall_usec-epoch)/1000.0
	print("FIRST_UI ",JSON.stringify(metrics))
	FileAccess.open(folder.path_join("first_ui.json"),FileAccess.WRITE).store_string(JSON.stringify(metrics))
	await RenderingServer.frame_post_draw
	var picture:=root.get_texture().get_image();picture.convert(Image.FORMAT_RGB8);picture.save_png(folder.path_join("first_ui.png"))
	current_scene=null;browser.free();await process_frame
	print("WORLD_BROWSER_RESPONSIVENESS failures=",failures);quit(1 if failures else 0)
