# SPDX-License-Identifier: 0BSD
# A normal world command, with storage writes suppressed for the replay.
extends SceneTree

const Options=preload("res://addons/world_runtime/session_options.gd")
const Launch=preload("res://demo/world_launch.gd")
const DT:=1./60.
var game:Node
var failures:=0
var folder:=""
var mode:=""
var checks:=0

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		print("FAIL ",label)
		failures+=1
	return ok

func equip(id:int)->bool:
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	if not hud.equip_item(id):
		if not bag.grant(id,1,bag.get_revision()).ok or not hud.equip_item(id):return false
	return game.equipped_tool==id

func run()->void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--check-evidence-dir="):folder=arg.trim_prefix("--check-evidence-dir=")
		if arg.begins_with("--weapon-check="):mode=arg.trim_prefix("--weapon-check=")
	if folder.is_empty() or mode.is_empty() or "--temporary" not in OS.get_cmdline_user_args():
		quit(1)
		return
	var slots:=Launch.saved_slots()
	if not check(not slots.is_empty(),"existing save"):
		quit(1)
		return
	var slot:=slots[0]
	var file:="user://worlds/"+slot+".trw"
	var before:=FileAccess.get_sha256(file)
	var command:=Launch.command(slot,false,0,0,true)
	if not check(command.ok and not before.is_empty(),"normal saved-world command"):
		quit(1)
		return
	var args:=Options.user_arguments(command.args)
	args.append_array(PackedStringArray(["--temporary","--snapshot-readonly"]))
	Options.set_arguments(args,true)
	game=load("res://demo/world.tscn").instantiate()
	game.temporary_world=true
	game.terrain.backend.disk_cache.enabled=false
	game.background_fps=60
	game.player_view.settings_path=""
	game.first_person_view.settings_path=""
	root.add_child(game)
	current_scene=game
	root.get_node("WorldSession")._attach_optional_audio()
	var deadline:=Time.get_ticks_msec()+105000
	while (game.loading_active or game.needs_floor_spawn) and Time.get_ticks_msec()<deadline:
		game.app_focused=true
		await process_frame
		if mode.begins_with("switch") and game.startup_complete and game.first_person_view.shadows_enabled!=(mode=="switch"):
			game.first_person_view.set_shadows_enabled(mode=="switch",false)
		if mode.begins_with("switch") and game.player_view._sample:
			print("PREPARED tool ",game.player_view._sample.mesh.resource_path," active=",game.first_person_view.active)
		if mode.begins_with("switch") and game.combat.weapon_addon and game.combat.weapon_addon.previewing():
			var actor:Node3D=game.combat.weapon_addon._warming
			print("PREPARED ",actor.current," visible=",actor.is_visible_in_tree()," active=",game.first_person_view.active," eye=",game.character_driver.view.current)
	if check(not game.loading_active and not game.needs_floor_spawn and game.terrain.backend.readonly_snapshot,"read-only gameplay ready"):
		game.player_view.entry.finish()
		game._clear_motion()
		game.app_focused=true
		game.session_menu.set_open(false)
		if game.session_menu.developer:game.session_menu.toggle_developer()
		game.combat.action_input_owned=func()->bool:return true
		game.set_physics_process(false)
		game.zombies.population_enabled=false
		game.zombies.clear()
		game.fly=false
		print("WEAPON save=",slot," hash=",before," view=",game.player_view.selection.active)
		game.combat.set_physics_process(false)
		game.player_view.set_physics_process(false)
		game.player_view.set_process(false)
		game.tool_view.human.set_process(false)
		if mode.begins_with("switch"):await switches()
		else:await exercise()
	game.shutdown_requested=true
	await game.terrain.shutdown_after_edits()
	game.free()
	await process_frame
	check(FileAccess.get_sha256(file)==before,"source save unchanged")
	print("WEAPON ",("PASS " if failures==0 else "FAIL "),mode," checks=",checks)
	quit(1 if failures else 0)

# Older installs can have Original selected. Use the same view picker as
# a player without touching the independent weapon preference.
func select_survivor()->bool:
	if game.player_view.selection.active!="lab" and game.player_view.switch_view("lab",false)!=OK:return false
	var c:Node3D=game.character_driver
	if not c:return false
	if not c.survivor and not c.change_model(true):return false
	game.player_view.set_physics_process(false)
	game.player_view.set_process(false)
	return true

# Use the live inventory (including backpack swaps) on a read-only snapshot.
# Keep these ownership transactions out of the fixed belt timing sample.
func catalog_switches()->void:
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	var addon:RefCounted=game.combat.weapon_addon
	var c:Node3D=game.character_driver
	var attachment:MeshInstance3D=c.held_visual
	var parts:RefCounted=game.first_person_view.parts
	var serials:Dictionary={}
	var models:Dictionary={}
	var items:Array=hud.ItemCatalog.CATALOG.keys()
	items.append(401)
	for round_index in 2:
		for id:int in items:
			if not check(equip(id),"catalog item %d from belt or backpack"%id):return
			for tick in 3:
				await process_frame
				game.app_focused=true
				game.player_view._physics_process(DT)
				game.player_view.update(DT)
				await RenderingServer.frame_post_draw
			if id in addon.ASSETS:
				if not check(game.combat.mounted_weapon() and addon.view.current==id and parts._replacement==addon.view,"mounted %d"%id):return
				if round_index:check(serials[id]==addon.view.get_instance_id(),"same fitted view %d"%id)
				serials[id]=addon.view.get_instance_id()
			else:
				check(not game.combat.mounted_weapon() and parts._replacement==null and c.held_item==id,"ordinary equipment %d"%id)
				check(attachment==c.held_visual and attachment.is_visible_in_tree() and attachment.layers!=0 and attachment.mesh!=null,"same visible socket %d"%id)
				check(parts.depth.active and parts.depth.entries.has(attachment) and parts._meshes[parts._nodes.find(attachment)]==attachment.mesh,"depth on %d"%id)
				if round_index:check(models[id]==c._held_source,"reused source %d"%id)
				models[id]=c._held_source
	# Adding another stack must not instantiate a second pair. Remove all
	# copies one slot at a time and verify the first remains until the last.
	if not check(bag.grant(9,1,bag.get_revision()).ok,"second pistol"):return
	hud.refresh()
	var count:=0
	var slots:Array=bag.snapshot().slots
	for i in slots.size():
		if slots[i].item==9 and slots[i].count>0:count+=1
	if not check(count>=2,"separate pistol stacks"):return
	for i in slots.size():
		if slots[i].item!=9 or slots[i].count==0:continue
		if not check(bag.consume(i,slots[i].count,bag.get_revision()).ok,"remove pistol stack"):return
		hud.refresh()
		count-=1
		var node:Node=addon._views.find(9,c.view)
		check((node!=null and node.get_instance_id()==serials[9]) if count else (node==null and not addon._resources.has(9)),"last copy owns the view")
	await process_frame
	check(not is_instance_id_valid(serials[9]),"released pistol instance")
	if not check(equip(9),"new pickup"):return
	for tick in 240:
		await process_frame
		game.app_focused=true
		addon.sync()
		if game.combat.mounted_weapon():break
	check(game.combat.mounted_weapon() and addon.view.current==9 and addon.view.get_instance_id()!=serials[9],"new pickup after background load")
	check(addon._views.find(8,c.view).get_instance_id()==serials[8],"rifle retained throughout")
	print("METRIC catalog=",items," models=",models.size()," fitted=",serials.size())

# Record existing signal boundaries in the replay only. The first two
# timestamps overlap the nested notice and motion work.
var _at_equipped:=0
var _at_return:=0
var _stages:Dictionary={}
var _redraws:=0

func _on_equipped(_item:int)->void:
	_at_equipped=Time.get_ticks_usec()

func _on_return(_item:int)->void:
	_at_return=Time.get_ticks_usec()

func _stage(label:String,ms:float)->void:
	_stages[label]=roundi(ms*1000.)

func _redrawn()->void:
	_redraws+=1

# Isolate reselecting the same item. Rotate the test order to avoid
# correlating an operation with a periodic UI or simulation update.
class ProcessEnd extends Node:
	var end:=0
	var deferred:=0
	func _process(_delta:float)->void:
		end=Time.get_ticks_usec()
		_stamp.call_deferred()
	func _stamp()->void:
		deferred=Time.get_ticks_usec()

func _phases(slot:int)->void:
	var hud:Node=game.player_hud
	var probe:=ProcessEnd.new()
	probe.process_priority=1000000
	root.add_child(probe)
	hud.equip(slot)
	game.player_view.set_process(false)
	var id:int=game.equipped_tool
	var message:String=game._lake_notice
	var labels:=["none","same","mode","panels","model","carry","notice","telemetry","hud","slot","log","weapon"]
	var samples:=PackedStringArray(["op,tick,input,pose,process,callbacks,pre_draw,present,interval"])
	var last:=Time.get_ticks_usec()
	for step in labels.size()*8:
		var op:String=labels[(step+int(step/labels.size())*5)%labels.size()]
		for tick in range(-3,4):
			await process_frame
			game.app_focused=true
			var start:=Time.get_ticks_usec()
			if tick==0:
				hud.equipping_inventory=true
				match op:
					"mode":game._set_player_tool_mode(false,false,3,false)
					"panels":game._sync_construction_palette()
					"model":game.model_tool.set_active(false)
					"carry":game.tool_view.equip(id)
					"notice":game._show_lake_notice(message)
					"telemetry":game._telemetry_time=.5
					"slot":hud._paint_slot(slot)
					"log":game._present_message(message,false)
					"weapon":game.combat.weapon_addon.sync()
				hud.equipping_inventory=false
				if op=="same":hud.equip(slot)
				if op=="hud":hud._refresh_inventory(true)
				game.player_view.set_process(false)
			var a:=Time.get_ticks_usec()
			game.player_view._physics_process(DT)
			game.player_view.update(DT)
			var b:=Time.get_ticks_usec()
			await RenderingServer.frame_pre_draw
			var c:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var end:=Time.get_ticks_usec()
			samples.append(",".join([op,tick,a-start,b-a,probe.end-b,probe.deferred-probe.end,c-probe.deferred,end-c,end-last]))
			last=end
		if not check(game.equipped_tool==id and game.combat.mounted_weapon(),"same item and visible weapon"):break
	probe.free()
	var file:=FileAccess.open(folder.path_join("phases.csv.gz"),FileAccess.WRITE)
	file.store_buffer(("\n".join(samples)+"\n").to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	file.close()

# Exercise actual belt selection and the live first-person pass. The fixture
# is the read-only save with the two guns and a selection of hand tools.
func switches()->void:
	var hud:Node=game.player_hud
	var combat:Node=game.combat
	var addon:RefCounted=combat.weapon_addon
	var pass_view:Node=game.first_person_view
	if not check(select_survivor() and addon.enabled,"Survivor + Clyoan"):return
	var slots:Dictionary={}
	for i in 10:
		var id:int=hud.inventory.snapshot().slots[i].item
		if id>0:slots[id]=i
	if not check(slots.has(9) and slots.has(8) and slots.has(2),"both guns and hatchet on belt"):return
	hud.equip(slots[2])
	if mode=="switch-catalog":
		await catalog_switches()
		return
	var expected:=PackedStringArray([game.status.text])
	# Loading can finish on a different physics tick. Measure fully raised
	# hands on every run instead of freezing a random portion of the lift.
	for n in 24:
		game.player_view._physics_process(DT)
		game.player_view.update(DT)
	if not check(game.character_driver.body.reach>=.999,"hands fully raised"):return
	pass_view.set_shadows_enabled(mode=="switch",false)
	if not check(not game.player_view.preparing_equipment() and game.player_view._sample==null,"loading work drained"):return
	var picker:Node=game.session_menu.developer_hud._catalog
	var attachment:MeshInstance3D=game.character_driver.held_visual
	var sequence:=[9,8,9,9,8,8,9,8,9,9,8,8,9,8,9,8,9,8,8,9,9,8]
	for repeat in 3:
		for item in [2,1,5,4,9,2,8,5,9]:
			if slots.has(item):sequence.append(item)
	for n in 110:
		game.app_focused=true
		await RenderingServer.frame_post_draw
	if mode=="switch-phases":
		await _phases(slots[9])
		return
	var monitor:=root.get_viewport_rid()
	var fg:RID=pass_view.viewport.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(fg,true)
	RenderingServer.viewport_set_measure_render_time(monitor,true)
	game.tool_view.equipped.connect(_on_equipped)
	hud.tool_requested.connect(_on_return)
	game.terrain.stage_measured.connect(_stage)
	var belt:Control=hud.presentation.view("toolbelt","addon.player_hud")
	if belt:belt.icons.draw.connect(_redrawn)
	var trace:=PackedStringArray()
	trace.append("step,item,tick,equip_us,interval_us,main_us,fg_gpu_ms,fg_cpu_ms,fg_draws,fg_prims,world_gpu_ms,world_cpu_ms,objects,bytes,video_bytes,draws,prims,setup_ms,compile_draw,compile_special,pose_us,before_draw_us,present_us,through_equipped_us,after_equipped_us,hud_us,notice_panel_us,message_us,world_us,base_us,redraws,label_us,console_us")
	var last:=Time.get_ticks_usec()
	var serials:Dictionary={}
	var instances:Dictionary={}
	for step in sequence.size():
		var item:int=sequence[step]
		for tick in range(-4,20):
			await process_frame
			game.app_focused=true
			_stages.clear()
			_redraws=0
			var start:=Time.get_ticks_usec()
			var us:=0
			if tick==0:
				hud.equip(slots[item])
				us=Time.get_ticks_usec()-start
				if not check(game.status.text==game._lake_notice and not game.status.text.is_empty(),"immediate item message"):return
				expected.append(game.status.text)
				if not check(game.equipped_tool==item and hud.active_slot==slots[item],"slot"):return
				if item in addon.ASSETS:
					if not check(combat.mounted_weapon() and addon.view.current==item and addon.view.visible and pass_view.parts._replacement==addon.view,"single active weapon"):return
					instances[addon.view.get_instance_id()]=true
					serials[item]=addon.view.get_instance_id()
				else:
					if not check(not combat.mounted_weapon() and pass_view.parts._replacement==null and game.character_driver.held_item==item,"tool restored"):return
				if item==4:
					if not check(is_instance_valid(picker) and picker.is_visible_in_tree() and picker.selected==game.model_tool.selected and picker.item_count==game.model_tool.catalog.size(),"reuse assembly picker"):return
				for id:int in addon.ASSETS:
					var held:Node3D=addon._views.find(id,game.character_driver.view)
					if not check(held!=null and (held==addon.view or (not held.visible and not held.can_process() and not held.reloading)),"carried, parked or active"):return
				if not check(hud.belt[slots[item]].appearance==2 and hud.equipped_weapon_id==(item if item in addon.ASSETS else 0),"belt highlight and label"):return
				game.player_view.set_process(false)
			var pose_start:=Time.get_ticks_usec()
			game.player_view._physics_process(DT)
			game.player_view.update(DT)
			var pose_end:=Time.get_ticks_usec()
			await RenderingServer.frame_pre_draw
			var prepared:=Time.get_ticks_usec()
			await RenderingServer.frame_post_draw
			var end:=Time.get_ticks_usec()
			if tick==19 and item<7:
				var c:Node3D=game.character_driver
				var source:Mesh=game.pickups.meshes.get(game.pickups.store_item(item))
				check(c.held_visual==attachment and attachment.is_visible_in_tree() and attachment.mesh==source and attachment.layers!=0,"original attachment, mesh and visible layer")
				if mode=="switch-depth":
					check(pass_view.parts.depth.active and pass_view.parts.depth.entries.has(attachment) and pass_view.parts._meshes[pass_view.parts._nodes.find(attachment)]==source,"depth restored on tool return")
				if step<=24:
					print("TOOL ",item," mesh=",source.resource_path," at=",c.view.to_local(attachment.global_position)," reach=",c.body.reach," layers=",attachment.layers," grip=",c.body.gripping)
			var row:=[step,item,tick,us,end-last,end-start,RenderingServer.viewport_get_measured_render_time_gpu(fg),RenderingServer.viewport_get_measured_render_time_cpu(fg),pass_view.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME),pass_view.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),RenderingServer.viewport_get_measured_render_time_gpu(monitor),RenderingServer.viewport_get_measured_render_time_cpu(monitor),Performance.get_monitor(Performance.OBJECT_COUNT),OS.get_static_memory_usage(),Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED),Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME),RenderingServer.get_frame_setup_time_cpu(),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_DRAW),Performance.get_monitor(Performance.PIPELINE_COMPILATIONS_SPECIALIZATION),pose_end-pose_start,prepared-pose_end,end-prepared]
			if tick==0:
				if not check(_at_equipped>=start and _at_return>=_at_equipped,"equipment signal order"):return
				row.append_array([_at_equipped-start,_at_return-_at_equipped,us+start-_at_return])
			else:row.append_array([0,0,0])
			row.append_array([_stages.get("notice panel sync",0),_stages.get("notice message",0),_stages.get("world process",0),_stages.get("base controller",0),_redraws,_stages.get("message label",0),_stages.get("message console",0)])
			trace.append(",".join(row))
			last=end
	game.tool_view.equipped.disconnect(_on_equipped)
	hud.tool_requested.disconnect(_on_return)
	game.terrain.stage_measured.disconnect(_stage)
	if belt:belt.icons.draw.disconnect(_redrawn)
	var stream:=FileAccess.open(folder.path_join("switch.csv.gz"),FileAccess.WRITE)
	stream.store_buffer(("\n".join(trace)+"\n").to_utf8_buffer().compress(FileAccess.COMPRESSION_GZIP))
	stream.close()
	check(serials.size()==2 and instances.size()==serials.size(),"one fitted pair per weapon")
	print("MESSAGES ",expected.size()," ","\n".join(expected).sha256_text())
	print("METRIC switches=",sequence.size()," slots=",slots," instances=",instances.size()," unique=",serials.size()," peak=",OS.get_static_memory_peak_usage())
	RenderingServer.viewport_set_measure_render_time(fg,false)
	RenderingServer.viewport_set_measure_render_time(monitor,false)

func exercise()->void:
	await exercise_pistol()

func exercise_pistol()->void:
	if not check(select_survivor(),"Survivor player selected"):return
	var combat:Node=game.combat
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	if not check(bag.grant(228,40,bag.get_revision()).ok and equip(9),"native belt and ammunition"):return
	game.player_view._physics_process(DT)
	game.player_view.update(DT)
	print("WEAPON blocked=",not combat.can_use()," first_person_parts=",game.first_person_view.parts!=null," human=",game.tool_view.human.current," third=",game.character_driver.third if game.character_driver else false)
	if mode=="baseline":
		if combat.get("weapon_addon")!=null:combat.weapon_addon.set_enabled(false)
		check(not combat.can_use() and not combat.reload(),"Survivor firearm gate reproduced")
		if not check(game.player_view.switch_view("original",false)==OK,"legacy view"):return
		game.tool_view.human.set_process(false)
		game.player_view.set_process(false)
		game.app_focused=true
		await profile(game.tool_view.human)
		return
	var addon:RefCounted=combat.weapon_addon
	if not check(addon!=null and addon.toggle!=null,"addon installed"):return
	if not check(addon.enabled and addon.toggle.button_pressed,"default on without a weapon preference"):return
	combat._physics_process(DT)
	if not check(combat.mounted_weapon() and combat.can_use(),"VORAN equipped"):return
	var actor:Node=addon.view
	actor.set_process(false)
	game.player_view.set_process(false)
	if mode in ["world","actions"]:await gameplay(actor)
	elif mode=="gates":await compare()
	else:await profile(actor)

func capture(label:String)->void:
	await RenderingServer.frame_post_draw
	if mode=="actions":return
	var image:=root.get_texture().get_image()
	if image.get_width()>1560:
		image.resize(1560,roundi(image.get_height()*1560./image.get_width()),Image.INTERPOLATE_LANCZOS)
	var bytes:=image.save_jpg_to_buffer(.91)
	for quality in [.85,.79,.69,.59]:
		if bytes.size()<=440000:break
		bytes=image.save_jpg_to_buffer(quality)
	print("WEAPON view ",label," size=",image.get_size()," bytes=",bytes.size())
	if check(bytes.size()>0 and bytes.size()<=440000,"bounded image "+label):
		var file:=FileAccess.open(folder.path_join(label+".jpg"),FileAccess.WRITE)
		file.store_buffer(bytes)
	game.app_focused=true

func key(code:Key)->void:
	var press:=InputEventKey.new()
	press.physical_keycode=code
	press.pressed=true
	game._unhandled_input(press)

func button(code:MouseButton,down:bool)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=code
	event.pressed=down
	Input.parse_input_event(event)
	Input.flush_buffered_events()

# Test the barrel itself in eye space. Projectiles already follow the
# camera, even if a presentation error points the model somewhere else.
# Keep sub-millimetre sight measurements in the actual camera hierarchy.
# A round trip through a far-away world origin loses precision in Vector3.
func sight_in_eye(actor:Node,eye:Camera3D,sight:Vector3)->Vector3:
	var part:Node3D=actor.assembly
	var local:=sight
	while part!=eye:
		if not check(part!=null and not part.top_level,"sight assembly attached to active eye"):return Vector3.INF
		local=part.transform*local
		part=part.get_parent_node_3d()
	return local

func check_rest(actor:Node,label:String)->void:
	var pose:Transform3D=actor.transform*actor.model.transform*actor.assembly.transform
	var muzzle:Vector3=pose*Vector3(actor.model.get_meta("muzzle"))
	var forward:Vector3=-pose.basis.z
	var hit:=muzzle+forward*((-12.-muzzle.z)/forward.z)
	print("WEAPON ",label," muzzle=",muzzle," bore_at_12m=",hit)
	check(muzzle.x>0. and muzzle.y<0. and forward.z<0. and Vector2(hit.x,hit.y).length()<.008,
			label+" barrel converges on crosshair within idle sway")

func gameplay(actor:Node)->void:
	var combat:Node=game.combat
	var addon:RefCounted=combat.weapon_addon
	var state:RefCounted=combat.state
	var parts:RefCounted=game.first_person_view.parts
	var eye:Camera3D=game.character_driver.view
	var old_fov:=eye.fov
	var hud:Node=game.player_hud
	var bag:RefCounted=hud.inventory
	var signals:Array[String]=[]
	actor.handgun_event.connect(func(cue:String,_details:Dictionary):signals.append(cue))
	while state.get_rounds(9)>0:state.take_round(9)
	state.load_rounds(15,9)
	combat._physics_process(DT)
	actor._process(.5)
	await RenderingServer.frame_post_draw
	check("VORAN" in hud.action_hint.text,"active VORAN controls")
	check(game._lake_notice==addon.hint(),"active VORAN equip notice")
	check_rest(actor,"idle")
	await capture("idle")
	check(parts._replacement==actor and parts._masked.size()>=6,"one equipped pair")
	for mesh in parts._masked:check(mesh.layers==0,"original hidden")
	key(KEY_I)
	check(actor.action_remaining>0. and not combat.fire(),"inspect blocks shooting")
	actor._process(2.)
	button(MOUSE_BUTTON_RIGHT,true)
	combat._physics_process(DT)
	actor._process(.36)
	check(actor.rifle_aiming,"aim held")
	for sight:Vector3 in actor.model.get_meta("sights"):
		var point:Vector3=sight_in_eye(actor,eye,sight)
		check(Vector2(point.x,point.y).length()<.0001,"centred sights "+str(point))
	await capture("aim")
	var tally:int=combat.shots
	button(MOUSE_BUTTON_LEFT,true)
	combat._physics_process(DT)
	button(MOUSE_BUTTON_LEFT,false)
	check(combat.shots==tally+1 and state.get_rounds(9)==14 and actor.flash.bursts==1,"one shot and one flash")
	check(not combat.fire(),"cadence gate")
	if combat.projectiles:
		var bullet:Dictionary=combat.projectiles.back()
		check(bullet.velocity.normalized().dot(-eye.global_basis.z)>.99999,"visible sight direction")
	actor._process(2.*DT)
	await capture("fire")
	button(MOUSE_BUTTON_RIGHT,false)
	combat._physics_process(DT)
	actor._process(.6)
	check(not actor.rifle_aiming,"aim release")
	check_rest(actor,"recovery")
	var reserve:int=combat.rounds_in_bag(9)
	key(KEY_R)
	check(actor.reloading and combat.reload_slot==hud.active_slot and not combat.fire(),"R accepts reload and blocks shot")
	actor._process(1.85)
	await capture("reload")
	check(equip(2) and addon.view==null and parts._replacement==null,"tool restores grip")
	check(combat.reload_slot<0 and state.get_rounds(9)==14 and combat.rounds_in_bag(9)==reserve,"cancel keeps ammunition")
	check(equip(9) and actor==addon.view and actor.flash.bursts==0 and not actor.reloading,"re-equip without leaked effects or reload")
	combat._physics_process(DT)
	actor=addon.view
	actor.set_process(false)
	actor._process(.4)
	key(KEY_R)
	actor._process(3.92)
	check(14==state.get_rounds(9) and not combat.reload(),"no early or repeated refill")
	actor._process(.09)
	check_rest(actor,"reload")
	check(15==state.get_rounds(9) and combat.rounds_in_bag(9)==reserve-1 and combat.reload_slot<0,"one refill")
	while state.get_rounds(9)>1:state.take_round(9)
	combat.timer+=1.
	check(combat.fire(),"last round")
	actor._process(.26)
	check(actor._slide.position.z>actor._closed.z+.014,"empty lock")
	combat.timer+=.3
	combat._physics_process(DT)
	check(actor.reloading,"empty automatic reload")
	actor._process(4.05)
	check(state.get_rounds(9)==15 and combat.rounds_in_bag(9)==reserve-16,"automatic reload spends matching rounds")
	# The listener survives holstering. Cover both shots, the interrupted
	# magazine change, a partial refill and a complete empty reload.
	check(eye.fov==old_fov,"unchanged lens")
	check(signals==["case_eject","magazine_out","magazine_out","magazine_seated","case_eject","magazine_out","magazine_seated","slide_release"],"one cue per crossed marker")
	var config:=ConfigFile.new()
	addon.settings_path=folder.path_join("selection.cfg")
	config.set_value("camera","player_view","lab")
	check(config.save(addon.settings_path)==OK,"existing camera preference")
	check(read_preference(combat,addon.settings_path),"existing profile inherits VORAN")
	addon.toggle.button_pressed=false
	check(config.load(addon.settings_path)==OK and config.get_value("weapons","clyoan",true)==false,"explicit opt-out saved")
	check(not combat.can_use() and addon.view==null and hud.equipped_weapon_name.is_empty(),"live disable")
	check(not read_preference(combat,addon.settings_path) and config.get_value("camera","player_view","")=="lab","saved opt-out survives reopen and preserves Survivor")
	addon.toggle.button_pressed=true
	check(config.load(addon.settings_path)==OK and config.get_value("weapons","clyoan",false) and combat.mounted_weapon(),"live enable and save")
	check(read_preference(combat,addon.settings_path),"persistent saved selection on reopening")
	check(game.player_view.switch_view("original",false)==OK and addon.view==null,"legacy fallback")
	check(select_survivor(),"restore Survivor")
	game.player_view._physics_process(DT)
	game.player_view.update(DT)
	combat._physics_process(DT)
	check(combat.mounted_weapon(),"restore VORAN")
	var c:Node3D=game.character_driver
	c.player.swimming=true
	addon.sync()
	check(not combat.can_use() and addon.view==null,"swimming suspends sidearm")
	c.player.swimming=false
	c.third=true
	addon.sync()
	check(not combat.can_use() and addon.view==null,"no camera hands in third person")
	c.third=false
	addon.sync()
	check(combat.mounted_weapon(),"restore first person")
	if addon.view:
		addon.view._process(.4)
		combat.timer+=1.
		check(combat.fire(),"hip shot")
		key(KEY_R)
		check(combat.reload_slot>=0,"start interruption test")
		addon.toggle.button_pressed=false
		check(combat.reload_slot<0 and state.get_rounds(9)==14,"live disable cancels pending reload")
		addon.toggle.button_pressed=true
	await live_actions(combat,addon)
	check_previous_body(combat,addon)
	hud.active_slot=-1
	hud.active_item=0
	hud.publish_equipment(0)
	var remaining:RefCounted=game.first_person_view.parts
	check(game.equipped_tool==0 and addon.view==null and (not remaining or remaining._replacement==null),"empty hands")
	print("WEAPON cues=",signals," reserve=",reserve," final=",combat.rounds_in_bag(9)," save_revision=",bag.get_revision())

func read_preference(combat:Node,path:String)->bool:
	var selection:=load("res://addons/addon_clyoan_weapons/selection.gd").new() as RefCounted
	selection.prepare(combat,path)
	game.tool_view.equipped.disconnect(selection._equipped)
	combat.tree_exiting.disconnect(selection._shutdown)
	return selection.enabled

# Exercise the shipped body that predates the shared hand library. Only
# swap presentation for this synchronous check. Do not advance the motor.
func check_previous_body(combat:Node,addon:RefCounted)->void:
	var c:Node3D=game.character_driver
	var current:Node3D=c.body
	if current.survivor_library==addon.PREVIOUS_BODY or not ResourceLoader.exists(addon.PREVIOUS_BODY):return
	var previous:=current.get_script().new() as Node3D
	previous.survivor_library=addon.PREVIOUS_BODY
	c.add_child(previous)
	previous.construct()
	if not check(previous.use_survivor(true),"shipped Survivor meshes"):
		previous.free()
		return
	previous.first_person(true)
	addon.withdraw()
	game.first_person_view.bind_character(null)
	c.body=previous
	game.first_person_view.bind_character(c)
	addon.sync()
	check(combat.mounted_weapon() and game.first_person_view.parts._replacement==addon.view,"previous body uses the same VORAN pair")
	if addon.view:
		addon.view._process(.4)
		check(addon.view.rifle_action("HipFire"),"previous body uses the same motion")
	addon.withdraw()
	check(game.first_person_view.parts==null and previous.parts.HandR.layers!=0,"previous arms restored")
	c.body=current
	previous.free()
	game.first_person_view.bind_character(c)
	addon.sync()

# Repeat with the ordinary physics and presentation clocks. Neither the
# animation nor the combat timer is manually advanced during this interval.
func live_actions(combat:Node,addon:RefCounted)->void:
	var item:int=game.equipped_tool
	var capacity:=30 if item==8 else 15
	var reserve:int=combat.rounds_in_bag(item)
	var shots:int=combat.shots
	var flashes:int=addon.view.flash.bursts
	var state:RefCounted=combat.state
	var rounds:int=state.get_rounds(item)
	game.player_view.set_process(true)
	game.player_view.set_physics_process(true)
	combat.set_physics_process(true)
	for tick in 32:
		game.app_focused=true
		await physics_frame
	if not check(combat.mounted_weapon() and addon.view.is_processing() and addon.view.action_remaining<=0.,"live draw completes"):return
	button(MOUSE_BUTTON_LEFT,true)
	for tick in 34:
		game.app_focused=true
		await physics_frame
	button(MOUSE_BUTTON_LEFT,false)
	var accepted:int=combat.shots-shots
	var minimum:=5 if item==8 else 2
	check(accepted>=minimum and accepted<=minimum+1 and state.get_rounds(item)==rounds-accepted and addon.view.flash.bursts-flashes==accepted,"held fire and matching debit")
	key(KEY_R)
	check(addon.view.reloading and combat.reload_slot>=0,"live reload starts")
	var deadline:=Time.get_ticks_msec()+12000
	while combat.reload_slot>=0 and Time.get_ticks_msec()<deadline:
		game.app_focused=true
		await process_frame
	check(combat.shots-shots==accepted and combat.reload_slot<0 and state.get_rounds(item)==capacity and combat.rounds_in_bag(item)==reserve-(capacity-rounds+accepted),"live reload finishes once")
	print("WEAPON live shots=",accepted," loaded=",state.get_rounds(item)," reserve_spent=",reserve-combat.rounds_in_bag(item))

func profile(actor:Node)->void:
	var combat:Node=game.combat
	var state:RefCounted=combat.state
	var viewport:=root.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(viewport,true)
	while state.get_rounds(9)>0:state.take_round(9)
	state.load_rounds(15,9)
	actor.handgun_empty=false
	for i in 90:actor._process(DT)
	var ticks:=0
	var draws:=0
	var shots:=0
	var loads:=0
	var cpu:=0
	var gpu:=0.
	var render_cpu:=0.
	var mem:=OS.get_static_memory_usage()
	var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
	var peak:=mem
	for n in 360:
		game.app_focused=true
		actor.rifle_aiming=n>=30 and n<90
		if n in [15,52,79]:
			combat.timer+=1.
			if combat.fire():shots+=1
		if n==110 and combat.reload():loads+=1
		var start:=Time.get_ticks_usec()
		actor._process(DT)
		cpu+=Time.get_ticks_usec()-start
		ticks+=1
		if n%3==0:
			await RenderingServer.frame_post_draw
			draws+=1
			peak=maxi(peak,OS.get_static_memory_usage())
			gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
			render_cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	print("METRIC ticks=",ticks," draws=",draws," shots=",shots," reloads=",loads," loaded=",state.get_rounds(9)," cpu_us=",cpu," gpu_ms=",gpu," render_cpu_ms=",render_cpu," peak_extra=",peak-mem," objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
	check(shots==3 and loads==1 and state.get_rounds(9)==15,"matched actions")
	RenderingServer.viewport_set_measure_render_time(viewport,false)

func compare()->void:
	await compare_weapon(9)

func compare_weapon(item:int,controls_only:=false)->void:
	var combat:Node=game.combat
	var addon:RefCounted=combat.weapon_addon
	var pass_view:Node=game.first_person_view
	pass_view.set_shadows_enabled(true,false)
	var sequence:=["original","original"] if controls_only else ["original","original","lab","original","lab"]
	var fire_ticks:=[15,52,79] if item==9 else [15,52,58,64,70,76]
	for id:String in sequence:
		if not check(select_survivor() if id=="lab" else game.player_view.switch_view(id,false)==OK,"load "+id):return
		game.app_focused=true
		game.player_view.set_process(false)
		game.player_view.set_physics_process(false)
		game.tool_view.human.set_process(false)
		game.player_view._physics_process(DT)
		game.player_view.update(DT)
		addon.sync()
		var actor:Node=combat.weapon_view()
		actor.set_process(false)
		actor.rifle_aiming=false
		actor.handgun_empty=false
		for i in 90:actor._process(DT)
		for i in 16:await RenderingServer.frame_post_draw
		if not check(pass_view.overlay_active and actor.current==item and combat.mounted_weapon()==(id=="lab"),"active foreground "+id):return
		# The same protected hand pass with a matching scene and resolution.
		# Exclude the world's separate shadows and changing terrain from the GPU counter.
		var target:RID=pass_view.viewport.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(target,true)
		var total:=0
		var issued:=0
		var gpu:=0.
		var render_time:=0.
		var draws:=0
		var primitives:=0
		var bytes:=OS.get_static_memory_usage()
		var objects:=Performance.get_monitor(Performance.OBJECT_COUNT)
		var peak:=bytes
		var items:=0
		for n in 360:
			actor.rifle_aiming=n>=30 and n<90
			if n in fire_ticks:
				if actor.rifle_action("Fire" if actor.rifle_aiming else "HipFire"):
					issued+=1
					if item==9:actor.flash_handgun()
			if n==110:check(actor.rifle_action("Reload"),"reload "+id)
			var start:=Time.get_ticks_usec()
			actor._process(DT)
			total+=Time.get_ticks_usec()-start
			if n%3==0:
				await RenderingServer.frame_post_draw
				draws+=1
				peak=maxi(peak,OS.get_static_memory_usage())
				gpu+=RenderingServer.viewport_get_measured_render_time_gpu(target)
				render_time+=RenderingServer.viewport_get_measured_render_time_cpu(target)
				primitives+=pass_view.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME)
				items+=pass_view.viewport.get_render_info(Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)
		RenderingServer.viewport_set_measure_render_time(target,false)
		check(issued==fire_ticks.size() and actor.action_remaining<.001 and primitives>0 and gpu>0.,"complete measured pass "+id)
		print("METRIC ",id," cpu_us=",total," gpu_ms=",gpu," render_ms=",render_time," frames=",draws," shots=",issued," draws=",items," triangles=",primitives," peak_extra=",peak-bytes," objects_delta=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
