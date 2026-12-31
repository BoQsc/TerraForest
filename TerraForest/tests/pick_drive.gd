# SPDX-License-Identifier: 0BSD
# Original calibration choreography CC0-1.0.
extends "swing_study.gd"

const PRESS := 10
const POSE := [7,25,33,35,37,39,41,43,45,47,49,51,53,57,61,67,77,93]
var contact_tick := PRESS+37
var sound_ticks:Array[int] = []
var last_wave:AudioStreamWAV

func heard(wave:AudioStreamWAV,_rate:float) -> void:
	last_wave = wave
	sound_ticks.append(tick)

func run(owner:SceneTree,yard:Node,cost:RefCounted) -> void:
	suite = owner
	Engine.max_physics_steps_per_frame = 1
	yard.view.current = true
	var surfaces:bool = "--civilian-surfaces" in owner.args or "--civilian-surfaces-sheet" in owner.args
	var legacy:bool = "--civilian-surfaces-before" in owner.args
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
	for mode in owner.args:
		if mode.begins_with("--civilian-surfaces-axe-wrist-diagonal"):
			yard.pick_comparison=true
			yard.load_comparison="-load" in mode
			yard.loaded_pick=yard.load_comparison and not mode.ends_with("-ref")
			yard.diagonal_pick=not mode.ends_with("-original")
	if yard.pick_comparison:yard._work_preset()
	else:yard._pick_preset()
	await suite.practice(yard,38)
	if yard.pick_comparison:
		suite.check(yard.character.held_item==1 and not yard.long_axe and yard.moving_grip and yard.pick.haft.loaded_pick==yard.loaded_pick,"start with the selected pick at the stone")
	suite.check(yard.pick.mounted and yard.pick.haft and not yard.pick.axe,"F8 pick")
	if suite.failures:return
	suite.check(yard.pick.haft.quick,"F8 release enabled")
	if prior:yard.pick.haft.quick = false
	yard.quarry.cue.connect(heard)
	for mode in owner.args:
		if mode.begins_with("--civilian-surfaces-axe-wrist-diagonal"):
			if mode.ends_with("-angle"):await diagonal_views(yard,true,true)
			elif mode.ends_with("-sheet") or mode.ends_with("-film"):await diagonal_views(yard,mode.ends_with("-film"))
			elif mode.ends_with("-grip"):await wrist_sheets(yard,true)
			else:await diagonal_check(yard,cost)
			yard.command(KEY_F1)
			return
		if mode.begins_with("--civilian-surfaces-axe-spade"):
			await load("res://tests/shovel_study.gd").new().run(owner,yard,cost)
			yard.command(KEY_F1)
			return
		if mode.begins_with("--civilian-surfaces-axe-wrist"):
			var test:String=mode.trim_prefix("--civilian-surfaces-axe-wrist")
			if test in ["-film","-preview"]:await wrist_movie(yard,test=="-film")
			elif test=="-sheet":await wrist_sheets(yard)
			elif test=="-chop":await axe_comparison(yard,cost,"")
			elif test=="-guards":await axe_comparison(yard,cost,"-guards")
			elif test=="-pick":
				for lane in 3:await stroke(yard,cost,lane)
			else:await wrists(yard,cost,test)
			yard.command(KEY_F1)
			return
		if mode.begins_with("--civilian-surfaces-axe"):
			await axe_comparison(yard,cost,mode.trim_prefix("--civilian-surfaces-axe"))
			yard.command(KEY_F1)
			return
		if mode.begins_with("--civilian-surfaces-hands"):
			if mode.ends_with("-third"):await body_comparison(yard,cost,"-depth")
			elif mode.ends_with("-contact"):await surfaces_test(yard,cost,false)
			else:await compare_hands(yard,cost,mode.ends_with("-base"),mode.ends_with("-sheet"))
			yard.command(KEY_F1)
			return
		if mode.begins_with("--civilian-surfaces-body"):
			await body_comparison(yard,cost,mode.get_slice("body",1))
			yard.command(KEY_F1)
			if yard.body_study:
				await RenderingServer.frame_post_draw
				suite.check((not yard._arm_pass or not yard._arm_pass.overlay_active) and not yard.body.crouch_pose.working and
					yard.body.crouch_pose.choice==0,"restore the regular yard on exit")
			return
		if mode.begins_with("--civilian-surfaces-crouch-poses"):
			await stance_comparison(yard,cost,mode.get_slice("poses",1))
			yard.command(KEY_F1)
			return
	if "--civilian-surfaces-crouch-view" in owner.args:
		yard.character.look_yaw = PI-.51
		yard.player.reset_at(Vector3(-2.6,.004,2.8),yard.character.look_yaw)
		yard.character.look_pitch = deg_to_rad(-86.)
		yard.keys[KEY_CTRL] = true
		await suite.practice(yard,40)
		await RenderingServer.frame_post_draw
		suite.check(yard.player.duck and yard.character.crouch_blend>.999 and yard.body.local_view and
				yard.handling.style==2 and yard.character.held_item==1,"first person crouched pickaxe")
		print("CROUCH view pitch=",rad_to_deg(yard.character.look_pitch)," eye=",yard.eye_actual," stance=",yard.character.crouch_blend)
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = suite.receipt
		proof.sheet = suite.stage.get_texture().get_image()
		proof.sheet.convert(Image.FORMAT_RGB8)
		proof.save_sheet("crouch-look-down.jpg")
		yard.keys.clear()
		yard.command(KEY_F1)
		return
	if "--civilian-surfaces-crouch" in owner.args or "--civilian-surfaces-crouch-sheet" in owner.args:
		review = "--civilian-surfaces-crouch-sheet" in owner.args
		await crouched_tools(yard,cost)
		yard.command(KEY_F1)
		return
	if "--civilian-surfaces-repeat" in owner.args or "--civilian-surfaces-repeat-sheet" in owner.args:
		review = "--civilian-surfaces-repeat-sheet" in owner.args
		await repeat_check(yard,cost)
		yard.command(KEY_F1)
		return
	if surfaces or legacy:
		await surfaces_test(yard,cost,legacy)
		yard.command(KEY_F1)
		return
	if review:sheet = Image.create_empty(1296,1296,false,Image.FORMAT_RGB8)
	for lane in 3:await stroke(yard,cost,lane)
	if not prior:await uneven_draws(yard)
	if "--civilian-surfaces-drive" in owner.args:await rack_alignment(yard)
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

# Observe the mesh in camera space after the live arm solver. The tool
# handle origin can be far from the working end of the actual rack model.
func rack_alignment(yard:Node) -> void:
	for item in [3,4,5,6]:
		place(yard,false)
		yard.character.look_yaw = PI-.51
		yard.character.look_pitch = -.388
		yard.quarry.restore()
		yard._select_sample(item)
		await suite.practice(yard,26)
		var tool:MeshInstance3D = yard.character.held_visual
		var bounds := tool.mesh.get_aabb()
		var head := bounds.get_center()
		head.y = bounds.end.y-.026
		var butt := bounds.get_center()
		butt.y = bounds.position.y+.026
		yard.request_tool_strike()
		var m = yard._motion
		for i in 94:
			await suite.practice(yard,1)
			var age := roundi((m.elapsed-m.contact)*60.)
			if age in [-2,0,1,4,8] and m.active:
				var local:Transform3D = yard.view.get_camera_transform().affine_inverse()*tool.global_transform
				print("RACK item=",item," tick=",age," upper=",local*head," lower=",local*butt," shaft=",local.basis.y," bbox=",bounds)
				if not age and item in [3,4,5]:
					var tip := local*head
					suite.check(tip.z<-.30 and Vector2(tip.x,tip.y).length()<(.075 if item==3 else .05),"working end at sight %d" % item)
		suite.check(m.resisted and not m.active,"material stop and release")

const LABELS := ["Fist","Pickaxe","Hatchet","Long axe","Hammer","Assembly","Shovel","Torch"]
const SLOTS := [0,1,2,2,3,4,5,6]
const ROCK := [5,30,10,10,15,10,15,5]
const LOG := [5,10,30,30,15,15,5,5]

# Keep the stroke, grip, step time, breath and target identical. Only change
# the stance and sight. Measure the rendered transforms relative to the lens,
# including forearms and the held model, not just the two grip points.
func compare_hands(yard:Node,cost:RefCounted,baseline:bool,stills:bool) -> void:
	const NAMES := ["Punch","Pick","Hatchet","Axe","Hammer","Assembly","Shovel","Torch","Shove","Bucket"]
	const SHOTS := [13,37,26,44,29,7,34,27,19,64]
	var c = yard.character
	var p:Dictionary = yard.body.parts
	var ticks := 0
	var worst := Vector4.ZERO
	if stills:
		sheet = Image.create_empty(1080,720,false,Image.FORMAT_RGB8)
		make_caption()
	cost.start_cost()
	for row in NAMES.size():
		var slot:int = SLOTS[row] if row<8 else (7 if row==9 else 0)
		var span:int = PERIOD[row]+17 if row<8 else (188 if row==9 else 68)
		var reference:Array[Transform3D] = []
		var shape:Array[Vector4] = []
		var error := Vector4.ZERO
		for lane in 2:
			yard.keys.clear()
			place(yard,false)
			yard.quarry.restore()
			yard.infected.recovery = 9.
			c.look_yaw = PI*1.52
			c.look_pitch = 0.
			yard.player.reset_at(Vector3(-5.4,.004,6.6),c.look_yaw)
			c.reset_pose()
			yard._select_sample(0 if slot else 1)
			yard._select_sample(slot)
			if row==3:yard.command(KEY_F7)
			if row==9:yard._motion.bucket.next_pour=false
			await suite.practice(yard,28)
			if slot and yard.body.carry_pose:yard.body.carry_pose.reset(c.held_item,false)
			var nodes := [p.HandL,p.HandR,p.ForearmL,p.ForearmR,p.UpperArmL,p.UpperArmR]
			if slot:nodes.append(c.held_visual)
			var shape_index := 0
			var index := 0
			var crouched := false
			var active := false
			for i in span:
				tick=i
				await suite.physics_frame
				if lane:
					if i==1:yard.keys[KEY_CTRL]=true
					if i==span-15:yard.keys.clear()
					c.look_pitch = -1.50*smoothstep(1.,13.,i)*(1.-smoothstep(span-16.,span-2.,i))
				cost.begin_tick()
				if i==10:
					if row==8:yard.handling.start(yard,true)
					else:yard.strike_button(true)
				if i==11:yard.strike_button(false)
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks+=1
				active=active or yard._motion.active or yard.handling.busy()
				crouched=crouched or c.crouch_blend>.99
				var lens:Transform3D = yard.view.get_camera_transform().affine_inverse()
				for k in nodes.size():
					var pose:Transform3D = lens*nodes[k].global_transform
					if not lane:reference.append(pose)
					else:
						var old := reference[index]
						var d := old.origin.distance_to(pose.origin)
						if k==6:error.z=maxf(error.z,d)
						elif k<2:error.x=maxf(error.x,d)
						else:error.y=maxf(error.y,d)
						for axis in 3:error.w=maxf(error.w,old.basis[axis].distance_to(pose.basis[axis]))
						index+=1
				for hand in [p.HandL,p.HandR]:
					for key in [&"joint_turn",&"joint_end"]:
						var q:Vector4 = hand.get_instance_shader_parameter(key)
						if not lane:shape.append(q)
						else:
							var prev := shape[shape_index]
							error.w=maxf(error.w,minf((q-prev).length(),(q+prev).length()))
							shape_index+=1
				var frame := -1
				if stills:
					if row==1:frame=[14,34,47,54].find(i)
					elif row in [0,2,3,6] and i==10+SHOTS[row]:frame=4+[0,2,3,6].find(row)
					if frame>=0:caption.text=NAMES[row]+("    /    Low" if lane else "    /    Level")
				if i%6==0 or frame>=0:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
					if frame>=0:
						var img:Image=suite.stage.get_texture().get_image()
						img.resize(270,180,Image.INTERPOLATE_LANCZOS)
						img.convert(Image.FORMAT_RGB8)
						sheet.blit_rect(img,Rect2i(0,0,270,180),Vector2i(((frame>>2)*2+lane)*270,(frame%4)*180))
				if suite.failures:return
			suite.check(active and crouched==bool(lane),"action and posture "+NAMES[row])
		print("HANDS ",NAMES[row]," palm,arm,item,rotation=",error)
		worst=worst.max(error)
	print("HANDS ticks=",ticks," worst=",worst)
	cost.log_cost("HANDS cost")
	if baseline:suite.check(worst.y>.02 and worst.z>.05,"reproduce stance distortion")
	else:suite.check(worst.length()<.0003,"stable first-person hands, wrists, forearms, grip and item")
	if stills:
		caption.queue_free()
		var proof=preload("handling_study.gd").new()
		proof.suite=suite
		proof.receipt=suite.receipt
		proof.sheet=sheet
		proof.save_sheet("hand-poses.jpg")

# Two cuts through a post, one blow to the moving torso. Repeat at low
# eye height. Replay identical inputs through V, measuring real contacts.
const AXE = preload("res://addons/addon_character_calibration/anatomy/long_axe.gd")
const AXE_PRESS := 24

# Identical inputs in each run, including release into air and material recoil.
func diagonal_views(yard:Node,film:bool,angle:=false) -> void:
	clip=film
	var outside:=Camera3D.new()
	suite.stage.add_child(outside)
	var wide:bool=yard.load_comparison
	var realtime:=wide and film
	outside.fov=49. if wide else 46.
	if clip:
		frames.resize(150 if angle else (960 if realtime else 420))
		pcm.resize(frames.size()*(800 if realtime else 1600))
		make_caption()
		caption.add_theme_font_size_override("font_size",19)
	else:sheet=Image.create_empty(1620,1728,false,Image.FORMAT_RGB8)
	var ticks:=[8,18,26,34,40,43,45,47,51,68]
	# Each 60 Hz take has an uninterrupted hold, strike and recovery.
	# Show the same action from the observer camera immediately afterwards.
	var order:=[0,3,1,5,2,4] if realtime else [0,1,2,3,4]
	if angle:order=[5]
	var first_frame:=0
	for lane:int in order:
		if not film and lane in [2,4]:continue
		if (lane>=3)!=yard.character.third:yard.command(KEY_V)
		var count:= (180 if lane in [0,3] else 150) if realtime else 120
		var press:=count-112 if realtime else PRESS
		for after in [false,true]:
			if yard.load_comparison:yard.loaded_pick=after
			else:yard.diagonal_pick=after
			yard.view.current=true
			var action:int=[0,1,2,0,2,1][lane]
			await diagonal_lane(yard,action)
			suite.check((yard.pick.haft.loaded_pick if yard.load_comparison else yard.pick.haft.diagonal)==after,"pick comparison mounted")
			if lane>=3:
				var yaw:Basis=yard.player.global_basis
				var centre:Vector3=yard.player.global_position+yaw*Vector3(0.,.85 if lane==4 else 1.17,-.42)
				if wide and lane!=4:centre.y-=.03
				var side:=Vector3(2.76,.204,.62) if wide else Vector3(2.21,.38,-1.69)
				if angle:side=Vector3(1.03,.30,-2.61)
				outside.global_position=centre+yaw*side
				outside.look_at(centre)
				outside.current=true
			if clip:
				caption.get_theme_stylebox("normal").border_color=Color("74e1bc") if after else Color("efbd81")
				var variant:="DIAGONAL" if after else "ORIGINAL"
				if wide:variant="WIDE GRIP" if after else "DIAGONAL"
				caption.text=variant+"    /    "+["Stone","Miss","Crouched","Third person","Third person, crouched","Third person, miss"][lane]
				if angle:caption.text=variant+"    /    Follow-through"
				if after:yard.quarry.cue.connect(wrist_audio)
			wrist_replay=lane==0 and not realtime
			for i in count:
				await suite.physics_frame
				tick=i+first_frame if realtime else i+([0,360,480,600,720][lane] if clip else 0)
				if i==press:yard.strike_button(true)
				if i==press+2:yard.strike_button(false)
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				var at:int=ticks.find(i)
				if clip and not realtime and lane and i%2:continue
				if not clip and (at<0 or lane==2 or lane==4):continue
				await RenderingServer.frame_post_draw
				if realtime:wrist_frame(suite.stage,tick,after,0)
				elif clip:
					if lane==0:
						if i%2==0:wrist_frame(suite.stage,i>>1,after,0)
						wrist_frame(suite.stage,60+i,after,0)
					else:wrist_frame(suite.stage,tick>>1,after,0)
				elif lane==0 or at in [0,2,5,7,9]:
					var img:Image=suite.stage.get_texture().get_image()
					img.resize(324,216,Image.INTERPOLATE_LANCZOS)
					img.convert(Image.FORMAT_RGB8)
					var col:int=at%5 if lane==0 else [0,2,5,7,9].find(at)
					var row:int=(at/5 if lane==0 else (2 if lane==1 else 3))*2+int(after)
					sheet.blit_rect(img,Rect2i(0,0,324,216),Vector2i(col*324,row*216))
			if clip and after:yard.quarry.cue.disconnect(wrist_audio)
			print("DIAGONAL take=",lane," candidate=",after," resisted=",yard._motion.resisted," sounds=",sound_ticks)
			suite.check(yard._motion.resisted==(action!=1),"expected contact in comparison")
			if realtime:
				var mark:=first_frame+press+37
				suite.check(sound_ticks==([mark-8] if action==1 else [mark-8,mark]),"paired contact audio")
			if suite.failures:return
		first_frame+=count
	yard.view.current=true
	outside.queue_free()
	if clip:
		caption.queue_free()
		print("DIAGONAL sounds=",cues," peak=",peak_audio)
		if angle:suite.check(cues==1 and first_frame==150,"clear miss across the body")
		elif realtime:suite.check(cues==10 and first_frame==960,"all six takes and sound cues")
		suite.check(peak_audio>1000 and peak_audio<32767,"audible pick cues")
		suite.encode(frames,true,pcm)
	else:
		sheet.resize(1350,1440,Image.INTERPOLATE_LANCZOS)
		save_paired_sheet("pick-wide.jpg" if wide else "pick-diagonal.jpg",540)

# Follow the fitted pick point, head and both palm sockets through a full stroke.
func diagonal_lane(yard:Node,lane:int) -> void:
	await wrist_setup(yard,false,lane!=1)
	if lane==2:
		yard.keys[KEY_CTRL]=true
		yard.character.look_pitch=-.32
		await suite.practice(yard,30)
	if lane==3:
		place(yard,true)
		await suite.practice(yard,24)
	sound_ticks.clear()

func diagonal_check(yard:Node,cost:RefCounted) -> void:
	var c=yard.character
	var p:Dictionary=yard.body.parts
	var tool:MeshInstance3D=c.held_visual
	var strokes:=0
	cost.start_cost()
	for third in [false,true]:
		if third:yard.command(KEY_V)
		for lane in 4:
			await diagonal_lane(yard,lane)
			var pick=yard.pick
			var slip:=0.
			var length_error:=0.
			var bend:=Vector2.ZERO
			var axis:=Vector3.ZERO
			var previous:=Vector3.ZERO
			var last_tip:=Vector3.ZERO
			var elbow:Vector3=p.ForearmL.position
			var jump:=0.
			var rotation:Basis=p.HandL.basis
			var spin:=0.
			var path:=PackedVector3Array()
			var gaps:=PackedFloat32Array()
			var speeds:=PackedFloat32Array()
			var on_screen:=0
			var lift:=Vector3.ZERO
			var strike:=Vector3.ZERO
			var turn:=0.
			var travel:=0.
			var mark:=-1
			for i in 106:
				await suite.physics_frame
				tick=i
				cost.begin_tick()
				if i==PRESS:yard.strike_button(true)
				if i==PRESS+2:yard.strike_button(false)
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				var inv:Transform3D=(yard.player if third else yard.view).global_transform.affine_inverse()
				var tip:Vector3=inv*tool.to_global(pick.TIP)
				var head:Vector3=inv*tool.to_global(Vector3(-.012,.133,0.))
				var right:Vector3=p.HandR.to_global(pick.Hatchet.SOCKET)
				var left:Vector3=p.HandL.to_global(pick.LEFT_SOCKET)
				path.append(tip)
				if i in [8,27,34,40,44,47,51,100]:gaps.append(snappedf(left.distance_to(right)*1000.,1.))
				var delta:=rad_to_deg(rotation.get_rotation_quaternion().angle_to(p.HandL.basis.get_rotation_quaternion()))
				if delta>40:print("PICK rotation ",third,"/",lane," i=",i," deg=",delta)
				spin=maxf(spin,delta)
				rotation=p.HandL.basis
				slip=maxf(slip,maxf(left.distance_to(tool.to_global(pick.haft.seat)),right.distance_to(tool.to_global(pick.haft.guide))))
				for k in 2:
					var f:Node3D=p.ForearmR if k else p.ForearmL
					var w:Node3D=p.HandR if k else p.HandL
					var b:Node3D=p.UpperArmR if k else p.UpperArmL
					bend[k]=maxf(bend[k],rad_to_deg(w.basis.y.angle_to(w.position-f.position)))
					length_error=maxf(length_error,maxf(absf(w.position.distance_to(f.position)-.26),absf(b.position.distance_to(f.position)-.30)))
				if lane!=3 and (elbow.distance_to(p.ForearmL.position)>.059 or (third and i%4==0)):
					print("PICK arm ",third,"/",lane," i=",i," left=",snappedf(rad_to_deg(p.HandL.basis.y.angle_to(p.HandL.position-p.ForearmL.position)),.1)," right=",snappedf(rad_to_deg(p.HandR.basis.y.angle_to(p.HandR.position-p.ForearmR.position)),.1)," jump=",snappedf(elbow.distance_to(p.ForearmL.position),.001)," roll=",snappedf(pick.support.roll,.01))
				jump=maxf(jump,elbow.distance_to(p.ForearmL.position))
				elbow=p.ForearmL.position
				if i==8:previous=head
				if i>=PRESS and i<=contact_tick:
					lift=lift.max(head-previous)
					if not third and tip.z<0. and suite.stage.get_visible_rect().has_point(yard.view.unproject_position(tool.to_global(pick.TIP))):on_screen+=1
				if i>=contact_tick-6 and i<=contact_tick+2:speeds.append(snappedf(1000.*tip.distance_to(last_tip),.1))
				if mark<0 and (yard.infected.hp<100 or yard.quarry.remaining<60):mark=i
				if i==contact_tick:
					axis=tip-last_tip
					strike=tip
					if not third:suite.check(Vector2(tip.x,tip.y).length()<.002,"point on sight")
				if i==contact_tick+1:turn=rad_to_deg(axis.angle_to(tip-last_tip))
				if i==contact_tick+6:travel=strike.distance_to(tip)
				if lane==0 and i in [8,19,27,34,38,40,42,43,44,45,46,47,51,60,78]:
					print("PICK pose ",third," ",i," tip=",tip," head=",head," right=",inv*right," left=",inv*left)
				last_tip=tip
				if i%2==1:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
			strokes+=1
			print("PICK lane=",lane," third=",third," hit=",mark," hp=",yard.infected.hp," rock=",yard.quarry.remaining," cues=",sound_ticks," visible=",on_screen," lift=",lift," incoming=",axis," speed=",speeds," turn=",turn," travel=",travel," bend=",bend," jump=",jump," spin=",spin," slip=",slip," length=",length_error," hash=",hash(path))
			suite.check(mark==(-1 if lane==1 else contact_tick) and not yard._motion.active,"one timed strike and return")
			suite.check(yard.quarry.remaining==(30 if lane in [0,2] else 60) and yard.infected.hp==(58 if lane==3 else 100),"single damage event")
			if yard.loaded_pick:
				print("PICK spacing ",third," lane=",lane," mm=",gaps)
				suite.check(gaps[0]>290. and gaps[1]>330. and gaps[2]>290. and gaps[3]>200.,"wide carry and delayed slide")
				suite.check(gaps[5]>120. and gaps[5]<145. and gaps[6]==gaps[5] and gaps[7]==gaps[0],"grip catch and reset")
			if yard.diagonal_pick:
				suite.check(axis.x<-.05 and axis.y<-.05 and -axis.x>-.60*axis.y,"down and across")
				suite.check(jump<.06 and spin<40,"continuous support arm")
				suite.check(maxf(bend.x,bend.y)<80.,"no folded wrist")
				if not third:
					for j in range(1,7):suite.check(speeds[j]>speeds[j-1],"accelerate into contact")
					if lane==1:suite.check(turn<12. and absf(speeds[7]-speeds[6])<12. and travel>.45,"miss stays on the arc")
					else:suite.check(travel<(.1 if lane==3 else .03),"resisted contact")
			suite.check(slip<.001 and length_error<.001,"two seated grips and constant arm lengths")
			suite.check(yard._motion.resisted==(lane!=1),"resist a real hit")
			suite.check(sound_ticks.has(contact_tick-8) and (lane==1 or sound_ticks.has(contact_tick+(12 if lane==3 else 0))),"swing and material sounds")
	print("PICK strokes=",strokes," ticks=",strokes*106)
	cost.log_cost("PICK cost")
	for view in 2:
		var old:bool=yard.loaded_pick if yard.load_comparison else yard.diagonal_pick
		yard.command(KEY_F10)
		suite.check(yard.pick.mounted and (yard.pick.haft.loaded_pick if yard.load_comparison else yard.pick.haft.diagonal)!=old,"switch pick while idle")
		yard.command(KEY_F10)
		suite.check(yard.pick.mounted and (yard.pick.haft.loaded_pick if yard.load_comparison else yard.pick.haft.diagonal)==old,"restore pick")
		yard.command(KEY_V)
		await suite.practice(yard,12)
	yard.keys.clear()
	yard.command(KEY_V)

func wrist_setup(yard:Node,axe:bool,hit:bool) -> void:
	var c = yard.character
	yard.keys.clear()
	place(yard,false)
	yard.quarry.restore()
	yard.infected.recovery=9.
	if not hit:
		c.look_yaw = PI*1.52
		c.look_pitch = 0.
		yard.player.reset_at(Vector3(-5.4,.004,6.6),c.look_yaw)
	elif axe:
		c.look_yaw=PI+.39
		c.look_pitch=-.46
		yard.player.reset_at(yard.quarry.LOG_SITE+Basis(Vector3.UP,c.look_yaw).z*1.40,c.look_yaw)
	else:
		c.look_yaw=PI-.51
		c.look_pitch=-.388
	c.reset_pose()
	yard._select_sample(0)
	yard._select_sample(2 if axe else 1)
	if axe:yard.command(KEY_F7)
	await suite.practice(yard,32)
	c.body.carry_pose.reset(c.held_item,false)
	suite.check(yard.pick.mounted and yard.pick.axe==axe,"wrist study tool")
	sound_ticks.clear()

func wrists(yard:Node,cost:RefCounted,mode:String) -> void:
	var c = yard.character
	var p:Dictionary=yard.body.parts
	var tool:MeshInstance3D=c.held_visual
	var strokes:=0
	var ticks:=0
	cost.start_cost()
	for third in [false,true]:
		if third:yard.command(KEY_V)
		for axe in [false,true]:
			for hit in [false,true]:
				await wrist_setup(yard,axe,hit)
				if suite.failures:return
				var peak:=Vector2.ZERO
				var total:=0.
				var slip:=0.
				var path:=PackedVector3Array()
				var prev:Vector3=p.ForearmL.position
				var step:=0.
				var length_error:=0.
				for i in 114:
					await suite.physics_frame
					tick=i
					cost.begin_tick()
					if i==10:yard.strike_button(true)
					if i==12:yard.strike_button(false)
					yard._physics_process(DT)
					c.present(1.,DT)
					yard.animate_hands(DT)
					cost.end_tick()
					ticks+=1
					var hand:Vector3=p.HandL.position
					var elbow:Vector3=p.ForearmL.position
					var top:Vector3=p.UpperArmL.position
					var axis:Vector3=p.HandL.basis.y
					var left:=rad_to_deg(axis.angle_to(hand-elbow))
					var right:=rad_to_deg(p.HandR.basis.y.angle_to(p.HandR.position-p.ForearmR.position))
					peak=peak.max(Vector2(left,right))
					total+=left
					length_error=maxf(length_error,maxf(absf(hand.distance_to(elbow)-.26),absf(elbow.distance_to(top)-.30)))
					step=maxf(step,prev.distance_to(elbow))
					prev=elbow
					var seat:=tool.to_global(yard.pick.haft.seat)
					slip=maxf(slip,seat.distance_to(p.HandL.to_global(yard.pick.LEFT_SOCKET)))
					for point:Vector3 in [tool.global_position,tool.to_global(Vector3.UP),tool.to_global(Vector3.RIGHT),p.HandR.global_position,yard.view.get_camera_transform().origin]:
						path.append(point)
					if i%3==0:
						await RenderingServer.frame_post_draw
						cost.sample_draw()
				strokes+=1
				print("WRIST ",strokes," third=",third," axe=",axe," hit=",hit," peak=",peak," avg=",total/114.," slip=",slip," length=",length_error," elbow=",step," path=",hash(path)," sounds=",sound_ticks," resisted=",yard._motion.resisted)
				suite.check(slip<.001 and length_error<.001,"seat and lengths")
				if mode=="-ref":
					if not hit and not third:suite.check(peak.x>(90. if axe else 63.),"reproduce original wrist fold")
				else:
					suite.check(peak.x<(61. if third else (69. if axe and not hit else 51.)),"support wrist peak")
					suite.check(step<.06,"no elbow snap")
				suite.check(yard._motion.resisted==hit and not yard._motion.active,"material stop and return")
				if hit:suite.check(sound_ticks.has(49 if axe else 47),"sound at strike")
	print("WRIST ticks=",ticks)
	cost.log_cost("WRIST cost")
	if mode=="":
		yard.command(KEY_V)
		await wrist_cost(yard,cost)

# Time only the optical sample and two-hand fit. The full draw and reaction
# measurements above run separately. Discard one warm cycle per variant.
func wrist_cost(yard:Node,cost:RefCounted) -> void:
	for axe in [false,true]:
		await wrist_setup(yard,axe,false)
		var pick=yard.pick
		var haft=pick.haft
		var support=pick.support
		var shoulder:Vector3=yard.body.VIEW_SHOULDER
		var half:=Vector3(.21,0.,0.)
		var mark:=40 if axe else 38
		var span:=90 if axe else 84
		var saved:bool=haft.wrist_study
		var baseline:=Vector3.ZERO
		for pass_index in 7:
			haft.wrist_study=pass_index==1 or pass_index==4 or pass_index==6
			var sum:=Vector3.ZERO
			var loops:=1 if pass_index<2 else 32
			cost.start_cost()
			cost.begin_tick()
			for k in loops:
				var response:int=pick.AIR if k%2 else (pick.WOOD if axe else pick.STONE)
				for i in span:
					var guide:Transform3D=haft.sample(haft.ready,i*DT,mark*DT,span*DT,response,support)
					var top:=shoulder+half.rotated(Vector3.UP,haft.yaw)
					var pair:Transform3D=support.fit_pair(guide,top,shoulder-half,.557)
					sum+=pair.origin
			cost.end_tick()
			if pass_index<2:continue
			if pass_index==2:baseline=sum
			suite.check(sum.is_equal_approx(baseline),"same leading wrist in optical samples")
			print("FIT axe=",axe," roll=",haft.wrist_study," n=",loops*span," cycles=",cost.cycles,
				" us=",cost.elapsed," retained=",OS.get_static_memory_usage()-cost.mem,
				" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-cost.objects," peak=",OS.get_static_memory_peak_usage())
		haft.wrist_study=saved

func wrist_sheets(yard:Node,pick_only:=false) -> void:
	var hands:=preload("handling_study.gd").new()
	hands.suite=suite
	hands.receipt=suite.receipt
	var proof:=preload("haft_study.gd").new()
	proof.suite=suite
	for axe in [false,true]:
		if pick_only and axe:break
		await wrist_setup(yard,axe,true)
		proof.check_grip(yard.body)
		var marks:=[0,8,32,40 if axe else 38,54,76]
		if pick_only:marks=[0,16,24,34,38,53,76]
		sheet=Image.create_empty(1600,512*(1+marks.size()),false,Image.FORMAT_RGB8)
		for row in marks.size():
			if row==1:yard.request_tool_strike()
			if row:await suite.practice(yard,marks[row]-marks[row-1])
			await hands.hand_review(yard,true,true)
			if not row:sheet.blit_rect(hands.sheet,Rect2i(0,0,1600,512),Vector2i.ZERO)
			sheet.blit_rect(hands.sheet,Rect2i(0,512,1600,512),Vector2i(0,512+row*512))
		suite.check(yard._motion.resisted,"material grip review")
		if pick_only:save_paired_sheet("wide-grip.jpg" if yard.load_comparison else "diagonal-grip.jpg",1600)
		else:save_paired_sheet("wrist-axe.jpg" if axe else "wrist-pick.jpg",832)
		await suite.practice(yard,20)

# Follow the lower socket in a separate review viewport. Mirror the live
# transforms, both skinning quaternions and finger weights without resampling.
func wrist_camera() -> Camera3D:
	var studio:=SubViewport.new()
	studio.size=Vector2i(720,480)
	studio.world_3d=World3D.new()
	studio.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	studio.msaa_3d=Viewport.MSAA_2X
	suite.root.add_child(studio)
	var env:=Environment.new()
	env.background_mode=Environment.BG_COLOR
	env.background_color=Color("202e39")
	env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color=Color("edf5ff")
	env.ambient_light_energy=.58
	studio.world_3d.environment=env
	var camera:=Camera3D.new()
	studio.add_child(camera)
	camera.projection=Camera3D.PROJECTION_ORTHOGONAL
	camera.size=.295
	for i in 5:studio.add_child(MeshInstance3D.new())
	for rim in [false,true]:
		var light:=DirectionalLight3D.new()
		camera.add_child(light)
		light.rotation_degrees=Vector3(-25,125,0) if rim else Vector3(-38,-26,0)
		light.light_energy=1.65 if rim else 1.24
		light.light_color=Color("bfdffe") if rim else Color("fff3dc")
	return camera

func wrist_copy(yard:Node,camera:Camera3D,third:bool) -> void:
	var p:Dictionary=yard.body.parts
	var tool:MeshInstance3D=yard.character.held_visual
	var basis:Basis=yard.player.global_basis if third else yard.view.global_basis
	var seat:=tool.to_global(yard.pick.haft.seat)
	var look:=seat+basis*Vector3(.0,-.021,.028)
	var side:=Vector3(-.96,.68,-.46) if third else Vector3(-.41,.5,.75)
	if not third and yard.pick.axe:side=Vector3(.32,.54,.91)
	camera.look_at_from_position(look+basis*side,look,basis.y)
	var sources:=[tool,p.HandL,p.HandR,p.UpperArmL,p.UpperArmR]
	for k in sources.size():
		var copy:MeshInstance3D=camera.get_parent().get_child(k+1)
		var src:MeshInstance3D=sources[k]
		if copy.mesh!=src.mesh:
			copy.mesh=src.mesh
			copy.material_override=src.material_override
			for i in src.get_surface_override_material_count():
				copy.set_surface_override_material(i,src.get_surface_override_material(i))
		copy.global_transform=src.global_transform
		for i in src.get_blend_shape_count():
			copy.set_blend_shape_value(i,src.get_blend_shape_value(i))
		if k:
			for key in [&"joint_turn",&"joint_end",&"sleeve_root"]:
				var v:Variant=src.get_instance_shader_parameter(key)
				if v!=null:copy.set_instance_shader_parameter(key,v)

func wrist_frame(view:SubViewport,index:int,after:bool,shot:int) -> void:
	var img:=view.get_texture().get_image()
	img.convert(Image.FORMAT_RGB8)
	if not clip:
		img.resize(300,200,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img,Rect2i(0,0,300,200),Vector2i((shot%3*2+int(after))*300,shot/3*200))
	elif not after:frames[index]=img.save_jpg_to_buffer(.955)
	else:
		var old:=Image.new()
		suite.check(old.load_jpg_from_buffer(frames[index])==OK,"wrist reference frame")
		var pair:=Image.create_empty(1440,480,false,Image.FORMAT_RGB8)
		pair.blit_rect(old,Rect2i(0,0,720,480),Vector2i.ZERO)
		pair.blit_rect(img,Rect2i(0,0,720,480),Vector2i(720,0))
		pair.fill_rect(Rect2i(719,0,2,480),Color("14202b"))
		frames[index]=pair.save_jpg_to_buffer(.94)

var wrist_replay:=false
func wrist_audio(wave:AudioStreamWAV,pitch:float) -> void:
	axe_sound(wave,pitch)
	if wrist_replay:
		var saved:=tick
		tick=(tick/720)*720+120+2*(tick%720)
		axe_sound(wave,pitch)
		tick=saved

func wrist_movie(yard:Node,film:bool) -> void:
	clip=film
	var camera:=wrist_camera()
	var studio:SubViewport=camera.get_parent()
	if clip:
		frames.resize(720)
		pcm.resize(720*1600)
	else:sheet=Image.create_empty(1800,1600,false,Image.FORMAT_RGB8)
	make_caption()
	var eye:=caption
	make_caption()
	caption.reparent(studio,false)
	for label in [eye,caption]:label.add_theme_font_size_override("font_size",19)
	for lane in 3:
		var third:=lane==2
		if third:yard.command(KEY_V)
		for axe in [false,true]:
			var base:=360 if axe else 0
			var name:="Axe" if axe else "Pickaxe"
			var material:="wood" if axe else "stone"
			var paths:=PackedVector3Array()
			for after in [false,true]:
				yard.wrist_study=after
				await wrist_setup(yard,axe,lane!=1)
				if suite.failures:break
				suite.check(yard.pick.haft.wrist_study==after and yard.pick.full_body==third,"paired grip selector")
				var prefix:=("AFTER" if after else "BEFORE")+"    /    "+name
				for label in [eye,caption]:
					label.get_theme_stylebox("normal").border_color=Color("73debc") if after else Color("ffbe7b")
				eye.text=prefix+" on "+material+"    /    1×"
				caption.text=prefix+"    /    "+(["Contact    /    ½×","Miss    /    ½×","Third person    /    1×"][lane])
				wrist_replay=lane==0
				if after and clip:yard.quarry.cue.connect(wrist_audio)
				var max_error:=0.
				var marks:=[8,42 if axe else 37,49 if axe else 47] if lane==0 else [42,56 if axe else 51,76]
				if third:marks=[8,35,51]
				for i in 120:
					await suite.physics_frame
					tick=2*base+[i,360+2*i,600+i][lane]
					if i==10:yard.strike_button(true)
					if i==12:yard.strike_button(false)
					yard._physics_process(DT)
					yard.character.present(1.,DT)
					yard.animate_hands(DT)
					var tr:Transform3D=yard.character.held_visual.global_transform
					for j in 3:
						var point:Vector3=tr.basis[j] if j<2 else tr.origin
						if not after:paths.append(point)
						else:max_error=maxf(max_error,paths[i*3+j].distance_to(point))
					var at:=marks.find(i)
					if not clip and at<0:continue
					if clip and third and i%2:continue
					wrist_copy(yard,camera,third)
					await RenderingServer.frame_post_draw
					var row:=int(axe)*12+lane*3+at
					if lane==0 and (not clip or i%2==0):
						wrist_frame(suite.stage,base+(i>>1),after,row)
					var index:int=base+[60+i,180+i,300+(i>>1)][lane]
					wrist_frame(studio,index,after,row+3)
				if after and clip:yard.quarry.cue.disconnect(wrist_audio)
				print("WRIST take=",lane," axe=",axe," after=",after," path error=",max_error," sound=",sound_ticks)
				suite.check(max_error<.00002 and yard._motion.resisted==(lane!=1),"same swing and response")
				if suite.failures:break
			if suite.failures:break
		if suite.failures:break
	eye.queue_free()
	studio.queue_free()
	if suite.failures:return
	if clip:
		print("WRIST cues=",cues," peak=",peak_audio)
		suite.check(cues==14 and peak_audio>1000 and peak_audio<32767,"wrist audio and impacts")
		suite.encode(frames,true,pcm)
	else:save_paired_sheet("wrist-preview.jpg",680)

func axe_sound(wave:AudioStreamWAV,pitch:float) -> void:
	# The generated timber split is 48 kHz. Match the 24 kHz voice track.
	mix(wave,pitch*wave.mix_rate/24000.)

func axe_framing(yard:Node) -> void:
	var yaw:=PI+.39
	yard.character.look_yaw=yaw
	yard.character.look_pitch=-.46
	yard.player.reset_at(yard.quarry.LOG_SITE+Basis(Vector3.UP,yaw).z*1.40,yaw)
	yard.character.reset_pose()
	await suite.practice(yard,30)
	sheet=Image.create_empty(1080,960,false,Image.FORMAT_RGB8)
	var outside:=0
	var positions:=[0,7,10,13,16,19,22,25,29,34,40,52]
	for t in 53:
		if t==1:yard.request_tool_strike()
		if t:await suite.practice(yard,1)
		var hand:Vector3=yard.body.parts.HandL.to_global(yard.pick.LEFT_SOCKET)
		var screen:Vector2=yard.view.unproject_position(hand)
		if not Rect2(0,0,720,480).has_point(screen) or yard.view.is_position_behind(hand):outside+=1
		var n:=positions.find(t)
		if n<0:continue
		print("AXE lift t=",t," lower grip=",screen)
		await RenderingServer.frame_post_draw
		var img:Image=suite.stage.get_texture().get_image()
		img.convert(Image.FORMAT_RGB8)
		img.resize(360,240,Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img,Rect2i(0,0,360,240),Vector2i((n%3)*360,(n/3)*240))
	print("AXE lift outside=",outside)
	suite.check(not outside,"lower hand stays on screen")
	save_paired_sheet("axe-lift.jpg",304)

func axe_grips(yard:Node) -> void:
	var proof=preload("handling_study.gd").new()
	proof.suite=suite
	proof.receipt=suite.receipt
	# Source, fitted rest and five paired poses, each bare and on wood.
	sheet=Image.create_empty(1600,3072,false,Image.FORMAT_RGB8)
	var marks:=[0,10,30,40,65]
	place(yard,false)
	var yaw:=PI+.39
	yard.character.look_yaw=yaw
	yard.character.look_pitch=-.46
	yard.player.reset_at(yard.quarry.LOG_SITE+Basis(Vector3.UP,yaw).z*1.40,yaw)
	yard.character.reset_pose()
	await suite.practice(yard,30)
	for row in marks.size():
		if row==1:yard.request_tool_strike()
		if row:await suite.practice(yard,marks[row]-marks[row-1])
		await proof.hand_review(yard,true,true)
		if not row:sheet.blit_rect(proof.sheet,Rect2i(0,0,1600,512),Vector2i.ZERO)
		sheet.blit_rect(proof.sheet,Rect2i(0,512,1600,512),Vector2i(0,512+row*512))
	suite.check(yard.quarry.timber==30,"grip check reached wood")
	save_paired_sheet("axe-grip.jpg")

func axe_guards(yard:Node,cost:RefCounted) -> void:
	var c=yard.character
	var axe:Mesh=c.held_visual.mesh
	yard.command(KEY_V)
	await suite.practice(yard,28)
	suite.check(yard.pick.full_body and c.held_visual.mesh==axe,"same long axe after V")
	yard.command(KEY_F7)
	await suite.practice(yard,20)
	suite.check(not yard.long_axe and not yard.pick.mounted and c.held_visual.mesh!=axe,"third-person hatchet restored")
	yard.command(KEY_F7)
	await suite.practice(yard,20)
	yard.strike_button(true)
	await suite.practice(yard,16)
	yard.command(KEY_V)
	yard.strike_button(false)
	await suite.practice(yard,40)
	suite.check(not yard._motion.active and yard.quarry.timber==60 and yard.infected.hp==100,"cancel before contact")
	suite.check(yard.pick.mounted and not yard.pick.full_body and c.held_visual.mesh==axe,"eye view remounted")
	yard.command(KEY_F7)
	await suite.practice(yard,16)
	suite.check(not yard.pick.mounted and c.held_visual.mesh!=axe and yard.handling.can_chop(yard),"one-handed hatchet restored")
	await compare_hands(yard,cost,false,false)

func axe_comparison(yard:Node,cost:RefCounted,mode:String) -> void:
	prior = mode=="-base"
	review = mode=="-sheet"
	clip = mode=="-film"
	var outside := Camera3D.new()
	if review or clip:
		suite.stage.add_child(outside)
		outside.fov = 43.
		make_caption()
		caption.add_theme_font_size_override("font_size",19)
	if review:sheet=Image.create_empty(1440,1920,false,Image.FORMAT_RGB8)
	if clip:
		pcm.resize(840*800)
		yard.quarry.cue.connect(axe_sound)
	voice_check = preload("zombie_voice.gd").new()
	if not await voice_check.setup(suite,yard):return
	var c = yard.character
	var p:Dictionary = yard.body.parts
	var tool:MeshInstance3D = c.held_visual
	yard.command(KEY_F7)
	await suite.practice(yard,30)
	var pick = yard.pick
	suite.check(yard.long_axe and pick.axe and pick.mounted and pick.haft,"long axe ready")
	if suite.failures:return
	var grip = preload("haft_study.gd").new()
	grip.suite = suite
	grip.check_grip(yard.body)
	if mode=="-framing":
		await axe_framing(yard)
		voice_check.close(yard)
		outside.free()
		return
	if mode=="-grip" or mode=="-guards":
		if mode=="-grip":await axe_grips(yard)
		else:await axe_guards(yard,cost)
		voice_check.close(yard)
		outside.free()
		return
	cost.start_cost()
	for third in [false,true]:
		if third:
			if clip:yard.quarry.cue.disconnect(axe_sound)
			yard.command(KEY_V)
		for lane in 4:
			var foe := lane%2==1
			var low := lane>=2
			var duration := 168 if foe else 252
			yard.keys.clear()
			yard.view.current=true
			place(yard,foe)
			yard.quarry.restore()
			var yaw := PI if foe else PI+.39
			var start:Vector3 = (yard.infected.START if foe else yard.quarry.LOG_SITE)+Basis(Vector3.UP,yaw).z*(1.28 if foe else 1.40)
			c.look_yaw=yaw
			c.look_pitch=(.17 if low else -.24) if foe else (-.22 if low else -.46)
			yard.player.reset_at(start,yaw)
			c.reset_pose()
			if low:yard.keys[KEY_CTRL]=true
			await suite.practice(yard,30)
			suite.check(c.third==third and yard.body.local_view!=third and yard.player.duck==low,"camera and stance")
			if not prior:
				suite.check(pick.mounted and pick.axe and pick.full_body==third and tool.mesh==pick._axe_mesh,"both views retain the long axe")
				if not pick.mounted:return
			if clip or review:
				if third:
					var centre := start+Basis(Vector3.UP,yaw)*Vector3(0,.92 if low else 1.07,-.60)
					var offset:=Vector3(-2.87,.13,1.05) if foe else Vector3(-2.69,.06,1.78)
					if low and foe:offset=Vector3(2.91,.2,.81)
					outside.global_position=centre+Basis(Vector3.UP,yaw)*offset
					outside.look_at(centre)
					outside.current=true
				caption.text=("Third person" if third else "First person")+"    /    "+("Crouching" if low else "Standing")+"    /    "+("Zombie A" if foe else "Timber")
			var prev:int=yard.infected.hp if foe else yard.quarry.timber
			var marks:Array[int]=[]
			var slip:=0.
			var drift:=0.
			var spine:=0.
			var face:=INF
			var closest:=-1
			var arm:=0.
			var top:=-INF
			var floor_y:=INF
			var error:=0.
			var lead:Vector3=p.BootL.position
			var rear:Vector3=p.BootR.position
			var travel:=PackedFloat32Array()
			var old:=Vector3.ZERO
			for i in duration:
				await suite.physics_frame
				tick = (420 if low else 0)+(252 if foe else 0)+i
				if third and (clip or review) and not foe and i==112:
					yard.view.current=true
					caption.text="Third person    /    Chase camera    /    Timber"
				cost.begin_tick()
				if i==AXE_PRESS:yard.strike_button(true)
				if i==(AXE_PRESS+2 if foe else AXE_PRESS+102):yard.strike_button(false)
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				var tip:=tool.to_global(AXE.EDGE)
				var eye:Vector3=yard.view.get_camera_transform().affine_inverse()*tip
				var sample:Vector3=tip if third else eye
				if i>=AXE_PRESS+33 and i<=AXE_PRESS+45:travel.append(snappedf(sample.distance_to(old)*1000.,.1))
				old=sample
				if pick.mounted:
					var shaft:=tool.to_global(Vector3(-.012,.133,0))
					var head:Vector3=p.Head.global_position
					var clearance:=head.distance_to(Geometry3D.get_closest_point_to_segment(head,tool.to_global(Vector3(-.012,-.2,0)),shaft))
					if clearance<face:
						face=clearance
						closest=i
					top=maxf(top,tip.y)
					floor_y=minf(floor_y,tip.y)
					slip=maxf(slip,maxf(tool.to_global(pick.haft.seat).distance_to(p.HandL.to_global(pick.LEFT_SOCKET)),
						tool.to_global(pick.haft.guide).distance_to(p.HandR.to_global(pick.Hatchet.SOCKET))))
					for side in ["L","R"]:
						var elbow:Vector3=p["Forearm"+side].position
						arm=maxf(arm,maxf(absf(elbow.distance_to(p["UpperArm"+side].position)-.30),absf(elbow.distance_to(p["Hand"+side].position)-.26)))
				drift=maxf(drift,maxf(lead.distance_to(p.BootL.position),rear.distance_to(p.BootR.position)))
				spine=maxf(spine,p.Torso.position.distance_to(p.Pelvis.position))
				var hp:int=yard.infected.hp if foe else yard.quarry.timber
				if hp!=prev:
					marks.append(i)
					var point:Vector3=yard.infected.impact.point if foe else yard.quarry.to_global(yard.quarry.cut)
					var gap:=tip.distance_to(point) if third else Vector2(eye.x,eye.y).length()
					error=maxf(error,gap)
					print("AXE hit ",third,"/",lane," t=",i," hp=",hp," edge=",yard.player.to_local(tip)," aim=",yard.player.to_local(point)," gap=",gap)
					if clip and not third and foe:
						var thump=yard.handling._feedback.sounds[0]
						axe_sound(thump.stream,thump.pitch_scale)
					if not prior:
						suite.check(yard._motion.resisted and pick.response==(pick.FLESH if foe else pick.WOOD),"correct resistance")
						suite.check(prev-hp==(26 if foe else 30),"one damage event")
					prev=hp
				if foe:voice_check.observe(yard.infected,tick,pcm if clip and not third else PackedByteArray())
				var shot:int=([18,46,63,71] if foe else [18,46,63,155]).find(i) if review else -1
				if i%4==0 or shot>=0 or (clip and i%2==0):
					await RenderingServer.frame_post_draw
					if i%4==0:cost.sample_draw()
					if shot>=0 or (clip and i%2==0):paired_frame(third,lane,shot)
			print("AXE third=",third," lane=",lane," mounted=",pick.mounted," ticks=",marks," slip=",slip," arm=",arm," drift=",drift," seam=",spine," face=",face," at=",closest," y=",Vector2(floor_y,top)," error=",error)
			if not lane:
				print("AXE travel mm ",travel)
				if not prior:
					for k in range(3,7):suite.check(travel[k]>travel[k-1],"accelerate through contact")
			suite.check(not yard._motion.active,"recovery")
			if not prior:
				suite.check(marks==([63] if foe else [63,153]),"same contact tick in both views")
				suite.check(slip<.002 and arm<.002,"palms stay on shaft and arm lengths stay fixed")
				suite.check(error<(.035 if third else .002),"axe meets the target in the active view")
				if third:suite.check(spine<.001 and drift<.002 and face>.14 and floor_y>0.,"joined body, planted feet and clear head")
	cost.log_cost("AXE cost")
	yard.view.current=true
	outside.free()
	if clip or review:caption.queue_free()
	voice_check.close(yard)
	if not prior:suite.check(voice_check.hits==[315,735,315,735],"four hurt cues on contact")
	print("AXE voice=",voice_check.hits," cues=",cues," peak=",peak_audio," voice_peak=",voice_check.peak)
	yard.keys.clear()
	yard.command(KEY_V)
	await suite.practice(yard,24)
	if clip:
		suite.check(cues==16 and peak_audio<32767 and voice_check.peak<32767.,"cuts, splits, hits and withdrawal without clipping")
		if not suite.failures:suite.encode(frames,true,pcm)
	if review:save_paired_sheet("axe-views.jpg")

func body_comparison(yard:Node,cost:RefCounted,mode:String) -> void:
	var baseline := mode=="-base"
	var depth := mode.begins_with("-depth")
	var film := mode=="-film"
	var stills := mode.ends_with("-sheet")
	var observer := Camera3D.new()
	if film or stills:
		suite.stage.add_child(observer)
		observer.fov = 43.
		make_caption()
		caption.add_theme_font_size_override("font_size",21)
	if film:
		pcm.resize(720*800)
		yard.quarry.cue.connect(mix)
	if stills:sheet = Image.create_empty(1080,2160,false,Image.FORMAT_RGB8)
	var extra := RID()
	if depth:
		suite.check(yard._arm_pass==null,"no second camera in depth control")
	elif not baseline:
		suite.check(yard._arm_pass!=null,"separate arm viewport available")
		if suite.failures:return
		extra=yard._arm_pass.viewport.get_viewport_rid()
		RenderingServer.viewport_set_measure_render_time(extra,true)
	var arm_cpu := 0.
	var arm_gpu := 0.
	var arm_calls := 0
	var arm_tris := 0
	var c = yard.character
	var p:Dictionary = yard.body.parts
	var tool:MeshInstance3D = c.held_visual
	var pick = yard.pick
	var hp_limit:int = yard.quarry.HEALTH
	cost.start_cost()
	for third in [false,true]:
		if third:
			if film:yard.quarry.cue.disconnect(mix)
			yard.command(KEY_V)
		for lane in 3:
			yard.view.current = true
			place(yard,false)
			yard.keys.clear()
			yard.quarry.restore()
			var yaw := PI*1.52 if lane==0 else PI-.51
			var start := Vector3(-5.4,.004,6.6) if lane==0 else Vector3(-2.6,.004,2.8)
			c.look_yaw = yaw
			c.look_pitch = [-1.46,-.32,-.51][lane]
			yard.player.reset_at(start,yaw)
			c.reset_pose()
			await suite.practice(yard,26)
			suite.check(c.third==third and yard.body.local_view!=third,"actual camera mode")
			if depth:
				await RenderingServer.frame_post_draw
				suite.check(yard._foreground.depth.active!=third,"depth protection follows V")
			elif not baseline:
				await RenderingServer.frame_post_draw
				var overlay = yard._arm_pass
				var layer:int = overlay.Meshes.ARM_LAYER
				suite.check(overlay.overlay_active!=third and overlay.canvas.visible!=third,"overlay follows V")
				var casts_pick := false
				for caster in yard._arm_shadows:
					if caster.visible and caster.mesh==tool.mesh:
						casts_pick = caster.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
				suite.check(casts_pick!=third,"shadow-only pick follows the eye view")
				suite.check((p.Pelvis.layers&layer)==0 and (p.Torso.layers&layer)==0,"normal body depth")
				for arm in [p.ForearmR,p.ForearmL,p.HandR,p.HandL,p.UpperArmL,p.UpperArmR,tool]:
					suite.check(((arm.layers&layer)!=0)!=third,"isolated arm and tool layers")
				suite.check(third or ((yard.view.cull_mask&layer)==0 and overlay.camera.cull_mask==layer and
					overlay.camera.global_transform.is_equal_approx(yard.view.global_transform)),"matched cameras")
			if film or stills:
				if third and lane<2:
					var focus:Vector3 = start+yard.player.global_basis*Vector3(0,1.04,-.35)
					observer.global_position=focus+yard.player.global_basis*Vector3(2.94,.075,-.34 if lane==0 else .60)
					observer.look_at(focus)
					observer.current = true
				var lens := "First person   /   Depth" if depth else "First person"
				if third:lens = "Third person" if lane==2 else "Third person   /   Side"
				caption.text = lens+"    ·    "+["Crouch","Granite","Low strike"][lane]
			var first_hit := -1
			var hp := hp_limit
			var drift := 0.
			var slip := 0.
			var socket := 0.
			var floor_clearance := INF
			var spine := 0.
			var face := INF
			var rear_angle := 0.
			var high := -INF
			var reach := 0.
			var miss := 0.
			var ankle:Vector3
			var heel:Vector3
			for i in 240:
				await suite.physics_frame
				tick = lane*240+i
				cost.begin_tick()
				if i==5:yard.keys[KEY_CTRL] = true
				if i==30 or (lane==1 and i==135):yard.strike_button(true)
				if i==32 or (lane==1 and i==137):yard.strike_button(false)
				if lane!=1 and i==203:yard.keys.clear()
				yard._physics_process(DT)
				c.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				var tip:Vector3 = tool.to_global(pick.TIP)
				if i==26:
					ankle = p.BootL.position
					heel = p.BootR.position
				if i>=26 and i<200:
					drift = maxf(drift,maxf(ankle.distance_to(p.BootL.position),heel.distance_to(p.BootR.position)))
					var grip:Vector3 = p.HandL.to_global(pick.LEFT_SOCKET)
					var point:Vector3 = tool.to_local(grip)
					slip = maxf(slip,Vector2(point.x+.012,point.z).length()*pick.SCALE)
					if not baseline:
						var lead:Vector3 = p.HandR.to_global(pick.Hatchet.SOCKET)
						socket = maxf(socket,maxf(grip.distance_to(tool.to_global(pick.haft.seat)),lead.distance_to(tool.to_global(pick.haft.guide))))
						floor_clearance = minf(floor_clearance,tip.y)
						if third:
							spine = maxf(spine,p.Torso.position.distance_to(p.Pelvis.position))
							spine = maxf(spine,absf(p.Neck.position.distance_to(p.Pelvis.position)-.47))
							var head:Vector3 = p.Head.global_position
							face = minf(face,head.distance_to(Geometry3D.get_closest_point_to_segment(head,
								tool.to_global(Vector3(-.012,-.17,0)),tool.to_global(Vector3(-.012,.133,0)))))
							rear_angle = maxf(rear_angle,p.ShinR.basis.y.angle_to(Vector3.DOWN))
					reach = maxf(reach,maxf(p.ForearmR.position.distance_to(p.HandR.position),p.ForearmL.position.distance_to(p.HandL.position)))
					high = maxf(high,tip.y)
				if hp!=yard.quarry.remaining:
					hp = yard.quarry.remaining
					if first_hit<0:first_hit = i
					var target:Vector3 = yard.quarry.to_global(yard.quarry.spot)
					miss = maxf(miss,tip.distance_to(target))
					print("BODY contact third=",third," lane=",lane," tick=",i," hp=",hp," tip=",yard.player.to_local(tip)," aim=",yard.player.to_local(target))
				var row:int = [[26,54,67],[54,67],[67]][lane].find(i) if stills else -1
				if row>=0 or (film and i%2==0):
					await RenderingServer.frame_post_draw
					var frame:Image = suite.stage.get_texture().get_image()
					frame.convert(Image.FORMAT_RGB8)
					if stills:
						frame.resize(540,360,Image.INTERPOLATE_LANCZOS)
						sheet.blit_rect(frame,Rect2i(0,0,540,360),Vector2i(540 if third else 0,(row+[0,3,5][lane])*360))
					elif not third:frames.append(frame.save_jpg_to_buffer(.95))
					else:
						var n := tick>>1
						var other := Image.new()
						suite.check(other.load_jpg_from_buffer(frames[n])==OK,"first-person pair")
						var pair := Image.create_empty(1440,480,false,Image.FORMAT_RGB8)
						pair.blit_rect(other,Rect2i(0,0,720,480),Vector2i.ZERO)
						pair.blit_rect(frame,Rect2i(0,0,720,480),Vector2i(720,0))
						frames[n]=pair.save_jpg_to_buffer(.94)
				elif i%4==0:
					await RenderingServer.frame_post_draw
				if i%4==0:
					cost.sample_draw()
					if extra.is_valid() and not third:
						arm_cpu+=RenderingServer.viewport_get_measured_render_time_cpu(extra)
						arm_gpu+=RenderingServer.viewport_get_measured_render_time_gpu(extra)
						for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
							arm_calls+=RenderingServer.viewport_get_render_info(extra,kind,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
							arm_tris+=RenderingServer.viewport_get_render_info(extra,kind,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)
			print("BODY third=",third," lane=",lane," slide=",drift," off_shaft=",slip," forearm=",reach," high=",high," error=",miss)
			suite.check(hp==[60,0,30][lane],"registered contacts in both views")
			suite.check(not yard._motion.active,"complete return before resetting the sample")
			if not baseline:
				print("BODY joints error=",socket," spine=",spine," tip_low=",floor_clearance)
				suite.check(slip<.002 and socket<.002 and reach<.261 and drift<.001,"two hands and planted soles")
				if lane:suite.check(first_hit==67,"shared pickaxe impact clock")
				if third:
					print("BODY shaft to face=",face," rear shin degrees=",rad_to_deg(rear_angle))
					suite.check(face>.14 and rear_angle<deg_to_rad(55.),"face clearance and rear knee travel")
					suite.check(spine<.001 and high>1.65,"connected torso and overhead lift")
					suite.check(miss<.035 and floor_clearance>=0.,"pick reaches the sample and clears the floor")
	cost.log_cost("BODY cost")
	if extra.is_valid():
		print("BODY arm pass cpu_ms=",arm_cpu," gpu_ms=",arm_gpu," draws=",arm_calls," primitives=",arm_tris)
		suite.check(arm_calls>0 and arm_gpu>0,"foreground rendered")
		RenderingServer.viewport_set_measure_render_time(extra,false)
	yard.keys.clear()
	yard.view.current=true
	if film or stills:caption.queue_free()
	observer.free()
	yard.command(KEY_V)
	await suite.practice(yard,24)
	if extra.is_valid():
		await RenderingServer.frame_post_draw
		suite.check(yard._arm_pass.overlay_active and not pick.full_body and pick.mounted,"return to eye view")
		var old_pick := tool.mesh
		yard._select_sample(2)
		await suite.practice(yard,12)
		await RenderingServer.frame_post_draw
		suite.check((tool.layers&yard._arm_pass.Meshes.ARM_LAYER)!=0 and not pick.mounted,"layer follows the new tool")
		for caster in yard._arm_shadows:
			suite.check(not caster.visible or caster.mesh!=old_pick,"no stale pick shadow after equip")
	if film:
		suite.check(cues>=3 and peak_audio>0,"recorded granite contacts")
		suite.encode(frames,true,pcm)
	if stills:
		var data := sheet.save_jpg_to_buffer(.91)
		if data.size()>544*1024:data=sheet.save_jpg_to_buffer(.87)
		suite.check(data.size()>0 and data.size()<=544*1024,"pick view comparison size")
		if data.size()>0 and data.size()<=544*1024:
			var out := FileAccess.open(suite.receipt.path_join("pick-views.jpg"),FileAccess.WRITE)
			suite.check(out!=null and out.store_buffer(data),"save pick views")

func stance_comparison(yard:Node,cost:RefCounted,mode:String) -> void:
	var film := mode=="-film"
	var stills := mode=="-pick" or mode=="-axe"
	var outside := Camera3D.new()
	if film or stills:
		make_caption()
		caption.add_theme_font_size_override("font_size",22)
		suite.stage.add_child(outside)
		outside.fov = 43.
	if stills:sheet = Image.create_empty(1440,1920,false,Image.FORMAT_RGB8)
	var p:Dictionary = yard.body.parts
	var vest:MeshInstance3D = p.Torso
	var points := PackedVector3Array()
	for s in vest.mesh.get_surface_count():
		points.append_array(vest.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	var ticks := 0
	var wrists := Vector3.ZERO
	var deepest := -INF
	var angles := PackedFloat32Array()
	var clearance := INF
	var drift := 0.
	var slide := 0.
	cost.start_cost()
	for pose in 3:
		if mode!="-base":yard.command(KEY_F9)
		if mode!="-base":suite.check(yard.body.crouch_pose.choice==pose+1,"F9 selects crouch")
		for row in [1,3]:
			if (mode=="-pick" and row!=1) or (mode=="-axe" and row!=3):continue
			place(yard,false)
			if film or stills:
				yard.character.look_yaw = PI*1.52
				yard.player.reset_at(Vector3(-5.4,.004,6.6),yard.character.look_yaw)
			yard.keys.clear()
			yard.keys[KEY_CTRL] = true
			yard._select_sample(SLOTS[row])
			if row==3:yard.command(KEY_F7)
			yard.character.look_pitch = deg_to_rad(-86.)
			await suite.practice(yard,32)
			suite.check(yard.player.duck and yard.body.local_view and yard.character.crouch_blend>.999 and
					yard.handling.style==2 and yard.pick.mounted and yard.pick.axe==(row==3),"grounded crouched tool")
			var left:Vector3 = p.BootL.position
			var right:Vector3 = p.BootR.position
			var active := 0
			var strike := 36+(37 if row==1 else 44)
			var moments := [12,36+(24 if row==1 else 28),strike]
			var title:String = ["A   Tactical","B   Natural squat","C   Survivor"][pose]
			title += "    /    "+("Pickaxe" if row==1 else "Two-handed axe")
			for i in 180:
				await suite.physics_frame
				cost.begin_tick()
				if i==36:yard.strike_button(true)
				if i==39:yard.strike_button(false)
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks += 1
				if yard._motion.active:active += 1
				var local:Transform3D = yard.view.get_camera_transform().affine_inverse()*vest.global_transform
				for point in points:
					clearance = minf(clearance,(local*point).length_squared())
				drift = maxf(drift,vest.position.distance_to(p.Pelvis.position))
				slide = maxf(slide,maxf(left.distance_to(p.BootL.position),right.distance_to(p.BootR.position)))
				wrists += p.HandR.position+p.HandL.position
				if i>=strike+6 and i<=strike+24:
					deepest = maxf(deepest,maxf(p.HandR.position.z,p.HandL.position.z))
				if i==12:
					for knee in [p.ShinL,p.ShinR]:
						angles.append(snappedf(rad_to_deg(asin((p.Pelvis.position.y-knee.position.y)/.45)),.1))
					print("CROUCH pose=",pose," tool=",row," hip=",p.Pelvis.position," knee=",p.ShinL.position," boots=",left,right)
				var shot := moments.find(i) if stills else -1
				if shot>=0 or (film and i%2==0):
					caption.show()
					caption.text = title
					if stills:caption.text += "    /    "+["Rest","Lift","Strike"][shot]
					await stance_pair(yard,outside,pose,shot)
					cost.sample_draw()
				elif i%4==0:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
			suite.check(active>40 and not yard._motion.active,"complete stroke")
	cost.log_cost("CROUCH pose cost")
	print("CROUCH ticks=",ticks," gap=",drift," clearance=",sqrt(clearance)," slide=",slide," thighs=",angles," wrists=",wrists)
	suite.check(drift<.001 and sqrt(clearance)>.085 and slide<.001,"joined belt, clear lens and planted feet")
	print("CROUCH deepest wrist on recovery=",deepest)
	if mode=="-base":
		suite.check(wrists.distance_to(Vector3(66.52589,1531.698,238.7461))<.01,"matched two-tool wrist paths")
	else:
		suite.check(deepest<.20,"both wrists stay ahead of the chest on recovery")
	if mode!="-base":
		yard.command(KEY_F9)
		await suite.practice(yard,3)
		suite.check(yard.body.crouch_pose.choice==0 and p.Pelvis.position.distance_to(Vector3(0,.515,.307))<.001 and
				p.BootR.basis.is_equal_approx(Basis.IDENTITY),"F9 restores original crouch")
	yard.keys.clear()
	if film or stills:caption.queue_free()
	outside.free()
	if mode.is_empty():
		# Keep the separate recoil checks out of the matched cost sample.
		for pose in 3:
			yard.command(KEY_F9)
			await crouched_impacts(yard,points)
			suite.check(yard.body.crouch_pose.choice==pose+1 and yard.body._stance_weight==0.,"standing and view cut")
	if film:suite.encode(frames,true)
	if stills:
		var data := sheet.save_jpg_to_buffer(.92)
		suite.check(data.size()>0 and data.size()<=960*1024,"stance sheet size")
		if data.size()>0 and data.size()<=960*1024:
			var name := "crouch-pickaxe.jpg" if mode=="-pick" else "crouch-axe.jpg"
			var out := FileAccess.open(suite.receipt.path_join(name),FileAccess.WRITE)
			suite.check(out!=null and out.store_buffer(data),"save stance comparison")

# No physics step or new solver pass between lenses. Only expose the
# first-person survivor's shadow-only head to the inspection camera.
func stance_pair(yard:Node,outside:Camera3D,column:int,shot:int) -> void:
	await RenderingServer.frame_post_draw
	var first:Image = suite.stage.get_texture().get_image()
	var focus:Vector3 = yard.player.global_position+yard.player.global_basis*Vector3(0,.66,.085)
	outside.global_position = focus+yard.player.global_basis*Vector3(1.99,.10,-.305)
	outside.look_at(focus)
	var body = yard.body
	body.parts.Head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	body._left_eye.show()
	body._right_eye.show()
	outside.current = true
	caption.visible = shot<0
	caption.text = "Side view"
	await RenderingServer.frame_post_draw
	var side:Image = suite.stage.get_texture().get_image()
	yard.view.current = true
	body.parts.Head.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	body._left_eye.hide()
	body._right_eye.hide()
	for img:Image in [first,side]:
		img.convert(Image.FORMAT_RGB8)
		if shot>=0:img.resize(480,320,Image.INTERPOLATE_LANCZOS)
	if shot>=0:
		var at := Vector2i(column*480,shot*640)
		sheet.blit_rect(first,Rect2i(0,0,480,320),at)
		sheet.blit_rect(side,Rect2i(0,0,480,320),at+Vector2i(0,320))
	else:
		var size := first.get_size()
		var pair := Image.create_empty(size.x*2,size.y,false,Image.FORMAT_RGB8)
		pair.blit_rect(first,Rect2i(Vector2i.ZERO,size),Vector2i.ZERO)
		pair.blit_rect(side,Rect2i(Vector2i.ZERO,size),Vector2i(size.x,0))
		frames.append(pair.save_jpg_to_buffer(.94))

func crouch_tile(x:int,y:int) -> void:
	var img:Image = suite.stage.get_texture().get_image()
	img.resize(330,220,Image.INTERPOLATE_LANCZOS)
	img.convert(Image.FORMAT_RGB8)
	sheet.blit_rect(img,Rect2i(0,0,330,220),Vector2i(x*330,y*220))

func crouched_tools(yard:Node,cost:RefCounted) -> void:
	var p:Dictionary = yard.body.parts
	var vest:MeshInstance3D = p.Torso
	var belt:MeshInstance3D = p.Pelvis
	var points := PackedVector3Array()
	for s in vest.mesh.get_surface_count():
		points.append_array(vest.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	print("CROUCH torso=",vest.mesh.get_aabb()," belt=",belt.mesh.get_aabb()," vertices=",points.size(),
			" near=",yard.view.near," fov=",yard.view.fov," rig=",yard.rig_enabled)
	var outside := Camera3D.new()
	if review:
		sheet = Image.create_empty(1320,1100,false,Image.FORMAT_RGB8)
		make_caption()
		suite.stage.add_child(outside)
		outside.fov = 46.
	var ticks := 0
	var drift := 0.
	var clearance := INF
	var cuts := 0
	var hands := Vector3.ZERO
	var angles := [-86.,-36.,-86.,-86.,-86.,-60.,-70.,-80.,-76.,-86.,-86.,-12.,0.,-33.]
	var rows := [1,1,1,3,2,0,4,5,6,7,3,3,1,2]
	var mark := [13,37,26,44,29,7,34,27]
	cost.start_cost()
	for lane in rows.size():
		var row:int = rows[lane]
		place(yard,false)
		yard.keys.clear()
		if lane>0 and lane!=10:yard.keys[KEY_CTRL] = true
		yard._select_sample(SLOTS[row])
		if row==3:yard.command(KEY_F7)
		yard.character.look_pitch = deg_to_rad(angles[lane])
		await suite.practice(yard,26)
		suite.check(yard.player.duck==(lane>0 and lane!=10),"crouch input")
		var gap := 0.
		var space := INF
		var inside := 0
		var stop:int = mark[row]+4
		for i in PERIOD[row]+12:
			await suite.physics_frame
			if lane==13:
				if i==1:yard.keys[KEY_D] = true
				if i==34:yard.keys.erase(KEY_D)
			if lane==10:
				if i==17:yard.keys[KEY_CTRL] = true
				if i==63:yard.keys.erase(KEY_CTRL)
			if lane==9:yard.character.look_pitch = deg_to_rad(lerpf(-86.,80.,float(i)/77.))
			cost.begin_tick()
			if i==4:yard.strike_button(true)
			if i==6:yard.strike_button(false)
			yard._physics_process(DT)
			yard.character.present(1.,DT)
			yard.animate_hands(DT)
			cost.end_tick()
			ticks += 1
			var lens:Transform3D = yard.view.get_camera_transform()
			var local:Transform3D = lens.affine_inverse()*vest.global_transform
			var d := INF
			var chopped := false
			var plane:float = yard.view.near
			var height := plane*tan(deg_to_rad(yard.view.fov*.5))
			for point in points:
				var q := local*point
				d = minf(d,q.length_squared())
				if q.z<=0. and q.z>=-plane and absf(q.x)<height*1.5 and absf(q.y)<height:chopped = true
			if chopped:inside += 1
			space = minf(space,sqrt(d))
			gap = maxf(gap,vest.position.distance_to(belt.position))
			hands += p.HandR.position+p.HandL.position
			var shot := -1
			if review and lane<5:
				if i==1:shot=0
				elif i==stop-9:shot=1
				elif i==stop:shot=2
				if shot>=0:caption.text = "%s  /  %s  %d  /  %s"%[LABELS[row],"Low" if lane else "Tall",angles[lane],["Rest","Lift","Strike"][shot]]
			if i%4==0 or shot>=0:
				await RenderingServer.frame_post_draw
				cost.sample_draw()
				if shot>=0:
					crouch_tile(shot,lane)
					if shot==1:
						var focus:Vector3 = belt.global_position+Vector3.UP*.13
						outside.global_position = focus+yard.player.global_basis*Vector3(1.40,.18,-.34)
						outside.look_at(focus)
						outside.current = true
						caption.text = LABELS[row]+"  /  Waist at lift"
						await RenderingServer.frame_post_draw
						crouch_tile(3,lane)
						yard.view.current = true
		drift = maxf(drift,gap)
		clearance = minf(clearance,space)
		cuts += inside
		print("CROUCH lane=",lane," ",LABELS[row]," gap_mm=",snappedf(gap*1000.,.1)," closest_mm=",snappedf(space*1000.,.1)," clipped=",inside)
	cost.log_cost("CROUCH cost")
	print("CROUCH ticks=",ticks," gap=",drift," clearance=",clearance," clipped=",cuts," wrists=",hands)
	suite.check(drift<.001 and clearance>.085 and cuts==0,"waist anchor and camera clearance")
	suite.check(hands.distance_to(Vector3(-14.61211,2074.394,40.2587))<.01,"matched wrist positions across the recorded swings")
	if review:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = suite.receipt
		proof.sheet = sheet
		proof.save_sheet("crouch-tools.jpg")
		caption.queue_free()
	outside.free()
	yard.keys.clear()
	await crouched_impacts(yard,points)

func crouched_impacts(yard:Node,points:PackedVector3Array) -> void:
	# Check the actual camera after recoil, including interpolated draws.
	# Use the same materials, buttons and collision queries as the yard.
	var rig = yard.quarry
	var p:Dictionary = yard.body.parts
	var closest := INF
	var gap := 0.
	var strikes := 0
	var kick := 0.
	yard.character.interpolate_motion = true
	for row in [1,3,2]:
		place(yard,false)
		rig.restore()
		yard.keys[KEY_CTRL] = true
		yard._select_sample(SLOTS[row])
		if row==3:yard.command(KEY_F7)
		var yaw := PI+(-.51 if row==1 else .39)
		yard.player.reset_at(Vector3(-2.6,.004,2.8),yaw)
		yard.character.look_yaw = yaw
		yard.character.look_pitch = -.32
		await suite.practice(yard,28)
		var hp:int = rig.HEALTH
		var period:int = PERIOD[row]
		for i in period*2+10:
			await suite.physics_frame
			if i==0:yard.strike_button(true)
			if i==period*2-4:yard.strike_button(false)
			yard._physics_process(DT)
			yard.character.present([.2,.5,.9][i%3],DT)
			yard.animate_hands(DT)
			var remain:int = rig.remaining if row==1 else rig.timber
			if remain!=hp:
				strikes += 1
				hp = remain
			var local:Transform3D = yard.view.get_camera_transform().affine_inverse()*p.Torso.global_transform
			for point in points:closest = minf(closest,(local*point).length_squared())
			gap = maxf(gap,p.Torso.position.distance_to(p.Pelvis.position))
			kick = maxf(kick,absf(yard.view.v_offset))
		suite.check(hp==0 and yard.player.duck,"crouched held impact "+LABELS[row])
	yard.keys.clear()
	yard.character.interpolate_motion = false
	print("CROUCH contact hits=",strikes," kick=",kick," closest=",sqrt(closest)," gap=",gap)
	suite.check(strikes==6 and kick>.002 and sqrt(closest)>.085 and gap<.001,"interpolated contact clearance")
	yard.command(KEY_V)
	await suite.practice(yard,18)
	suite.check(not yard.body.local_view and p.Torso.basis.is_conformal(),"third person keeps its rigid chest")
	yard.command(KEY_V)
	await suite.practice(yard,18)
	suite.check(yard.body.local_view and p.Torso.position.distance_to(p.Pelvis.position)<.001,"first person returns with attached vest")

func surfaces_test(yard:Node,cost:RefCounted,legacy:bool) -> void:
	var proof = preload("handling_study.gd").new()
	proof.suite = suite
	proof.receipt = suite.receipt
	suite.check(proof.world_limits(yard,cost),"world targeting")
	if suite.failures:return
	review = "--civilian-surfaces-sheet" in suite.args
	var check_feedback:bool = review or "--civilian-surfaces-hands-contact" in suite.args
	if check_feedback:
		voice_check = preload("zombie_voice.gd").new()
		if not await voice_check.setup(suite,yard):return
	if review:
		sheet = Image.create_empty(1080,1440,false,Image.FORMAT_RGB8)
		make_caption()
	var outputs := PackedInt32Array()
	var total := 0
	cost.start_cost()
	for row in SLOTS.size():
		var item:int = SLOTS[row]
		yard._select_sample(item)
		if row==3:yard.command(KEY_F7)
		for lane in 4:
			place(yard,lane==3)
			yard.quarry.restore()
			if lane==1 or lane==2:
				var yaw := PI+(-.51 if lane==1 else .39)
				var aim := -Basis(Vector3.UP,yaw).z
				var start := Vector3(-2.6,.004,2.8)
				if not item:start += aim*.57
				yard.player.reset_at(start,yaw)
				yard.character.look_yaw = yaw
				yard.character.look_pitch = (-.62 if not item else -.388) if lane==1 else -.25
			yard.infected.recovery = 5.
			if review:caption.text = LABELS[row]+"   /   "+["Air","Granite","Wood","Zombie A"][lane]
			await suite.practice(yard,21)
			var fx = yard.handling.hatchet.contact if row==2 else yard.handling.splash
			var blood:int = fx.bursts if fx else 0
			sound_ticks.clear()
			var last := 0
			var counts := 0
			var mark := -1
			var expected:int = [0,ROCK[row],LOG[row],42 if item else 12][lane]
			if legacy and (lane==2 or (lane==1 and item!=1)):expected = 0
			for i in 96:
				await suite.physics_frame
				tick = i
				cost.begin_tick()
				if i==1:
					if item:yard.request_tool_strike()
					else:yard.request_straight()
					suite.check(yard.handling.busy() or yard._motion.active,"action started "+LABELS[row])
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				total += 1
				var stone:int = 60-yard.quarry.remaining
				var wood:int = 0 if legacy else 60-yard.quarry.timber
				var flesh:int = 100-yard.infected.hp
				var damage := stone+wood+flesh
				if damage!=last:
					counts += 1
					mark = i
					last = damage
					suite.check([0,stone,wood,flesh][lane]==damage,"only aimed target")
				var capture:bool = review and ((lane>0 and mark>=0 and i==mark+(1 if item==4 else 4)) or
						(lane==0 and i==[16,41,30,47,31,9,37,29][row]))
				if i%4==0 or capture:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
					if capture:
						var img:Image = suite.stage.get_texture().get_image()
						img.resize(270,180,Image.INTERPOLATE_LANCZOS)
						img.convert(Image.FORMAT_RGB8)
						sheet.blit_rect(img,Rect2i(0,0,270,180),Vector2i(((lane+3)%4)*270,row*180))
			outputs.append(last)
			print("SURFACE ",LABELS[row]," lane=",lane," damage=",last," at=",mark," cues=",sound_ticks)
			suite.check(last==expected and counts==int(expected>0),"single contact %d/%d got %d expected %d" % [row,lane,last,expected])
			suite.check(not yard.handling.busy() and not yard._motion.active,"recovery")
			if check_feedback:
				suite.check(yard.infected.voice.reactions==int(lane==3),"voice only on Zombie A")
				fx = yard.handling.hatchet.contact if row==2 else yard.handling.splash
				suite.check(fx.bursts-blood==int(lane==3),"blood only on Zombie A")
			if lane in [1,2] and expected:
				suite.check(sound_ticks.count(mark)==1,"one surface sound at contact")
			if suite.failures:
				if check_feedback:voice_check.close(yard)
				return
	cost.log_cost("SURFACE cost")
	print("SURFACE strokes=32 ticks=",total," damage=",outputs)
	if check_feedback:
		voice_check.close(yard)
		voice_check = null
	if review:
		proof.sheet = sheet
		proof.save_sheet("surfaces.jpg")
		caption.queue_free()
	if not legacy:
		world_surfaces(yard,proof)
		await surface_guards(yard)

class Wear extends RefCounted:
	var uses := 0
	func snapshot() -> Dictionary:return {"revision":1}
	func wear_tool(_slot:int,_amount:int,_revision:int) -> Dictionary:
		uses += 1
		return {}

# Exercise the real world durability bridge without generating a map or
# changing inventory. A block never reaches its destruction threshold here.
func world_surfaces(yard:Node,proof:RefCounted) -> void:
	var game = proof.SceneQuery.new()
	yard.add_child(game)
	game.add_child(game.player_hud)
	var attack = preload("res://addons/player_runtime/world_attack.gd").new()
	attack.game = game
	attack.durability = ClassDB.instantiate("NativeWorldDurability")
	var actor = preload("res://addons/player_runtime/world_action_context.gd").new()
	actor.inventory = Wear.new()
	actor.active_slot = 0
	for row in SLOTS.size():
		actor.item = SLOTS[row]
		for material in ["stone","wood"]:
			var key:String = "%s/%d"%[material,row]
			var target := {"kind":"block","material":material,"name":material,"health":60,"key":key}
			var expected:int = ROCK[row] if material=="stone" else LOG[row]
			suite.check(attack.apply_target(target,actor) and actor.feedback.remaining==60-expected,"world work "+key)
	suite.check(actor.inventory.uses==14 and attack.material_damage(5,"stone",true)==30,"wear and terrain digging")
	print("SURFACE world applications=16 wear=",actor.inventory.uses," shovel terrain=",attack.material_damage(5,"stone",true))
	game.free()

func surface_guards(yard:Node) -> void:
	var rig = yard.quarry
	var origin := Vector3(-2.6,1.64,2.8)
	var rock:Vector3 = (rig.SITE+Vector3.UP*.65-origin).normalized()
	var log_aim:Vector3 = (rig.LOG_SITE+Vector3.UP*1.1-origin).normalized()
	var initial:Dictionary = rig.probe(origin,rock,1)
	suite.check(initial.get("collider")==rig.solid,"fixture ray")
	if suite.failures:return
	for item in 7:
		var reach := 1.65 if not item else 3.5
		for step in [-.025,.025]:
			var from:Vector3 = initial.position-rock*(reach+step)
			var hit:Dictionary = rig.probe(from,rock,item)
			suite.check((hit.get("collider")==rig.solid)==(step<0.),"work reach %d %f" % [item,step])
	# A nearer obstacle must prevent both damage and feedback on the sample.
	var blocker := StaticBody3D.new()
	var wall := CollisionShape3D.new()
	wall.shape = BoxShape3D.new()
	blocker.add_child(wall)
	yard.add_child(blocker)
	blocker.global_position = origin+rock*.78
	await suite.physics_frame
	var blocked:Dictionary = rig.probe(origin,rock,1)
	sound_ticks.clear()
	suite.check(blocked.get("collider")==blocker and rig.contact(yard,blocked,1)==yard.Contact.AIR and
			rig.remaining==60 and sound_ticks.is_empty(),"no hit through an obstruction")
	blocker.free()
	await suite.physics_frame
	for wood in [false,true]:
		var item := 2 if wood else 1
		var aim := log_aim if wood else rock
		var expected:int = yard.Contact.WOOD if wood else yard.Contact.STONE
		for swing in 2:
			var result:Dictionary = rig.probe(origin,aim,item)
			suite.check(not result.is_empty() and rig.contact(yard,result,item)==expected,"destructible sample")
		await suite.physics_frame
		var body:Node = rig.post if wood else rig.solid
		suite.check(not body.collision_layer and rig.probe(origin,aim,item).get("collider")!=body,"no ghost hit")
	suite.check(not rig.remaining and not rig.timber,"independent breakage")
	yard.command(KEY_T)
	await suite.practice(yard,2)
	suite.check(rig.remaining==60 and rig.timber==60 and rig.solid.collision_layer and rig.post.collision_layer
			and rig.post.visible and not rig.sparks.visible_instance_count and not rig.splinters.visible_instance_count,"T restores both samples")
	print("SURFACE range=14 blocked=1 broken=2 reset=2")

# One physical press per tool. Let it run just short of two full recoveries.
const PERIOD := [36,84,71,94,60,17,84,66]

func repeat_check(yard:Node,cost:RefCounted) -> void:
	var rig = yard.quarry
	suite.check(rig.chops.size()==3 and rig.knocks.size()==2 and rig.taps.size()==4,"Stillwood ready")
	var split:AudioStreamWAV = rig.sounds[rig.SPLIT].stream
	suite.check(split and split.mix_rate==48000 and is_equal_approx(split.get_length(),1.4),"timber break ready")
	if suite.failures:return
	voice_check = preload("zombie_voice.gd").new()
	if not await voice_check.setup(suite,yard):return
	if review:
		sheet = Image.create_empty(960,640,false,Image.FORMAT_RGB8)
		make_caption()
	var foe = yard.infected
	var contacts := 0
	var bursts := 0
	var ticks := 0
	var total := 0
	cost.start_cost()
	for lane in 2:
		if lane==1:
			place(yard,false)
			foe.receive(100,true)
			await suite.practice(yard,184)
			suite.check(foe.ragdoll!=null and foe.state==foe.DEAD,"physical body settled")
		for row in SLOTS.size():
			var item:int = SLOTS[row]
			yard._select_sample(item)
			if row==3:yard.command(KEY_F7)
			if not lane:
				place(yard,false)
				yard.quarry.restore()
				var yaw := PI+.39
				var start := Vector3(-2.6,.004,2.8)
				if not item:start -= Basis(Vector3.UP,yaw).z*.57
				yard.player.reset_at(start,yaw)
				yard.character.look_yaw = yaw
				yard.character.look_pitch = -.25
			else:
				var rib:Vector3 = foe.ragdoll.links[1].global_position
				yard.player.reset_at(Vector3(rib.x,.004,rib.z-.64),PI)
				yard.character.look_yaw = PI
				yard.character.look_pitch = atan2(rib.y-yard.eye_actual-.004,.64)
			if review:caption.text = LABELS[row]+("    /    Body" if lane else "    /    Wood")
			await suite.practice(yard,24)
			if lane:
				# After moving the player, allow the body to settle against the
				# boots. Aim once at the live ribs, never track during a swing.
				var start:Vector3 = yard.player.global_position+Vector3.UP*yard.eye_actual
				var offset:Vector3 = foe.ragdoll.links[1].global_position-start
				var old:Vector3 = -(yard.player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)).z
				print("REPEAT aim ",LABELS[row]," distance=",offset.length()," initial error=",offset.slide(old).length())
				yard.character.look_yaw = atan2(-offset.x,-offset.z)
				yard.character.look_pitch = asin(offset.normalized().y)
			var fx = yard.handling.hatchet.contact if row==2 else yard.handling.splash
			var initial:int = fx.bursts if fx else 0
			var voice:int = foe.voice.reactions
			var last:int = foe.ragdoll.strikes if lane else yard.quarry.timber
			var marks := PackedInt32Array()
			var first_wave:AudioStream
			sound_ticks.clear()
			var period:int = PERIOD[row]
			for i in (period+15 if lane else period*2+16):
				await suite.physics_frame
				tick = i
				cost.begin_tick()
				if not i:yard.strike_button(true)
				if i==(3 if lane else period*2-3):yard.strike_button(false)
				yard._physics_process(DT)
				yard.character.present(1.,DT)
				yard.animate_hands(DT)
				cost.end_tick()
				ticks += 1
				if lane and i==[13,37,26,44,29,7,34,27][row]:
					var origin:Vector3 = yard.player.global_position+Vector3.UP*yard.eye_actual
					var aim:Vector3 = -(yard.player.global_basis*Basis(Vector3.RIGHT,yard.character.look_pitch)).z
					var offset:Vector3 = foe.ragdoll.links[1].global_position-origin
					print("REPEAT contact ",LABELS[row]," distance=",offset.length()," error=",offset.slide(aim).length()," note=",foe.note)
				var now:int = foe.ragdoll.strikes if lane else yard.quarry.timber
				if now!=last:
					marks.append(i)
					last = now
					if lane:
						suite.check(foe.impact.on_body and foe.impact.point.distance_to(foe.ragdoll.links[1].global_position)<.55,"actual body point")
						if item and row!=2:suite.check(yard._motion.resisted,"tool checks against body")
					else:
						var sound:AudioStream = rig.sounds[rig.CHOP].stream
						var bank:Array = rig.chops if item in [1,2] else (rig.taps if item in [3,4,5] else rig.knocks)
						suite.check(sound in bank and sound!=first_wave and sound_ticks.has(i),"alternating wood sample on contact")
						first_wave = sound
						suite.check(sound_ticks.count(i)==(1 if now else 2) and last_wave==(sound if now else split),"break only on destruction")
				var capture:bool = review and not marks.is_empty() and i==marks[0]+(1 if item==4 else 3)
				if i%4==0 or capture:
					await RenderingServer.frame_post_draw
					cost.sample_draw()
					if capture:
						var img:Image = suite.stage.get_texture().get_image()
						img.resize(240,160,Image.INTERPOLATE_LANCZOS)
						img.convert(Image.FORMAT_RGB8)
						sheet.blit_rect(img,Rect2i(0,0,240,160),Vector2i((row%4)*240,(lane*2+row/4)*160))
			fx = yard.handling.hatchet.contact if row==2 else yard.handling.splash
			var spray:int = (fx.bursts if fx else 0)-initial
			print("REPEAT ",LABELS[row]," body=",lane," marks=",marks," bursts=",spray," cues=",sound_ticks," voice=",foe.voice.reactions-voice)
			suite.check(foe.voice.reactions==voice and foe.hp==(0 if lane else 100),"no damage or hurt voice")
			suite.check(marks.size()==(1 if lane else 2) and spray==lane,"one contact per swing "+LABELS[row])
			if not lane and marks.size()==2:
				suite.check(marks[1]-marks[0]==period and rig.timber==60-2*LOG[row],"repeat only after recovery "+LABELS[row])
				if row==1 or row==3:
					for mark in marks:
						suite.check(sound_ticks.count(mark-8)==1,"one swish before each cut "+LABELS[row])
			if lane and row==2:suite.check(fx.stain.visible,"hatchet film on a body strike")
			suite.check(not yard.handling.busy() and not yard._motion.active,"release after recovery")
			if lane:bursts += spray
			else:contacts += marks.size()
			total += marks.size()
	cost.log_cost("REPEAT cost")
	print("REPEAT ticks=",ticks," wood=",contacts," physical=",total-contacts," spray=",bursts)
	suite.check(contacts==16 and bursts==8 and total==24,"held work and single body strikes")
	# Swing over the same body after a confirmed hit. Previous impact data
	# must never turn a miss into resistance, a wet edge or another burst.
	yard._select_sample(2)
	yard.character.look_pitch = .6
	await suite.practice(yard,24)
	var blade = yard.handling.hatchet
	var strikes:int = foe.ragdoll.strikes
	var prior:int = blade.contact.bursts
	var reactions:int = foe.voice.reactions
	yard.strike_button(true)
	yard.strike_button(false)
	await suite.practice(yard,78)
	suite.check(blade.misses==1 and not blade.caught and not blade.contact.stain.visible and
			blade.contact.bursts==prior and foe.ragdoll.strikes==strikes and foe.hp==0 and
			foe.voice.reactions==reactions,"clear air above a body")
	print("REPEAT air misses=",blade.misses," strikes=",foe.ragdoll.strikes-strikes," spray=",blade.contact.bursts-prior)
	voice_check.close(yard)
	if review:
		var proof = preload("handling_study.gd").new()
		proof.suite = suite
		proof.receipt = suite.receipt
		proof.sheet = sheet
		proof.save_sheet("repeat.jpg")
		caption.queue_free()
	await repeat_cancel(yard)
	check_timber_break(yard,split)

func check_timber_break(yard:Node,split:AudioStreamWAV) -> void:
	# Exhaust the post with every tool, including low-damage strikes.
	# A stale contact after destruction cannot play the tail a second time.
	var rig = yard.quarry
	var hit := {"collider":rig.post,"position":rig.LOG_SITE+Vector3.UP,"normal":Vector3.FORWARD}
	var total := 0
	for row in SLOTS.size():
		rig.restore()
		yard.long_axe = row==3
		sound_ticks.clear()
		var count:int = rig.HEALTH/LOG[row]
		for i in count:
			var last:bool = i==count-1
			suite.check(rig.contact(yard,hit,SLOTS[row])==yard.Contact.WOOD,"registered wood contact")
			suite.check((last_wave==split)==last,"finishing sound "+LABELS[row])
		total += count
		suite.check(rig.contact(yard,hit,SLOTS[row])==yard.Contact.AIR and sound_ticks.size()==count+1,"one break "+LABELS[row])
		suite.check(is_equal_approx(rig.sounds[rig.SPLIT].pitch_scale,.96 if row==3 else 1.),"break pitch")
	yard.long_axe = false
	rig.restore()
	print("REPEAT timber hits=",total," breaks=",SLOTS.size()," frames=",split.data.size()/2)

func repeat_cancel(yard:Node) -> void:
	yard.command(KEY_T)
	await suite.practice(yard,3)
	place(yard,false)
	yard._select_sample(2)
	await suite.practice(yard,24)
	yard.strike_button(true)
	yard.pause_lab(true)
	yard.pause_lab(false)
	suite.check(yard._held_strike<0,"pause and focus loss disarm")
	await suite.practice(yard,78)
	suite.check(not yard.handling.busy(),"no repeat on resume")
	yard.strike_button(true)
	yard._select_sample(1)
	suite.check(yard._held_strike<0,"change item disarms")
	await suite.practice(yard,27)
	yard.strike_button(true)
	yard.command(KEY_T)
	await suite.practice(yard,3)
	suite.check(yard._held_strike<0 and not yard._motion.active,"round reset disarms")
	yard.strike_button(true)
	yard.strike_button(false)
	await suite.practice(yard,96)
	suite.check(not yard._motion.active and yard._held_strike<0,"tap releases without replay")
	print("REPEAT cancel pause=1 switch=1 reset=1 tap=1")
