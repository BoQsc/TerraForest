# SPDX-License-Identifier: 0BSD
# Protected temporary gameplay check. All clicks stay in this SceneTree.
extends SceneTree

const DT:=1./60.
const WORLD:="res://demo/world.tscn"
const FRAMES:="res://.build/world-hands/"
var game:Node
var failures:=0
var checks:=0
var blocked:=false
var receipt:=""
var folder:=""
var written:=0
var contacts:=0
var results:=0
var saved_mouse:int
var cost:RefCounted
var args:=OS.get_cmdline_user_args()

func _initialize()->void:
	run.call_deferred()

func check(ok:bool,label:String)->bool:
	checks+=1
	if not ok:
		failures+=1
		print("FAIL ",label)
	return ok

# A uniform 50 ms loop from the 60 Hz replay. Encode the actual isolated
# viewport in memory, including the game HUD. No intermediate frame files.
var clip:=PackedByteArray()
var frames:=0
const HARVEST_SIZE:=Vector2i(832,468)
const SUPPLY_SIZE:=Vector2i(640,360)

func chunk(tag:String,payload:PackedByteArray)->void:
	var head:=tag.to_ascii_buffer()
	head.resize(8)
	head.encode_u32(4,payload.size())
	clip.append_array(head)
	clip.append_array(payload)
	if payload.size()%2:clip.append(0)

func film()->void:
	var supplies:bool="--yard-only" in args
	var size:=SUPPLY_SIZE if supplies else HARVEST_SIZE
	if frames==0:
		clip="RIFF    WEBP".to_ascii_buffer()
		var header:=PackedByteArray()
		header.resize(10)
		header[0]=2
		header.encode_u16(4,size.x-1)
		header.encode_u16(7,size.y-1)
		chunk("VP8X",header)
		chunk("ANIM",PackedByteArray([0,0,0,255,0,0]))
	var img:=root.get_texture().get_image()
	img.resize(size.x,size.y,Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	var part:=img.save_webp_to_buffer(true,.48 if supplies else .69)
	if not check(part.slice(12,16).get_string_from_ascii()=="VP8 ","opaque frame"):return
	var frame:=PackedByteArray()
	frame.resize(16)
	frame.encode_u16(6,size.x-1)
	frame.encode_u16(9,size.y-1)
	frame.encode_u16(12,50)
	frame[15]=2
	frame.append_array(part.slice(12))
	chunk("ANMF",frame)
	frames+=1

func save_clip(label:String,expected:int)->void:
	written+=clip.size()
	if not check(frames==expected and written<=capture_limit(),"movie duration and study budget"):return
	clip.encode_u32(4,clip.size()-8)
	var out:=FileAccess.open(folder.path_join(label+".webp"),FileAccess.WRITE)
	check(out!=null and out.store_buffer(clip),"save "+label)
	print("WORLD_CLIP ",label," frames=",frames," ms=",50*frames," bytes=",clip.size())

func capture_limit()->int:
	if "--grip-review" in args and "--yard-only" in args:return (6 if "--addon-defaults" in args else 12)*1024*1024
	if "--rest-grip" in args and "--yard-only" in args and "--grip-movie" not in args:return 2*1024*1024
	if "--clearance-only" in args or ("--supply-grip" in args and "--grip-movie" not in args):return 1024*1024
	return (4 if "--yard-only" in args else 6)*1024*1024

func shot(label:String)->void:
	if folder.is_empty():return
	if "--tree-only" in args and label not in ["lab-hit","lab-felled"]:return
	var grip:bool="--supply-grip" in args and "--items-only" in args
	if grip and "--bread-grip" in args:
		if label not in ["lab-held-218","lab-use-218"]:return
	elif grip:
		if label not in ["held-219","pinch-219","using-219","after-219"]:return
	elif "--items-only" in args and (label.begins_with("original-") or label in ["held-215","held-216","held-219","held-229"]):return
	var img:=root.get_texture().get_image()
	var wide:=960 if "--items-only" in args or "--traversal-only" in args or "--yard-only" in args or "--clearance-only" in args else 1440
	if grip and label=="after-219":wide=1440
	if grip and "--bread-grip" in args:wide=1920 if label=="lab-held-218" else 1440
	if img.get_width()>wide:img.resize(wide,roundi(wide*9./16.),Image.INTERPOLATE_LANCZOS)
	var image:=img.save_webp_to_buffer(true,.78 if "--clearance-only" in args else .88)
	written+=image.size()
	if not check(written<=capture_limit(),"capture budget"):return
	var out:=FileAccess.open(folder.path_join(label+".webp"),FileAccess.WRITE)
	check(out!=null and out.store_buffer(image),"capture "+label)

func amount(item:int)->int:
	var count:=0
	for slot:Dictionary in game.player_hud.inventory.snapshot().slots:
		if slot.item==item:count+=slot.count
	return count

func wear()->int:
	var hud=game.player_hud
	return hud.inventory.snapshot().slots[hud.active_slot].wear if hud.active_slot>=0 else 0

func equip(item:int)->bool:
	var hud=game.player_hud
	if not hud.equip_item(item):
		if not hud.inventory.grant(item,1,hud.inventory.get_revision()).ok or not hud.equip_item(item):return false
	# The equipment signal calls refresh_processing(). Disable automatic
	# presentation again so the fixed replay never advances twice per draw.
	game.player_view.set_process(false)
	return game.equipped_tool==item

func click(button:=MOUSE_BUTTON_LEFT)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	game._unhandled_input(event)
	event.pressed=false
	game._unhandled_input(event)

func orient(at:Vector3,target:Vector3)->void:
	var direction:=(target-at).normalized()
	game.yaw=atan2(-direction.x,-direction.z)
	game.pitch=asin(direction.y)
	game.player.global_position=at-Vector3.UP*game.camera.position.y
	game.player.rotation.y=game.yaw
	game.camera.rotation=Vector3(game.pitch,0,0)
	game.player.velocity=Vector3.ZERO

func tick(dt:=DT)->void:
	if game.character_driver:
		game.player_view._physics_process(dt)
		game.character_driver.present(1.,dt)
	else:
		game.tool_view._process(dt)
		game.tool_view.human._process(dt)

func check_defaults(c:Node)->void:
	var expected:String=c.body.STUDY if "--lab-study-survivor" in args else c.body.CURRENT
	check(c.body.survivor_library==expected and c.body.study_gait and c.body.traversal!=null and c.body.crouch_pose!=null,"survivor source and motion")
	# Compare the actual palms. Metadata keys vary across rig revisions.
	# A fresh world may already have the pick mounted. The paired grip
	# temporarily borrows rest.left and keeps the relaxed mesh in _open.
	var pair=c.action_presenter().pair
	var relaxed:Mesh=pair._open if pair and pair.mounted else c.study_hands.rest.left
	var left:PackedVector3Array=relaxed.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	var right:PackedVector3Array=c.study_hands.current.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	check(left.size()>0 and left==Transform3D.FLIP_X*right,"paired 05B hands")
	check(c.study_hands.HandStandard.fitted,"fitted carries")
	# Production embeds the lower-body shader. Only historical study
	# meshes use the live material override.
	var cloth:ShaderMaterial=c.body.parts.Pelvis.get_active_material(0)
	check(c.body._view_sleeve and cloth!=null and cloth.shader!=null and "left_calf" in cloth.shader.code
		and c.action_presenter()!=null,"runtime shaders and gestures")

func mount(id:String)->bool:
	if not check(game.player_view.switch_view(id,false)==OK,"mount "+id):return false
	game._sync_tool_visibility()
	game.tool_view.human.set_process(false)
	game.tool_view.set_process(false)
	game.player_view.set_process(false)
	game.player_view.set_physics_process(false)
	if id=="lab":
		var c=game.character_driver
		if not check(c!=null and c.survivor and c.body.human and c.study_hands!=null,"lab selects 05B in the world"):return false
		if "--addon-defaults" in args:
			check_defaults(c)
		c.hands=true
		c.third=false
		c.reset_pose()
		check(not game.tool_view.is_visible_in_tree() and not game.tool_view.can_process(),"old rig stays disabled")
	else:
		check(game.character_driver==null and game.tool_view.is_visible_in_tree(),"original visible")
	for i in 45:tick()
	return true

func live_tree()->Dictionary:
	var eco=game.ecosystem
	var vegetation=game.vegetation
	var near:Vector3=game.player.position
	var ids:Array=vegetation.renderer.roots.keys()
	ids.sort()
	for id:int in ids:
		var owner:int=(id-1)/(eco.GRID*eco.GRID)
		var key:=Vector2i(owner%32,owner/32)
		if not eco._samples.has(key) or not eco._samples[key].active.has(id) or eco._pending_cells.has(key) or eco._resample.has(key) or eco._reconcile.has(key):continue
		var point:Vector3=vegetation.renderer.roots[id].t.origin
		if point.distance_squared_to(near)>60.*60.:continue
		for offset:Vector3 in [Vector3.BACK,Vector3.RIGHT,Vector3.FORWARD,Vector3.LEFT]:
			var aim:=point+Vector3.UP*1.36
			orient(aim+offset*2.0+Vector3.UP*.32,aim)
			var hit:Dictionary=game.world_attack.target()
			if hit.get("kind")=="tree" and hit.id==id:return hit
	return {}

func test_tree(id:String)->void:
	if not mount(id) or not check(equip(2),"equipped actual hatchet"):return
	var lab:=id=="lab"
	var reject:=lab and blocked
	var attack=game.world_attack
	var two_handed:bool=lab and not reject and game.character_driver.two_handed_axe
	var impact:=40 if two_handed else (27 if lab and not reject else 34)
	var length:=90 if two_handed else (72 if lab and not reject else 70)
	var tree:=live_tree()
	if not check(not tree.is_empty(),"resident natural trunk on the eye ray "+id):
		print("WORLD roots=",game.vegetation.renderer.roots.size()," position=",game.player.position)
		return
	for i in 50:tick()
	if lab:
		check(game.character_driver.body.gripping and game.character_driver.held_item==2,"05B grip")
		check(game.character_driver.view.global_position.distance_to(game.camera.global_position)<.005,"eyes match the gameplay query")
	var start:=amount(102)
	var used:=wear()
	var hits:=contacts
	var impacts:=results
	var click_count:=0
	var motion:=0.
	var before:Vector3
	if lab:before=game.character_driver.body.parts.HandR.position
	for i in 5:await RenderingServer.frame_post_draw
	shot(id+"-ready")
	cost.start_cost()
	for swing in 3:
		# Wall-time debounce is independent of the animation clock.
		attack.next_attack=0
		game.app_focused=true
		cost.begin_tick()
		click()
		cost.end_tick()
		var accepted:bool=not attack.pending.is_empty()
		if accepted:click_count+=1
		check(accepted!=reject,"press admission "+id+" "+str(swing))
		var serial:int=attack.sequence
		var pre:=amount(102)
		check(not game.player_view.is_processing(),"manual presentation clock")
		for frame in range(1,length+1):
			game.app_focused=true
			cost.begin_tick()
			tick()
			cost.end_tick()
			if lab:motion=maxf(motion,before.distance_to(game.character_driver.body.parts.HandR.position))
			if frame==impact-1:check(amount(102)==pre and contacts==hits+swing*int(not reject),"no early wood or contact")
			if frame==impact:
				check(contacts==hits+(swing+1)*int(not reject),"contact timed to the hatchet")
				var earned:=amount(102)
				attack.resolve_contact(serial)
				check(amount(102)==earned,"no duplicate reward")
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if lab and not folder.is_empty() and "--tree-only" in args and (swing*length+frame)%3==1:film()
			if frame==impact and swing==0:shot(id+"-hit")
			if frame==16 and swing==0:shot(id+"-windup")
		check(attack.pending.is_empty(),"recovered")
		check(amount(102)-start==(0 if reject else [1,2,8][swing]),"wood payout "+id+" "+str(swing))
		if swing<2:check(attack.durability.damage(tree.key,tree.health)==(0 if reject else (swing+1)*30),"persistent tree damage")
	cost.log_cost("WORLD_COST "+id)
	check(game.ecosystem.harvest_state.contains(tree.id)!=reject,"real tree harvest record")
	check(game.vegetation.has_root(tree.id)==reject,"real root removal")
	check(wear()-used==3*int(not reject) and results-impacts==3*int(not reject),"one tool wear and impact per accepted hit")
	if lab:check((motion>.10)!=reject,"visible hand motion "+str(motion))
	print("WORLD_TREE ",id," id=",tree.id," presses=",click_count," contacts=",contacts-hits," hits=",results-impacts,
		" wood=",amount(102)-start," wear=",wear()-used," felled=",game.ecosystem.harvest_state.contains(tree.id)," motion=",motion)
	shot(id+"-felled")
	if lab and not folder.is_empty() and "--tree-only" in args:save_clip("harvest",length)

func hold_button(down:bool)->void:
	var button:=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=down
	button.button_mask=MOUSE_BUTTON_MASK_LEFT if down else 0
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	check(Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)==down,"in-engine hold state")

# One press through the real world physics loop. Release during the final
# swing, then wait through another full recovery to detect buffered repeats.
func sustained_use(item:int, count:int, origin:Vector3)->void:
	if not check(equip(item),"held tool"):return
	var attack=game.world_attack
	var tree:Dictionary={}
	game.player.global_position=origin
	if item==2:
		tree=live_tree()
		if not check(not tree.is_empty(),"hold on a resident trunk"):return
	else:
		orient(origin+Vector3.UP*1.64,origin+Vector3.FORWARD*.94)
	settle()
	if not check(attack.target().get("kind")==("tree" if item==2 else "terrain"),"aim before hold"):return
	var used:=wear()
	var reward:=amount(102)
	var rev:int=game.terrain.native_revision
	var first:int=attack.sequence
	var hits:=results
	var events:=contacts
	var at:Transform3D=game.player.global_transform
	var camera:Transform3D=game.camera.transform
	attack.next_attack=0
	game.app_focused=true
	hold_button(true)
	check(attack.sequence==first+1,"one press starts one swing")
	var released:=false
	var ticks:=0
	var last_draw:=Engine.get_frames_drawn()
	cost.start_cost()
	var window:=120 if item==5 else 90
	for frame in (count+1)*window:
		# The world package clock rejects calls outside a physics frame.
		await physics_frame
		game.app_focused=true
		# Keep the original aim while the real terrain below it is excavated.
		game.player.global_transform=at
		game.player.velocity=Vector3.ZERO
		game.camera.transform=camera
		game.physics_cpu_ms=-1.
		cost.begin_tick()
		game._physics_process(DT)
		tick()
		cost.end_tick()
		ticks+=int(game.physics_cpu_ms>=0.)
		if not released and (attack.sequence>=first+count or frame==count*window):
			hold_button(false)
			released=true
		if Engine.get_frames_drawn()!=last_draw:
			last_draw=Engine.get_frames_drawn()
			cost.sample_draw()
	check(ticks==(count+1)*window,"world processed every held input tick")
	cost.log_cost("WORLD_HELD_COST "+str(item))
	print("WORLD_HELD tool=",item," ticks=",ticks," starts=",attack.sequence-first," contacts=",contacts-events,
		" hits=",results-hits," wear=",wear()-used," wood=",amount(102)-reward," edits=",game.terrain.native_revision-rev)
	check(attack.sequence-first==count and contacts-events==count and attack.pending.is_empty() and not attack.queued_click,"hold repeats and release stops tool "+str(item))
	check(results-hits==count and wear()-used==count,"one impact and wear per held swing "+str(item))
	if item==2:
		check(game.ecosystem.harvest_state.contains(tree.id) and amount(102)-reward==8,"one hold fells a tree")
	else:
		check(game.terrain.native_revision-rev>=count and not game.has_waiting_mining_strike(),"held shovel commits both edits")

func settle(count:=40)->void:
	game.app_focused=true
	game.player_view.set_process(false)
	for i in count:tick()

func act(label:String,button:=MOUSE_BUTTON_LEFT,expected:=true)->void:
	var attack=game.world_attack
	attack.next_attack=0
	var count:=contacts
	var before:=results
	click(button)
	var profile:Dictionary=game.tool_view.attack_profile()
	if not check(not attack.pending.is_empty() and not profile.is_empty(),label+" starts"):return
	var serial:int=attack.sequence
	var limit:=ceili(profile.contact*60.-.00001)
	for i in range(1,limit):
		tick()
	check(contacts==count,label+" windup")
	tick()
	check(contacts==count+1 and results==before+int(expected),label+" resolves once")
	attack.resolve_contact(serial)
	check(results==before+int(expected),label+" resists duplicate contact")
	if not folder.is_empty():
		await RenderingServer.frame_post_draw
		shot(label)
	settle(ceili((profile.duration-profile.contact)*60.)+1)
	check(attack.pending.is_empty() and not game.tool_view.presenter.active,label+" recovers")

func controls(target:Vector3)->void:
	var attack=game.world_attack
	var hud=game.player_hud
	var c=game.character_driver
	var before:=wear()
	var hits:=results
	attack.next_attack=0
	click()
	tick(.12)
	game.pitch=.85
	game.camera.rotation.x=.85
	tick(1.5)
	check(attack.pending.is_empty() and results==hits and wear()==before,"long frame aimed away misses")
	orient(target+Vector3.BACK*2.,target)
	settle()
	attack.next_attack=0
	click()
	tick(.09)
	game.app_focused=false
	tick(1.)
	check(attack.pending.is_empty() and results==hits and wear()==before,"focus loss before contact")
	game.app_focused=true
	attack.next_attack=0
	click()
	tick(.04)
	check(not attack.pending.is_empty(),"active before changing slot")
	hud.equip_item(1)
	check(attack.pending.is_empty() and results==hits,"slot change before contact")
	settle()
	attack.next_attack=0
	click()
	tick(.04)
	check(not attack.pending.is_empty(),"active before opening menu")
	game.session_menu.set_open(true)
	tick(.9)
	check(attack.pending.is_empty() and results==hits,"menu cancels windup")
	game.session_menu.set_open(false)
	game.app_focused=true
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	settle()
	attack.next_attack=0
	click()
	tick(.08)
	check(not attack.pending.is_empty(),"windup before changing player")
	check(mount("original") and attack.pending.is_empty() and game.tool_view.presenter==null,"view switch cancels before contact")
	check(game.tool_view.current==game.equipped_tool and game.tool_view.human.current==game.equipped_tool,"old rig resumes on the right slot")
	check(mount("lab") and hits==results,"no stale contact on remount")

func automatic_hit(target:Vector3)->void:
	var c=game.character_driver
	var attack=game.world_attack
	if not check(equip(2),"select axe before automatic replay"):return
	orient(target+Vector3.BACK*2.,target)
	c.hands=false
	settle(60)
	check(c.body.reach<.001,"hands lowered before click")
	var used:=wear()
	var hits:=results
	var count:=contacts
	game.player_view.set_physics_process(true)
	game.player_view.set_process(true)
	attack.next_attack=0
	var button:=InputEventMouseButton.new()
	button.button_index=MOUSE_BUTTON_LEFT
	button.pressed=true
	root.push_input(button)
	button.pressed=false
	root.push_input(button)
	check(not attack.pending.is_empty(),"viewport routes left click to a visible implement")
	var frames:=0
	var raised:=false
	var visible_contact:=false
	var timeout:=Time.get_ticks_msec()+9000
	while not attack.pending.is_empty() and Time.get_ticks_msec()<timeout:
		game.app_focused=true
		await process_frame
		frames+=1
		if contacts==count and c.body.reach>.99:raised=true
		if contacts>count and c.body.reach>.99:visible_contact=true
	game.player_view.set_process(false)
	game.player_view.set_physics_process(false)
	check(raised and visible_contact and results==hits+1 and contacts==count+1,"automatic lift, visible swing and single impact")
	check(wear()==used+1 and attack.pending.is_empty(),"automatic recovery with one wear")
	settle(48)
	check(not c.hands and c.body.reach<.001,"lowered preference restored")
	print("WORLD_AUTO frames=",frames," hits=",results-hits," raised=",raised," contact=",visible_contact," wear=",wear()-used)
	c.hands=true
	settle()

# Verify every visible surface, including changing hand skins, pages, water
# and tool attachments. The shared mesh stays available as a world pickup.
func check_foreground(c:Node,label:String,owned_layer:=false)->void:
	var nodes:Array=c.first_person_parts()
	for part:Node in c.first_person_parts():
		nodes.append_array(part.find_children("*","MeshInstance3D",true,false))
	var count:=0
	var missing:PackedStringArray=[]
	for node:MeshInstance3D in nodes:
		if node.mesh==null or not node.is_visible_in_tree():continue
		if owned_layer and node.layers!=1<<19:missing.append(str(node.name)+" layer")
		for i in node.mesh.get_surface_count():
			count+=1
			var mat:=node.get_active_material(i)
			var original:=node.mesh.surface_get_material(i)
			if mat is BaseMaterial3D:
				if mat==original or not mat.use_z_clip_scale or not is_equal_approx(mat.z_clip_scale,.01):
					missing.append(str(node.name)+" material "+str(i))
			elif mat is ShaderMaterial:
				var scale:Variant=node.get_instance_shader_parameter("first_person_depth_scale")
				if not scale is float or not is_equal_approx(scale,.01):missing.append(str(node.name)+" shader "+str(i))
			else:missing.append(str(node.name)+" no surface "+str(i))
	check(count>0 and missing.is_empty(),"foreground "+label+" "+str(missing))
	check(c.body.parts.Torso.sorting_offset==0 and c.body.parts.Pelvis.sorting_offset==0,"normal torso depth "+label)

# The swing must play unchanged even when its blade is inside the block.
# Compare the entire camera-relative path, including recovery, at six ranges.
func test_clearance(origin:Vector3)->void:
	if not mount("lab"):return
	var cell:=Vector3i(origin.floor())+Vector3i(0,9,0)
	var target:=Vector3(cell)+Vector3.ONE*.5
	var blocks=game.structures.blocks
	if not check(blocks.set_cells(PackedInt32Array([cell.x,cell.y,cell.z,65])),"near concrete target"):return
	blocks.set_focus(target)
	var c=game.character_driver
	var actions=game.tool_view.presenter
	var comparing:bool="--pose-control" in args
	game.first_person_view.set_enabled(not comparing,false)
	var touched:=0
	var held:=0
	var signatures:=[0,0]
	var compared:=0
	var worst:=0.
	orient(target+Vector3.BACK*2.,target)
	for i in 8:await physics_frame
	for item in [2,1,3,4,5,6]:
		if not check(equip(item),"near tool "+str(item)):return
		settle(55)
		if not comparing:
			await RenderingServer.frame_post_draw
			check_foreground(c,"tool "+str(item),true)
		var tool:MeshInstance3D=c.held_visual
		var socket:=tool.transform
		var reference:Array[Transform3D]=[]
		var differences:=0
		var points:=PackedVector3Array()
		if item==2:
			for surface in tool.mesh.get_surface_count():
				points.append_array(tool.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX])
		for distance:float in [.365,.46,.56,.67,.78,1.1]:
			var live:bool=item==2 and (distance==.365 or distance==1.1)
			orient(target+Vector3.BACK*(.5+distance),target)
			c.reset_pose()
			settle(54)
			var origin_eye:Transform3D=c.view.global_transform
			var profile:Dictionary=actions.profile(item)
			var total:=contacts
			var before:=wear()
			var steps:=0
			var changed:=false
			var recovery:=0
			if live:
				for i in 4:await RenderingServer.frame_post_draw
				game.world_attack.next_attack=0
				click()
				cost.start_cost()
			else:actions.strike(-1,item)
			if not check(actions.active and c.body.reach>.999,"fully raised swing at "+str(distance)):return
			while (actions.active or recovery<14) and steps<ceili(profile.duration*60.)+20:
				if not actions.active:recovery+=1
				if live:cost.begin_tick()
				tick()
				if live:cost.end_tick()
				# Compare stone against stone. A miss has a different recovery.
				elif item==2 and steps+1==roundi(profile.contact*60.):
					actions.impact(-1,"block","stone")
				var relative:Transform3D=c.view.transform.affine_inverse()*c.body.transform
				var index:=steps*4
				for part:String in ["UpperArmR","ForearmR","HandR"]:
					var pose:Transform3D=relative*c.body.parts[part].transform
					if distance==.365:reference.append(pose)
					elif index>=reference.size() or not pose.is_equal_approx(reference[index]):differences+=1
					index+=1
				var held_pose:Transform3D=relative*c.body.parts.HandR.transform*tool.transform
				if distance==.365:reference.append(held_pose)
				elif index>=reference.size() or not held_pose.is_equal_approx(reference[index]):differences+=1
				steps+=1
				if live:
					var idx:=int(distance>1.)
					signatures[idx]=hash(Vector2i(signatures[idx],hash(held_pose)))
					await RenderingServer.frame_post_draw
					cost.sample_draw()
					if steps==45:
						for p in points:worst=maxf(worst,-(held_pose*p).z-distance)
						shot("wall-contact" if distance<1. else "air-contact")
					if distance<1. and steps==roundi(profile.contact*60.):shot("wall-hit")
				var sliding:bool=actions.pair!=null
				changed=changed or (not sliding and not socket.is_equal_approx(tool.transform)) or not c.view.global_transform.is_equal_approx(origin_eye)
			if live:
				cost.log_cost("WORLD_CLEARANCE_COST "+str(distance))
				check(contacts==total+1 and wear()==before+1,"one live contact with exact wear")
				touched+=contacts-total
			else:held+=1
			check(not actions.active and not changed,"fixed aim and rigid attachments for "+str(item))
			check(reference.size()==steps*4,"identical swing duration "+str(item))
			if distance!=.365:compared+=steps
		check(differences==0,"camera-local path differs for tool "+str(item)+" on "+str(differences)+" samples")
	print("WORLD_CLEARANCE control=",comparing," contacts=",touched," dry=",held," through_mm=",worst*1000.," signatures=",signatures," compared_frames=",compared)
	check(touched==2 and held==34 and worst>.05,"real blade crosses concrete, two live and 34 dry swings")
	check(signatures[0]==signatures[1],"hatchet frames match exactly near and far")
	if not comparing:await test_visibility(target)

# Inspect the actual rasterized blade at the same frozen pose, with the
# concrete block still present. No screenshots are needed for this assertion.
func blade_region()->Image:
	for i in 3:await RenderingServer.frame_post_draw
	var img:=root.get_texture().get_image()
	img.resize(480,270,Image.INTERPOLATE_BILINEAR)
	return img.get_region(Rect2i(190,54,132,88))

func visible_pixels(hidden:Image,visible:Image)->int:
	var count:=0
	for y in hidden.get_height():
		for x in hidden.get_width():
			var d:=hidden.get_pixel(x,y)-visible.get_pixel(x,y)
			if maxf(absf(d.r),maxf(absf(d.g),absf(d.b)))>.12:count+=1
	return count

# Measure the real game callback separately from the arm-only yard binding.
# Keep the world and pose still, then collect normal draws outside the loop.
func sample_host_foreground(pass_3d:Node,tool:MeshInstance3D)->void:
	var fixed:=tool.global_transform
	for warm in 6:await RenderingServer.frame_post_draw
	for batch in 8:
		var nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var resources:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		cost.start_cost()
		cost.begin_tick()
		for i in 2048:pass_3d.update()
		cost.end_tick()
		var retained:=OS.get_static_memory_usage()-int(cost.mem)
		check(nodes==int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) and resources==int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT)),"stable foreground callback objects")
		for i in 2:await RenderingServer.frame_post_draw
		for i in 12:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
		check(pass_3d.active and not pass_3d.overlay_active and fixed==tool.global_transform,"one world view, same frozen strike")
		cost.log_cost("WORLD_HOST_COST "+str(batch)+" count=2048 warm_retained="+str(retained))

func test_visibility(target:Vector3)->void:
	var c=game.character_driver
	var pass_3d=game.first_person_view
	if not check(equip(2),"blade for depth check"):return
	orient(target+Vector3.BACK*.865,target)
	c.reset_pose()
	settle(54)
	var tool:MeshInstance3D=c.held_visual
	var hand:MeshInstance3D=c.body.parts.HandR
	var mask:int=c.view.cull_mask
	var pose=game.tool_view.presenter
	if not check(pose.strike(0,2),"dry visibility stroke"):return
	settle(roundi(pose.profile(2).contact*60.))
	var fixed:=tool.global_transform
	var options=game.session_menu
	check(options.first_person_toggle.visible and options.first_person_shadows_toggle.visible and not options.overview_toggle.visible,"study has only the shared view controls")
	options.first_person_toggle.button_pressed=false
	check(not pass_3d.active and options.first_person_shadows_toggle.disabled,"turning off protection in Player disables dependent option")
	var layer:=tool.layers
	var hand_layer:=hand.layers
	tool.hide()
	var hidden:=await blade_region()
	tool.show()
	var plain:=visible_pixels(hidden,await blade_region())
	shot("depth-off")
	options.first_person_toggle.button_pressed=true
	var visible:=visible_pixels(hidden,await blade_region())
	shot("depth-on")
	check(pass_3d.active and pass_3d.parts and pass_3d.parts.depth.active and not pass_3d.meshes.active,"separate arm roots own first-person protection")
	check(pass_3d.viewport.render_target_update_mode==SubViewport.UPDATE_DISABLED,"no second render in normal mode")
	check(is_equal_approx(hand.get_instance_shader_parameter("first_person_depth_scale"),.01),"grip receives foreground depth")
	check(visible>plain+300,"protected blade visible in front of concrete")
	if folder.is_empty():await sample_host_foreground(pass_3d,tool)
	var idle_fov:float=c.view.fov-1.
	pass_3d.camera.fov=idle_fov
	pass_3d.update()
	check(is_equal_approx(pass_3d.camera.fov,idle_fov),"idle study shadow camera needs no lens update")
	options.first_person_shadows_toggle.button_pressed=true
	# Lighting and world streaming can change during timing batches. Give
	# the detailed mode its own hidden-tool frame in the same camera pass.
	tool.hide()
	var hidden_detail:=await blade_region()
	tool.show()
	var detailed:=visible_pixels(hidden_detail,await blade_region())
	shot("depth-detailed")
	print("WORLD_BLADE unprotected=",plain," normal=",visible," detailed=",detailed)
	check(pass_3d.overlay_active and pass_3d.camera.global_transform.is_equal_approx(c.view.global_transform) and pass_3d.camera.fov==c.view.fov,"optional detailed camera follows the mounted eye")
	check((tool.layers&c.view.cull_mask)==0 and tool.layers==pass_3d.camera.cull_mask and hand.layers==tool.layers,"only the foreground camera draws the equipped hand")
	check(detailed>plain+300 and fixed==tool.global_transform,"detailed mode also shows the same blade")
	print("WORLD_FRONT plain=",plain," normal=",visible," detailed=",detailed," frozen=",fixed==tool.global_transform)
	settle(40)
	c.third=true
	c.reset_pose()
	settle(40)
	for i in 2:await RenderingServer.frame_post_draw
	check(not pass_3d.active and not pass_3d.overlay_active and c.view.cull_mask==mask,"third person uses normal world depth")
	check(tool.layers==layer and hand.layers==hand_layer and is_equal_approx(hand.get_instance_shader_parameter("first_person_depth_scale"),1.),"third person restores the hand and pickup")
	c.third=false
	c.reset_pose()
	settle(40)
	for i in 2:await RenderingServer.frame_post_draw
	check(pass_3d.overlay_active,"return to first person on detailed camera")
	check(c.change_model(false),"select the H01 reference")
	settle(30)
	for i in 2:await RenderingServer.frame_post_draw
	check(not pass_3d.active and not pass_3d.overlay_active and tool.layers==layer and hand.layers==hand_layer,"reference retains ordinary depth")
	check(c.change_model(true),"restore the study rig")
	settle(30)
	for i in 2:await RenderingServer.frame_post_draw
	check(pass_3d.overlay_active and hand.layers==tool.layers and hand.layers==pass_3d.camera.cull_mask,"new hand mesh protected after a model switch")
	if not mount("original"):return
	for i in 2:await RenderingServer.frame_post_draw
	check(pass_3d.parts==null and pass_3d.meshes.active and pass_3d.active,"handoff restores original protected arms")
	check(options.first_person_toggle.visible and options.overview_toggle.visible,"original camera controls return")
	options.first_person_shadows_toggle.button_pressed=false
	check(pass_3d.meshes.depth.active and not pass_3d.overlay_active,"original depth mode restored")

func test_door(origin:Vector3)->void:
	var doors=game.doors
	var batch:Node3D=doors.collection
	var p:=origin+Vector3(0.,10.,-9.)
	var id:=91005
	var row:=PackedFloat32Array([1,0,0,p.x,0,1,0,p.y,0,0,1,p.z])
	if not check(batch.upsert_instances(PackedInt64Array([id]),row),"install live hinged door"):return
	var target:=p+Vector3(.34,0.,0.)
	batch.set_collision_focus(target)
	orient(target+Vector3.BACK*2.,target)
	if not check(equip(2),"carry the axe to the door"):return
	for frame in 7:await physics_frame
	settle()
	var aim:Dictionary=game.world_interaction.hit(game)
	if not check(doors.aimed_id(aim)==id and not doors.state.is_open(id),"closed door under reticle"):return
	var c=game.character_driver
	var before:Vector3=c.body.parts.HandL.position
	var swings:=[0]
	# Count only the synchronous toggle of the closed door under the reticle.
	var opened:=func(entry:Dictionary,ids:PackedInt64Array):
		if entry.collection==batch and ids.has(id):swings[0]+=1
	doors.motion_changed.connect(opened)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_E
	key.pressed=true
	game._unhandled_input(key)
	doors.motion_changed.disconnect(opened)
	check(swings[0]==1 and game.tool_view.presenter.supplies.active,"E opens one door with a left hand reach")
	settle(15)
	var moved:=before.distance_to(c.body.parts.HandL.position)
	check(moved>.13 and c.held_item==2 and c.held_visual.visible,"interaction leaves the right hand occupied")
	if not folder.is_empty():
		await RenderingServer.frame_post_draw
		shot("door")
	settle()
	check(not game.tool_view.presenter.active,"door gesture returns to carry")
	print("WORLD_DOOR opening=",swings[0]," moved=",moved)

func exercise_tools(origin:Vector3)->void:
	var attack=game.world_attack
	var cell:=Vector3i(origin.floor())+Vector3i(0,9,0)
	var target:=Vector3(cell)+Vector3.ONE*.5
	var blocks:Node=game.structures.blocks
	var hud=game.player_hud
	if not check(blocks.set_cells(PackedInt32Array([cell.x,cell.y,cell.z,65])),"install concrete target"):return
	blocks.set_focus(target)
	orient(target+Vector3.BACK*2.35,target)
	for i in 6:await physics_frame
	settle()
	if not check(attack.target().get("cell")==cell,"real block under the crosshair"):return
	controls(target)
	if not check(equip(1),"equip pickaxe"):return
	settle()
	var key:String=attack.block_key(cell)
	var used:=wear()
	await act("pickaxe")
	check(attack.durability.damage(key,120)==30 and wear()==used+1,"concrete damage and pickaxe wear")
	check(equip(3),"equip hammer")
	settle()
	used=wear()
	await act("repair",MOUSE_BUTTON_RIGHT)
	check(attack.durability.damage(key,120)==5 and wear()==used+1,"hammer restores 25 health")
	var hand_slot:=-1
	for i in 10:
		if hud.inventory.snapshot().slots[i].count==0:
			hand_slot=i
			break
	if check(hand_slot>=0,"empty belt slot"):
		hud.equip(hand_slot)
		orient(target+Vector3.BACK*1.72,target)
		settle()
		await act("punch")
		check(attack.durability.damage(key,120)==10,"unarmed contact")
		orient(target+Vector3.BACK*2.25,target)
		settle()
		await act("out-of-reach",MOUSE_BUTTON_LEFT,false)
		check(attack.durability.damage(key,120)==10,"unarmed reach unchanged")
	check(equip(4),"equip assembly tool")
	settle()
	await act("assembly")
	check(equip(6),"torch from inventory")
	settle()
	await act("torch")
	await automatic_hit(target)
	var c=game.character_driver
	c.third=true
	c.reset_pose()
	settle(55)
	if not check(not c.body.local_view and c.view.current,"live chase camera"):return
	var damage:int=attack.durability.damage(key,120)
	used=wear()
	var before_wrist:Vector3=c.body.parts.HandR.position
	var travel:=[0.]
	var impact_pose:=func(_identity:int):
		travel[0]=before_wrist.distance_to(c.body.parts.HandR.position)
	game.tool_view.attack_contact.connect(impact_pose)
	await act("third-hatchet")
	game.tool_view.attack_contact.disconnect(impact_pose)
	check(travel[0]>.1 and wear()==used+1 and attack.durability.damage(key,120)==damage+10,"chase stroke moves the hand, wears the axe and damages the target")
	print("WORLD_CHASE travel=",travel[0]," wear=",wear()-used," damage=",attack.durability.damage(key,120)-damage)
	c.third=false
	c.reset_pose()
	settle(45)
	var ore:=target+Vector3.RIGHT*6.
	var resource:Node3D=game.structures.model("resources/iron_outcrop/v1")
	check(resource.upsert_transforms(PackedInt64Array([91001]),[Transform3D(Basis.IDENTITY,ore)]),"put real ore model in the sky test lane")
	orient(ore+Vector3(0,.05,2),ore)
	check(equip(1),"equip pickaxe for iron")
	for i in 6:await physics_frame
	settle()
	var iron:Dictionary=attack.target()
	var before:=amount(202)
	if check(iron.get("asset")=="resources/iron_outcrop/v1" and iron.id==91001,"live mineral hit"):
		await act("mine")
		check(amount(202)==before+1 and attack.durability.damage(iron.key,iron.health)==30,"mine exactly one iron ore")
	orient(target+Vector3.BACK*3.25,target)
	check(equip(102),"equip actual wood collected off a tree")
	settle()
	var block:Dictionary=game._structure_target(false)
	before=amount(102)
	click(MOUSE_BUTTON_RIGHT)
	if check(block.has("target") and blocks.get_cell(block.target)!=0 and amount(102)==before-1,"place one paid block"):
		check(game.tool_view.presenter.motion.active,"accepted block starts point")
		settle(26)
		await RenderingServer.frame_post_draw
		shot("place")
		settle()
		check(not game.tool_view.presenter.active,"point recovers")
	print("WORLD_TOOLS damage=",attack.durability.damage(key,120)," ore=",amount(202)," wood=",amount(102)," failures=",failures)

func shovel_replay(origin:Vector3)->void:
	if not mount("lab") or not check(equip(5),"equip gameplay shovel"):return
	orient(origin+Vector3.UP*1.64,origin+Vector3.FORWARD*.94)
	settle()
	var attack=game.world_attack
	var blade:MeshInstance3D=game.character_driver.held_visual
	for i in 60:
		if attack.target().get("kind")=="terrain":break
		await process_frame
	var point:Dictionary=attack.target()
	if not check(point.get("kind")=="terrain","aim at live terrain "+str(point.get("kind"))):return
	var rev:int=game.terrain.native_revision
	var used:=wear()
	attack.next_attack=0
	click()
	if not check(not attack.pending.is_empty(),"start shovel dig"):return
	var lifted:=0
	var thrown:=0
	var peak_nodes:=0
	var capture:=not folder.is_empty()
	var intervals:=PackedInt64Array()
	var previous:=Time.get_ticks_usec()
	cost.start_cost()
	for frame in range(1,121):
		game.app_focused=true
		cost.begin_tick()
		tick()
		cost.end_tick()
		var earth:=blade.get_node_or_null("ShovelLoad") as MultiMeshInstance3D
		var spray:=game.character_driver.get_node_or_null("ShovelSpill") as MultiMeshInstance3D
		if earth and earth.is_visible_in_tree():lifted+=1
		if spray and spray.is_visible_in_tree() and spray.multimesh.visible_instance_count>0:
			thrown+=1
			if thrown==10:
				check(spray.multimesh.get_instance_transform(1).origin.length()>.04,"clods travel away from the release point")
		peak_nodes=maxi(peak_nodes,int(Performance.get_monitor(Performance.OBJECT_COUNT)-cost.objects))
		await RenderingServer.frame_post_draw
		var now:=Time.get_ticks_usec()
		intervals.append(now-previous)
		previous=now
		cost.sample_draw()
		if capture:
			if frame%3==0:film()
			if frame in [36,63,78,88,92,98,106,120]:shot("dig-"+str(frame))
	if capture:save_clip("shovel-dig",40)
	cost.log_cost("SHOVEL_REPLAY")
	print("SHOVEL_INTERVALS_US ",intervals)
	print("SHOVEL_LIFT target=",point.position," loaded_frames=",lifted," spill_frames=",thrown," peak_extra_objects=",peak_nodes)
	check(lifted>35 and thrown>12,"soil rides the blade and spills")
	check(contacts==1 and results==1 and wear()==used+1 and attack.pending.is_empty(),"one shovel hit, wear and recovery")
	var deadline:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<deadline and (game.terrain.pending_edit or game.terrain.native_revision==rev):
		if game.has_waiting_mining_strike():game._consume_stroke()
		await process_frame
	check(game.terrain.native_revision==rev+1,"one published terrain stroke")

func dig(origin:Vector3)->void:
	var attack=game.world_attack
	check(equip(5),"equip shovel")
	orient(origin+Vector3.UP*1.64,origin+Vector3.FORWARD*.94)
	settle()
	for i in 60:
		if attack.target().get("kind")=="terrain":break
		await process_frame
	var target:Dictionary=attack.target()
	if not check(target.get("kind")=="terrain","shovel sees actual terrain "+str(target.get("kind"))):return
	var rev:int=game.terrain.native_revision
	var used:=wear()
	await act("dig")
	var deadline:=Time.get_ticks_msec()+12000
	while Time.get_ticks_msec()<deadline and (game.terrain.pending_edit or game.terrain.native_revision==rev):
		if game.has_waiting_mining_strike():game._consume_stroke()
		await process_frame
	check(wear()==used+1 and game.terrain.native_revision>rev,"shovel commits the terrain stroke")
	print("WORLD_DIG revision=",rev," -> ",game.terrain.native_revision," wear=",wear()-used)

func test_items(id:String,origin:Vector3)->void:
	var hud=game.player_hud
	var use=game.world_item_use
	var reject:=blocked and id=="lab"
	if not mount(id):return
	hud.survival_active=func()->bool:return false
	orient(origin+Vector3.UP*1.68,origin+Vector3(0,1.56,-3.))
	if not check(hud.inventory.grant_items(PackedInt64Array([214,2,218,3]),hud.inventory.get_revision()).ok,"supply book and bread"):return
	hud.refresh()
	for item in [214,218]:
		check(equip(item),"equip "+str(item))
		settle(72)
		if item==218:hud.survival.advance(720000)
		var food:int=hud.survival.snapshot().food_ms
		var xp:int=hud.progression.snapshot().xp
		var count:=amount(item)
		for frame in 4:await RenderingServer.frame_post_draw
		shot(id+"-held-"+str(item))
		cost.start_cost()
		cost.begin_tick()
		click()
		cost.end_tick()
		check(use.pending.is_empty()==reject,"admit item "+id+" "+str(item))
		check(not use.begin(),"no queued second use")
		var ended:=0
		for i in range(1,111):
			game.app_focused=true
			cost.begin_tick()
			tick()
			cost.end_tick()
			if not ended and use.pending.is_empty():
				ended=i
				game.player_view.set_process(false)
			if i==18:check(amount(item)==count and hud.progression.snapshot().xp==xp and hud.survival.snapshot().food_ms==food,"no early execution")
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if i==36:
				shot(id+"-use-"+str(item))
				if id=="lab" and not reject and item==214:
					check(game.tool_view.presenter.supplies.details._leaf.is_visible_in_tree(),"manual opens")
				if id=="lab" and not reject:check_foreground(game.character_driver,"use "+str(item),true)
		cost.log_cost("WORLD_ITEM_COST "+id+" "+str(item))
		check(use.pending.is_empty() and amount(item)==count-int(not reject),"exactly one transaction "+id+" "+str(item))
		check(hud.progression.snapshot().xp-xp==25*int(item==214 and not reject),"XP only for reading")
		check(hud.survival.snapshot().food_ms-food==720000*int(item==218 and not reject),"food only for eating")
		print("WORLD_USE ",id," item=",item," ended=",ended," debit=",count-amount(item)," xp=",hud.progression.snapshot().xp-xp," nutrition=",hud.survival.snapshot().food_ms-food)

func test_supplies(origin:Vector3)->void:
	var hud=game.player_hud
	var use=game.world_item_use
	var c=game.character_driver
	var actions=game.tool_view.presenter
	if not check(actions!=null and c!=null,"mounted item presenter"):return
	check(game.trader.Trade.count(game.trader.trader.stock,230)==10,"fresh merchant offers drinks regardless of view")
	# A full stomach, changing the held slot and an intervening inventory
	# transaction must all leave the stack untouched.
	check(hud.inventory.grant_items(PackedInt64Array([230,4,229,2,217,2,219,2,215,2,216,2]),hud.inventory.get_revision()).ok,"provisions fixture")
	hud.refresh()
	# Startup can take more than one survival timer interval. Bring the
	# live meter to its known maximum before exercising the refusal.
	if hud.survival.snapshot().food_ms<hud.survival.snapshot().food_max_ms:
		equip(218)
		check(hud.use_item(hud.active_slot,hud.inventory.get_revision()),"fill the meter")
	check(hud.survival.snapshot().food_ms==hud.survival.snapshot().food_max_ms,"full meter precondition")
	if not check(equip(230),"equip water bottle"):return
	settle(60)
	click()
	check(use.pending.is_empty() and not actions.active and amount(230)==4,"full meter refuses a drink")
	hud.survival.advance(2700000)
	for reason in ["slot","revision","focus","camera","model","inventory","epoch"]:
		check(equip(230),"select bottle for "+reason)
		settle(38)
		click()
		settle(12)
		check(not use.pending.is_empty() and actions.active,"drink begins "+reason)
		match reason:
			"slot":equip(2)
			"revision":hud.inventory.grant(211,1,hud.inventory.get_revision())
			"focus":game.app_focused=false
			"camera":c.third=true
			"model":c.change_model(false)
			"inventory":hud.inventory_open=true
			"epoch":use.pending.epoch-=1
		tick()
		check(use.pending.is_empty() and not actions.active and amount(230)==4,"cancel "+reason)
		game.app_focused=true
		hud.inventory_open=false
		c.third=false
		if not c.survivor:c.change_model(true)
		c.reset_pose()
	for item:int in [230,229,217,219,215,216]:
		if not check(equip(item),"held "+str(item)):return
		settle(46)
		var food:int=hud.survival.snapshot().food_ms
		var owned:=amount(item)
		if not folder.is_empty():
			await RenderingServer.frame_post_draw
			shot("held-"+str(item))
		print("WORLD_ART ",item," bounds=",c.held_visual.mesh.get_aabb()," seat=",c.held_visual.transform.origin," form=",actions.supplies.carry.form)
		check(c.held_visual.mesh==c._held_source,"world retains inventory mesh "+str(item))
		check(c.body.gripping and c.held_visual.visible and c.held_item==item,"palm item attached "+str(item))
		var wrist:Vector3=c.body.parts.HandR.position
		click()
		var nearest:=-1.
		var left_pre:Vector3=c.body.parts.HandL.position
		for i in 36:
			tick()
			var bounds:AABB=c.view.global_transform.affine_inverse()*c.held_visual.global_transform*c.held_visual.mesh.get_aabb()
			nearest=maxf(nearest,bounds.end.z)
			if i==26 and item in [217,219]:
				check(actions.supplies.details._portion.is_visible_in_tree(),"pinch includes food "+str(item))
				await RenderingServer.frame_post_draw
				check_foreground(c,"portion "+str(item),true)
				shot("pinch-"+str(item))
		check(not use.pending.is_empty() and owned==amount(item),"debit waits "+str(item))
		if item in [217,219]:check(left_pre.distance_to(c.body.parts.HandL.position)>.10,"take a portion "+str(item))
		else:check(wrist.distance_to(c.body.parts.HandR.position)>.05,"use moves the wrist "+str(item))
		await RenderingServer.frame_post_draw
		check_foreground(c,"supply "+str(item),true)
		shot("using-"+str(item))
		for i in 42:
			tick()
			var bounds:AABB=c.view.global_transform.affine_inverse()*c.held_visual.global_transform*c.held_visual.mesh.get_aabb()
			nearest=maxf(nearest,bounds.end.z)
		check(nearest< -c.view.near,"item clears lens "+str(item)+" nearest="+str(nearest))
		check(use.pending.is_empty() and not actions.active and owned-amount(item)==1,"debit once "+str(item))
		var gain:int=hud.Consumables.ITEMS[item].food*36000
		check(hud.survival.snapshot().food_ms-food==gain,"nutrition amount "+str(item))
		if item==230:check(hud.message.text.contains("Drank") or game.telemetry.text.contains("Drank"),"drinking notice")
		if item in [217,219]:check(not actions.supplies.details._portion.visible,"clear portion")
		# The HUD republishes the selected slot after every debit. A stack
		# with another serving must keep its grip through the next pose.
		if owned>1:
			var recovered:Vector3=c.body.parts.HandR.position
			game.player_view.set_process(false)
			tick()
			var skip:float=c.body.parts.HandR.position.distance_to(recovered)
			print("SUPPLY_RECOVERY ",item," jump_mm=",snappedf(skip*1000.,.1)," remaining=",amount(item))
			check(skip<.01 and game.equipped_tool==item and c.held_item==item and c.body.gripping,"continuous grip on remaining "+str(item))
		if item==219 and "--supply-grip" in args and not folder.is_empty():
			await RenderingServer.frame_post_draw
			shot("after-219")
		if item==217:check(hud.survival.scale_damage(100)>100,"beans grant the original effect")
		if item==216:check(hud.survival.scale_experience(100)==110,"journal grants the original effect")
	check(equip(2),"hatchet frees the other hand")
	settle(48)
	var point:Vector3=game.camera.global_position-game.camera.global_basis.z*1.3
	var before:=amount(211)
	var left:Vector3=c.body.parts.HandL.position
	var pickup:int=game.pickups.spawn(211,game.pickups.to_local(point))
	game._interact_on_foot()
	check(amount(211)==before+1 and game.pickups.stores[211].resolve_identity(pickup)==0,"recollect actual pickup")
	settle(16)
	check(actions.active and left.distance_to(c.body.parts.HandL.position)>.1,"free hand reaches to collect")
	if not folder.is_empty():
		await RenderingServer.frame_post_draw
		shot("pickup")
	settle(38)
	check(not actions.active and amount(211)==before+1,"recovery cannot collect twice")
	orient(origin+Vector3.UP*1.68,origin+Vector3(0,1.56,-3.))
	print("WORLD_PROVISIONS water=",amount(230)," pickups=",amount(211)-before," failures=",failures)

# Switch controllers in both directions while a drink is in flight.
# Neither hidden hands nor a stale callback may spend the live stack.
func test_handoff()->void:
	var hud=game.player_hud
	var use=game.world_item_use
	var tools=game.tool_view
	hud.survival.advance(900000)
	if not check(equip(230) and amount(230)==3,"stack for handoff"):return
	settle(60)
	var before:int=hud.survival.snapshot().food_ms
	for next in ["original","lab"]:
		click()
		settle(15)
		if not check(not use.pending.is_empty(),"drink in flight before "+next):return
		var old:int=use.sequence
		if not mount(next):return
		settle(82)
		check(use.pending.is_empty() and amount(230)==3 and hud.survival.snapshot().food_ms==before,"no hidden consumption on entry to "+next)
		check(game.equipped_tool==230 and tools.current==230,"same selection in "+next)
		check((tools.presenter!=null)==(next=="lab"),"one presenter in "+next)
		tools.item_use_finished.emit(old,false)
		check(amount(230)==3,"stale acknowledgement ignored")
	for mode in ["third","original","lab"]:
		if mode=="third":
			game.character_driver.third=true
			game.character_driver.reset_pose()
		else:
			if not mount(mode):return
		settle(64)
		var count:=amount(230)
		click()
		settle(34)
		check(not use.pending.is_empty() and amount(230)==count,"drink still held "+mode)
		if mode=="third":check(not game.character_driver.body.local_view and tools.presenter.active,"chase pose owns the drink")
		settle(60)
		check(use.pending.is_empty() and amount(230)==count-1,"one drink "+mode)
	check(hud.survival.snapshot().food_ms-before==540000,"three drinks give fifteen percent")
	check(amount(230)==0 and game.equipped_tool==0 and game.character_driver.held_item==0,"last drink clears the hand")
	check(not game.character_driver.held_visual.visible and not tools.presenter.active,"empty 05B pose after last drink")
	print("WORLD_HANDOFF drinks=",3-amount(230)," food=",hud.survival.snapshot().food_ms-before," tool=",game.equipped_tool)

func bucket_water()->int:
	var hud=game.player_hud
	return hud.inventory.snapshot().slots[hud.active_slot].water_ml

func make_lake(origin:Vector3)->Vector3:
	var lakes=game.lakes
	var point:=origin+Vector3(0,0,-18)
	var floor_hit:Dictionary=game.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(point+Vector3.UP*40,point-Vector3.UP*40,1))
	if not check(not floor_hit.is_empty(),"ground at temporary lake"):return Vector3.INF
	var base:Vector3=floor_hit.position.floor()
	var lake:int=game.create_lake(base)
	if not check(lake>0,"create a finite lake in the temporary scene"):return Vector3.INF
	var limit:=Time.get_ticks_msec()+50000
	var source:=Vector3.INF
	while not source.is_finite() and Time.get_ticks_msec()<limit:
		await process_frame
		for entry:Dictionary in lakes.descriptions():
			if entry.id!=lake:continue
			if entry.state=="Failed":
				check(false,"lake unavailable "+str(entry.reason))
				return Vector3.INF
			if entry.state!="Ready" or not lakes.statistics().render_ready:continue
			var start:=base+Vector3(.25,2.,.25)
			var hit:Dictionary=lakes.water.raycast_surface(start,start+Vector3.DOWN*4.)
			if hit.hit:source=hit.point
	check(source.is_finite(),"lake surface query ready")
	return source

func test_bucket(origin:Vector3)->void:
	var hud=game.player_hud
	if not mount("lab"):return
	if not check(equip(401) and bucket_water()==0,"empty starter bucket"):return
	var c=game.character_driver
	var actions=game.tool_view.presenter
	if not check(actions!=null and c.held_item==401,"bucket presentation available"):return
	var lakes=game.lakes
	var source:Vector3=await make_lake(origin)
	if not source.is_finite():return
	var slot:int=hud.active_slot
	orient(source+Vector3(.0,2.1,1.3),source)
	settle(60)
	for frame in 6:await RenderingServer.frame_post_draw
	shot("bucket-carry")
	for pouring in [false,true]:
		var tag:="pour" if pouring else "scoop"
		# Use the live button path. No direct exchange_water call, simulated
		# presentation callback or editor liquid grant may complete this.
		game.app_focused=true
		var revision:int=hud.inventory.get_revision()
		click(MOUSE_BUTTON_RIGHT if pouring else MOUSE_BUTTON_LEFT)
		var waited:=0
		while not lakes._pending_bucket.is_empty() and waited<420:
			waited+=1
			await process_frame
		game.player_view.set_process(false)
		var water:=bucket_water()
		print("WORLD_WATER ",tag," amount=",water," slot=",hud.active_slot," pending frames=",waited," active=",actions.active," message=",game.telemetry.text.left(85))
		if not check(water==(0 if pouring else 1000000) and hud.active_slot==slot,tag+" transfers water"):return
		check(hud.inventory.get_revision()==revision+1,"one inventory transfer")
		check(actions.active and actions.motion.support!=null and actions.motion.bucket.pouring==pouring,"matched "+tag+" gesture")
		var rev:int=hud.inventory.get_revision()
		var saved:Transform3D=c.view.transform
		cost.start_cost()
		for i in (170 if pouring else 146):
			cost.begin_tick()
			tick()
			cost.end_tick()
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if i==26:shot(tag+"-lift")
			if i==(73 if pouring else 58):
				check_foreground(c,tag,true)
				shot(tag+"-tilt")
		cost.log_cost("WORLD_BUCKET_COST "+tag)
		check(not actions.active and c.held_visual.visible and not actions.motion.bucket.pail.visible,tag+" returns to carry")
		var disk:MeshInstance3D=actions.motion.bucket.water
		check(disk!=null and disk.is_visible_in_tree()!=pouring,tag+" water visible only when full")
		if not pouring and disk:
			check(absf(disk.position.y+.032)<.001,"water is below the rim")
			shot("bucket-full")
		check(c.view.transform.is_equal_approx(saved),"no camera impulse")
		check(bucket_water()==water and hud.inventory.get_revision()==rev,"gesture never changes water")
	# The original ray now sees the filled lake and an empty bucket.
	click(MOUSE_BUTTON_RIGHT)
	check(not actions.active and bucket_water()==0,"rejected pour has no ticking gesture")
	check(equip(2) and not actions.motion.bucket.water.visible,"water cannot follow another tool")

func traverse(mode:String,base:Vector3,third:bool)->void:
	var c=game.character_driver
	var player:CharacterBody3D=game.player
	var swim:=mode=="swim"
	var id:=mode+("-third" if third else "-first")
	c.third=third
	var start:=base+Vector3(0.,-1.42,1.92) if swim else base+Vector3(0.,.10,.51)
	game.yaw=0.
	game.pitch=-.054 if swim else .12
	player.reset_at(start,0.)
	game.camera.rotation=Vector3(game.pitch,0,0)
	c.look_yaw=game.yaw
	c.look_pitch=game.pitch
	c.reset_pose()
	var lo:=Vector3.INF
	var hi:=-Vector3.INF
	var drift:=0.
	var before:=wear()
	var motion:=0
	var stats_label:=id
	var hand:Node3D=c.body.parts.HandR
	var prev:=Vector3.ZERO
	var largest:=0.
	var visuals:=true
	var works:=true
	var count:=76 if swim else 64
	var plants:=0
	var reach_frames:=0
	var wrist_angle:=0.
	var lean:=0.
	cost.start_cost()
	for step in count:
		await physics_frame
		cost.begin_tick()
		var dir:=Vector3.FORWARD
		if not swim and step>=44:dir=Vector3.ZERO if step<52 else Vector3.BACK
		c.simulate(DT,dir,false,false)
		tick()
		cost.end_tick()
		if player.swimming if swim else player.climbing:motion+=1
		visuals=visuals and not c.held_visual.visible and not c.body.gripping
		if step==9:
			click()
			works=game.world_attack.pending.is_empty() and not game.tool_view.presenter.active
		if not swim and step in range(45,52):drift=maxf(drift,prev.distance_to(hand.position))
		if swim:
			var fore:Node3D=c.body.parts.ForearmR
			wrist_angle=maxf(wrist_angle,hand.basis.y.angle_to(hand.position-fore.position))
			if hand.position.y>1.30 and hand.position.z<-.31:reach_frames+=1
			lean=maxf(lean,c.body.parts.Pelvis.position.z-c.body.parts.Head.position.z)
		elif step>4 and step<44:
			var d:=hand.global_position-base
			if absf(d.z-.098)<.01 and absf(wrapf(d.y+.078-.215,-.14,.14))<.01:plants+=1
		if step>12:largest=maxf(largest,prev.distance_to(hand.position))
		prev=hand.position
		lo=lo.min(prev)
		hi=hi.max(prev)
		await RenderingServer.frame_post_draw
		cost.sample_draw()
		if step in [14,30,43,59]:shot(id+"-"+str(step))
	cost.log_cost("WORLD_TRAVEL_COST "+stats_label)
	check(motion==count,id+" stays in the requested traversal state "+str(motion))
	check(c.body.local_view!=third,id+" requested camera")
	check(visuals and works and wear()==before,id+" no visible tool or hidden damage")
	check(hand.transform.is_finite() and (hi-lo).length()>.08,id+" hand moves")
	check(drift<.003,id+" hands stay on the ladder at rest")
	if swim:
		check(wrist_angle<.51 and lean>.35,id+" torso drives stroke with limited wrist angle")
		check(reach_frames>=8,id+" forward palm clears the surface")
	else:check(plants>=10,id+" hand stays on actual rung during ascent")
	print("WORLD_TRAVEL ",id," active=",motion," range=",hi-lo," peak=",largest," drift=",drift," delta=",player.position-start,
		" plants=",plants," reaches=",reach_frames," lean=",lean," wrist=",wrist_angle)

func test_traversal(origin:Vector3)->void:
	if not mount("lab") or not equip(2):return
	var c=game.character_driver
	if not check(c.body.traversal!=null,"study traversal pose solver loaded"):return
	var batch:Node3D=game.world_catalog.ladder.collection
	var base:=origin+Vector3.UP*11.
	var row:=PackedFloat32Array([1,0,0,base.x,0,1,0,base.y,0,0,1,base.z])
	var ids:=PackedInt64Array([91003])
	if not check(batch.upsert_instances(ids,row),"temporary real world ladder"):return
	batch.set_collision_focus(base)
	for i in 12:await physics_frame
	for third in [false,true]:await traverse("climb",base,third)
	check(batch.remove_instances(ids),"remove temporary rung fixture")
	c.player.reset_at(origin,0.)
	c.third=false
	c.simulate(DT,Vector3.ZERO,false,false)
	settle()
	check(not c.player.climbing and c.held_visual.visible,"release from ladder restores tool")
	var source:Vector3=await make_lake(origin)
	if not source.is_finite():return
	for third in [false,true]:await traverse("swim",source,third)
	c.player.reset_at(origin,0.)
	c.third=false
	c.simulate(DT,Vector3.ZERO,false,false)
	settle()
	check(not c.player.swimming and c.held_visual.visible,"leaving lake restores tool")
	if folder.is_empty():await test_land_gait(origin+Vector3.UP*14.)

func test_land_gait(start:Vector3)->void:
	# Keep the world motor and presenter, but take terrain grade out of the comparison.
	var floor_body:=StaticBody3D.new()
	var floor_shape:=CollisionShape3D.new()
	var box:=BoxShape3D.new()
	box.size=Vector3(8.,1.,32.)
	floor_shape.shape=box
	floor_body.add_child(floor_shape)
	floor_body.position=start+Vector3(0.,-.5,-10.)
	root.add_child(floor_body)
	var c=game.character_driver
	game.yaw=0.
	game.pitch=-.35
	for mode in ["walk","crouch","sprint","third","third_low","empty"]:
		var low:bool=mode in ["crouch","third_low"]
		var fast:bool=mode=="sprint"
		c.third=mode in ["third","third_low"]
		if mode=="empty":c.hold_item(0)
		c.player.reset_at(start+Vector3.UP*.02,0.)
		c.reset_pose()
		for i in 48:
			await physics_frame
			c.simulate(DT,Vector3.FORWARD if i>=24 else Vector3.ZERO,fast,low)
			tick()
		var pos:Vector3=c.player.position
		var turns:=0.
		var hand:Vector3=c.body.parts.HandR.position
		var foot:Vector3=c.body.parts.BootR.position
		var hand_path:=0.
		var foot_path:=0.
		var supported:=0
		cost.start_cost()
		for i in 60:
			await physics_frame
			var phase:float=c.body.phase
			cost.begin_tick()
			c.simulate(DT,Vector3.FORWARD,fast,low)
			tick()
			cost.end_tick()
			supported+=int(c.player.supported)
			turns+=angle_difference(phase,c.body.phase)/TAU
			hand_path+=hand.distance_to(c.body.parts.HandR.position)
			foot_path+=foot.distance_to(c.body.parts.BootR.position)
			hand=c.body.parts.HandR.position
			foot=c.body.parts.BootR.position
			await RenderingServer.frame_post_draw
			cost.sample_draw()
		cost.log_cost("GAIT_COST "+mode)
		var metres:float=pos.z-c.player.position.z
		var run:float=c.body.carry_pose.run if c.body.carry_pose else 0.
		print("WORLD_GAIT ",mode," metres=",metres," cycles=",turns," run=",run," hand=",hand_path," boot=",foot_path," supported=",supported)
		check(supported==60 and absf(metres-(2.6 if low else (9.9 if fast else 5.5)))<.01,"unchanged travel "+mode)
		check(absf(turns-(.80/1.40 if low else (1.55 if fast else 1.)))<.01,"survivor cadence "+mode)
		check(hand_path>.001 and foot_path>.1,"both limbs animate "+mode)
		if not c.third and mode!="empty":check(run>.95 if fast else run<.01,"tool sprint blend "+mode)
		for i in 24:
			await physics_frame
			c.simulate(DT,Vector3.ZERO,false,false)
			tick()
		check(c.body.stride==0. and c.body.phase==0.,"gait settles "+mode)
	floor_body.free()

func rack_key(yard:Node,key:int)->void:
	var event:=InputEventKey.new()
	event.physical_keycode=key
	event.pressed=true
	check(yard.belt_input(event),"toolbelt accepts "+OS.get_keycode_string(key))

func rack_click(yard:Node,button:int=MOUSE_BUTTON_LEFT)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	yard._input(event)

func rack_ticks(c:Node,count:int)->void:
	for i in count:
		c.sample(DT)
		c.present(1.,DT)

func test_rack(yard:Node)->void:
	var c=yard.character
	if not check(c.study_hands!=null and c.survivor and c.settings_path.is_empty(),"isolated study human"):return
	yard.set_physics_process(false)
	yard.set_process(false)
	yard.mount_belt()
	if not check(yard.belt!=null,"real passive belt"):return
	yard.warp(0)
	yard.interactive=true
	yard.paused=false
	Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	c.third=false
	c.hands=true
	var tools=yard.belt.inventory
	rack_key(yard,KEY_2)
	rack_ticks(c,55)
	check(c.held_item==2,"hatchet before supplies")
	await RenderingServer.frame_post_draw
	check_foreground(c,"study yard")
	rack_click(yard)
	check(yard._motion.active,"ordinary left click")
	rack_key(yard,KEY_TAB)
	var actions=c.action_presenter()
	if not check(yard.supplies and not yard._motion.active and actions!=null,"Tab cancels the tool and opens samples"):return
	check(yard.belt.inventory!=tools and c.held_item==230,"bottle selected")
	var supply=yard.belt.inventory
	var revision:int=supply.get_revision()
	var camera:=Camera3D.new()
	camera.fov=52
	camera.near=.04
	yard.add_child(camera)
	var use_count:=0
	var wrist_max:=0.
	for third in [false,true]:
		c.third=third
		c.reset_pose()
		rack_ticks(c,50)
		check(c.body.local_view!=third,"rack camera")
		await RenderingServer.frame_post_draw
		check(yard._foreground.depth.active!=third,"standalone protection follows the camera")
		if third:
			# One observer image per gesture. Only the live chase pose is
			# sampled here. The observer never drives the character.
			var focus:Vector3=c.player.global_position+Vector3.UP*1.41
			var orientation:Basis=c.player.global_basis
			camera.global_position=focus+orientation*Vector3(.84,.262,-1.03)
			camera.look_at(focus+orientation*Vector3(0.,-.04,-.11))
			camera.make_current()
			yard.hud.hide()
		for i in yard.belt.SAMPLES.size():
			var item:int=yard.belt.SAMPLES[i]
			rack_key(yard,KEY_1+i)
			rack_ticks(c,42)
			check(c.held_item==item and c.body.gripping,"rack equip "+str(item))
			check(c.held_visual.mesh==c._held_source,"rack retains inventory mesh "+str(item))
			var preview:bool=not folder.is_empty() and not third
			if preview:
				yard.hud.text=""
				for idle in 6:
					rack_ticks(c,3)
					await RenderingServer.frame_post_draw
					film()
			rack_click(yard)
			check(actions.use_identity>0 and actions.active,"rack gesture "+str(item))
			var peak:=0.
			var off_peak:=0.
			var off_at:=0
			var prev_l:Vector3=c.body.parts.ForearmL.position
			var support_step:=0.
			var angular_step:=0.
			var prev:Vector3=c.body.parts.ForearmR.position
			for j in 78:
				rack_ticks(c,1)
				var hand:Node3D=c.body.parts.HandR
				var ahead:Vector3=hand.position-c.body.parts.ForearmR.position
				peak=maxf(peak,hand.basis.y.angle_to(ahead))
				var left:Node3D=c.body.parts.HandL
				if actions.supplies._left:
					var off:float=left.basis.y.angle_to(left.position-c.body.parts.ForearmL.position)
					if off>off_peak:off_peak=off;off_at=j
					support_step=maxf(support_step,prev_l.distance_to(c.body.parts.ForearmL.position))
					prev_l=c.body.parts.ForearmL.position
				angular_step=maxf(angular_step,prev.distance_to(c.body.parts.ForearmR.position))
				prev=c.body.parts.ForearmR.position
				if preview and j%3==0:
					await RenderingServer.frame_post_draw
					film()
				if third and j==39 and item in [230,217,214,229] and not folder.is_empty():
					await RenderingServer.frame_post_draw
					shot("side-"+str(item))
			check(peak<deg_to_rad(52.) and off_peak<deg_to_rad(53.),"both wrists stay aligned "+str(item))
			check(maxf(angular_step,support_step)<.075,"elbows advance continuously "+str(item))
			wrist_max=maxf(wrist_max,maxf(peak,off_peak))
			check(not actions.active and c.presentation.gesture==null and c.body.parts.HandR.transform.is_finite(),"recover "+str(item))
			use_count+=1
			print("RACK_WRIST ",item," third=",third," angle=",snappedf(rad_to_deg(peak),.1)," support=",snappedf(rad_to_deg(off_peak),.1)," @",off_at," step=",snappedf(angular_step,.001),"/",snappedf(support_step,.001))
		check(supply.get_revision()==revision,"unlimited samples do not mutate inventory")
		rack_key(yard,KEY_0)
		rack_ticks(c,50)
		rack_click(yard)
		check(yard._punch.active or yard._motion.active,"empty sample slot keeps punch")
		rack_key(yard,KEY_1)
		rack_ticks(c,50)
		rack_click(yard)
		rack_ticks(c,15)
		rack_key(yard,KEY_4)
		check(not actions.active and c.held_item==217,"slot change cancels a sip")
		rack_ticks(c,50)
		rack_click(yard)
		rack_ticks(c,29)
		rack_key(yard,KEY_TAB)
		check(not actions.active and not actions.supplies.details._portion.visible and yard.belt.inventory==tools and c.held_item==2,"Tab clears both hands and restores slot 2")
		if not third:
			rack_key(yard,KEY_TAB)
			check(yard.belt.inventory==supply and c.held_item==217,"restore supply selection")
	check(supply.get_revision()==revision and use_count==16,"rack complete")
	if not folder.is_empty():save_clip("supplies",256)
	print("WORLD_RACK uses=",use_count," changed=",supply.get_revision()-revision," peak wrist=",rad_to_deg(wrist_max))

func test_pail_rehearsal(yard:Node)->void:
	var c=yard.character
	var bucket=yard._motion.bucket
	if yard.supplies:rack_key(yard,KEY_TAB)
	var tools=yard.belt.inventory
	var revision:int=tools.get_revision()
	c.third=false
	c.hands=true
	c.view.make_current()
	c.reset_pose()
	rack_key(yard,KEY_7)
	rack_ticks(c,55)
	if not check(bucket.water!=null and not bucket.water.visible and not bucket.next_pour,"empty rehearsal pail"):return
	rack_click(yard,MOUSE_BUTTON_RIGHT)
	check(not yard._motion.active,"cannot pour a dry pail")
	rack_click(yard)
	rack_ticks(c,105)
	check(yard._motion.active and bucket.water.visible,"water appears on the return")
	rack_key(yard,KEY_2)
	check(not bucket.water.visible and not bucket.next_pour,"interrupted scoop leaves no water on the axe")
	rack_key(yard,KEY_7)
	rack_ticks(c,50)
	rack_click(yard)
	rack_ticks(c,151)
	check(bucket.next_pour and bucket.water.is_visible_in_tree(),"completed scoop displays a full pail")
	rack_key(yard,KEY_TAB)
	check(not bucket.water.visible and yard.supplies,"switching to supplies hides the water")
	rack_key(yard,KEY_TAB)
	rack_ticks(c,52)
	check(bucket.water.is_visible_in_tree() and c.held_item==401,"switching back restores the water")
	rack_click(yard,MOUSE_BUTTON_RIGHT)
	rack_ticks(c,78)
	check(yard._motion.active and bucket.pouring and not bucket.water.visible,"right click tips and drains the pail")
	rack_ticks(c,96)
	check(not bucket.next_pour and not bucket.water.visible and not yard._motion.active,"empty carry restored")
	check(tools.get_revision()==revision,"water sample leaves inventory unchanged")
	rack_key(yard,KEY_2)

func sample_actions(yard:Node)->void:
	var c=yard.character
	var actions=c.action_presenter()
	if not check(actions!=null and not yard.supplies,"cost replay starts on tools"):return
	# Reuse the warmed human and resources. The observer never drives the
	# pose. Include the same fixed draw count, recovery and idle frames.
	c.third=false
	c.hands=true
	c.view.make_current()
	c.reset_pose()
	rack_ticks(c,50)
	cost=load("res://tests/study_tool_actions.gd").new()
	cost.suite=self
	cost.measure=true
	cost.viewport=root.get_viewport_rid()
	cost.meter=ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	var control:="--pose-control" in args
	c.presentation.reuse_stationary_legs=not control
	var samples:=PackedStringArray(["item,pass,tick,elapsed_us,draw_cpu_ms,draw_gpu_ms,interval_us,pose"])
	var two:=0
	var digest:=0
	var kept:=0
	var total:=0
	var static_frames:=0
	for item:int in [2,230,217,214]:
		if item==230:yard.switch_rack()
		if item!=2:yard.belt.select_belt_slot(yard.belt.SAMPLES.find(item))
		check(c.held_item==item,"measure exact item")
		rack_ticks(c,68)
		for warm in 4:await RenderingServer.frame_post_draw
		var bytes:=OS.get_static_memory_usage()
		var base_resources:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		var base_nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var last:=Time.get_ticks_usec()
		var peak_delta:=0
		var max_gap:=0
		var max_tick:=0
		cost.start_cost()
		for cycle in 2:
			for i in 96:
				cost.begin_tick()
				if i==6:
					if item==2:actions.strike(1,item)
					else:actions.begin_use(1,item)
				c.sample(DT)
				c.present(1.,DT)
				cost.end_tick()
				var dt:int=Time.get_ticks_usec()-cost.start
				max_tick=maxi(max_tick,dt)
				if actions.active:total+=1
				if c.body.pose_reused:static_frames+=1
				if i==28 and actions.active:two+=1
				for part:Node3D in c.presentation.shells:
					digest=hash(Vector2i(digest,hash(part.transform)))
				digest=hash(Vector2i(digest,hash(c.held_visual.transform)))
				await RenderingServer.frame_post_draw
				cost.sample_draw()
				var now:=Time.get_ticks_usec()
				var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(cost.viewport)
				var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(cost.viewport)
				samples.append("%d,%d,%d,%d,%.4f,%.4f,%d,%d"%[item,cycle,i,dt,cpu,gpu,now-last,digest])
				max_gap=maxi(max_gap,now-last)
				last=now
				peak_delta=maxi(peak_delta,OS.get_static_memory_usage()-bytes)
			check(not actions.active,"cost includes full recovery")
		cost.log_cost("WORLD_POSE_COST "+str(item))
		var resources:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))-base_resources
		var extra_nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))-base_nodes
		print("WORLD_MEMORY ",item," nodes=",extra_nodes," resources=",resources," peak_delta=",peak_delta,
			" max_gap_us=",max_gap," max_tick_us=",max_tick)
		kept+=maxi(extra_nodes,0)+maxi(resources,0)
	RenderingServer.viewport_set_measure_render_time(cost.viewport,false)
	check(two==8 and total==592,"eight complete gestures with matching active intervals")
	check(kept==0,"no additional nodes or resources after warm-up")
	print("WORLD_POSES control=",control," draws=768"," active=",total," reused=",static_frames," checksum=",digest)
	var data:="\n".join(samples).to_utf8_buffer()
	var path:="res://reports/checks/".path_join(receipt).path_join("pose.csv")
	if check(receipt.is_valid_filename() and data.size()<80*1024,"bounded action measurements"):
		var handle:=FileAccess.open(path,FileAccess.WRITE)
		check(handle!=null and handle.store_buffer(data),"frame measurements attached")

# Former proximity work, replayed only as a timing control. It cannot
# change the pose. At the open station the original rays all miss.
func reference_probes(player:Node,eye:Vector3,facing:Basis)->float:
	var amount:=0.
	for i in range(-1,2):
		var path:=eye-Vector3.UP*.21+facing.x*(i*.21)
		var hit:Dictionary=player.ray(path,path-facing.z*.75)
		if not hit.is_empty():
			amount=maxf(amount,clampf((.72-path.distance_to(hit.position))/.26,0,1))
	return amount

func sample_foreground(yard:Node)->void:
	var c=yard.character
	c.reset_pose()
	rack_ticks(c,60)
	if not check(c.held_item==2 and c.view.current and c.body.local_view,"stationary first-person cost fixture"):return
	# Time only the work being exchanged, then measure the real draw pass
	# separately. Do not mix the repeated microbenchmark into frame times.
	var eye:Vector3=c.view.global_position
	var facing:Basis=c.player.global_basis
	var fixed:Transform3D=c.held_visual.global_transform
	var probe:=0.
	var count:=0
	var rows:=PackedStringArray(["pass,protected,tick,interval_us,cpu_ms,gpu_ms"])
	var baseline:Image
	var rendered:Image
	var marks:PackedInt64Array=[]
	RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
	RenderingServer.frame_pre_draw.disconnect(yard._sync_foreground)
	# Two controls establish noise. Reverse the order in each second
	# pair so clock drift does not always put one mode later in the run.
	for phase in 42:
		var candidate:=phase>=2 and (phase-2)%4 in [0,3]
		yard._foreground.sync(candidate)
		for warm in 6:await RenderingServer.frame_post_draw
		var resources:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
		var nodes:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		var materials:int=yard._foreground.depth.materials.size()
		cost.start_cost()
		cost.begin_tick()
		if candidate:
			for i in 4096:yard._sync_foreground()
		else:
			for i in 4096:probe+=reference_probes(c.player,eye,facing)
		cost.end_tick()
		var retained:=OS.get_static_memory_usage()-int(cost.mem)
		var previous:=Time.get_ticks_usec()
		var gap:=0
		for i in 12:
			if candidate:yard._sync_foreground()
			else:probe+=reference_probes(c.player,eye,facing)
			await RenderingServer.frame_post_draw
			var now:=Time.get_ticks_usec()
			cost.sample_draw()
			var cpu:=RenderingServer.viewport_get_measured_render_time_cpu(cost.viewport)
			var gpu:=RenderingServer.viewport_get_measured_render_time_gpu(cost.viewport)
			rows.append("%d,%d,%d,%d,%.4f,%.4f"%[count,int(candidate),i,now-previous,cpu,gpu])
			gap=maxi(gap,now-previous)
			previous=now
		var slots:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))-resources
		var spawned:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))-nodes
		cost.log_cost("WORLD_DEPTH_COST "+str(count)+" "+str(candidate))
		print("WORLD_DEPTH pass=",count," per_us=",cost.elapsed/4096.," retained_bytes=",retained," resources=",slots,
			" nodes=",spawned," cache=",materials," gap_us=",gap)
		check(slots==0 and spawned==0 and materials==yard._foreground.depth.materials.size(),"stable node, resource and material counts")
		if marks.is_empty():marks=PackedInt64Array([cost.draws,cost.primitives])
		check(marks[0]==cost.draws and marks[1]==cost.primitives and c.held_visual.global_transform==fixed,"same geometry in open air")
		if count==1:baseline=root.get_texture().get_image()
		if count==2:rendered=root.get_texture().get_image()
		count+=1
	RenderingServer.frame_pre_draw.connect(yard._sync_foreground)
	RenderingServer.viewport_set_measure_render_time(cost.viewport,false)
	check(probe==0.,"control has no obstacle")
	var delta:=visible_pixels(baseline,rendered)
	print("WORLD_DEPTH open_changed=",delta," pixels=",baseline.get_width()*baseline.get_height()," draws=",marks[0]," primitives=",marks[1])
	check(delta<baseline.get_width()*baseline.get_height()*.004,"open-air appearance preserved")
	var data:="\n".join(rows).to_utf8_buffer()
	var path:="res://reports/checks/".path_join(receipt).path_join("foreground.csv")
	if check(receipt.is_valid_filename() and data.size()<32*1024,"bounded depth measurements"):
		var handle:=FileAccess.open(path,FileAccess.WRITE)
		check(handle!=null and handle.store_buffer(data),"depth measurements attached")

func stair_snapshot(cell:Vector3i)->void:
	if not check(game.temporary_world and game.terrain.backend.readonly_snapshot,"read-only gameplay inspection"):return
	if not mount("lab"):return
	var blocks=game.structures.blocks
	print("SITE origin=",game.player.position," block=",blocks.get_cell(cell)," mask=",game.player.collision_mask)
	var centre:=Vector3(cell)+Vector3(.5,.015,.5)
	game.player.reset_at(centre+Vector3.UP*2.,0)
	game.terrain.focus=centre
	blocks.set_focus(centre)
	game.structures.set_model_focus(centre)
	tick()
	var limit:=Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<limit and (not game.terrain.player_region_ready(centre) or not game._additional_motion_ready(DT)):
		game.app_focused=true
		await physics_frame
	for i in 12:await physics_frame
	print("SITE ready=",game.terrain.player_region_ready(centre)," motion=",game._additional_motion_ready(DT))
	var stair:Dictionary=blocks.decode_block(blocks.get_cell(cell))
	if not check(stair.get("shape")==3,"snapshot cell is a stair"):return
	var along:Vector3=(blocks.shape_orientation(stair.rotation)*Vector3.BACK).round()
	var side:=along.cross(Vector3.UP)
	var actor:CharacterBody3D=game.player
	game.yaw=atan2(-along.x,-along.z)
	game.pitch=-.65
	var middle:=Vector3.ZERO
	for lane in [0.,-1.,1.]:
		var edge:Vector3=centre+lane*side-along*.5
		var spawn:Vector3=edge-along*1.3
		var floor_hit:Dictionary=actor.ray(spawn+Vector3.UP,spawn-Vector3.UP)
		var lip:Dictionary=actor.ray(edge+Vector3.UP+along*.1,edge+along*.1-Vector3.UP)
		var base:Dictionary=actor.ray(edge+Vector3.UP-along*.1,edge-along*.1-Vector3.UP)
		if not check(not floor_hit.is_empty() and not lip.is_empty() and not base.is_empty(),"stair and approach collision"):return
		print("STAIR lane=",lane," edge=",edge," rise=",lip.position.y-base.position.y," heading=",along)
		if lane==0.:middle=floor_hit.position
		await walk_stair(floor_hit.position,along,cell.y,str(lane))
	# Compare the same approach once the site is resident. Wait for one
	# new render per input tick so dropped samples cannot masquerade as savings.
	var resolver:Callable=actor.stair_entry
	for trial in 4:
		var control:=trial in [0,3]
		actor.stair_entry=Callable() if control else resolver
		await walk_stair(middle,along,cell.y,"control" if control else "entry",true)
	actor.stair_entry=resolver

func walk_stair(feet:Vector3,along:Vector3,level:int,label:String,warm:=false)->void:
	var actor:CharacterBody3D=game.player
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_W
	key.keycode=KEY_W
	actor.reset_at(feet+Vector3.UP*.02,game.yaw)
	game.character_driver.look_yaw=game.yaw
	game.character_driver.look_pitch=game.pitch
	game.character_driver.reset_pose()
	for i in 12:
		await physics_frame
		game.app_focused=true
		game._physics_process(DT)
		tick()
	var supported:=0
	var blocked_ticks:=0
	var peak:=0.
	var start:=actor.position
	var draws:=Engine.get_frames_drawn()
	var samples:=0
	key.pressed=true
	game._input(key)
	cost.start_cost()
	for i in 30:
		if warm:await process_frame
		await physics_frame
		game.app_focused=true
		cost.begin_tick()
		game._physics_process(DT)
		tick()
		cost.end_tick()
		if Engine.get_frames_drawn()!=draws:
			cost.sample_draw()
			samples+=1
			draws=Engine.get_frames_drawn()
		supported+=int(actor.supported)
		blocked_ticks+=int(game.structure_motion_blocked)
		peak=maxf(peak,actor.delta_y)
		if label=="0.0" and i>=8 and i<16:
			print("STAIR tick=",i," pos=",actor.position," tread=",actor.tread," wall=",actor.wall_contact," speed=",actor.stride_speed)
	key.pressed=false
	game._input(key)
	cost.log_cost("CLIMB_COST "+label)
	print("CLIMB ",label," draws=",samples," start=",start," end=",actor.position," supported=",supported," blocked=",blocked_ticks," peak=",peak)
	if warm:check(samples==30,"equal rendered samples per approach")
	if label=="control":
		check(actor.position.y<level+.2 and (actor.position-start).dot(along)<1.3,"unsupported entry reproduces stall")
	else:
		check(actor.position.y>level+.92 and (actor.position-start).dot(along)>2.35 and supported==30 and blocked_ticks==0 and peak<=.301,"W clears the exterior stairs on foot")

func run()->void:
	if "--temporary" not in args or "--world-hands" not in args or "--isolated-render" not in args:
		push_error("Use the protected isolated world-hands check")
		quit(1)
		return
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):receipt=arg.get_slice("=",1).replace("\\","/").get_file()
	blocked="--blocked-lab" in args
	if "--world-frames" in args:
		if not receipt.is_valid_filename():
			quit(1)
			return
		folder=FRAMES.path_join(receipt)
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	ProjectSettings.set_setting("terraforest/offscreen_session",true)
	saved_mouse=Input.mouse_mode
	if "--yard-only" in args:
		var yard=load("res://addons/addon_character_calibration/yard.study.tscn").instantiate()
		yard.character.survivor=true
		root.add_child(yard)
		if "--supply-grip" in args and "--grip-movie" not in args:
			var review:=load("res://tests/study_supply_grip.gd") as GDScript
			if check(review!=null and review.can_instantiate(),"load supply grip review"):
				await review.new().run(self,yard)
		else:
			await test_rack(yard)
			if not failures and folder.is_empty():await sample_actions(yard)
			if not failures:test_pail_rehearsal(yard)
			if not failures and folder.is_empty():await sample_foreground(yard)
		yard.interactive=false
		yard.free()
		Input.mouse_mode=saved_mouse
		await process_frame
		print("WORLD_HANDS checks=",checks," bytes=",written," failures=",failures)
		quit(1 if failures else 0)
		return
	var snapshot:=""
	var fingerprint:=""
	var cell:=Vector3i(-1,-1,-1)
	for arg in args:
		if arg.begins_with("--stair-snapshot="):snapshot=arg.get_slice("=",1)
		if arg.begins_with("--stair-cell="):
			var fields:=arg.get_slice("=",1).split(":")
			if fields.size()!=3 or not fields[0].is_valid_int() or not fields[1].is_valid_int() or not fields[2].is_valid_int():
				quit(1)
				return
			cell=Vector3i(int(fields[0]),int(fields[1]),int(fields[2]))
	if not snapshot.is_empty():
		if cell.x<0 or not load("res://demo/world_launch.gd").valid_slot(snapshot):
			quit(1)
			return
		fingerprint=FileAccess.get_sha256("user://worlds/"+snapshot+".trw")
		if fingerprint.is_empty():
			quit(1)
			return
		var opts:=PackedStringArray(["--temporary","--snapshot-readonly","--world-slot="+snapshot,"--gameplay-construction","--ground-cover","--no-zombies"])
		for arg in args:
			if arg.begins_with("--derived-cache="):opts.append(arg)
		preload("res://addons/world_runtime/session_options.gd").set_arguments(opts,true)
	game=load(WORLD).instantiate()
	game.temporary_world=true
	game.terrain.backend.disk_cache.enabled=false
	game.background_fps=60
	game.player_view.settings_path=""
	game.first_person_view.settings_path=""
	root.add_child(game)
	var deadline:=Time.get_ticks_msec()+110000
	while (game.loading_active or game.needs_floor_spawn or game.vegetation.renderer.roots.size()<2) and Time.get_ticks_msec()<deadline:
		game.app_focused=true
		await process_frame
	if check(not game.loading_active and not game.needs_floor_spawn,"temporary world ready"):
		game.player_view.entry.finish()
		game.set_physics_process(false)
		game._clear_motion()
		game.zombies.population_enabled=false
		game.zombies.clear()
		game.session_menu.set_open(false)
		if game.session_menu.developer:game.session_menu.toggle_developer()
		game.app_focused=true
		Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
		game.player_view.set_enabled(false,false)
		game.fly=false
		game.tool_view.attack_contact.connect(func(_identity:int):contacts+=1)
		game.world_attack.impact_resolved.connect(func(_identity:int,ok:bool):results+=int(ok))
		for i in 18:await process_frame
		cost=load("res://tests/study_tool_actions.gd").new()
		cost.suite=self
		cost.measure=true
		cost.viewport=root.get_viewport_rid()
		cost.meter=ClassDB.instantiate("NativeResourceUsage")
		RenderingServer.viewport_set_measure_render_time(cost.viewport,true)
		var origin:Vector3=game.player.global_position
		if not snapshot.is_empty():
			await stair_snapshot(cell)
		elif "--shovel-only" in args:
			await shovel_replay(origin)
		elif "--clearance-only" in args:
			await test_clearance(origin)
		elif "--traversal-only" in args:
			await test_traversal(origin)
		elif "--bucket-only" in args:
			await test_bucket(origin)
		elif "--items-only" in args:
			await test_items("original",origin)
			await test_items("lab",origin)
			if not blocked and not failures:await test_supplies(origin)
			if not blocked and not failures:test_handoff()
		else:
			await test_tree("original")
			game.player.global_position=origin
			await test_tree("lab")
			if not blocked and not failures and folder.is_empty():
				await sustained_use(2,3,origin)
				await sustained_use(5,2,origin)
				game.player.global_position=origin
			if not blocked and "--tree-only" not in args and not failures:
				await exercise_tools(origin)
				await dig(origin)
				await test_door(origin)
		RenderingServer.viewport_set_measure_render_time(cost.viewport,false)
	Input.mouse_mode=saved_mouse
	game.shutdown_requested=true
	await game.terrain.shutdown_after_edits()
	game.free()
	if not snapshot.is_empty():
		check(FileAccess.get_sha256("user://worlds/"+snapshot+".trw")==fingerprint,"source save unchanged")
	await process_frame
	print("WORLD_HANDS checks=",checks," bytes=",written," failures=",failures)
	quit(1 if failures else 0)
