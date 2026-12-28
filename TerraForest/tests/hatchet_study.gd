# SPDX-License-Identifier: 0BSD
# Local F1 hatchet study. Original choreography and diagnostic views CC0-1.0.
extends RefCounted

const DT := 1./60.
const TICKS := 720
const ATTEMPTS := [55,243,374,507]
# Three 24-frame crops. Cut at even physics ticks to keep audio aligned.
const CLOSEUPS := [250,382,514]
const SECTION := 48
const HEEL := Vector3(.06359,.081904,0.)
const TOE := Vector3(.06359,.170422,0.)
var before := false
var film := false
var review := false
var suite:SceneTree
var stage:SubViewport
var frames:Array[PackedByteArray]
var pcm := PackedByteArray()
var cues := Vector3i.ZERO
var hurts := 0
var sheet:Image

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	stage = owner.stage
	before = "--civilian-hatchet-before" in owner.args
	var excerpt:bool = "--civilian-hatchet-contact" in owner.args
	var detail:bool = "--civilian-hatchet-detail" in owner.args
	var vocal:bool = "--civilian-voice" in owner.args or "--civilian-voice-film" in owner.args
	var first_tick := 224 if excerpt else 0
	var end_tick := first_tick+360 if excerpt else TICKS
	film = excerpt or detail or "--civilian-hatchet-film" in owner.args or "--civilian-voice-film" in owner.args
	review = "--civilian-hatchet-sheet" in owner.args
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	await suite.practice(yard,1)
	yard._select_sample(0)
	yard.character.hands = true
	yard.character.look_yaw = PI
	yard.character.look_pitch = -.13
	yard.player.reset_at(Vector3(-2.6,.004,8.35),PI)
	yard.character.reset_pose()
	if not before:
		yard.command(KEY_F4)
		yard.command(KEY_F4)
	await suite.practice(yard,20)
	yard._select_sample(2)
	if "--civilian-hatchet-grip" in owner.args:
		await suite.practice(yard,40)
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = owner.receipt
		await proof.hand_review(yard,true)
		return
	if film:pcm.resize(TICKS*800)
	if review:sheet = Image.create_empty(1600,1296,false,Image.FORMAT_RGB8)
	var foe = yard.infected
	var review_voice:RefCounted
	if vocal:
		review_voice = load("res://tests/zombie_voice.gd").new()
		if not await review_voice.setup(owner,yard):return
	var old_hp:int = foe.hp
	var strikes := 0
	var last := Engine.get_physics_frames()
	var lost := 0
	var max_error := 0.
	var max_bend := 0.
	var edge_gap := 0.
	var prior := Vector3.ZERO
	var path := 0.
	var max_step := 0.
	var peak := 0
	var equip_us := 0
	var high_tick := 0
	var marks := 0
	var contacts:Array[String] = []
	var pivot := Vector3.ZERO
	var drift:Array[float] = []
	var at := 0
	var attachment := Transform3D.IDENTITY
	var slip := 0.
	var max_upper := 0.
	var snapshots := [25,81,91,237,265,269,271,273,277,283,289,301,339,371,399,401,403,407,411,415,421,453,531,533,535,539,543,549,555,665]
	var last_damage := -100
	var spray_ticks := 0
	var spray_gap := 0.
	var source := Vector3.ZERO
	var hand:MeshInstance3D = yard.body.parts.HandR
	var fore:MeshInstance3D = yard.body.parts.ForearmR
	var tool:Node3D = yard.character.held_visual
	suite.check(tool!=null and yard.character.held_item==2 and foe.gait.upright_build,"lab hatchet and upright Zombie A")
	if suite.failures:return
	cost.start_cost()
	for i in TICKS:
		await suite.physics_frame
		lost += maxi(0,Engine.get_physics_frames()-last-1)
		last = Engine.get_physics_frames()
		var start := Time.get_ticks_usec()
		cost.begin_tick()
		var low := smoothstep(328.,366.,i)*(1.-smoothstep(432.,484.,i))
		yard.character.look_pitch = -.13-.30*low
		if i in ATTEMPTS:
			suite.check(yard._can_use() and yard.body.gripping,"fitted first-person hatchet ready")
			if before:yard._motion.start(yard.character,false)
			else:yard.request_tool_strike()
		yard._physics_process(DT)
		yard.character.present(1.,DT)
		yard.animate_hands(DT)
		cost.end_tick()
		var us := Time.get_ticks_usec()-start
		if i<8:equip_us = maxi(equip_us,us)
		if us>peak:
			high_tick = i
			peak = us
		var edge:Vector3 = yard.view.to_local(tool.to_global((TOE+HEEL)*.5))
		if i==25:attachment = tool.transform
		if i>25:
			max_upper = maxf(max_upper,absf(yard.body.parts.UpperArmR.position.distance_to(fore.position)-.30))
			slip = maxf(slip,attachment.origin.distance_to(tool.transform.origin)+attachment.basis.x.distance_to(tool.transform.basis.x))
			max_error = maxf(max_error,absf(hand.position.distance_to(fore.position)-.26))
			max_bend = maxf(max_bend,hand.basis.y.angle_to(hand.position-fore.position))
			path += edge.distance_to(prior)
			max_step = maxf(max_step,edge.distance_to(prior))
		prior = edge
		if i-(33 if before else 26) in ATTEMPTS:
			pivot = edge
			var a:Vector2 = yard.view.unproject_position(tool.to_global(HEEL))
			var b:Vector2 = yard.view.unproject_position(tool.to_global(TOE))
			var centre := Vector2(stage.size)*.5
			var gap := centre.distance_to(Geometry2D.get_closest_point_to_segment(centre,a,b))
			edge_gap = maxf(edge_gap,gap)
			marks += 1
			print("AXE mark tick=",i," range=",foe.distance," pixel_gap=",gap," edge=",edge)
		if i-(39 if before else 32) in ATTEMPTS:drift.append(pivot.distance_to(edge))
		if foe.hp!=old_hp:
			last_damage = i
			contacts.append(foe.actor.get_bone_name(foe.impact.bone))
			print("AXE landed tick=",i," part=",foe.actor.get_bone_name(foe.impact.bone)," hp=",foe.hp," range=",foe.distance," player=",foe.player_hp)
			old_hp = foe.hp
			strikes += 1
		if not before:
			var fx = yard.handling.hatchet.contact
			suite.check(fx.bursts==strikes and fx.stain.visible==(strikes>0),"only fresh damage marks the blade")
			suite.check(fx.spray.visible==(i-last_damage<20),"spray starts on damage and expires")
			if fx.spray.visible:
				if last_damage==i:
					source = fx.spray.global_position
					var offset:Vector3 = source-foe.impact.point
					suite.check(offset.length()<=.23 and offset.dot(yard.view.global_position-source)>0.,"spray near struck part")
					var spot:Vector2 = yard.view.unproject_position(source)
					var heel:Vector2 = yard.view.unproject_position(tool.to_global(HEEL))
					var toe:Vector2 = yard.view.unproject_position(tool.to_global(TOE))
					print("AXE site tick=",i," shift=",offset.length()," gap=",spot.distance_to(Geometry2D.get_closest_point_to_segment(spot,heel,toe)))
					spray_gap = maxf(spray_gap,spot.distance_to(Geometry2D.get_closest_point_to_segment(spot,heel,toe)))
				suite.check(fx.spray.global_position.is_equal_approx(source),"detached spray stays in world space")
				spray_ticks += 1
		if film and yard.handling.carrying:mix(i,yard.handling._feedback)
		if vocal:review_voice.observe(foe,i,pcm)
		if i%2==1:
			await RenderingServer.frame_post_draw
			cost.sample_draw()
			if detail:
				for start_tick in CLOSEUPS:
					if i>=start_tick and i<start_tick+SECTION:
						frames.append(stage.get_texture().get_image().get_region(Rect2i(120,80,480,320)).save_jpg_to_buffer(.94))
			elif film and i>=first_tick and i<end_tick:frames.append(stage.get_texture().get_image().save_jpg_to_buffer(.94))
			if review and i in snapshots:
				var cell := stage.get_texture().get_image()
				cell.resize(320,216,Image.INTERPOLATE_LANCZOS)
				cell.convert(Image.FORMAT_RGB8)
				sheet.blit_rect(cell,Rect2i(0,0,320,216),Vector2i((at%5)*320,floori(at/5.)*216))
				at += 1
	cost.log_cost("AXE cost")
	print("AXE summary hp=",foe.hp," player=",foe.player_hp," hits=",strikes," guards=",foe.guards," rays=",foe.probes," routes=",foe.work," lost=",lost," high_us=",peak)
	print("AXE pose path=",path," jump=",max_step," fore=",max_error," bend=",max_bend," pixels=",edge_gap)
	suite.check(lost==0 and marks==4 and max_error<.001,"four actions without skipped physics ticks or forearm stretch")
	print("AXE after_100ms=",drift," upper_error=",max_upper," slip=",slip," high_tick=",high_tick," equip_us=",equip_us)
	suite.check(max_upper<.0001 and slip<.00001 and max_bend<.19 and edge_gap<3.,"grip, elbow and blade registration")
	if review:
		var proof = preload("handling_study.gd").new()
		proof.receipt = owner.receipt
		proof.suite = suite
		proof.sheet = sheet
		proof.save_sheet("hatchet.jpg")
	if before:return
	var stroke = yard.handling.hatchet
	print("AXE bursts=",stroke.contact.bursts," live_ticks=",spray_ticks," drops=",stroke.contact.COUNT," gap_px=",spray_gap)
	suite.check(spray_gap<.012*stage.size.y,"burst originates at the visible cutting edge")
	suite.check(spray_ticks==60 and not stroke.contact.spray.visible,"bounded impact effects")
	var fx = yard.handling._feedback
	print("AXE cues=",fx.tool_counts," damage=",fx.counts," parts=",contacts)
	suite.check(stroke.hits==3 and stroke.misses==1 and fx.tool_counts==Vector3i(4,3,3),"whoosh each swing, contact and removal only on a hit")
	suite.check(contacts==["Head","Chest","Head"] and foe.hp==0,"high, low and finishing strikes")
	suite.check(drift[0]>.12 and maxf(drift[1],maxf(drift[2],drift[3]))<.065,"long miss and short resisted travel")
	if vocal:
		review_voice.check_round(foe)
		if not suite.failures:review_voice.sample_bank(foe.voice,film)
		if not film:await review_voice.check_states(yard)
	if film and not suite.failures:
		if detail:
			var audio := PackedByteArray()
			for start_tick in CLOSEUPS:audio.append_array(pcm.slice(start_tick*800,(start_tick+SECTION)*800))
			suite.encode(frames,true,audio)
		else:suite.encode(frames,true,pcm.slice(first_tick*800,end_tick*800) if excerpt else pcm)
	if not review and not film:await switches(yard)
	if vocal:review_voice.close(yard)

func mix(i:int,fx:Control) -> void:
	for kind in range(2,6):
		if kind==2:
			if hurts==fx.counts.z:continue
			hurts += 1
		else:
			if cues[kind-3]==fx.tool_counts[kind-3]:continue
			cues[kind-3] += 1
		var wave:PackedByteArray = fx.sounds[kind].stream.data
		var pos := i*800
		for sample in range(0,mini(wave.size(),pcm.size()-pos),2):
			pcm.encode_s16(pos+sample,clampi(pcm.decode_s16(pos+sample)+wave.decode_s16(sample),-32768,32767))

func switches(yard:Node) -> void:
	yard.command(KEY_T)
	await suite.practice(yard,34)
	var effect = yard.handling.hatchet.contact
	suite.check(effect.bursts==0 and not effect.spray.visible and not effect.stain.visible,"restart clears blood")
	yard.request_tool_strike()
	await suite.practice(yard,14)
	yard.command(KEY_F4)
	suite.check(yard.handling.busy() and yard.handling.style==2,"no style switch mid-chop")
	yard.command(KEY_T)
	await suite.practice(yard,38)
	suite.check(not yard.handling.busy() and yard.infected.hp==100 and yard.handling._feedback.tool_counts==Vector3i.ZERO,"clean restart")
	yard.request_tool_strike()
	await suite.practice(yard,8)
	yard._select_sample(1)
	await suite.practice(yard,38)
	suite.check(not yard.handling.carrying and yard.presentation.gesture==null and is_zero_approx(yard.view.v_offset),"release on pickaxe")
	yard._select_sample(2)
	await suite.practice(yard,38)
	yard.command(KEY_V)
	await suite.practice(yard,4)
	suite.check(not yard.handling.carrying and yard.presentation.gesture==null,"release on third person")
	yard.command(KEY_V)
	await suite.practice(yard,38)
	suite.check(yard.handling.carrying,"back to fitted first person")
	yard.command(KEY_F4)
	suite.check(not yard.handling.carrying and yard.presentation.gesture==null,"leave B")
	yard._select_sample(0)
	await suite.practice(yard,40)
	yard.request_straight()
	await suite.practice(yard,6)
	var fx = yard.handling._feedback
	suite.check(yard.handling.active and fx.sounds[0].stream and fx.sounds[1].stream,"punch and shove ready again")
	yard.command(KEY_F1)
	suite.check(effect.spray.is_queued_for_deletion() and effect.stain.is_queued_for_deletion(),"encounter owns both effects")
