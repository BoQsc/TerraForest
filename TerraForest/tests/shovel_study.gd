# SPDX-License-Identifier: 0BSD
# Original calibration choreography CC0-1.0.
extends "swing_study.gd"

const BED := Vector3(-4.65,.004,6.65)
const PRESS := 24

const Spade = preload("res://addons/addon_character_calibration/anatomy/spade.gd")

func sound(wave:AudioStreamWAV,pitch:float) -> void:
	mix(wave,pitch*wave.mix_rate/24000.)

func setup_lane(yard:Node,foe:bool,low:bool) -> Vector3:
	var c=yard.character
	yard.keys.clear()
	yard.view.current=true
	place(yard,foe)
	yard.quarry.restore()
	var yaw:=PI
	var start:Vector3=(yard.infected.START if foe else BED)+Basis(Vector3.UP,yaw).z*(1.22 if foe else .88)
	c.look_yaw=yaw
	c.look_pitch=(.238 if low else -.255) if foe else (-.72 if low else -1.02)
	yard.player.reset_at(start,yaw)
	c.reset_pose()
	if low:yard.keys[KEY_CTRL]=true
	await suite.practice(yard,34)
	suite.check(yard.player.duck==low and c.held_item==5,"stance and shovel")
	return start

func head_review(yard:Node) -> void:
	var haft=yard.pick.haft
	var studio:=SubViewport.new()
	studio.size=Vector2i(928,270)
	studio.world_3d=World3D.new()
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	studio.msaa_3d=Viewport.MSAA_4X
	suite.root.add_child(studio)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("222c37")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color.WHITE
	env.ambient_light_energy=.82
	studio.world_3d.environment=env
	var camera:=Camera3D.new()
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.115
	camera.position.z=.58
	studio.add_child(camera)
	var key:=DirectionalLight3D.new()
	studio.add_child(key)
	key.rotation_degrees=Vector3(-34,-26,0)
	var blade:=MeshInstance3D.new()
	studio.add_child(blade)
	var label:=Label.new()
	studio.add_child(label)
	label.position=Vector2(12,9)
	label.add_theme_font_size_override("font_size",18)
	sheet=Image.create_empty(928,1080,false,Image.FORMAT_RGB8)
	for row in 4:
		var old:=row%2==0
		blade.mesh=haft.source if old else haft.aligned
		var basis:=Basis(Vector3.UP,Vector3.RIGHT,Vector3.FORWARD) if row<2 else Basis(Vector3.BACK,Vector3.RIGHT,Vector3.UP)
		blade.transform=Transform3D(basis,-basis.x*Spade.BAR.x)
		label.text=("Profile" if row<2 else "Face")+"     /     "+("Original" if old else "Straight")
		await RenderingServer.frame_post_draw
		var frame:=studio.get_texture().get_image()
		frame.convert(Image.FORMAT_RGB8)
		for x in range(0,922,13):frame.fill_rect(Rect2i(x,135,6,1),Color("ffba60"))
		sheet.blit_rect(frame,Rect2i(0,0,928,270),Vector2i(0,row*270))
	studio.free()
	var edge:PackedVector3Array=haft.aligned.surface_get_arrays(3)[Mesh.ARRAY_VERTEX]
	var lead:=edge[0]
	for point in edge:
		if point.y>lead.y:lead=point
	var offset:=Vector2(lead.x-Spade.BAR.x,lead.z).length()*Spade.BODY_SIZE
	print("SPADE leading edge offset m=",offset," tip=",lead)
	suite.check(offset<.002,"edge on shaft centreline")
	save_paired_sheet("shovel-head.jpg",240)

func grip_review(yard:Node) -> void:
	var hands:=preload("handling_study.gd").new()
	hands.suite=suite
	hands.receipt=suite.receipt
	sheet=Image.create_empty(1600,3584,false,Image.FORMAT_RGB8)
	var row:=0
	for foe in [false,true]:
		await setup_lane(yard,foe,true)
		var prev:=0
		yard.request_tool_strike()
		for mark in ([12,23,41] if foe else [16,36,89]):
			await suite.practice(yard,mark-prev)
			prev=mark
			await hands.hand_review(yard,true,true)
			if not row:sheet.blit_rect(hands.sheet,Rect2i(0,0,1600,512),Vector2i.ZERO)
			sheet.blit_rect(hands.sheet,Rect2i(0,512,1600,512),Vector2i(0,512+row*512))
			row+=1
		await suite.practice(yard,50)
	save_paired_sheet("shovel-grips.jpg",960)

# Exercise the gap between the physics contact and the rendered release.
# Use the lab's own simulation inputs. No operating system input is read.
func debris_trace(yard:Node,cost:RefCounted) -> void:
	var c=yard.character
	var soil=yard.quarry.soil
	var ticks:=0
	var emitted:=0
	var steps:=0
	var thrown:=0
	var vanished:=0
	var lost_loads:=0
	var worst:=0.
	var angle:=0.
	cost.start_cost()
	for third in [false,true]:
		if third:yard.command(KEY_V)
		for lane in 8:
			var start:=await setup_lane(yard,false,lane==4 or lane==7)
			var pitch:float=c.look_pitch
			var release:=-1
			var gap:=0.
			var turn:=0.
			var early:=0
			var end:=-1
			var origin:=Vector3.ZERO
			var last:=PackedFloat32Array()
			last.resize(soil.COUNT)
			# Sweep onto soil during an initial thrust or a held repeat.
			# For a repeat the first swing is a normal, successful dig.
			var repeat:=lane==6
			var crossing:=lane==5 or repeat
			var start_tick:=120 if repeat else 0
			var seen:=0
			var dropped:=0
			var carried:=false
			if lane==5:
				c.look_pitch=-.28
				await suite.practice(yard,3)
			yard.strike_button(true)
			for i in (168+start_tick):
				await suite.physics_frame
				if i==(134 if repeat else 2):yard.strike_button(false)
				var jolt:=i-start_tick
				if crossing and jolt>=-15:
					var returning:=smoothstep(1.,18.,jolt)
					var away:=smoothstep(-15.,-3.,jolt)*(1.-returning)
					var desired:=lerpf(pitch,-.28,away)+.11*sin(jolt*.13)*returning
					var yaw:=PI+.13*returning+.5*sin(jolt*.102)*smoothstep(24.,55.,jolt)
					c.look(Vector2(wrapf(c.look_yaw-yaw,-PI,PI),c.look_pitch-desired)*rad_to_deg(1.)/c.sensitivity)
					if jolt==4:yard.keys[KEY_D]=true
					if jolt==62:yard.keys.erase(KEY_D)
				if lane==7 and i>=38:
					c.look(Vector2(5.*sin(i*.1),11.))
					if i==41:yard.keys[KEY_W]=true
					if i==98:yard.keys.erase(KEY_W)
				var t:=smoothstep(70.,105.,i)
				if lane==2 or lane==4:c.look_yaw=PI+2.68*t
				if lane==3:c.look_pitch=lerpf(pitch,.51,t)
				if lane==1 or lane==4:
					if i==46:yard.keys[KEY_D]=true
					if i==97:yard.keys.erase(KEY_D)
				cost.begin_tick()
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks+=1
				if soil.cuts!=seen:
					seen=soil.cuts
					release=-1
					last.fill(0.)
					if lane>=5:print("LOAD ",third,"/",lane," cut=",seen," tick=",i," digging=",yard.pick.haft.digging," contact=",yard._motion.contact," duration=",yard._motion.duration)
				var carrying:bool=soil.load_node.is_visible_in_tree()
				if carried and not carrying and not soil.lifted:dropped+=1
				carried=carrying
				if soil.lifted and release<0:
					release=i
					emitted+=1
					origin=soil.to_global(soil.at)
					gap=origin.distance_to(c.held_visual.to_global(Vector3(.027,.143,0)))
					turn=rad_to_deg(soil.side.angle_to(yard.player.global_basis.x))
					worst=maxf(worst,gap)
					angle=maxf(angle,turn)
				if release>=0:
					suite.check(soil.to_global(soil.at).distance_to(origin)<.0001,"airborne dirt stays in world space")
					for j in soil.COUNT:
						var height:=0.
						if j<soil.debris.visible_instance_count:
							var pose:Transform3D=soil.debris.get_instance_transform(j)
							if pose.basis.x.length_squared()>.00000001:
								height=pose.origin.y
								steps+=1
								end=i
						if height==0. and last[j]>.122:early+=1
						if height>0. and release==i:thrown+=1
						last[j]=height
				if i%4==0:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
			vanished+=early
			lost_loads+=dropped
			print("DEBRIS ",third,"/",lane," moved=",snappedf(yard.player.global_position.distance_to(start),.01)," cuts=",soil.cuts," dropped=",dropped," release=",release," origin_mm=",roundi(gap*1000.)," off_deg=",roundi(turn)," height=",snappedf(origin.y,.01)," early=",early," end=",end)
			suite.check(soil.cuts==(2 if repeat else 1) and not soil.debris.visible_instance_count,"expected soil contacts and recovery")
	yard.command(KEY_V)
	yard.keys.clear()
	print("DEBRIS ticks=",ticks," emitted=",emitted," clods=",thrown," steps=",steps," worst_mm=",worst*1000.," angle=",angle," early=",vanished," lost_loads=",lost_loads)
	cost.log_cost("DEBRIS cost")
	suite.check(lost_loads==0 and emitted==18 and thrown==342,"every successful scoop must spill exactly once")
	suite.check(worst<.002 and angle<.1,"release from the rendered bowl at current yaw")
	suite.check(vanished==0,"no clods lost in midair")

func guards(yard:Node) -> void:
	var soil=yard.quarry.soil
	var c=yard.character
	for third in [false,true]:
		if third:yard.command(KEY_V)
		await setup_lane(yard,false,true)
		yard.request_tool_strike()
		suite.check(yard.pick.haft.digging,"dig starts over soil")
		await suite.practice(yard,17)
		c.look_pitch=.31
		await suite.practice(yard,112)
		suite.check(not yard._motion.resisted and not soil.cuts and not soil.load_node.visible,"aim can leave the soil")
		await setup_lane(yard,true,false)
		yard.request_tool_strike()
		suite.check(not yard.pick.haft.digging,"thrust starts on actor")
		await suite.practice(yard,11)
		c.look_pitch=1.02
		await suite.practice(yard,63)
		suite.check(yard.infected.hp==100 and not yard._motion.resisted,"thrust can miss")
		await setup_lane(yard,false,false)
		yard.request_tool_strike()
		await suite.practice(yard,49)
		suite.check(soil.cuts==1 and soil.load_node.visible,"blade loaded with soil")
		yard._select_sample(1)
		await suite.practice(yard,16)
		suite.check(yard.pick.mounted and not yard.pick.shovel and not soil.load_node.visible,"cancel dig on equip")
		yard._select_sample(5)
		await suite.practice(yard,16)
		suite.check(yard.pick.shovel and yard.pick.full_body==third,"remount shovel")
		yard.quarry.restore()
		suite.check(soil.cuts==0 and not soil.load_node.visible,"restore soil")
	yard.command(KEY_V)
	print("SPADE guards views=2 misses=4 switches=4")

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite=owner
	prior="--civilian-surfaces-axe-spade-ref" in owner.args
	clip="--civilian-surfaces-axe-spade-film" in owner.args
	review="--civilian-surfaces-axe-spade-sheet" in owner.args
	voice_check=preload("zombie_voice.gd").new()
	if not await voice_check.setup(suite,yard):return
	var c=yard.character
	yard._select_sample(5)
	await suite.practice(yard,36)
	var tool:MeshInstance3D=c.held_visual
	var p:Dictionary=yard.body.parts
	if "--civilian-surfaces-axe-spade-head" in owner.args:
		await head_review(yard)
		voice_check.close(yard)
		return
	if "--civilian-surfaces-axe-spade-grip" in owner.args or "--civilian-surfaces-axe-spade-guards" in owner.args:
		if "--civilian-surfaces-axe-spade-grip" in owner.args:await grip_review(yard)
		else:
			await guards(yard)
			await debris_trace(yard,cost)
		voice_check.close(yard)
		yard.keys.clear()
		return
	var outside:=Camera3D.new()
	if clip or review:
		suite.stage.add_child(outside)
		outside.fov=43.
		make_caption()
		caption.add_theme_font_size_override("font_size",21)
	if review:sheet=Image.create_empty(1800,1920,false,Image.FORMAT_RGB8)
	if clip:
		pcm.resize(840*800)
		yard.quarry.cue.connect(sound)
	var ticks:=0
	var hits:=0
	cost.start_cost()
	for third in [false,true]:
		if third:
			if clip:yard.quarry.cue.disconnect(sound)
			yard.command(KEY_V)
		for lane in 4:
			var foe:=bool(lane%2)
			var low:=lane>=2
			var duration:=144 if foe else 276
			var start:=await setup_lane(yard,foe,low)
			suite.check(c.third==third and yard.body.local_view!=third,"correct view")
			if clip or review:
				if third:
					var centre:=start+Basis(Vector3.UP,PI)*Vector3(0.,.86 if low else 1.,-.58)
					var offset:=Vector3(2.94,.27,.87) if foe else Vector3(2.72,.44,1.28)
					outside.global_position=centre+Basis(Vector3.UP,PI)*offset
					outside.look_at(centre)
					outside.current=true
				caption.text=("Third person" if third else "First person")+"    /    "+("Crouching" if low else "Standing")+"    /    "+("Thrust" if foe else "Dig")
			var soil=yard.quarry.soil
			var pick=yard.pick
			var slip:=0.
			var drift:=0.
			var arm:=0.
			var bend:=Vector2.ZERO
			var floor_y:=INF
			var seam:=0.
			var lead:Vector3=p.BootL.position
			var rear:Vector3=p.BootR.position
			var error:=0.
			var prev:int=yard.infected.hp if foe or prior else soil.cuts
			var marks:Array[int]=[]
			var step:=0.
			var last:Vector3=p.HandL.position
			var front:=Vector3.ZERO
			for i in duration:
				await suite.physics_frame
				tick=(420 if low else 0)+(276 if foe else 0)+i
				cost.begin_tick()
				if i==PRESS:yard.strike_button(true)
				if i==(PRESS+2 if foe else PRESS+138):yard.strike_button(false)
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks+=1
				step=maxf(step,last.distance_to(p.HandL.position))
				last=p.HandL.position
				front+=tool.global_position
				var tip:=tool.to_global(Spade.LIP)
				if pick.mounted:
					slip=maxf(slip,maxf(tool.to_global(pick.haft.seat).distance_to(p.HandL.to_global(pick.LEFT_SOCKET)),
						tool.to_global(Spade.BAR).distance_to(p.HandR.to_global(pick.Hatchet.SOCKET))))
					for side in ["L","R"]:
						var elbow:Vector3=p["Forearm"+side].position
						arm=maxf(arm,maxf(absf(elbow.distance_to(p["UpperArm"+side].position)-.30),absf(elbow.distance_to(p["Hand"+side].position)-.26)))
						var angle:=rad_to_deg(p["Hand"+side].basis.y.angle_to(p["Hand"+side].position-elbow))
						if side=="L":bend.x=maxf(bend.x,angle)
						else:bend.y=maxf(bend.y,angle)
					floor_y=minf(floor_y,tip.y)
					drift=maxf(drift,maxf(lead.distance_to(p.BootL.position),rear.distance_to(p.BootR.position)))
					seam=maxf(seam,p.Torso.position.distance_to(p.Pelvis.position))
				var hp:int=yard.infected.hp if foe or prior else soil.cuts
				if hp!=prev:
					marks.append(i)
					hits+=1
					var point:Vector3=yard.infected.impact.point if foe else soil.to_global(soil.at)
					var eye:Vector3=yard.view.get_camera_transform().affine_inverse()*tip
					var gap:=tip.distance_to(point) if third else Vector2(eye.x,eye.y).length()
					error=maxf(error,gap)
					print("SPADE hit ",third,"/",lane," t=",i," hp=",hp," edge=",yard.player.to_local(tip)," aim=",yard.player.to_local(point)," gap=",gap)
					if clip and not third and foe:
						var thump=yard.handling._feedback.sounds[0]
						sound(thump.stream,thump.pitch_scale)
					if not prior:
						suite.check(yard._motion.resisted and pick.response==(pick.FLESH if foe else pick.Contact.SOIL),"correct resistance")
						suite.check(prev-hp==(26 if foe else -1),"one damage event")
					prev=hp
				if foe:voice_check.observe(yard.infected,tick,pcm if clip and not third else PackedByteArray())
				var shot:int=([17,35,46,54,72] if foe else [17,42,59,93,113]).find(i) if review else -1
				if i%4==0 or shot>=0 or (clip and i%2==0):
					await RenderingServer.frame_post_draw
					if i%4==0:cost.sample_draw()
					if shot>=0 or (clip and i%2==0):paired_frame(third,lane,shot)
			print("SPADE fit ",third,"/",lane," bend=",bend," slip=",slip," arm=",arm," drift=",drift," seam=",seam," floor=",floor_y," error=",error)
			print("SPADE lane=",lane," third=",third," marks=",marks," resisted=",yard._motion.resisted," jump=",step," tool=",front)
			suite.check(not yard._motion.active,"recovery")
			if prior:suite.check(not yard.pick.mounted and (foe or not yard._motion.resisted),"original unsupported shovel")
			else:
				suite.check(marks==([46] if foe else [59,179]),"one contact per stroke in both views")
				suite.check(slip<.002 and arm<.002,"palms stay seated and arm lengths fixed")
				suite.check(error<(.035 if third else .002),"blade centred on target")
				suite.check(bend.x<65. and bend.y<80.,"both wrists follow forearms")
				if third:suite.check(seam<.001 and drift<.002 and floor_y>0.,"joined body, planted feet and clear floor")
	print("SPADE total ticks=",ticks," hits=",hits," voice=",voice_check.hits)
	cost.log_cost("SPADE cost")
	yard.view.current=true
	outside.free()
	if clip or review:caption.queue_free()
	if not prior:suite.check(voice_check.hits==[322,742,322,742],"hurt cues")
	print("SPADE audio ",cues," peak=",peak_audio," voice=",voice_check.peak)
	if review:save_paired_sheet("spade.jpg",980)
	if clip:
		suite.check(cues==22 and peak_audio<32767 and voice_check.peak<32767.,"blade, scoop, spill and hit cues without clipping")
		if not suite.failures:suite.encode(frames,true,pcm)
	voice_check.close(yard)
	yard.keys.clear()
	yard.command(KEY_V)
