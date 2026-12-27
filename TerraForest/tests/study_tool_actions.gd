# SPDX-License-Identifier: 0BSD
# Run only through the protected character_calibration hand review.
extends RefCounted

const DT:=1./60.
const SIZE:=Vector2i(960,540)
const MOVIE:=Vector2i(704,396)
const TILE:=Vector2i(480,270)
const STUDY:="res://addons/addon_character_calibration/anatomy/"
const ACTIONS:=["Hatchet","Pickaxe","Hammer","Assembly tool","Shovel","Torch","Bucket","Point"]
const SLOTS:=[1,0,2,3,4,5,6,9]
const STRIKES:=[34,50,28,6,34,26,0,26]
const RETURNS:=[66,102,60,17,84,66,0,54]
const CHOP:=[0,12,21,26,30,34,38,50,66]
const PLACE:=[0,5,8,13,19,26,39,47,54]
const TRAIL:=[4,13,29,69,139,172,226,240,272,310]
const PRESS:=13
var suite:SceneTree
var stage:SubViewport
var yard:Node
var meter:Object
var control:bool
var measure:bool
var proof:bool
var captions:Label
var rack:Image
var hits:Image
var chop:Image
var place:Image
var trail:Image
var bucket:Image
var media:={}
var movies:PackedByteArray
var movie_index:=0
var viewport:RID

func check(ok:bool,label:String)->void:
	suite.check(ok,label)

# Count only simulated input, physics and pose presentation in the timed
# region. Read viewport counters after draw. Captures are a separate run.
var cycles:int
var cpu_us:int
var elapsed:int
var cpu:float
var gpu:float
var draws:int
var primitives:int
var objects:float
var mem:int
var before:PackedInt64Array
var start:int

func start_cost()->void:
	if not measure:return
	cycles=0
	cpu_us=0
	elapsed=0
	cpu=0.
	gpu=0.
	draws=0
	primitives=0
	objects=Performance.get_monitor(Performance.OBJECT_COUNT)
	mem=OS.get_static_memory_usage()

func begin_tick()->void:
	if not measure:return
	before=meter.thread_work()
	start=Time.get_ticks_usec()

func end_tick()->void:
	if not measure:return
	elapsed+=Time.get_ticks_usec()-start
	var after:PackedInt64Array=meter.thread_work()
	cycles+=after[0]-before[0]
	cpu_us+=after[1]-before[1]

func sample_draw()->void:
	cpu+=RenderingServer.viewport_get_measured_render_time_cpu(viewport)
	gpu+=RenderingServer.viewport_get_measured_render_time_gpu(viewport)
	for kind in [RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE,RenderingServer.VIEWPORT_RENDER_INFO_TYPE_SHADOW]:
		draws+=RenderingServer.viewport_get_render_info(viewport,kind,RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME)
		primitives+=RenderingServer.viewport_get_render_info(viewport,kind,RenderingServer.VIEWPORT_RENDER_INFO_PRIMITIVES_IN_FRAME)

func log_cost(label:String)->void:
	if not measure:return
	print(label," cycles=",cycles," cpu_us=",cpu_us," elapsed_us=",elapsed," cpu_ms=",cpu," gpu_ms=",gpu,
		" draws=",draws," primitives=",primitives," retained=",OS.get_static_memory_usage()-mem,
		" objects=",Performance.get_monitor(Performance.OBJECT_COUNT)-objects," peak=",OS.get_static_memory_peak_usage())
	check(cpu>0 and gpu>0 and draws>0 and cycles>0,"timed tool rendering")

func sheet(cols:int,rows:int)->Image:
	var img:=Image.create_empty((TILE.x+4)*cols-4,(TILE.y+4)*rows-4,false,Image.FORMAT_RGBA8)
	img.fill(Color("172024"))
	return img

func step(motion:=Vector3.ZERO,fast:=false,jump:=false,low:=false)->void:
	yard.advance(DT,motion,fast,jump,low)
	yard.character.present(1.,DT)
	yard.animate_hands(DT)

func run(owner:SceneTree,target:SubViewport,lab:Node,receipt:String,args:PackedStringArray)->void:
	suite=owner
	stage=target
	yard=lab
	control="--carry-only" in args
	measure="--no-captures" in args
	proof="--proof" in args
	stage.size=SIZE
	viewport=stage.get_viewport_rid()
	meter=ClassDB.instantiate("NativeResourceUsage")
	yard.mount_belt()
	if not yard.belt:
		check(false,"TerraForest toolbelt required for action review")
		return
	yard.character.study_hands.shared_carry=not control
	yard.character.eye_target=1.65
	yard.character.vertical_fov=77.
	yard.view.fov=77.
	print("TOOLS control=",control," rig=",FileAccess.get_sha256(yard.body.STUDY),
		" hand=",FileAccess.get_sha256(STUDY+"hatchet_hand.res"))
	if not measure:
		rack=sheet(2,4)
		hits=sheet(2,3)
		chop=sheet(3,3)
		place=sheet(3,3)
		trail=sheet(2,5)
		bucket=sheet(3,3)
		captions=Label.new()
		captions.add_theme_font_size_override("font_size",27)
		captions.add_theme_constant_override("outline_size",6)
		captions.add_theme_color_override("font_outline_color",Color("182027"))
		captions.position=Vector2(23,16)
		stage.add_child(captions)
		if not proof:movies=suite.walk_header(MOVIE)
	RenderingServer.viewport_set_measure_render_time(viewport,measure)
	# Activate only the isolated yard's own handlers. Input events below
	# never go through the desktop, the global input queue or a world.
	var old_mode:=Input.mouse_mode
	yard.interactive=true
	yard.pause_lab(false)
	for i in ACTIONS.size():
		await review_action(i)
		if suite.failures>0:break
	if not suite.failures:
		if not measure and not proof:finish_movie("tools.webp")
		await review_place()
		if not measure and not proof:finish_movie("placement-motion.webp")
		await review_trail()
		if not measure and not proof:finish_movie("hatchet.webp")
		await review_bucket()
	# Separate the fitted hand and continuous carry from the additional
	# stroke. Replay the same rest, input and rendering work, cancelling
	# at time zero before the first animated sample.
	if measure and not control and not suite.failures:
		for i in ACTIONS.size():await review_action(i,true)
		await review_place(true)
		await review_bucket(true)
	RenderingServer.viewport_set_measure_render_time(viewport,false)
	if measure and not suite.failures and not control:await regression()
	yard.interactive=false
	Input.mouse_mode=old_mode
	if measure or suite.failures:return
	captions.free()
	media["rack.webp"]=rack.save_webp_to_buffer(true,.90)
	media["strikes.webp"]=hits.save_webp_to_buffer(true,.90)
	media["chop.webp"]=chop.save_webp_to_buffer(true,.90)
	media["placement.webp"]=place.save_webp_to_buffer(true,.90)
	media["trail.webp"]=trail.save_webp_to_buffer(true,.90)
	media["bucket.webp"]=bucket.save_webp_to_buffer(true,.90)
	if not proof:finish_movie("bucket-motion.webp")
	# The shared hand-study receipt records the original hatchet source.
	yard.belt.select_belt_slot(1)
	var info:={"control":control,"eye":1.65,"fps":30,"tools":ACTIONS,"chop":CHOP,"place":PLACE,"trail":TRAIL,
		"script":FileAccess.get_sha256(get_script().resource_path)}
	for path in ["tool_motion.gd","right_straight.gd","bucket_pose.gd"]:
		if FileAccess.file_exists(STUDY+path):info[path]=FileAccess.get_sha256(STUDY+path)
	for id in [1,2,3,4,5,6,401]:
		var model:Mesh=yard.sample_models[yard.ITEMS.find(id)]
		info["mesh_"+str(id)]=FileAccess.get_sha256(model.resource_path)
	suite.save_hatchet_review(yard,yard.character.held_visual,receipt,media,info,2048 if proof else 16384)

func press(button:=MOUSE_BUTTON_LEFT)->void:
	var event:=InputEventMouseButton.new()
	event.button_index=button
	event.pressed=true
	yard._input(event)

func finish_movie(file:String)->void:
	var bytes:="RIFF".to_ascii_buffer()
	bytes.resize(8)
	bytes.encode_u32(4,movies.size())
	bytes.append_array(movies)
	media[file]=bytes
	movies=suite.walk_header(MOVIE)
	movie_index=0

func append_frame(data:Image)->void:
	var frame:=Image.create_from_data(data.get_width(),data.get_height(),false,data.get_format(),data.get_data())
	frame.resize(MOVIE.x,MOVIE.y,Image.INTERPOLATE_LANCZOS)
	suite.walk_frame(movies,frame.save_webp_to_buffer(true,.71),MOVIE,movie_index,2.*DT)
	movie_index+=1

func tile(img:Image,data:Image,index:int,cols:int)->void:
	@warning_ignore("integer_division")
	var at:=Vector2i(index%cols,index/cols)*(TILE+Vector2i(4,4))
	img.blit_rect(data,Rect2i(Vector2i.ZERO,TILE),at)

func capture(row:int,n:int)->void:
	var tick:=n-PRESS+1
	var placing:=row<0
	var detail:int=PLACE.find(tick) if placing else (CHOP.find(tick) if row==0 else -1)
	var carry:bool=not placing and tick==(STRIKES[row] if row==7 else 0)
	var strike:bool=not placing and row<6 and tick==STRIKES[row]
	if detail<0 and not carry and not strike and (proof or n%2!=0):return
	var data:=stage.get_texture().get_image()
	if not proof and n%2==0 and (placing or (row!=6 and n<PRESS+RETURNS[row]+10)):append_frame(data)
	if detail>=0 or carry or strike:
		data.convert(Image.FORMAT_RGBA8)
		data.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
		if carry:tile(rack,data,row,2)
		if strike:tile(hits,data,row,2)
		if detail>=0:tile(place if placing else chop,data,detail,3)

func review_action(row:int,passive:=false)->void:
	var slot:int=SLOTS[row]
	var item:int=yard.ITEMS[slot+1] if slot<7 else 0
	var c=yard.character
	yard.warp(0)
	yard.belt.select_belt_slot(slot)
	c.look_pitch=deg_to_rad(-12.)
	var tool:MeshInstance3D=c.held_visual
	var hand:MeshInstance3D=yard.body.parts.HandR
	var fore:Node3D=yard.body.parts.ForearmR
	check(tool.visible==(item!=0) and tool.mesh==yard.sample_models[yard.ITEMS.find(item)] and c.held_item==item,"existing belt mesh")
	if not measure:captions.text=ACTIONS[row]
	for n in 26:
		await suite.physics_frame
		step()
	var attachment:=tool.transform
	var first:Transform3D=yard.view.global_transform.affine_inverse()*hand.global_transform
	var last:=first
	var view:Transform3D=yard.view.transform
	var strike:int=STRIKES[row]
	var clicks:=0
	var max_dist:=0.
	var max_step:=0.
	var max_bend:=0.
	var max_roll:=0.
	var valid:=true
	const TICKS:=120
	var active_ticks:=0
	var triggered:=false
	var mesh:=hand.mesh
	if not measure and item:print("TOOL ",item," mesh=",tool.mesh.get_aabb()," size=",tool.mesh.get_meta("authored_size",Vector3.ZERO))
	start_cost()
	for n in TICKS:
		await suite.physics_frame
		begin_tick()
		if n==PRESS and item!=401:
			if item:press()
			else:yard.command(KEY_L)
			clicks+=1
			if passive:yard._motion.cancel(c)
		step()
		end_tick()
		var live:Transform3D=yard.view.global_transform.affine_inverse()*hand.global_transform
		max_step=maxf(max_step,live.origin.distance_to(last.origin))
		max_dist=maxf(max_dist,live.origin.distance_to(first.origin))
		max_roll=maxf(max_roll,live.basis.x.angle_to(first.basis.x))
		max_bend=maxf(max_bend,hand.basis.y.angle_to(hand.position-fore.position))
		valid=valid and hand.transform.is_finite() and tool.visible==(item!=0) and tool.transform==attachment \
			and yard.view.transform==view and not yard._punch.active and c.held_item==item
		last=live
		if yard._motion.active:
			active_ticks+=1
			if n==PRESS+strike-1:
				triggered=is_equal_approx(yard._motion.elapsed,yard._motion.contact)
		if item and hand.mesh!=mesh:valid=false
		await RenderingServer.frame_post_draw
		if measure:sample_draw()
		else:capture(row,n)
	log_cost(("REST" if passive else "TOOLS")+" row=%d id=%d ticks=%d presses=%d"%[row,item,TICKS,clicks])
	print("MOTION row=",row," max_mm=",max_dist*1000.," step_mm=",max_step*1000.," turn=",rad_to_deg(max_roll),
		" bend=",rad_to_deg(max_bend)," end_mm=",first.origin.distance_to(last.origin)*1000.)
	check(valid,"fixed camera and securely attached tool throughout "+ACTIONS[row])
	check(not yard._motion.active and hand.mesh==mesh,"return to selected hand at rest")
	if not control and not passive and strike:
		check(triggered and active_ticks==RETURNS[row]-1,"single action on the expected contact and return marks")
		check(max_dist>(.04 if item==4 else .075),"motion leaves idle")
		check(max_bend<deg_to_rad(11. if item else 19.),"wrist stays aligned")
		check(first.origin.distance_to(last.origin)<.006,"return to breathing envelope")
	else:check(active_ticks==0,"carry only")

func review_place(passive:=false)->void:
	var c=yard.character
	yard.belt.select_belt_slot(1)
	yard.warp(5)
	if not measure:captions.text="Place"
	for n in 26:
		await suite.physics_frame
		step()
	var cell:Vector3i=yard.bench.target
	var fitted:Mesh=yard.body.parts.HandR.mesh
	var tool:MeshInstance3D=c.held_visual
	var attachment:=tool.transform
	check(cell!=yard.Bench.EMPTY and yard.bench.enabled,"valid placement target")
	start_cost()
	for n in 84:
		await suite.physics_frame
		begin_tick()
		if n==PRESS:press(MOUSE_BUTTON_RIGHT)
		step()
		if passive and n==PRESS:yard._motion.cancel(c)
		end_tick()
		if n==PRESS+25 and not control and not passive:
			check(yard._motion.active and not tool.visible and yard.body.parts.HandR.mesh!=fitted,"free hand at placement")
		if n>=PRESS:check(yard.bench.cells.has(cell) and c.held_item==2,"edit and tool selection preserved")
		await RenderingServer.frame_post_draw
		if measure:sample_draw()
		else:capture(-1,n)
	log_cost(("EDIT" if passive else "PLACE")+" ticks=84")
	check(tool.visible and tool.transform==attachment and yard.body.parts.HandR.mesh==fitted,"re-grip on return")
	check(not yard._motion.active,"placement finished")
	yard.command(KEY_Z)
	await suite.physics_frame
	step()
	check(not yard.bench.cells.has(cell) and not yard._motion.active,"undo does not point")
	if measure:
		var count:int=yard.bench.history.size()
		c.look_pitch=deg_to_rad(70.)
		await suite.physics_frame
		press(MOUSE_BUTTON_RIGHT)
		step()
		check(yard.bench.target==yard.Bench.EMPTY and yard.bench.history.size()==count
			and not yard._motion.active and tool.visible,"rejected placement leaves the equipped tool alone")

func review_trail()->void:
	var c=yard.character
	yard.belt.select_belt_slot(9)
	yard.warp(3)
	yard.player.reset_at(Vector3(1.35,yard.course.ground(1.35,23.)+.025,23.),PI)
	c.reset_pose()
	var hand:MeshInstance3D=yard.body.parts.HandR
	var fore:Node3D=yard.body.parts.ForearmR
	var upper:Node3D=yard.body.parts.UpperArmR
	var tool:MeshInstance3D=c.held_visual
	for i in 25:
		await suite.physics_frame
		step()
	var initial:Vector3=yard.player.position
	var air:=0
	var max_bend:=0.
	var max_error:=0.
	var max_change:=0.
	var rise:=Vector2.ZERO
	var peak:=0.
	var last:=Vector3.ZERO
	var contacts:=0
	start_cost()
	for n in 312:
		await suite.physics_frame
		begin_tick()
		if n==7:yard.belt.select_belt_slot(1)
		if n==36 or n==139:press()
		step(Vector3.FORWARD if n>=108 and n<269 else Vector3.ZERO,false,n==220)
		end_tick()
		if not yard.player.supported:air+=1
		if n>=7:
			max_bend=maxf(max_bend,hand.basis.y.angle_to(hand.position-fore.position))
			max_error=maxf(max_error,maxf(absf(hand.position.distance_to(fore.position)-.26),absf(upper.position.distance_to(fore.position)-.30)))
			var wrist:Vector3=yard.view.to_local(hand.global_position)
			if n>7:max_change=maxf(max_change,last.distance_to(wrist))
			last=wrist
			if n>=220:
				rise.x=minf(rise.x,yard.body.carry_pose.lift)
				rise.y=maxf(rise.y,yard.body.carry_pose.lift)
			if n in [69,172] and not control:
				# Both endpoints measured on the existing pickup, in mesh space.
				var heel:Vector2=yard.view.unproject_position(tool.to_global(Vector3(.06359,.081904,0)))
				var toe:Vector2=yard.view.unproject_position(tool.to_global(Vector3(.06359,.170422,0)))
				var centre:=Vector2(SIZE)*.5
				var edge:=Geometry2D.get_closest_point_to_segment(centre,heel,toe)
				print("CONTACT tick=",n," edge_px=",edge," gap=",edge.distance_to(centre)," speed=",yard.player.stride_speed)
				check(yard._motion.active and edge.distance_to(centre)<3. and heel.y>centre.y and toe.y<centre.y,"blade sweeps the reticle")
				contacts+=1
		peak=maxf(peak,yard.player.stride_speed)
		if not measure and n in [0,108,220,269]:captions.text={0:"Hatchet   /   Stand",108:"Hatchet   /   Walk",220:"Hatchet   /   Jump",269:"Hatchet   /   Stop"}[n]
		await RenderingServer.frame_post_draw
		if measure:sample_draw()
		elif n in TRAIL or (not proof and n%2==0):
			var data:=stage.get_texture().get_image()
			if not proof and n%2==0:append_frame(data)
			if n in TRAIL:
				data.convert(Image.FORMAT_RGBA8)
				data.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
				tile(trail,data,TRAIL.find(n),2)
	log_cost("TRAIL ticks=312")
	print("TRAIL distance=",initial.distance_to(yard.player.position)," peak_mps=",peak," air=",air,
		" travel=",rise," bend=",rad_to_deg(max_bend)," arm_error=",max_error," step_mm=",max_change*1000.)
	check(air>10 and yard.player.supported and peak>1. and initial.distance_to(yard.player.position)>2.,"walk jump and land")
	check(max_error<.0001 and max_bend<deg_to_rad(11.),"constant reach and bounded wrist through trial")
	if not control:check(contacts==2 and rise.x<-.012 and rise.y>.012,"two chops and landing response")

func review_bucket(passive:=false)->void:
	var c=yard.character
	var move=yard._motion.bucket
	yard.warp(0)
	yard.belt.select_belt_slot(6)
	c.look_pitch=deg_to_rad(-12.)
	for i in 26:
		await suite.physics_frame
		step()
	var tool:MeshInstance3D=c.held_visual
	var pickup:=tool.mesh
	var seat:=tool.transform
	var hand:MeshInstance3D=yard.body.parts.HandR
	var palm:MeshInstance3D=yard.body.parts.HandL
	var fitted:=hand.mesh
	var left:=palm.mesh
	var hinge_error:=0.
	var support_error:=0.
	var held:=0
	var max_bend:=0.
	var max_step:=0.
	var active:=0
	var last:Vector3=palm.position
	var revision:int=yard.belt.inventory.snapshot().revision
	const FRAMES:=[5,41,70,112,149,208,248,298,334]
	start_cost()
	for n in 342:
		await suite.physics_frame
		begin_tick()
		if n==10 or n==164:
			press()
			if passive:yard._motion.cancel(c)
		step()
		end_tick()
		if not measure and n in [0,161]:captions.text="Scoop" if n==0 else "Pour"
		if yard._motion.active:
			active+=1
			check(yard._motion.support==move and hand.mesh==fitted and c.held_item==401,"same hand on bucket")
			hinge_error=maxf(hinge_error,tool.to_global(move.HINGE).distance_to(move.pail.to_global(move.HINGE)))
			if move.weight>.99999:
				var pad:Vector3=palm.to_global(Vector3(0,move.REACH,-move._pad))
				support_error=maxf(support_error,pad.distance_to(move.pail.to_global(move.FLOOR)))
				max_bend=maxf(max_bend,palm.basis.y.angle_to(palm.position-yard.body.parts.ForearmL.position))
				held+=1
		max_step=maxf(max_step,palm.position.distance_to(last))
		last=palm.position
		await RenderingServer.frame_post_draw
		if measure:sample_draw()
		elif n in FRAMES or (not proof and n%2==0):
			var data:=stage.get_texture().get_image()
			if not proof and n%2==0:append_frame(data)
			if n in FRAMES:
				data.convert(Image.FORMAT_RGBA8)
				data.resize(TILE.x,TILE.y,Image.INTERPOLATE_LANCZOS)
				tile(bucket,data,FRAMES.find(n),3)
	log_cost(("BAIL" if passive else "BUCKET")+" ticks=342")
	print("BAIL " if passive else "BUCKET ","active=",active," contact=",held," hinge=",hinge_error," support=",support_error,
		" left_angle=",rad_to_deg(max_bend)," max_step_mm=",max_step*1000.)
	check(tool.mesh==pickup and tool.transform==seat and palm.mesh==left and hand.mesh==fitted,"return to existing pickup")
	check(yard.belt.inventory.snapshot().revision==revision,"no bucket transaction")
	if control or passive:check(active==0,"passive bucket stays in carry")
	else:
		check(active==310 and held>140 and hinge_error<.00001,"two articulated bucket actions")
		check(support_error<.00001 and max_bend<deg_to_rad(28.) and max_step<.025,"support stays aligned and continuous")
		check(not yard._motion.active and not move.next_pour,"bucket action cycle")

# The old character is a timing reference in this integration test only.
# No legacy character, clip or animation player is needed by the yard.
func check_timing()->void:
	const HUMAN:="res://addons/characters/runtime/human_view.gd"
	const TOOL:="res://addons/player_runtime/tool_view.gd"
	if not ResourceLoader.exists(HUMAN) or not ResourceLoader.exists(TOOL):return
	var human=load(HUMAN)
	var tool=load(TOOL)
	for id in yard.Motion.SWING:
		var profile:Dictionary=tool.ASSEMBLY_ATTACK if id==4 else human.authored_swing_profile(id,human.authored_swing_clip(id))
		var marks:Vector2=yard.Motion.SWING[id]/60.
		check(is_equal_approx(profile.get("contact",-1.),marks.x) and is_equal_approx(profile.get("duration",-1.),marks.y),"authored action timing "+str(id))
	check(is_equal_approx(human.CONTACTS["FP_Place_Relaxed"],yard.Motion.PLACE.x/60.) and
			is_equal_approx(human.PLACEMENT.get_animation("FP_Place_Relaxed").length,yard.Motion.PLACE.y/60.),"placement timing")
	check(is_equal_approx(human.BUCKET.get_animation("FP_Bucket_Scoop").length,yard.Motion.SCOOP.y/60.) and
			is_equal_approx(human.BUCKET.get_animation("FP_Bucket_Pour").length,yard.Motion.POUR.y/60.),"bucket timing")
	print("SPEC rack=6 placement=1 bucket=2 timing checks")

func regression()->void:
	await check_repeated_point()
	yard.warp(0)
	yard.belt.select_belt_slot(1)
	for i in 22:
		await suite.physics_frame
		step()
	await suite.check_study_belt(yard)
	await suite.check_hatchet_wrist(yard,yard.body.parts.HandR,yard.character.held_visual)
	await suite.check_view_pitch(stage,yard,{},false)
	suite.check_action_pitch(yard)
	if not suite.failures:check_interruption()
	yard.warp(0)
	yard.belt.select_belt_slot(9)
	for i in 24:
		await suite.physics_frame
		step()
	await suite.check_punch_controls(yard)
	yard._punch.cancel(yard.body)
	check_timing()

# The first displayed blend can create renderer buffers. Check the same
# settled frame after successive releases, including frames after upload.
func check_repeated_point()->void:
	yard.warp(0)
	yard.belt.select_belt_slot(9)
	var hand:MeshInstance3D=yard.body.parts.HandR
	var idle:Mesh=yard.character.study_hands.current
	var point:Mesh=yard._motion._gesture
	var memory:=0
	var resources:=0
	var objects:=0
	var nodes:=0
	var high:=0
	var low:=0
	for cycle in 7:
		for tick in 72:
			await suite.physics_frame
			if tick==0 and cycle>0:yard.command(KEY_L)
			step()
			if tick==25 and cycle>0:check(hand.mesh==point,"reuse point mesh")
			await RenderingServer.frame_post_draw
		check(not yard._motion.active and hand.mesh==idle,"reuse empty hand after point")
		var usage:=OS.get_static_memory_usage()
		if cycle==0:
			memory=usage
			resources=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))
			objects=int(Performance.get_monitor(Performance.OBJECT_COUNT))
			nodes=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
		low=mini(low,usage-memory)
		high=maxi(high,usage-memory)
	var extra:=int(Performance.get_monitor(Performance.OBJECT_RESOURCE_COUNT))-resources
	var alive:=int(Performance.get_monitor(Performance.OBJECT_COUNT))-objects
	var added:=int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))-nodes
	print("REPEAT points=6 retained=",OS.get_static_memory_usage()-memory," range=",low,"..",high,
		" resources=",extra," objects=",alive," nodes=",added)
	check(extra<=0 and added==0 and alive<=0,"no accumulated nodes, objects or resources on repeated point")

# Render multiple poses between physics ticks. Moving the view must not
# move a hand, elbow axis or pickup relative to the lens. Model changes,
# swimming and an immediate second input must never strand a gesture.
func check_interruption()->void:
	var c=yard.character
	var hand:MeshInstance3D=yard.body.parts.HandR
	var tool:MeshInstance3D=c.held_visual
	var action=yard._motion
	var drift:=0.
	var roll:=0.
	var samples:=0
	var old_pitch:float=c.look_pitch
	for slot in [1,0,2,3,4,5,6,9]:
		yard.belt.select_belt_slot(slot)
		c.present(1.,.51)
		var left:Mesh=yard.body.parts.HandL.mesh
		var pickup:=tool.mesh
		if slot==9:yard.command(KEY_L)
		else:press()
		check(action.active,"an available action starts")
		if not action.active:return
		var bones:Array[Node3D]=[hand,yard.body.parts.ForearmR]
		if slot!=9:bones.append(tool)
		if slot==6:
			bones.append(yard.body.parts.HandL)
			bones.append(action.bucket.pail)
		for j in 17:
			var reference:Array[Transform3D]=[]
			for pitch in [0,-55,-86,83]:
				c.look_pitch=deg_to_rad(pitch)
				action.elapsed=action.duration*j/17.
				c.presentation.invalidate_pose()
				c.present(.58,0.)
				var lens:Transform3D=yard.view.global_transform.affine_inverse()
				for i in bones.size():
					var now:=lens*bones[i].global_transform
					if pitch==0:reference.append(now)
					drift=maxf(drift,reference[i].origin.distance_to(now.origin))
					roll=maxf(roll,reference[i].basis.y.angle_to(now.basis.y))
					if i!=1:roll=maxf(roll,reference[i].basis.x.angle_to(now.basis.x))
				samples+=1
		var time:float=action.elapsed
		if slot!=9:
			press()
			check(action.elapsed==time,"repeated clicks do not restart a swing")
		if slot==6:
			yard.belt.select_belt_slot(0)
			check(not action.active and not action.bucket.pail.visible and not action.bucket.next_pour,"cancel scoop without advancing to pour")
			yard.belt.select_belt_slot(6)
			check(tool.mesh==pickup and yard.body.parts.HandL.mesh==left,"bucket pickup and left hand restored")
		else:action.cancel(c)
	print("STATE angles=",samples," max_mm=",drift*1000.," deg=",rad_to_deg(roll))
	check(drift<.00001 and roll<.0001,"active tools and gesture stay fixed to the lens")
	c.look_pitch=old_pitch
	var point:=InputEventKey.new()
	point.physical_keycode=KEY_L
	point.pressed=true
	yard._input(point)
	for n in 72:
		c.present(.6,DT)
		yard.animate_hands(DT)
	check(action.active and is_equal_approx(action.elapsed,action.contact) and hand.mesh!=c.study_hands.current,"hold the gesture")
	point.pressed=false
	yard._input(point)
	for n in 34:
		c.present(.8,DT)
		yard.animate_hands(DT)
	check(not action.active and hand.mesh==c.study_hands.current,"release to original 05B")
	point.pressed=true
	yard._input(point)
	yard.pause_lab(true)
	yard.pause_lab(false)
	for n in 56:c.present(.6,DT)
	check(not action.active and hand.mesh==c.study_hands.current,"lose focus without sticking in a point")
	yard.belt.select_belt_slot(1)
	var fitted:=hand.mesh
	press()
	yard.belt.select_belt_slot(4)
	check(not action.active and hand.mesh==fitted and c.held_item==5,"belt change stops strike")
	action.start(c,true)
	c.present(.6,.4)
	check(not tool.visible,"equipment stowed while pointing")
	yard.belt.select_belt_slot(1)
	check(not action.active and hand.mesh==fitted and tool.visible and tool.mesh==yard.sample_models[2],"switching during placement restores fitted hand")
	for key in [KEY_F,KEY_V,KEY_P]:
		press()
		check(action.active,"ready after previous view")
		yard.command(key)
		check(not action.active,"mode change cancels action")
		yard.command(key)
	for flag in ["swimming","climbing"]:
		press()
		yard.player.set(flag,true)
		c._update_grip()
		c.present(.8,DT)
		check(not action.active and not tool.visible and not yard.body.gripping,"stow on "+flag)
		yard.player.set(flag,false)
		c._update_grip()
		check(tool.visible and hand.mesh==fitted,"same fitted grip on return")
	yard.pause_lab(true)
	press()
	check(not yard.paused and not action.active,"resume click cannot swing")
