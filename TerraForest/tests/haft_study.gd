# SPDX-License-Identifier: 0BSD
# Original choreography CC0-1.0. Compare identical air, quarry and enemy inputs.
extends "swing_study.gd"

const SAMPLE := [7,21,29,33,37,41,45,49,53,55,57,59,61,65,73,83,97,109,181,189,299,305,315,335]

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	clip = "--civilian-haft-film" in owner.args
	review = "--civilian-haft-sheet" in owner.args
	prior = "--civilian-haft-before" in owner.args
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.character.hands = true
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	place(yard,false)
	await suite.practice(yard,28)
	yard._select_sample(1)
	await suite.practice(yard,36)
	if prior:yard.command(KEY_F6)
	var near:float = yard.view.near
	var memory := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	if not prior:yard.command(KEY_F8)
	await suite.practice(yard,24)
	print("HAFT equip bytes=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	var proof = preload("handling_study.gd").new()
	proof.suite = suite
	proof.receipt = owner.receipt
	if "--civilian-haft-grip" in owner.args:
		yard.request_tool_strike()
		await suite.practice(yard,9)
		suite.check(yard.body.parts.HandL.get_blend_shape_value(0)>.8,"lower hand releases to feed")
		check_grip(yard.body)
		await proof.hand_review(yard,true,true)
		proof.save_sheet("hands-haft.jpg")
		yard.command(KEY_F1)
		return
	if clip:
		pcm.resize(720*800)
		voice_check = preload("zombie_voice.gd").new()
		if not await voice_check.setup(owner,yard):return
		make_caption()
		yard.quarry.cue.connect(mix)
	if review:sheet = Image.create_empty(1440,1280,false,Image.FORMAT_RGB8)
	await take(yard,cost,0)
	yard.command(KEY_F7)
	# F7 can mount the axe synchronously. In that case the saved lens
	# on its fresh mount must be the one released by the pickaxe.
	var restored:float = yard.pick.haft.near if not prior and yard.pick.mounted else yard.view.near
	suite.check(is_equal_approx(restored,near),"pick clipping plane restored")
	await take(yard,cost,1)
	if review:
		proof.sheet = sheet
		proof.save_sheet("haft.jpg")
	if clip:
		voice_check.close(yard)
		print("HAFT sound peak=",peak_audio," voice=",voice_check.peak," hurt=",voice_check.hits," cues=",cues)
		suite.check(voice_check.hits==[300,537,654] and peak_audio<32767 and voice_check.peak<32767.,"confirmed blows")
		if not suite.failures:suite.encode(frames,true,pcm)
	if not prior and not clip and not review:await switch_tools(yard)
	yard.command(KEY_F1)
	suite.check(is_equal_approx(yard.view.near,near),"exit restores clipping plane")

func switch_tools(yard:Node) -> void:
	var standard:Mesh = yard.character.study_hands.shaft_guide()
	yard.command(KEY_F7)
	for slot in [2,6]:
		place(yard,false)
		yard._select_sample(slot)
		await suite.practice(yard,40)
		for mode in [1,2,3,0]:
			yard.command(KEY_F6)
			suite.check(not yard.pick.mounted and not yard.long_axe and yard._motion.arc.style==mode,"one-handed cycle")
			suite.check(yard.body.parts.HandR.get_blend_shape_count()==0 and yard.body.parts.HandL.mesh!=standard,"release sliding hands")
			yard.request_tool_strike()
			suite.check(yard.handling.busy() if slot==2 else yard._motion.active,"one-handed swing started")
			await suite.practice(yard,104)
			suite.check(not yard._motion.active and not yard.handling.busy(),"one-handed swing completed")
	yard._select_sample(1)
	await suite.practice(yard,30)
	yard.command(KEY_F8)
	await suite.practice(yard,2)
	suite.check(yard.pick.mounted and not yard.pick.haft and yard.body.parts.HandL.mesh==standard,"original grip restored")
	yard._hand_tool_preset()
	await suite.practice(yard,12)
	suite.check(yard.character.held_item==2 and yard._motion.arc.style==1 and yard.moving_grip and not yard.long_axe,"hatchet preset")
	print("HAFT tools hatchet and torch, four settings each, then original pick")

func check_grip(body:Node) -> void:
	var mesh:ArrayMesh = body.parts.HandR.mesh
	var layout = body.grip_skin
	var right:Array = mesh.surface_get_blend_shape_arrays(0)[0]
	var left:Array = body.parts.HandL.mesh.surface_get_blend_shape_arrays(0)[0]
	var seam := 0.
	var mirror := 0.
	for field in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL]:
		var data:PackedVector3Array = right[field]
		for i in layout.duplicates.size():
			seam = maxf(seam,data[layout.vertex_count+i].distance_to(data[layout.duplicates[i]]))
		for i in data.size():mirror = maxf(mirror,(Basis.FLIP_X*data[i]).distance_to(left[field][i]))
	print("HAFT paired seam=",seam," mirror=",mirror)
	suite.check(seam<.0001 and mirror<.0003,"no detached thumb or asymmetric target")

func take(yard:Node,cost:RefCounted,lane:int) -> void:
	place(yard,false)
	yard.quarry.restore()
	if clip:caption.text = "Two-handed axe" if lane else "Pickaxe"
	await suite.practice(yard,30)
	var p = yard.pick
	suite.check(p.mounted and p.axe==bool(lane),"two-handed mount")
	if not prior:suite.check(p.haft!=null,"F8")
	if suite.failures:return
	var tool:MeshInstance3D = yard.character.held_visual
	var parts = yard.body.parts
	var old := Vector3.ZERO
	var step := 0.
	var slips := 0.
	var arm := 0.
	var bend := Vector2.ZERO
	var high := Vector3(-1.,-1.,-1.)
	var angle := 0.
	var gap := Vector2(1.,0.)
	var rear := Vector2(1.,-1.)
	var markers:Array[int] = []
	var hits:int = yard.infected.hp
	var hit_rock:int = yard.quarry.remaining
	var lost := 0
	var at := 0
	var last := Engine.get_physics_frames()
	var right := 0
	var after := PackedFloat32Array()
	var strike := Vector3.ZERO
	var contact := 43 if lane else 49
	var torso := lane==1 and clip
	var edge:Vector3 = preload("../addons/addon_character_calibration/anatomy/long_axe.gd").EDGE if lane else p.TIP
	var top := Vector3.ZERO
	cost.start_cost()
	for i in 360:
		await suite.physics_frame
		lost += Engine.get_physics_frames()-last-1
		last = Engine.get_physics_frames()
		tick = lane*360+i
		if i==238 or (torso and i==119):
			place(yard,true)
			hits = yard.infected.hp
			if i==119:yard.character.look_pitch = -.38
		if i<238 and not lane:
			var turn := smoothstep(98.,134.,i)
			yard.character.look_yaw = lerpf(PI+.35,PI-.51,turn)
			yard.character.look_pitch = lerpf(-.10,-.388,turn)
		cost.begin_tick()
		if i in START:yard.request_tool_strike()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		var inv:Transform3D = yard.view.get_camera_transform().affine_inverse()
		var item := inv*tool.global_transform
		var tip:Vector3 = item*edge
		var head := item*Vector3(-.012,.133,0.)
		var front:Vector3 = inv*parts.HandR.to_global(p.Hatchet.SOCKET)
		var butt:Vector3 = inv*parts.HandL.to_global(p.LEFT_SOCKET)
		if head.x>0.:right += 1
		var guide:Vector3 = p.GUIDE if prior else p.haft.guide
		var seat:Vector3 = p.REAR if prior else p.haft.seat
		if i<12+contact:
			high = high.max(Vector3(front.y,butt.y,head.y))
			if head.z>top.z or i==0:top = head
			angle = maxf(angle,rad_to_deg(item.basis.y.angle_to(Vector3.FORWARD)))
		if i and i!=238 and not (torso and i==119):step = maxf(step,tip.distance_to(old))
		old = tip
		var span := front.distance_to(butt)
		gap = Vector2(minf(span,gap.x),maxf(span,gap.y))
		rear = Vector2(minf(seat.y,rear.x),maxf(seat.y,rear.y))
		slips = maxf(slips,maxf(butt.distance_to(item*seat),front.distance_to(item*guide)))
		for side in 2:
			var upper:Node3D = parts.UpperArmR if side else parts.UpperArmL
			var fore:Node3D = parts.ForearmR if side else parts.ForearmL
			var wrist:Node3D = parts.HandR if side else parts.HandL
			arm = maxf(arm,maxf(absf(fore.position.distance_to(upper.position)-.30),absf(wrist.position.distance_to(fore.position)-.26)))
			var flex := wrist.basis.y.angle_to(wrist.position-fore.position)
			bend[side] = maxf(bend[side],flex)
			if review and i in [31,36,40,44,48,53,60,61,64,69,76,83]:
				print("FIT ",lane," ",i," ",side," ",snappedf(rad_to_deg(flex),.1)," elbow=",inv*fore.global_position," hand=",inv*wrist.global_position," axis=",inv.basis*wrist.global_basis.y)
		if i-contact in START:
			strike = tip
			suite.check(Vector2(tip.x,tip.y).length()<.002,"edge on sight")
		if i-contact-6 in START:after.append(tip.distance_to(strike))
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
			if review and i in SAMPLE:
				var img:Image = suite.stage.get_texture().get_image()
				img.resize(240,160,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img,Rect2i(0,0,240,160),Vector2i(at%6*240,lane*640+at/6*160))
				at += 1
	cost.log_cost("HAFT cost")
	print("HAFT lane=",lane," high=",high," rearward=",top," deg=",angle," right=",right," bend=",bend," slip=",slips," arm=",arm," jump=",step)
	print("HAFT marks=",markers," hp=",hits," stone=",hit_rock," lost=",lost," after=",after," gap=",gap," rear=",rear)
	var expected := [177,294] if torso else ([294] if lane else [183,300])
	suite.check(markers==expected and hits==58 and lost==0,"contacts and ticks")
	suite.check(arm<.001 and slips<.001,"fixed bones and fitted palms")
	if not prior:
		suite.check(gap.x>.102 and gap.y-gap.x>.13 and (rear.y-rear.x)*p.SCALE>.04,"separate grip travel")
		suite.check(right>294 and bend.x<1.2 and bend.y<1.2,"right side and wrist limits")
		suite.check(top.z>0. and high.z>.33 and angle>117. and high.y>.015 if not lane else angle>95.,"load past vertical")
		suite.check(step<.19 and after[0]>.25 and after[2]>.035 and after[2]<.115,"continuous cut and resistance")
		if not lane:suite.check(after[1]<.03 and hit_rock==30,"arrest on granite")
