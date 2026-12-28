# SPDX-License-Identifier: 0BSD
# Original calibration choreography CC0-1.0.
extends "swing_study.gd"

const PRESS := 10
const POSE := [7,25,33,35,37,39,41,43,45,47,49,51,53,57,61,67,77,93]
var contact_tick := PRESS+37
var sound_ticks:Array[int] = []

func heard(_wave:AudioStreamWAV,_rate:float) -> void:
	sound_ticks.append(tick)

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	prior = "--civilian-drive-before" in owner.args
	review = "--civilian-drive-sheet" in owner.args
	if prior:contact_tick = PRESS+49
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.character.hands = true
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	place(yard,false)
	await suite.practice(yard,28)
	yard._pick_preset()
	await suite.practice(yard,38)
	suite.check(yard.pick.mounted and yard.pick.haft and not yard.pick.axe,"F8 pick")
	if suite.failures:return
	suite.check(yard.pick.haft.quick,"F8 release enabled")
	if prior:yard.pick.haft.quick = false
	yard.quarry.cue.connect(heard)
	if review:sheet = Image.create_empty(1296,1296,false,Image.FORMAT_RGB8)
	for lane in 3:await stroke(yard,cost,lane)
	if not prior:await uneven_draws(yard)
	if review:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		proof.sheet = sheet
		proof.save_sheet("pick-drive.jpg")
	yard.command(KEY_F1)

func stroke(yard:Node,cost:RefCounted,lane:int) -> void:
	place(yard,lane==2)
	yard.quarry.restore()
	if lane==1:
		yard.character.look_yaw = PI-.51
		yard.character.look_pitch = -.388
	if lane==2:yard.infected.recovery = 2.
	await suite.practice(yard,32)
	sound_ticks.clear()
	var p = yard.pick
	var v:Camera3D = yard.view
	var tool:MeshInstance3D = yard.character.held_visual
	var parts = yard.body.parts
	var old := Vector3.ZERO
	var old_hand := Vector2.ZERO
	var old_lower := Vector2.ZERO
	var old_tip := Vector2.ZERO
	var last := Engine.get_physics_frames()
	var lost := 0
	var high := Vector3(-1.,-1.,-1.)
	var elbow := Vector3.ZERO
	var jump := 0.
	var bend := 0.
	var slip := 0.
	var at := 0
	var mark := -1
	var before := Vector3.ZERO
	var past := Vector3.ZERO
	var turn := 0.
	var runout := 0.
	var tip_mm := PackedFloat32Array()
	var head_px := PackedFloat32Array()
	var visible_from := -1
	var grip_px := PackedFloat32Array()
	var lower_px := PackedFloat32Array()
	cost.start_cost()
	for i in 120:
		await suite.physics_frame
		lost += Engine.get_physics_frames()-last-1
		last = Engine.get_physics_frames()
		tick = i
		cost.begin_tick()
		if i==PRESS:yard.request_tool_strike()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		var inv := v.get_camera_transform().affine_inverse()
		var item := inv*tool.global_transform
		var point:Vector3 = item*p.TIP
		var upper:Vector3 = parts.HandR.to_global(p.Hatchet.SOCKET)
		var lower:Vector3 = parts.HandL.to_global(p.LEFT_SOCKET)
		var front := v.unproject_position(upper)
		var rear := v.unproject_position(lower)
		var tip := v.unproject_position(tool.to_global(p.TIP))
		high = high.max(item*Vector3(-.012,.133,0.))
		slip = maxf(slip,upper.distance_to(tool.to_global(p.haft.guide)))
		slip = maxf(slip,lower.distance_to(tool.to_global(p.haft.seat)))
		for side in 2:
			var fore:Node3D = parts.ForearmR if side else parts.ForearmL
			var wrist:Node3D = parts.HandR if side else parts.HandL
			bend = maxf(bend,wrist.basis.y.angle_to(wrist.position-fore.position))
		var now:Vector3 = inv*parts.ForearmR.global_position
		if i:jump = maxf(jump,now.distance_to(elbow))
		elbow = now
		if i>=contact_tick-14 and i<=contact_tick+10:
			if visible_from<0 and point.z<0. and suite.stage.get_visible_rect().has_point(tip):
				visible_from = head_px.size()
			tip_mm.append(snappedf(1000.*point.distance_to(old),.1))
			head_px.append(snappedf(tip.distance_to(old_tip),.1))
			grip_px.append(snappedf(front.distance_to(old_hand),.1))
			lower_px.append(snappedf(rear.distance_to(old_lower),.1))
			if not lane:print("DRIVE sample ",i-contact_tick," ",point," ",front," ",rear," ",tip," guide=",inv*upper," butt=",inv*lower)
		if i==contact_tick:
			before = point-old
			past = point
			suite.check(Vector2(point.x,point.y).length()<.002,"point on sight %d %s" % [lane,point])
		if i==contact_tick+1:turn = rad_to_deg(before.angle_to(point-old))
		if i==contact_tick+6:runout = past.distance_to(point)
		if mark<0 and (yard.infected.hp<100 or yard.quarry.remaining<60):mark = i
		old = point
		old_hand = front
		old_lower = rear
		old_tip = tip
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if review and i in POSE:
				var img:Image = suite.stage.get_texture().get_image()
				img.resize(216,144,Image.INTERPOLATE_LANCZOS)
				img.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(img,Rect2i(0,0,216,144),Vector2i(at%6*216,(lane*3+at/6)*144))
				at += 1
	cost.log_cost("DRIVE cost")
	print("DRIVE lane=",lane," hit=",mark," cues=",sound_ticks," travel=",runout," kink=",turn," elbow=",jump," bend=",bend," slip=",slip," high=",high," lost=",lost)
	if not lane:
		print("DRIVE tip_mm=",tip_mm)
		print("DRIVE front_px=",grip_px)
		print("DRIVE rear_px=",lower_px)
		print("DRIVE tip_px=",head_px)
	suite.check(mark==(-1 if not lane else contact_tick) and lost==0,"contact tick")
	suite.check(high.z>.1 and high.y>.33 and slip<.001 and jump<.06 and bend<1.2,"overhead and seats")
	suite.check(yard.infected.hp==(58 if lane==2 else 100) and yard.quarry.remaining==(30 if lane==1 else 60),"single hit")
	var hit := contact_tick
	var expected := [hit-8]
	if lane:expected.append(hit+(12 if lane==2 else 0))
	suite.check(sound_ticks==expected and not yard._motion.active,"cues and recovery")
	# The point re-enters the image three ticks before impact. Measure
	# both grips during the earlier approach as well as that crossing.
	suite.check(visible_from>=0 and visible_from<=11,"visible approach")
	for j in range(9,15):
		suite.check(tip_mm[j]>tip_mm[j-1] and (j<=visible_from or head_px[j]>head_px[j-1]) and
			grip_px[j]>grip_px[j-1] and lower_px[j]>lower_px[j-1],"accelerate through contact %d %d" % [lane,j])
	if not prior:
		suite.check(grip_px[9]>20. and lower_px[9]>8. and tip_mm[14]>190. and head_px[14]>80.,"committed throw")
	if not lane:
		suite.check(absf(grip_px[15]-grip_px[14])<4. and absf(lower_px[15]-lower_px[14])<4. and
			absf(tip_mm[15]-tip_mm[14])<12. and turn<12. and runout>.45,"continuous miss")
		for j in range(16,25 if prior else 21):suite.check(tip_mm[j]<tip_mm[j-1],"smooth runout")
	else:
		suite.check(runout<(.03 if lane==1 else .1),"impact resistance")
		if not prior and lane==2:suite.check(tip_mm[15]>32.,"immediate bite")

# Outside the measured strokes, skip draws through contact and sample other
# ticks twice. Only physics can resolve the strike or advance its time.
func uneven_draws(yard:Node) -> void:
	place(yard,false)
	yard.character.look_yaw = PI-.51
	yard.character.look_pitch = -.388
	yard.quarry.restore()
	await suite.practice(yard,30)
	yard.character.interpolate_motion = true
	sound_ticks.clear()
	for i in range(1,106):
		await suite.physics_frame
		tick = i
		if i==1:yard.request_tool_strike()
		yard._physics_process(DT)
		if i%2:
			for draw in 2:
				yard.character.present(1.,DT*.5)
				yard.animate_hands(DT*.5)
		suite.check(yard.quarry.remaining==(60 if i<38 else 30),"single physics contact")
		if i<84:suite.check(absf(yard._motion.elapsed-i*DT)<.00001,"draw-independent clock")
		else:suite.check(not yard._motion.active,"recovery on time")
	suite.check(sound_ticks==[30,38],"uneven draw cues")
	yard.character.interpolate_motion = false
