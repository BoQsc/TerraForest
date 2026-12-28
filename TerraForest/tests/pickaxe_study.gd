# SPDX-License-Identifier: 0BSD
# First-person choreography and diagnostic views CC0-1.0.
extends RefCounted

const DT := 1./60.
const ATTEMPTS := [48,183,306,464,593]
const SHOTS := [29,65,81,91,97,103,111,125,155,177,197,219,227,233,237,241,249,263,287,323,351,355,361,373,403,451,479,503,513,519,529,553,607,641,655,687]
var frames:Array[PackedByteArray]
var pcm := PackedByteArray()
var sheet:Image
var suite:SceneTree
var tick := 0
var cues := 0
var peak_audio := 0

func mix(wave:AudioStreamWAV,pitch:float) -> void:
	cues += 1
	if pcm.is_empty():return
	var source := wave.data
	var cursor := 0.
	var pos := tick*800
	while pos<pcm.size() and (int(cursor)+1)*2<source.size():
		var offset := int(cursor)*2
		var value := lerpf(source.decode_s16(offset),source.decode_s16(offset+2),cursor-floorf(cursor))
		var sample := pcm.decode_s16(pos)+roundi(value*.89)
		peak_audio = maxi(peak_audio,absi(sample))
		pcm.encode_s16(pos,clampi(sample,-32767,32767))
		cursor += pitch
		pos += 2

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	var stage:SubViewport = owner.stage
	var before:bool = "--civilian-pick-before" in owner.args
	var film:bool = "--civilian-pick-film" in owner.args
	var review:bool = "--civilian-pick-sheet" in owner.args
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	yard.pick_trial = not before
	await suite.practice(yard,1)
	var foe = yard.infected
	yard._select_sample(0)
	yard.character.hands = true
	yard.character.look_yaw = PI+.35
	yard.character.look_pitch = -.10
	yard.player.reset_at(Vector3(-2.6,.004,2.8),PI+.35)
	yard.character.reset_pose()
	foe.restart()
	yard.command(KEY_F4)
	yard.command(KEY_F4)
	await suite.practice(yard,20)
	var memory := OS.get_static_memory_usage()
	var objects := Performance.get_monitor(Performance.OBJECT_COUNT)
	# Repeat identical geology, occlusion, fracture and draw work for the
	# one-handed control. This target exists only in this test and F1 B.
	if before:
		yard.quarry = preload("../addons/addon_character_calibration/anatomy/pick_stone.gd").new()
		yard.add_child(yard.quarry)
	yard._select_sample(1)
	await suite.practice(yard,38)
	print("PICK equip bytes=",OS.get_static_memory_usage()-memory," objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects)
	if not before:
		suite.check(yard.pick!=null and yard.pick.mounted and yard.presentation.gesture==yard.pick,"both hands fitted")
		if suite.failures:return
	var tool:MeshInstance3D = yard.character.held_visual
	suite.check(yard._can_use() and yard.body.gripping and yard.character.held_item==1,"held pickaxe")
	if suite.failures:return
	geometry(tool)
	if "--civilian-pick-grip" in owner.args:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		await proof.hand_review(yard,true,true)
		sheet = Image.create_empty(1600,1290,false,Image.FORMAT_RGB8)
		sheet.blit_rect(proof.sheet,Rect2i(0,0,1600,1024),Vector2i.ZERO)
		await right_handed(yard)
		proof.sheet = sheet
		proof.save_sheet("pick-grip.jpg")
		yard.command(KEY_F1)
		return
	if review:sheet = Image.create_empty(1800,1200,false,Image.FORMAT_RGB8)
	var voice = preload("zombie_voice.gd").new()
	if film:
		pcm.resize(720*800)
		if not await voice.setup(owner,yard):return
	if not before:yard.quarry.cue.connect(mix)
	var minerals:Array[int] = []
	var damage:Array[int] = []
	var hp_rock := 60
	var path := 0.
	var jump := 0.
	var last := Engine.get_physics_frames()
	var lost := 0
	var hp:int = foe.hp
	var hits := 0
	var previous := Vector3.ZERO
	var old := Vector3.ZERO
	var drift := PackedFloat32Array()
	var lengths := 0.
	var peak := 0
	var slips := Vector2.ZERO
	var bends := Vector2.ZERO
	var aim_error := 0.
	var right_side := 0
	var rests := 0
	var at := 0
	cost.start_cost()
	for i in 720:
		await suite.physics_frame
		tick = i
		lost += maxi(0,Engine.get_physics_frames()-last-1)
		last = Engine.get_physics_frames()
		if i==422:
			yard.character.look_yaw = PI
			yard.character.look_pitch = -.13
			yard.player.reset_at(Vector3(-2.6,.004,11.98),PI)
			# Cut to the lane with the pick still equipped. A station
			# reset would lower the arms for a fresh draw.
			foe.restart()
			voice.previous = 0
			voice.audio.clear()
			foe.rotation.y = 0.
			foe.recovery = 1.65
		if i<422:
			var turn := smoothstep(128.,179.,i)
			yard.character.look_yaw = lerpf(PI+.35,PI-.51,turn)
			yard.character.look_pitch = lerpf(-.10,-.388,turn)
		else:yard.character.look_pitch = -.13-.34*smoothstep(545.,593.,i)
		var start := Time.get_ticks_usec()
		cost.begin_tick()
		if i in ATTEMPTS:yard.request_tool_strike()
		yard._physics_process(DT)
		if before and i-50 in ATTEMPTS and not yard._motion.resisted:
			yard._motion.resisted = yard.quarry.strike(yard)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		peak = maxi(peak,Time.get_ticks_usec()-start)
		var local:Transform3D = yard.view.get_camera_transform().affine_inverse()*tool.global_transform
		var tip := local*Vector3(.123811,.124069,.000624)
		if not before and yard.pick:
			var pick = yard.pick
			var l:Node3D = yard.body.parts.HandL
			var r:Node3D = yard.body.parts.HandR
			var head := local*Vector3(-.012,.133,0.)
			if head.x>0.:right_side += 1
			if i in ATTEMPTS or i-31 in ATTEMPTS or i-101 in ATTEMPTS:
				rests += 1
				var front:Vector3 = local*pick.GUIDE
				suite.check(head.x>.13 and front.x>.035 and tip.x>.07,"right side carry, windup and recovery")
			slips.x = maxf(slips.x,l.to_global(pick.LEFT_SOCKET).distance_to(tool.to_global(pick.REAR)))
			slips.y = maxf(slips.y,r.to_global(pick.Hatchet.SOCKET).distance_to(tool.to_global(pick.GUIDE)))
			bends.x = maxf(bends.x,l.basis.y.angle_to(l.position-yard.body.parts.ForearmL.position))
			bends.y = maxf(bends.y,r.basis.y.angle_to(r.position-yard.body.parts.ForearmR.position))
			if i-49 in ATTEMPTS:
				aim_error = maxf(aim_error,Vector2(tip.x,tip.y).length())
		if yard.quarry.remaining!=hp_rock:
			hp_rock = yard.quarry.remaining
			minerals.append(i)
			print("PICK mine tick=",i," stone=",hp_rock," point=",yard.quarry.spot)
			suite.check(hp_rock==60-minerals.size()*30 and (before or yard.pick.response==yard.pick.STONE) and yard._motion.resisted,"stone bite")
		if i and i!=422:
			path += previous.distance_to(tip)
			jump = maxf(jump,previous.distance_to(tip))
		previous = tip
		for side in ["L","R"]:
			var p = yard.body.parts
			var elbow:Vector3 = p["Forearm"+side].position
			lengths = maxf(lengths,absf(p["Hand"+side].position.distance_to(elbow)-.26))
			lengths = maxf(lengths,absf(p["UpperArm"+side].position.distance_to(elbow)-.30))
		if i-49 in ATTEMPTS:old = tip
		if i-55 in ATTEMPTS:drift.append(old.distance_to(tip))
		if foe.hp!=hp:
			hits += 1
			damage.append(i)
			hp = foe.hp
			if not before:
				var sound:AudioStreamPlayer = yard.handling._feedback.sounds[0]
				mix(sound.stream,sound.pitch_scale)
				suite.check(yard.pick.response==yard.pick.FLESH and yard._motion.resisted,"confirmed flesh resistance")
			print("PICK zombie tick=",i," hp=",hp," body=",foe.actor.get_bone_name(foe.impact.bone)," range=",foe.distance)
		if film:voice.observe(foe,i,pcm)
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if film:frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
			if review and i in SHOTS:
				var cell := stage.get_texture().get_image()
				cell.resize(300,200,Image.INTERPOLATE_LANCZOS)
				cell.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(cell,Rect2i(0,0,300,200),Vector2i(at%6*300,at/6*200))
				at += 1
	cost.log_cost("PICK cost")
	print("PICK grip_error=",slips," wrist_radians=",bends," aim_error_m=",aim_error)
	print("PICK summary hp=",foe.hp," player=",foe.player_hp," hits=",hits," lost=",lost," high_us=",peak," path=",path," jump=",jump," arm_error=",lengths," after_100ms=",drift)
	suite.check(lost==0 and lengths<.001,"arm lengths and tick continuity")
	suite.check(damage==[514,643] and foe.hp==32 and foe.player_hp==100,"head then torso and no stray damage")
	suite.check(minerals==[233,356] and not yard.quarry.solid.collision_layer,"first fracture then spent stone")
	if not before:
		print("PICK cues=",cues," mix_peak=",peak_audio," voice_peak=",voice.peak," reactions=",voice.hits," right_ticks=",right_side," marks=",rests)
		suite.check(right_side>610 and rests==15,"right-handed silhouette")
		suite.check(cues==12 and yard.handling._feedback.counts.x==2,"five swings, two stone, break, two hits and two pulls")
		suite.check(slips.length()<.001 and aim_error<.001 and jump<.105 and maxf(bends.x,bends.y)<.85,"rigid grip, centered point, wrist angles and continuous path")
		suite.check(drift[0]>.24 and maxf(drift[1],drift[2])<.025 and minf(drift[3],drift[4])>.04 and maxf(drift[3],drift[4])<.10,"free, granite and flesh follow-through")
	if film:
		suite.check(voice.hits==damage and peak_audio<32767 and voice.peak<32767 and voice.peak>4000,"audible reactions, unclipped transients")
		voice.close(yard)
	if review:
		var proof = preload("handling_study.gd").new()
		proof.receipt = owner.receipt
		proof.suite = suite
		proof.sheet = sheet
		proof.save_sheet("pickaxe.jpg")
	if film and not suite.failures:suite.encode(frames,true,pcm)
	if not before and not review and not film:
		var original:Mesh = yard.pick._open
		yard.command(KEY_T)
		await suite.practice(yard,36)
		suite.check(yard.quarry.remaining==60 and yard.quarry.solid.collision_layer==1 and yard.pick.mounted,"T restores stone and two hands")
		yard.request_tool_strike()
		await suite.practice(yard,11)
		yard._select_sample(0)
		await suite.practice(yard,24)
		suite.check(not yard.pick.mounted and not yard._motion.active and yard.character.study_hands.rest.left==original,"release guide on interrupted swing")
		yard._select_sample(1)
		await suite.practice(yard,32)
		suite.check(yard.pick.mounted and yard.presentation.gesture==yard.pick,"re-equip pick")
		yard.command(KEY_F4)
		await suite.practice(yard,6)
		suite.check(not yard.pick.mounted and yard.character.study_hands.rest.left==original and yard.presentation.gesture==null,"C restores ordinary grip")
	yard.command(KEY_F1)
	suite.check(yard.pick==null and yard.quarry==null,"remove pick and sample on exit")

func right_handed(yard:Node) -> void:
	# Check actual camera space. The weapon's parenting alone cannot tell
	# which side a player sees. Stay at the quiet end of the lane.
	for index in [1,2,3,4,5,6,7,0]:
		yard._select_sample(index)
		await suite.practice(yard,34)
		var hand:MeshInstance3D = yard.body.parts.HandR
		var tool:MeshInstance3D = yard.character.held_visual
		var centre := Vector2.ZERO
		var wrist := Vector2.ZERO
		for i in 2:
			if i:
				if index:yard.request_tool_strike()
				else:yard.request_straight()
				await suite.practice(yard,4)
			var sight:Transform3D = yard.view.get_camera_transform().affine_inverse()
			wrist[i] = (sight*hand.global_position).x
			var object := tool if index else hand
			centre[i] = ((sight*object.global_transform)*object.mesh.get_aabb().get_center()).x
			await RenderingServer.frame_post_draw
			var pic:Image = suite.stage.get_texture().get_image()
			pic.resize(200,133,Image.INTERPOLATE_LANCZOS)
			pic.convert(Image.FORMAT_RGB8)
			sheet.blit_rect(pic,Rect2i(0,0,200,133),Vector2i(index*200,1024+133*i))
		print("PICK right slot=",index," wrist=",wrist," centre=",centre)
		suite.check(minf(centre.x,centre.y)>0. and minf(wrist.x,wrist.y)>0.,"right side ready and start for "+str(index))

func geometry(tool:MeshInstance3D) -> void:
	var mesh := tool.mesh
	print("PICK rack bounds=",mesh.get_aabb()," transform=",tool.transform)
	for s in mini(3,mesh.get_surface_count()):
		var vertices:PackedVector3Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
		var left := vertices[0]
		var right := vertices[0]
		var top := vertices[0]
		for v in vertices:
			if v.x<left.x:left = v
			if v.x>right.x:right = v
			if v.y>top.y:top = v
		print("PICK mesh=",s," low_x=",left," high_x=",right," top=",top)
		var faces:PackedInt32Array = mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX] if mesh.surface_get_arrays(s)[Mesh.ARRAY_INDEX]!=null else PackedInt32Array()
		var seats := []
		for height in [-.15,-.13,-.11,-.09,-.07,-.05,-.03,-.01,.01,.03,.05,.07]:
			var bounds := Rect2()
			var first := true
			for j in range(0,faces.size() if faces.size() else vertices.size(),3):
				for k in 3:
					var a := vertices[faces[j+k] if faces.size() else j+k]
					var b := vertices[faces[j+(k+1)%3] if faces.size() else j+(k+1)%3]
					if (a.y<height)==(b.y<height):continue
					var point := a.lerp(b,(height-a.y)/(b.y-a.y))
					var pos := Vector2(point.x,point.z)
					bounds = Rect2(pos,Vector2.ZERO) if first else bounds.expand(pos)
					first = false
			seats.append(Vector3i(roundi(bounds.get_center().x*1000),roundi(bounds.size.x*1000),roundi(bounds.size.y*1000)))
		print("PICK shaft mm ",seats)
