# SPDX-License-Identifier: 0BSD
# Local F6/F8 comparison choreography CC0-1.0.
extends "swing_study.gd"

const Edge = preload("../addons/addon_character_calibration/anatomy/hatchet_contact.gd")
const SLOTS := [2,2,6,1]
const SPANS := [86,82,80,112]
const PRESS := [16,8,10,7]
const VIEWS := [[7,19,23,27,33,39,43,49,57,65,71,79],[13,25,33,35,41,57],
	[5,19,29,35,47,63],[5,13,19,23,27,31,35,37,39,43,47,51,55,61,73,83,93,105]]
var sounds := Vector3i.ZERO
var torch_path:Array[Transform3D] = []
var error := 0.

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	clip = "--civilian-flow-film" in owner.args
	review = "--civilian-flow-sheet" in owner.args
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.character.hands = true
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	place(yard,false)
	await suite.practice(yard,28)
	if clip:
		make_caption()
		pcm.resize(720*800)
		voice_check = preload("zombie_voice.gd").new()
		if not await voice_check.setup(owner,yard):return
	if review:sheet = Image.create_empty(1440,1120,false,Image.FORMAT_RGB8)
	for lane in 2:
		prior = "--civilian-flow-before" in owner.args or (lane==0 and clip)
		yard.archive_swings = prior
		yard._hand_tool_preset()
		if prior:
			yard.command(KEY_F6)
			yard.command(KEY_F6)
		if not yard.moving_grip or yard._motion.arc.style!=3:
			suite.check(false,"Heave preset")
			return
		for k in 4:
			await perform(yard,cost,k,lane)
		if not prior:
			yard._select_sample(2)
			await suite.practice(yard,35)
			for index in [1,0,3]:
				yard.command(KEY_F6)
				suite.check(yard._motion.arc.style==index,"no Crosscut in F6 cycle")
				if index==1:
					yard._select_sample(6)
					suite.check(yard._motion.arc.style==3,"torch keeps Heave")
					yard._select_sample(2)
					suite.check(yard._motion.arc.style==1,"restore hatchet setting")
		yard.command(KEY_F4)
		yard.command(KEY_F4)
		yard.command(KEY_F4)
		yard.command(KEY_F4)
		yard._select_sample(0)
		await suite.practice(yard,16)
	print("FLOW torch transform delta=",error)
	suite.check(error<.00001,"Heave torch unchanged across passes")
	if review:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		proof.sheet = sheet
		proof.save_sheet("handling-flow.jpg")
	if clip:
		voice_check.close(yard)
		print("FLOW audio=",peak_audio," voice=",voice_check.peak," cues=",cues," reactions=",voice_check.hits)
		suite.check(voice_check.hits==[120,480] and peak_audio<32767 and voice_check.peak<32767.,"confirmed hits")
		if not suite.failures:suite.encode(frames,true,pcm)
	yard.command(KEY_F1)

func perform(yard:Node,cost:RefCounted,k:int,lane:int) -> void:
	place(yard,k==1)
	yard._select_sample(SLOTS[k])
	if k==1:yard.infected.recovery = 2.
	if k==3 and (clip or lane):
		yard.character.look_yaw = PI-.51
		yard.character.look_pitch = -.388
	await suite.practice(yard,35)
	if k==3:
		yard.quarry.restore()
		if clip:yard.quarry.cue.connect(mix)
	if clip:
		caption.text = ("Previous" if prior else "Revised")+"    /    "+["Hatchet","Hatchet","Torch","Pickaxe"][k]
	var fx = yard.handling._feedback
	sounds = fx.tool_counts
	var tool:MeshInstance3D = yard.character.held_visual
	var head := Vector2.ZERO
	var heel := Vector2.ZERO
	var palm := Vector2.ZERO
	var old := Vector3.ZERO
	var speed := PackedFloat32Array()
	var centre := 0
	var right := 0
	var last := Engine.get_physics_frames()
	var lost := 0
	var step := 0.
	var gap := 0.
	var high := Vector3(-1.,-1.,-1.)
	var mark := -1
	var at := 0
	var onset:int = PRESS[k]
	var start:int = [0,86,168,248][k]
	var back := Vector2.ZERO
	var recovery := Vector2.ZERO
	var v:Camera3D = yard.view
	var size := Vector2(suite.stage.size)
	var parts = yard.body.parts
	var old_elbow := Vector3.ZERO
	var elbow_step := 0.
	var bend := 0.
	cost.start_cost()
	for i in SPANS[k]:
		await suite.physics_frame
		lost += Engine.get_physics_frames()-last-1
		last = Engine.get_physics_frames()
		tick = lane*360+start+i
		cost.begin_tick()
		if i==onset:yard.request_tool_strike()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		var inv := v.get_camera_transform().affine_inverse()
		var item := inv*tool.global_transform
		var point := item*tool.mesh.get_aabb().get_center()
		if k<2:
			point = item*((Edge.TOE+Edge.HEEL)*.5)
			var pos := v.unproject_position(tool.to_global((Edge.TOE+Edge.HEEL)*.5))/size
			if i==onset-1:
				head = pos
				heel = v.unproject_position(tool.to_global(Edge.HEEL))/size
				palm = v.unproject_position(parts.HandR.global_position)/size
			if i==onset+6:back = pos
			if i==onset+47:recovery = pos
			if pos.x>.5:right += 1
			if v.is_position_in_frustum(tool.to_global(Edge.TOE)):centre += 1
			if mark<0 and yard.infected.hp<100:mark = i
		elif k==2:
			if not lane:torch_path.append(item)
			else:
				error = maxf(error,item.origin.distance_to(torch_path[i].origin))
				for axis in 3:error = maxf(error,item.basis[axis].distance_to(torch_path[i].basis[axis]))
		else:
			var p = yard.pick
			point = item*p.TIP
			high = high.max(item*Vector3(-.012,.133,0.))
			gap = maxf(gap,parts.HandL.to_global(p.LEFT_SOCKET).distance_to(tool.to_global(p.haft.seat)))
			gap = maxf(gap,parts.HandR.to_global(p.Hatchet.SOCKET).distance_to(tool.to_global(p.haft.guide)))
			if i==onset+49:suite.check(Vector2(point.x,point.y).length()<.002,"point on sight")
			if mark<0 and yard.quarry.remaining<60:mark = i
			for side in 2:
				var fore:Node3D = parts.ForearmR if side else parts.ForearmL
				var wrist:Node3D = parts.HandR if side else parts.HandL
				bend = maxf(bend,wrist.basis.y.angle_to(wrist.position-fore.position))
			var elbow:Vector3 = inv*parts.ForearmR.global_position
			if i:
				elbow_step = maxf(elbow_step,elbow.distance_to(old_elbow))
				if elbow.distance_to(old_elbow)>.06:print("FLOW elbow i=",i," delta=",elbow.distance_to(old_elbow))
			old_elbow = elbow
		if i:
			step = maxf(step,point.distance_to(old))
			if i>=onset:speed.append(roundf(1000.*point.distance_to(old)))
		old = point
		if clip:
			for j in 3:
				if fx.tool_counts[j]>sounds[j]:
					var sound = fx.sounds[j+3]
					mix(sound.stream,sound.pitch_scale)
			sounds = fx.tool_counts
			voice_check.observe(yard.infected,tick,pcm)
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if clip:frames.append(suite.stage.get_texture().get_image().save_jpg_to_buffer(.94))
			if review and lane==0 and i in VIEWS[k]:
				var img:Image = suite.stage.get_texture().get_image()
				img.resize(240,160,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img,Rect2i(0,0,240,160),Vector2i(at%6*240,([0,2,3,4][k]+at/6)*160))
				at += 1
	cost.log_cost("FLOW cost")
	print("FLOW tool=",k," lane=",lane," head=",head," heel=",heel," palm=",palm," load=",back," return=",recovery," on_right=",right," toe_visible=",centre," step=",step," mark=",mark," lost=",lost)
	if k==3:
		if clip:yard.quarry.cue.disconnect(mix)
		print("FLOW pick high=",high," slip=",gap," bend=",bend," elbow jump=",elbow_step," speed mm/tick=",speed)
		suite.check(gap<.001 and high.z>.1 and high.y>.33,"overhead and seats")
		if not prior:
			suite.check(bend<1.2 and step<.125 and elbow_step<.06,"no abrupt elbow or wrist excursion")
			suite.check(Array(speed.slice(25,34)).min()>=13.,"carry motion through the crest")
			if mark<0:
				suite.check(Array(speed.slice(60,69)).min()>=5. and absf(speed[49]-speed[50])<10.,"continuous air recovery")
		# The pick samples contact on the next physics tick after the
		# presentation clock has reached frame 50.
		suite.check(mark==(57 if lane or clip else -1),"stone contact")
	if k<2:
		suite.check(mark==(34 if k else -1),"hatchet contact")
		if not prior:
			suite.check(head.x>.63 and head.y<.37 and palm.y<.84 and palm.x<.97,"hatchet higher and further right, wrist visible")
	suite.check(lost==0 and not yard.handling.busy() and not yard._motion.active,"complete stroke")
