# SPDX-License-Identifier: 0BSD
# Original comparison choreography CC0-1.0.
extends "pickaxe_study.gd"

const START := [12,133,250]
const TITLES := ["Original","A    Overhead","B    Crosscut","C    Heave"]
const POSES := [7,21,33,41,47,51,55,59,61,65,71,89,103,181,189,211,295,305]
var caption:Label
var clip := false
var review := false
var prior := false
var voice_check:RefCounted

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	clip = "--civilian-arc-film" in owner.args
	review = "--civilian-arc-sheet" in owner.args
	prior = "--civilian-arc-before" in owner.args
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.character.hands = true
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	place(yard,false)
	await suite.practice(yard,28)
	yard._select_sample(1)
	await suite.practice(yard,36)
	suite.check(yard.pick and yard.pick.mounted,"F4 B grip")
	if suite.failures:return
	if "--civilian-arc-tools" in owner.args or "--civilian-arc-grip" in owner.args:
		await tools_test(yard,owner)
		return
	if clip:
		pcm.resize(1080*800)
		voice_check = preload("zombie_voice.gd").new()
		if not await voice_check.setup(owner,yard):return
		make_caption()
		yard.quarry.cue.connect(mix)
	if review:sheet = Image.create_empty(1620,1620,false,Image.FORMAT_RGB8)
	for lane in 3:
		await take(yard,cost,lane)
	if review:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		suite.check(not sheet.is_empty(),"motion comparison")
		sheet.resize(1260,1260,Image.INTERPOLATE_LANCZOS)
		proof.sheet = sheet
		proof.save_sheet("swings.jpg")
	if clip:
		voice_check.close(yard)
		print("ARC sound peak=",peak_audio," voice=",voice_check.peak," hurt=",voice_check.hits)
		suite.check(voice_check.hits==[300,660,1020] and peak_audio<32767 and voice_check.peak<32767.,"audible confirmed blows")
		if not suite.failures:suite.encode(frames,true,pcm)
	yard.command(KEY_F1)

func make_caption() -> void:
	caption = Label.new()
	suite.stage.add_child(caption)
	var box := StyleBoxFlat.new()
	box.bg_color = Color(.042,.055,.062,.86)
	box.content_margin_left = 13
	box.content_margin_right = 14
	box.content_margin_top = 5
	box.content_margin_bottom = 5
	box.border_width_left = 3
	box.border_color = Color("eab465")
	caption.add_theme_stylebox_override("normal",box)
	caption.add_theme_font_size_override("font_size",20 if clip else 15)
	caption.position = Vector2(18,18) if clip else Vector2(10,10)

func place(yard:Node,near:bool) -> void:
	var yaw := PI if near else PI+.35
	yard.character.look_yaw = yaw
	yard.character.look_pitch = -.13 if near else -.10
	yard.player.reset_at(Vector3(-2.6,.004,11.98 if near else 2.8),yaw)
	var foe = yard.infected
	foe.restart()
	if near:
		foe.rotation.y = 0.
		foe.recovery = 1.65
	if voice_check:
		voice_check.previous = 0
		voice_check.count = 0
		voice_check.audio.clear()

func take(yard:Node,cost:RefCounted,lane:int) -> void:
	place(yard,false)
	yard.quarry.restore()
	if not prior:yard.command(KEY_F6)
	if clip:caption.text = TITLES[lane+1]
	await suite.practice(yard,24)
	var p = yard.pick
	var tool:MeshInstance3D = yard.character.held_visual
	var parts = yard.body.parts
	var old := Vector3.ZERO
	var step := 0.
	var path := 0.
	var slips := 0.
	var arm := 0.
	var bend := Vector2.ZERO
	var lift := Vector3.ZERO
	var low := Vector3.ZERO
	var start := Vector3.ZERO
	var travel := 0.
	var markers:Array[int] = []
	var hits:int = yard.infected.hp
	var hit_rock:int = yard.quarry.remaining
	var lost := 0
	var at := 0
	var last := Engine.get_physics_frames()
	var peak := 0
	var right := 0
	var after := PackedFloat32Array()
	var strike := Vector3.ZERO
	cost.start_cost()
	for i in 360:
		await suite.physics_frame
		lost += Engine.get_physics_frames()-last-1
		last = Engine.get_physics_frames()
		tick = lane*360+i
		if i==238:place(yard,true)
		if i<238:
			var turn := smoothstep(98.,134.,i)
			yard.character.look_yaw = lerpf(PI+.35,PI-.51,turn)
			yard.character.look_pitch = lerpf(-.10,-.388,turn)
		var now := Time.get_ticks_usec()
		cost.begin_tick()
		if i in START:yard.request_tool_strike()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		peak = maxi(peak,Time.get_ticks_usec()-now)
		var inv:Transform3D = yard.view.get_camera_transform().affine_inverse()
		var item := inv*tool.global_transform
		var tip:Vector3 = item*p.TIP
		var head := item*Vector3(-.012,.133,0.)
		var front:Vector3 = item*p.GUIDE
		var butt:Vector3 = item*p.REAR
		if head.x>0.:right += 1
		if i==10:
			low = Vector3(front.y,butt.y,tip.y)
			start = tip
		if i>=12 and i<61:
			lift = lift.max(Vector3(front.y,butt.y,tip.y)-low)
			travel = maxf(travel,start.distance_to(tip))
		if i and i!=238:
			path += tip.distance_to(old)
			step = maxf(step,tip.distance_to(old))
		old = tip
		slips = maxf(slips,parts.HandL.to_global(p.LEFT_SOCKET).distance_to(tool.to_global(p.REAR)))
		slips = maxf(slips,parts.HandR.to_global(p.Hatchet.SOCKET).distance_to(tool.to_global(p.GUIDE)))
		for side in 2:
			var upper:Node3D = parts.UpperArmR if side else parts.UpperArmL
			var fore:Node3D = parts.ForearmR if side else parts.ForearmL
			var wrist:Node3D = parts.HandR if side else parts.HandL
			arm = maxf(arm,maxf(absf(fore.position.distance_to(upper.position)-.30),absf(wrist.position.distance_to(fore.position)-.26)))
			bend[side] = maxf(bend[side],wrist.basis.y.angle_to(wrist.position-fore.position))
		if i-49 in START:
			strike = tip
			suite.check(Vector2(tip.x,tip.y).length()<.002,"point on sight")
		if i-55 in START:after.append(tip.distance_to(strike))
		if hit_rock!=yard.quarry.remaining:
			hit_rock = yard.quarry.remaining
			markers.append(i)
		if hits!=yard.infected.hp:
			hits = yard.infected.hp
			markers.append(i)
			if clip:
				var thump = yard.handling._feedback.sounds[0]
				mix(thump.stream,thump.pitch_scale)
		if clip:voice_check.observe(yard.infected,tick,pcm)
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if clip:frames.append(suite.stage.get_texture().get_image().save_jpg_to_buffer(.94))
			if review and i in POSES:
				var img:Image = suite.stage.get_texture().get_image()
				img.resize(270,180,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img,Rect2i(0,0,270,180),Vector2i(at%6*270,lane*540+at/6*180))
				at += 1
	cost.log_cost("ARC cost")
	if review:suite.check(at==POSES.size(),"complete motion grid")
	print("ARC lane=",lane," lift=",lift," travel=",travel," right=",right," bend=",bend," slip=",slips," arm=",arm," jump=",step," path=",path)
	print("ARC marks=",markers," hp=",hits," stone=",hit_rock," lost=",lost," after=",after," high_us=",peak)
	suite.check(markers==[183,300] and hits==58 and hit_rock==30 and lost==0,"one mine, one head hit, no lost ticks")
	suite.check(arm<.001 and slips<.001 and right>285,"fixed lengths and right-handed arc")
	if not prior:
		suite.check(lift.x>.14 and lift.y>.11 and travel>.47 and step<.105,"visible lift, load and continuous drive")
		suite.check(after[0]>.24 and after[1]<.03 and after[2]>.04 and after[2]<.11,"miss, stone rebound and flesh resistance")

func tools_test(yard:Node,owner:SceneTree) -> void:
	if "--civilian-arc-grip" in owner.args:
		yard.command(KEY_F6)
		yard.command(KEY_F7)
		await suite.practice(yard,40)
		suite.check(yard.pick.mounted and yard.pick.axe,"mounted long axe")
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		await proof.hand_review(yard,true,true)
		proof.save_sheet("axe-grip.jpg")
		yard.command(KEY_F1)
		return
	make_caption()
	var shots:Array[PackedByteArray] = []
	var items := [1,2,2,3,4,5,6]
	var names := ["Pickaxe","Axe","Hatchet","Hammer","Wrench","Shovel","Torch"]
	var lengths := [124,120,100,88,64,124,100]
	pcm.resize(720*800)
	for lane in 3:
		yard.command(KEY_F6)
		if not lane:yard.quarry.cue.connect(mix)
		var frame := 0
		for k in items.size():
			place(yard,k==1)
			if k in [1,2]:yard.command(KEY_F7)
			else:yard._select_sample(items[k])
			if k==1:yard.infected.recovery = 2.
			await suite.practice(yard,27)
			caption.text = TITLES[lane+1]+"   /   "+names[k]
			var high := 0.
			var low := 0.
			var old := Vector3.ZERO
			var step := 0.
			var arm := 0.
			var slips := 0.
			var ready_x := 0.
			var hit := -1
			var tool:MeshInstance3D = yard.character.held_visual
			var parts = yard.body.parts
			for i in lengths[k]:
				await suite.physics_frame
				tick = frame
				if i==10:yard.request_tool_strike()
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				var inv:Transform3D = yard.view.get_camera_transform().affine_inverse()
				var wrist:Vector3 = inv*parts.HandR.global_position
				if not i:
					low = wrist.y
					ready_x = ((inv*tool.global_transform)*tool.mesh.get_aabb().get_center()).x
					suite.check(wrist.x>.015 and ready_x>0.,"ready on right "+names[k])
				else:step = maxf(step,old.distance_to(wrist))
				old = wrist
				high = maxf(high,wrist.y-low)
				arm = maxf(arm,absf(parts.ForearmR.position.distance_to(parts.HandR.position)-.26))
				if k<2:
					var p = yard.pick
					slips = maxf(slips,parts.HandL.to_global(p.LEFT_SOCKET).distance_to(tool.to_global(p.REAR)))
					slips = maxf(slips,parts.HandR.to_global(p.Hatchet.SOCKET).distance_to(tool.to_global(p.GUIDE)))
				if k==1 and hit<0 and yard.infected.hp<100:
					hit = i
					if not lane:
						var thump = yard.handling._feedback.sounds[0]
						mix(thump.stream,thump.pitch_scale)
				if not lane and k>=2 and yard.handling._feedback.tool_counts.x>0:
					var sound = yard.handling._feedback.sounds[3]
					mix(sound.stream,sound.pitch_scale)
					yard.handling._feedback.tool_counts.x = 0
				if frame%2==1:
					await RenderingServer.frame_post_draw
					shots.append(suite.stage.get_texture().get_image().save_jpg_to_buffer(.96))
				frame += 1
			print("ARC tool=",k," lane=",lane," start_x=",ready_x," lift=",high," step=",step," slip=",slips," arm=",arm," hit=",hit)
			suite.check(arm<.001 and slips<.001 and not yard._motion.active and not yard.handling.busy(),"completed "+names[k])
			if k==1:suite.check(hit==54 and yard.infected.hp==58,"axe hits once")
		if not lane:yard.quarry.cue.disconnect(mix)
		suite.check(frame==720,"rack timing")
	if not suite.failures:
		var strip := Image.create_empty(1584,352,false,Image.FORMAT_RGB8)
		for i in 360:
			for lane in 3:
				var img := Image.new()
				img.load_jpg_from_buffer(shots[lane*360+i])
				strip.blit_rect(img,Rect2i(0,0,528,352),Vector2i(lane*528,0))
			frames.append(strip.save_jpg_to_buffer(.94))
		suite.encode(frames,true,pcm)
	yard.command(KEY_F1)

func paired_frame(third:bool,lane:int,shot:int) -> void:
	var img:Image=suite.stage.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if review:
		img.resize(360,240,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img,Rect2i(0,0,360,240),Vector2i(shot*360,(lane*2+int(third))*240))
	elif not third:frames.append(img.save_jpg_to_buffer(.94))
	else:
		var n:=tick>>1
		var other:=Image.new()
		suite.check(other.load_jpg_from_buffer(frames[n])==OK,"eye frame")
		var pair:=Image.create_empty(1440,480,false,Image.FORMAT_RGB8)
		pair.blit_rect(other,Rect2i(0,0,720,480),Vector2i.ZERO)
		pair.blit_rect(img,Rect2i(0,0,720,480),Vector2i(720,0))
		frames[n]=pair.save_jpg_to_buffer(.94)

func save_paired_sheet(name:String,limit:=840) -> void:
	var data:=sheet.save_jpg_to_buffer(.92)
	if data.size()>limit*1024:data=sheet.save_jpg_to_buffer(.84)
	suite.check(data.size()>0 and data.size()<=limit*1024,"paired view budget")
	if data.size()>0 and data.size()<=limit*1024:
		var out:=FileAccess.open(suite.receipt.path_join(name),FileAccess.WRITE)
		suite.check(out!=null and out.store_buffer(data),"save paired views")
