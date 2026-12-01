# SPDX-License-Identifier: 0BSD
extends SceneTree
var failures:=0
var checks:=0
func check(ok:bool,label:String)->void:
	checks+=1
	if not ok:failures+=1
	print("PASS " if ok else "FAIL ",label)
func _initialize()->void:run.call_deferred()
func key(code:int,ctrl:bool=false)->void:
	var event:=InputEventKey.new();event.physical_keycode=code;event.pressed=true;event.ctrl_pressed=ctrl;Input.parse_input_event(event);Input.flush_buffered_events();var release:InputEventKey=event.duplicate();release.pressed=false;Input.parse_input_event(release);Input.flush_buffered_events()
func choose(workspace:Control,identity:String)->bool:
	for index in workspace.source_picker.item_count:
		if workspace.source_picker.get_item_metadata(index)==identity:workspace.source_picker.select(index);return true
	return false
func model_count(workspace:Control)->int:
	var total:=0
	for batch:Node in workspace.model_root.get_children():total+=int(batch.stats().instances)
	return total
func capture(label:String)->void:
	DirAccess.make_dir_recursive_absolute("res://reports/workshop_input")
	await RenderingServer.frame_post_draw
	var image:=root.get_texture().get_image();image.resize(1280,720,Image.INTERPOLATE_LANCZOS)
	FileAccess.open("res://reports/workshop_input/"+label+".webp",FileAccess.WRITE).store_buffer(image.save_webp_to_buffer(true,.7))
func run()->void:
	var game=load("res://demo/world.tscn").instantiate();game.temporary_world=true;root.add_child(game)
	var deadline:=Time.get_ticks_msec()+60000
	while game.loading_active and Time.get_ticks_msec()<deadline:await process_frame
	check(not game.loading_active,"ordinary saved-world host is ready")
	if game.loading_active:game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();quit(1);return
	game.app_focused=true;game.session_menu.set_open(true);game.session_menu.show_page("Authoring")
	await process_frame
	check(game.session_menu.current_page=="Authoring" and game.authoring_panel!=null and not game.authoring_panel.tools.is_empty(),"normal ESC Authoring page discovers active workshop")
	if game.authoring_panel.tools.is_empty():game.shutdown_requested=true;await game.terrain.shutdown_after_edits();game.free();quit(1);return
	var workspace:Control=game.authoring_panel.tools.values()[0].control;var session:RefCounted=workspace.session
	check(choose(workspace,"builtin.brick_cottage"),"normal source picker includes the existing plain cottage")
	workspace.open_selected();await process_frame
	check(session.complete_document() and session.capture_asset().get_cell_count()==474 and workspace.preview.capture_snapshot()==session.capture_preview(),"normal Open button shows complete signed-coordinate cottage through the shared native document")
	check(workspace.coordinates[0].min_value==-4095 and workspace.coordinates[0].max_value==4095,"complete editor no longer clips imported coordinates to 32 cells")
	var inventory:Dictionary=game.player_hud.inventory.snapshot();var before:PackedByteArray=session.capture_state()
	workspace.variant_name.grab_focus();key(KEY_G);key(KEY_G,true);key(KEY_M);key(KEY_DELETE)
	await process_frame
	check(game.player_hud.inventory.snapshot()==inventory and session.capture_state()==before and game.session_menu.visible_ui(),"text focus G/Ctrl-G/M/Delete cannot drop, attack, open map or erase the document")
	for index in 5:await process_frame
	await capture("cottage")
	check(session.edit(1,Vector3(10,0,0),1).ok and session.dirty(),"real source edit marks draft dirty")
	var dirty:PackedByteArray=session.capture_state()
	check(choose(workspace,"builtin.mine_entrance"),"structural mine entrance is an ordinary authoring source")
	workspace.open_selected()
	check(workspace._choice!=null and workspace._choice.visible and session.capture_state()==dirty,"switching sources presents save/keep/discard before changing the draft")
	workspace._choice.custom_action.emit(&"keep")
	check(session.capture_state()==dirty and not workspace._choice.visible,"keep-current-draft choice preserves edits and stays with that source")
	workspace.open_selected();workspace._choice.custom_action.emit(&"discard");await process_frame
	check(session.capture_asset().resource_name=="Mine entrance and supply yard" and session.capture_asset().get_model_attachments().size()==1 and model_count(workspace)==1,"mine opens with signed structure and attached chest rendered from actual registered content")
	await capture("mine")
	var furnished_id:=""
	for entry:Dictionary in session.sources.sources():
		if entry.asset.resource_name=="Furnished cottage with storage" and entry.asset.get_model_attachments().size()==23:furnished_id=entry.id;break
	check(not furnished_id.is_empty() and choose(workspace,furnished_id),"source picker uses the complete furnished catalog definition")
	workspace.open_selected();await process_frame
	check(session.capture_asset().get_cell_count()==474 and model_count(workspace)==23,"all furnished attachments use shared native preview batches")
	var first:Dictionary=session.capture_asset().get_model_attachments()[0];var origin:Vector3=first.transform.origin
	check(session.pick_model(origin+Vector3.UP*5,origin-Vector3.UP*5).get("index",-1)>=0,"native object picking uses these same stored transforms and admitted mesh bounds")
	workspace.parts.select(0);workspace.select_models();workspace.offset_fields[0].value=1;workspace.turns.value=1;before=session.capture_state();workspace.transform_parts(false,false)
	check(session.capture_state()!=before and session.undo(1).ok and session.capture_state()==before,"ordinary object selection/move/rotate and undo restore full source state")
	await capture("furnished")
	var source:Dictionary=session.source_identity();check(source.has("excluded_aspects") and source.document_to_source==Transform3D.IDENTITY,"source inspector carries explicit local pivot and excluded live/generation aspects")
	check(session.edit(1,Vector3(12,0,0),33).ok,"edit before close uses normal owner API")
	game.session_menu.set_open(false)
	check(game.session_menu.opened and workspace._choice.visible,"normal menu close offers dirty-document choices")
	workspace._choice.custom_action.emit(&"keep");await process_frame
	check(not game.session_menu.opened and not workspace.is_visible_in_tree() and workspace.view.render_target_update_mode==SubViewport.UPDATE_DISABLED,"keep draft closes the tool with an inactive viewport and retained native state")
	game.session_menu.set_open(true);game.session_menu.show_page("Authoring");await process_frame
	check(session.complete_document() and session.capture_asset().get_cell_count()>474,"reopening the menu retains the edited draft without asset publication")
	session.keep_draft(1);game.session_menu.set_open(false);game.shutdown_requested=true
	check(await game.terrain.shutdown_after_edits(),"read-only world and authoring owners shut down cleanly")
	game.free();await process_frame;await process_frame
	print("WORKSHOP_VARIANT_INPUT checks=",checks," failures=",failures);quit(int(failures>0))
