# SPDX-License-Identifier: 0BSD
# Use only the temporary study survivor, its own belt and direct Godot events.
extends RefCounted

const DT:=1./60.
const LAB:="res://addons/addon_character_calibration/"
const ITEMS:=["Punch","Hatchet","Pickaxe","Hammer","Assembly tool","Shovel","Torch","Scoop","Pour","Point","Low punch","Low hatchet"]
const SLOT:=[7,1,0,2,3,4,5,6,6,7,7,1]
const CONTACT:=[11,34,50,28,6,34,26,58,73,26,11,34]
const RETURN:=[29,66,102,60,17,84,66,144,168,54,29,66]
const WALK:=[1,3,6,9,11]
const LEAD:=12
const TAIL:=12
var suite:SceneTree
var stage:SubViewport
var yard:Node
var cost:RefCounted
var control:bool
var measure:bool
var proof:bool
var receipt:=""
var track:=PackedVector3Array()
var frames:=PackedInt32Array()
var samples:=0
var active:=0
var contacts:=0
var max_slip:=0.
var max_link:=0.

func run(tree:SceneTree)->void:
	suite=tree
	var args:=OS.get_cmdline_user_args()
	for arg in args:
		if arg.begins_with("--check-evidence-dir="):receipt=arg.get_slice("=",1)
	if receipt.is_empty() or "--isolated-render" not in args or "--yard-review" not in args:
		tree.check(false,"isolated third-person study required")
		return
	measure="--no-captures" in args
	proof="--proof" in args
	control="--expect-blocked" in args
	var lab=load(LAB+"anatomy/yard_study.gd")
	var actions=load(LAB+"anatomy/tool_motion.gd")
	if not lab or not lab.can_instantiate() or not actions or not actions.can_instantiate():
		tree.check(false,"load the study action scripts")
		return
	stage=SubViewport.new()
	yard=tree.hand_stage(stage)
	tree.check(yard.body.human and yard.body.study_gait and yard.character.study_hands
		and not yard.interactive and yard.character.settings_path.is_empty(),"isolated study human")
	if tree.failures:
		stage.free()
		return
	cost=load("res://tests/study_tool_actions.gd").new()
	if "--first-actions" in args:
		yard.warp(3)
		yard.player.reset_at(Vector3(1.35,yard.course.ground(1.35,23.)+.025,23.),PI)
		yard.character.reset_pose()
		for i in 20:
			await tree.physics_frame
			yard.advance(DT,Vector3.ZERO,false,false,false)
			yard.character.present(1.)
		for i in 5:await RenderingServer.frame_post_draw
		await cost.run(tree,stage,yard,receipt,args)
		stage.free()
		return
	stage.size=Vector2i(960,540)
	yard.mount_belt()
	if not yard.belt:
		tree.check(false,"TerraForest belt missing")
		stage.free()
		return
	cost.suite=suite
	cost.yard=yard
	cost.measure=measure
	cost.viewport=stage.get_viewport_rid()
	cost.meter=ClassDB.instantiate("NativeResourceUsage")
	RenderingServer.viewport_set_measure_render_time(cost.viewport,measure)
	var old_mode:=Input.mouse_mode
	yard.interactive=true
	yard.pause_lab(false)
	yard.character.third=true
	yard.character.hands=true
	yard.character.eye_target=1.65
	yard.character.vertical_fov=77.
	yard.view.fov=77.
	yard.character.interpolate_motion=false
	print("THIRD blocked=",control," rig=",FileAccess.get_sha256(yard.body.STUDY))
	if not measure:setup()
	cost.start_cost()
	var start:=roundi(Time.get_unix_time_from_system()*1000.)
	for row in ITEMS.size():
		await review(row)
	cost.log_cost("THIRD timed")
	print("THIRD window ",start," ",roundi(Time.get_unix_time_from_system()*1000.))
	print("THIRD samples=",samples," active=",active," contacts=",contacts," travel_hash=",hash(track),
		" link_mm=",max_link*1000.," cuff_mm=",max_slip*1000.)
	if measure:print("THIRD intervals=",frames)
	if not control:
		suite.check(contacts==ITEMS.size() and active==873,"all actions visible at contact")
		suite.check(track.size()==3*samples,"complete camera, player and pelvis trace")
		suite.check(max_link<.0002 and max_slip<.0002,"constant bone lengths and aligned sleeves")
		if measure:
			await interrupts()
			await carried_bucket()
	else:
		suite.check(active==0 and contacts==0,"reproduce blocked third-person input")
	if not measure:finish()
	yard.interactive=false
	Input.mouse_mode=old_mode
	stage.free()

func update(dir:Vector3,low:bool)->void:
	yard.advance(DT,dir,false,false,low)
	yard.character.present(1.,DT)
	yard.animate_hands(DT)

func review(row:int)->void:
	var c=yard.character
	var p:Dictionary=yard.body.parts
	var low:=row>=10
	var dir:=Vector3.FORWARD if row in WALK else Vector3.ZERO
	yard.warp(2)
	c.look_yaw=0.
	c.look_pitch=deg_to_rad(-12.)
	yard.player.reset_at(Vector3(9,0,8),0.)
	c.reset_pose()
	yard.belt.select_belt_slot(SLOT[row])
	for n in 26:
		await suite.physics_frame
		update(Vector3.ZERO,low)
	var pelvis:int=c.presentation.shells.find(p.Pelvis)
	var right:MeshInstance3D=p.HandR
	var start:=right.transform
	var last:=start
	var last_left:Basis=p.HandL.basis
	var left_turn:=0.
	var right_turn:=0.
	var grip:=right.mesh
	var left:Mesh=yard.body.parts.HandL.mesh
	var visual:MeshInstance3D=c.held_visual
	var tool:Mesh=visual.mesh if visual else null
	var attachment:=visual.transform if visual else Transform3D.IDENTITY
	var revision:int=yard.belt.inventory.snapshot().revision
	var elapsed:=0
	var distance:=0.
	var step:=0.
	var reach:=0.
	var bend:=0.
	var grip_error:=0.
	var support_error:=0.
	var support_bend:=0.
	var support_step:=0.
	var left_at:Vector3=p.HandL.position
	var bucket=yard._motion.bucket
	var valid:=true
	var impact:=false
	var previous:=Time.get_ticks_usec()
	var total:int=LEAD+RETURN[row]+TAIL
	for n in total:
		await suite.physics_frame
		var t:=n-LEAD+1
		cost.begin_tick()
		if t==1:
			if row==9:yard.command(KEY_L)
			else:cost.press()
		update(dir,low)
		cost.end_tick()
		track.append(yard.player.position)
		track.append(p.Pelvis.position)
		track.append(yard.view.position)
		var playing:bool=yard._motion.active or yard._punch.active
		if playing:
			elapsed+=1
			active+=1
			if t==CONTACT[row]:
				contacts+=1
				impact=true
				if row in [0,9,10]:
					valid=valid and right.mesh!=grip and right.mesh.get_blend_shape_count()>0 and right.get_blend_shape_value(0)>.99
				reach=-right.position.z
				bend=rad_to_deg(right.basis.y.angle_to(right.position-p.ForearmR.position))
		if playing and row in [7,8]:
			var palm:MeshInstance3D=p.HandL
			grip_error=maxf(grip_error,visual.to_global(bucket.HINGE).distance_to(bucket.pail.to_global(bucket.HINGE)))
			if bucket.weight>.99999:
				var pad:Vector3=palm.to_global(Vector3(0,bucket.REACH,-bucket._pad))
				support_error=maxf(support_error,pad.distance_to(bucket.pail.to_global(bucket.FLOOR)))
				support_bend=maxf(support_bend,rad_to_deg(palm.basis.y.angle_to(palm.position-p.ForearmL.position)))
			support_step=maxf(support_step,palm.position.distance_to(left_at))
			left_at=palm.position
		if playing or not control:
			for tag in ["L","R"]:
				var top:Node3D=p["UpperArm"+tag]
				var elbow:Node3D=p["Forearm"+tag]
				var wrist:Node3D=p["Hand"+tag]
				max_link=maxf(max_link,maxf(absf(elbow.position.distance_to(top.position)-.30),absf(wrist.position.distance_to(elbow.position)-.26)))
				var end:Vector4=top.get_instance_shader_parameter(&"joint_end")
				var sleeve:=Quaternion(end.x,end.y,end.z,end.w)
				max_slip=maxf(max_slip,(top.transform*(sleeve*Vector3.UP*.30)).distance_to(elbow.position))
		distance=maxf(distance,right.position.distance_to(start.origin))
		step=maxf(step,right.position.distance_to(last.origin))
		valid=valid and right.transform.is_finite() and not yard.body.local_view and c.third \
			and yard.player.global_position.is_equal_approx(c.presentation.current_at) \
			and yard.view.transform.is_equal_approx(c.presentation.current_view) \
			and p.Pelvis.transform.is_equal_approx(c.presentation.current_parts[pelvis])
		if tool:
			valid=valid and visual.visible and right.mesh==grip
			if row not in [7,8]:valid=valid and visual.transform==attachment and visual.mesh==tool
		left_turn=maxf(left_turn,rad_to_deg(last_left.get_rotation_quaternion().angle_to(p.HandL.basis.get_rotation_quaternion())))
		right_turn=maxf(right_turn,rad_to_deg(last.basis.get_rotation_quaternion().angle_to(right.basis.get_rotation_quaternion())))
		last_left=p.HandL.basis
		last=right.transform
		samples+=1
		if not measure:aim(row,t)
		await RenderingServer.frame_post_draw
		if measure:
			cost.sample_draw()
			var drawn:=Time.get_ticks_usec()
			if n>0:frames.append(drawn-previous)
			previous=drawn
		else:grab(row,t,n)
	print("TP ",ITEMS[row]," ticks=",elapsed," excursion=",snappedf(distance,.001)," step=",snappedf(step,.001),
		" forward=",snappedf(reach,.001)," wrist=",snappedf(bend,.1)," L/R=",snappedf(left_turn,.1),"/",snappedf(right_turn,.1))
	if not control:
		if row in [7,8]:
			print("TP Bucket hinge_mm=",grip_error*1000.," contact_mm=",support_error*1000.," left=",support_bend," step=",support_step)
			suite.check(grip_error<.00001 and support_error<.00001 and support_bend<28. and support_step<.036,"continuous two-hand support "+ITEMS[row])
		suite.check(impact and elapsed==RETURN[row]-1,"single action on the right tick "+ITEMS[row])
		suite.check(distance>(.035 if row==4 else .095),"visible stroke "+ITEMS[row])
		suite.check(bend<18. and step<.17 and right_turn<22. and left_turn<22.,"continuous wrists "+ITEMS[row])
		suite.check(valid and not yard._motion.active and not yard._punch.active,"bounded action "+ITEMS[row])
		suite.check(right.mesh==grip and p.HandL.mesh==left and (not tool or (visual.mesh==tool and visual.transform==attachment))
			and yard.belt.inventory.snapshot().revision==revision,"restore same grip and item "+ITEMS[row])

const ANGLES:=[60.,55.,81.,40.,70.,63.,50.,-58.,74.,37.,54.,73.]
const SIDE:=Vector2i(440,440)
const TILE:=Vector2i(318,318)
const MOVIE:=Vector2i(816,360)
const SHEETS:=["actions.webp","tools.webp","low.webp"]
var observer:SubViewport
var side:Camera3D
var label:Label
var grid:Array[Image]=[]
var media:={}
var movie:=PackedByteArray()
var sequence:=0
var column:=-1
var sample_movie:=false

func setup()->void:
	observer=SubViewport.new()
	observer.size=SIDE
	observer.world_3d=stage.find_world_3d()
	observer.msaa_3d=Viewport.MSAA_4X
	observer.render_target_update_mode=SubViewport.UPDATE_DISABLED
	suite.root.add_child(observer)
	side=Camera3D.new()
	side.fov=32.
	observer.add_child(side)
	label=suite.arm_label(observer,14)
	for file in SHEETS:
		var image:=Image.create_empty((TILE.x+4)*4-4,(TILE.y+4)*4-4,false,Image.FORMAT_RGBA8)
		image.fill(Color("172024"))
		grid.append(image)
	if not proof:movie=suite.walk_header(MOVIE)

func aim(row:int,t:int)->void:
	var hit:int=CONTACT[row]
	column=[0,roundi(hit*.55),hit,hit+roundi((RETURN[row]-hit)*.22)].find(t)
	sample_movie=not proof and samples%2==1
	if column<0 and not sample_movie:return
	var target:Vector3=yard.player.global_position+Vector3(0,.84 if row>=10 else 1.08,-.32)
	var angle:=deg_to_rad(ANGLES[row])
	var direction:=Vector3(sin(angle),.058,-cos(angle)).normalized()
	side.look_at_from_position(target+4.58*direction,target)
	label.text=ITEMS[row]
	observer.render_target_update_mode=SubViewport.UPDATE_ONCE

func grab(row:int,t:int,_n:int)->void:
	if column<0 and not sample_movie:return
	var image:=observer.get_texture().get_image()
	image.convert(Image.FORMAT_RGBA8)
	if sample_movie:
		var chase:=stage.get_texture().get_image().get_region(Rect2i(198,118,520,410))
		chase.convert(Image.FORMAT_RGBA8)
		chase.resize(456,360,Image.INTERPOLATE_LANCZOS)
		var pair:=Image.create_empty(MOVIE.x,MOVIE.y,false,Image.FORMAT_RGBA8)
		pair.blit_rect(chase,Rect2i(Vector2i.ZERO,chase.get_size()),Vector2i.ZERO)
		var cut:Image=image.duplicate()
		cut.resize(360,360,Image.INTERPOLATE_LANCZOS)
		pair.blit_rect(cut,Rect2i(0,0,360,360),Vector2i(456,0))
		# Leave room for the contact sheets in the shared capture budget.
		var quality:=.74
		var compressed:=pair.save_webp_to_buffer(true,quality)
		while compressed.size()+movie.size()>16700*(sequence+1) and quality>.3:
			quality-=.08
			compressed=pair.save_webp_to_buffer(true,quality)
		suite.walk_frame(movie,compressed,MOVIE,sequence,2.*DT)
		sequence+=1
	if column>=0:
		image.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
		grid[row>>2].blit_rect(image,Rect2i(Vector2i.ZERO,TILE),Vector2i(column,row%4)*(TILE+Vector2i(4,4)))
	if row==1 and t==CONTACT[row]:
		media["chase.webp"]=stage.get_texture().get_image().save_webp_to_buffer(true,.88)

func finish()->void:
	observer.free()
	for i in grid.size():media[SHEETS[i]]=grid[i].save_webp_to_buffer(true,.88)
	if not proof:
		var bytes:="RIFF".to_ascii_buffer()
		bytes.resize(8)
		bytes.encode_u32(4,movie.size())
		bytes.append_array(movie)
		media["movement.webp"]=bytes
	var total:=8192
	for file in media:total+=media[file].size()
	print("THIRD bytes=",total," frames=",sequence)
	var limit:=1 if proof else 10
	if total>limit*1024*1024:
		suite.check(false,"bounded third-person action study")
		return
	var folder:="res://.build/survivor-actions/".path_join(receipt.replace("\\","/").get_file())
	if DirAccess.dir_exists_absolute(folder) or DirAccess.make_dir_recursive_absolute(folder)!=OK:
		suite.check(false,"unique action review folder")
		return
	var files:={}
	for file in media:suite.arm_save(folder,file,media[file],limit,files)
	var record:={"files":files,"ticks":samples,"physics_hz":60,"display_hz":30,"animation_frames":sequence,
		"actions":ITEMS,"angles":ANGLES,"contact":CONTACT,"return":RETURN,"lead":LEAD,"tail":TAIL,"walking_rows":WALK,
		"control":control,"source":FileAccess.get_sha256(get_script().resource_path),
		"model":FileAccess.get_sha256(yard.body.STUDY)}
	for path in ["mannequin.gd","presentation.gd","anatomy/yard_study.gd","anatomy/tool_motion.gd","anatomy/third_person.gd"]:
		record[path]=FileAccess.get_sha256(LAB+path)
	suite.arm_save(folder,"review.json",JSON.stringify(record,"  ").to_utf8_buffer(),1,{})

# Exercise the yard handlers themselves. Sample also at fractional draw
# times, repeatedly presenting the same physics sample without advancing it.
func settle(ticks:int)->void:
	for tick in ticks:
		await suite.physics_frame
		update(Vector3.ZERO,false)

func interrupts()->void:
	var c=yard.character
	var move=yard._motion
	var p:Dictionary=yard.body.parts
	var right:MeshInstance3D=p.HandR
	var left:MeshInstance3D=p.HandL
	yard.warp(2)
	yard.belt.select_belt_slot(7)
	await settle(18)
	var open:=right.mesh
	var selected:int=c.study_hands.selected
	yard.command(KEY_O)
	suite.check(c.study_hands.selected==selected and yard._hand_name().begins_with("Third person"),
		"third-person readout and shortcut leave first-person profile alone")
	yard.command(KEY_F)
	await settle(16)
	cost.press()
	c.present(.5,11.*DT)
	suite.check(not c.hands and move.active and not yard._punch.active and right.mesh!=open
		and right.get_blend_shape_value(0)>.99,"lowered third-person hand closes on punch")
	cost.press()
	suite.check(is_equal_approx(move.elapsed,11.*DT),"repeat click does not restart")
	c.present(.9,.38)
	suite.check(not move.active and right.mesh==open and not c.hands,"return to lowered hands")
	yard.command(KEY_F)
	await settle(16)
	var key:=InputEventKey.new()
	key.physical_keycode=KEY_L
	key.pressed=true
	yard._input(key)
	c.present(.6,.81)
	suite.check(move.active and is_equal_approx(move.contact,move.elapsed) and right.mesh!=open,"hold point")
	key.pressed=false
	yard._input(key)
	c.present(.6,.51)
	suite.check(not move.active and right.mesh==open,"release point")
	yard.pause_lab(true)
	cost.press()
	suite.check(not move.active and not yard._punch.active,"resume click does not hit")
	yard.pause_lab(false)
	cost.press()
	yard.command(KEY_V)
	suite.check(not move.active and not c.third and right.mesh==open,"view switch restores the base hand")
	await settle(15)
	cost.press()
	suite.check(yard._punch.active and not move.active,"first person still uses 05B punch")
	yard.command(KEY_V)
	await settle(14)
	suite.check(not yard._punch.active and not yard.body.local_view and right.mesh==open,"no fist left on view return")
	yard.belt.select_belt_slot(1)
	var tool:MeshInstance3D=c.held_visual
	var fitted:=right.mesh
	var idle:=left.mesh
	var attachment:=tool.transform
	cost.press()
	c.present(.4,.36)
	var wrist:=right.transform
	for i in 12:c.present(.4,0.)
	suite.check(wrist.is_equal_approx(right.transform),"no feedback to recording on repeated draws")
	yard.player.climbing=true
	c.present(.6,DT)
	cost.press()
	suite.check(not move.active,"ladder interrupts and blocks use")
	yard.player.climbing=false
	cost.press()
	yard.player.swimming=true
	c.present(.4,DT)
	cost.press()
	suite.check(not move.active,"swimming interrupts and blocks use")
	yard.player.swimming=false
	cost.press()
	yard.belt.select_belt_slot(6)
	suite.check(not move.active and c.held_item==401,"item switch stops the swing")
	cost.press()
	c.present(.5,.71)
	suite.check(move.active and move.bucket.pail.visible and left.mesh!=idle,"start two-hand lift")
	yard.belt.select_belt_slot(1)
	suite.check(not move.active and not move.bucket.pail.visible and not move.bucket.next_pour
		and right.mesh==fitted and left.mesh==idle and tool.transform==attachment,"cancel lift restores both hands")
	cost.press()
	yard.command(KEY_P)
	suite.check(not move.active and not yard.body.human,"selecting H01 cancels")
	cost.press()
	suite.check(not move.active,"no survivor action on H01")
	yard.command(KEY_P)
	await settle(8)
	cost.press()
	yard.warp(5)
	suite.check(not move.active,"warp cancels the stroke")
	await settle(26)
	var cell:Vector3i=yard.bench.target
	suite.check(yard.bench.enabled and cell!=yard.Bench.EMPTY,"valid target")
	idle=left.mesh
	fitted=right.mesh
	cost.press(MOUSE_BUTTON_RIGHT)
	await settle(26)
	suite.check(move.active and left.mesh!=idle and yard.bench.cells.has(cell)
		and right.mesh==fitted and tool.visible and tool.transform==attachment,"place with free left hand")
	cost.press()
	suite.check(move.active and move.kind==yard.Motion.Action.STRIKE and left.mesh==idle
		and yard.bench.cells.has(cell),"left click takes priority over gesture without damaging block")
	await settle(68)
	yard.command(KEY_Z)
	await settle(2)
	suite.check(not yard.bench.cells.has(cell) and not move.active,"undo leaves hands alone")
	c.look_pitch=deg_to_rad(70.)
	await settle(2)
	cost.press(MOUSE_BUTTON_RIGHT)
	await settle(2)
	suite.check(yard.bench.target==yard.Bench.EMPTY and not move.active and left.mesh==idle,"rejected placement does not point")
	print("TP interruptions finished")
	yard.warp(2)
	await settle(16)
	await aiming()

# Present the same hatchet stroke at different aims, including fractional
# samples between physics ticks. The camera, legs and grip must stay put.
func aiming()->void:
	var c=yard.character
	var move=yard._motion
	var p:Dictionary=yard.body.parts
	var hand:MeshInstance3D=p.HandR
	var tool:MeshInstance3D=c.held_visual
	var anchor:=tool.transform
	var stable:=true
	var count:=0
	var max_turn:=0.
	var max_step:=0.
	var elbow_error:=0.
	var trail:=PackedFloat32Array()
	c.interpolate_motion=true
	c.soften_double_ticks=false
	for pitch in [-66.,0.,26.]:
		c.look_pitch=deg_to_rad(pitch)
		await settle(4)
		var lower:Transform3D=p.Pelvis.transform
		var view:Transform3D=yard.view.transform
		var last:=hand.transform
		cost.press()
		for n in 132:
			c.present(.5,DT*.5)
			if n==67:trail.append(hand.position.y)
			max_turn=maxf(max_turn,rad_to_deg(last.basis.get_rotation_quaternion().angle_to(hand.basis.get_rotation_quaternion())))
			max_step=maxf(max_step,hand.position.distance_to(last.origin))
			elbow_error=maxf(elbow_error,absf(hand.position.distance_to(p.ForearmR.position)-.26))
			stable=stable and tool.visible and tool.transform==anchor and view.is_equal_approx(yard.view.transform) \
				and lower.is_equal_approx(p.Pelvis.transform) and move.active==(n<131)
			last=hand.transform
			count+=1
	c.interpolate_motion=false
	print("TP pitch draws=",count," wrist_height=",trail," step=",max_step," turn=",max_turn," elbow_mm=",elbow_error*1000.)
	suite.check(stable and trail[0]<trail[1] and trail[1]<trail[2],"chop follows aim without moving the camera or feet")
	suite.check(max_turn<15. and max_step<.08 and elbow_error<.0002,"stable fractional hand samples")

# Reach and wrist angles at the moving support. Include blended gait
# samples between physics ticks and watch the grip cross into a crouch.
func carried_bucket()->void:
	var c=yard.character
	var move=yard._motion
	var p:Dictionary=yard.body.parts
	var right:MeshInstance3D=p.HandR
	var left:MeshInstance3D=p.HandL
	yard.warp(2)
	yard.belt.select_belt_slot(6)
	await settle(20)
	c.interpolate_motion=true
	c.soften_double_ticks=false
	var step:=0.
	var grip:=0.
	var support:=0.
	var primary:=0.
	var secondary:=0.
	var contact:=0
	var last:=left.position
	for n in 374:
		await suite.physics_frame
		if n==15 or n==181:cost.press()
		yard.advance(DT,Vector3.FORWARD if n<342 else Vector3.ZERO,false,false,n>80)
		for j in 2:
			c.present(.25+.50*j,.5*DT)
			var bucket=move.support
			if bucket:
				grip=maxf(grip,bucket.bail.to_global(bucket.HINGE).distance_to(bucket.pail.to_global(bucket.HINGE)))
				primary=maxf(primary,rad_to_deg(right.basis.y.angle_to(right.position-p.ForearmR.position)))
				if bucket.weight>.99999:
					contact+=1
					var pad:Vector3=left.to_global(Vector3(0,bucket.REACH,-bucket._pad))
					support=maxf(support,pad.distance_to(bucket.pail.to_global(bucket.FLOOR)))
					secondary=maxf(secondary,rad_to_deg(left.basis.y.angle_to(left.position-p.ForearmL.position)))
			step=maxf(step,last.distance_to(left.position))
			last=left.position
	print("TP carry samples=",contact," max_mm=",support*1000.," joint_mm=",grip*1000.," right=",primary," left=",secondary," step=",step)
	suite.check(contact>260 and not move.active and not move.bucket.next_pour,"finish both actions across stances")
	suite.check(grip<.00001 and support<.0005 and step<.042,"moving support follows bucket")
	suite.check(primary<15. and secondary<28.,"no excessive bucket wrist flexion")
	c.interpolate_motion=false
	yard.belt.select_belt_slot(7)
